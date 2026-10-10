import Foundation

/// One key with the modifiers held for it, by physical key code (LAY-11).
public struct KeyPress: Sendable, Equatable, Hashable {
    public var code: UInt16
    public var modifiers: ModifierKeys

    public init(_ code: UInt16, modifiers: ModifierKeys = []) {
        self.code = code
        self.modifiers = modifiers
    }

    /// The Mac way of writing it: modifiers in the order ⌃ ⌥ ⇧ ⌘, then the key, as in "⌥⌘P".
    public var display: String { ModifierKeys.glyphs(modifiers) + KeyCode.label(for: code) }
}

extension KeyPress: Codable {
    enum CodingKeys: String, CodingKey { case code, modifiers }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        code = try c.decode(UInt16.self, forKey: .code)
        let names = try c.decodeIfPresent([String].self, forKey: .modifiers) ?? []
        modifiers = ModifierKeys(names: names)
    }

    public func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(code, forKey: .code)
        if !modifiers.isEmpty { try c.encode(modifiers.names, forKey: .modifiers) }
    }
}

extension ModifierKeys {
    static let named: [(ModifierKeys, String)] = [
        (.control, "control"), (.option, "option"), (.shift, "shift"), (.command, "command"), (.function, "function"), (.capsLock, "capsLock"),
    ]

    /// Names in the file format, so a layout reads plainly: `["option", "command"]`.
    public var names: [String] { ModifierKeys.named.filter { contains($0.0) }.map(\.1) }

    public init(names: [String]) {
        var m: ModifierKeys = []
        for (flag, name) in ModifierKeys.named where names.contains(name) { m.insert(flag) }
        self = m
    }

    /// ⌃ ⌥ ⇧ ⌘ in Apple's order.
    public static func glyphs(_ m: ModifierKeys) -> String {
        var s = ""
        if m.contains(.function) { s += "fn " }
        if m.contains(.control) { s += "⌃" }
        if m.contains(.option) { s += "⌥" }
        if m.contains(.shift) { s += "⇧" }
        if m.contains(.command) { s += "⌘" }
        return s
    }
}

/// One step of a sequence: wait `delayMs`, then press and release the key.
public struct SequenceStep: Codable, Sendable, Equatable {
    public static let maxDelayMs = 10_000

    public var key: KeyPress
    public var delayMs: Int

    public init(_ key: KeyPress, delayMs: Int = 0) {
        self.key = key
        self.delayMs = delayMs
    }
}

/// What a button sends (LAY-4, LAY-14).
public enum ControlAction: Sendable, Equatable {
    /// One key with modifiers.
    case key(KeyPress)
    /// Several keys pressed together, in order, and released in reverse. Modifier keys may be among them.
    case combo([UInt16])
    /// Keys pressed one after another, each after its delay.
    case sequence([SequenceStep])
    /// Something Ferry does on the Mac.
    case ferry(FerryAction)

    public static let maxComboKeys = 6
    public static let maxSequenceSteps = 32

    public var keyCodes: [UInt16] {
        switch self {
        case .key(let k): [k.code]
        case .combo(let codes): codes
        case .sequence(let steps): steps.map(\.key.code)
        case .ferry: []
        }
    }

    /// Sends something when pressed.
    public var isComplete: Bool {
        switch self {
        case .key: true
        case .combo(let c): !c.isEmpty
        case .sequence(let s): !s.isEmpty
        case .ferry(let f): f.isComplete
        }
    }

    public var summary: String {
        switch self {
        case .key(let k): k.display
        case .combo(let codes): codes.isEmpty ? "Nothing yet" : codes.map { KeyCode.label(for: $0) }.joined(separator: " + ")
        case .sequence(let steps): steps.isEmpty ? "Nothing yet" : steps.map(\.key.display).joined(separator: " then ")
        case .ferry(let f): f.title
        }
    }

    func clamped() -> ControlAction {
        switch self {
        case .key, .ferry:
            return self
        case .combo(let codes):
            var seen = Set<UInt16>()
            return .combo(Array(codes.filter { seen.insert($0).inserted }.prefix(Self.maxComboKeys)))
        case .sequence(let steps):
            return .sequence(steps.prefix(Self.maxSequenceSteps).map {
                SequenceStep($0.key, delayMs: min(max($0.delayMs, 0), SequenceStep.maxDelayMs))
            })
        }
    }
}

