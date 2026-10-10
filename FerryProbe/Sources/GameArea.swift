import AppKit
import GameController
import Synchronization

/// Thread-safe store for GCMouse activity. Moves are summed per mouse and flushed 30 times a second.
final class GameAccumulator: Sendable {
    struct Move: Sendable {
        var dx = 0.0
        var dy = 0.0
        var samples = 0
    }
    struct Summary: Sendable {
        var moveSamples = 0
        var buttonEvents = 0
        var scrollEvents = 0
        var last = "nothing yet"
    }
    private struct State {
        var moves: [String: Move] = [:]
        var summary = Summary()
    }
    private let state = Mutex(State())

    func move(_ mouse: String, _ dx: Float, _ dy: Float) {
        state.withLock { s in
            var m = s.moves[mouse] ?? Move()
            m.dx += Double(dx)
            m.dy += Double(dy)
            m.samples += 1
            s.moves[mouse] = m
            s.summary.moveSamples += 1
            s.summary.last = "moved \(mouse) dx \(dx) dy \(dy)"
        }
    }

    func button(_ text: String) {
        state.withLock { s in
            s.summary.buttonEvents += 1
            s.summary.last = text
        }
    }

    func scroll(_ text: String) {
        state.withLock { s in
            s.summary.scrollEvents += 1
            s.summary.last = text
        }
    }

    func drain() -> [(String, Move)] {
        state.withLock { s in
            let out = s.moves.map { ($0.key, $0.value) }.sorted { $0.0 < $1.0 }
            s.moves.removeAll()
            return out
        }
    }

    var summary: Summary { state.withLock { $0.summary } }
}

/// Area 6. Watches GCMouse.mice() and GCMouseDidConnect / GCMouseDidDisconnect.
@MainActor
final class GameMonitor {
    let acc = GameAccumulator()
    private(set) var count = 0
    private(set) var names: [String] = []
    private var attached = Set<ObjectIdentifier>()
    private var labels: [ObjectIdentifier: String] = [:]
    private var tokens: [NSObjectProtocol] = []
    private var timer: Timer?

    func start() {
        let nc = NotificationCenter.default
        tokens.append(nc.addObserver(forName: .GCMouseDidConnect, object: nil, queue: .main) { _ in
            MainActor.assumeIsolated { self.rescan("connect") }
        })
        tokens.append(nc.addObserver(forName: .GCMouseDidDisconnect, object: nil, queue: .main) { _ in
            MainActor.assumeIsolated { self.rescan("disconnect") }
        })
        rescan("launch")
        timer = Timer.scheduledTimer(withTimeInterval: 1.0 / 30, repeats: true) { _ in
            MainActor.assumeIsolated { self.flush() }
        }
    }

    func rescan(_ reason: String) {
        let mice = GCMouse.mice()
        var present = Set<ObjectIdentifier>()
        var devices: [JSONValue] = []
        var newNames: [String] = []
        for m in mice {
            let oid = ObjectIdentifier(m)
            present.insert(oid)
            let label = labels[oid] ?? "\(m.vendorName ?? "mouse")#\(labels.count + 1)"
            labels[oid] = label
            newNames.append(label)
            if !attached.contains(oid) {
                attached.insert(oid)
                Self.install(on: m, label: label, acc: acc)
            }
            devices.append([
                "label": .string(label),
                "vendorName": .str(m.vendorName),
                "productCategory": .string(m.productCategory),
                "hasMouseInput": .bool(m.mouseInput != nil),
                "isCurrent": .bool(GCMouse.current === m),
                "auxiliaryButtons": .int(m.mouseInput?.auxiliaryButtons?.count ?? 0),
            ])
        }
        attached.formIntersection(present)
        count = mice.count
        names = newNames
        ProbeLog.shared.write("game", "mice", [
            "reason": .string(reason),
            "count": .int(mice.count),
            "any": .bool(!mice.isEmpty),
            "current": .bool(GCMouse.current != nil),
            "devices": .array(devices),
        ])
    }

    private func flush() {
        for (mouse, m) in acc.drain() {
            ProbeLog.shared.write("game", "moved", [
                "mouse": .string(mouse), "dx": .num(m.dx), "dy": .num(m.dy), "samples": .int(m.samples),
            ])
        }
    }

    /// Handlers are built outside the main actor: GameController calls them on the
    /// mouse's handlerQueue and they only touch Sendable state.
    nonisolated private static func install(on mouse: GCMouse, label: String, acc: GameAccumulator) {
        guard let input = mouse.mouseInput else { return }
        input.mouseMovedHandler = { _, dx, dy in acc.move(label, dx, dy) }
        func watch(_ button: GCControllerButtonInput?, _ name: String) {
            button?.pressedChangedHandler = { _, value, pressed in
                ProbeLog.shared.write("game", "button", [
                    "mouse": .string(label), "button": .string(name), "pressed": .bool(pressed), "value": .num(value),
                ])
                acc.button("\(name) \(pressed ? "down" : "up")")
            }
        }
        watch(input.leftButton, "left")
        watch(input.rightButton, "right")
        watch(input.middleButton, "middle")
        for (i, b) in (input.auxiliaryButtons ?? []).enumerated() { watch(b, "aux\(i + 1)") }
        input.scroll.valueChangedHandler = { _, x, y in
            ProbeLog.shared.write("game", "scroll", ["mouse": .string(label), "x": .num(x), "y": .num(y)])
            acc.scroll("scroll x \(x) y \(y)")
        }
    }
}

@MainActor
final class GameView: NSView {
    private var lines: [String] = []

    override var isFlipped: Bool { true }

    func update(count: Int, names: [String], summary: GameAccumulator.Summary) {
        let next = [
            count == 0 ? "No GCMouse present" : "GCMouse devices: \(count)  " + names.joined(separator: ", "),
            "Move samples: \(summary.moveSamples)   buttons: \(summary.buttonEvents)   scroll: \(summary.scrollEvents)",
            "Last: \(summary.last)",
        ]
        if next != lines {
            lines = next
            needsDisplay = true
        }
    }

    override func draw(_ dirtyRect: NSRect) {
        let path = NSBezierPath(roundedRect: bounds.insetBy(dx: 1, dy: 1), xRadius: 8, yRadius: 8)
        NSColor.textBackgroundColor.setFill()
        path.fill()
        NSColor.separatorColor.setStroke()
        path.stroke()
        let fonts: [NSFont] = [
            .systemFont(ofSize: 12, weight: .semibold),
            .monospacedSystemFont(ofSize: 11, weight: .regular),
            .monospacedSystemFont(ofSize: 11, weight: .regular),
        ]
        drawLines(lines.enumerated().map { ($0.element, fonts[min($0.offset, 2)], $0.offset == 0 ? .labelColor : .secondaryLabelColor) },
                  in: bounds.insetBy(dx: 12, dy: 10), lineGap: 6)
    }
}
