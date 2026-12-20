import Foundation
import Testing
@testable import FerryKit

@Suite("Per-phone Claude replies")
struct CodeReplyTests {
    let ref = CodeSessionRef(account: "a", sessionID: "one")
    let other = CodeSessionRef(account: "a", sessionID: "two")
    let queue = CodeReplyQueue()

    func say(_ ref: CodeSessionRef? = nil, _ text: String = "same", photos: [String] = []) -> CodeSay {
        CodeSay(session: ref ?? self.ref, text: text, photos: photos, turnWait: true, replyID: UUID())
    }

    func take(_ s: CodeSay, owner: String = "phone", behind: Bool = false) throws -> CodeReplyTicket {
        guard case .accepted(let t) = queue.reserve(s, owner: owner, behind: behind, changed: {}) else {
            throw CommandFailure(.failed, "Admission failed")
        }
        return t
    }

    @Test func trackedWireAndLegacy() throws {
        let s = say()
        #expect(try WireJSON.decode(CodeSay.self, from: WireJSON.encode(s)) == s)
        let legacy = CodeSay(session: ref, text: "test")
        #expect(!String(decoding: try WireJSON.encode(legacy), as: UTF8.self).contains("replyID"))
        _ = try take(legacy)
        let t = try take(s)
        var snap = CodeSnapshot(status: CodeStatus(hooks: .connected), at: Date())
        snap.replies = queue.snapshot(for: "phone")
        #expect(snap.replies == [t.value])
        #expect(try WireJSON.decode(CodeSnapshot.self, from: WireJSON.encode(snap)) == snap)
        #expect(snap.forPhone(claude: false, codex: []).replies == nil)
        #expect(queue.snapshot(for: "unrelated").isEmpty)
        #expect(!queue.cancel(owner: "unrelated", session: ref, id: s.replyID))
        #expect(!queue.cancel(owner: "phone", session: other, id: s.replyID))
        #expect(queue.cancel(owner: "phone", session: ref, id: nil))
        #expect(!t.stopped)
        #expect(Command.codeCancelReply(ref, t.value.id).requiredPermission == .codeSteer)
        #expect(!Command.codeCancelReply(ref, t.value.id).allowedWhileLocked)
    }

    @Test func reasonsCanRepeatAndArriveOutOfOrder() throws {
        let s = say()
        let t = try take(s)
        var box = CodeOutbox<String>()
        box.prepare(s, photos: [])
        let initial = t.value
        for reason in [CodeReply.State.turn, .draft, .typing, .draft, .question, .unclear] {
            t.report(reason)
            box.apply([t.value])
            box.apply([initial])
            #expect(box.session(ref).first?.receipt.state == reason)
        }
        #expect(t.begin(.paste))
        #expect(t.begin(.enter))
        t.finish()
        t.report(.draft)
        t.finish(CommandFailure(.failed, "late"))
        #expect(t.value.state == .delivered)
        #expect(t.value.preview.isEmpty)
        box.apply([t.value])
        box.apply([initial])
        #expect(box.items.isEmpty)
    }

    @Test func duplicateIDCannotDispatchTwice() throws {
        let s = say()
        let t = try take(s)
        for _ in 0..<2 {
            guard case .duplicate = queue.reserve(s, owner: "phone", behind: true, changed: {}) else {
                Issue.record("admitted replay"); return
            }
            t.finish()
        }
        #expect(queue.snapshot(for: "phone").count == 1)
    }

    @Test func cancelBehindAndBeforeDispatch() throws {
        let t1 = try take(say())
        t1.report(.turn)
        let t2 = try take(say(), behind: true)
        let t3 = try take(say(other))
        #expect(t2.value.state == .previous)
        #expect(queue.cancel(owner: "phone", session: ref, id: t2.value.id))
        t2.report(.checking)
        #expect(!t2.begin(.probe))
        #expect(!t2.begin(.paste))
        #expect(!t2.begin(.enter))
        t2.finish()
        #expect(t2.value.state == .cancelled)
        #expect(t1.value.state == .turn)
        #expect(t3.begin(.paste))
        #expect(t3.begin(.enter))
        #expect(!t3.cancel())
        t3.finish()
        #expect(t3.value.state == .delivered)
    }

