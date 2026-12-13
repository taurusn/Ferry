import Foundation
import Testing
@testable import FerryKit
#if canImport(Carbon)
import Carbon.HIToolbox
#endif

@Suite("Wire commands, replies and events")
struct WireCommandsTests {
    static let screen = ScreenRequest(display: 2, region: NormalizedRect(x: 0.25, y: 0.5, width: 0.5, height: 0.25),
                                      maxWidth: 2556, maxHeight: 1179, quality: .sharp)

    /// Every Command case at least once. `caseName` is an exhaustive switch: a new case fails to compile until
    /// it is named there, and `everyCommandIsSampled` then fails until it has a sample here.
    static let commands: [Command] = [
        .media(.playPause), .media(.next), .media(.previous),
        .getVolume, .setVolume(0.35), .setVolume(0), .setVolume(1),
        .stepVolume(up: true), .stepVolume(up: false),
        .setMuted(true), .setOutputDevice(id: 77), .listOutputDevices,
        .stepBrightness(up: false), .nowPlaying,
        .listRunningApps, .listInstalledApps,
        .activateApp(bundleID: "com.apple.Safari"), .hideApp(bundleID: "com.apple.Notes"),
        .quitApp(bundleID: "com.apple.TextEdit"), .forceQuitApp(bundleID: "com.example.hung"),
        .launchApp(bundleID: "com.apple.Terminal"), .appIcon(bundleID: "com.apple.Music", size: 128),
        .openURL("https://example.com/a?b=c&d=é"),
        .power(.lock), .power(.displayOff), .power(.sleep), .power(.restart), .power(.shutDown),
        .keepAwake(true), .systemStatus,
        .listShortcuts, .runShortcut(id: "abc", input: nil), .runShortcut(id: "def", input: "مرحبا"),
        .cancel(requestID: 42),
        .pasteToMac(.text("hello")), .pasteToMac(.url("https://x.y")), .pasteToMac(.png(Data([0x89, 0x50, 0x4E, 0x47]))),
        .copyFromMac,
        .keyboardClosed(fieldID: "pid:123/AXTextField/7"),
        .setPasteApps(["com.example.java", "com.microsoft.rdc"]),
        .openBulk,
        .startScreen(screen), .startScreen(ScreenRequest(display: 1, maxWidth: 100, maxHeight: 100)),
        .updateScreen(screen), .stopScreen, .requestKeyframe,
        .takeOver,
        .codeWatch(true), .codeWatch(false),
        .codeAnswer(CodeAnswer(askID: "a", digest: "d", decision: .allowOnce)),
        .codeAnswer(CodeAnswer(askID: "a", digest: "d", decision: .answers(["Which?": "Blue, Red"]))),
        .codeAnswer(CodeAnswer(askID: "a", digest: "d", decision: .approvePlan(mode: "acceptEdits"))),
        .codeRead(CodeSessionRef(account: "~/.claude-humain", sessionID: "s1"), before: nil, limit: 200), .codeRead(CodeSessionRef(account: "~/.claude-humain", sessionID: "s1"), before: "u1", limit: 50),
        .codeFollow(CodeSessionRef(account: "~/.claude-humain", sessionID: "s1")), .codeFollow(nil),
        .codeSay(CodeSay(session: CodeSessionRef(account: "~/.claude-humain", sessionID: "s1"), text: "and make the tests pass")),
        .codeSay(CodeSay(session: CodeSessionRef(account: "~/.claude-humain", sessionID: "s1"), text: "", photos: ["0F6B5C2E-6C7A-4F7E-9D2B-3B1A2C4D5E6F"])),
        .codePhoto(CodePhoto(session: CodeSessionRef(account: "~/.claude-humain", sessionID: "s1"), id: "0F6B5C2E-6C7A-4F7E-9D2B-3B1A2C4D5E6F", jpeg: Data([0xFF, 0xD8, 0xFF, 0xE0]))),
        .codeInterrupt(CodeSessionRef(account: "~/.claude-humain", sessionID: "s1")), .codeStop(CodeSessionRef(account: "~/.claude-humain", sessionID: "s1")),
        .codeRemove(CodeSessionRef(account: "~/.claude-humain", sessionID: "s1")),
        .codeNew(CodeNewSession(account: "~/.claude-humain", folder: "/Users/x/p", prompt: "fix it", name: "fix", model: "haiku", care: .skip)),
        .codeFolders(account: "~/.claude-personal"), .codeHistory(account: "~/.claude-personal", query: "linen"), .codeHistory(account: "~/.claude-humain", query: nil),
        .codeResume(CodeSessionRef(account: "~/.claude-humain", sessionID: "s1")),
        .codeTermOpen(CodeTermOpen(session: CodeSessionRef(account: "~/.claude-humain", sessionID: "s1"), size: CodeTermSize(cols: 58, rows: 30))),
        .codeTermResize(id: 3, size: CodeTermSize(cols: 120, rows: 24)), .codeTermClose(id: 3),
        .codeBringHere(CodeSessionRef(account: "~/.claude-humain", sessionID: "s1")),
        .codeCommands(CodeSessionRef(account: "~/.claude-humain", sessionID: "s1")),
        .codeControl(CodeControl(session: CodeSessionRef(account: "~/.claude-humain", sessionID: "s1"), model: "haiku")),
        .codeWatchSession(CodeSessionRef(account: "~/.claude-humain", sessionID: "s1"), true),
        .codePushRegister(CodePushRegistration(token: Data([1, 2, 3]), publicKey: Data(repeating: 5, count: 32), sandbox: true, topic: "com.hatim.ferry")),
        .codeActivityRegister(CodeActivityRegistration(token: Data([4]), activityID: "a1", sandbox: true, topic: "com.hatim.ferry")),
        .codeITerm(CodeITermAction(session: CodeSessionRef(account: "~/.claude", sessionID: "s1"), kind: .select)),
        .codeCancelReply(CodeSessionRef(account: "~/.claude", sessionID: "s1"), UUID()),
        .codeITerm(CodeITermAction(session: CodeSessionRef(account: "~/.claude", sessionID: "s1"), kind: .cancelReply)),
        .codeStartIn(CodeStartIn(new: CodeNewSession(account: "~/.claude-personal", folder: "~", prompt: "fig", care: .skip),
                                 size: CodeTermSize(cols: 58, rows: 30))),
        .codeStartIn(CodeStartIn(resume: CodeSessionRef(account: "~/.claude-humain", sessionID: "s1"), size: CodeTermSize(cols: 58, rows: 30))),
    ]

