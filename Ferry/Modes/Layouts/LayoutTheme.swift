import SwiftUI
import FerryKit

/// A layout's ground and the colours its controls are drawn in, from Loom's tokens only (LAY-8).
/// Light grounds draw controls in ink with inked cap edges at 45 percent; dark grounds draw them in paper.
struct LayoutTheme {
    let background: LayoutBackground

    var dark: Bool { background.isDark }

    var ground: Color {
        switch background {
        case .paper: Tok.paper
        case .night: Tok.ink2
        case .tint1: Tok.tint1
        case .tint2: Tok.tint2
        case .ink: Tok.ink
        }
    }

    /// Text and marks on the ground.
    var ink: Color { dark ? Tok.paper : Tok.ink }
    /// Quieter text: key hints under a label.
    var hint: Color { dark ? Tok.paper.opacity(0.62) : Tok.ink.opacity(0.62) }
    var capFill: Color { dark ? Tok.paper.opacity(0.05) : Tok.paper2 }
    var capEdge: Color { dark ? Tok.paper.opacity(0.35) : Tok.ink.opacity(0.45) }
    var pressedFill: Color { dark ? Tok.paper : Tok.ink }
    var pressedInk: Color { dark ? Tok.ink : Tok.paper }
    var regionEdge: Color { dark ? Tok.paper.opacity(0.25) : Tok.ink.opacity(0.3) }
    var regionText: Color { dark ? Tok.paper.opacity(0.6) : Tok.ink.opacity(0.62) }
    var regionTouched: Color { dark ? Tok.paper.opacity(0.06) : Tok.ink.opacity(0.05) }
    var stickRing: Color { dark ? Tok.paper.opacity(0.28) : Tok.ink.opacity(0.35) }
    var stickFill: Color { dark ? Tok.paper.opacity(0.04) : Tok.ink.opacity(0.04) }
    var knob: Color { dark ? Tok.paper.opacity(0.9) : Tok.ink.opacity(0.88) }
    var track: Color { dark ? Tok.paper.opacity(0.2) : Tok.tint3 }

    /// The app palette with this ground, for the weave, glass chips and the status dot.
    var palette: Palette {
        var p = dark ? Palette.night : Palette.paper
        p.ground = ground
        if background == .ink { p.glass = Tok.ink2.opacity(0.9) }
        return p
    }
}

/// What one control looks like at this moment. Each control observes only its own, so a moving stick
/// redraws one view.
@MainActor @Observable
final class ControlLive {
    var pressed = false
    /// Stick knob, -1...1 with y down.
    var knob: CGPoint = .zero
    /// Finger position inside a region, 0...1, while touched.
    var point: CGPoint?
    /// Slider thumb, 0...1, nil while unknown.
    var value: Double?
    /// An honest state, such as "Tilt needs a real iPhone".
    var note: String?
}

/// Draws one control in Ferry's style. Shared by play, the editor and the list thumbnails.
struct ControlFace: View {
    let control: Control
    let theme: LayoutTheme
    /// The control's size in points on screen.
    let size: CGSize
    var live: ControlLive?
    var editing = false
    /// The size the shape is decided on (round or cap). The editor passes the size in play, so a scaled
    /// canvas shows the same shapes.
    var shapeBasis: CGSize?

    var body: some View {
        ZStack {
            switch control.kind {
            case .button: button
            case .joystick(let s): stick(s, tilt: false)
            case .tiltStick(let s): stick(s, tilt: true)
            case .touchRegion(let t): region(icon: t.mode == .relative ? nil : "cursorarrow", dashed: true)
            case .clickRegion(let c): clickRegion(c)
            case .scrollRegion(let s): region(icon: s.axis == .vertical ? "arrow.up.and.down" : "arrow.left.and.right", dashed: true)
            case .slider(let s): slider(s)
            }
            if editing, !isRect {
                // The frame's bounds, so a round control can be placed against its neighbours.
                Rectangle().stroke(theme.regionEdge, style: StrokeStyle(lineWidth: 1, dash: [3, 3]))
            }
        }
        .frame(width: size.width, height: size.height)
        .accessibilityHidden(true)
    }

    private var pressed: Bool { live?.pressed ?? false }
    private var side: CGFloat { min(size.width, size.height) }

    /// Buttons close to square draw round, as in the sketch; others draw as caps.
    static func isRound(_ size: CGSize) -> Bool {
        guard size.width > 0, size.height > 0 else { return false }
        let r = size.width / size.height
        return r > 0.8 && r < 1.25 && min(size.width, size.height) <= 140
    }

    private var isRect: Bool {
        switch control.kind {
        case .button: !Self.isRound(shapeBasis ?? size)
        case .joystick, .tiltStick: false
        default: true
        }
    }

    private var labelSize: CGFloat { min(max(side * 0.2, 11.5), 22) }