    @Test func cancelBetweenPastesOrBeforeEnter() throws {
        for stage in [CodeReplyTicket.Write.probe, .paste] {
            let t = try take(say())
            #expect(t.begin(stage))
            #expect(t.cancel())
            #expect(t.value.state == .stopping)
            #expect(!t.begin(.paste))
            #expect(!t.begin(.enter))
            t.finish(CommandFailure(.failed, "stopped"))
            #expect(t.value.state == .uncertain)
        }
    }

    @Test func raceCancelAgainstEnter() {
        for _ in 0..<300 {
            let t = CodeReplyTicket(say(), owner: "a", behind: false, changed: {})
            #expect(t.begin(.paste))
            DispatchQueue.concurrentPerform(iterations: 2) { i in
                if i == 0 { _ = t.cancel() } else { _ = t.begin(.enter) }
            }
            let state = t.value.state
            #expect(state == .stopping || state == .confirming)
            #expect(!t.begin(.enter))
            #expect(!t.cancel())
        }
    }

    @Test func backAndReconnectWithIdenticalTextAndAPhoto() throws {
        var box = CodeOutbox<String>()
        let a = say(), b = say(), photo = say(nil, "", photos: ["pic"])
        let first = try take(a), second = try take(b, behind: true), third = try take(photo, behind: true)
        for s in [a, b, photo] { box.prepare(s, photos: s.photos ?? []) }
        let rows = queue.snapshot(for: "phone")
        box.apply(rows)
        #expect(box.session(nil).isEmpty && box.session(other).isEmpty)
        #expect(box.session(ref).count == 3)
        second.finish(CommandFailure(.failed, "only this one"))
        first.finish()
        box.apply(queue.snapshot(for: "phone"))
        #expect(box.session(ref).map(\.id) == [second.value.id, third.value.id])
        #expect(box.items[0].receipt.message == "only this one")
        #expect(box.items[1].photos == ["pic"])
        #expect(box.items[1].text.isEmpty)
        box.dismiss(second.value.id)
        box.apply(rows)
        #expect(box.items.count == 1)
        var relaunched = CodeOutbox<String>()
        relaunched.apply(queue.snapshot(for: "phone"))
        #expect(relaunched.items.count == 1)
        #expect(relaunched.items[0].receipt.photos == 1)
        #expect(!relaunched.items[0].hasOriginal)
    }

    @Test func transportLossDoesNotInventDelivery() throws {
        var box = CodeOutbox<String>()
        let s = say()
        let t = try take(s)
        box.prepare(s, photos: [])
        box.apply([])
        #expect(box.items.first?.uploading == true)
        box.failed(t.value.id, message: "lost response", uncertain: true)
        #expect(box.items.first?.receipt.state == .uncertain)
        t.report(.turn)
        box.apply([t.value])
        box.failed(t.value.id, message: "late", uncertain: true)
        #expect(box.items.first?.receipt.state == .turn)
        box.apply([])
        #expect(box.items.first?.receipt.state == .uncertain)
        t.finish()
        box.apply([t.value])
        #expect(box.items.isEmpty)
    }

    @Test func attentionIsScopedToSessionAndPrioritizesUncertainDelivery() throws {
        let first = try take(say())
        let second = try take(say(), behind: true)
        let third = try take(say(other))
        var box = CodeOutbox<String>()
        first.report(.draft)
        box.apply(queue.snapshot(for: "phone"))
        #expect(box.attention(for: ref)?.receipt.state == .draft)
        #expect(box.attention(for: other)?.id == third.value.id)
        #expect(first.begin(.paste))
        first.finish(CommandFailure(.failed, "disconnected"))
        box.apply(queue.snapshot(for: "phone"))
        #expect(box.attention(for: ref)?.receipt.state == .uncertain)
        box.dismiss(first.value.id)
        #expect(box.attention(for: ref)?.id == second.value.id)
        #expect(second.cancel())
        box.apply(queue.snapshot(for: "phone"))
        #expect(box.attention(for: ref) == nil)
    }

