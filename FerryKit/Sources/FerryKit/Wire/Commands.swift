import Foundation

public enum MediaAction: String, Codable, Sendable, CaseIterable {
    case playPause, next, previous
}

public enum PowerAction: String, Codable, Sendable {
    case lock, displayOff, sleep, restart, shutDown
}

/// A request from the phone. Every command that changes state carries a request ID (PRD CONN-9).
public enum Command: Codable, Sendable, Equatable {
    // Media and sound
    case media(MediaAction)
    case getVolume
    case setVolume(Float)
    case stepVolume(up: Bool)
    case setMuted(Bool)
    case setOutputDevice(id: UInt32)
    case listOutputDevices
    case stepBrightness(up: Bool)
    case nowPlaying
    // Apps
    case listRunningApps
    case listInstalledApps
    case activateApp(bundleID: String)
    case hideApp(bundleID: String)
    case quitApp(bundleID: String)
    case forceQuitApp(bundleID: String)
    case launchApp(bundleID: String)
    case appIcon(bundleID: String, size: Int)
    case openURL(String)
    // System
    case power(PowerAction)
    case keepAwake(Bool)
    case systemStatus
    // Shortcuts
    case listShortcuts
    case runShortcut(id: String, input: String?)
    case cancel(requestID: UInt32)
    // Clipboard
    case pasteToMac(ClipboardItem)
    case copyFromMac
    // Files
    case openBulk
    // Keyboard
    case keyboardClosed(fieldID: String)
    /// Apps that ignore Unicode key events and need the paste path (PRD KEY-2), by bundle ID.
    case setPasteApps([String])
    // Screen
    case startScreen(ScreenRequest)
    case updateScreen(ScreenRequest)
    case stopScreen
    case requestKeyframe
    // Session
    case takeOver
    // Claude Code (PRD-code). Sent only to a Mac whose welcome lists `codeFeature`.
    /// The phone shows Code (true) or left it (false); the reply is the current snapshot. Sets how often the Mac
    /// reads the session list (CODE-LIST-1).
    case codeWatch(Bool)
    case codeAnswer(CodeAnswer)
    // C2: following, replying, starting (PRD-code 6.4 to 6.6).
    /// A page of the conversation: the newest `limit` entries, or those before the entry `before`.
    case codeRead(CodeSessionRef, before: String?, limit: Int)
    /// Stream this session's new entries as `HostEvent.codeEntries` (nil stops following).
    case codeFollow(CodeSessionRef?)
    case codeSay(CodeSay)
    /// A photo for the next reply to this session (`CodeSay.photos`); the reply is `done` once the Mac holds it. Sent
    /// only to a Mac whose welcome lists `codePhotosFeature` (lane threads, spike S14).
    case codePhoto(CodePhoto)
    /// Esc: the turn stops, the session stays (CODE-SAY-2).
    case codeInterrupt(CodeSessionRef)
    /// A background session ends; its conversation is kept (CODE-SAY-2).
    case codeStop(CodeSessionRef)
    /// A background session leaves Claude Code's list (`claude rm`): it stops first if it runs; its conversation is
    /// kept, so Resume can open it again. Sent only to a Mac whose welcome lists `codeRemoveFeature`.
    case codeRemove(CodeSessionRef)
    case codeNew(CodeNewSession)
    case codeFolders(account: String)
    case codeHistory(account: String, query: String?)
    case codeResume(CodeSessionRef)
    // C3: the terminal (PRD-code 6.7). Sent only to a Mac whose welcome lists `codeTerminalFeature`.
    /// Attach to a background session at this size; one terminal per phone (a second open ends the first).
    case codeTermOpen(CodeTermOpen)
    /// The phone's terminal changed size (rotation, keyboard up or down, CODE-TERM-3).
    case codeTermResize(id: UInt32, size: CodeTermSize)
    /// Leaving the terminal detaches; the session keeps running (CODE-TERM-3, spike S3).
    case codeTermClose(id: UInt32)
    // Lane rest (PRD-code CODE-SAY-3, 4, CODE-CMD-1 to 6). Sent only to a Mac whose welcome lists `codeControlsFeature`.
    /// A session living in an iTerm window goes to the background (`/bg` written to its iTerm session by tty); the
    /// reply is the background session it continues as (CODE-SAY-4, spike S4).
    case codeBringHere(CodeSessionRef)
    /// Everything after the `/` for this session's folder and account (CODE-CMD-1).
    case codeCommands(CodeSessionRef)
    /// Model, effort or permission mode for this session only (CODE-SAY-3, CODE-CMD-4).
    case codeControl(CodeControl)
    /// Watch this session by hand, or stop (CODE-WATCH-1). Sent only to a Mac whose welcome lists `codeProgressFeature`.
    case codeWatchSession(CodeSessionRef, Bool)
    /// This phone's push token and push key, so the Mac can send alerts through Apple sealed to it (CODE-NOTE-2).
    /// Sent only to a Mac whose welcome lists `codePushFeature`.
    case codePushRegister(CodePushRegistration)
    /// This phone's Live Activity push token, or its end (CODE-PROG-12). Sent only to a Mac that lists `codePushFeature`.
    case codeActivityRegister(CodeActivityRegistration)
    /// For a session living in iTerm (lane tty, CODE-TTY-9, 14): bring its window, tab and pane forward for Type at
    /// the Mac, or cancel a reply waiting for the owner's draft or typing. Sent only to a Mac whose welcome lists
    /// `TerminalTyping.feature`.
    case codeITerm(CodeITermAction)
    case codeCancelReply(CodeSessionRef, UUID)
    /// Lane new-session (CODE-ASK-7, spike S17): a start or resume run in a terminal on the Mac, so Claude Code can ask
    /// its own trust question and the owner answers it on the phone. Sent only to a Mac whose welcome lists
    /// `codeStartInFeature`; needs Terminal (with Steer and Answer).
    case codeStartIn(CodeStartIn)

