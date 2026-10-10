import SwiftUI
import UIKit
import CoreMotion
import FerryKit

/// Runs a layout while it plays: each control's touch, what it sends, and what it holds.
///
/// Keys and mouse buttons are counted per code, so two controls holding the same key send one key down and
/// one key up. A key held under different modifiers goes up and down again when its first holder lets go, so
/// the Mac repeats it with the modifiers of whoever still holds it. `releaseAll()` lets go of everything this layout holds; it runs when play ends and when the app leaves
/// the foreground (PRD CONN-4).
@MainActor
final class PlayEngine {
    let layout: FerryLayout
    let live: [UUID: ControlLive]
    private var runtimes: [UUID: Runtime] = [:]
    /// Every hold on each key, oldest first; the oldest one's modifiers are what the Mac has down.
    private var keyHolds: [UInt16: [(token: Int, modifiers: ModifierKeys)]] = [:]
    private var nextToken = 0
    private var buttonCounts: [MouseButton: Int] = [:]
    private var motion: CMMotionManager?
    private var tiltReference: ScreenGravity?
    private var fetchedVolume: VolumeState?
    private var noteClock: Double = 1
    /// The screen's orientation, which turns device gravity into screen axes for tilt.
    var interfaceOrientation: UIInterfaceOrientation = .portrait
    /// Each control's rectangle on screen, kept current by the touch surface.
    var rects: [UUID: CGRect] = [:]

    private let light = UIImpactFeedbackGenerator(style: .light)
    private let medium = UIImpactFeedbackGenerator(style: .medium)
    private let tick = UISelectionFeedbackGenerator()

    static let longPress = ClickRegionConfig.longPressSeconds
    static let tapTime = 0.25
    static let tapTravel: CGFloat = 10

    private final class Runtime {
        var touching = false
        var start = CGPoint.zero
        var last = CGPoint.zero
        var startTime: TimeInterval = 0
        var travel: CGFloat = 0
        /// Keys this control holds, in the order pressed.
        var held: [(code: UInt16, token: Int)] = []
        var button: MouseButton?
        var directions: Set<StickDirection> = []
        var vector = StickVector.zero
        var pendingMove = CGVector.zero
        var pendingAbsolute: CGPoint?
        var pendingScroll = CGVector.zero
        var scrolling = false
        var fired = false
        var timer: Timer?
        var task: Task<Void, Never>?
        var anchor: Double = 0
        var lastSend: TimeInterval = 0
    }

    init(layout: FerryLayout) {
        self.layout = layout
        var live: [UUID: ControlLive] = [:]
        for c in layout.controls {
            live[c.id] = ControlLive()
            runtimes[c.id] = Runtime()
        }
        self.live = live
    }

    private var connection: MacConnection? { AppModel.shared.connection }
    private var haptics: Bool { AppModel.shared.settings.haptics }
    private func control(_ id: UUID) -> Control? { layout.control(id) }

    var hasTilt: Bool { layout.controls.contains { if case .tiltStick = $0.kind { true } else { false } } }

    // MARK: Lifecycle

    func start() {
        light.prepare()
        tick.prepare()
        if hasTilt {
            let m = CMMotionManager()
            if m.isDeviceMotionAvailable {
                m.deviceMotionUpdateInterval = 1.0 / 60
                m.startDeviceMotionUpdates()
                motion = m
            } else {
                for c in layout.controls { if case .tiltStick = c.kind { live[c.id]?.note = "Tilt needs a real iPhone" } }
            }
        }
        if layout.controls.contains(where: { if case .slider(let s) = $0.kind { s.binding == .volume } else { false } }) {
            Task { [weak self] in
                guard let c = AppModel.shared.connection, case .volume(let v)? = try? await c.run(.getVolume) else { return }
                self?.fetchedVolume = v
            }
        }
        refreshNotes()
    }

    func stop() {
        releaseAll()
        motion?.stopDeviceMotionUpdates()
        motion = nil
    }

    /// While the app is not active nothing is sent, so a tilted phone does not press keys again.
    private(set) var suspended = false

    func suspend() {
        suspended = true
        releaseAll()
    }

    func resume() {
        suspended = false
        tiltReference = nil
    }