extension ControlAction: Codable {
    enum CodingKeys: String, CodingKey { case type, key, codes, steps, ferry }
    enum Kind: String, Codable { case key, combo, sequence, ferry }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        switch try c.decode(Kind.self, forKey: .type) {
        case .key: self = .key(try c.decode(KeyPress.self, forKey: .key))
        // Longer lists are cut to the limit, as clamped() does, without decoding the rest.
        case .combo: self = .combo(try c.decodeArray(UInt16.self, forKey: .codes, max: Self.maxComboKeys * 4, overflow: .keepFirst))
        case .sequence: self = .sequence(try c.decodeArray(SequenceStep.self, forKey: .steps, max: Self.maxSequenceSteps, overflow: .keepFirst))
        case .ferry: self = .ferry(try c.decode(FerryAction.self, forKey: .ferry))
        }
        self = clamped()
    }

    public func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        switch self {
        case .key(let k): try c.encode(Kind.key, forKey: .type); try c.encode(k, forKey: .key)
        case .combo(let codes): try c.encode(Kind.combo, forKey: .type); try c.encode(codes, forKey: .codes)
        case .sequence(let s): try c.encode(Kind.sequence, forKey: .type); try c.encode(s, forKey: .steps)
        case .ferry(let f): try c.encode(Kind.ferry, forKey: .type); try c.encode(f, forKey: .ferry)
        }
    }
}

/// A Ferry action a button can fire (LAY-14).
///
/// Its own small vocabulary rather than the wire `Command`: a layout file must keep its meaning as the wire
/// protocol grows, and destructive commands (restart, shut down, force quit), which the phone confirms
/// first (SYS-3), are deliberately not available on a button.
public enum FerryAction: Sendable, Equatable, Hashable {
    case media(MediaAction)
    case volume(up: Bool)
    case toggleMute
    case brightness(up: Bool)
    case openApp(bundleID: String, name: String)
    case shortcut(id: String, name: String)
    case gesture(GestureShortcut)
    case lock
    case displayOff
    case sleep

    /// Every action with fixed arguments, for the editor's list. Apps and Shortcuts are picked separately.
    public static let fixed: [FerryAction] = [
        .media(.playPause), .media(.next), .media(.previous),
        .volume(up: true), .volume(up: false), .toggleMute,
        .brightness(up: true), .brightness(up: false),
        .gesture(.missionControl), .gesture(.appExpose), .gesture(.showDesktop), .gesture(.spaceLeft), .gesture(.spaceRight),
        .lock, .displayOff, .sleep,
    ]

    public var title: String {
        switch self {
        case .media(.playPause): "Play or pause"
        case .media(.next): "Next track"
        case .media(.previous): "Previous track"
        case .volume(let up): up ? "Volume up" : "Volume down"
        case .toggleMute: "Mute or unmute"
        case .brightness(let up): up ? "Brighter" : "Dimmer"
        case .openApp(_, let name): "Open \(name)"
        case .shortcut(_, let name): "Run \(name)"
        case .gesture(.missionControl): "Mission Control"
        case .gesture(.appExpose): "App Exposé"
        case .gesture(.showDesktop): "Show Desktop"
        case .gesture(.spaceLeft): "Space to the left"
        case .gesture(.spaceRight): "Space to the right"
        case .gesture(.zoomIn): "Zoom in"
        case .gesture(.zoomOut): "Zoom out"
        case .lock: "Lock the Mac"
        case .displayOff: "Display off"
        case .sleep: "Sleep the Mac"
        }
    }

    public var symbol: String {
        switch self {
        case .media(.playPause): "playpause"
        case .media(.next): "forward.end"
        case .media(.previous): "backward.end"
        case .volume(let up): up ? "speaker.plus" : "speaker.minus"
        case .toggleMute: "speaker.slash"
        case .brightness(let up): up ? "sun.max" : "sun.min"
        case .openApp: "app"
        case .shortcut: "square.stack.3d.up"
        case .gesture(.missionControl): "rectangle.3.group"
        case .gesture(.appExpose): "rectangle.stack"
        case .gesture(.showDesktop): "menubar.dock.rectangle"
        case .gesture(.spaceLeft): "arrow.left.square"
        case .gesture(.spaceRight): "arrow.right.square"
        case .gesture(.zoomIn): "plus.magnifyingglass"
        case .gesture(.zoomOut): "minus.magnifyingglass"
        case .lock: "lock"
        case .displayOff: "display"
        case .sleep: "moon"
        }
    }

