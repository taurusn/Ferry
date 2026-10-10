import SwiftUI
import UIKit
import FerryKit

/// A layout playing full screen (PRD screen 10): the layout's ground, its controls, the floating exit
/// button top left, and the connection and timer chips top right.
struct LayoutPlayView: View {
    let layout: FerryLayout
    @State private var engine: PlayEngine
    @State private var chipsRect: CGRect = .zero
    @State private var noteRect: CGRect = .zero
    @Environment(AppModel.self) private var model
    @Environment(\.scenePhase) private var phase

    init(layout: FerryLayout) {
        self.layout = layout
        _engine = State(initialValue: PlayEngine(layout: layout))
    }

    private var theme: LayoutTheme { LayoutTheme(background: layout.background) }

    /// Where the floating SwiftUI controls sit, with a margin, so the touch surface leaves them alone.
    private var reserved: [CGRect] {
        let s = CGFloat(layout.exitButton.size)
        var r = [CGRect(x: 0, y: 0, width: s + 18, height: s + 14), chipsRect.insetBy(dx: -6, dy: -6)]
        if noteRect != .zero, model.connection?.controlledBy != nil { r.append(noteRect) }
        return r
    }

    var body: some View {
        GeometryReader { geo in
            let size = geo.size
            ZStack(alignment: .topLeading) {
                ForEach(layout.controls) { c in
                    let r = CGRect(x: c.frame.x * size.width, y: c.frame.y * size.height,
                                   width: c.frame.width * size.width, height: c.frame.height * size.height)
                    ControlFace(control: c, theme: theme, size: r.size, live: engine.live[c.id])
                        .position(x: r.midX, y: r.midY)
                }
                // The surface's own accessibility elements label each control and allow direct touch.
                PlaySurfaceView(engine: engine, reserved: reserved)
                    .frame(width: size.width, height: size.height)
                ExitButton(settings: layout.exitButton, theme: theme) { LayoutStage.dismiss() }
                    .padding(.leading, 6).padding(.top, 4)
                PlayChips(layout: layout, theme: theme)
                    .onGeometryChange(for: CGRect.self) { $0.frame(in: .named("play")) } action: { chipsRect = $0 }
                    .frame(maxWidth: .infinity, alignment: .trailing)
                    .padding(.trailing, 6).padding(.top, 4)
                if let c = model.connection, c.state == .connected, !c.canSendInput {
                    PlayBlockedNote(connection: c, theme: theme)
                        .onGeometryChange(for: CGRect.self) { $0.frame(in: .named("play")) } action: { noteRect = $0 }
                        .onDisappear { noteRect = .zero }
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
            .coordinateSpace(.named("play"))
        }
        .background { WeaveBackground().ignoresSafeArea() }
        .environment(\.palette, theme.palette)
        .preferredColorScheme(theme.dark ? .dark : .light)
        .persistentSystemOverlays(.hidden)
        .onAppear {
            UIApplication.shared.isIdleTimerDisabled = true
            engine.start()
        }
        .onDisappear {
            engine.stop()
            UIApplication.shared.isIdleTimerDisabled = false
        }
        .onChange(of: phase) { _, p in
            if p == .active { engine.resume() } else { engine.suspend() }
        }
    }
}

/// The way out (LAY-9): the Ferry mark in a square, faded to its resting opacity after a delay. When faded,
/// the first tap wakes it and the second exits, so a stray thumb in a game does not end play.
struct ExitButton: View {
    let settings: ExitButtonSettings
    let theme: LayoutTheme
    let exit: () -> Void
    @State private var awake = true
    @State private var wakes = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let s = CGFloat(settings.size)
        Button {
            if awake { exit() } else { wake() }
        } label: {
            FerryMark()
                .stroke(theme.ink, style: StrokeStyle(lineWidth: max(1.4, s * 0.036), lineCap: .round))
                .frame(width: s * 0.68, height: s * 0.68 / FerryMark.aspect)
                .frame(width: s, height: s)
                .background(RoundedRectangle(cornerRadius: Tok.corner).fill(theme.capFill.opacity(0.6)))
                .overlay(RoundedRectangle(cornerRadius: Tok.corner).stroke(theme.regionEdge, lineWidth: 1))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .opacity(awake ? 1 : settings.restingOpacity)
        .accessibilityLabel("Exit layout")
        .accessibilityAction { exit() }
        .task(id: wakes) {
            // After a wake it stays up long enough for the second tap.
            let delay = wakes == 0 ? settings.fadeDelay : max(settings.fadeDelay, 2)
            if delay > 0 { try? await Task.sleep(for: .seconds(delay)) }
            guard !Task.isCancelled else { return }
            withAnimation(reduceMotion || delay == 0 ? nil : .easeOut(duration: 0.6)) { awake = false }
        }
    }

    private func wake() {
        withAnimation(reduceMotion ? nil : Tok.feedback) { awake = true }
        wakes += 1
    }
}

/// Connection, and the presentation timer when the layout shows one. Connection state lives here while
/// the top band is hidden.
struct PlayChips: View {
    let layout: FerryLayout
    let theme: LayoutTheme
    @Environment(AppModel.self) private var model

    var body: some View {
        HStack(spacing: 8) {
            if layout.showsTimer { PlayTimer(theme: theme) }
            if let c = model.connection {
                HStack(spacing: 6) {
                    StatusDot(state: c.dotState)
                    Text(c.statusWord ?? c.welcome?.hostName ?? c.mac.name)
                        .font(Tok.sans(12.5, medium: true, fixed: true)).foregroundStyle(theme.ink).lineLimit(1)
                }
                .padding(.horizontal, 10).frame(height: 32)
                .overlay(RoundedRectangle(cornerRadius: Tok.corner).stroke(theme.regionEdge, lineWidth: 1))
                .accessibilityElement(children: .combine)
                .accessibilityLabel("Mac: \(c.welcome?.hostName ?? c.mac.name), \(c.statusWord ?? "connected")")
            }
        }
    }
}

/// Elapsed time for a talk. Tap to pause or resume; touch and hold to start again from zero.
struct PlayTimer: View {
    let theme: LayoutTheme
    @State private var started = Date()
    @State private var pausedAt: Date?

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { ctx in
            let elapsed = (pausedAt ?? ctx.date).timeIntervalSince(started)
            HStack(spacing: 6) {
                Image(systemName: pausedAt == nil ? "timer" : "pause").font(.system(size: 11, weight: .medium))
                Text(Self.format(elapsed)).font(Tok.sans(12.5, medium: true, fixed: true)).monospacedDigit()
            }
            .foregroundStyle(theme.ink)
            .padding(.horizontal, 10).frame(height: 32)
            .overlay(RoundedRectangle(cornerRadius: Tok.corner).stroke(theme.regionEdge, lineWidth: 1))
            .contentShape(Rectangle())
            .accessibilityElement()
            .accessibilityLabel("Timer")
            .accessibilityValue(Self.spoken(elapsed) + (pausedAt == nil ? "" : ", paused"))
            .accessibilityHint("Double tap to pause or resume.")
        }
        .onTapGesture { toggle() }
        .onLongPressGesture(minimumDuration: 0.6) {
            started = Date()
            pausedAt = nil
            UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        }
        .accessibilityAction { toggle() }
    }

    private func toggle() {
        if let p = pausedAt {
            started = started.addingTimeInterval(Date().timeIntervalSince(p))
            pausedAt = nil
        } else {
            pausedAt = Date()
        }
    }

    static func format(_ t: TimeInterval) -> String {
        let s = max(Int(t), 0)
        return s >= 3600 ? String(format: "%d:%02d:%02d", s / 3600, s / 60 % 60, s % 60) : String(format: "%d:%02d", s / 60, s % 60)
    }

    static func spoken(_ t: TimeInterval) -> String {
        let s = max(Int(t), 0)
        return "\(s / 60) minutes \(s % 60) seconds"
    }
}

/// Why nothing reaches the Mac right now, over the layout.
struct PlayBlockedNote: View {
    let connection: MacConnection
    let theme: LayoutTheme

    var body: some View {
        VStack(spacing: 10) {
            if let other = connection.controlledBy {
                Text("\(other) is in control").font(Tok.serif(22, fixed: true))
                Button("Take over") { connection.perform(.takeOver) }.buttonStyle(LoomButtonStyle(height: 40)).frame(width: 160)
            } else if connection.paused {
                Text("Paused at the Mac").font(Tok.serif(22, fixed: true))
                Text("Press ⌃⌥⌘P on the Mac to resume.").font(Tok.sans(13, fixed: true))
            } else {
                Text("This phone is a remote only").font(Tok.serif(22, fixed: true))
                Text("Keys and pointer are off for it in Ferry Host's settings.").font(Tok.sans(13, fixed: true)).multilineTextAlignment(.center)
            }
        }
        .foregroundStyle(theme.palette.head)
        .padding(20)
        .glass()
        .frame(maxWidth: 360)
        .allowsHitTesting(connection.controlledBy != nil)
    }
}