    /// Lets go of every key and button this layout holds and forgets every touch.
    func releaseAll() {
        for (id, rt) in runtimes {
            rt.timer?.invalidate()
            rt.timer = nil
            rt.task?.cancel()
            rt.task = nil
            for k in rt.held.reversed() { release(k.code, k.token) }
            rt.held = []
            if let b = rt.button { releaseButton(b) }
            rt.button = nil
            if rt.scrolling { connection?.send(.scroll(dx: 0, dy: 0, phase: .ended, momentum: .none)) }
            rt.scrolling = false
            rt.touching = false
            rt.directions = []
            rt.vector = .zero
            rt.pendingMove = .zero
            rt.pendingScroll = .zero
            rt.pendingAbsolute = nil
            if let l = live[id] {
                l.pressed = false
                l.knob = .zero
                l.point = nil
            }
        }
        // Anything still counted goes up too.
        for (code, holds) in keyHolds {
            connection?.send(.key(code: code, down: false, modifiers: holds.first?.modifiers ?? []))
        }
        keyHolds = [:]
        for b in buttonCounts.keys { connection?.send(.button(b, down: false, modifiers: [])) }
        buttonCounts = [:]
        tiltReference = nil
    }

    func isTouched(_ id: UUID) -> Bool { runtimes[id]?.touching ?? false }

    // MARK: Keys, counted per code

    /// Adds a hold on a key; only the first hold sends the key down. Returns the hold's token.
    private func press(_ code: UInt16, _ mods: ModifierKeys) -> Int {
        nextToken += 1
        var holds = keyHolds[code] ?? []
        holds.append((nextToken, mods))
        if holds.count == 1 { connection?.send(.key(code: code, down: true, modifiers: mods)) }
        keyHolds[code] = holds
        return nextToken
    }

    /// Removes one hold. The last one sends the key up; if the oldest goes and the next holds other
    /// modifiers, the key goes up and comes down again under them.
    private func release(_ code: UInt16, _ token: Int) {
        guard var holds = keyHolds[code], let i = holds.firstIndex(where: { $0.token == token }) else { return }
        let down = holds[0].modifiers
        holds.remove(at: i)
        guard let next = holds.first else {
            keyHolds[code] = nil
            connection?.send(.key(code: code, down: false, modifiers: down))
            return
        }
        keyHolds[code] = holds
        if next.modifiers != down {
            connection?.send(.key(code: code, down: false, modifiers: down))
            connection?.send(.key(code: code, down: true, modifiers: next.modifiers))
        }
    }

    /// One press. On a key another control holds, the held key lets go for the press and comes back down,
    /// so the Mac keeps repeating it with its holder's modifiers.
    private func tapKey(_ code: UInt16, _ mods: ModifierKeys) {
        guard let held = keyHolds[code]?.first?.modifiers else {
            connection?.tap(code, modifiers: mods)
            return
        }
        if held == mods {
            connection?.send(.key(code: code, down: true, modifiers: mods))
        } else {
            connection?.send(.key(code: code, down: false, modifiers: held))
            connection?.tap(code, modifiers: mods)
            connection?.send(.key(code: code, down: true, modifiers: held))
        }
    }

    private func hold(_ rt: Runtime, _ code: UInt16, _ mods: ModifierKeys) {
        rt.held.append((code, press(code, mods)))
    }

    private func letGo(_ rt: Runtime) {
        for k in rt.held.reversed() { release(k.code, k.token) }
        rt.held = []
    }

    // MARK: Mouse buttons, counted per button

    private func pressButton(_ b: MouseButton) {
        let n = buttonCounts[b, default: 0]
        if n == 0 { connection?.send(.button(b, down: true, modifiers: [])) }
        buttonCounts[b] = n + 1
    }

    private func releaseButton(_ b: MouseButton) {
        guard let n = buttonCounts[b] else { return }
        if n <= 1 {
            buttonCounts[b] = nil
            connection?.send(.button(b, down: false, modifiers: []))
        } else {
            buttonCounts[b] = n - 1
        }
    }

    // MARK: Touches

