import Foundation
import Testing
@testable import FerryKit

/// The Mac's text field as the host would change it: each edit travels through the wire codec, then deletes
/// `delete` characters before the caret and inserts the text. `pre` is what the field held before Ferry's epoch.
struct MacFieldModel {
    var text: String
    var pre: String
    var problems: [String] = []
    var limitToCurrentWord = false

    init(pre: String = "PRE\n") {
        self.text = pre
        self.pre = pre
    }

    /// Ferry's characters typed since the epoch began, as the Mac counts them.
    var typed: Int { text.count - pre.count }

    mutating func apply(_ edits: [TextEdit], epoch: UInt32) {
        for e in edits {
            let wire = InputMessage(seq: 1, touchTime: 1, event: e.inputEvent).encoded()
            guard let back = try? InputMessage(decoding: wire), case let .text(ep, delete, insert) = back.event else {
                problems.append("edit did not survive the wire: \(e)")
                continue
            }
            if ep != epoch { problems.append("epoch \(ep), expected \(epoch)") }
            if Int(delete) != e.delete { problems.append("delete \(e.delete) became \(delete) on the wire") }
            if insert != e.insert { problems.append("insert changed on the wire") }
            let n = Int(delete)
            if n > typed { problems.append("delete \(n) reaches past the epoch start (\(typed) typed)") }
            let removed = text.suffix(min(n, text.count))
            if limitToCurrentWord, removed.contains(where: { $0.isWhitespace || $0.isNewline }) {
                problems.append("delete \(n) crosses a word boundary on the Mac: removed \(String(removed).debugDescription)")
            }
            text.removeLast(min(n, text.count))
            text += insert
        }
    }

    /// A new epoch: what is there now is no longer Ferry's to delete. The newline stands for the local input that
    /// ended the epoch, and keeps the next epoch's first character from merging into the last one's.
    mutating func newEpoch() {
        text += "\n"
        pre = text
    }
}

@Suite("Typing shadow (PRD KEY-1)")
struct TypingShadowTests {
    static func edit(_ delete: Int, _ insert: String, epoch: UInt32 = 0) -> TextEdit {
        TextEdit(epoch: epoch, delete: delete, insert: insert)
    }

    @Test("plain typing sends each new character")
    func plainTyping() {
        var s = TypingShadow()
        #expect(s.update(to: "h") == [Self.edit(0, "h")])
        #expect(s.update(to: "he") == [Self.edit(0, "e")])
        #expect(s.update(to: "hello") == [Self.edit(0, "llo")])
        #expect(s.update(to: "hello") == [])
        #expect(s.text == "hello")
    }

    @Test("backspacing deletes from the end")
    func backspacing() {
        var s = TypingShadow()
        _ = s.update(to: "hello")
        #expect(s.update(to: "hell") == [Self.edit(1, "")])
        #expect(s.update(to: "he") == [Self.edit(2, "")])
        #expect(s.update(to: "") == [Self.edit(2, "")])
        #expect(s.update(to: "") == [])
    }

    @Test("an autocorrection becomes backspaces plus the corrected tail")
    func autocorrect() {
        var s = TypingShadow(epoch: 4)
        var mac = MacFieldModel()
        mac.apply(s.update(to: "teh"), epoch: 4)
        let fix = s.update(to: "the ")
        // The minimal equivalent of delete 3 / insert "the ": the shared "t" stays.
        #expect(fix == [Self.edit(2, "he ", epoch: 4)])
        mac.apply(fix, epoch: 4)
        #expect(mac.text == mac.pre + "the ")
        #expect(mac.problems.isEmpty, "\(mac.problems)")
        // The two-step form iOS can also produce: replace the word, then add the space.
        var t = TypingShadow()
        _ = t.update(to: "teh")
        #expect(t.update(to: "the") == [Self.edit(2, "he")])
        #expect(t.update(to: "the ") == [Self.edit(0, " ")])
    }