    static func caseName(_ c: Command) -> String {
        switch c {
        case .media: "media"
        case .getVolume: "getVolume"
        case .setVolume: "setVolume"
        case .stepVolume: "stepVolume"
        case .setMuted: "setMuted"
        case .setOutputDevice: "setOutputDevice"
        case .listOutputDevices: "listOutputDevices"
        case .stepBrightness: "stepBrightness"
        case .nowPlaying: "nowPlaying"
        case .listRunningApps: "listRunningApps"
        case .listInstalledApps: "listInstalledApps"
        case .activateApp: "activateApp"
        case .hideApp: "hideApp"
        case .quitApp: "quitApp"
        case .forceQuitApp: "forceQuitApp"
        case .launchApp: "launchApp"
        case .appIcon: "appIcon"
        case .openURL: "openURL"
        case .power: "power"
        case .keepAwake: "keepAwake"
        case .systemStatus: "systemStatus"
        case .listShortcuts: "listShortcuts"
        case .runShortcut: "runShortcut"
        case .cancel: "cancel"
        case .pasteToMac: "pasteToMac"
        case .copyFromMac: "copyFromMac"
        case .keyboardClosed: "keyboardClosed"
        case .setPasteApps: "setPasteApps"
        case .openBulk: "openBulk"
        case .startScreen: "startScreen"
        case .updateScreen: "updateScreen"
        case .stopScreen: "stopScreen"
        case .requestKeyframe: "requestKeyframe"
        case .takeOver: "takeOver"
        case .codeWatch: "codeWatch"
        case .codeAnswer: "codeAnswer"
        case .codeRead: "codeRead"
        case .codeFollow: "codeFollow"
        case .codeSay: "codeSay"
        case .codePhoto: "codePhoto"
        case .codeInterrupt: "codeInterrupt"
        case .codeStop: "codeStop"
        case .codeRemove: "codeRemove"
        case .codeNew: "codeNew"
        case .codeFolders: "codeFolders"
        case .codeHistory: "codeHistory"
        case .codeResume: "codeResume"
        case .codeTermOpen: "codeTermOpen"
        case .codeTermResize: "codeTermResize"
        case .codeTermClose: "codeTermClose"
        case .codeBringHere: "codeBringHere"
        case .codeCommands: "codeCommands"
        case .codeControl: "codeControl"
        case .codeWatchSession: "codeWatchSession"
        case .codePushRegister: "codePushRegister"
        case .codeActivityRegister: "codeActivityRegister"
        case .codeITerm: "codeITerm"
        case .codeCancelReply: "codeCancelReply"
        case .codeStartIn: "codeStartIn"
        }
    }

