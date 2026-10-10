import Foundation

/// A rectangle in normalised canvas units: 0...1 on both axes, origin top left.
public struct NormalizedFrame: Codable, Sendable, Equatable, Hashable {
    /// The smallest side a control may have, as a fraction of the canvas.
    public static let minSide = 0.04

    public var x: Double
    public var y: Double
    public var width: Double
    public var height: Double

    public init(x: Double, y: Double, width: Double, height: Double) {
        self.x = x; self.y = y; self.width = width; self.height = height
    }

    public var midX: Double { x + width / 2 }
    public var midY: Double { y + height / 2 }
    public var maxX: Double { x + width }
    public var maxY: Double { y + height }

    /// Inside the canvas: each side between `minSide` and 1, then moved (never shrunk) to fit.
    /// Non-finite values fall back to a small centred frame.
    public func clamped() -> NormalizedFrame {
        let w = width.clamped(to: Self.minSide...1, default: 0.2)
        let h = height.clamped(to: Self.minSide...1, default: 0.2)
        let nx = x.clamped(to: 0...(1 - w), default: (1 - w) / 2)
        let ny = y.clamped(to: 0...(1 - h), default: (1 - h) / 2)
        return NormalizedFrame(x: nx, y: ny, width: w, height: h)
    }

    /// Snapped to a grid whose step is `gridX` by `gridY` canvas units (the editor's 22-point weave grid,
    /// converted for the canvas size). Sides are at least one step, and the result is clamped.
    public func snapped(gridX: Double, gridY: Double) -> NormalizedFrame {
        guard gridX > 0, gridY > 0, gridX.isFinite, gridY.isFinite else { return clamped() }
        func snap(_ v: Double, _ step: Double) -> Double { (v / step).rounded() * step }
        let w = max(snap(width, gridX), gridX), h = max(snap(height, gridY), gridY)
        var f = NormalizedFrame(x: max(0, snap(x, gridX)), y: max(0, snap(y, gridY)), width: min(w, 1), height: min(h, 1))
        // Hanging past the far edge: the last grid line that still fits.
        if f.maxX > 1 + 1e-9 { f.x = max(0, ((1 - f.width) / gridX + 1e-9).rounded(.down) * gridX) }
        if f.maxY > 1 + 1e-9 { f.y = max(0, ((1 - f.height) / gridY + 1e-9).rounded(.down) * gridY) }
        return f.clamped()
    }

    public func offsetBy(dx: Double, dy: Double) -> NormalizedFrame {
        NormalizedFrame(x: x + dx, y: y + dy, width: width, height: height)
    }

    public func intersects(_ o: NormalizedFrame) -> Bool {
        x < o.maxX && o.x < maxX && y < o.maxY && o.y < maxY
    }
}

/// One control on a layout.
public struct Control: Sendable, Equatable, Identifiable {
    public static let maxLabelLength = 40

    public var id: UUID
    public var kind: ControlKind
    public var frame: NormalizedFrame
    public var label: String
    /// An SF Symbol name shown with the label, optional.
    public var icon: String?

    public init(id: UUID = UUID(), kind: ControlKind, frame: NormalizedFrame, label: String, icon: String? = nil) {
        self.id = id
        self.kind = kind
        self.frame = frame
        self.label = label
        self.icon = icon
    }

    public func clamped() -> Control {
        var c = self
        c.frame = frame.clamped()
        c.label = String(label.trimmingCharacters(in: .whitespacesAndNewlines).prefix(Control.maxLabelLength))
        if c.label.isEmpty { c.label = kind.type.name }
        if let i = icon?.trimmingCharacters(in: .whitespaces), !i.isEmpty, i.count <= 64 { c.icon = i } else { c.icon = nil }
        c.kind = kind.clamped()
        return c
    }

    /// What the control sends, in a few words: "→", "⌥⌘P", "W A S D", "Pointer".
    public var summary: String { kind.summary }
}