    func began(_ id: UUID, at p: CGPoint, in rect: CGRect, time: TimeInterval) {
        guard !suspended, let c = control(id), let rt = runtimes[id], let l = live[id], !rt.touching else { return }
        rt.touching = true
        rt.start = p
        rt.last = p
        rt.startTime = time
        rt.travel = 0
        rt.fired = false
        switch c.kind {
        case .button(let b):
            l.pressed = true
            feel(light)
            pressButton(b, id: id, rt: rt)
        case .joystick(let s):
            stick(id, s, vector: stickVector(p, rect))
        case .tiltStick:
            // Touching a tilt stick recentres it on the phone's attitude now.
            tiltReference = nil
            l.pressed = true
            feel(medium)
        case .touchRegion(let t):
            l.point = local(p, rect)
            if t.mode == .absolute { rt.pendingAbsolute = local(p, rect) }
        case .clickRegion(let cr):
            l.pressed = true
            feel(light)
            clickBegan(cr, id: id, rt: rt)
        case .scrollRegion:
            l.point = local(p, rect)
        case .slider(let s):
            l.pressed = true
            sliderMoved(s, id: id, rt: rt, position: position(p, rect), first: true)
        }
    }

    func moved(_ id: UUID, to p: CGPoint, in rect: CGRect) {
        guard let c = control(id), let rt = runtimes[id], let l = live[id], rt.touching else { return }
        let d = CGVector(dx: p.x - rt.last.x, dy: p.y - rt.last.y)
        rt.last = p
        rt.travel = max(rt.travel, hypot(p.x - rt.start.x, p.y - rt.start.y))
        switch c.kind {
        case .joystick(let s):
            stick(id, s, vector: stickVector(p, rect))
        case .touchRegion(let t):
            l.point = local(p, rect, clamp: true)
            if t.mode == .relative {
                rt.pendingMove.dx += d.dx * t.speed
                rt.pendingMove.dy += d.dy * t.speed
            } else {
                rt.pendingAbsolute = local(p, rect, clamp: true)
            }
        case .scrollRegion(let s):
            l.point = local(p, rect, clamp: true)
            if s.axis == .vertical { rt.pendingScroll.dy += d.dy * s.speed } else { rt.pendingScroll.dx += d.dx * s.speed }
        case .slider(let s):
            sliderMoved(s, id: id, rt: rt, position: position(p, rect), first: false)
        case .button, .tiltStick, .clickRegion:
            break
        }
    }

    func ended(_ id: UUID, at p: CGPoint, time: TimeInterval, cancelled: Bool) {
        guard let c = control(id), let rt = runtimes[id], let l = live[id], rt.touching else { return }
        let isTap = !cancelled && time - rt.startTime < Self.tapTime && rt.travel < Self.tapTravel
        rt.timer?.invalidate()
        rt.timer = nil
        switch c.kind {
        case .button:
            letGo(rt)
            l.pressed = false
        case .joystick(let s):
            withAnimation(.spring(duration: 0.18)) { stick(id, s, vector: .zero) }
        case .tiltStick:
            l.pressed = false
        case .touchRegion(let t):
            flush(id, rt)
            l.point = nil
            if t.tapClicks, isTap { click(.left, count: 1) }
        case .clickRegion(let cr):
            l.pressed = false
            clickEnded(cr, rt: rt, cancelled: cancelled)
        case .scrollRegion:
            flush(id, rt)
            if rt.scrolling { connection?.send(.scroll(dx: 0, dy: 0, phase: cancelled ? .cancelled : .ended, momentum: .none)) }
            rt.scrolling = false
            l.point = nil
        case .slider(let s):
            l.pressed = false
            sliderEnded(s, id: id, rt: rt)
        }
        rt.touching = false
    }

    // MARK: Buttons (LAY-4, LAY-14, LAY-15)

    private func pressButton(_ b: ButtonConfig, id: UUID, rt: Runtime) {
        switch b.action {
        case .key(let k):
            if b.repeatWhileHeld || KeyCode.modifiers[k.code] != nil {
                hold(rt, k.code, k.modifiers)
            } else {
                tapKey(k.code, k.modifiers)
            }
        case .combo(let codes):
            // Held together while touched; with repeat off, pressed together once and released in reverse.
            for code in codes { hold(rt, code, []) }
            if !b.repeatWhileHeld { letGo(rt) }
        case .sequence(let steps):
            runSequence(steps, rt: rt)
        case .ferry(let f):
            fire(f)
            if b.repeatWhileHeld, f.repeats {
                rt.timer = Timer.scheduledTimer(withTimeInterval: 0.4, repeats: false) { [weak self] _ in
                    MainActor.assumeIsolated { self?.startRepeating(f, id: id) }
                }
            }
        }
    }