    /// Commands that change something on the Mac; the phone never resends these after a reconnect.
    public var changesState: Bool {
        switch self {
        case .getVolume, .listOutputDevices, .nowPlaying, .listRunningApps, .listInstalledApps, .appIcon, .systemStatus,
             .listShortcuts, .copyFromMac, .requestKeyframe, .codeWatch, .codeRead, .codeFollow, .codeFolders, .codeHistory,
             .codeTermResize, .codeTermClose, .codeCommands, .codeWatchSession:
            false
        default:
            true
        }
    }

    /// A Ferry Code command: needs a Mac that lists `codeFeature`, and does not need this phone to be in control.
    public var isCode: Bool {
        switch self {
        case .codeWatch, .codeAnswer, .codeRead, .codeFollow, .codeSay, .codePhoto, .codeInterrupt, .codeStop, .codeRemove, .codeNew, .codeFolders,
             .codeHistory, .codeResume, .codeTermOpen, .codeTermResize, .codeTermClose, .codeBringHere, .codeCommands,
             .codeControl, .codeWatchSession, .codePushRegister, .codeActivityRegister, .codeITerm, .codeCancelReply, .codeStartIn: true
        default: false
        }
    }

    /// Ferry Code commands the "Also while the Mac is locked" switch lets through: reading and answering with
    /// Claude Code's own choices, never anything in the phone's own words (CODE-SET-6). The Mac checks Steer
    /// against the ask's real questions; this is the phone's early check.
    public var codeLockable: Bool {
        switch self {
        case .codeWatch, .codeRead, .codeFollow, .codeFolders, .codeHistory: true
        case .codeAnswer(let a):
            switch a.decision {
            // Only the Mac knows the offered labels; it refuses Other while locked.
            case .answers: true
            default: !a.decision.needsSteer()
            }
        default: false
        }
    }

