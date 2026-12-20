import Foundation
import Observation

/// One in-memory editor. A photo load or send captures this object, never the
/// editor that happens to be visible when an asynchronous operation finishes.
@MainActor @Observable
public final class CodeComposer<Photo> {
    public var draft = ""
    public var documents: [URL] = []
    public var photos: [Photo] = []
    public var photosPreparing = 0
    public var saying = false
    public var sayFailure: String?
    public var lastSent: String?

    // Older hosts report one outcome instead of tracking send IDs.
    public var queued: [String] = []
    public var queuedWhy: [CodeSayOutcome] = []
    public var queuedPhotos: [[Photo]] = []
    public var ttyWait: CodeSayOutcome?

    public var hasDraft: Bool { !draft.isEmpty || !documents.isEmpty || !photos.isEmpty || photosPreparing > 0 }
    public var canRestore: Bool { !hasDraft && !saying }
    fileprivate var shouldKeep: Bool { hasDraft || saying || !queued.isEmpty || sayFailure != nil }
}

/// The phone owns one store per active Mac. Only unfinished work survives navigation.
/// No drafts are written to disk or forwarded to the host by switching sessions.
@MainActor
public struct CodeComposers<Photo> {
    public typealias Editor = CodeComposer<Photo>
    public private(set) var current = Editor()
    private var selected: CodeSessionRef?
    private var saved: [CodeSessionRef: Editor] = [:]

    public init() {}

    public func editor(for ref: CodeSessionRef) -> Editor? {
        selected == ref ? current : saved[ref]
    }

    public mutating func select(_ next: CodeSessionRef?) {
        guard next != selected else { return }
        if let selected, current.shouldKeep { saved[selected] = current }
        selected = next
        current = next.flatMap { saved.removeValue(forKey: $0) } ?? Editor()
        saved = saved.filter { $0.value.shouldKeep }
    }

    /// An explicit continuation keeps its editor unless the destination already
    /// has a draft. In that case leave both originals under their own IDs.
    public mutating func continued(in next: CodeSessionRef) {
        guard let selected, selected.account == next.account, saved[next] == nil else {
            select(next)
            return
        }
        self.selected = next
    }

    public mutating func discard(where matches: (CodeSessionRef) -> Bool) {
        saved = saved.filter { !matches($0.key) }
        if let selected, matches(selected) { current = Editor() }
    }
}
