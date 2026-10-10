import AppKit

/// Area 3. A 4 x 3 grid of 120 x 60 targets. A press outside every target logs with "target": null.
@MainActor
final class ClicksArea: NSView {
    static let cols = 4
    static let rows = 3
    static let targetSize = NSSize(width: 120, height: 60)
    static let gap: CGFloat = 12
    static var gridSize: NSSize {
        NSSize(width: CGFloat(cols) * targetSize.width + CGFloat(cols - 1) * gap,
               height: CGFloat(rows) * targetSize.height + CGFloat(rows - 1) * gap)
    }

    private(set) var targets: [ClickTarget] = []
    private var lastDragTs = 0.0
    private var dragSkipped = 0
    private var dragEvents = 0
    private var dragSum = CGPoint.zero

    init() {
        super.init(frame: NSRect(origin: .zero, size: Self.gridSize))
        for r in 0..<Self.rows {
            for c in 0..<Self.cols {
                let t = ClickTarget(id: "r\(r + 1)c\(c + 1)", row: r + 1, col: c + 1)
                t.frame = NSRect(x: CGFloat(c) * (Self.targetSize.width + Self.gap),
                                 y: CGFloat(r) * (Self.targetSize.height + Self.gap),
                                 width: Self.targetSize.width, height: Self.targetSize.height)
                addSubview(t)
                targets.append(t)
            }
        }
        focusRingType = .exterior
        setAccessibilityIdentifier("probe.clicks")
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("not used") }

    override var isFlipped: Bool { true }
    override var acceptsFirstResponder: Bool { true }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func becomeFirstResponder() -> Bool { needsDisplay = true; return true }
    override func resignFirstResponder() -> Bool { needsDisplay = true; return true }
    override func drawFocusRingMask() { NSBezierPath(roundedRect: bounds, xRadius: 8, yRadius: 8).fill() }
    override var focusRingMaskBounds: NSRect { bounds }
    override func keyDown(with event: NSEvent) {}
    override func keyUp(with event: NSEvent) {}

    func handle(_ e: NSEvent, target: ClickTarget?) {
        let type = Ev.eventTypeName(e.type)
        var extra: [(String, JSONValue)] = []
        switch e.type {
        case .leftMouseDragged, .rightMouseDragged, .otherMouseDragged:
            dragEvents += 1
            dragSum.x += e.deltaX
            dragSum.y += e.deltaY
            if e.timestamp - lastDragTs < 1.0 / 30 {
                dragSkipped += 1
                return
            }
            lastDragTs = e.timestamp
            extra = [("deltaX", .num(dragSum.x)), ("deltaY", .num(dragSum.y)), ("skipped", .int(dragSkipped))]
            dragSkipped = 0
            dragSum = .zero
        case .leftMouseDown, .rightMouseDown, .otherMouseDown:
            dragEvents = 0
            dragSkipped = 0
            dragSum = .zero
            lastDragTs = 0
        case .leftMouseUp, .rightMouseUp, .otherMouseUp:
            extra = [("drag_events", .int(dragEvents))]
        default:
            break
        }
        let view: NSView = target ?? self
        ProbeLog.shared.write("clicks", type, fields: [("target", .str(target?.id))] + Ev.mouseFields(e, in: view) + extra)
        target?.reflect(e)
    }

    func resetDisplay() { targets.forEach { $0.resetDisplay() } }

    override func mouseDown(with event: NSEvent) { window?.makeFirstResponder(self); handle(event, target: nil) }
    override func mouseUp(with event: NSEvent) { handle(event, target: nil) }
    override func rightMouseDown(with event: NSEvent) { handle(event, target: nil) }
    override func rightMouseUp(with event: NSEvent) { handle(event, target: nil) }
    override func otherMouseDown(with event: NSEvent) { handle(event, target: nil) }
    override func otherMouseUp(with event: NSEvent) { handle(event, target: nil) }
    override func mouseDragged(with event: NSEvent) { handle(event, target: nil) }
    override func rightMouseDragged(with event: NSEvent) { handle(event, target: nil) }
    override func otherMouseDragged(with event: NSEvent) { handle(event, target: nil) }
}

@MainActor
final class ClickTarget: NSView {
    let id: String
    let row: Int
    let col: Int
    private var down = Set<Int>()
    private var presses = 0
    private var lastLine = "no clicks"

    init(id: String, row: Int, col: Int) {
        self.id = id
        self.row = row
        self.col = col
        super.init(frame: .zero)
        setAccessibilityIdentifier("probe.clicks.\(id)")
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("not used") }

    override var isFlipped: Bool { true }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    private var area: ClicksArea? { superview as? ClicksArea }
    override func mouseDown(with event: NSEvent) { area?.handle(event, target: self) }
    override func mouseUp(with event: NSEvent) { area?.handle(event, target: self) }
    override func rightMouseDown(with event: NSEvent) { area?.handle(event, target: self) }
    override func rightMouseUp(with event: NSEvent) { area?.handle(event, target: self) }
    override func otherMouseDown(with event: NSEvent) { area?.handle(event, target: self) }
    override func otherMouseUp(with event: NSEvent) { area?.handle(event, target: self) }
    override func mouseDragged(with event: NSEvent) { area?.handle(event, target: self) }
    override func rightMouseDragged(with event: NSEvent) { area?.handle(event, target: self) }
    override func otherMouseDragged(with event: NSEvent) { area?.handle(event, target: self) }

    func reflect(_ e: NSEvent) {
        switch e.type {
        case .leftMouseDown, .rightMouseDown, .otherMouseDown:
            down.insert(e.buttonNumber)
            presses += 1
            lastLine = "b\(e.buttonNumber) down x\(e.clickCount)  (\(presses))"
        case .leftMouseUp, .rightMouseUp, .otherMouseUp:
            down.remove(e.buttonNumber)
            lastLine = "b\(e.buttonNumber) up x\(e.clickCount)  (\(presses))"
        default:
            return
        }
        needsDisplay = true
    }

    func resetDisplay() {
        down.removeAll()
        presses = 0
        lastLine = "no clicks"
        needsDisplay = true
    }

    override func draw(_ dirtyRect: NSRect) {
        let path = NSBezierPath(roundedRect: bounds.insetBy(dx: 0.5, dy: 0.5), xRadius: 8, yRadius: 8)
        (down.isEmpty ? NSColor.windowBackgroundColor : NSColor.controlAccentColor.withAlphaComponent(0.35)).setFill()
        path.fill()
        (down.isEmpty ? NSColor.separatorColor : NSColor.controlAccentColor).setStroke()
        path.lineWidth = down.isEmpty ? 1 : 2
        path.stroke()
        drawLines([
            (id, NSFont.monospacedSystemFont(ofSize: 13, weight: .semibold), .labelColor),
            (lastLine, NSFont.systemFont(ofSize: 10), .secondaryLabelColor),
        ], in: bounds.insetBy(dx: 10, dy: 9), lineGap: 3)
    }
}
