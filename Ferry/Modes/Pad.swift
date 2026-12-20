import SwiftUI
import UIKit
import FerryKit

/// Sticky modifiers shared by the pad's clicks and the key row (never typed text, PRD KEY-2).
/// Tap once for the next press only; tap twice quickly to lock.
@MainActor @Observable
final class StickyModifiers {
    static let shared = StickyModifiers()
    private(set) var once: ModifierKeys = []
    private(set) var locked: ModifierKeys = []
    private var lastTap: (ModifierKeys, Date)?

    var active: ModifierKeys { once.union(locked) }

    func tap(_ m: ModifierKeys) {
        let now = Date()
        if locked.contains(m) {
            locked.remove(m)
        } else if once.contains(m), let last = lastTap, last.0 == m, now.timeIntervalSince(last.1) < 0.4 {
            once.remove(m)
            locked.insert(m)
        } else if once.contains(m) {
            once.remove(m)
        } else {
            once.insert(m)
        }
        lastTap = (m, now)
    }

    /// Takes the modifiers for one press and clears the one-shot ones.
    func consume() -> ModifierKeys {
        let m = active
        once = []
        return m
    }

    func state(_ m: ModifierKeys) -> Int { locked.contains(m) ? 2 : once.contains(m) ? 1 : 0 }
}