    /// The permission this command needs (PRD PAIR-6).
    public var requiredPermission: Permissions {
        switch self {
        case .media, .getVolume, .setVolume, .stepVolume, .setMuted, .setOutputDevice, .listOutputDevices, .stepBrightness, .nowPlaying:
            .media
        case .listRunningApps, .listInstalledApps, .activateApp, .hideApp, .quitApp, .forceQuitApp, .launchApp, .appIcon, .openURL:
            .apps
        case .power(let a):
            switch a {
            case .lock, .displayOff: .lockAndDisplay
            case .sleep: .sleep
            case .restart, .shutDown: .restart
            }
        case .keepAwake: .sleep
        case .systemStatus, .cancel, .takeOver, .keyboardClosed, .setPasteApps: []
        case .listShortcuts, .runShortcut: .shortcuts
        case .pasteToMac, .copyFromMac: .clipboard
        case .openBulk: .files
        case .startScreen, .updateScreen, .stopScreen, .requestKeyframe: .screen
        case .codeRead(let ref, _, _) where ref.isCodex: .codexRead
        case .codeFollow(let ref?) where ref.isCodex: .codexRead
        case .codePhoto(let photo) where photo.session.isCodex: [.codexRead, .codexReply]
        case .codeSay(let say) where say.session.isCodex: [.codexRead, .codexReply]
        // Steer is checked by the Mac against the ask itself (CodeDecision.needsSteer with its questions).
        case .codeWatch, .codeAnswer, .codeRead, .codeFollow, .codeFolders, .codeHistory, .codeCommands, .codeWatchSession,
             .codePushRegister, .codeActivityRegister: .codeAnswer
        // The phone's own words or a session started, stopped, moved or switched: Steer, which also needs Answer
        // (normalizedForCode).
        case .codeSay, .codePhoto, .codeInterrupt, .codeStop, .codeRemove, .codeNew, .codeResume, .codeBringHere, .codeControl, .codeITerm, .codeCancelReply: .codeSteer
        // The raw terminal, which also needs Steer and Answer (normalizedForCode); never while the Mac is locked.
        case .codeTermOpen, .codeTermResize, .codeTermClose: .codeTerminal
        // A start whose question the owner answers in a terminal: Terminal, which also needs Steer and Answer.
        case .codeStartIn: .codeTerminal
        }
    }

    /// What a one-shot connection (Siri, the Action button) may ask for: one of these, then it closes (PRD INT-1).
    public var allowedForOneShot: Bool {
        switch self {
        case .media, .getVolume, .setVolume, .stepVolume, .setMuted, .listShortcuts, .runShortcut, .systemStatus:
            true
        case .power(let a):
            a == .lock || a == .displayOff
        // A new Live Activity token can arrive with Ferry in the background (CODE-PROG-12).
        case .codeActivityRegister:
            true
        // A notification's Deny or Allow once (CODE-NOTE-2): Claude Code's own choices only, never the phone's words.
        case .codeAnswer(let a):
            switch a.decision {
            case .allowOnce: true
            case .deny(let note): (note ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            default: false
            }
        default:
            false
        }
    }

    /// Allowed while the Mac is locked (PRD CONN-7), still subject to `requiredPermission`.
    public var allowedWhileLocked: Bool {
        switch self {
        case .media, .getVolume, .setVolume, .stepVolume, .setMuted, .codePushRegister, .codeActivityRegister:
            true
        case .power(let a):
            a == .displayOff || a == .sleep
        default:
            false
        }
    }
}

public struct CommandEnvelope: Codable, Sendable, Equatable {
    public var id: UInt32
    public var command: Command
    public init(id: UInt32, command: Command) { self.id = id; self.command = command }
}

public enum ClipboardItem: Codable, Sendable, Equatable {
    case text(String)
    case url(String)
    case png(Data)
}

/// What the phone wants from the screen stream.
public struct ScreenRequest: Codable, Sendable, Equatable {
    public var display: UInt32
    /// Region of the display to capture, normalised 0...1 (full screen when nil). Used for zoom.
    public var region: NormalizedRect?
    public var maxWidth: Int
    public var maxHeight: Int
    public var quality: Quality
    public enum Quality: String, Codable, Sendable { case automatic, saver, balanced, sharp }

