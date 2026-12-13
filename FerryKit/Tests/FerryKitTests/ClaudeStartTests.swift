import Foundation
import Testing
@testable import FerryKit

/// New session (lane new-session, spike S17 `docs/spikes/code-s17-new.md`, Claude Code 2.1.330). The terminal captures
/// in `Resources/s17` are what `claude --bg` drew in a pseudo-terminal (`spikes/code-new/pty_bg.py`): the trust dialog
/// for a folder and for the home folder (four directory names in the home one replaced), and a start in a trusted
/// folder. The refusal lines are the exact stderr of the hand runs (`spikes/code-new/out/hand-*.json`).
@Suite("Claude Code starts: launch, output, refusals, folders (S17)")
struct ClaudeStartTests {
    let home = "/Users/hatim"

    private func capture(_ name: String) throws -> Data {
        let url = try #require(Bundle.module.url(forResource: name, withExtension: "raw", subdirectory: "s17"))
        return try Data(contentsOf: url)
    }

    private func folder(_ path: String, _ account: String, _ age: TimeInterval, trusted: Bool?, by: [String]? = nil) -> CodeFolder {
        CodeFolder(path: path, account: account, lastUsed: Date(timeIntervalSince1970: 1_800_000_000 - age), trusted: trusted, trustedBy: by)
    }

    // MARK: The launch

    @Test("how careful maps to Claude Code's flags; Skip is his own launch")
    func careFlags() {
        #expect(ClaudeStart.careFlags(.skip) == ["--dangerously-skip-permissions"])
        #expect(ClaudeStart.careFlags(.auto) == ["--permission-mode", "auto"])
        #expect(ClaudeStart.careFlags(.askFirst) == ["--permission-mode", "default"])
        #expect(ClaudeStart.careFlags(.planFirst) == ["--permission-mode", "plan"])
    }

