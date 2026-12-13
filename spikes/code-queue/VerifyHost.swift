import Foundation
import FerryKit
@testable import Ferry_Host

@main struct VerifyHost {
    static func main() throws {
        let root = URL(fileURLWithPath: CommandLine.arguments[1])
        precondition(HostLane.dir?.path == root.path && root.lastPathComponent.hasPrefix("verify."))
        let account = ClaudeAccount(id: "test", folder: root, configDir: root.path, name: "test", canStart: false)
        let env = ClaudeEnvironment(claudePath: CommandLine.arguments[2], version: nil,
                                    environment: ["PATH": "/usr/bin:/bin", "FERRY_QUEUE_TEST": root.path], accounts: [account])
        let runner = CodeRunner {
            CodeRunner.Context(env: env, holds: { _ in false }, place: { _, _ in "Background" },
                               changed: { _ in }, note: { _, _ in preconditionFailure("private reply leaked into conversation") })
        }
        func send(_ name: String) -> CodeSay {
            let s = CodeSay(session: CodeSessionRef(account: account.id, sessionID: name), text: "identical", replyID: UUID())
            runner.say(s, owner: "a", changed: {}) { precondition($0 == .success(.done)) }
            return s
        }
        func wait(_ s: CodeSay, _ goal: CodeReply.State) throws {
            let deadline = Date().addingTimeInterval(10)
            repeat {
                if let r = runner.replies.snapshot(for: "a").first(where: { $0.id == s.replyID }) {
                    if r.state == goal { print(s.session.sessionID, goal.rawValue); return }
                    if r.state.final { throw CommandFailure(.failed, r.message ?? r.state.rawValue) }
                }
                Thread.sleep(forTimeInterval: 0.01)
            } while Date() < deadline
            throw CommandFailure(.failed, "Timed out waiting for " + goal.rawValue)
        }
        func count(_ name: String) -> Int {
            let text = try? String(contentsOf: root.appendingPathComponent("projects/test/" + name + ".jsonl"), encoding: .utf8)
            return text?.split(separator: "\n").count ?? 0
        }
        let hold = root.appendingPathComponent("held")
        try Data().write(to: hold)
        let a = send("held")
        try wait(a, .question)
        let b = send("held")
        try wait(b, .previous)
        precondition(!runner.replies.cancel(owner: "other", session: b.session, id: b.replyID))
        precondition(runner.replies.cancel(owner: "a", session: b.session, id: b.replyID))
        try wait(b, .cancelled)
        try wait(send("other"), .delivered)
        try FileManager.default.removeItem(at: hold)
        try wait(a, .delivered)
        let during = send("during")
        let stop = Date().addingTimeInterval(8)
        while !FileManager.default.fileExists(atPath: root.appendingPathComponent("during.pasted").path) {
            guard Date() < stop else { throw CommandFailure(.failed, "no paste") }
            Thread.sleep(forTimeInterval: 0.005)
        }
        precondition(runner.replies.cancel(owner: "a", session: during.session, id: during.replyID))
        try wait(during, .uncertain)
        try wait(send("absent"), .failed)
        try Data().write(to: root.appendingPathComponent("fail"))
        let lost = send("held")
        try wait(lost, .reconnecting)
        try wait(lost, .failed)
        precondition(count("held") == 1 && count("other") == 1 && count("during") == 0)
        print("Two Enter events across two sessions. Neither cancelled send was submitted.")
    }
}
