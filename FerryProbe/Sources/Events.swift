import AppKit

/// Screen geometry. AppKit uses a bottom-left origin with y up; CGEvent uses the
/// top-left of the main display with y down. Both are logged.
@MainActor
enum Geo {
    static var mainHeight: CGFloat { CGDisplayBounds(CGMainDisplayID()).height }

    static func toCG(_ r: CGRect) -> CGRect {
        CGRect(x: r.minX, y: mainHeight - r.maxY, width: r.width, height: r.height)
    }

    static func toCG(_ p: CGPoint) -> CGPoint { CGPoint(x: p.x, y: mainHeight - p.y) }

    static func screenRect(of view: NSView) -> CGRect {
        guard let w = view.window else { return .zero }
        return w.convertToScreen(view.convert(view.bounds, to: nil))
    }

    static func frameFields(_ view: NSView) -> [(String, JSONValue)] {
        let ak = screenRect(of: view)
        let cg = toCG(ak)
        return [
            ("frame_cg", .rect(cg)),
            ("frame_appkit", .rect(ak)),
            ("center_cg", .point(CGPoint(x: cg.midX, y: cg.midY))),
        ]
    }
}

/// Field builders shared by the native areas.
@MainActor
enum Ev {
    static func modifierNames(_ f: NSEvent.ModifierFlags) -> JSONValue {
        var n: [JSONValue] = []
        if f.contains(.capsLock) { n.append("capsLock") }
        if f.contains(.shift) { n.append("shift") }
        if f.contains(.control) { n.append("control") }
        if f.contains(.option) { n.append("option") }
        if f.contains(.command) { n.append("command") }
        if f.contains(.numericPad) { n.append("numericPad") }
        if f.contains(.help) { n.append("help") }
        if f.contains(.function) { n.append("function") }
        return .array(n)
    }

    static func modifierFields(_ f: NSEvent.ModifierFlags) -> [(String, JSONValue)] {
        [("modifierFlags", modifierNames(f)), ("modifierFlags_raw", .int(Int(f.rawValue)))]
    }

    /// Who posted the event: pid 0 / state 1 is the HID system; a posting app shows its own pid.
    static func source(_ e: NSEvent) -> JSONValue {
        guard let cg = e.cgEvent else { return .null }
        return [
            "pid": .int64(cg.getIntegerValueField(.eventSourceUnixProcessID)),
            "state_id": .int64(cg.getIntegerValueField(.eventSourceStateID)),
            "user_data": .int64(cg.getIntegerValueField(.eventSourceUserData)),
        ]
    }

    static func keyFields(_ e: NSEvent) -> [(String, JSONValue)] {
        var f: [(String, JSONValue)] = [("keyCode", .int(Int(e.keyCode)))]
        if e.type == .keyDown || e.type == .keyUp {
            f.append(("characters", .str(e.characters)))
            f.append(("charactersIgnoringModifiers", .str(e.charactersIgnoringModifiers)))
            f.append(("isARepeat", .bool(e.isARepeat)))
        }
        f += modifierFields(e.modifierFlags)
        f.append(("ts", .num(e.timestamp)))
        f.append(("src", source(e)))
        return f
    }

    static func mouseFields(_ e: NSEvent, in view: NSView) -> [(String, JSONValue)] {
        let win = e.locationInWindow
        let local = view.convert(win, from: nil)
        let screenAK = (e.window ?? view.window)?.convertPoint(toScreen: win) ?? win
        let screenCG = e.cgEvent?.location ?? Geo.toCG(screenAK)
        var f: [(String, JSONValue)] = [
            ("button", .int(e.buttonNumber)),
            ("clickCount", .int(e.clickCount)),
            ("window", .point(win)),
            ("screen_appkit", .point(screenAK)),
            ("screen_cg", .point(screenCG)),
            ("local", .point(local)),
        ]
        f += modifierFields(e.modifierFlags)
        f.append(("pressure", .num(e.pressure)))
        f.append(("ts", .num(e.timestamp)))
        f.append(("src", source(e)))
        if let cg = e.cgEvent {
            f.append(("cg_click_state", .int64(cg.getIntegerValueField(.mouseEventClickState))))
        }
        return f
    }