    @Test("a new session's arguments: background, care, Chrome, model, name, test extras, the prompt last")
    func newArguments() {
        let n = CodeNewSession(account: "~/.claude-personal", folder: "~", prompt: "Reply with the single word fig.", name: " fig ",
                               model: "haiku", care: .skip)
        #expect(ClaudeStart.arguments(n, extra: ["--settings", "{}"]) ==
                ["--bg", "--dangerously-skip-permissions", "--chrome", "--model", "haiku", "--name", "fig", "--settings", "{}",
                 "Reply with the single word fig."])
        let bare = CodeNewSession(account: "a", folder: "f", prompt: "  -v tests  ", name: "  ", model: "", care: .planFirst)
        // A prompt that starts with "-" would read as a flag; an empty name or model is left out.
        #expect(ClaudeStart.arguments(bare) == ["--bg", "--permission-mode", "plan", "--chrome", " -v tests"])
    }

    @Test("a resume runs with the account's own launch")
    func resumeArguments() {
        #expect(ClaudeStart.resumeArguments("2bf08d67-aaaa", extra: ["--x"]) ==
                ["--bg", "--resume", "2bf08d67-aaaa", "--dangerously-skip-permissions", "--chrome", "--x"])
    }

    @Test("a session still in the background list resumes with no flags: flags would start a copy (2.1.330, S17)")
    func resumeBackgroundRow() {
        // 14:09:51: `--bg --resume dd5280c7… <flags>` printed "note: background session dd5280c7 keeps its own saved
        // options, so the flags you passed started a copy as 192f91ac"; with no flags it "woke session dd5280c7 with its
        // saved options" (14:10:13).
        #expect(ClaudeStart.resumeArguments("dd5280c7-47f6", backgroundRow: true, extra: ["--settings", "{}"]) ==
                ["--bg", "--resume", "dd5280c7-47f6"])
        #expect(ClaudeStart.resumeArguments("dd5280c7-47f6", backgroundRow: false, extra: ["--x"]) ==
                ["--bg", "--resume", "dd5280c7-47f6", "--dangerously-skip-permissions", "--chrome", "--x"])
    }

    @Test("Answer at the Mac: the same launch as one shell line, every word quoted")
    func shellLine() {
        let line = ClaudeStart.shellLine(claude: "/Users/h/.local/bin/claude", configDir: "/Users/h/.claude-personal",
                                         folder: "/Users/h/My Work", arguments: ["--bg", "--chrome", "it's done؟ نعم"])
        #expect(line == "cd '/Users/h/My Work' && CLAUDE_CONFIG_DIR='/Users/h/.claude-personal' '/Users/h/.local/bin/claude' '--bg' '--chrome' 'it'\\''s done؟ نعم'")
        let plain = ClaudeStart.shellLine(claude: "/c", configDir: nil, folder: "/f", arguments: ["--bg"])
        #expect(plain == "cd '/f' && '/c' '--bg'")
    }

    // MARK: What it printed

    @Test("a start in a trusted folder, in a terminal: its background id, colour codes and all")
    func startedInTerminal() throws {
        let text = ClaudeStart.plainText(try capture("started"))
        #expect(text.contains("backgrounded · 1f70d035 · ferry-new-pty-humain-plain"))
        #expect(ClaudeStart.backgroundID(text) == "1f70d035")
        #expect(ClaudeStart.question(onScreen: text) == nil)
    }

    @Test("a start with pipes: the background id from stdout (2.1.330, unchanged since S8)")
    func startedWithPipes() {
        let out = "backgrounded · 2a1cea4a · ferry-new-humain-plain-skip\n  claude agents             list sessions\n  claude stop 2a1cea4a      stop this session\n"
        #expect(ClaudeStart.backgroundID(out) == "2a1cea4a")
        #expect(ClaudeStart.backgroundID("backgrounded • f7c33593") == "f7c33593")
        #expect(ClaudeStart.backgroundID("backgrounded · not-hex · x") == nil)
        #expect(ClaudeStart.backgroundID("Starting background service…") == nil)
    }

    @Test("the trust dialog for a folder is recognised from Claude Code's own words")
    func trustDialog() throws {
        let text = ClaudeStart.plainText(try capture("trust-folder"))
        #expect(text.contains("Yes, I trust this folder"))
        #expect(text.contains("/Users/hatim/Desktop/.ferry-new/plain"))
        #expect(text.contains("Quick safety check: Is this a project you created or one you trust?"))
        #expect(ClaudeStart.question(onScreen: text) == .trust)
        #expect(ClaudeStart.backgroundID(text) == nil)
    }

    @Test("the trust dialog for the home folder says its Yes lasts one session")
    func homeDialog() throws {
        let text = ClaudeStart.plainText(try capture("trust-home"))
        #expect(text.contains("This is your home folder, so Yes"))
        #expect(ClaudeStart.question(onScreen: text) == .home)
    }

    @Test("a screen with no dialog asks nothing")
    func noQuestion() {
        #expect(ClaudeStart.question(onScreen: "") == nil)
        #expect(ClaudeStart.question(onScreen: "Starting background service…") == nil)
    }

    // MARK: Refusals with no terminal, and their words

    @Test("Claude Code's refusals are told apart (exact stderr of the hand runs)")
    func refusals() {
        #expect(ClaudeStart.refusal("Workspace not trusted. The home directory is trusted one session at a time — start this from an interactive terminal there, or from a project directory.\n") == .home)
        #expect(ClaudeStart.refusal("Workspace not trusted. Run `claude` in /Users/hatim/Desktop/.ferry-new/plain once and accept the trust prompt, then retry.\n") == .notTrusted)
        #expect(ClaudeStart.refusal("--bg with bypassPermissions requires accepting the disclaimer first. Acceptance is kept in your user settings, which this launch does not read. Launch again with user settings on.\n") == .disclaimer)
        #expect(ClaudeStart.refusal("Starting background service…\nError: the model is not available\n") == .other("Error: the model is not available"))
        #expect(ClaudeStart.refusal("") == nil)
        #expect(ClaudeStart.refusal("Starting background service…\n") == nil)
    }

    @Test("every refusal names Claude Code's reason and where to answer; no bare failure")
    func sentences() {
        #expect(ClaudeStart.sentence(.notTrusted, account: "Personal")
                == "Personal has not trusted this folder yet, so Claude Code asks you first. Answer it at the Mac: Ferry Host's menu has Answer at the Mac.")
        #expect(ClaudeStart.sentence(.home, account: "HUMAIN")
                == "Claude Code asks about the home folder at every start, so HUMAIN needs your answer first. Answer it at the Mac: Ferry Host's menu has Answer at the Mac.")
        #expect(ClaudeStart.sentence(.disclaimer, account: "HUMAIN")
                == "Claude Code wants you to accept its warning about skipping permissions first. Answer it at the Mac: Ferry Host's menu has Answer at the Mac. Or pick Auto or Ask first.")
        #expect(ClaudeStart.sentence(.other("Error: the model is not available"), account: "HUMAIN")
                == "Claude Code did not start the session. It said: Error: the model is not available")
        #expect(ClaudeStart.silentSentence(exit: 1) == "Claude Code ended (exit 1) without starting the session and gave no reason.")
        #expect(ClaudeStart.goneSentence(folder: "/Users/hatim/Desktop/.ferry-c1") == ".ferry-c1 is no longer on the Mac. Pick another folder.")
    }

    @Test("a start that ended without a session: the reason, whether it needs his answer, and a timeout told as one (self-review F17)")
    func noSession() {
        let home = ClaudeStart.noSession(exit: 1, output: "Workspace not trusted. The home directory is trusted one session at a time — start this from an interactive terminal there, or from a project directory.\n", account: "Personal")
        #expect(home.needsAnswer)
        #expect(home.sentence == ClaudeStart.sentence(.home, account: "Personal"))
        let other = ClaudeStart.noSession(exit: 1, output: "Error: the model is not available\n", account: "HUMAIN")
        #expect(!other.needsAnswer)
        #expect(other.sentence == "Claude Code did not start the session. It said: Error: the model is not available")
        // CodeLaunch.run gives -2 when `claude --bg` did not end within its 30 s: not an exit code.
        let slow = ClaudeStart.noSession(exit: -2, output: "Starting background service…\n", account: "HUMAIN")
        #expect(!slow.needsAnswer)
        #expect(slow.sentence == "Claude Code did not finish starting within 30 seconds. Look in agent view at the Mac before you start it again.")
        #expect(ClaudeStart.noSession(exit: 3, output: "", account: "HUMAIN").sentence == ClaudeStart.silentSentence(exit: 3))
    }

    @Test("the phone waits longer than the Mac does for a start")
    func waits() {
        #expect(ClaudeStart.phoneWait > ClaudeStart.macWait)
    }

    // MARK: Folders (CODE-NEW-5)

    @Test("Ferry's own test folders are told apart from his projects")
    func testFolders() {
        for p in ["/Users/hatim/Desktop/.ferry-c1", "/Users/hatim/Desktop/.ferry-real/k2", "/Users/hatim/Desktop/.ferry-new/plain",
                  "/Users/hatim/Desktop/ferry/spikes/code-term/ws-probe", "/Users/hatim/Desktop/ferry/build/busy/ws-live",
                  "/Users/hatim/Desktop/ferry/spikes/code-ws/k",
                  "/private/var/folders/jz/5ypmvgb554l1lxbn46btmvbh0000gn/T/steer-spike-cdbpr744", "/tmp/x", "/private/tmp/y"] {
            #expect(ClaudeStart.isTestFolder(p, home: home), "\(p)")
        }
        for p in ["/Users/hatim", "/Users/hatim/Desktop", "/Users/hatim/Desktop/ferry", "/Users/hatim/Desktop/ferry/docs",
                  "/Users/hatim/Desktop/Humain/Projects/onto/agent-test", "/Users/hatim/Desktop/voice/var/spike-brain",
                  "/Users/hatim/Desktop/.ferryish", "/Users/hatim/.claude/projects/-Users-hatim"] {
            #expect(!ClaudeStart.isTestFolder(p, home: home), "\(p)")
        }
    }

    @Test("trust per account: the Mac's list when it sent one, else the row's own account")
    func trustPerAccount() {
        let both = folder("/Users/hatim/Desktop", "~/.claude-humain", 0, trusted: true, by: ["~/.claude-humain"])
        #expect(ClaudeStart.trusts("~/.claude-humain", both) == true)
        #expect(ClaudeStart.trusts("~/.claude-personal", both) == false)
        let old = folder("/Users/hatim/Desktop", "~/.claude-humain", 0, trusted: true)
        #expect(ClaudeStart.trusts("~/.claude-humain", old) == true)
        #expect(ClaudeStart.trusts("~/.claude-personal", old) == nil)
    }

    @Test("Personal starts in the home folder, his launch; HUMAIN in its newest trusted project")
    func defaults() {
        let p = "~/.claude-personal", h = "~/.claude-humain"
        let personal = [
            folder(home, p, 10, trusted: false, by: []),
            folder("/Users/hatim/Desktop/voice/var/spike-brain", p, 20, trusted: false, by: []),
            folder("/private/var/folders/jz/x/T/steer-spike", p, 30, trusted: false, by: []),
        ]
        #expect(ClaudeStart.defaultFolder(personal, account: p, home: home, canAnswer: true) == home)
        // A phone that cannot show Claude Code's question gets no folder that would only be refused.
        #expect(ClaudeStart.defaultFolder(personal, account: p, home: home, canAnswer: false) == nil)
        let humain = [
            folder(home, h, 1, trusted: false, by: []),
            folder("/Users/hatim/Desktop/.ferry-new/plain", h, 2, trusted: true, by: [h]),
            folder("/Users/hatim/Desktop/ferry/spikes/code-term/ws-probe", h, 3, trusted: false, by: []),
            folder("/Users/hatim/Desktop/voice/docs/spikes/claude", h, 4, trusted: false, by: []),
            folder("/Users/hatim/Desktop/Humain/Projects/onto/film/story-helpdesk/run", h, 5, trusted: true, by: [h]),
            folder("/Users/hatim/Desktop", h, 6, trusted: true, by: [h]),
        ]
        #expect(ClaudeStart.defaultFolder(humain, account: h, home: home, canAnswer: true)
                == "/Users/hatim/Desktop/Humain/Projects/onto/film/story-helpdesk/run")
        #expect(ClaudeStart.defaultFolder(humain, account: h, home: home, canAnswer: false)
                == "/Users/hatim/Desktop/Humain/Projects/onto/film/story-helpdesk/run")
        #expect(ClaudeStart.defaultFolder([], account: h, home: home, canAnswer: true) == nil)
    }

    // MARK: The wire

    private func roundTrip<T: Codable & Equatable>(_ v: T) throws -> T {
        try WireJSON.decode(T.self, from: try WireJSON.encode(v))
    }

    @Test("a start in a terminal, its question and its end round trip; it needs Terminal and is never lockable")
    func wire() throws {
        let n = CodeNewSession(account: "~/.claude-personal", folder: "~", prompt: "fig", care: .skip)
        let size = CodeTermSize(cols: 58, rows: 30)
        for c in [Command.codeStartIn(CodeStartIn(new: n, size: size)),
                  .codeStartIn(CodeStartIn(resume: CodeSessionRef(account: "~/.claude-humain", sessionID: "s1"), size: size))] {
            #expect(try roundTrip(CommandEnvelope(id: 7, command: c)).command == c)
            #expect(c.isCode)
            #expect(c.changesState)
            #expect(!c.codeLockable)
            #expect(!c.allowedForOneShot)
            #expect(!c.allowedWhileLocked)
            #expect(c.requiredPermission == .codeTerminal)
        }
        let asks = ReplyValue.codeStartAsks(CodeStartAsks(terminal: CodeTermOpened(id: 3, backgroundID: "", size: size), question: .home,
                                                          account: "~/.claude-personal", folder: "/Users/hatim"))
        #expect(try roundTrip(Reply(id: 7, result: .success(asks))).result == .success(asks))
        let started = CodeStarted(session: CodeSessionRef(account: "~/.claude-personal", sessionID: "s2"), backgroundID: "1f70d035",
                                  permissionMode: "bypassPermissions")
        for e in [HostEvent.codeStartDone(CodeStartDone(terminalID: 3, started: started, message: nil)),
                  .codeStartDone(CodeStartDone(terminalID: 3, started: nil, message: "Nothing was started."))] {
            #expect(try roundTrip(e) == e)
        }
    }

    @Test("trustedBy is optional both ways: an older phone reads the new folder, a new phone reads the old one")
    func folderCompat() throws {
        struct OldFolder: Codable { var path: String; var account: String; var lastUsed: Date; var trusted: Bool? }
        let new = CodeFolder(path: "/Users/hatim/Desktop", account: "~/.claude-humain", lastUsed: Date(timeIntervalSince1970: 1_800_000_000),
                             trusted: true, trustedBy: ["~/.claude-humain"])
        let old = try WireJSON.decode(OldFolder.self, from: try WireJSON.encode(new))
        #expect(old.trusted == true)
        let back = try WireJSON.decode(CodeFolder.self, from: try WireJSON.encode(old))
        #expect(back.trustedBy == nil)
        #expect(try roundTrip(new) == new)
    }
}
