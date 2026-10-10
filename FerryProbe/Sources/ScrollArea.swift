import AppKit

/// Area 4 content: a 4000 x 4000 grid with coordinates, so scrolling is visible.
@MainActor
final class GridDocumentView: NSView {
    override var isFlipped: Bool { true }

    override func draw(_ dirtyRect: NSRect) {
        NSColor.textBackgroundColor.setFill()
        dirtyRect.fill()
        let step: CGFloat = 50
        let x0 = floor(dirtyRect.minX / step) * step
        let y0 = floor(dirtyRect.minY / step) * step
        NSColor.separatorColor.setFill()
        var x = x0
        while x <= dirtyRect.maxX {
            NSRect(x: x, y: dirtyRect.minY, width: x.truncatingRemainder(dividingBy: 200) == 0 ? 1.5 : 0.5, height: dirtyRect.height).fill()
            x += step
        }
        var y = y0
        while y <= dirtyRect.maxY {
            NSRect(x: dirtyRect.minX, y: y, width: dirtyRect.width, height: y.truncatingRemainder(dividingBy: 200) == 0 ? 1.5 : 0.5).fill()
            y += step
        }
        let attrs: [NSAttributedString.Key: Any] = [
            .font: NSFont.monospacedSystemFont(ofSize: 10, weight: .regular),
            .foregroundColor: NSColor.secondaryLabelColor,
        ]
        var ly = floor(dirtyRect.minY / 200) * 200
        while ly <= dirtyRect.maxY {
            var lx = floor(dirtyRect.minX / 200) * 200
            while lx <= dirtyRect.maxX {
                NSAttributedString(string: "\(Int(lx)),\(Int(ly))", attributes: attrs).draw(at: NSPoint(x: lx + 4, y: ly + 3))
                lx += 200
            }
            ly += 200
        }
    }
}

/// Area 4. Logs every scrollWheel event with the offset before and after AppKit handled it,
/// and an "offset_settled" event 250 ms after the content stops moving.
@MainActor
final class ProbeScrollView: NSScrollView {
    static let contentSize = NSSize(width: 4000, height: 4000)
    private var settleTask: Task<Void, Never>?
    private var lastSettled = CGPoint.zero

    func setUp() {
        hasVerticalScroller = true
        hasHorizontalScroller = true
        borderType = .lineBorder
        documentView = GridDocumentView(frame: NSRect(origin: .zero, size: Self.contentSize))
        contentView.postsBoundsChangedNotifications = true
        NotificationCenter.default.addObserver(self, selector: #selector(boundsChanged(_:)),
                                               name: NSView.boundsDidChangeNotification, object: contentView)
        setAccessibilityIdentifier("probe.scroll")
    }

    var offset: CGPoint { contentView.bounds.origin }

    override func scrollWheel(with e: NSEvent) {
        let before = offset
        super.scrollWheel(with: e)
        let after = offset
        var f: [(String, JSONValue)] = [
            ("scrollingDeltaX", .num(e.scrollingDeltaX)),
            ("scrollingDeltaY", .num(e.scrollingDeltaY)),
            ("deltaX", .num(e.deltaX)),
            ("deltaY", .num(e.deltaY)),
            ("hasPreciseScrollingDeltas", .bool(e.hasPreciseScrollingDeltas)),
            ("phase", .string(Ev.phaseName(e.phase))),
            ("phase_raw", .int(Int(e.phase.rawValue))),
            ("momentumPhase", .string(Ev.phaseName(e.momentumPhase))),
            ("momentumPhase_raw", .int(Int(e.momentumPhase.rawValue))),
            ("isDirectionInvertedFromDevice", .bool(e.isDirectionInvertedFromDevice)),
            ("offset_before", .point(before)),
            ("offset_after", .point(after)),
            ("screen_cg", .point(e.cgEvent?.location ?? .zero)),
        ]
        f += Ev.modifierFields(e.modifierFlags)
        f.append(("ts", .num(e.timestamp)))
        f.append(("src", Ev.source(e)))
        if let cg = e.cgEvent {
            f.append(("cg", [
                "continuous": .int64(cg.getIntegerValueField(.scrollWheelEventIsContinuous)),
                "scroll_phase": .int64(cg.getIntegerValueField(.scrollWheelEventScrollPhase)),
                "momentum_phase": .int64(cg.getIntegerValueField(.scrollWheelEventMomentumPhase)),
                "delta_axis1": .int64(cg.getIntegerValueField(.scrollWheelEventDeltaAxis1)),
                "delta_axis2": .int64(cg.getIntegerValueField(.scrollWheelEventDeltaAxis2)),
                "point_delta_axis1": .int64(cg.getIntegerValueField(.scrollWheelEventPointDeltaAxis1)),
                "point_delta_axis2": .int64(cg.getIntegerValueField(.scrollWheelEventPointDeltaAxis2)),
                "fixed_delta_axis1": .num(cg.getDoubleValueField(.scrollWheelEventFixedPtDeltaAxis1)),
                "fixed_delta_axis2": .num(cg.getDoubleValueField(.scrollWheelEventFixedPtDeltaAxis2)),
                "scroll_count": .int64(cg.getIntegerValueField(.scrollWheelEventScrollCount)),
            ]))
        }
        ProbeLog.shared.write("scroll", "scrollWheel", fields: f)
    }

    @objc private func boundsChanged(_ note: Notification) {
        settleTask?.cancel()
        settleTask = Task { @MainActor [weak self] in
            try? await Task.sleep(for: .milliseconds(250))
            guard let self, !Task.isCancelled else { return }
            let o = self.offset
            ProbeLog.shared.write("scroll", "offset_settled", [
                "offset": .point(o),
                "moved_since_last_settled": .point(CGPoint(x: o.x - self.lastSettled.x, y: o.y - self.lastSettled.y)),
            ])
            self.lastSettled = o
        }
    }

    /// Back to the top-left without logging a settle event (used by "clear").
    func resetOffset() {
        contentView.scroll(to: .zero)
        reflectScrolledClipView(contentView)
        settleTask?.cancel()
        settleTask = nil
        lastSettled = .zero
    }
}