/// The trackpad mode (PRD 6.3).
struct PadView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.palette) private var palette
    @State private var used = UserDefaults.standard.bool(forKey: "padUsed")

    var body: some View {
        VStack(spacing: 0) {
            ZStack(alignment: .topLeading) {
                TrackpadRepresentable(onFirstUse: {
                    if !used { used = true; UserDefaults.standard.set(true, forKey: "padUsed") }
                })
                .accessibilityLabel("Trackpad")
                .accessibilityHint("Move one finger to move the pointer. Tap to click.")
                if !used {
                    VStack(spacing: 8) {
                        Text("Glide to move").font(Tok.serif(28)).foregroundStyle(palette.head)
                        Text("Tap to click. Two fingers scroll.\nThree fingers switch spaces.")
                            .font(Tok.sans(13)).foregroundStyle(palette.text.opacity(0.8)).multilineTextAlignment(.center)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .allowsHitTesting(false)
                    .transition(.opacity)
                }
                ModifierChips().padding(.top, 2)
                if let c = model.connection, !c.canSendInput, c.state == .connected {
                    InputBlockedNote(connection: c).frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
            if model.settings.clickButtons {
                ClickButtons().frame(height: 58)
            }
        }
        // The pad, its modifier keys and the click buttons keep their physical layout in Arabic too.
        .environment(\.layoutDirection, .leftToRight)
        .animation(Tok.feedback, value: used)
    }
}

struct InputBlockedNote: View {
    let connection: MacConnection
    @Environment(\.palette) private var palette

    var body: some View {
        VStack(spacing: 10) {
            if let other = connection.controlledBy {
                Text("\(other) is in control").font(Tok.serif(24)).foregroundStyle(palette.head)
                Button("Take over") { connection.perform(.takeOver) }.buttonStyle(LoomButtonStyle(height: 44)).frame(width: 180)
            } else if connection.paused {
                Text("Paused at the Mac").font(Tok.serif(24)).foregroundStyle(palette.head)
                Text("Press ⌃⌥⌘P on the Mac to resume.").font(Tok.sans(14)).foregroundStyle(palette.text)
            } else if !connection.permissions.contains(.input) {
                Text("This phone is a remote only").font(Tok.serif(24)).foregroundStyle(palette.head)
                Text("Pointer and keyboard are off for it in Ferry Host's settings.").font(Tok.sans(14)).foregroundStyle(palette.text)
                    .multilineTextAlignment(.center)
            }
        }
        .padding(24)
        .glass()
        .padding(24)
    }
}

struct ModifierChips: View {
    @State private var mods = StickyModifiers.shared
    @Environment(\.palette) private var palette

    var body: some View {
        HStack(spacing: 6) {
            chip("⌘", .command, "Command")
            chip("⌥", .option, "Option")
            chip("⌃", .control, "Control")
            chip("⇧", .shift, "Shift")
        }
    }

    private func chip(_ glyph: String, _ m: ModifierKeys, _ name: String) -> some View {
        let state = mods.state(m)
        return Button { mods.tap(m) } label: {
            Text(glyph).font(.system(size: 15, weight: .medium))
                .frame(width: 38, height: 34)
                .foregroundStyle(state > 0 ? palette.onAccent : palette.head)
                .background(RoundedRectangle(cornerRadius: Tok.corner).fill(state > 0 ? palette.accent : palette.cap))
                .overlay(RoundedRectangle(cornerRadius: Tok.corner).stroke(state == 2 ? palette.head : palette.capEdge, lineWidth: state == 2 ? 2 : 1))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(name)
        .accessibilityValue(state == 2 ? "Locked" : state == 1 ? "Next click" : "Off")
    }
}

/// Click and right-click buttons along the bottom edge; hold one to drag (PRD PAD-6).
struct ClickButtons: View {
    @Environment(AppModel.self) private var model
    @Environment(\.palette) private var palette
    var onHoldChanged: (Bool) -> Void = { _ in }
    @State private var down: MouseButton?

    var body: some View {
        HStack(spacing: 0) {
            button(.left, "Click")
            Rectangle().fill(palette.line).frame(width: 1)
            button(.right, "Right click")
        }
        .overlay(alignment: .top) { Rectangle().fill(palette.line).frame(height: 1) }
        .onDisappear {
            if let down {
                model.connection?.send(.button(down, down: false, modifiers: []))
                onHoldChanged(false)
            }
            down = nil
        }
    }

    private func button(_ b: MouseButton, _ label: LocalizedStringKey) -> some View {
        Text(label).textCase(.uppercase).font(Tok.sans(11, medium: true, fixed: true)).tracking(1.5)
            .foregroundStyle(palette.text)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(down == b ? palette.line : .clear)
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 0)
                .onChanged { _ in
                    guard down == nil else { return }
                    down = b
                    onHoldChanged(true)
                    if model.settings.haptics { UIImpactFeedbackGenerator(style: .light).impactOccurred() }
                    model.connection?.send(.button(b, down: true, modifiers: StickyModifiers.shared.consume()))
                }
                .onEnded { _ in
                    guard down == b else { return }
                    model.connection?.send(.button(b, down: false, modifiers: []))
                    down = nil
                    onHoldChanged(false)
                })
            .accessibilityElement()
            .accessibilityLabel(label)
            .accessibilityAddTraits(.isButton)
            .accessibilityAction {
                model.connection?.send(.button(b, down: true, modifiers: []))
                model.connection?.send(.button(b, down: false, modifiers: []))
            }
    }
}

struct TrackpadRepresentable: UIViewRepresentable {
    var onFirstUse: () -> Void

    func makeUIView(context: Context) -> TrackpadSurface {
        let v = TrackpadSurface()
        v.onFirstUse = onFirstUse
        return v
    }

    func updateUIView(_ uiView: TrackpadSurface, context: Context) {}
}

/// The touch surface: precise multi-touch in UIKit (PRD PAD-1 to PAD-11).
final class TrackpadSurface: UIView {
    var onFirstUse: (() -> Void)?

    private enum Phase { case idle, pointer, holdDrag, scroll, threeFinger }
    private var phase: Phase = .idle
    private var touches: [UITouch: CGPoint] = [:]
    private var startTime: TimeInterval = 0
    private var startCentroid: CGPoint = .zero
    private var maxMove: CGFloat = 0
    private var maxCount = 0
    private var holdTimer: Timer?
    private var gestureFired = false
    /// Drag lock: the button stays down after a hold-drag until the next tap (PRD PAD-2).
    private var dragLocked = false

    // Per-frame accumulation (sent on the display link).
    private var pendingMove = CGVector.zero
    private var pendingScroll = CGVector.zero
    private var pendingTouchTime: UInt64 = 0
    private var scrollStarted = false
    private var scrollVelocity = CGVector.zero
    private var momentum = CGVector.zero
    private var momentumActive = false
    private var link: CADisplayLink?
    private var lastFrame: CFTimeInterval = 0
    private let light = UIImpactFeedbackGenerator(style: .light)
    private let medium = UIImpactFeedbackGenerator(style: .medium)

    override init(frame: CGRect) {
        super.init(frame: frame)
        isMultipleTouchEnabled = true
        backgroundColor = .clear
        isAccessibilityElement = true
        accessibilityTraits = .allowsDirectInteraction
    }

    required init?(coder: NSCoder) { fatalError() }

    /// Three-finger swipes must reach the Mac, not iOS undo (PRD PAD-11).
    override var editingInteractionConfiguration: UIEditingInteractionConfiguration { .none }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        link?.invalidate()
        guard window != nil else { return }
        let l = CADisplayLink(target: self, selector: #selector(frame(_:)))
        l.preferredFrameRateRange = CAFrameRateRange(minimum: 60, maximum: 120, preferred: 120)
        l.add(to: .main, forMode: .common)
        link = l
    }

    private var model: AppModel { AppModel.shared }
    private var settings: InputSettings { model.settings }
    private func send(_ e: InputEvent, at t: UInt64 = monotonicNanos()) { model.connection?.send(e, touchTime: t) }

    private func centroid() -> CGPoint {
        guard !touches.isEmpty else { return .zero }
        let sum = touches.values.reduce(CGPoint.zero) { CGPoint(x: $0.x + $1.x, y: $0.y + $1.y) }
        return CGPoint(x: sum.x / CGFloat(touches.count), y: sum.y / CGFloat(touches.count))
    }

    // MARK: Touches

    override func touchesBegan(_ set: Set<UITouch>, with event: UIEvent?) {
        onFirstUse?()
        stopMomentum()
        for t in set { touches[t] = t.location(in: self) }
        if touches.count == set.count {
            // A new gesture.
            startTime = event?.timestamp ?? CACurrentMediaTime()
            maxMove = 0
            maxCount = 0
            gestureFired = false
            phase = .pointer
            if settings.haptics { light.prepare() }
            scheduleHold()
        }
        maxCount = max(maxCount, touches.count)
        startCentroid = centroid()
        if touches.count >= 2 { cancelHold() }
        if touches.count == 2, phase != .holdDrag { phase = .scroll; scrollStarted = false }
        if touches.count >= 3 { phase = .threeFinger }
    }

    override func touchesMoved(_ set: Set<UITouch>, with event: UIEvent?) {
        let before = centroid()
        var single = CGVector.zero
        for t in set {
            // Coalesced touches give every sample the hardware saw between frames.
            let samples = event?.coalescedTouches(for: t) ?? [t]
            if touches.count == 1, phase == .pointer || phase == .holdDrag, let first = samples.first {
                var prev = touches[t] ?? first.precisePreviousLocation(in: self)
                for s in samples {
                    let p = s.preciseLocation(in: self)
                    single.dx += p.x - prev.x
                    single.dy += p.y - prev.y
                    prev = p
                }
            }
            touches[t] = t.preciseLocation(in: self)
        }
        let after = centroid()
        let d = CGVector(dx: after.x - before.x, dy: after.y - before.y)
        maxMove = max(maxMove, hypot(after.x - startCentroid.x, after.y - startCentroid.y))
        if maxMove > 8 { cancelHold() }
        pendingTouchTime = monotonicNanos()
        switch phase {
        case .pointer, .holdDrag:
            if touches.count == 1 {
                pendingMove.dx += single.dx
                pendingMove.dy += single.dy
                #if DEBUG && targetEnvironment(simulator)
                if model.isPreviewing { SampleMac.shared.move(dx: single.dx, dy: single.dy, bounds: bounds.size) }
                #endif
            }
        case .scroll:
            pendingScroll.dx += d.dx
            pendingScroll.dy += d.dy
        case .threeFinger:
            threeFingerSwipe()
        case .idle:
            break
        }
    }

    override func touchesEnded(_ set: Set<UITouch>, with event: UIEvent?) { end(set, cancelled: false, event: event) }
    override func touchesCancelled(_ set: Set<UITouch>, with event: UIEvent?) { end(set, cancelled: true, event: event) }

    private func end(_ set: Set<UITouch>, cancelled: Bool, event: UIEvent?) {
        for t in set { touches[t] = nil }
        guard touches.isEmpty else { return }
        cancelHold()
        let duration = (event?.timestamp ?? CACurrentMediaTime()) - startTime
        let isTap = !cancelled && duration < 0.25 && maxMove < 10
        switch phase {
        case .holdDrag:
            flush()
            if settings.dragLock {
                dragLocked = true
            } else {
                send(.button(.left, down: false, modifiers: []))
            }
        case .pointer where isTap && maxCount == 1 && dragLocked:
            dragLocked = false
            send(.button(.left, down: false, modifiers: []))
            if settings.haptics { light.impactOccurred() }
        case .pointer where isTap && maxCount == 1 && settings.tapToClick:
            click(.left)
        case .scroll:
            if isTap && maxCount == 2 {
                click(.right)
            } else if scrollStarted {
                flush()
                send(.scroll(dx: 0, dy: 0, phase: .ended, momentum: .none))
                startMomentum()
            }
        default:
            break
        }
        phase = .idle
    }

    private func click(_ b: MouseButton) {
        let mods = StickyModifiers.shared.consume()
        let t = monotonicNanos()
        send(.button(b, down: true, modifiers: mods), at: t)
        send(.button(b, down: false, modifiers: mods), at: t)
        if settings.haptics { light.impactOccurred() }
    }

    // Press and hold without moving starts a drag (PRD PAD-2).
    private func scheduleHold() {
        cancelHold()
        holdTimer = Timer.scheduledTimer(withTimeInterval: 0.32, repeats: false) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self, self.phase == .pointer, self.touches.count == 1, self.maxMove < 8 else { return }
                self.phase = .holdDrag
                self.send(.button(.left, down: true, modifiers: StickyModifiers.shared.consume()))
                if self.settings.haptics { self.medium.impactOccurred() }
            }
        }
    }

    private func cancelHold() {
        holdTimer?.invalidate()
        holdTimer = nil
    }

    private func threeFingerSwipe() {
        guard !gestureFired, settings.gestureShortcuts else { return }
        let c = centroid()
        let dx = c.x - startCentroid.x, dy = c.y - startCentroid.y
        guard max(abs(dx), abs(dy)) > 50 else { return }
        gestureFired = true
        let g: GestureShortcut = abs(dy) > abs(dx) ? (dy < 0 ? .missionControl : .appExpose) : (dx < 0 ? .spaceRight : .spaceLeft)
        send(.gesture(g))
        if settings.haptics { medium.impactOccurred() }
    }

    // MARK: Frame pacing, acceleration, momentum

    @objc private func frame(_ l: CADisplayLink) {
        let dt = lastFrame == 0 ? l.duration : l.timestamp - lastFrame
        lastFrame = l.timestamp
        if momentumActive {
            stepMomentum(dt: dt)
        } else {
            flush(dt: dt)
        }
    }

    private func flush(dt: CFTimeInterval = 1.0 / 120) {
        if pendingMove != .zero {
            let dist = hypot(pendingMove.dx, pendingMove.dy)
            let speed = dist / max(dt, 1.0 / 240)
            let gain = settings.pointerSpeed * (1.25 + 1.9 * min(speed / 1100, 1.6))
            send(.move(dx: Float(pendingMove.dx * gain), dy: Float(pendingMove.dy * gain), raw: settings.relativePointer), at: pendingTouchTime)
            pendingMove = .zero
        }
        if pendingScroll != .zero {
            let k = 1.4 * settings.scrollSpeed
            let v = CGVector(dx: pendingScroll.dx * k, dy: pendingScroll.dy * k)
            send(.scroll(dx: Float(v.dx), dy: Float(v.dy), phase: scrollStarted ? .changed : .began, momentum: .none), at: pendingTouchTime)
            scrollStarted = true
            // Velocity in points per second, smoothed, for momentum.
            let inst = CGVector(dx: v.dx / max(dt, 1.0 / 240), dy: v.dy / max(dt, 1.0 / 240))
            scrollVelocity = CGVector(dx: scrollVelocity.dx * 0.6 + inst.dx * 0.4, dy: scrollVelocity.dy * 0.6 + inst.dy * 0.4)
            pendingScroll = .zero
        }
    }

    private func startMomentum() {
        let speed = hypot(scrollVelocity.dx, scrollVelocity.dy)
        scrollStarted = false
        guard speed > 250 else { scrollVelocity = .zero; return }
        momentum = scrollVelocity
        scrollVelocity = .zero
        momentumActive = true
        send(.scroll(dx: 0, dy: 0, phase: .none, momentum: .began))
    }

    private func stepMomentum(dt: CFTimeInterval) {
        let decay = pow(0.92, dt * 60)
        momentum = CGVector(dx: momentum.dx * decay, dy: momentum.dy * decay)
        let step = CGVector(dx: momentum.dx * dt, dy: momentum.dy * dt)
        if hypot(momentum.dx, momentum.dy) < 40 {
            stopMomentum()
            return
        }
        send(.scroll(dx: Float(step.dx), dy: Float(step.dy), phase: .none, momentum: .changed))
    }

    private func stopMomentum() {
        guard momentumActive else { return }
        momentumActive = false
        momentum = .zero
        send(.scroll(dx: 0, dy: 0, phase: .none, momentum: .ended))
    }
}