    static let commandCaseCount = 59

    @Test("every Command case is sampled")
    func everyCommandIsSampled() {
        #expect(Set(Self.commands.map(Self.caseName)).count == Self.commandCaseCount)
    }

    @Test("every command round trips inside an envelope")
    func commandRoundTrips() throws {
        for (i, c) in Self.commands.enumerated() {
            let e = CommandEnvelope(id: UInt32(i) + 1_000_000, command: c)
            #expect(try WireJSON.decode(CommandEnvelope.self, from: WireJSON.encode(e)) == e, "\(c)")
        }
    }

    @Test("unknown commands and malformed envelopes are rejected")
    func commandRejects() {
        for s in [#"{"id":1,"command":{"selfDestruct":{}}}"#, #"{"id":1}"#, #"{"command":{"takeOver":{}}}"#,
                  #"{"id":-1,"command":{"takeOver":{}}}"#, #"{"id":1,"command":{"setVolume":{"_0":"loud"}}}"#, "[]"] {
            #expect(throws: DecodingError.self, "\(s)") { try WireJSON.decode(CommandEnvelope.self, from: Data(s.utf8)) }
        }
    }

    @Test("a non-finite volume cannot be encoded")
    func nonFiniteVolume() {
        #expect(throws: EncodingError.self) { try WireJSON.encode(Command.setVolume(.nan)) }
    }

    // MARK: Policy tables

