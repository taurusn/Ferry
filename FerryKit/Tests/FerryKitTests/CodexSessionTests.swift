import Foundation
import Testing
@testable import FerryKit

@Suite struct CodexSessionTests {
    let ref = CodeSessionRef(account: CodeSessionRef.codexAccount, sessionID: "one")
    let prompt = #"{"timestamp":"2026-12-13T18:00:00.123Z","type":"event_msg","payload":{"type":"item_completed","item":{"type":"UserMessage","id":"u","content":[{"type":"text","text":"مرحبا"},{"type":"image","url":"omitted"}]}}}"#
    let reply = #"{"timestamp":"2026-12-13T18:00:01Z","type":"event_msg","payload":{"type":"item_completed","item":{"type":"AgentMessage","id":"a","content":[{"type":"Text","text":"Here"}]}}}"#

    @Test func partialWritesAndDuplicates() {
        var file = CodexRollout()
        for b in prompt.utf8 { file.append(Data([b])) }
        #expect(file.entries.isEmpty)
        file.append(Data("\n\(prompt)\n\(reply)\n".utf8))
        #expect(file.entries.map(\.text) == ["مرحبا", "Here"])
        #expect(file.entries.map(\.kind) == [.prompt, .reply])
        #expect(file.entries[0].time < file.entries[1].time)
        #expect(file.firstPrompt == "مرحبا")
    }

    @Test func imageOnlyEventsKeepCountAndHidePaths() throws {
        var file = CodexRollout()
        file.append(Data("""
        {"type":"event_msg","payload":{"type":"item_completed","item":{"type":"UserMessage","id":"img","content":[{"type":"localImage","path":"/private/one"},{"type":"image","url":"data:secret"}]}}}
        {"type":"event_msg","payload":{"type":"user_message","message":"","images":["data:secret"],"local_images":[]}}

        """.utf8))
        #expect(file.entries.map(\.images) == [2, 1])
        #expect(file.entries.allSatisfy { $0.text.isEmpty })
        #expect(file.firstPrompt == nil)
        file.append(Data((prompt + "\n").utf8))
        #expect(file.firstPrompt == "مرحبا")
        #expect(file.entries.last?.images == 1)
        let encoded = String(decoding: try WireJSON.encode(file.entries), as: UTF8.self)
        #expect(!encoded.contains("/private/one"))
        #expect(!encoded.contains("secret"))
    }

    @Test func codexPhotosNeedBothGrantsAndNeverClaudeSteer() throws {
        let photo = CodePhoto(session: ref, id: UUID().uuidString, jpeg: Data([255, 216, 255, 0]))
        let upload = Command.codePhoto(photo)
        #expect(upload.requiredPermission == [.codexRead, .codexReply])
        #expect(!upload.allowedForOneShot)
        #expect(!upload.allowedWhileLocked)
        #expect(!Permissions.code.isSuperset(of: upload.requiredPermission))
        #expect(!Permissions.codexRead.isSuperset(of: upload.requiredPermission))
        #expect(Command.openBulk.requiredPermission == .files)
        var claude = photo
        claude.session = CodeSessionRef(account: "claude", sessionID: "one")
        #expect(Command.codePhoto(claude).requiredPermission == .codeSteer)
        let say = CodeSay(session: ref, text: "", photos: [photo.id])
        #expect(try WireJSON.decode(CodeSay.self, from: WireJSON.encode(say)) == say)
    }

    @Test func skipPrivateAndRawItems() {
        var file = CodexRollout()
        let rows = [
            #"{"type":"response_item","payload":{"type":"message","role":"user","content":[{"type":"input_text","text":"instructions"}]}}"#,
            #"{"type":"event_msg","payload":{"type":"item_completed","item":{"type":"Reasoning","content":[{"type":"Text","text":"private"}]}}}"#,
            #"{"type":"event_msg","payload":{"type":"item_completed","item":{"type":"CommandExecution","content":[{"type":"Text","text":"raw"}]}}}"#,
            "malformed", reply,
        ]
        file.append(Data((rows.joined(separator: "\n") + "\n").utf8))
        #expect(file.entries.map(\.text) == ["Here"])
    }

    @Test func recoverAfterOversizedLine() {
        var file = CodexRollout()
        file.append(Data(repeating: 32, count: 1024 * 1024 + 1))
        file.append(Data("\(reply)\n\(prompt)\n".utf8))
        #expect(file.entries.map(\.id) == ["u"])
    }

    @Test func legacyEventsAndTurnState() {
        var file = CodexRollout()
        file.append(Data("""
        {"type":"event_msg","payload":{"type":"task_started"}}
        {"type":"event_msg","payload":{"type":"user_message","message":"Hello"}}

        """.utf8))
        #expect(file.state == .working)
        file.append(Data("""
        {"type":"event_msg","payload":{"type":"agent_message","message":"Hi"}}
        {"type":"event_msg","payload":{"type":"turn_aborted"}}

        """.utf8))
        #expect(file.entries.map(\.text) == ["Hello", "Hi"])
        #expect(file.state == .done)
    }

    @Test func waitingAndOfflineAreNotWritable() {
        for flag in ["waitingOnApproval", "waitingOnUserInput", "futureFlag"] {
            #expect(CodexRollout.status(["type": "active", "activeFlags": [flag]]) == .needsYou)
        }
        #expect(CodexRollout.status(["type": "notLoaded"]) == nil)
        #expect(CodexRollout.status(["type": "systemError"]) == .failed)
        #expect(CodexRollout.status(["type": "active", "activeFlags": []]) == .working)
        #expect(CodexRollout.status(["type": "idle"]) == .idle)
    }

    @Test func separateGrants() throws {
        #expect(!Permissions.code.contains(.codexRead))
        #expect(!Permissions.defaults.contains(.codexRead))
        #expect(Permissions.codexReply.normalizedForCode.isEmpty)
        #expect(Command.codeRead(ref, before: nil, limit: 1).requiredPermission == .codexRead)
        #expect(Command.codeFollow(ref).requiredPermission == .codexRead)
        #expect(Command.codeSay(CodeSay(session: ref, text: "hello")).requiredPermission == [.codexRead, .codexReply])
        var hello = Hello(role: .control, appVersion: "1", deviceName: "phone", deviceModel: "test")
        #expect(try WireJSON.decode(Hello.self, from: WireJSON.encode(hello)).supportsCodex == nil)
        hello.supportsCodex = true
        #expect(try WireJSON.decode(Hello.self, from: WireJSON.encode(hello)).supportsCodex == true)
    }

    @Test func noCrossProviderLeakage() throws {
        let account = CodeAccount(id: "~/.claude", name: "Default", canStart: true)
        let row = CodeSessionInfo(account: account.id, sessionID: "one", title: "Private", folder: "/work", branch: nil,
                                  kind: .interactive, place: "iTerm", state: .idle, since: Date())
        var codex = row
        codex.account = ref.account
        codex.title = "Codex"
        codex.codexCanReply = true
        let base = CodeSnapshot(status: CodeStatus(hooks: .noClaude, accounts: [account]), sessions: [row], at: Date())
        #expect(base.forPhone(claude: true, codex: nil) == base)
        #expect(base.forPhone(claude: false, codex: nil).sessions.isEmpty)
        let only = base.forPhone(claude: false, codex: [codex])
        #expect(only.status.accounts.map(\.canStart) == [false])
        #expect(only.sessions == [codex])
        #expect(!String(decoding: try WireJSON.encode(only), as: UTF8.self).contains("Private"))
        #expect(Set(base.forPhone(claude: true, codex: [codex]).sessions.map(\.id)).count == 2)
    }
}