extension Control: Codable {
    enum CodingKeys: String, CodingKey { case id, type, frame, label, icon, config }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = (try? c.decode(UUID.self, forKey: .id)) ?? UUID()
        frame = try c.decode(NormalizedFrame.self, forKey: .frame)
        label = (try? c.decode(String.self, forKey: .label)) ?? ""
        icon = try? c.decode(String.self, forKey: .icon)
        let type = try c.decode(ControlType.self, forKey: .type)
        switch type {
        case .button: kind = .button(try c.decode(ButtonConfig.self, forKey: .config))
        case .joystick: kind = .joystick(try c.decode(StickConfig.self, forKey: .config))
        case .tiltStick: kind = .tiltStick(try c.decode(StickConfig.self, forKey: .config))
        case .touchRegion: kind = .touchRegion(try c.decode(TouchRegionConfig.self, forKey: .config))
        case .clickRegion: kind = .clickRegion(try c.decode(ClickRegionConfig.self, forKey: .config))
        case .scrollRegion: kind = .scrollRegion(try c.decode(ScrollRegionConfig.self, forKey: .config))
        case .slider: kind = .slider(try c.decode(SliderConfig.self, forKey: .config))
        }
        self = clamped()
    }

    public func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(id, forKey: .id)
        try c.encode(kind.type, forKey: .type)
        try c.encode(frame, forKey: .frame)
        try c.encode(label, forKey: .label)
        try c.encodeIfPresent(icon, forKey: .icon)
        switch kind {
        case .button(let v): try c.encode(v, forKey: .config)
        case .joystick(let v), .tiltStick(let v): try c.encode(v, forKey: .config)
        case .touchRegion(let v): try c.encode(v, forKey: .config)
        case .clickRegion(let v): try c.encode(v, forKey: .config)
        case .scrollRegion(let v): try c.encode(v, forKey: .config)
        case .slider(let v): try c.encode(v, forKey: .config)
        }
    }
}

/// The kinds of control, for the editor's Add sheet and the file's `type` field.
public enum ControlType: String, Codable, Sendable, CaseIterable {
    case button, joystick, tiltStick, touchRegion, clickRegion, scrollRegion, slider

    public var name: String {
        switch self {
        case .button: "Button"
        case .joystick: "Joystick"
        case .tiltStick: "Tilt stick"
        case .touchRegion: "Touch region"
        case .clickRegion: "Click region"
        case .scrollRegion: "Scroll region"
        case .slider: "Slider"
        }
    }

    public var blurb: String {
        switch self {
        case .button: "Sends a key, a combination, a sequence or a Ferry action."
        case .joystick: "Drives four keys or the pointer with your thumb."
        case .tiltStick: "Drives four keys or the pointer as you tilt the phone."
        case .touchRegion: "Moves the pointer, relative for games or absolute across the display."
        case .clickRegion: "Left, right or both, with double, triple and long press."
        case .scrollRegion: "Scrolls up and down, or sideways."
        case .slider: "Sets the volume, steps the brightness or scrolls."
        }
    }

    public var symbol: String {
        switch self {
        case .button: "circle.circle"
        case .joystick: "l.joystick"
        case .tiltStick: "gyroscope"
        case .touchRegion: "hand.point.up.left"
        case .clickRegion: "cursorarrow.click"
        case .scrollRegion: "arrow.up.and.down"
        case .slider: "slider.horizontal.3"
        }
    }

    /// A fresh control of this type with sensible settings.
    public var defaultKind: ControlKind {
        switch self {
        case .button: .button(ButtonConfig(action: .key(KeyPress(KeyCode.space))))
        case .joystick: .joystick(StickConfig())
        case .tiltStick: .tiltStick(StickConfig(keys: .arrows))
        case .touchRegion: .touchRegion(TouchRegionConfig())
        case .clickRegion: .clickRegion(ClickRegionConfig())
        case .scrollRegion: .scrollRegion(ScrollRegionConfig())
        case .slider: .slider(SliderConfig())
        }
    }

    /// Default size in points, before the editor converts it for the canvas.
    public var defaultSize: (width: Double, height: Double) {
        switch self {
        case .button: (88, 88)
        case .joystick, .tiltStick: (176, 176)
        case .touchRegion: (220, 176)
        case .clickRegion: (132, 88)
        case .scrollRegion: (66, 220)
        case .slider: (66, 220)
        }
    }

    /// The label a new control starts with.
    public var defaultLabel: String {
        switch self {
        case .button: "Space"
        case .joystick: "Move"
        case .tiltStick: "Tilt"
        case .touchRegion: "Look"
        case .clickRegion: "Click"
        case .scrollRegion: "Scroll"
        case .slider: "Volume"
        }
    }
}

public enum ControlKind: Sendable, Equatable {
    case button(ButtonConfig)
    case joystick(StickConfig)
    case tiltStick(StickConfig)
    case touchRegion(TouchRegionConfig)
    case clickRegion(ClickRegionConfig)
    case scrollRegion(ScrollRegionConfig)
    case slider(SliderConfig)

    public var type: ControlType {
        switch self {
        case .button: .button
        case .joystick: .joystick
        case .tiltStick: .tiltStick
        case .touchRegion: .touchRegion
        case .clickRegion: .clickRegion
        case .scrollRegion: .scrollRegion
        case .slider: .slider
        }
    }