    public init(display: UInt32, region: NormalizedRect? = nil, maxWidth: Int, maxHeight: Int, quality: Quality = .automatic) {
        self.display = display; self.region = region; self.maxWidth = maxWidth; self.maxHeight = maxHeight; self.quality = quality
    }
}

public struct NormalizedRect: Codable, Sendable, Equatable {
    public var x: Double, y: Double, width: Double, height: Double
    public init(x: Double, y: Double, width: Double, height: Double) {
        self.x = x; self.y = y; self.width = width; self.height = height
    }
}

// MARK: - Replies

public struct RunningApp: Codable, Sendable, Equatable, Identifiable {
    public var bundleID: String
    public var name: String
    public var isFrontmost: Bool
    public var isHidden: Bool
    public var windowCount: Int
    public var id: String { bundleID }
    public init(bundleID: String, name: String, isFrontmost: Bool, isHidden: Bool, windowCount: Int) {
        self.bundleID = bundleID; self.name = name; self.isFrontmost = isFrontmost; self.isHidden = isHidden; self.windowCount = windowCount
    }
}

public struct InstalledApp: Codable, Sendable, Equatable, Identifiable {
    public var bundleID: String
    public var name: String
    public var id: String { bundleID }
    public init(bundleID: String, name: String) { self.bundleID = bundleID; self.name = name }
}

public struct OutputDevice: Codable, Sendable, Equatable, Identifiable {
    public var id: UInt32
    public var name: String
    public var isDefault: Bool
    public var hasVolume: Bool
    public init(id: UInt32, name: String, isDefault: Bool, hasVolume: Bool) {
        self.id = id; self.name = name; self.isDefault = isDefault; self.hasVolume = hasVolume
    }
}

public struct ShortcutInfo: Codable, Sendable, Equatable, Identifiable {
    public var id: String
    public var name: String
    public init(id: String, name: String) { self.id = id; self.name = name }
}

public struct SystemStatus: Codable, Sendable, Equatable {
    public var batteryPercent: Int?
    public var charging: Bool?
    public var onPower: Bool
    public var keepingAwake: Bool
    public var osVersion: String
    public var model: String
    public init(batteryPercent: Int?, charging: Bool?, onPower: Bool, keepingAwake: Bool, osVersion: String, model: String) {
        self.batteryPercent = batteryPercent; self.charging = charging; self.onPower = onPower
        self.keepingAwake = keepingAwake; self.osVersion = osVersion; self.model = model
    }
}

public struct NowPlaying: Codable, Sendable, Equatable {
    public var app: String
    public var title: String
    public var artist: String
    public var isPlaying: Bool
    public var artwork: Data?
    public init(app: String, title: String, artist: String, isPlaying: Bool, artwork: Data?) {
        self.app = app; self.title = title; self.artist = artist; self.isPlaying = isPlaying; self.artwork = artwork
    }
}

public struct VolumeState: Codable, Sendable, Equatable {
    /// 0...1, nil when this output has no software volume.
    public var level: Float?
    public var muted: Bool?
    public var deviceName: String
    public init(level: Float?, muted: Bool?, deviceName: String) { self.level = level; self.muted = muted; self.deviceName = deviceName }
}

/// Why a command did not happen, in words the phone can show.
public struct CommandFailure: Codable, Sendable, Equatable, Error {
    public enum Kind: String, Codable, Sendable {
        case notPermitted, locked, unsupported, permissionMissing, notFound, timedOut, cancelled, failed, busy
    }
    public var kind: Kind
    public var message: String
    public init(_ kind: Kind, _ message: String) { self.kind = kind; self.message = message }
}

public enum ReplyValue: Codable, Sendable, Equatable {
    case done
    case runningApps([RunningApp])
    case installedApps([InstalledApp])
    case outputDevices([OutputDevice])
    case icon(Data)
    case shortcuts([ShortcutInfo])
    case shortcutOutput(String)
    case clipboard(ClipboardItem?)
    case systemStatus(SystemStatus)
    case nowPlaying(NowPlaying?)
    case volume(VolumeState)
    case screenStarted(channelToken: Data)
    case channelToken(Data)
    case code(CodeSnapshot)
    case codeConversation(CodeConversation)
    case codeSaid(CodeSayOutcome)
    case codeStarted(CodeStarted)
    case codeFolders([CodeFolder])
    case codeHistory([CodePastSession])
    case codeTermOpened(CodeTermOpened)
    case codeCommands(CodeCommandList)
    case codeControlled(CodeControlled)
    /// `codeStartIn`: Claude Code asked before it started; the terminal is the phone's (lane new-session).
    case codeStartAsks(CodeStartAsks)
}

public struct Reply: Codable, Sendable, Equatable {
    public var id: UInt32
    public var result: Result<ReplyValue, CommandFailure>

