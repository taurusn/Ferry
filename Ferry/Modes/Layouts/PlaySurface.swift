import SwiftUI
import UIKit
import FerryKit

struct PlaySurfaceView: UIViewRepresentable {
    let engine: PlayEngine
    /// Areas where SwiftUI controls float over the surface (the exit button, the chips).
    var reserved: [CGRect] = []

    func makeUIView(context: Context) -> PlaySurface { PlaySurface(engine: engine) }
    func updateUIView(_ uiView: PlaySurface, context: Context) { uiView.reserved = reserved }

    static func dismantleUIView(_ uiView: PlaySurface, coordinator: ()) { uiView.shutDown() }
}

/// The touch surface over a playing layout. Every finger belongs to the control it landed on and stays with
/// it until it lifts, so five or more controls can be held at once (LAY-13).
final class PlaySurface: UIView {
    private let engine: PlayEngine
    private var owners: [UITouch: UUID] = [:]
    private var link: CADisplayLink?
    private var lastFrame: CFTimeInterval = 0
    private var elements: [ControlElement] = []
    private var observers: [NSObjectProtocol] = []
    /// Points here belong to the SwiftUI controls floating above, so the surface lets them through.
    var reserved: [CGRect] = []

    init(engine: PlayEngine) {
        self.engine = engine
        super.init(frame: .zero)
        isMultipleTouchEnabled = true
        isExclusiveTouch = false
        backgroundColor = .clear
        isAccessibilityElement = false
        let nc = NotificationCenter.default
        observers.append(nc.addObserver(forName: UIApplication.willResignActiveNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.letGoOfEverything() }
        })
        observers.append(nc.addObserver(forName: UIApplication.didBecomeActiveNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.engine.resume() }
        })
    }

    required init?(coder: NSCoder) { fatalError() }

    /// System editing gestures (three-finger undo) must not take a chord.
    override var editingInteractionConfiguration: UIEditingInteractionConfiguration { .none }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        link?.invalidate()
        link = nil
        guard window != nil else { return }
        let l = CADisplayLink(target: self, selector: #selector(step(_:)))
        l.preferredFrameRateRange = CAFrameRateRange(minimum: 60, maximum: 120, preferred: 120)
        l.add(to: .main, forMode: .common)
        link = l
    }

    func shutDown() {
        link?.invalidate()
        link = nil
        observers.forEach { NotificationCenter.default.removeObserver($0) }
        observers = []
        owners = [:]
    }

    private func letGoOfEverything() {
        owners = [:]
        engine.suspend()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        var rects: [UUID: CGRect] = [:]
        for c in engine.layout.controls { rects[c.id] = rect(for: c) }
        engine.rects = rects
        rebuildAccessibility()
    }

    private func rect(for c: Control) -> CGRect {
        CGRect(x: c.frame.x * bounds.width, y: c.frame.y * bounds.height, width: c.frame.width * bounds.width, height: c.frame.height * bounds.height)
    }

    /// Only points on a control are the surface's; the rest fall through to SwiftUI, so the exit button and
    /// the chips above it get their taps.
    override func point(inside point: CGPoint, with event: UIEvent?) -> Bool {
        guard bounds.contains(point), !reserved.contains(where: { $0.contains(point) }) else { return false }
        return engine.layout.controls.contains { rect(for: $0).contains(point) }
    }

    /// The topmost control under a point, if it is free to take a finger. A second finger on a control that
    /// is already held does nothing; it never reaches a control hidden underneath.
    private func control(at p: CGPoint) -> Control? {
        guard let top = engine.layout.controls.last(where: { rect(for: $0).contains(p) }), !engine.isTouched(top.id) else { return nil }
        return top
    }

    // MARK: Touches

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        for t in touches {
            let p = t.location(in: self)
            guard let c = control(at: p) else { continue }
            owners[t] = c.id
            engine.began(c.id, at: p, in: rect(for: c), time: t.timestamp)
        }
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        for t in touches {
            guard let id = owners[t], let c = engine.layout.control(id) else { continue }
            engine.moved(id, to: t.preciseLocation(in: self), in: rect(for: c))
        }
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) { finish(touches, cancelled: false) }
    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) { finish(touches, cancelled: true) }

    private func finish(_ touches: Set<UITouch>, cancelled: Bool) {
        for t in touches {
            guard let id = owners.removeValue(forKey: t) else { continue }
            engine.ended(id, at: t.location(in: self), time: t.timestamp, cancelled: cancelled)
        }
    }

    @objc private func step(_ l: CADisplayLink) {
        let dt = lastFrame == 0 ? l.duration : l.timestamp - lastFrame
        lastFrame = l.timestamp
        if let o = window?.windowScene?.effectiveGeometry.interfaceOrientation { engine.interfaceOrientation = o }
        engine.frame(dt: dt)
    }

    // MARK: VoiceOver

    /// One element per control, each labelled and open to direct touch, so a VoiceOver user can hold and
    /// drag controls as anyone else does, or double tap a button for one press.
    private func rebuildAccessibility() {
        elements = engine.layout.controls.map { c in
            let e = ControlElement(accessibilityContainer: self)
            e.accessibilityLabel = c.label
            e.accessibilityFrameInContainerSpace = rect(for: c)
            let id = c.id
            switch c.kind {
            case .button(let b):
                e.accessibilityValue = b.action.summaryForSpeech
                e.accessibilityTraits = [.button, .allowsDirectInteraction]
            case .clickRegion(let cr):
                e.accessibilityValue = cr.summary
                e.accessibilityTraits = [.button, .allowsDirectInteraction]
            case .slider(let s):
                e.accessibilityValue = s.binding.name
                e.accessibilityTraits = [.adjustable, .allowsDirectInteraction]
                e.onAdjust = { [weak self] up in self?.engine.adjust(id, up: up) }
            case .tiltStick:
                e.accessibilityHint = "Tilt the phone to steer. Double tap to recentre."
                e.accessibilityTraits = [.allowsDirectInteraction]
            case .joystick(let s):
                e.accessibilityValue = c.summary
                e.accessibilityHint = s.drives == .keys ? "Drag to press the keys." : "Drag to move the pointer."
                e.accessibilityTraits = [.allowsDirectInteraction]
            case .touchRegion, .scrollRegion:
                e.accessibilityValue = c.summary
                e.accessibilityTraits = [.allowsDirectInteraction]
            }
            e.onActivate = { [weak self] in self?.engine.activate(id) ?? false }
            return e
        }
    }

    override var accessibilityElements: [Any]? {
        get { elements }
        set {}
    }
}

final class ControlElement: UIAccessibilityElement {
    var onActivate: (() -> Bool)?
    var onAdjust: ((Bool) -> Void)?

    override func accessibilityActivate() -> Bool { onActivate?() ?? false }
    override func accessibilityIncrement() { onAdjust?(true) }
    override func accessibilityDecrement() { onAdjust?(false) }
}

extension ControlAction {
    /// What VoiceOver says a button sends: "Option Command P".
    var summaryForSpeech: String {
        func say(_ k: FerryKit.KeyPress) -> String {
            var parts: [String] = []
            if k.modifiers.contains(.control) { parts.append("Control") }
            if k.modifiers.contains(.option) { parts.append("Option") }
            if k.modifiers.contains(.shift) { parts.append("Shift") }
            if k.modifiers.contains(.command) { parts.append("Command") }
            parts.append(KeyCode.spokenName(for: k.code))
            return parts.joined(separator: " ")
        }
        switch self {
        case .key(let k): return say(k)
        case .combo(let codes): return codes.map { KeyCode.spokenName(for: $0) }.joined(separator: " plus ")
        case .sequence(let steps): return steps.map { say($0.key) }.joined(separator: ", then ")
        case .ferry(let f): return f.title
        }
    }
}
