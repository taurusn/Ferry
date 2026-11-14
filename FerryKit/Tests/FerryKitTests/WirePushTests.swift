import Foundation
import Testing
@testable import FerryKit

@Suite("Wire: pushes sealed to the phone (PRD-code CODE-NOTE-2, spike S13)")
struct WirePushTests {
    private func alert() -> CodePushAlert {
        CodePushAlert(askID: "a1", digest: "d1", hostID: "h1", kind: .permission, account: "HUMAIN", sessionTitle: "Intake",
                      what: "Claude wants to remove files", command: "rm -rf build", whole: true, danger: "Removes files",
                      open: ["a1", "a0"], at: Date(timeIntervalSince1970: 1_794_000_000))
    }

    @Test("a box sealed by the Mac opens only with this phone's key and this Mac's key")
    func sealOpen() throws {
        let mac = NoiseKeyPair.generate(), phone = NoiseKeyPair.generate()
        let plain = try WireJSON.encode(alert())
        let (eph, box) = try PushSeal.seal(plain, to: phone.publicKey, from: mac)
        #expect(eph.count == 32)
        let back = try PushSeal.open(box, ephemeral: eph, phone: phone, macKey: mac.publicKey)
        #expect(try WireJSON.decode(CodePushAlert.self, from: back) == alert())
        // Another phone, another Mac, or one changed byte: nothing opens.
        #expect(throws: PushSeal.Failure.badBox) { try PushSeal.open(box, ephemeral: eph, phone: NoiseKeyPair.generate(), macKey: mac.publicKey) }
        #expect(throws: PushSeal.Failure.badBox) { try PushSeal.open(box, ephemeral: eph, phone: phone, macKey: NoiseKeyPair.generate().publicKey) }
        var bent = box
        bent[bent.count / 2] ^= 1
        #expect(throws: PushSeal.Failure.badBox) { try PushSeal.open(bent, ephemeral: eph, phone: phone, macKey: mac.publicKey) }
        // Someone with only the APNs key and the phone's public key cannot make a box the phone opens.
        let forger = NoiseKeyPair.generate()
        let (e2, b2) = try PushSeal.seal(plain, to: phone.publicKey, from: forger)
        #expect(throws: PushSeal.Failure.badBox) { try PushSeal.open(b2, ephemeral: e2, phone: phone, macKey: mac.publicKey) }
        #expect(throws: PushSeal.Failure.badKey) { try PushSeal.seal(plain, to: Data([1, 2, 3]), from: mac) }
    }

    @Test("each alert has its own fresh key")
    func fresh() throws {
        let mac = NoiseKeyPair.generate(), phone = NoiseKeyPair.generate()
        let a = try PushSeal.seal(Data("x".utf8), to: phone.publicKey, from: mac)
        let b = try PushSeal.seal(Data("x".utf8), to: phone.publicKey, from: mac)
        #expect(a.ephemeral != b.ephemeral && a.box != b.box)
    }

    @Test("the register command round trips, passes the lock, and a one-shot may send only Deny or Allow once")
    func commands() throws {
        let reg = Command.codePushRegister(CodePushRegistration(token: Data([9, 8]), publicKey: Data(repeating: 7, count: 32),
                                                                sandbox: true, topic: "com.hatim.ferry"))
        #expect(try WireJSON.decode(CommandEnvelope.self, from: try WireJSON.encode(CommandEnvelope(id: 1, command: reg))).command == reg)
        #expect(reg.isCode && reg.requiredPermission == .codeAnswer && reg.allowedWhileLocked && !reg.allowedForOneShot)
        func answer(_ d: CodeDecision) -> Command { .codeAnswer(CodeAnswer(askID: "a", digest: "d", decision: d)) }
        #expect(answer(.allowOnce).allowedForOneShot)
        #expect(answer(.deny(note: nil)).allowedForOneShot)
        #expect(answer(.deny(note: "  ")).allowedForOneShot)
        #expect(!answer(.deny(note: "use make")).allowedForOneShot)
        #expect(!answer(.allowAlways).allowedForOneShot)
        #expect(!answer(.allowAndAuto).allowedForOneShot)
        #expect(!answer(.answers(["q": "a"])).allowedForOneShot)
        #expect(!Command.codeSay(CodeSay(session: CodeSessionRef(account: "a", sessionID: "s"), text: "hi")).allowedForOneShot)
    }

    @Test("a command fits whole only when short")
    func fits() {
        #expect(CodePushAlert.fits("rm -rf build"))
        #expect(!CodePushAlert.fits(String(repeating: "a", count: CodePushAlert.wholeLimit + 1)))
        #expect(!CodePushAlert.fits(Array(repeating: "x", count: CodePushAlert.wholeLines + 1).joined(separator: "\n")))
    }
}

