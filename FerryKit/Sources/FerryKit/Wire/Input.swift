import Foundation

public enum MouseButton: UInt8, Sendable, Codable, CaseIterable {
    case left = 0, right = 1, middle = 2
}

/// Scroll gesture phase, mirroring NSEvent's phases.
public enum ScrollPhase: UInt8, Sendable, Codable {
    case none = 0, mayBegin, began, changed, ended, cancelled
}

/// Momentum phase after the fingers lift.
public enum MomentumPhase: UInt8, Sendable, Codable {
    case none = 0, began, changed, ended
}

/// Trackpad gestures that macOS has no public way to synthesise, sent as their shortcut equivalents.
public enum GestureShortcut: UInt8, Sendable, Codable, CaseIterable {
    case missionControl = 0, appExpose, showDesktop, spaceLeft, spaceRight, zoomIn, zoomOut
}

/// Modifier keys held with an input, independent of any platform type.
public struct ModifierKeys: OptionSet, Sendable, Codable, Hashable {
    public let rawValue: UInt8
    public init(rawValue: UInt8) { self.rawValue = rawValue }

    public static let shift = ModifierKeys(rawValue: 1 << 0)
    public static let control = ModifierKeys(rawValue: 1 << 1)
    public static let option = ModifierKeys(rawValue: 1 << 2)
    public static let command = ModifierKeys(rawValue: 1 << 3)
    public static let function = ModifierKeys(rawValue: 1 << 4)
    public static let capsLock = ModifierKeys(rawValue: 1 << 5)
}

/// One piece of hot input. Pointer motion is in points; absolute positions are 0...1 within a display.
public enum InputEvent: Sendable, Equatable {
    /// Relative pointer motion. `raw` means relative mode for games: deltas without cursor clamping.
    case move(dx: Float, dy: Float, raw: Bool)
    /// Absolute pointer position on a display, normalised to 0...1.
    case moveTo(display: UInt32, x: Float, y: Float)
    case button(MouseButton, down: Bool, modifiers: ModifierKeys)
    case scroll(dx: Float, dy: Float, phase: ScrollPhase, momentum: MomentumPhase)
    /// A physical key by its Mac virtual key code.
    case key(code: UInt16, down: Bool, modifiers: ModifierKeys)
    /// A typing edit: delete `delete` characters Ferry typed earlier in `epoch`, then insert `insert`.
    case text(epoch: UInt32, delete: UInt16, insert: String)
    /// Everything the phone holds right now; the host re-presses or releases to match.
    case heartbeat(heldKeys: [UInt16], heldButtons: [MouseButton])
    case gesture(GestureShortcut)
}

/// A hot input frame: sequence number and the phone's monotonic send time travel with every event.
public struct InputMessage: Sendable, Equatable {
    public var seq: UInt32
    /// Phone monotonic clock in nanoseconds at the moment of the touch that produced this event.
    public var touchTime: UInt64
    public var event: InputEvent

    public init(seq: UInt32, touchTime: UInt64, event: InputEvent) {
        self.seq = seq
        self.touchTime = touchTime
        self.event = event
    }

    private enum Subtype: UInt8 {
        case move = 1, moveTo, button, scroll, key, text, heartbeat, gesture
    }

    /// Longest text a single edit may carry, in UTF-8 bytes.
    public static let maxTextBytes = 4096

