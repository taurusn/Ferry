import Foundation
import Testing
@testable import FerryKit

@Suite("Wire: Ferry Code messages, the grant and what needs Steer (PRD-code)")
struct WireCodeTests {
    private func sampleAsk() -> CodeAsk {
        CodeAsk(id: "a1", digest: "d1", account: "~/.claude-humain", sessionID: "s1", sessionTitle: "Intake form review",
                folder: "/Users/x/client-portal", branch: "main", place: "iTerm", kind: .question, tool: "AskUserQuestion",
                what: "Claude is asking", questions: [
                    CodeQuestion(question: "Which colour?", header: "Colour",
                                 options: [.init(label: "Red", description: "warm"), .init(label: "Blue")], multiSelect: false),
                    CodeQuestion(question: "Which sizes?", header: nil,
                                 options: [.init(label: "S"), .init(label: "M"), .init(label: "L")], multiSelect: true),
                ], arrivedAt: Date(timeIntervalSince1970: 1_794_000_000))
    }

    @Test("a snapshot with every part round trips through the wire")
    func snapshotRoundTrip() throws {
        var perm = sampleAsk()
        perm.kind = .permission
        perm.tool = "Bash"
        perm.input = CodeInput(kind: .command, text: "rm -rf \"$BUILD_DIR\"/*")
        perm.blocksAt = Date(timeIntervalSince1970: 1_794_000_120)
        var edit = sampleAsk()
        edit.kind = .permission
        edit.input = CodeInput(kind: .diff, text: "+1 −1", path: "a.txt", lines: [.init(.removed, "old"), .init(.added, "new")])
        let snap = CodeSnapshot(
            status: CodeStatus(hooks: .connected, claudeVersion: "2.1.322",
                               accounts: [CodeAccount(id: "~/.claude-humain", name: "HUMAIN", plan: "Claude Team", canStart: true)]),
            sessions: [CodeSessionInfo(account: "~/.claude-humain", sessionID: "s1", title: "Intake form review",
                                       folder: "/Users/x/client-portal", branch: "main", kind: .interactive, place: "iTerm",
                                       state: .needsYou, waitingFor: "permission prompt", since: Date(timeIntervalSince1970: 1_794_000_000))],
            asks: [sampleAsk(), perm, edit],
            withdrawn: [CodeWithdrawal(askID: "a0", reason: .answeredOnMac, outcome: .denied, at: Date(timeIntervalSince1970: 1_794_000_010))],
            at: Date(timeIntervalSince1970: 1_794_000_011))
        let event = HostEvent.code(snap)
        let back = try WireJSON.decode(HostEvent.self, from: try WireJSON.encode(event))
        #expect(back == event)
        let reply = Reply(id: 7, result: .success(.code(snap)))
        #expect(try WireJSON.decode(Reply.self, from: try WireJSON.encode(reply)) == reply)
    }

    @Test("code commands round trip and keep their rules")
    func commands() throws {
        let answer = Command.codeAnswer(CodeAnswer(askID: "a1", digest: "d1", decision: .deny(note: "use make test")))
        #expect(try WireJSON.decode(CommandEnvelope.self, from: try WireJSON.encode(CommandEnvelope(id: 3, command: answer))).command == answer)
        #expect(answer.changesState)
        #expect(!Command.codeWatch(true).changesState)
        #expect(answer.isCode && Command.codeWatch(false).isCode && !Command.systemStatus.isCode)
        #expect(answer.requiredPermission == .codeAnswer)
        // A note is the phone's own words: never through the locked-Mac switch.
        #expect(!answer.codeLockable)
        #expect(Command.codeAnswer(CodeAnswer(askID: "a", digest: "d", decision: .deny(note: nil))).codeLockable)
        #expect(Command.codeAnswer(CodeAnswer(askID: "a", digest: "d", decision: .allowOnce)).codeLockable)
        #expect(!Command.codeAnswer(CodeAnswer(askID: "a", digest: "d", decision: .allowAlways)).codeLockable)
        #expect(!Command.codeWatch(true).allowedWhileLocked)
    }

    @Test("what needs Steer: free words, rules, modes; never Claude Code's own choices")
    func steer() {
        let qs = sampleAsk().questions
        #expect(!CodeDecision.allowOnce.needsSteer())
        #expect(!CodeDecision.deny(note: nil).needsSteer())
        #expect(!CodeDecision.deny(note: "  \n").needsSteer())
        #expect(CodeDecision.deny(note: "run make test instead").needsSteer())
        #expect(CodeDecision.allowAlways.needsSteer())
        #expect(CodeDecision.allowAndAuto.needsSteer())
        #expect(!CodeDecision.approvePlan(mode: nil).needsSteer())
        #expect(CodeDecision.approvePlan(mode: "acceptEdits").needsSteer())
        #expect(CodeDecision.keepPlanning(note: "smaller").needsSteer())
        #expect(!CodeDecision.answers(["Which colour?": "Blue", "Which sizes?": "S, L"]).needsSteer(offered: qs))
        #expect(CodeDecision.answers(["Which colour?": "Green"]).needsSteer(offered: qs))
        #expect(CodeDecision.answers(["Which sizes?": "S, XL"]).needsSteer(offered: qs))
        // A question that was never asked is never Claude Code's own choice.
        #expect(CodeDecision.answers(["Something else?": "Red"]).needsSteer(offered: qs))
    }

    @Test("the Claude Code grant: names on the wire, Terminal needs Steer, Steer needs Answer")
    func grant() throws {
        let p: Permissions = [.input, .codeAnswer, .codeSteer, .codeWhileLocked]
        let json = try WireJSON.encode(p)
        #expect(String(decoding: json, as: UTF8.self) == #"["input","codeAnswer","codeSteer","codeWhileLocked"]"#)
        #expect(try WireJSON.decode(Permissions.self, from: json) == p)
        // An older Mac's list without the new names still decodes.
        #expect(try WireJSON.decode(Permissions.self, from: Data(#"["input","media"]"#.utf8)) == [.input, .media])
        #expect(!Permissions.defaults.contains(.codeAnswer))
        #expect(Permissions([.codeSteer, .codeTerminal]).normalizedForCode == [])
        #expect(Permissions([.codeAnswer, .codeTerminal]).normalizedForCode == [.codeAnswer])
        #expect(Permissions([.codeAnswer, .codeSteer, .codeTerminal]).normalizedForCode == [.codeAnswer, .codeSteer, .codeTerminal])
    }

    @Test("a welcome from an older Mac has no features, and a newer one lists code")
    func features() throws {
        let w = Welcome(hostID: "h", hostName: "Mac", hostModel: "Mac16,12", osVersion: "26.5", sessionID: Data([1]),
                        permissions: [], capabilities: Capabilities(), locked: false, paused: false, displays: [],
                        channelTokens: [:], hostTime: 1, features: [codeFeature])
        let back = try WireJSON.decode(Welcome.self, from: try WireJSON.encode(w))
        #expect(back.features == ["code"])
        var old = try JSONSerialization.jsonObject(with: try WireJSON.encode(w)) as! [String: Any]
        old["features"] = nil
        let oldBack = try WireJSON.decode(Welcome.self, from: try JSONSerialization.data(withJSONObject: old))
        #expect(oldBack.features == nil)
    }
}
