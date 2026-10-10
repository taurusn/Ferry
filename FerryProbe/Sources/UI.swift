import AppKit

@MainActor
final class FlippedView: NSView {
    override var isFlipped: Bool { true }
}

/// Reports every first responder change, including the ones WKWebView makes itself.
@MainActor
final class ProbeWindow: NSWindow {
    var onFirstResponderChange: ((NSResponder?) -> Void)?

    override func makeFirstResponder(_ responder: NSResponder?) -> Bool {
        let before = firstResponder
        let ok = super.makeFirstResponder(responder)
        if firstResponder !== before { onFirstResponderChange?(firstResponder) }
        return ok
    }
}

/// A labelled area: number, name and a one-line hint drawn above the content.
@MainActor
final class AreaBox: NSView {
    let area: String
    private let label: NSTextField

    init(number: Int, area: String, title: String, hint: String) {
        self.area = area
        let text = NSMutableAttributedString(
            string: "\(number)  \(title)",
            attributes: [.font: NSFont.systemFont(ofSize: 13, weight: .semibold), .foregroundColor: NSColor.labelColor])
        text.append(NSAttributedString(
            string: "   \(hint)",
            attributes: [.font: NSFont.systemFont(ofSize: 11), .foregroundColor: NSColor.secondaryLabelColor]))
        label = NSTextField(labelWithAttributedString: text)
        label.lineBreakMode = .byTruncatingTail
        super.init(frame: .zero)
        addSubview(label)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("not used") }

    override var isFlipped: Bool { true }

    /// Where the area's content goes, in this view's coordinates.
    var contentRect: NSRect { NSRect(x: 10, y: 30, width: bounds.width - 20, height: bounds.height - 40) }

    override func layout() {
        super.layout()
        label.frame = NSRect(x: 10, y: 7, width: bounds.width - 20, height: 18)
    }

    override func draw(_ dirtyRect: NSRect) {
        let path = NSBezierPath(roundedRect: bounds.insetBy(dx: 0.5, dy: 0.5), xRadius: 10, yRadius: 10)
        NSColor.controlBackgroundColor.setFill()
        path.fill()
        NSColor.separatorColor.setStroke()
        path.lineWidth = 1
        path.stroke()
    }
}

/// Multi-line text drawn at a fixed spot; used for the live state in the Keys and Game areas.
@MainActor
func drawLines(_ lines: [(String, NSFont, NSColor)], in rect: NSRect, lineGap: CGFloat = 4) {
    var y = rect.minY
    for (text, font, color) in lines {
        let s = NSAttributedString(string: text, attributes: [.font: font, .foregroundColor: color])
        let h = ceil(s.size().height)
        s.draw(with: NSRect(x: rect.minX, y: y, width: rect.width, height: h),
               options: [.usesLineFragmentOrigin, .truncatesLastVisibleLine])
        y += h + lineGap
        if y > rect.maxY { break }
    }
}