    public func encoded() -> Data {
        var w = ByteWriter(capacity: 32)
        func header(_ s: Subtype) {
            w.u8(s.rawValue)
            w.u32(seq)
            w.u64(touchTime)
        }
        switch event {
        case let .move(dx, dy, raw):
            header(.move); w.f32(dx); w.f32(dy); w.u8(raw ? 1 : 0)
        case let .moveTo(display, x, y):
            header(.moveTo); w.u32(display); w.f32(x); w.f32(y)
        case let .button(b, down, mods):
            header(.button); w.u8(b.rawValue); w.u8(down ? 1 : 0); w.u8(mods.rawValue)
        case let .scroll(dx, dy, phase, momentum):
            header(.scroll); w.f32(dx); w.f32(dy); w.u8(phase.rawValue); w.u8(momentum.rawValue)
        case let .key(code, down, mods):
            header(.key); w.u16(code); w.u8(down ? 1 : 0); w.u8(mods.rawValue)
        case let .text(epoch, delete, insert):
            header(.text); w.u32(epoch); w.u16(delete)
            var utf8 = Data(insert.utf8)
            if utf8.count > InputMessage.maxTextBytes {
                // Cut on a scalar boundary: a cut inside a multi-byte sequence is invalid UTF-8 the decoder rejects.
                var cut = InputMessage.maxTextBytes
                while cut > 0, utf8[cut] & 0xC0 == 0x80 { cut -= 1 }
                utf8 = utf8.prefix(cut)
            }
            w.u16(UInt16(utf8.count)); w.bytes(utf8)
        case let .heartbeat(keys, buttons):
            header(.heartbeat)
            let ks = keys.prefix(32)
            w.u8(UInt8(ks.count)); ks.forEach { w.u16($0) }
            w.u8(buttons.reduce(0) { $0 | (1 << $1.rawValue) })
        case let .gesture(g):
            header(.gesture); w.u8(g.rawValue)
        }
        return w.data
    }

    public init(decoding data: Data) throws {
        var r = ByteReader(data)
        let raw = try r.u8()
        guard let subtype = Subtype(rawValue: raw) else { throw WireError.unknownSubtype(raw) }
        seq = try r.u32()
        touchTime = try r.u64()
        func flag() throws -> Bool { try r.u8() != 0 }
        func button() throws -> MouseButton {
            let v = try r.u8()
            guard let b = MouseButton(rawValue: v) else { throw WireError.invalidValue("button \(v)") }
            return b
        }
        switch subtype {
        case .move:
            event = .move(dx: try r.f32(), dy: try r.f32(), raw: try flag())
        case .moveTo:
            let display = try r.u32()
            let x = try r.f32(), y = try r.f32()
            guard (0...1).contains(x), (0...1).contains(y) else { throw WireError.invalidValue("position") }
            event = .moveTo(display: display, x: x, y: y)
        case .button:
            event = .button(try button(), down: try flag(), modifiers: ModifierKeys(rawValue: try r.u8()))
        case .scroll:
            let dx = try r.f32(), dy = try r.f32()
            guard let phase = ScrollPhase(rawValue: try r.u8()),
                  let momentum = MomentumPhase(rawValue: try r.u8()) else { throw WireError.invalidValue("scroll phase") }
            event = .scroll(dx: dx, dy: dy, phase: phase, momentum: momentum)
        case .key:
            event = .key(code: try r.u16(), down: try flag(), modifiers: ModifierKeys(rawValue: try r.u8()))
        case .text:
            let epoch = try r.u32()
            let delete = try r.u16()
            let n = Int(try r.u16())
            guard n <= InputMessage.maxTextBytes else { throw WireError.invalidValue("text too long") }
            guard let s = String(data: try r.bytes(n), encoding: .utf8) else { throw WireError.invalidUTF8 }
            event = .text(epoch: epoch, delete: delete, insert: s)
        case .heartbeat:
            let count = Int(try r.u8())
            guard count <= 32 else { throw WireError.invalidValue("too many held keys") }
            var keys: [UInt16] = []
            for _ in 0..<count { keys.append(try r.u16()) }
            let mask = try r.u8()
            event = .heartbeat(heldKeys: keys, heldButtons: MouseButton.allCases.filter { mask & (1 << $0.rawValue) != 0 })
        case .gesture:
            let v = try r.u8()
            guard let g = GestureShortcut(rawValue: v) else { throw WireError.invalidValue("gesture \(v)") }
            event = .gesture(g)
        }
        guard r.isAtEnd else { throw WireError.invalidValue("trailing bytes") }
    }
}