    static func phaseName(_ p: NSEvent.Phase) -> String {
        if p.rawValue == 0 { return "none" }
        var n: [String] = []
        if p.contains(.mayBegin) { n.append("mayBegin") }
        if p.contains(.began) { n.append("began") }
        if p.contains(.stationary) { n.append("stationary") }
        if p.contains(.changed) { n.append("changed") }
        if p.contains(.ended) { n.append("ended") }
        if p.contains(.cancelled) { n.append("cancelled") }
        return n.joined(separator: "|")
    }

    static func eventTypeName(_ t: NSEvent.EventType) -> String {
        switch t {
        case .leftMouseDown: return "mouseDown"
        case .leftMouseUp: return "mouseUp"
        case .rightMouseDown: return "rightMouseDown"
        case .rightMouseUp: return "rightMouseUp"
        case .otherMouseDown: return "otherMouseDown"
        case .otherMouseUp: return "otherMouseUp"
        case .leftMouseDragged: return "mouseDragged"
        case .rightMouseDragged: return "rightMouseDragged"
        case .otherMouseDragged: return "otherMouseDragged"
        default: return "event\(t.rawValue)"
        }
    }
}

/// Tracks key and modifier holds across every area so key-ups carry how long the key was down.
@MainActor
struct KeyTracker {
    struct Held {
        let downTs: Double
        var repeats: Int
        let name: String
    }
    private(set) var held: [UInt16: Held] = [:]

    /// keyCode -> (name, device-specific mask in the raw flags, generic flag)
    static let modifierKeys: [UInt16: (String, UInt, NSEvent.ModifierFlags)] = [
        56: ("shift", 0x2, .shift), 60: ("rightShift", 0x4, .shift),
        59: ("control", 0x1, .control), 62: ("rightControl", 0x2000, .control),
        58: ("option", 0x20, .option), 61: ("rightOption", 0x40, .option),
        55: ("command", 0x8, .command), 54: ("rightCommand", 0x10, .command),
        63: ("function", 0, .function), 57: ("capsLock", 0, .capsLock),
    ]

    var heldNames: [String] { held.values.sorted { $0.downTs < $1.downTs }.map(\.name) }

    mutating func reset() { held.removeAll() }

    mutating func update(_ e: NSEvent) -> [(String, JSONValue)] {
        let code = e.keyCode
        let ts = e.timestamp
        switch e.type {
        case .keyDown:
            if e.isARepeat {
                guard var h = held[code] else { return [("unmatched", true)] }
                h.repeats += 1
                held[code] = h
                return [("repeat_index", .int(h.repeats)), ("since_down_s", .num(ts - h.downTs))]
            }
            let already = held[code] != nil
            let name = Self.displayName(e)
            held[code] = Held(downTs: ts, repeats: 0, name: name)
            return already ? [("already_down", true)] : []
        case .keyUp:
            guard let h = held.removeValue(forKey: code) else { return [("unmatched", true)] }
            return [("held_s", .num(ts - h.downTs)), ("repeats", .int(h.repeats))]
        case .flagsChanged:
            guard let (name, device, generic) = Self.modifierKeys[code] else {
                return [("key", .string("keyCode\(code)")), ("pressed", .null)]
            }
            if code == 57 {
                return [("key", "capsLock"), ("pressed", .null), ("capsLockOn", .bool(e.modifierFlags.contains(.capsLock)))]
            }
            let raw = e.modifierFlags.rawValue
            let deviceBits: UInt = 0x207F
            let pressed: Bool
            if device != 0 && raw & deviceBits != 0 {
                pressed = raw & device != 0
            } else {
                pressed = e.modifierFlags.contains(generic)
            }
            var f: [(String, JSONValue)] = [("key", .string(name)), ("pressed", .bool(pressed))]
            if pressed {
                if held[code] != nil { f.append(("already_down", true)) }
                held[code] = Held(downTs: ts, repeats: 0, name: name)
            } else if let h = held.removeValue(forKey: code) {
                f.append(("held_s", .num(ts - h.downTs)))
            } else {
                f.append(("unmatched", true))
            }
            return f
        default:
            return []
        }
    }

    static func displayName(_ e: NSEvent) -> String {
        switch e.keyCode {
        case 49: return "space"
        case 36: return "return"
        case 48: return "tab"
        case 51: return "delete"
        case 53: return "escape"
        case 123: return "left"
        case 124: return "right"
        case 125: return "down"
        case 126: return "up"
        default:
            let c = e.charactersIgnoringModifiers ?? ""
            if let s = c.unicodeScalars.first, s.value >= 0x20, !(0xF700...0xF8FF).contains(s.value) { return c }
            return "key\(e.keyCode)"
        }
    }
}