    @Test("emoji and Arabic grapheme clusters count as one character each",
          arguments: ["👍🏽", "👨‍👩‍👧‍👦", "🇸🇦", "e\u{301}", "مَ", "ﷺ", "🏳️‍🌈", "1️⃣"])
    func clusters(cluster: String) {
        var s = TypingShadow()
        _ = s.update(to: "hi " + cluster)
        #expect(s.update(to: "hi ") == [Self.edit(1, "")], "\(cluster.unicodeScalars.count) scalars, one character")
        _ = s.update(to: "hi " + cluster + cluster)
        #expect(s.update(to: "hi " + cluster + "x") == [Self.edit(1, "x")])
    }

    @Test("Arabic words delete by cluster")
    func arabic() {
        var s = TypingShadow()
        var mac = MacFieldModel()
        let word = "مَرْحَبًا"
        #expect(word.count == 5)
        mac.apply(s.update(to: word), epoch: 0)
        mac.apply(s.update(to: "مَرْحَبً"), epoch: 0)
        #expect(mac.text.hasSuffix("مَرْحَبً"))
        // An autocorrection that swaps the word for another.
        let fix = s.update(to: "مرحبا بك")
        #expect(fix.first?.delete == 4)
        mac.apply(fix, epoch: 0)
        #expect(mac.text == mac.pre + "مرحبا بك")
        #expect(mac.problems.isEmpty, "\(mac.problems)")
    }

    @Test("a mark that joins the last character replaces that character",
          arguments: [("e", "e\u{301}"), ("🇸", "🇸🇦"), ("👨", "👨‍👩"), ("👍", "👍🏽"), ("م", "مَ")])
    func joiningMarks(before: String, after: String) {
        var s = TypingShadow()
        var mac = MacFieldModel()
        mac.apply(s.update(to: "a" + before), epoch: 0)
        let e = s.update(to: "a" + after)
        #expect(e == [Self.edit(1, after)])
        mac.apply(e, epoch: 0)
        #expect(mac.text == mac.pre + "a" + after)
    }

    @Test("a reset epoch means no delete reaches past it")
    func resetEpoch() {
        var s = TypingShadow(epoch: 1)
        _ = s.update(to: "hello world")
        s.reset(epoch: 2)
        #expect(s.epoch == 2)
        #expect(s.text.isEmpty)
        #expect(s.deletableCount == 0)
        #expect(s.update(to: "") == [])
        #expect(s.update(to: "ab") == [Self.edit(0, "ab", epoch: 2)])
        // Only the two characters typed in epoch 2 can be deleted.
        #expect(s.update(to: "") == [Self.edit(2, "", epoch: 2)])
    }

    @Test("adopt records a change without sending it")
    func adopt() {
        var s = TypingShadow()
        _ = s.update(to: "hello")
        s.adopt("hell")
        #expect(s.text == "hell")
        #expect(s.update(to: "hello") == [Self.edit(0, "o")])
    }

    @Test("limitToCurrentWord: deletes inside the current word go through")
    func limitInsideWord() {
        var s = TypingShadow(limitToCurrentWord: true)
        _ = s.update(to: "hello wrld")
        #expect(s.deletableCount == 4)
        #expect(s.update(to: "hello world") == [Self.edit(3, "orld")])
        #expect(s.update(to: "hello wor") == [Self.edit(2, "")])
    }

    @Test("limitToCurrentWord: an edit reaching past the word becomes insert-only")
    func limitCrossingWord() {
        var s = TypingShadow(limitToCurrentWord: true)
        _ = s.update(to: "hello wrld")
        // Would delete all ten characters; only "wrld" is the current word, so nothing is deleted.
        #expect(s.update(to: "Hello world") == [Self.edit(0, "Hello world")])
        #expect(s.text == "Hello world")
    }

    @Test("limitToCurrentWord: a backspace over a trailing space is dropped (finding)")
    func limitTrailingSpace() {
        var s = TypingShadow(limitToCurrentWord: true)
        var mac = MacFieldModel()
        mac.limitToCurrentWord = true
        mac.apply(s.update(to: "hello "), epoch: 0)
        #expect(s.deletableCount == 0, "a trailing space ends the current word")
        // The field lost its space, but no edit is sent: the Mac keeps "hello ".
        #expect(s.update(to: "hello") == [])
        #expect(s.text == "hello")
        #expect(mac.text == mac.pre + "hello ")
        // iOS's double-space full stop has the same shape: "hello " becomes "hello. ", and the Mac gets "hello . ".
        var t = TypingShadow(limitToCurrentWord: true)
        _ = t.update(to: "hello ")
        #expect(t.update(to: "hello. ") == [Self.edit(0, ". ")])
    }