    public func clamped() -> ControlKind {
        switch self {
        case .button(let b): .button(b.clamped())
        case .joystick(let s): .joystick(s.clamped())
        case .tiltStick(let s): .tiltStick(s.clamped())
        case .touchRegion(let t): .touchRegion(t.clamped())
        case .clickRegion: self
        case .scrollRegion(let s): .scrollRegion(s.clamped())
        case .slider: self
        }
    }

    /// Every key code this control can press.
    public var keyCodes: [UInt16] {
        switch self {
        case .button(let b): b.action.keyCodes
        case .joystick(let s), .tiltStick(let s): s.drives == .keys ? s.keys.all : []
        default: []
        }
    }

    public var summary: String {
        switch self {
        case .button(let b): b.action.summary
        case .joystick(let s), .tiltStick(let s):
            s.drives == .pointer ? "Pointer" : s.keys.all.map { KeyCode.label(for: $0) }.joined(separator: " ")
        case .touchRegion(let t): t.mode == .relative ? "Relative pointer" : "Absolute pointer"
        case .clickRegion(let c): c.summary
        case .scrollRegion(let s): s.axis == .vertical ? "Scrolls up and down" : "Scrolls sideways"
        case .slider(let s): s.binding.name
        }
    }
}

// MARK: - Configurations

public struct ButtonConfig: Codable, Sendable, Equatable {
    public var action: ControlAction
    /// On: a key goes down on touch and up on release, like a real key, and the Mac repeats it while held.
    /// Off: one press per touch, sent the moment the finger lands. Modifier keys are always held while touched.
    public var repeatWhileHeld: Bool

    public init(action: ControlAction, repeatWhileHeld: Bool = true) {
        self.action = action
        self.repeatWhileHeld = repeatWhileHeld
    }

    func clamped() -> ButtonConfig { ButtonConfig(action: action.clamped(), repeatWhileHeld: repeatWhileHeld) }
}

/// What a stick drives.
public enum StickDrive: String, Codable, Sendable, CaseIterable {
    case keys, pointer
    public var name: String { self == .keys ? "Keys" : "Pointer" }
}

public enum StickDirections: String, Codable, Sendable, CaseIterable {
    /// One key at a time: the nearest of up, left, down, right.
    case four
    /// Diagonals press two keys at once.
    case eight
    public var name: String { self == .four ? "4-way" : "8-way" }
}

public struct StickKeys: Codable, Sendable, Equatable {
    public var up: UInt16
    public var left: UInt16
    public var down: UInt16
    public var right: UInt16

    public init(up: UInt16, left: UInt16, down: UInt16, right: UInt16) {
        self.up = up; self.left = left; self.down = down; self.right = right
    }

    public static let wasd = StickKeys(up: KeyCode.w, left: KeyCode.a, down: KeyCode.s, right: KeyCode.d)
    public static let arrows = StickKeys(up: KeyCode.up, left: KeyCode.left, down: KeyCode.down, right: KeyCode.right)

    /// Up, left, down, right.
    public var all: [UInt16] { [up, left, down, right] }

    public func code(_ d: StickDirection) -> UInt16 {
        switch d {
        case .up: up
        case .left: left
        case .down: down
        case .right: right
        }
    }
}

/// A joystick or a tilt stick (LAY-5, LAY-6, LAY-16).
public struct StickConfig: Codable, Sendable, Equatable {
    public static let deadZoneRange: ClosedRange<Double> = 0...0.8
    public static let speedRange: ClosedRange<Double> = 0.1...5
    public static let sensitivityRange: ClosedRange<Double> = 0...1

    public var drives: StickDrive
    /// Kept while driving the pointer, so switching back restores them.
    public var keys: StickKeys
    /// Fraction of the stick's travel that does nothing.
    public var deadZone: Double
    public var directions: StickDirections
    /// Pointer speed multiplier when driving the pointer.
    public var pointerSpeed: Double
    /// Tilt sticks only: 0 needs a 45 degree tilt for full travel, 1 needs 10 degrees.
    public var sensitivity: Double

    public init(drives: StickDrive = .keys, keys: StickKeys = .wasd, deadZone: Double = 0.2, directions: StickDirections = .eight,
                pointerSpeed: Double = 1, sensitivity: Double = 0.5) {
        self.drives = drives
        self.keys = keys
        self.deadZone = deadZone
        self.directions = directions
        self.pointerSpeed = pointerSpeed
        self.sensitivity = sensitivity
    }

    /// Degrees of tilt for full travel.
    public var fullTiltDegrees: Double { 45 - 35 * sensitivity }

