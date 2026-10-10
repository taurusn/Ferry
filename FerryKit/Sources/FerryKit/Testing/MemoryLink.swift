import Foundation

/// Faults a memory link can inject, all driven by a seed so a failing run can be replayed.
public struct FaultPlan: Sendable, Equatable {
    /// Extra delay per chunk, uniformly 0...jitter seconds (ordering is preserved, as on TCP).
    public var jitter: TimeInterval = 0
    /// Chance that a chunk starts a stall (the link holds all traffic for `stallDuration`).
    public var stallChance: Double = 0
    public var stallDuration: TimeInterval = 1
    /// After this many chunks the link goes half-open: traffic stops both ways without a close.
    public var halfOpenAfter: Int? = nil
    /// After this many chunks the link closes with an error.
    public var dropAfter: Int? = nil
    public var seed: UInt64 = 1

    public init(jitter: TimeInterval = 0, stallChance: Double = 0, stallDuration: TimeInterval = 1,
                halfOpenAfter: Int? = nil, dropAfter: Int? = nil, seed: UInt64 = 1) {
        self.jitter = jitter; self.stallChance = stallChance; self.stallDuration = stallDuration
        self.halfOpenAfter = halfOpenAfter; self.dropAfter = dropAfter; self.seed = seed
    }

    public static let clean = FaultPlan()
}

/// A small deterministic generator (SplitMix64) for fault plans.
public struct SeededRandom: RandomNumberGenerator, Sendable {
    private var state: UInt64
    public init(seed: UInt64) { state = seed &+ 0x9E37_79B9_7F4A_7C15 }
    public mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}

public struct MemoryLinkError: Error, Sendable {}

/// One end of an in-memory byte pipe. Make a connected pair with `MemoryLink.pair()`.
public final class MemoryLink: ByteLink, @unchecked Sendable {
    private let queue: DispatchQueue
    private weak var peer: MemoryLink?
    private var onReceive: (@Sendable (Data) -> Void)?
    private var onClose: (@Sendable (Error?) -> Void)?
    private var pending: [Data] = []
    private var closed = false
    private var plan: FaultPlan
    private var rng: SeededRandom
    private var chunks = 0
    private var halfOpen = false
    private var nextDeliveryAt: DispatchTime = .now()
    /// Sender side: the number given to the next chunk put in flight.
    private var sentSeq = 0
    /// Receiver side: timers with equal or close deadlines can fire out of order, so arrivals wait here for their turn.
    private var nextArrival = 0
    private var early: [Int: Data?] = [:]
    public let remoteDescription: String

    private init(name: String, plan: FaultPlan) {
        self.queue = DispatchQueue(label: "ferry.memory.\(name)")
        self.plan = plan
        self.rng = SeededRandom(seed: plan.seed)
        self.remoteDescription = "memory:\(name)"
    }

    /// Two connected ends; `plan` applies to traffic sent from `a` to `b` and back.
    public static func pair(plan: FaultPlan = .clean) -> (a: MemoryLink, b: MemoryLink) {
        var other = plan
        other.seed = plan.seed &+ 1
        let a = MemoryLink(name: "a", plan: plan)
        let b = MemoryLink(name: "b", plan: other)
        a.peer = b
        b.peer = a
        return (a, b)
    }

    public func start(onReceive: @escaping @Sendable (Data) -> Void, onClose: @escaping @Sendable (Error?) -> Void) {
        queue.async { [self] in
            self.onReceive = onReceive
            self.onClose = onClose
            let backlog = pending
            pending = []
            backlog.forEach(onReceive)
        }
    }

    public func send(_ data: Data) { send(data, completion: {}) }

    /// The bytes have "left" once they are scheduled for the far end, as with a socket's send buffer.
    public func send(_ data: Data, completion: @escaping @Sendable () -> Void) {
        queue.async { [self] in
            defer { completion() }
            guard !closed, !halfOpen, let peer else { return }
            chunks += 1
            if let n = plan.dropAfter, chunks > n {
                fail()
                return
            }
            if let n = plan.halfOpenAfter, chunks > n {
                halfOpen = true
                peer.queue.async { peer.halfOpen = true }
                return
            }
            var delay = plan.jitter > 0 ? Double.random(in: 0...plan.jitter, using: &rng) : 0
            if plan.stallChance > 0, Double.random(in: 0..<1, using: &rng) < plan.stallChance {
                delay += plan.stallDuration
            }
            // Preserve order: never deliver before the previous chunk.
            let at = max(DispatchTime.now() + delay, nextDeliveryAt)
            nextDeliveryAt = at
            let seq = sentSeq
            sentSeq += 1
            peer.queue.asyncAfter(deadline: at) { peer.arrive(seq, data) }
        }
    }

    /// Delivers strictly in send order; a nil item is the close, which arrives after the data sent before it.
    private func arrive(_ seq: Int, _ item: Data?) {
        early[seq] = .some(item)
        while let next = early.removeValue(forKey: nextArrival) {
            nextArrival += 1
            guard let data = next else {
                closeLocally(nil)
                return
            }
            deliver(data)
        }
    }

    private func deliver(_ data: Data) {
        guard !closed, !halfOpen else { return }
        if let onReceive { onReceive(data) } else { pending.append(data) }
    }

    private func fail() {
        closeLocally(MemoryLinkError())
        if let peer { peer.queue.async { peer.closeLocally(MemoryLinkError()) } }
    }

    private func closeLocally(_ error: Error?) {
        guard !closed else { return }
        closed = true
        onClose?(error)
        onClose = nil
        onReceive = nil
    }

    public func close() {
        queue.async { [self] in
            guard !closed else { return }
            closeLocally(nil)
            // A half-open link carries nothing, the close included: the far end has to notice on its own.
            // Otherwise the close travels behind the data already sent, as a TCP FIN does.
            if !halfOpen, let peer {
                let at = max(DispatchTime.now(), nextDeliveryAt)
                let seq = sentSeq
                sentSeq += 1
                peer.queue.asyncAfter(deadline: at) { peer.arrive(seq, nil) }
            }
        }
    }
}