    @Test("limitToCurrentWord: after an insert-only edit, later deletes never reach text the Mac holds differently")
    func limitNoCorruptionAfterFallback() {
        var s = TypingShadow(limitToCurrentWord: true)
        var mac = MacFieldModel()
        mac.limitToCurrentWord = true
        mac.apply(s.update(to: "hello "), epoch: 0)
        mac.apply(s.update(to: "hello"), epoch: 0)      // dropped: the Mac still has "hello "
        mac.apply(s.update(to: "help"), epoch: 0)       // must not delete "o " on the Mac
        #expect(mac.problems.isEmpty, "\(mac.problems)")
        #expect(!mac.text.hasSuffix("hellp"), "the Mac text was corrupted: \(mac.text.debugDescription)")
        // After the fallback the edit is insert-only, so the Mac reads "hello p": extra text, never lost text.
        #expect(mac.text == mac.pre + "hello p")
        // Typing continues normally, and its own characters stay deletable.
        mac.apply(s.update(to: "helpful"), epoch: 0)
        mac.apply(s.update(to: "helpfu"), epoch: 0)
        #expect(mac.text == mac.pre + "hello pfu")
        #expect(mac.problems.isEmpty, "\(mac.problems)")
    }

    @Test("long inserts split under maxTextBytes without splitting a grapheme")
    func longInsertSplits() throws {
        var rng = SeededRandom(seed: 21)
        let pieces = ["a", "é", "e\u{301}", "👨‍👩‍👧‍👦", "🇸🇦", "مَ", "سلام", " ", "👍🏽", "\n"]
        var text = ""
        while text.utf8.count < 30_000 { text += pieces[Int.random(in: 0..<pieces.count, using: &rng)] }
        var s = TypingShadow(epoch: 3)
        _ = s.update(to: "xyz")
        let edits = s.update(to: "xy" + text)
        #expect(edits.count >= 30_000 / InputMessage.maxTextBytes)
        #expect(edits.first?.delete == 1)
        #expect(edits.dropFirst().allSatisfy { $0.delete == 0 })
        for e in edits {
            #expect(e.insert.utf8.count <= InputMessage.maxTextBytes)
            #expect(!e.insert.isEmpty)
            #expect(e.epoch == 3)
            let back = try InputMessage(decoding: InputMessage(seq: 0, touchTime: 0, event: e.inputEvent).encoded())
            #expect(back.event == e.inputEvent, "an edit must survive the wire unchanged")
        }
        #expect(edits.map(\.insert).joined() == text)
        // No piece boundary falls inside a grapheme: the pieces' characters add up to the whole.
        #expect(edits.map(\.insert.count).reduce(0, +) == text.count)
        var mac = MacFieldModel()
        mac.apply([Self.edit(0, "xyz", epoch: 3)], epoch: 3)
        mac.apply(edits, epoch: 3)
        #expect(mac.text == mac.pre + "xy" + text)
        #expect(mac.problems.isEmpty, "\(mac.problems)")
    }

    @Test("an insert of exactly maxTextBytes is one edit; one byte more is two")
    func splitBoundary() {
        var s = TypingShadow()
        #expect(s.update(to: String(repeating: "a", count: InputMessage.maxTextBytes)).count == 1)
        var t = TypingShadow()
        let e = t.update(to: String(repeating: "a", count: InputMessage.maxTextBytes) + "é")
        #expect(e.map(\.insert.utf8.count) == [InputMessage.maxTextBytes, 2])
    }

    @Test("a delete of more than 65,535 characters still deletes them all on the wire")
    func hugeDelete() {
        var s = TypingShadow()
        var mac = MacFieldModel()
        mac.apply(s.update(to: String(repeating: "a", count: 70_000)), epoch: 0)
        let edits = s.update(to: "b")
        #expect(edits.allSatisfy { $0.delete <= Int(UInt16.max) })
        #expect(edits.map(\.delete).reduce(0, +) == 70_000)
        mac.apply(edits, epoch: 0)
        #expect(mac.text == mac.pre + "b")
        #expect(mac.problems.isEmpty, "\(mac.problems.prefix(3))")
    }