@Suite("Wire: the Live Activity's content (PRD-code CODE-ISL-1, 6, CODE-PROG-12)")
struct WireActivityTests {
    private func snap() -> CodeSnapshot {
        let t0 = Date(timeIntervalSince1970: 1_794_000_000)
        var working = CodeSessionInfo(account: "~/.claude-humain", sessionID: "w", title: "Client intake form", folder: "/x", branch: nil,
                                      kind: .background, place: "Background", state: .working, since: t0)
        working.progress = CodeProgress(done: 4, total: 8, workingSince: t0)
        let waiting = CodeSessionInfo(account: "~/.claude-personal", sessionID: "n", title: "Linen release", folder: "/y", branch: nil,
                                      kind: .interactive, place: "iTerm", state: .needsYou, since: t0.addingTimeInterval(60))
        let idle = CodeSessionInfo(account: "~/.claude-personal", sessionID: "i", title: "Old", folder: "/z", branch: nil,
                                   kind: .interactive, place: "iTerm", state: .idle, since: t0)
        let ask = CodeAsk(id: "a", digest: "d", account: "~/.claude-personal", sessionID: "n", sessionTitle: "Linen release", folder: "/y",
                          branch: nil, place: "iTerm", kind: .permission, tool: "Bash", what: "Claude wants to remove files",
                          input: CodeInput(kind: .command, text: "rm -rf build"), arrivedAt: t0)
        return CodeSnapshot(status: CodeStatus(hooks: .connected), sessions: [working, waiting, idle], asks: [ask], at: t0)
    }

    @Test("counts only by default: no titles and never a command; the waiting one first")
    func counts() throws {
        let now = Date(timeIntervalSince1970: 1_794_000_000 + 41 * 60)
        let names = ["~/.claude-humain": "HUMAIN", "~/.claude-personal": "Personal"]
        let s = CodeActivityState.from(snap(), accountName: { names[$0] ?? $0 }, words: { $0 == "~/.claude-personal" }, now: now)
        #expect(s.waiting == 1 && s.working == 1 && s.rows.count == 2)
        #expect(s.rows[0].mark == .waiting && s.rows[0].account == "Personal" && s.rows[0].title == "Linen release")
        #expect(s.rows[1].account == "HUMAIN" && s.rows[1].title == nil && s.rows[1].line == "step 4 of 8 · working 41 min")
        #expect(s.ask == "Claude wants to remove files" && s.askAccount == "Personal")
        let json = String(decoding: try JSONEncoder().encode(s), as: UTF8.self)
        #expect(!json.contains("rm -rf") && !json.contains("Client intake"))
        #expect(try JSONDecoder().decode(CodeActivityState.self, from: Data(json.utf8)) == s)
    }

    @Test("a sealed title crosses Apple's default JSON as ciphertext and opens only on its phone (2026-11-11)")
    func sealedTitle() throws {
        let mac = NoiseKeyPair.generate(), phone = NoiseKeyPair.generate()
        let (e, b) = try PushSeal.seal(Data("Client intake form".utf8), to: phone.publicKey, from: mac)
        let state = CodeActivityState(waiting: 0, working: 1, rows: [
            CodeActivityState.Row(mark: .working, account: "HUMAIN", title: nil, sealed: CodeActivityState.SealedText(e: e, b: b), line: "working 3 min"),
        ], heard: Date(timeIntervalSince1970: 1_794_000_000))
        let json = try JSONEncoder().encode(state)
        #expect(!String(decoding: json, as: UTF8.self).contains("Client intake"))
        let back = try JSONDecoder().decode(CodeActivityState.self, from: json)
        let sealed = try #require(back.rows.first?.sealed)
        let title = try PushSeal.open(sealed.b, ephemeral: sealed.e, phone: phone, macKey: mac.publicKey)
        #expect(String(decoding: title, as: UTF8.self) == "Client intake form")
        #expect(throws: PushSeal.Failure.badBox) { try PushSeal.open(sealed.b, ephemeral: sealed.e, phone: NoiseKeyPair.generate(), macKey: mac.publicKey) }
        // A Mac before 2026-11-11 sends rows without `sealed`: they still decode.
        let old = #"{"waiting":0,"working":1,"rows":[{"mark":"working","account":"HUMAIN","line":"3 min"}],"heard":800000000}"#
        #expect(try JSONDecoder().decode(CodeActivityState.self, from: Data(old.utf8)).rows.first?.sealed == nil)
    }
}
