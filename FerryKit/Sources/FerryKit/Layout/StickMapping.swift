import Foundation

public enum StickDirection: String, Sendable, CaseIterable, Hashable, Identifiable {
    case up, left, down, right
    public var id: String { rawValue }
}

/// A stick's deflection: x to the right, y up, each -1...1, magnitude at most 1.
public struct StickVector: Sendable, Equatable {
    public var x: Double
    public var y: Double

    public init(x: Double, y: Double) {
        self.x = x.isFinite ? x : 0
        self.y = y.isFinite ? y : 0
    }

    public static let zero = StickVector(x: 0, y: 0)

    public var magnitude: Double { (x * x + y * y).squareRoot() }

    /// Clamped to the unit circle.
    public var limited: StickVector {
        let m = magnitude
        return m > 1 ? StickVector(x: x / m, y: y / m) : self
    }
}

/// Turns a stick's deflection into keys or pointer motion (LAY-5, LAY-6, LAY-16). Pure, so it is tested here.
public enum StickMapper {
    /// Degrees a direction keeps its hold past its sector's edge, so a thumb resting on a boundary does not
    /// flicker between keys.
    public static let hysteresisDegrees = 6.0

    /// 0 inside the dead zone, rising to 1 at full travel.
    public static func strength(_ v: StickVector, deadZone: Double) -> Double {
        let m = min(v.magnitude, 1)
        let dz = min(max(deadZone, 0), 0.95)
        guard m > dz else { return 0 }
        return (m - dz) / (1 - dz)
    }

    /// The directions held for this deflection. With 8-way, diagonals hold two. `previous` is what was held a
    /// moment ago, for hysteresis.
    public static func directions(_ v: StickVector, deadZone: Double, mode: StickDirections,
                                  previous: Set<StickDirection> = []) -> Set<StickDirection> {
        guard strength(v, deadZone: deadZone) > 0 else { return [] }
        var angle = atan2(v.y, v.x) * 180 / .pi
        if angle < 0 { angle += 360 }
        let sectors = mode == .eight ? 8 : 4
        let width = 360.0 / Double(sectors)
        let table = mode == .eight ? eightWay : fourWay
        if let prev = table.firstIndex(of: previous), !previous.isEmpty {
            let centre = Double(prev) * width
            if angularDistance(angle, centre) <= width / 2 + hysteresisDegrees { return previous }
        }
        let index = Int(((angle + width / 2) / width).rounded(.down)) % sectors
        return table[index]
    }

    /// Key codes held for this deflection.
    public static func keys(_ v: StickVector, config: StickConfig, previous: Set<StickDirection> = []) -> (Set<StickDirection>, Set<UInt16>) {
        let dirs = directions(v, deadZone: config.deadZone, mode: config.directions, previous: previous)
        return (dirs, Set(dirs.map { config.keys.code($0) }))
    }

    /// Pointer velocity in Mac points per second, y down as on screen. The curve is squared past the dead
    /// zone, so small deflections are precise and full travel is fast.
    public static func pointerVelocity(_ v: StickVector, deadZone: Double, speed: Double) -> (dx: Double, dy: Double) {
        let s = strength(v, deadZone: deadZone)
        guard s > 0 else { return (0, 0) }
        let m = v.limited.magnitude
        let ux = v.x / m, uy = v.y / m
        let pps = 1400 * speed * s * s
        return (ux * pps, -uy * pps)
    }

    // Sector tables: index 0 is to the right, counting anticlockwise.
    static let eightWay: [Set<StickDirection>] = [[.right], [.up, .right], [.up], [.up, .left], [.left], [.down, .left], [.down], [.down, .right]]
    static let fourWay: [Set<StickDirection>] = [[.right], [.up], [.left], [.down]]

    static func angularDistance(_ a: Double, _ b: Double) -> Double {
        let d = abs(a - b).truncatingRemainder(dividingBy: 360)
        return d > 180 ? 360 - d : d
    }
}

/// Gravity in screen axes: x to the right of the screen as the person sees it, y to its top, z out of the glass.
public struct ScreenGravity: Sendable, Equatable {
    public var x: Double
    public var y: Double
    public var z: Double
    public init(x: Double, y: Double, z: Double) { self.x = x; self.y = y; self.z = z }
}

/// Tilt to deflection for the tilt stick (LAY-6), measured against the attitude when play started or the
/// stick was last recentred. Works with the phone held flat or upright like a steering wheel.
public enum TiltMapper {
    /// Tilt right (right edge down, or the wheel turned clockwise) gives +x; the top edge tipped away gives +y.
    public static func vector(_ g: ScreenGravity, reference r: ScreenGravity, fullTiltDegrees: Double) -> StickVector {
        let full = max(fullTiltDegrees, 1) * .pi / 180
        func roll(_ v: ScreenGravity) -> Double { asin(min(max(v.x, -1), 1)) }
        func pitch(_ v: ScreenGravity) -> Double { atan2(v.y, -v.z) }
        var dp = pitch(g) - pitch(r)
        if dp > .pi { dp -= 2 * .pi }
        if dp < -.pi { dp += 2 * .pi }
        let dr = roll(g) - roll(r)
        return StickVector(x: dr / full, y: dp / full).limited
    }
}

extension KeyCode {
    /// A key code this build knows by name.
    public static func isKnown(_ code: UInt16) -> Bool { labels[code] != nil }

    /// Keys in groups for the layout editor's key picker.
    public static let pickerGroups: [(name: String, codes: [UInt16])] = [
        ("Letters", [a, b, c, d, e, f, g, h, i, j, k, l, m, n, o, p, q, r, s, t, u, v, w, x, y, z]),
        ("Numbers", [one, two, three, four, five, six, seven, eight, nine, zero]),
        ("Keys", [space, returnKey, tab, escape, delete, forwardDelete, capsLock]),
        ("Arrows and pages", [up, down, left, right, home, end, pageUp, pageDown]),
        ("Modifiers", [shift, control, option, command, rightShift, rightControl, rightOption, rightCommand, function]),
        ("Function keys", functionKeys),
        ("Symbols", [minus, equal, leftBracket, rightBracket, backslash, semicolon, quote, comma, period, slash, grave]),
    ]

    /// A label that tells the right-hand modifiers from the left, for the key picker.
    public static func pickerLabel(for code: UInt16) -> String {
        switch code {
        case rightShift, rightControl, rightOption, rightCommand: "right " + label(for: code)
        default: label(for: code)
        }
    }

    /// A spoken name for VoiceOver, where the short label is a symbol.
    public static func spokenName(for code: UInt16) -> String {
        switch code {
        case left: "Left arrow"
        case right: "Right arrow"
        case up: "Up arrow"
        case down: "Down arrow"
        case command: "Command"
        case shift: "Shift"
        case option: "Option"
        case control: "Control"
        case rightCommand: "Right Command"
        case rightShift: "Right Shift"
        case rightOption: "Right Option"
        case rightControl: "Right Control"
        case forwardDelete: "Forward delete"
        case escape: "Escape"
        case returnKey: "Return"
        case pageUp: "Page up"
        case pageDown: "Page down"
        default: label(for: code)
        }
    }
}
