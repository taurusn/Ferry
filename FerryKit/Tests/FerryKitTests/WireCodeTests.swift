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

    @Test("Bring here, the command list and the quick controls: round trip and rules (lane rest)")
    func controls() throws {
        let ref = CodeSessionRef(account: "~/.claude-humain", sessionID: "s1")
        let all: [Command] = [.codeBringHere(ref), .codeCommands(ref),
                              .codeControl(CodeControl(session: ref, model: "sonnet", effort: "high", mode: "plan"))]
        for c in all {
            #expect(try WireJSON.decode(CommandEnvelope.self, from: try WireJSON.encode(CommandEnvelope(id: 9, command: c))).command == c)
            #expect(c.isCode && !c.codeLockable && !c.allowedWhileLocked)
        }
        #expect(!Command.codeCommands(ref).changesState && Command.codeCommands(ref).requiredPermission == .codeAnswer)
        #expect(Command.codeBringHere(ref).changesState && Command.codeBringHere(ref).requiredPermission == .codeSteer)
        #expect(Command.codeControl(CodeControl(session: ref)).requiredPermission == .codeSteer)
        let list = CodeCommandList(commands: [CodeSlashCommand(name: "clear", aliases: ["reset", "new"], hint: "[name]",
                                                                description: "Start a new conversation", source: .builtin)],
                                   models: [CodeModelOption(value: "haiku", displayName: "Haiku 5.5", efforts: ["low", "high"])],
                                   fromSession: true, at: Date(timeIntervalSince1970: 1_794_000_000))
        for r in [Reply(id: 1, result: .success(.codeCommands(list))),
                  Reply(id: 2, result: .success(.codeControlled(CodeControlled(said: "Set model to Haiku 5.5 for this session only", mode: "plan"))))] {
            #expect(try WireJSON.decode(Reply.self, from: try WireJSON.encode(r)) == r)
        }
    }

    @Test("progress rides on a session row, counts only what is counted, and an older Mac's row decodes")
    func progress() throws {
        var p = CodeProgress(step: "Wire the watchdog", done: 4, total: 8, nextVisible: "the island", reportedAt: Date(timeIntervalSince1970: 1_794_000_000),
                             added: 2, steps: [CodeStep(name: "Read the PRD", at: Date(timeIntervalSince1970: 1_793_999_000))],
                             contextTokens: 812_000, contextWindow: 1_000_000, watching: true, notice: "Quiet for 10 min")
        #expect(p.counted! == (4, 8))
        #expect(abs(p.contextShare! - 0.812) < 0.0001)
        p.done = nil
        p.tasksDone = 1; p.tasksTotal = 3
        #expect(p.counted! == (1, 3))
        p.tasksTotal = nil
        #expect(p.counted == nil)
        p.contextWindow = nil
        #expect(p.contextShare == nil)
        let row = CodeSessionInfo(account: "a", sessionID: "s", title: "t", folder: "/", branch: nil, kind: .background, place: "Background",
                                  state: .working, since: Date(timeIntervalSince1970: 1_794_000_000), progress: p)
        #expect(try WireJSON.decode(CodeSessionInfo.self, from: try WireJSON.encode(row)) == row)
        // A row from a Mac without progress has no key at all.
        var old = row
        old.progress = nil
        let json = String(decoding: try WireJSON.encode(old), as: UTF8.self)
        #expect(!json.contains("progress"))
        #expect(try WireJSON.decode(CodeSessionInfo.self, from: Data(json.utf8)).progress == nil)
    }

    @Test("palette matching like the terminal: start of a name or a word, aliases, : _ - ignored")
    func matching() {
        let clear = CodeSlashCommand(name: "clear", aliases: ["reset", "new"], description: "", source: .builtin)
        let skill = CodeSlashCommand(name: "obsidian-world", description: "", source: .user)
        let plugin = CodeSlashCommand(name: "vercel:deploy", description: "", source: .plugin)
        #expect(clear.match("/new") > 0)
        #expect(clear.match("cl") > clear.match("new"))
        #expect(skill.match("world") > 0 && skill.match("obsidianw") > 0 && skill.match("orld") == 0)
        #expect(plugin.match("deploy") > 0 && plugin.match("vercel") > 0 && plugin.match("ploy") == 0)
        #expect(clear.match("") > 0)
    }

    @Test("an answer's log word never carries its words (review rest R4)")
    func logWord() {
        let secret = "deploy the staging keys"
        let all: [CodeDecision] = [.allowOnce, .allowAlways, .allowAndAuto, .deny(note: nil), .deny(note: secret),
                                   .answers(["Which colour?": secret]), .approvePlan(mode: nil), .approvePlan(mode: "auto"),
                                   .keepPlanning(note: secret)]
        for d in all {
            #expect(!d.logWord.contains("deploy"))
            #expect(!d.logWord.contains("colour"))
        }
        #expect(CodeDecision.deny(note: secret).logWord == "denyWithNote")
        #expect(CodeDecision.answers(["a": "b", "c": "d"]).logWord == "answers(2)")
        // The words the logs used before this fix carried the note itself.
        #expect("\(CodeDecision.deny(note: secret))".contains("deploy"))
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