    @Test func staleWaitCannotReplaceANewerReasonAfterDisconnect() throws {
        let ticket = try take(say())
        let old = ticket.value
        var box = CodeOutbox<String>()
        ticket.report(.draft)
        box.apply([ticket.value])
        box.apply([])
        box.apply([old])
        #expect(box.items.first?.receipt.state == .uncertain)
        box.apply([ticket.value])
        #expect(box.items.first?.receipt.state == .draft)
    }

    @Test func aFinalReceiptSeenFirstStillRetiresTheID() throws {
        let ticket = try take(say())
        ticket.report(.turn)
        let waiting = ticket.value
        ticket.finish()
        var box = CodeOutbox<String>()
        box.apply([ticket.value])
        box.apply([waiting])
        #expect(box.items.isEmpty)
    }

    @Test func backgroundQuestionIsDifferentFromAnUnavailableList() {
        var l = CodeReplyLookup()
        for expected in [CodeReplyLookup.Result.retry, .retry, .unavailable] {
            #expect(l.check(listRead: false, sameSession: false, asking: true, pasted: false) == expected)
        }
        #expect(l.check(listRead: true, sameSession: false, asking: true, pasted: false) == .ended)
        #expect(l.check(listRead: true, sameSession: true, asking: true, pasted: false) == .question)
        #expect(l.check(listRead: true, sameSession: true, asking: false, pasted: false) == .ready)
        #expect(l.check(listRead: false, sameSession: false, asking: false, pasted: true) == .uncertain)
        #expect(l.check(listRead: true, sameSession: false, asking: false, pasted: true) == .uncertain)
        #expect(l.check(listRead: true, sameSession: true, asking: true, pasted: true) == .uncertain)
    }

    @Test func narrowAndWidePrompts() throws {
        for width in [39, 120] {
            let rule = String(repeating: "─", count: width)
            func read(_ line: String, _ footer: String = "  ⏵⏵ auto mode on (shift+tab to") throws -> TerminalTyping.PromptBox {
                let s = [rule, line, rule, footer].joined(separator: "\n")
                guard case .prompt(let box) = TerminalTyping.read(s) else { throw CommandFailure(.failed, "no prompt") }
                return box
            }
            let suggestion = try read("❯ Try this")
            #expect(TerminalTyping.look(suggestion, knownDraft: nil, current: true) == .unclear)
            #expect(TerminalTyping.look(suggestion, knownDraft: nil, current: false) == .probe)
            #expect(TerminalTyping.look(suggestion, knownDraft: suggestion.lines, current: true) == .draft)
            #expect(TerminalTyping.look(suggestion, knownDraft: nil, knownSuggestion: suggestion.lines, current: true) == .unclear)
            #expect(try TerminalTyping.look(read("❯ Try this", "  ← for agents"), knownDraft: nil, current: true) == .empty)
            #expect(try TerminalTyping.look(read("! echo"), knownDraft: nil) == .draft)
            #expect(try TerminalTyping.look(read("❯ /co", "  ❯ /compact     Clear history"), knownDraft: nil) == .draft)
            var facts = TerminalTyping.HoldFacts(current: true, keyboardQuiet: 1)
            facts.unclear = true
            #expect(TerminalTyping.hold(facts) == .wait(.typing))
            facts.keyboardQuiet = 10
            #expect(TerminalTyping.hold(facts) == .wait(.unclear))
            facts.waited = 120
            #expect(TerminalTyping.hold(facts) == .fail(.unclear))
        }
    }
}