    public init(id: UInt32, result: Result<ReplyValue, CommandFailure>) { self.id = id; self.result = result }

    private enum CodingKeys: String, CodingKey { case id, value, failure }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(UInt32.self, forKey: .id)
        if let f = try c.decodeIfPresent(CommandFailure.self, forKey: .failure) {
            result = .failure(f)
        } else {
            result = .success(try c.decode(ReplyValue.self, forKey: .value))
        }
    }

    public func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(id, forKey: .id)
        switch result {
        case .success(let v): try c.encode(v, forKey: .value)
        case .failure(let f): try c.encode(f, forKey: .failure)
        }
    }
}

// MARK: - Events

/// What a focused Mac text field looks like to the phone.
public struct FocusedField: Codable, Sendable, Equatable {
    /// Stable for the life of the field: process, element and role.
    public var id: String
    public var appName: String
    public var appBundleID: String
    /// A short description such as "Search" or "new note".
    public var label: String
    public init(id: String, appName: String, appBundleID: String, label: String) {
        self.id = id; self.appName = appName; self.appBundleID = appBundleID; self.label = label
    }
}

/// Host to phone, unprompted.
public enum HostEvent: Codable, Sendable, Equatable {
    case frontApp(bundleID: String, name: String)
    case focus(FocusedField?)
    /// The host ended the typing epoch (local input, focus or selection change); the phone resets its shadow.
    case typingEpoch(UInt32)
    case volume(VolumeState)
    case nowPlaying(NowPlaying?)
    case locked(Bool)
    case paused(Bool)
    case goingToSleep
    case permissions(Permissions)
    case displays([DisplayInfo])
    case capabilities(Capabilities)
    case pairing(PairingStatus)
    case localInput
    /// Another phone is in control (its name), or nil when this phone is.
    case controlledBy(String?)
    /// Recent inputs with the host's injection time, for the phone's latency figures.
    case inputTimings([InputTiming])
    /// The screen stream could not start or stopped, in words the phone can show.
    case screenError(String)
    /// The Mac's addresses changed (CONN-17); older phones cannot decode this and ignore it.
    case addresses([HostAddress])
    /// The relay route changed (CONN-28): nil when this phone may no longer come from away or the Mac left the relay.
    /// Sent only to phones whose welcome listed `relayFeature`; older phones cannot decode it and ignore it.
    case relay(RelayRoute?)
    /// Ferry Code changed: sessions, asks or withdrawals (PRD-code). Sent only to phones with the Claude Code grant.
    case code(CodeSnapshot)
    /// New entries in the session this phone follows (CODE-READ-2).
    case codeEntries(CodeEntriesDelta)
    /// A start that asked has ended: started, or why not (lane new-session). Sent only to the phone that started it.
    case codeStartDone(CodeStartDone)
}

/// When one input reached the Mac: the phone computes latency as injected minus offset minus touchTime.
public struct InputTiming: Codable, Sendable, Equatable {
    public var seq: UInt32
    public var touchTime: UInt64
    public var injected: UInt64
    public init(seq: UInt32, touchTime: UInt64, injected: UInt64) { self.seq = seq; self.touchTime = touchTime; self.injected = injected }
}

// MARK: - JSON helpers

public enum WireJSON {
    public static func encode<T: Encodable>(_ value: T) throws -> Data {
        try JSONEncoder().encode(value)
    }

    public static func decode<T: Decodable>(_ type: T.Type, from data: Data) throws -> T {
        try JSONDecoder().decode(type, from: data)
    }
}