    @Test("required permissions follow PAIR-6")
    func requiredPermissions() {
        let expected: [(Command, Permissions)] = [
            (.media(.playPause), .media), (.getVolume, .media), (.setVolume(0.5), .media), (.stepVolume(up: true), .media), (.setMuted(false), .media),
            (.setOutputDevice(id: 1), .media), (.listOutputDevices, .media), (.stepBrightness(up: true), .media), (.nowPlaying, .media),
            (.listRunningApps, .apps), (.listInstalledApps, .apps), (.activateApp(bundleID: "a"), .apps), (.hideApp(bundleID: "a"), .apps),
            (.quitApp(bundleID: "a"), .apps), (.forceQuitApp(bundleID: "a"), .apps), (.launchApp(bundleID: "a"), .apps),
            (.appIcon(bundleID: "a", size: 64), .apps), (.openURL("x"), .apps),
            (.power(.lock), .lockAndDisplay), (.power(.displayOff), .lockAndDisplay), (.power(.sleep), .sleep),
            (.power(.restart), .restart), (.power(.shutDown), .restart), (.keepAwake(false), .sleep),
            (.listShortcuts, .shortcuts), (.runShortcut(id: "s", input: nil), .shortcuts),
            (.pasteToMac(.text("t")), .clipboard), (.copyFromMac, .clipboard), (.openBulk, .files),
            (.startScreen(Self.screen), .screen), (.updateScreen(Self.screen), .screen), (.stopScreen, .screen), (.requestKeyframe, .screen),
            (.systemStatus, []), (.cancel(requestID: 1), []), (.takeOver, []), (.keyboardClosed(fieldID: "f"), []), (.setPasteApps(["a"]), []),
            (.codeWatch(true), .codeAnswer), (.codeAnswer(CodeAnswer(askID: "a", digest: "d", decision: .allowAlways)), .codeAnswer),
            (.codeRead(CodeSessionRef(account: "~/.claude-humain", sessionID: "s1"), before: nil, limit: 1), .codeAnswer), (.codeFollow(nil), .codeAnswer),
            (.codeFolders(account: "a"), .codeAnswer), (.codeHistory(account: "a", query: nil), .codeAnswer),
            (.codeSay(CodeSay(session: CodeSessionRef(account: "~/.claude-humain", sessionID: "s1"), text: "t")), .codeSteer),
            (.codePhoto(CodePhoto(session: CodeSessionRef(account: "a", sessionID: "s"), id: "i", jpeg: Data())), .codeSteer), (.codeInterrupt(CodeSessionRef(account: "~/.claude-humain", sessionID: "s1")), .codeSteer), (.codeStop(CodeSessionRef(account: "~/.claude-humain", sessionID: "s1")), .codeSteer), (.codeRemove(CodeSessionRef(account: "~/.claude-humain", sessionID: "s1")), .codeSteer),
            (.codeNew(CodeNewSession(account: "a", folder: "f", prompt: "p", care: .auto)), .codeSteer), (.codeResume(CodeSessionRef(account: "~/.claude-humain", sessionID: "s1")), .codeSteer),
            (.codeTermOpen(CodeTermOpen(session: CodeSessionRef(account: "a", sessionID: "s"), size: CodeTermSize(cols: 80, rows: 24))), .codeTerminal),
            (.codeTermResize(id: 1, size: CodeTermSize(cols: 80, rows: 24)), .codeTerminal), (.codeTermClose(id: 1), .codeTerminal),
            (.codeBringHere(CodeSessionRef(account: "a", sessionID: "s")), .codeSteer),
            (.codeCommands(CodeSessionRef(account: "a", sessionID: "s")), .codeAnswer),
            (.codeControl(CodeControl(session: CodeSessionRef(account: "a", sessionID: "s"), mode: "plan")), .codeSteer),
            (.codeITerm(CodeITermAction(session: CodeSessionRef(account: "a", sessionID: "s"), kind: .select)), .codeSteer),
            (.codeCancelReply(CodeSessionRef(account: "a", sessionID: "s"), UUID()), .codeSteer),
            (.codeStartIn(CodeStartIn(resume: CodeSessionRef(account: "a", sessionID: "s"), size: CodeTermSize(cols: 80, rows: 24))), .codeTerminal),
            (.codeWatchSession(CodeSessionRef(account: "a", sessionID: "s"), true), .codeAnswer),
            (.codePushRegister(CodePushRegistration(token: Data(), publicKey: Data(), sandbox: true, topic: "t")), .codeAnswer),
            (.codeActivityRegister(CodeActivityRegistration(token: nil, activityID: "a", sandbox: true, topic: "t")), .codeAnswer),
        ]
        #expect(Set(expected.map { Self.caseName($0.0) }).count == Self.commandCaseCount)
        for (c, p) in expected { #expect(c.requiredPermission == p, "\(c)") }
        for c in Self.commands { #expect(c.requiredPermission.rawValue.nonzeroBitCount <= 1, "one grant per command: \(c)") }
    }

    @Test("while locked, CONN-7's list is allowed and output, brightness, apps, screen and the rest are refused")
    func lockedPolicy() {
        // CONN-7: play or pause, next, previous, volume and mute; display off; sleep.
        let allowed: [Command] = [.media(.playPause), .media(.next), .media(.previous), .getVolume, .setVolume(0.2),
                                  .stepVolume(up: true), .stepVolume(up: false), .setMuted(true),
                                  .power(.displayOff), .power(.sleep)]
        for c in allowed { #expect(c.allowedWhileLocked, "\(c)") }
        let refused: [Command] = [.setOutputDevice(id: 1), .listOutputDevices, .stepBrightness(up: true), .nowPlaying,
                                  .power(.lock), .power(.restart), .power(.shutDown), .keepAwake(true),
                                  .listRunningApps, .activateApp(bundleID: "a"), .quitApp(bundleID: "a"), .openURL("x"),
                                  .runShortcut(id: "s", input: nil), .listShortcuts, .pasteToMac(.text("t")), .copyFromMac,
                                  .startScreen(Self.screen), .requestKeyframe, .keyboardClosed(fieldID: "f"), .takeOver, .openBulk]
        for c in refused { #expect(!c.allowedWhileLocked, "\(c)") }
        // Everything allowed while locked still needs a grant that is on by default.
        for c in allowed { #expect(Permissions.defaults.contains(c.requiredPermission), "\(c)") }
        // Exactly CONN-7's list: status reads and cancel are refused while locked too (fixed after the M1 review).
        #expect(!Command.systemStatus.allowedWhileLocked)
        #expect(!Command.cancel(requestID: 1).allowedWhileLocked)
    }

    @Test("CONN-9: state-changing commands are flagged, reads are not")
    func changesState() {
        let changing: [Command] = [.quitApp(bundleID: "a"), .forceQuitApp(bundleID: "a"), .runShortcut(id: "s", input: nil),
                                   .power(.lock), .power(.sleep), .power(.restart), .power(.shutDown), .pasteToMac(.text("x")),
                                   .media(.next), .setVolume(0.5), .setMuted(true), .launchApp(bundleID: "a"), .openURL("x"),
                                   .keepAwake(true), .takeOver, .startScreen(Self.screen)]
        for c in changing { #expect(c.changesState, "\(c)") }
        let reads: [Command] = [.getVolume, .listOutputDevices, .nowPlaying, .listRunningApps, .listInstalledApps,
                                .appIcon(bundleID: "a", size: 1), .systemStatus, .listShortcuts, .copyFromMac, .requestKeyframe]
        for c in reads { #expect(!c.changesState, "\(c)") }
    }

    // MARK: Replies

    static let values: [ReplyValue] = [
        .done,
        .runningApps([RunningApp(bundleID: "com.apple.Safari", name: "Safari", isFrontmost: true, isHidden: false, windowCount: 3)]),
        .runningApps([]),
        .installedApps([InstalledApp(bundleID: "com.apple.Notes", name: "Notes")]),
        .outputDevices([OutputDevice(id: 5, name: "Beyond TV", isDefault: true, hasVolume: false)]),
        .icon(Data(repeating: 0xAB, count: 300)),
        .shortcuts([ShortcutInfo(id: "1", name: "Lights off")]),
        .shortcutOutput("done ✓"),
        .clipboard(.text("copied")), .clipboard(.url("https://a.b")), .clipboard(.png(Data([1, 2]))), .clipboard(nil),
        .systemStatus(SystemStatus(batteryPercent: 81, charging: false, onPower: false, keepingAwake: true, osVersion: "26.5", model: "Mac16,12")),
        .systemStatus(SystemStatus(batteryPercent: nil, charging: nil, onPower: true, keepingAwake: false, osVersion: "26.5", model: "Mac16,12")),
        .nowPlaying(NowPlaying(app: "Music", title: "Song", artist: "أم كلثوم", isPlaying: true, artwork: Data([9]))),
        .nowPlaying(NowPlaying(app: "Music", title: "Song", artist: "x", isPlaying: false, artwork: nil)),
        .nowPlaying(nil),
        .volume(VolumeState(level: 0.5, muted: false, deviceName: "Speakers")),
        .volume(VolumeState(level: nil, muted: nil, deviceName: "HDMI")),
        .screenStarted(channelToken: Data(repeating: 6, count: 32)),
        .channelToken(Data(repeating: 7, count: 32)),
        .code(CodeSnapshot(status: CodeStatus(hooks: .notConnected), at: Date(timeIntervalSince1970: 1_794_000_000))),
        .codeConversation(CodeConversation(session: CodeSessionRef(account: "~/.claude-humain", sessionID: "s1"), entries: [CodeEntry(id: "u1", kind: .prompt, text: "fix it", time: Date(timeIntervalSince1970: 1_794_000_000)), CodeEntry(id: "t1", kind: .tool, text: "Ran make test", tool: "Bash", detail: "make test", result: "ok", isError: false, parent: "a1", truncated: true, time: Date(timeIntervalSince1970: 1_794_000_001))], hasMore: true, facts: CodeSessionFacts(model: "claude-haiku-5-5", effort: "high", permissionMode: "bypassPermissions", folder: "/Users/x/p", branch: "main", started: Date(timeIntervalSince1970: 1_794_000_000), backgroundID: "6cb90cb2"), continuedIn: "s2")),
        .codeSaid(.delivered), .codeSaid(.queued),
        .codeStarted(CodeStarted(session: CodeSessionRef(account: "~/.claude-humain", sessionID: "s1"), backgroundID: "6cb90cb2", permissionMode: "bypassPermissions")),
        .codeFolders([CodeFolder(path: "/Users/x/p", account: "~/.claude-humain", lastUsed: Date(timeIntervalSince1970: 1_794_000_000), trusted: true)]),
        .codeHistory([CodePastSession(session: CodeSessionRef(account: "~/.claude-humain", sessionID: "s1"), title: "Fix", folder: "/Users/x/p", lastPrompt: nil, lastActive: Date(timeIntervalSince1970: 1_794_000_000), running: false)]),
        .codeTermOpened(CodeTermOpened(id: 7, backgroundID: "6cb90cb2", size: CodeTermSize(cols: 58, rows: 30))),
        .codeCommands(CodeCommandList(commands: [CodeSlashCommand(name: "compact", hint: "[instructions]", description: "Free up context", source: .builtin)],
                                      fromSession: false, at: Date(timeIntervalSince1970: 1_794_000_000))),
        .codeControlled(CodeControlled(said: "Set model to Haiku 5.5 for this session only")),
        .codeStartAsks(CodeStartAsks(terminal: CodeTermOpened(id: 8, backgroundID: "", size: CodeTermSize(cols: 58, rows: 30)), question: .home,
                                     account: "~/.claude-personal", folder: "/Users/x")),
    ]

    static func valueName(_ v: ReplyValue) -> String {
        switch v {
        case .done: "done"
        case .runningApps: "runningApps"
        case .installedApps: "installedApps"
        case .outputDevices: "outputDevices"
        case .icon: "icon"
        case .shortcuts: "shortcuts"
        case .shortcutOutput: "shortcutOutput"
        case .clipboard: "clipboard"
        case .systemStatus: "systemStatus"
        case .nowPlaying: "nowPlaying"
        case .volume: "volume"
        case .screenStarted: "screenStarted"
        case .channelToken: "channelToken"
        case .code: "code"
        case .codeConversation: "codeConversation"
        case .codeSaid: "codeSaid"
        case .codeStarted: "codeStarted"
        case .codeFolders: "codeFolders"
        case .codeHistory: "codeHistory"
        case .codeTermOpened: "codeTermOpened"
        case .codeCommands: "codeCommands"
        case .codeControlled: "codeControlled"
        case .codeStartAsks: "codeStartAsks"
        }
    }

    @Test("every reply value and every failure kind round trips")
    func replies() throws {
        #expect(Set(Self.values.map(Self.valueName)).count == 23)
        for (i, v) in Self.values.enumerated() {
            let r = Reply(id: UInt32(i), result: .success(v))
            #expect(try WireJSON.decode(Reply.self, from: WireJSON.encode(r)) == r, "\(v)")
        }
        let kinds: [CommandFailure.Kind] = [.notPermitted, .locked, .unsupported, .permissionMissing, .notFound, .timedOut, .cancelled, .failed, .busy]
        for k in kinds {
            let r = Reply(id: .max, result: .failure(CommandFailure(k, "nope")))
            #expect(try WireJSON.decode(Reply.self, from: WireJSON.encode(r)) == r, "\(k)")
        }
    }

    @Test("a reply carries exactly one of value or failure")
    func replyShape() throws {
        let ok = try JSONSerialization.jsonObject(with: WireJSON.encode(Reply(id: 3, result: .success(.done)))) as? [String: Any]
        #expect(Set(ok?.keys.map { $0 } ?? []) == ["id", "value"])
        let bad = try JSONSerialization.jsonObject(with: WireJSON.encode(Reply(id: 3, result: .failure(CommandFailure(.busy, "")))))
            as? [String: Any]
        #expect(Set(bad?.keys.map { $0 } ?? []) == ["id", "failure"])
        #expect(throws: DecodingError.self) { try WireJSON.decode(Reply.self, from: Data(#"{"id":3}"#.utf8)) }
        #expect(throws: DecodingError.self) { try WireJSON.decode(Reply.self, from: Data(#"{"id":3,"value":{"teleported":{}}}"#.utf8)) }
    }

    // MARK: Host events

    static let events: [HostEvent] = [
        .frontApp(bundleID: "com.apple.Safari", name: "Safari"),
        .focus(FocusedField(id: "pid:1/AXTextArea/2", appName: "Notes", appBundleID: "com.apple.Notes", label: "new note")),
        .focus(nil),
        .typingEpoch(0), .typingEpoch(.max),
        .volume(VolumeState(level: 1, muted: true, deviceName: "AirPods")),
        .nowPlaying(nil), .nowPlaying(NowPlaying(app: "Spotify", title: "t", artist: "a", isPlaying: true, artwork: nil)),
        .locked(true), .locked(false), .paused(true),
        .goingToSleep,
        .permissions(.all), .permissions([]),
        .displays([DisplayInfo(id: 1, name: "TV", x: 0, y: 0, width: 1920, height: 1080, scale: 2, isMain: true)]),
        .capabilities(Capabilities()),
        .pairing(.waitingForAllow), .pairing(.allowed(hostID: "h", hostName: "n", permissions: .defaults)), .pairing(.tokenReused),
        .localInput,
        .controlledBy("Sara’s iPhone"), .controlledBy(nil),
        .inputTimings([InputTiming(seq: 1, touchTime: 9_007_199_254_740_993, injected: UInt64.max - 1)]),
        .screenError("Screen Recording is off for Ferry Host."),
        .addresses([HostAddress("10.2.30.15", kind: .lan), HostAddress("100.64.0.1", kind: .tunnel)]),
        .code(CodeSnapshot(status: CodeStatus(hooks: .connected, claudeVersion: "2.1.322"), at: Date(timeIntervalSince1970: 1_794_000_000))),
        .codeEntries(CodeEntriesDelta(session: CodeSessionRef(account: "~/.claude-humain", sessionID: "s1"), entries: [CodeEntry(id: "r1", kind: .reply, text: "**done**", time: Date(timeIntervalSince1970: 1_794_000_002))], continuedIn: nil)),
        .codeStartDone(CodeStartDone(terminalID: 8, started: nil, message: "Nothing was started.")),
        .relay(RelayRoute(host: "57.129.119.244", port: 47900, dial: "6Py5CDkKMPqxTyaqhOwHQw")), .relay(nil),
    ]

    static func eventName(_ e: HostEvent) -> String {
        switch e {
        case .frontApp: "frontApp"
        case .focus: "focus"
        case .typingEpoch: "typingEpoch"
        case .volume: "volume"
        case .nowPlaying: "nowPlaying"
        case .locked: "locked"
        case .paused: "paused"
        case .goingToSleep: "goingToSleep"
        case .permissions: "permissions"
        case .displays: "displays"
        case .capabilities: "capabilities"
        case .pairing: "pairing"
        case .localInput: "localInput"
        case .controlledBy: "controlledBy"
        case .inputTimings: "inputTimings"
        case .screenError: "screenError"
        case .addresses: "addresses"
        case .code: "code"
        case .codeEntries: "codeEntries"
        case .codeStartDone: "codeStartDone"
        case .relay: "relay"
        }
    }

    @Test("every host event round trips, including nil payloads and 64-bit times above 2^53")
    func hostEvents() throws {
        #expect(Set(Self.events.map(Self.eventName)).count == 21)
        for e in Self.events {
            #expect(try WireJSON.decode(HostEvent.self, from: WireJSON.encode(e)) == e, "\(e)")
        }
    }
}

@Suite("Wire key codes")
struct WireKeyCodesTests {
    #if canImport(Carbon)
    @Test("key codes match Carbon's kVK constants")
    func matchesCarbon() {
        let pairs: [(UInt16, Int)] = [
            (KeyCode.a, kVK_ANSI_A), (KeyCode.s, kVK_ANSI_S), (KeyCode.d, kVK_ANSI_D), (KeyCode.f, kVK_ANSI_F),
            (KeyCode.h, kVK_ANSI_H), (KeyCode.g, kVK_ANSI_G), (KeyCode.z, kVK_ANSI_Z), (KeyCode.x, kVK_ANSI_X),
            (KeyCode.c, kVK_ANSI_C), (KeyCode.v, kVK_ANSI_V), (KeyCode.b, kVK_ANSI_B), (KeyCode.q, kVK_ANSI_Q),
            (KeyCode.w, kVK_ANSI_W), (KeyCode.e, kVK_ANSI_E), (KeyCode.r, kVK_ANSI_R), (KeyCode.y, kVK_ANSI_Y),
            (KeyCode.t, kVK_ANSI_T), (KeyCode.one, kVK_ANSI_1), (KeyCode.two, kVK_ANSI_2), (KeyCode.three, kVK_ANSI_3),
            (KeyCode.four, kVK_ANSI_4), (KeyCode.six, kVK_ANSI_6), (KeyCode.five, kVK_ANSI_5), (KeyCode.equal, kVK_ANSI_Equal),
            (KeyCode.nine, kVK_ANSI_9), (KeyCode.seven, kVK_ANSI_7), (KeyCode.minus, kVK_ANSI_Minus), (KeyCode.eight, kVK_ANSI_8),
            (KeyCode.zero, kVK_ANSI_0), (KeyCode.rightBracket, kVK_ANSI_RightBracket), (KeyCode.o, kVK_ANSI_O),
            (KeyCode.u, kVK_ANSI_U), (KeyCode.leftBracket, kVK_ANSI_LeftBracket), (KeyCode.i, kVK_ANSI_I), (KeyCode.p, kVK_ANSI_P),
            (KeyCode.l, kVK_ANSI_L), (KeyCode.j, kVK_ANSI_J), (KeyCode.quote, kVK_ANSI_Quote), (KeyCode.k, kVK_ANSI_K),
            (KeyCode.semicolon, kVK_ANSI_Semicolon), (KeyCode.backslash, kVK_ANSI_Backslash), (KeyCode.comma, kVK_ANSI_Comma),
            (KeyCode.slash, kVK_ANSI_Slash), (KeyCode.n, kVK_ANSI_N), (KeyCode.m, kVK_ANSI_M), (KeyCode.period, kVK_ANSI_Period),
            (KeyCode.grave, kVK_ANSI_Grave),
            (KeyCode.returnKey, kVK_Return), (KeyCode.tab, kVK_Tab), (KeyCode.space, kVK_Space), (KeyCode.delete, kVK_Delete),
            (KeyCode.escape, kVK_Escape), (KeyCode.command, kVK_Command), (KeyCode.shift, kVK_Shift), (KeyCode.capsLock, kVK_CapsLock),
            (KeyCode.option, kVK_Option), (KeyCode.control, kVK_Control), (KeyCode.rightCommand, kVK_RightCommand),
            (KeyCode.rightShift, kVK_RightShift), (KeyCode.rightOption, kVK_RightOption), (KeyCode.rightControl, kVK_RightControl),
            (KeyCode.function, kVK_Function), (KeyCode.forwardDelete, kVK_ForwardDelete), (KeyCode.home, kVK_Home),
            (KeyCode.end, kVK_End), (KeyCode.pageUp, kVK_PageUp), (KeyCode.pageDown, kVK_PageDown),
            (KeyCode.left, kVK_LeftArrow), (KeyCode.right, kVK_RightArrow), (KeyCode.down, kVK_DownArrow), (KeyCode.up, kVK_UpArrow),
            (KeyCode.f1, kVK_F1), (KeyCode.f2, kVK_F2), (KeyCode.f3, kVK_F3), (KeyCode.f4, kVK_F4), (KeyCode.f5, kVK_F5),
            (KeyCode.f6, kVK_F6), (KeyCode.f7, kVK_F7), (KeyCode.f8, kVK_F8), (KeyCode.f9, kVK_F9), (KeyCode.f10, kVK_F10),
            (KeyCode.f11, kVK_F11), (KeyCode.f12, kVK_F12),
        ]
        for (ours, carbon) in pairs { #expect(Int(ours) == carbon, "code \(ours) vs kVK \(carbon)") }
        #expect(Set(pairs.map(\.0)).count == pairs.count, "no two names share a code")
    }
    #endif

    @Test("labels for letters, digits, function keys and unknown codes")
    func labels() {
        #expect(KeyCode.label(for: KeyCode.a) == "A")
        #expect(KeyCode.label(for: KeyCode.zero) == "0")
        #expect(KeyCode.label(for: KeyCode.f1) == "F1")
        #expect(KeyCode.label(for: KeyCode.f12) == "F12")
        #expect(KeyCode.label(for: KeyCode.command) == "⌘")
        #expect(KeyCode.label(for: KeyCode.left) == "←")
        #expect(KeyCode.label(for: 0xFF) == "key FF")
        #expect(KeyCode.functionKeys.count == 12)
    }

    @Test("navigation keys end the typing epoch; typing keys do not")
    func navigation() {
        for k in [KeyCode.returnKey, KeyCode.tab, KeyCode.escape, KeyCode.left, KeyCode.right, KeyCode.up, KeyCode.down,
                  KeyCode.home, KeyCode.end, KeyCode.pageUp, KeyCode.pageDown] {
            #expect(KeyCode.navigation.contains(k), "\(k)")
        }
        for k in [KeyCode.a, KeyCode.space, KeyCode.delete, KeyCode.shift, KeyCode.command] {
            #expect(!KeyCode.navigation.contains(k), "\(k)")
        }
    }

    @Test("left and right modifier keys hold the same modifier")
    func modifiers() {
        #expect(KeyCode.modifiers[KeyCode.command] == .command && KeyCode.modifiers[KeyCode.rightCommand] == .command)
        #expect(KeyCode.modifiers[KeyCode.shift] == .shift && KeyCode.modifiers[KeyCode.rightShift] == .shift)
        #expect(KeyCode.modifiers[KeyCode.option] == .option && KeyCode.modifiers[KeyCode.rightOption] == .option)
        #expect(KeyCode.modifiers[KeyCode.control] == .control && KeyCode.modifiers[KeyCode.rightControl] == .control)
        #expect(KeyCode.modifiers[KeyCode.function] == .function)
        #expect(KeyCode.modifiers[KeyCode.a] == nil)
    }
}
