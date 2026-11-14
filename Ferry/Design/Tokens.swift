import SwiftUI

/// Loom's tokens (PRD section 8). The only colours Ferry uses.
enum Tok {
    static let paper = Color(hex: 0xF6F3EB)
    static let paper2 = Color(hex: 0xFBF9F4)
    static let ink = Color(hex: 0x284734)
    static let ink2 = Color(hex: 0x1F3328)
    static let sage = Color(hex: 0x8FA394)
    static let rule = Color(hex: 0xDAD5C8)
    static let tint1 = Color(hex: 0xE3E7DF)
    static let tint2 = Color(hex: 0xC9D3CA)
    static let tint3 = Color(hex: 0xA9B8AC)
    static let rust = Color(hex: 0x9C4A2E)
    static let inkPressed = Color(hex: 0x1F3A2A)

    static let corner: CGFloat = 2
    static let brandCurve = Animation.timingCurve(0.22, 0.8, 0.2, 1, duration: 0.34)
    static let feedback = Animation.easeInOut(duration: 0.15)

    private static let serifFace = "thmanyahserifdisplay-Light"
    private static func sansFace(medium: Bool) -> String { medium ? "thmanyahsans-Medium" : "thmanyahsans-Regular" }

    /// Thmanyah Serif Display Light, scaled with Dynamic Type unless `fixed`.
    static func serif(_ size: CGFloat, fixed: Bool = false) -> Font {
        fixed ? .custom(serifFace, fixedSize: size) : .custom(serifFace, size: size, relativeTo: .title)
    }

    static func sans(_ size: CGFloat, medium: Bool = false, fixed: Bool = false) -> Font {
        let name = sansFace(medium: medium)
        return fixed ? .custom(name, fixedSize: size) : .custom(name, size: size, relativeTo: .body)
    }

    /// The same faces for UIKit (the navigation bar's and segmented control's look), unscaled; the caller scales them.
    static func uiSerif(_ size: CGFloat) -> UIFont { UIFont(name: serifFace, size: size) ?? .systemFont(ofSize: size) }
    static func uiSans(_ size: CGFloat, medium: Bool = false) -> UIFont {
        UIFont(name: sansFace(medium: medium), size: size) ?? .systemFont(ofSize: size, weight: medium ? .medium : .regular)
    }
}

extension Color {
    init(hex: UInt32, opacity: Double = 1) {
        self.init(.sRGB, red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255, opacity: opacity)
    }
}

/// Paper or Night. Night is built only from Loom tokens (PRD section 8, "where Ferry goes past the contract").
struct Palette: Equatable, Sendable {
    var ground: Color
    var raised: Color
    var text: Color
    var quiet: Color
    var head: Color
    var line: Color
    var glass: Color
    var accent: Color
    var onAccent: Color
    var cap: Color
    var capEdge: Color
    var weave: Color
    var weaveOpacity: Double
    var isNight: Bool

    static let paper = Palette(ground: Tok.paper, raised: Tok.paper2, text: Tok.ink2, quiet: Tok.sage, head: Tok.ink,
                               line: Tok.rule, glass: Tok.paper.opacity(0.92), accent: Tok.ink, onAccent: Tok.paper,
                               cap: Tok.paper2, capEdge: Tok.ink.opacity(0.45), weave: Tok.ink, weaveOpacity: 0.13, isNight: false)

    static let night = Palette(ground: Tok.ink2, raised: Tok.ink, text: Tok.paper, quiet: Tok.sage, head: Tok.paper,
                               line: Tok.paper.opacity(0.14), glass: Tok.ink2.opacity(0.9), accent: Tok.paper, onAccent: Tok.ink2,
                               cap: Tok.ink, capEdge: Tok.paper.opacity(0.32), weave: Tok.paper, weaveOpacity: 0.09, isNight: true)
}

private struct PaletteKey: EnvironmentKey {
    static let defaultValue = Palette.paper
}

extension EnvironmentValues {
    var palette: Palette {
        get { self[PaletteKey.self] }
        set { self[PaletteKey.self] = newValue }
    }
}

enum Appearance: String, CaseIterable, Codable, Sendable {
    case paper, night, system

    var label: String {
        switch self {
        case .paper: String(localized: "Paper")
        case .night: String(localized: "Night")
        case .system: String(localized: "Follow the phone")
        }
    }

    func palette(for scheme: ColorScheme) -> Palette {
        switch self {
        case .paper: .paper
        case .night: .night
        case .system: scheme == .dark ? .night : .paper
        }
    }
}