    /// Steps that make sense to repeat while a button is held.
    public var repeats: Bool {
        switch self {
        case .volume, .brightness: true
        default: false
        }
    }

    var isComplete: Bool {
        switch self {
        case .openApp(let id, _): !id.isEmpty
        case .shortcut(let id, _): !id.isEmpty
        default: true
        }
    }

    /// The wire command for this action, or nil when it travels as input (gestures).
    /// `muted` is the Mac's current mute state, for the toggle.
    public func command(muted: Bool?) -> Command? {
        switch self {
        case .media(let m): .media(m)
        case .volume(let up): .stepVolume(up: up)
        case .toggleMute: .setMuted(!(muted ?? false))
        case .brightness(let up): .stepBrightness(up: up)
        case .openApp(let id, _): .launchApp(bundleID: id)
        case .shortcut(let id, _): .runShortcut(id: id, input: nil)
        case .gesture: nil
        case .lock: .power(.lock)
        case .displayOff: .power(.displayOff)
        case .sleep: .power(.sleep)
        }
    }

    /// The input event for actions that travel as input.
    public var inputEvent: InputEvent? {
        if case .gesture(let g) = self { return .gesture(g) }
        return nil
    }
}

extension FerryAction: Codable {
    enum CodingKeys: String, CodingKey { case action = "do", media, bundleID, name, id, gesture }
    enum Name: String, Codable {
        case media, volumeUp, volumeDown, toggleMute, brightnessUp, brightnessDown, openApp, shortcut, gesture, lock, displayOff, sleep
    }
    static let gestureNames: [(GestureShortcut, String)] = [
        (.missionControl, "missionControl"), (.appExpose, "appExpose"), (.showDesktop, "showDesktop"),
        (.spaceLeft, "spaceLeft"), (.spaceRight, "spaceRight"), (.zoomIn, "zoomIn"), (.zoomOut, "zoomOut"),
    ]

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        switch try c.decode(Name.self, forKey: .action) {
        case .media: self = .media(try c.decode(MediaAction.self, forKey: .media))
        case .volumeUp: self = .volume(up: true)
        case .volumeDown: self = .volume(up: false)
        case .toggleMute: self = .toggleMute
        case .brightnessUp: self = .brightness(up: true)
        case .brightnessDown: self = .brightness(up: false)
        case .openApp:
            self = .openApp(bundleID: try c.decode(String.self, forKey: .bundleID), name: (try? c.decode(String.self, forKey: .name)) ?? "app")
        case .shortcut:
            self = .shortcut(id: try c.decode(String.self, forKey: .id), name: (try? c.decode(String.self, forKey: .name)) ?? "Shortcut")
        case .gesture:
            let n = try c.decode(String.self, forKey: .gesture)
            guard let g = FerryAction.gestureNames.first(where: { $0.1 == n })?.0 else {
                throw DecodingError.dataCorruptedError(forKey: .gesture, in: c, debugDescription: "unknown gesture \(n)")
            }
            self = .gesture(g)
        case .lock: self = .lock
        case .displayOff: self = .displayOff
        case .sleep: self = .sleep
        }
    }

    public func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        switch self {
        case .media(let m): try c.encode(Name.media, forKey: .action); try c.encode(m, forKey: .media)
        case .volume(let up): try c.encode(up ? Name.volumeUp : .volumeDown, forKey: .action)
        case .toggleMute: try c.encode(Name.toggleMute, forKey: .action)
        case .brightness(let up): try c.encode(up ? Name.brightnessUp : .brightnessDown, forKey: .action)
        case .openApp(let id, let name):
            try c.encode(Name.openApp, forKey: .action); try c.encode(id, forKey: .bundleID); try c.encode(name, forKey: .name)
        case .shortcut(let id, let name):
            try c.encode(Name.shortcut, forKey: .action); try c.encode(id, forKey: .id); try c.encode(name, forKey: .name)
        case .gesture(let g):
            try c.encode(Name.gesture, forKey: .action)
            try c.encode(FerryAction.gestureNames.first { $0.0 == g }?.1 ?? "missionControl", forKey: .gesture)
        case .lock: try c.encode(Name.lock, forKey: .action)
        case .displayOff: try c.encode(Name.displayOff, forKey: .action)
        case .sleep: try c.encode(Name.sleep, forKey: .action)
        }
    }
}
