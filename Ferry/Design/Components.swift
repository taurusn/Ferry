import SwiftUI
import FerryKit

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

/// The mark drawing itself: the only working indicator. Shows whole under Reduce Motion.
struct WeaveIndicator: View {
    var color: Color?
    var lineWidth: CGFloat = 1.8
    var once = false
    @Environment(\.palette) private var palette
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var start = Date()

    var body: some View {
        TimelineView(.animation(paused: reduceMotion)) { ctx in
            let t = ctx.date.timeIntervalSince(start)
            ZStack {
                ForEach(0..<FerryMark.lines.count, id: \.self) { i in
                    let delays: [Double] = [0, 0.12, 0.12, 0.24, 0.3, 0.36, 0.48, 0.48, 0.6]
                    let (from, to) = reduceMotion ? (CGFloat(0), CGFloat(1)) : WeaveIndicator.trim(t - delays[i], once: once)
                    FerryMark(only: i).trim(from: from, to: to)
                        .stroke(color ?? palette.head, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                }
            }
            .aspectRatio(FerryMark.aspect, contentMode: .fit)
        }
        .accessibilityHidden(true)
    }

    /// Draw (0 to 38 percent of 2.2 s), hold (to 58), clear the same way (to 96). `once` stops after drawing.
    static func trim(_ t: Double, once: Bool) -> (CGFloat, CGFloat) {
        guard t > 0 else { return (0, 0) }
        let ease = { (x: Double) -> Double in x < 0.5 ? 2 * x * x : 1 - pow(-2 * x + 2, 2) / 2 }
        let period = 2.2
        if once {
            let p = min(t / (period * 0.38), 1)
            return (0, CGFloat(ease(p)))
        }
        let p = t.truncatingRemainder(dividingBy: period) / period
        if p < 0.38 { return (0, CGFloat(ease(p / 0.38))) }
        if p < 0.58 { return (0, 1) }
        if p < 0.96 { return (CGFloat(ease((p - 0.58) / 0.38)), 1) }
        return (1, 1)
    }
}

/// The page ground: the woven dots at 22-point spacing.
struct WeaveBackground: View {
    @Environment(\.palette) private var palette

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
            ctx.stroke(p, with: .color(palette.weave.opacity(palette.weaveOpacity)), style: StrokeStyle(lineWidth: 1.3, lineCap: .round))
        }
        .background(palette.ground)
        .allowsHitTesting(false)
    }
}

struct Eyebrow: View {
    let text: LocalizedStringKey
    @Environment(\.palette) private var palette
    var body: some View {
        Text(text).textCase(.uppercase).font(Tok.sans(11, medium: true, fixed: true)).tracking(1.5).foregroundStyle(palette.quiet)
    }
}

/// Loom buttons: ink fill, ink outline, or quiet text; 2-point corners; the action as the label.
struct LoomButtonStyle: ButtonStyle {
    enum Kind { case fill, line, quiet }
    var kind: Kind = .fill
    var height: CGFloat = 50
    @Environment(\.palette) private var palette
    @Environment(\.isEnabled) private var enabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(Tok.sans(15, medium: true))
            .frame(maxWidth: .infinity)
            .frame(height: height)
            .foregroundStyle(kind == .fill ? palette.onAccent : palette.head)
            .background(
                RoundedRectangle(cornerRadius: Tok.corner).fill(
                    kind == .fill ? palette.accent.opacity(configuration.isPressed ? 0.85 : 1) : (configuration.isPressed ? palette.line : .clear)
                )
            )
            .overlay(RoundedRectangle(cornerRadius: Tok.corner).stroke(kind == .line ? palette.head : .clear, lineWidth: 1))
            .opacity(enabled ? 1 : 0.4)
            .contentShape(Rectangle())
            .animation(Tok.feedback, value: configuration.isPressed)
    }
}

/// The connection dot: its shape carries the state (PRD CONN-6).
struct StatusDot: View {
    enum State: Equatable { case good, fair, lost, idle }
    var state: State
    @Environment(\.palette) private var palette

    var body: some View {
        Group {
            switch state {
            case .good: Circle().fill(palette.head)
            case .fair: Circle().stroke(palette.head, lineWidth: 2)
            case .lost: Rectangle().fill(Tok.rust).rotationEffect(.degrees(45)).padding(1)
            case .idle: Circle().fill(Tok.tint3)
            }
        }
        .frame(width: 9, height: 9)
        .accessibilityHidden(true)
    }
}

/// Floating glass panel: paper at 92 percent with a blur, a hairline, 2-point corners.
struct Glass: ViewModifier {
    @Environment(\.palette) private var palette
    func body(content: Content) -> some View {
        content
            .background(.ultraThinMaterial.opacity(0.6), in: RoundedRectangle(cornerRadius: Tok.corner))
            .background(palette.glass, in: RoundedRectangle(cornerRadius: Tok.corner))
            .overlay(RoundedRectangle(cornerRadius: Tok.corner).stroke(palette.line, lineWidth: 1))
    }
}

extension View {
    func glass() -> some View { modifier(Glass()) }
}

/// Line icons drawn in Ferry's own stroke style, by SF Symbol where one fits.
struct Icon: View {
    let name: String
    var size: CGFloat = 20
    var body: some View {
        Image(systemName: name).font(.system(size: size * 0.85, weight: .regular)).frame(width: size, height: size)
    }
}

/// A notice for failures only: paper text on rust (PRD section 8).
struct FailNotice: View {
    let text: LocalizedStringKey
    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Icon(name: "wifi.exclamationmark", size: 18)
            Text(text).font(Tok.sans(13, medium: true)).fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .foregroundStyle(Tok.paper)
        .padding(.horizontal, 12).padding(.vertical, 10)
        .background(RoundedRectangle(cornerRadius: Tok.corner).fill(Tok.rust))
    }
}