    func clamped() -> StickConfig {
        StickConfig(drives: drives, keys: keys, deadZone: deadZone.clamped(to: Self.deadZoneRange, default: 0.2),
                    directions: directions, pointerSpeed: pointerSpeed.clamped(to: Self.speedRange, default: 1),
                    sensitivity: sensitivity.clamped(to: Self.sensitivityRange, default: 0.5))
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.init(drives: try c.decode(StickDrive.self, forKey: .drives),
                  keys: try c.decodeIfPresent(StickKeys.self, forKey: .keys) ?? .wasd,
                  deadZone: try c.decodeIfPresent(Double.self, forKey: .deadZone) ?? 0.2,
                  directions: try c.decodeIfPresent(StickDirections.self, forKey: .directions) ?? .eight,
                  pointerSpeed: try c.decodeIfPresent(Double.self, forKey: .pointerSpeed) ?? 1,
                  sensitivity: try c.decodeIfPresent(Double.self, forKey: .sensitivity) ?? 0.5)
        self = clamped()
    }
}

public enum PointerMode: String, Codable, Sendable, CaseIterable {
    /// Deltas without a cursor limit, sent raw for games and 3D apps (PAD-9).
    case relative
    /// The region maps onto the whole Mac display.
    case absolute
    public var name: String { self == .relative ? "Relative" : "Absolute" }
}

/// LAY-1.
public struct TouchRegionConfig: Codable, Sendable, Equatable {
    public static let speedRange: ClosedRange<Double> = 0.1...6

    public var mode: PointerMode
    /// Relative mode: points on the Mac per point on the phone.
    public var speed: Double
    /// A quick tap clicks. Off for camera regions in games, where a click would fire.
    public var tapClicks: Bool

    public init(mode: PointerMode = .relative, speed: Double = 1.5, tapClicks: Bool = false) {
        self.mode = mode
        self.speed = speed
        self.tapClicks = tapClicks
    }

    func clamped() -> TouchRegionConfig {
        TouchRegionConfig(mode: mode, speed: speed.clamped(to: Self.speedRange, default: 1.5), tapClicks: tapClicks)
    }
}

public enum ClickButton: String, Codable, Sendable, CaseIterable {
    case left, right
    /// Tap for the left button's press, hold half a second for a right click.
    case combined
    public var name: String {
        switch self {
        case .left: "Left"
        case .right: "Right"
        case .combined: "Combined"
        }
    }
}

public enum ClickPress: String, Codable, Sendable, CaseIterable {
    /// Button down on touch and up on release, so a held region drags or keeps firing.
    case single
    case double
    case triple
    /// Clicks only after the finger has stayed half a second.
    case long
    public var name: String {
        switch self {
        case .single: "Single"
        case .double: "Double"
        case .triple: "Triple"
        case .long: "Long press"
        }
    }
    public var count: Int {
        switch self {
        case .single, .long: 1
        case .double: 2
        case .triple: 3
        }
    }
}

/// LAY-2.
public struct ClickRegionConfig: Codable, Sendable, Equatable {
    public static let longPressSeconds = 0.5

    public var button: ClickButton
    public var press: ClickPress

    public init(button: ClickButton = .left, press: ClickPress = .single) {
        self.button = button
        self.press = press
    }

    public var summary: String {
        switch button {
        case .combined: "Tap left, hold right"
        case .left, .right: press == .single ? "\(button.name) click" : "\(button.name), \(press.name.lowercased())"
        }
    }
}

public enum ScrollAxis: String, Codable, Sendable, CaseIterable {
    case vertical, horizontal
    public var name: String { self == .vertical ? "Up and down" : "Sideways" }
}

/// LAY-3.
public struct ScrollRegionConfig: Codable, Sendable, Equatable {
    public static let speedRange: ClosedRange<Double> = 0.2...5

    public var axis: ScrollAxis
    public var speed: Double

    public init(axis: ScrollAxis = .vertical, speed: Double = 1.4) {
        self.axis = axis
        self.speed = speed
    }

    func clamped() -> ScrollRegionConfig { ScrollRegionConfig(axis: axis, speed: speed.clamped(to: Self.speedRange, default: 1.4)) }
}

public enum SliderBinding: String, Codable, Sendable, CaseIterable {
    /// Sets the Mac's output volume to the slider's position.
    case volume
    /// Steps the display brightness up or down as the thumb moves; springs back on release.
    case brightness
    /// Scrolls while pushed away from the centre, faster the further it goes; springs back on release.
    case scroll

    public var name: String {
        switch self {
        case .volume: "Volume"
        case .brightness: "Brightness"
        case .scroll: "Scroll"
        }
    }
}

/// LAY-17. The slider runs along the frame's longer side.
public struct SliderConfig: Codable, Sendable, Equatable {
    public var binding: SliderBinding
    public init(binding: SliderBinding = .volume) { self.binding = binding }
}
