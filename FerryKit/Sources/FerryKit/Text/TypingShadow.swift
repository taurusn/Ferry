import Foundation

/// One typing edit for the Mac: delete characters Ferry typed earlier in this epoch, then insert text.
public struct TextEdit: Sendable, Equatable {
    public var epoch: UInt32
    public var delete: Int
    public var insert: String

    public init(epoch: UInt32, delete: Int, insert: String) {
        self.epoch = epoch
        self.delete = delete
        self.insert = insert
    }

    public var inputEvent: InputEvent { .text(epoch: epoch, delete: UInt16(clamping: delete), insert: insert) }
}

/// The phone's record of what Ferry typed in the current typing epoch (PRD KEY-1).
///
/// The phone's hidden text field always holds exactly `text`. Whenever the field changes (and no text is still
/// being composed), `update(to:)` turns the change into edits: backspaces for what changed at the end, then the
/// new characters. Deletes never reach past the start of the epoch, and in fields that do not report their
/// selection, never past the start of the current word.
public struct TypingShadow: Sendable, Equatable {
    public private(set) var epoch: UInt32
    public private(set) var text: String = ""
    /// Set when the focused Mac field does not report its selection.
    public var limitToCurrentWord: Bool
    /// Leading characters of `text` that are no longer where the Mac holds them, because an insert-only edit left
    /// the old characters in place there; nothing up to here may be deleted.
    private var protectedCount = 0

    public init(epoch: UInt32 = 0, limitToCurrentWord: Bool = false) {
        self.epoch = epoch
        self.limitToCurrentWord = limitToCurrentWord
    }

    /// Starts a new epoch: the Mac's caret may have moved, so nothing typed before may be deleted.
    public mutating func reset(epoch: UInt32) {
        self.epoch = epoch
        text = ""
        protectedCount = 0
    }

    /// Records a change the phone already sent another way (an explicit backspace key), without emitting edits.
    public mutating func adopt(_ newText: String) {
        text = newText
        protectedCount = min(protectedCount, newText.count)
    }

    /// How many characters at the end of `text` may still be deleted.
    public var deletableCount: Int {
        let unprotected = text.count - protectedCount
        guard limitToCurrentWord else { return unprotected }
        var n = 0
        for ch in text.reversed() {
            if n == unprotected || ch.isWhitespace || ch.isNewline { break }
            n += 1
        }
        return n
    }

    /// The field now reads `newText`. Returns the edits to send, in order (long inserts are split).
    public mutating func update(to newText: String) -> [TextEdit] {
        guard newText != text else { return [] }
        let old = Array(text), new = Array(newText)
        var p = 0
        while p < old.count, p < new.count, old[p] == new[p] { p += 1 }
        var delete = old.count - p
        var insert = String(new[p...])
        if delete > deletableCount {
            // Would delete text that may not be Ferry's: send the new characters without deleting.
            delete = 0
            insert = String(new[p...])
            // The Mac still holds old[p...] before this insert, so only the inserted characters line up from here.
            protectedCount = p
        }
        text = newText
        return TypingShadow.split(epoch: epoch, delete: delete, insert: insert)
    }

    /// Splits an insert into pieces that fit one input frame, on character boundaries.
    static func split(epoch: UInt32, delete: Int, insert: String) -> [TextEdit] {
        var edits: [TextEdit] = []
        // An edit on the wire deletes at most UInt16.max characters; send any excess as delete-only edits first.
        var delete = delete
        while delete > Int(UInt16.max) {
            edits.append(TextEdit(epoch: epoch, delete: Int(UInt16.max), insert: ""))
            delete -= Int(UInt16.max)
        }
        var current = ""
        var bytes = 0
        var first = true
        for ch in insert {
            let n = String(ch).utf8.count
            if bytes + n > InputMessage.maxTextBytes, !current.isEmpty {
                edits.append(TextEdit(epoch: epoch, delete: first ? delete : 0, insert: current))
                first = false
                current = ""
                bytes = 0
            }
            current.append(ch)
            bytes += n
        }
        if !current.isEmpty || first {
            edits.append(TextEdit(epoch: epoch, delete: first ? delete : 0, insert: current))
        }
        return edits.filter { $0.delete > 0 || !$0.insert.isEmpty }
    }
}