    /// Label, with the key it sends underneath when the label does not already say it.
    private func caption(_ color: Color, _ hintColor: Color) -> some View {
        let hint = control.summary
        let showHint = hint.caseInsensitiveCompare(control.label) != .orderedSame && side >= 44
        return VStack(spacing: max(2, labelSize * 0.18)) {
            if let icon = control.icon, side >= 64, UIImage(systemName: icon) != nil {
                Image(systemName: icon).font(.system(size: labelSize * 1.05, weight: .regular))
            }
            Text(control.label).font(Tok.sans(labelSize, medium: true, fixed: true)).multilineTextAlignment(.center).lineLimit(2)
                .minimumScaleFactor(0.6)
            if showHint {
                Text(hint).font(keyFont(hint, size: max(10.5, labelSize * 0.62))).tracking(0.8)
                    .foregroundStyle(hintColor).lineLimit(1).minimumScaleFactor(0.6)
            }
        }
        .foregroundStyle(color)
        .padding(.horizontal, 6)
    }

    @ViewBuilder private var button: some View {
        let fill = pressed ? theme.pressedFill : theme.capFill
        let ink = pressed ? theme.pressedInk : theme.ink
        let hint = pressed ? theme.pressedInk.opacity(0.7) : theme.hint
        if Self.isRound(shapeBasis ?? size) {
            Circle().fill(fill).frame(width: side, height: side)
                .overlay(Circle().stroke(pressed ? theme.pressedFill : theme.capEdge, lineWidth: 1.5))
                .overlay(caption(ink, hint))
        } else {
            RoundedRectangle(cornerRadius: Tok.corner).fill(fill)
                .overlay(RoundedRectangle(cornerRadius: Tok.corner).stroke(pressed ? theme.pressedFill : theme.capEdge, lineWidth: 1))
                .overlay(caption(ink, hint))
        }
    }

    private func stick(_ s: StickConfig, tilt: Bool) -> some View {
        let d = side
        let knobD = d * (tilt ? 0.24 : 0.39)
        let travel = (d - knobD) / 2
        let k = live?.knob ?? .zero
        let keySize = max(10, d * 0.067)
        return ZStack {
            Circle().fill(theme.stickFill)
            Circle().stroke(theme.stickRing, style: tilt ? StrokeStyle(lineWidth: 1.5, dash: [5, 4]) : StrokeStyle(lineWidth: 1.5))
            if s.drives == .keys {
                let labels = s.keys.all.map { KeyCode.label(for: $0) }
                Text(labels[0]).font(keyFont(labels[0], size: keySize)).tracking(1.4).position(x: d / 2, y: d * 0.1)
                Text(labels[1]).font(keyFont(labels[1], size: keySize)).tracking(1.4).position(x: d * 0.1, y: d / 2)
                Text(labels[2]).font(keyFont(labels[2], size: keySize)).tracking(1.4).position(x: d / 2, y: d * 0.9)
                Text(labels[3]).font(keyFont(labels[3], size: keySize)).tracking(1.4).position(x: d * 0.9, y: d / 2)
            } else {
                Image(systemName: "cursorarrow.motionlines").font(.system(size: d * 0.08)).position(x: d / 2, y: d * 0.12)
            }
            if tilt {
                VStack(spacing: 4) {
                    Text(control.label.uppercased()).font(Tok.sans(max(10, d * 0.06), medium: true, fixed: true)).tracking(1.6)
                    Text(live?.note ?? "Tap to recentre").font(Tok.sans(max(10, d * 0.06), fixed: true))
                        .multilineTextAlignment(.center).frame(maxWidth: d * 0.7)
                }
                .foregroundStyle(theme.regionText)
                .offset(y: d * 0.2)
            }
            Circle().fill(theme.knob).frame(width: knobD, height: knobD)
                .offset(x: k.x * travel, y: k.y * travel)
                .opacity(tilt && live?.note != nil ? 0.3 : 1)
        }
        .foregroundStyle(theme.ink.opacity(0.7))
        .frame(width: d, height: d)
    }

    private func region(icon: String?, dashed: Bool) -> some View {
        ZStack {
            RoundedRectangle(cornerRadius: Tok.corner).fill(live?.point != nil ? theme.regionTouched : .clear)
            RoundedRectangle(cornerRadius: Tok.corner).stroke(theme.regionEdge, style: StrokeStyle(lineWidth: 1, dash: dashed ? [4, 3] : []))
            VStack(spacing: 6) {
                if let icon { Image(systemName: icon).font(.system(size: 15)) }
                Text(control.label.uppercased()).font(Tok.sans(11, medium: true, fixed: true)).tracking(1.6).lineLimit(1).minimumScaleFactor(0.6)
            }
            .foregroundStyle(theme.regionText)
            .padding(4)
            if let p = live?.point {
                Circle().fill(theme.regionTouched).overlay(Circle().stroke(theme.stickRing, lineWidth: 1.5))
                    .frame(width: 56, height: 56)
                    .position(x: p.x * size.width, y: p.y * size.height)
            }
        }
    }

    private func clickRegion(_ c: ClickRegionConfig) -> some View {
        let fill = pressed ? theme.pressedFill : theme.capFill
        return RoundedRectangle(cornerRadius: Tok.corner).fill(fill)
            .overlay(RoundedRectangle(cornerRadius: Tok.corner).stroke(pressed ? theme.pressedFill : theme.capEdge, lineWidth: 1))
            .overlay(caption(pressed ? theme.pressedInk : theme.ink, pressed ? theme.pressedInk.opacity(0.7) : theme.hint))
    }

