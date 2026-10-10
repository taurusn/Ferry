import SwiftUI
import AppKit

/// Loom's tokens (PRD section 8). The only colours Ferry Host uses.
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

    static func serif(_ size: CGFloat) -> Font { .custom("thmanyahserifdisplay-Light", fixedSize: size) }
    static func sans(_ size: CGFloat, medium: Bool = false) -> Font {
        .custom(medium ? "thmanyahsans-Medium" : "thmanyahsans-Regular", fixedSize: size)
    }
}

extension Color {
    init(hex: UInt32, opacity: Double = 1) {
        self.init(.sRGB, red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255, opacity: opacity)
    }
}

/// The small uppercase label above titles.
struct Eyebrow: View {
    let text: String
    var body: some View {
        Text(text.uppercased()).font(Tok.sans(11, medium: true)).tracking(1.5).foregroundStyle(Tok.sage)
    }
}

/// The Ferry mark: two woven squares joined by one thread (viewBox 168 × 72).
struct FerryMark: Shape {
    static let lines: [(CGPoint, CGPoint)] = [
        (CGPoint(x: 15, y: 24), CGPoint(x: 33, y: 24)), (CGPoint(x: 48, y: 15), CGPoint(x: 48, y: 33)),
        (CGPoint(x: 24, y: 39), CGPoint(x: 24, y: 57)), (CGPoint(x: 39, y: 48), CGPoint(x: 57, y: 48)),
        (CGPoint(x: 66, y: 36), CGPoint(x: 102, y: 36)),
        (CGPoint(x: 111, y: 24), CGPoint(x: 129, y: 24)), (CGPoint(x: 144, y: 15), CGPoint(x: 144, y: 33)),
        (CGPoint(x: 120, y: 39), CGPoint(x: 120, y: 57)), (CGPoint(x: 135, y: 48), CGPoint(x: 153, y: 48)),
    ]
    static let aspect: CGFloat = 168.0 / 72.0
    var only: Int?

    func path(in rect: CGRect) -> Path {
        let s = min(rect.width / 168, rect.height / 72)
        let ox = rect.midX - 84 * s, oy = rect.midY - 36 * s
        var p = Path()
        for (i, (a, b)) in FerryMark.lines.enumerated() where only == nil || only == i {
            p.move(to: CGPoint(x: ox + a.x * s, y: oy + a.y * s))
            p.addLine(to: CGPoint(x: ox + b.x * s, y: oy + b.y * s))
        }
        return p
    }
}

/// The mark drawing itself: the only working indicator (PRD section 8). Stops under Reduce Motion.
struct WeaveIndicator: View {
    var color: Color = Tok.ink
    var lineWidth: CGFloat = 1.6
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(.animation(paused: reduceMotion)) { ctx in
            let t = ctx.date.timeIntervalSinceReferenceDate
            ZStack {
                ForEach(0..<FerryMark.lines.count, id: \.self) { i in
                    let delays: [Double] = [0, 0.12, 0.12, 0.24, 0.3, 0.36, 0.48, 0.48, 0.6]
                    let phase = reduceMotion ? 0.5 : ((t - delays[i]).truncatingRemainder(dividingBy: 2.2) + 2.2).truncatingRemainder(dividingBy: 2.2) / 2.2
                    let (from, to) = WeaveIndicator.trim(phase)
                    FerryMark(only: i).trim(from: from, to: to)
                        .stroke(color, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                }
            }
            .aspectRatio(FerryMark.aspect, contentMode: .fit)
        }
        .accessibilityLabel("Working")
    }

    /// Draw in (0 to 38%), hold (to 58%), clear the same way (to 96%).
    static func trim(_ p: Double) -> (CGFloat, CGFloat) {
        let ease = { (x: Double) -> Double in x < 0.5 ? 2 * x * x : 1 - pow(-2 * x + 2, 2) / 2 }
        if p < 0.38 { return (0, CGFloat(ease(p / 0.38))) }
        if p < 0.58 { return (0, 1) }
        if p < 0.96 { return (CGFloat(ease((p - 0.58) / 0.38)), 1) }
        return (1, 1)
    }
}

/// A Loom button: ink fill or ink outline, 2-point corners.
struct LoomButtonStyle: ButtonStyle {
    enum Kind { case ink, line, quiet }
    var kind: Kind = .ink
    var small = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(Tok.sans(small ? 13 : 15, medium: true))
            .padding(.horizontal, small ? 14 : 18)
            .frame(height: small ? 30 : 40)
            .foregroundStyle(kind == .ink ? Tok.paper : Tok.ink)
            .background(
                RoundedRectangle(cornerRadius: Tok.corner)
                    .fill(kind == .ink ? (configuration.isPressed ? Tok.inkPressed : Tok.ink) : (configuration.isPressed ? Tok.tint1 : .clear))
            )
            .overlay(RoundedRectangle(cornerRadius: Tok.corner).stroke(kind == .line ? Tok.ink : .clear, lineWidth: 1))
            .contentShape(Rectangle())
            .animation(Tok.feedback, value: configuration.isPressed)
    }
}

/// The page ground: paper with the woven dots.
struct WeaveBackground: View {
    var color: Color = Tok.ink
    var opacity: Double = 0.13

    var body: some View {
        Canvas { ctx, size in
            let tile: CGFloat = 44
            var p = Path()
            var y: CGFloat = 0
            while y < size.height + tile {
                var x: CGFloat = 0
                while x < size.width + tile {
                    p.move(to: CGPoint(x: x + 8.5, y: y + 11)); p.addLine(to: CGPoint(x: x + 13.5, y: y + 11))
                    p.move(to: CGPoint(x: x + 33, y: y + 8.5)); p.addLine(to: CGPoint(x: x + 33, y: y + 13.5))
                    p.move(to: CGPoint(x: x + 11, y: y + 30.5)); p.addLine(to: CGPoint(x: x + 11, y: y + 35.5))
                    p.move(to: CGPoint(x: x + 30.5, y: y + 33)); p.addLine(to: CGPoint(x: x + 35.5, y: y + 33))
                    x += tile
                }
                y += tile
            }
            ctx.stroke(p, with: .color(color.opacity(opacity)), style: StrokeStyle(lineWidth: 1.3, lineCap: .round))
        }
        .allowsHitTesting(false)
    }
}

enum MarkImage {
    /// A template image of the mark for the menu bar.
    static func menuBar(filled: Bool) -> NSImage {
        let size = NSSize(width: 26, height: 12)
        let image = NSImage(size: size, flipped: true) { rect in
            let s = min(rect.width / 168, rect.height / 72)
            let ox = rect.midX - 84 * s, oy = rect.midY - 36 * s
            let path = NSBezierPath()
            for (a, b) in FerryMark.lines {
                path.move(to: NSPoint(x: ox + a.x * s, y: oy + a.y * s))
                path.line(to: NSPoint(x: ox + b.x * s, y: oy + b.y * s))
            }
            path.lineWidth = filled ? 2.3 : 1.7
            path.lineCapStyle = .round
            NSColor.black.setStroke()
            path.stroke()
            return true
        }
        image.isTemplate = true
        image.accessibilityDescription = "Ferry Host"
        return image
    }
}