    // MARK: Random sessions

    static let alphabet = ["a", "b", "t", "h", "e", " ", " ", "é", "\u{301}", "👍", "🏽", "🇸", "🇦", "\u{200D}", "👨",
                           "م", "َ", "سلام", "\n", "x", "ْ", "1️⃣"]

    /// Only whole clusters that start with a base character, so nothing typed can merge into the character before it.
    static let wholeClusters = ["a", "b", "t", "h", "e", " ", " ", "é", "e\u{301}", "👍🏽", "🇸🇦", "👨‍👩", "مَ", "سلام", "\n", "x", "1️⃣"]

    static func randomText(_ rng: inout SeededRandom, max: Int, from letters: [String]) -> String {
        (0..<Int.random(in: 1...max, using: &rng)).map { _ in letters[Int.random(in: 0..<letters.count, using: &rng)] }.joined()
    }

    /// One random change to the phone's field: typing, backspaces, a word replaced, a tail replaced.
    static func mutate(_ field: String, _ rng: inout SeededRandom, from letters: [String] = alphabet) -> String {
        var f = field
        switch Int.random(in: 0..<10, using: &rng) {
        case 0...3:
            f += randomText(&rng, max: 4, from: letters)
        case 4...5:
            f.removeLast(min(f.count, Int.random(in: 1...3, using: &rng)))
        case 6...7:
            let cut = f.lastIndex(where: { $0.isWhitespace }).map { f.index(after: $0) } ?? f.startIndex
            f = String(f[..<cut]) + randomText(&rng, max: 5, from: letters)
        default:
            f.removeLast(min(f.count, Int.random(in: 0...6, using: &rng)))
            f += randomText(&rng, max: 6, from: letters)
        }
        return f
    }

    @Test("random sessions: the Mac always reads what the phone's field reads, and deletes stay in the epoch",
          arguments: Array(UInt64(1)...40))
    func randomSessions(seed: UInt64) {
        var rng = SeededRandom(seed: seed)
        var s = TypingShadow(epoch: 0)
        var mac = MacFieldModel()
        var field = ""
        for _ in 0..<300 {
            if Int.random(in: 0..<40, using: &rng) == 0 {
                s.reset(epoch: s.epoch + 1)
                mac.newEpoch()
                field = ""
                continue
            }
            field = Self.mutate(field, &rng)
            mac.apply(s.update(to: field), epoch: s.epoch)
            #expect(s.text == field)
            #expect(mac.text == mac.pre + field, "seed \(seed)")
        }
        #expect(mac.problems.isEmpty, "seed \(seed): \(mac.problems.prefix(3))")
    }

    @Test("random sessions with limitToCurrentWord: no delete crosses a word or the epoch on the Mac",
          arguments: Array(UInt64(101)...140))
    func randomLimitedSessions(seed: UInt64) {
        var rng = SeededRandom(seed: seed)
        var s = TypingShadow(epoch: 0, limitToCurrentWord: true)
        var mac = MacFieldModel()
        mac.limitToCurrentWord = true
        var field = ""
        for _ in 0..<300 {
            if Int.random(in: 0..<40, using: &rng) == 0 {
                s.reset(epoch: s.epoch + 1)
                mac.newEpoch()
                field = ""
                continue
            }
            field = Self.mutate(field, &rng, from: Self.wholeClusters)
            mac.apply(s.update(to: field), epoch: s.epoch)
            // What the shadow still considers deletable is exactly what the Mac holds at the end of its field.
            let tail = String(s.text.suffix(s.deletableCount))
            #expect(mac.text.hasSuffix(tail), "seed \(seed): Mac \(mac.text.suffix(12).debugDescription), shadow tail \(tail.debugDescription)")
        }
        #expect(mac.problems.isEmpty, "seed \(seed): \(mac.problems.prefix(3))")
    }
}