    private func slider(_ s: SliderConfig) -> some View {
        let vertical = size.height > size.width
        let length = (vertical ? size.height : size.width) - 44
        let springs = s.binding != .volume
        let value = live?.value ?? (springs ? 0.5 : 0.5)
        let ends: (String, String) = switch s.binding {
        case .volume: ("speaker", "speaker.wave.3")
        case .brightness: ("sun.min", "sun.max")
        case .scroll: vertical ? ("arrow.down", "arrow.up") : ("arrow.left", "arrow.right")
        }
        return ZStack {
            RoundedRectangle(cornerRadius: Tok.corner).stroke(theme.regionEdge, lineWidth: 1)
                .frame(width: size.width, height: size.height)
            if let note = live?.note {
                // An overlay, so the note's own width never resizes the control.
                Color.clear.frame(width: size.width, height: size.height).overlay {
                    Text(note).font(Tok.sans(12, medium: true, fixed: true)).foregroundStyle(theme.regionText)
                        .multilineTextAlignment(.center).padding(8)
                        .fixedSize()
                        .rotationEffect(vertical && size.width < 90 ? .degrees(-90) : .zero)
                }
            } else {
                let track = RoundedRectangle(cornerRadius: Tok.corner)
                ZStack {
                    track.fill(theme.track).frame(width: vertical ? 4 : length, height: vertical ? length : 4)
                    if !springs {
                        track.fill(theme.ink)
                            .frame(width: vertical ? 4 : length * value, height: vertical ? length * value : 4)
                            .frame(width: vertical ? 4 : length, height: vertical ? length : 4, alignment: vertical ? .bottom : .leading)
                    }
                    Circle().fill(theme.dark ? Tok.paper : Tok.paper2)
                        .overlay(Circle().stroke(theme.dark ? Color.clear : Tok.rule, lineWidth: 1))
                        .shadow(color: Tok.ink2.opacity(0.25), radius: 3, y: 1)
                        .frame(width: 24, height: 24)
                        .offset(x: vertical ? 0 : (value - 0.5) * length, y: vertical ? (0.5 - value) * length : 0)
                }
                Image(systemName: ends.0).font(.system(size: 11)).foregroundStyle(theme.regionText)
                    .position(vertical ? CGPoint(x: size.width / 2, y: size.height - 11) : CGPoint(x: 11, y: size.height / 2))
                Image(systemName: ends.1).font(.system(size: 11)).foregroundStyle(theme.regionText)
                    .position(vertical ? CGPoint(x: size.width / 2, y: 11) : CGPoint(x: size.width - 11, y: size.height / 2))
            }
        }
    }
}

/// Key glyphs (⌘ ⌥ ⌃ ⇧, arrows) draw in the system font, as on the pad's modifier keys; Thmanyah draws them
/// thin and uneven. Words stay in Thmanyah.
func keyFont(_ text: String, size: CGFloat) -> Font {
    let glyphs: Set<Character> = ["⌘", "⌥", "⌃", "⇧", "⌦", "←", "→", "↑", "↓", "⇪"]
    return text.contains(where: { glyphs.contains($0) }) ? .system(size: size, weight: .medium) : Tok.sans(size, medium: true, fixed: true)
}

/// A small picture of a layout for the list.
struct LayoutThumbnail: View {
    let layout: FerryLayout

    var body: some View {
        let theme = LayoutTheme(background: layout.background)
        let landscape = layout.orientation == .landscape
        let box = landscape ? CGSize(width: 60, height: 32) : CGSize(width: 30, height: 54)
        Canvas { ctx, size in
            for c in layout.controls {
                let r = CGRect(x: c.frame.x * size.width, y: c.frame.y * size.height, width: c.frame.width * size.width, height: c.frame.height * size.height)
                let side = min(r.width, r.height)
                let round: Bool = switch c.kind {
                case .joystick, .tiltStick: true
                case .button: ControlFace.isRound(CGSize(width: c.frame.width * (landscape ? 734 : 390), height: c.frame.height * (landscape ? 372 : 760)))
                default: false
                }
                let path = round ? Path(ellipseIn: CGRect(x: r.midX - side / 2, y: r.midY - side / 2, width: side, height: side))
                                 : Path(roundedRect: r, cornerRadius: 1)
                ctx.fill(path, with: .color(theme.capFill))
                ctx.stroke(path, with: .color(theme.capEdge), lineWidth: 0.8)
            }
        }
        .frame(width: box.width, height: box.height)
        .background(theme.ground)
        .clipShape(RoundedRectangle(cornerRadius: Tok.corner))
        .overlay(RoundedRectangle(cornerRadius: Tok.corner).stroke(Tok.ink.opacity(0.2), lineWidth: 1))
        .frame(width: 64, height: 58)
        .accessibilityHidden(true)
    }
}

/// FerryKit's layout model. SwiftUI has its own `Layout` protocol, so the app names the model this way
/// instead of shadowing SwiftUI's.
typealias FerryLayout = FerryKit.Layout
