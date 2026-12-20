import Foundation

public let codeReplyFeature = "codeReplyIDs"

/// Only the originating phone gets these receipts. The full draft and JPEGs stay on the phone.
public struct CodeReply: Codable, Equatable, Identifiable, Sendable {
    public enum State: String, Codable, Sendable {
        case previous, checking, reconnecting, question, turn, draft, unclear, typing
        case sending, stopping, confirming
        case delivered, cancelled, failed, uncertain

        public var final: Bool {
            switch self {
            case .delivered, .cancelled, .failed, .uncertain: true
            default: false
            }
        }

        public var needsReview: Bool { self == .failed || self == .uncertain }
        public var canCancel: Bool { !final && self != .confirming && self != .stopping }
    }

    public let id: UUID
    public let session: CodeSessionRef
    public var revision: UInt64 = 0
    public var state: State
    public var preview: String
    public let photos: Int
    public var message: String?

    public init(_ say: CodeSay, id: UUID, state: State = .checking) {
        self.id = id
        session = say.session
        self.state = state
        let bytes = say.text.utf8
        preview = bytes.count <= 384 ? say.text : String(decoding: bytes.prefix(384), as: UTF8.self) + "…"
        photos = say.photos?.count ?? 0
    }
}

/// A reservation exists before the session worker is dispatched. Cancel and the decision to
/// enter are serialized here. No lock is held across a terminal call or a notification.
public final class CodeReplyTicket: @unchecked Sendable {
    public enum Write { case probe, paste, enter }
    public let owner: String
    public let tracked: Bool
    private let lock = NSLock()
    private var receipt: CodeReply
    private var touched = false
    private let changed: @Sendable () -> Void

    init(_ say: CodeSay, owner: String, behind: Bool, changed: @escaping @Sendable () -> Void) {
        self.owner = owner
        tracked = say.replyID != nil
        self.changed = changed
        receipt = CodeReply(say, id: say.replyID ?? UUID(), state: behind ? .previous : .checking)
    }

    public var value: CodeReply { lock.withLock { receipt } }
    public var stopped: Bool { lock.withLock { receipt.state.final || receipt.state == .stopping } }
    public var wrote: Bool { lock.withLock { touched } }

    @discardableResult
    private func change(_ update: (inout CodeReply) -> Bool) -> Bool {
        let result = lock.withLock {
            guard !receipt.state.final else { return (false, false) }
            let old = receipt.state
            let ok = update(&receipt)
            if old != receipt.state { receipt.revision &+= 1 }
            return (ok, old != receipt.state)
        }
        if result.1 && tracked { changed() }
        return result.0
    }

    public func report(_ next: CodeReply.State) {
        change { r in
            guard r.state.canCancel, next.canCancel else { return false }
            r.state = next
            return true
        }
    }

    /// Immediately before each paste or Enter, after all the other guards have passed.
    public func begin(_ write: Write) -> Bool {
        change { r in
            guard r.state.canCancel else { return false }
            touched = true
            r.state = write == .enter ? .confirming : .sending
            return true
        }
    }

    /// A positive result only accepts the request. The final receipt is authoritative.
    public func cancel() -> Bool {
        change { r in
            guard r.state.canCancel else { return false }
            r.state = touched ? .stopping : .cancelled
            return true
        }
    }

    public func finish(_ failure: CommandFailure? = nil) {
        change { r in
            if r.state == .stopping {
                r.state = .uncertain
                r.message = "Stopped before Enter. Check the Mac prompt before trying again."
            } else if let failure {
                r.state = touched ? .uncertain : .failed
                r.message = String(failure.message.prefix(512))
            } else {
                r.state = .delivered
                r.preview = ""
            }
            return true
        }
    }
}

/// Process-local. Pending sends never expire from a snapshot. Keep a bounded window of
/// final receipts for reconnect, including duplicate IDs whose command response was lost.
public final class CodeReplyQueue: @unchecked Sendable {
    private let lock = NSLock()
    private var tickets: [CodeReplyTicket] = []
    public init() {}

    public enum Admission {
        case accepted(CodeReplyTicket)
        case duplicate, full
    }

    public func reserve(_ s: CodeSay, owner: String, behind: Bool, changed: @escaping @Sendable () -> Void) -> Admission {
        lock.withLock {
            var ended = 0
            tickets = tickets.reversed().filter { ticket in
                guard ticket.value.state.final else { return true }
                guard ticket.tracked else { return false }
                if ticket.owner != owner { return true }
                ended += 1
                return ended <= 64
            }.reversed()
            let mine = tickets.filter { $0.owner == owner }
            if let id = s.replyID, mine.contains(where: { $0.value.id == id }) { return .duplicate }
            guard mine.filter({ !$0.value.state.final }).count < 24 else { return .full }
            let ticket = CodeReplyTicket(s, owner: owner, behind: behind, changed: changed)
            tickets.append(ticket)
            return .accepted(ticket)
        }
    }

    public func snapshot(for owner: String) -> [CodeReply] {
        lock.withLock { tickets.filter { $0.tracked && $0.owner == owner }.map(\.value) }
    }

    public func cancel(owner: String, session: CodeSessionRef, id: UUID?) -> Bool {
        let matches = lock.withLock {
            tickets.filter {
                guard $0.owner == owner else { return false }
                let r = $0.value
                return r.session == session && (id.map { r.id == $0 } ?? !$0.tracked)
            }
        }
        var accepted = false
        for ticket in matches where ticket.cancel() { accepted = true }
        return accepted
    }
}

/// A missing list can recover. A missing or replaced session is terminal. After any paste
/// there is no automatic replay, even if the next list read would succeed.
public struct CodeReplyLookup {
    public enum Result { case ready, question, retry, unavailable, ended, uncertain }
    private var failures = 0
    public init() {}

    public mutating func check(listRead: Bool, sameSession: Bool, asking: Bool, pasted: Bool) -> Result {
        guard listRead else {
            if pasted { return .uncertain }
            failures += 1
            return failures < 3 ? .retry : .unavailable
        }
        failures = 0
        guard sameSession else { return pasted ? .uncertain : .ended }
        if asking { return pasted ? .uncertain : .question }
        return .ready
    }
}
