import Foundation

/// Phone state, scoped to a single paired Mac. Back, lock and transport drops never
/// discard a submitted reply. A lost acknowledgement is never permission to resend.
public struct CodeOutbox<Photo> {
    public struct Item: Identifiable {
        public var id: UUID { receipt.id }
        public fileprivate(set) var receipt: CodeReply
        public let text: String
        public let photos: [Photo]
        public let hasOriginal: Bool
        public fileprivate(set) var uploading = false
        // Keep the last Mac revision even if a reconnect temporarily loses the record.
        fileprivate var missing = false
        fileprivate var seen = false
        fileprivate var acknowledged = false
    }

    public private(set) var items: [Item] = []
    private var retired: [UUID] = []

    public init() {}

    public func session(_ ref: CodeSessionRef?) -> [Item] {
        items.filter { $0.receipt.session == ref }
    }

    /// The session can be idle even when one of its replies needs attention.
    /// Never use an older cancellation to describe a newer outstanding send.
    public func attention(for ref: CodeSessionRef) -> Item? {
        let replies = session(ref)
        return replies.first { $0.receipt.state.needsReview } ?? replies.first { !$0.receipt.state.final }
    }

    public mutating func prepare(_ say: CodeSay, photos: [Photo]) {
        guard let id = say.replyID else { return }
        items.append(Item(receipt: CodeReply(say, id: id), text: say.text, photos: photos,
                          hasOriginal: true, uploading: true))
    }

    public mutating func acknowledge(_ id: UUID) {
        guard let i = items.firstIndex(where: { $0.id == id }) else { return }
        items[i].acknowledged = true
        items[i].uploading = false
    }

    public mutating func failed(_ id: UUID, message: String, uncertain: Bool) {
        guard let i = items.firstIndex(where: { $0.id == id }), !items[i].seen else { return }
        items[i].uploading = false
        items[i].receipt.state = uncertain ? .uncertain : .failed
        items[i].receipt.message = message
    }

    public mutating func dismiss(_ id: UUID) {
        items.removeAll { $0.id == id }
        guard !retired.contains(id) else { return }
        retired.append(id)
        if retired.count > 128 { retired.removeFirst(retired.count - 128) }
    }

    public mutating func apply(_ receipts: [CodeReply]) {
        for receipt in receipts {
            guard !retired.contains(receipt.id) else { continue }
            if let i = items.firstIndex(where: { $0.id == receipt.id && $0.receipt.session == receipt.session }) {
                let prior = items[i]
                if prior.seen {
                    guard receipt.revision >= prior.receipt.revision else { continue }
                    if receipt.revision == prior.receipt.revision && !prior.missing { continue }
                    if prior.receipt.state.final && !prior.missing { continue }
                }
                if receipt.state == .delivered { dismiss(receipt.id); continue }
                items[i].receipt = receipt
                items[i].seen = true
                items[i].missing = false
                items[i].uploading = false
            } else if receipt.state.final {
                // A fresh launch can see the final snapshot before an older watch reply.
                // Do not recreate that send if the older snapshot subsequently arrives.
                dismiss(receipt.id)
            } else {
                items.append(Item(receipt: receipt, text: receipt.preview, photos: [], hasOriginal: false, seen: true))
            }
        }
        // A restarted Mac has no record. Keep the draft visible with an explicit unknown
        // outcome. A newer receipt may still resolve it after a stale or delayed snapshot.
        let ids = Set(receipts.map(\.id))
        for i in items.indices where !ids.contains(items[i].id) && !items[i].receipt.state.final
            && (items[i].seen || items[i].acknowledged) {
            items[i].receipt.state = .uncertain
            items[i].missing = true
            items[i].receipt.message = "Delivery is unknown. Check the session before sending again."
        }
    }
}