    private func startRepeating(_ f: FerryAction, id: UUID) {
        guard let rt = runtimes[id], rt.touching else { return }
        fire(f)
        // Lifting the finger invalidates this timer (ended, releaseAll).
        rt.timer = Timer.scheduledTimer(withTimeInterval: 0.12, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self, let rt = self.runtimes[id], rt.touching else { return }
                self.fire(f)
            }
        }
    }

    private func runSequence(_ steps: [SequenceStep], rt: Runtime) {
        rt.task?.cancel()
        rt.task = Task { [weak self] in
            for step in steps {
                if step.delayMs > 0 { try? await Task.sleep(for: .milliseconds(step.delayMs)) }
                guard !Task.isCancelled, let self else { return }
                self.tapKey(step.key.code, step.key.modifiers)
            }
        }
    }

    private func fire(_ f: FerryAction) {
        guard let c = connection else { return }
        if let e = f.inputEvent {
            c.send(e)
        } else if let cmd = f.command(muted: (c.volume ?? fetchedVolume)?.muted) {
            c.perform(cmd)
        }
    }

    // MARK: Sticks (LAY-5, LAY-6, LAY-16)

    /// Deflection of a touch from the stick's centre; full travel puts the knob against the ring.
    private func stickVector(_ p: CGPoint, _ rect: CGRect) -> StickVector {
        let d = min(rect.width, rect.height)
        let travel = max((d - d * 0.39) / 2, 1)
        return StickVector(x: (p.x - rect.midX) / travel, y: -(p.y - rect.midY) / travel).limited
    }

    private func stick(_ id: UUID, _ s: StickConfig, vector: StickVector) {
        guard let rt = runtimes[id] else { return }
        rt.vector = vector
        if let l = live[id] {
            let k = CGPoint(x: vector.x, y: -vector.y)
            if l.knob != k { l.knob = k }
        }
        guard s.drives == .keys else { return }
        let (dirs, keys) = StickMapper.keys(vector, config: s, previous: rt.directions)
        guard dirs != rt.directions else { return }
        let before = Set(rt.held.map(\.code))
        for code in before.subtracting(keys) {
            for k in rt.held where k.code == code { release(code, k.token) }
            rt.held.removeAll { $0.code == code }
        }
        for code in keys.subtracting(before) { hold(rt, code, []) }
        rt.directions = dirs
        if !dirs.isEmpty, haptics { tick.selectionChanged() }
    }

    // MARK: Click regions (LAY-2)

    private func clickBegan(_ cr: ClickRegionConfig, id: UUID, rt: Runtime) {
        switch cr.button {
        case .left, .right:
            let b: MouseButton = cr.button == .left ? .left : .right
            switch cr.press {
            case .single:
                pressButton(b)
                rt.button = b
            case .double, .triple:
                click(b, count: cr.press.count)
            case .long:
                scheduleLongPress(id: id, button: b)
            }
        case .combined:
            scheduleLongPress(id: id, button: .right)
        }
    }

    /// Clicks once the finger has stayed put for the long-press time.
    private func scheduleLongPress(id: UUID, button b: MouseButton) {
        runtimes[id]?.timer = Timer.scheduledTimer(withTimeInterval: Self.longPress, repeats: false) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self, let rt = self.runtimes[id], rt.touching, rt.travel < 14 else { return }
                rt.fired = true
                self.feel(self.medium)
                self.click(b, count: 1)
            }
        }
    }

    private func clickEnded(_ cr: ClickRegionConfig, rt: Runtime, cancelled: Bool) {
        if let b = rt.button {
            releaseButton(b)
            rt.button = nil
        }
        if cr.button == .combined, !rt.fired, !cancelled {
            click(.left, count: cr.press == .long ? 1 : cr.press.count)
        }
    }

    /// Clicks in quick succession; Ferry Host counts them into double and triple clicks itself. A button
    /// another control holds down is mid-press, so it cannot click until that control lets go.
    private func click(_ b: MouseButton, count: Int) {
        guard let c = connection, buttonCounts[b] == nil else { return }
        let t = monotonicNanos()
        for _ in 0..<max(count, 1) {
            c.send(.button(b, down: true, modifiers: []), touchTime: t)
            c.send(.button(b, down: false, modifiers: []), touchTime: t)
        }
    }

    // MARK: Sliders (LAY-17)

    private func sliderMoved(_ s: SliderConfig, id: UUID, rt: Runtime, position v: Double, first: Bool) {
        guard let l = live[id], l.note == nil else { return }
        l.value = v
        switch s.binding {
        case .volume:
            let now = CACurrentMediaTime()
            if first || now - rt.lastSend > 0.08 {
                rt.lastSend = now
                connection?.perform(.setVolume(Float(v)))
            }
        case .brightness:
            if first { rt.anchor = v; return }
            let step = 0.1
            let n = Int((v - rt.anchor) / step)
            guard n != 0 else { return }
            for _ in 0..<abs(n) { connection?.perform(.stepBrightness(up: n > 0)) }
            rt.anchor += Double(n) * step
            feel(light)
        case .scroll:
            break
        }
    }

    private func sliderEnded(_ s: SliderConfig, id: UUID, rt: Runtime) {
        guard let l = live[id] else { return }
        switch s.binding {
        case .volume:
            if let v = l.value, l.note == nil { connection?.perform(.setVolume(Float(v))) }
        case .brightness:
            withAnimation(.spring(duration: 0.2)) { l.value = 0.5 }
        case .scroll:
            if rt.scrolling { connection?.send(.scroll(dx: 0, dy: 0, phase: .ended, momentum: .none)) }
            rt.scrolling = false
            withAnimation(.spring(duration: 0.2)) { l.value = 0.5 }
        }
    }

    // MARK: Frames

    /// Runs on every display frame: pointer motion, scrolling, tilt.
    func frame(dt: Double) {
        guard !suspended else { return }
        let dt = min(max(dt, 1.0 / 240), 1.0 / 20)
        for c in layout.controls {
            guard let rt = runtimes[c.id] else { continue }
            switch c.kind {
            case .joystick(let s) where s.drives == .pointer && rt.touching:
                movePointer(StickMapper.pointerVelocity(rt.vector, deadZone: s.deadZone, speed: s.pointerSpeed), dt: dt)
            case .touchRegion, .scrollRegion:
                flush(c.id, rt)
            case .slider(let s) where s.binding == .scroll && rt.touching:
                scrollSlider(c, rt: rt, dt: dt)
            default:
                break
            }
        }
        tiltFrame(dt: dt)
        noteClock += dt
        if noteClock > 1 { noteClock = 0; refreshNotes() }
    }

    private func movePointer(_ v: (dx: Double, dy: Double), dt: Double) {
        guard v.dx != 0 || v.dy != 0 else { return }
        connection?.send(.move(dx: Float(v.dx * dt), dy: Float(v.dy * dt), raw: true))
    }

    private func flush(_ id: UUID, _ rt: Runtime) {
        if rt.pendingMove != .zero {
            connection?.send(.move(dx: Float(rt.pendingMove.dx), dy: Float(rt.pendingMove.dy), raw: true))
            rt.pendingMove = .zero
        }
        if let a = rt.pendingAbsolute {
            if let display = connection?.welcome?.displays.first(where: \.isMain) ?? connection?.welcome?.displays.first {
                connection?.send(.moveTo(display: display.id, x: Float(min(max(a.x, 0), 1)), y: Float(min(max(a.y, 0), 1))))
            }
            rt.pendingAbsolute = nil
        }
        if rt.pendingScroll != .zero {
            connection?.send(.scroll(dx: Float(rt.pendingScroll.dx), dy: Float(rt.pendingScroll.dy),
                                     phase: rt.scrolling ? .changed : .began, momentum: .none))
            rt.scrolling = true
            rt.pendingScroll = .zero
        }
    }

    private func scrollSlider(_ c: Control, rt: Runtime, dt: Double) {
        guard let v = live[c.id]?.value else { return }
        let d = (v - 0.5) * 2
        guard abs(d) > 0.08 else { return }
        let amount = d * abs(d) * 1600 * dt
        let vertical = isVertical(c.id)
        // Thumb up reads the page above, as a finger dragging down would.
        let dx = vertical ? 0 : -amount, dy = vertical ? amount : 0
        connection?.send(.scroll(dx: Float(dx), dy: Float(dy), phase: rt.scrolling ? .changed : .began, momentum: .none))
        rt.scrolling = true
    }

    private func tiltFrame(dt: Double) {
        guard let dm = motion?.deviceMotion else { return }
        let g = screenGravity(dm.gravity)
        if tiltReference == nil { tiltReference = g }
        guard let ref = tiltReference else { return }
        for c in layout.controls {
            guard case .tiltStick(let s) = c.kind else { continue }
            let v = TiltMapper.vector(g, reference: ref, fullTiltDegrees: s.fullTiltDegrees)
            stick(c.id, s, vector: v)
            if s.drives == .pointer { movePointer(StickMapper.pointerVelocity(v, deadZone: s.deadZone, speed: s.pointerSpeed), dt: dt) }
        }
    }

    /// Device gravity (x to the right edge in portrait, y to the top edge, z out of the glass) in screen axes.
    private func screenGravity(_ g: CMAcceleration) -> ScreenGravity {
        switch interfaceOrientation {
        case .landscapeRight: ScreenGravity(x: -g.y, y: g.x, z: g.z)
        case .landscapeLeft: ScreenGravity(x: g.y, y: -g.x, z: g.z)
        case .portraitUpsideDown: ScreenGravity(x: -g.x, y: -g.y, z: g.z)
        default: ScreenGravity(x: g.x, y: g.y, z: g.z)
        }
    }

    /// Honest states for sliders whose target is missing on this Mac.
    private func refreshNotes() {
        let volume = connection?.volume ?? fetchedVolume
        let brightness = connection?.welcome?.capabilities.brightnessAvailable
        for c in layout.controls {
            guard case .slider(let s) = c.kind, let l = live[c.id] else { continue }
            var note: String?
            switch s.binding {
            case .volume:
                if let v = volume, v.level == nil { note = "No volume on this output" }
                if !l.pressed, let level = volume?.level, l.value != Double(level) { l.value = Double(level) }
            case .brightness:
                if brightness == false { note = "Not available here" }
            case .scroll:
                break
            }
            if l.note != note { l.note = note }
        }
    }

    // MARK: VoiceOver

    /// A double tap on a control with VoiceOver: one press of what it sends.
    func activate(_ id: UUID) -> Bool {
        guard let c = control(id) else { return false }
        switch c.kind {
        case .button(let b):
            switch b.action {
            case .key(let k): tapKey(k.code, k.modifiers)
            case .combo(let codes):
                let tokens = codes.map { press($0, []) }
                for (code, token) in zip(codes, tokens).reversed() { release(code, token) }
            case .sequence(let steps): if let rt = runtimes[id] { runSequence(steps, rt: rt) }
            case .ferry(let f): fire(f)
            }
            return true
        case .clickRegion(let cr):
            click(cr.button == .right ? .right : .left, count: cr.press.count)
            return true
        case .tiltStick:
            tiltReference = nil
            return true
        default:
            return false
        }
    }

    /// Swipe up or down with VoiceOver on a slider.
    func adjust(_ id: UUID, up: Bool) {
        guard let c = control(id), case .slider(let s) = c.kind, let l = live[c.id], l.note == nil else { return }
        switch s.binding {
        case .volume:
            let v = min(max((l.value ?? 0.5) + (up ? 0.0625 : -0.0625), 0), 1)
            l.value = v
            connection?.perform(.setVolume(Float(v)))
        case .brightness:
            connection?.perform(.stepBrightness(up: up))
        case .scroll:
            let vertical = isVertical(c.id)
            connection?.send(.scroll(dx: vertical ? 0 : Float(up ? -80 : 80), dy: vertical ? Float(up ? 80 : -80) : 0, phase: .none, momentum: .none))
        }
    }

    // MARK: Helpers

    private func isVertical(_ id: UUID) -> Bool {
        guard let r = rects[id] else { return true }
        return r.height > r.width
    }

    private func feel(_ g: UIImpactFeedbackGenerator) {
        guard haptics else { return }
        g.impactOccurred()
    }

    private func local(_ p: CGPoint, _ rect: CGRect, clamp: Bool = false) -> CGPoint {
        var x = (p.x - rect.minX) / max(rect.width, 1)
        var y = (p.y - rect.minY) / max(rect.height, 1)
        if clamp { x = min(max(x, 0), 1); y = min(max(y, 0), 1) }
        return CGPoint(x: x, y: y)
    }

    /// Position along a slider's longer side, 0 at the bottom or left.
    private func position(_ p: CGPoint, _ rect: CGRect) -> Double {
        let inset: CGFloat = 22
        if rect.height > rect.width {
            return Double(min(max(1 - (p.y - rect.minY - inset) / max(rect.height - 2 * inset, 1), 0), 1))
        }
        return Double(min(max((p.x - rect.minX - inset) / max(rect.width - 2 * inset, 1), 0), 1))
    }
}
