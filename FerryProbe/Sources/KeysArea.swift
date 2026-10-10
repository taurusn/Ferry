import AppKit

/// Area 5. A focusable view. While it is first responder the app-wide key monitor logs
/// keyDown / keyUp / flagsChanged under "keys" and swallows them, so no shortcut acts.
@MainActor
final class KeysView: NSView {
    private var held: [String] = []
    private var last = "nothing yet"
    private var count = 0

    override var isFlipped: Bool { true }
    override var acceptsFirstResponder: Bool { true }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func becomeFirstResponder() -> Bool { needsDisplay = true; return true }
    override func resignFirstResponder() -> Bool { needsDisplay = true; return true }
    override func keyDown(with event: NSEvent) {}
    override func keyUp(with event: NSEvent) {}
    override func flagsChanged(with event: NSEvent) {}
    override func mouseDown(with event: NSEvent) { window?.makeFirstResponder(self) }

    private var isFocused: Bool { window?.firstResponder === self }

    func reflect(line: String, held: [String]) {
        self.held = held
        count += 1
        last = line
        needsDisplay = true
    }

    func resetDisplay() {
        held = []
        last = "nothing yet"
        count = 0
        needsDisplay = true
    }

    override func draw(_ dirtyRect: NSRect) {
        let path = NSBezierPath(roundedRect: bounds.insetBy(dx: 1, dy: 1), xRadius: 8, yRadius: 8)
        NSColor.textBackgroundColor.setFill()
        path.fill()
        (isFocused ? NSColor.controlAccentColor : NSColor.separatorColor).setStroke()
        path.lineWidth = isFocused ? 2.5 : 1
        path.stroke()
        drawLines([
            (isFocused ? "Focused. Keys are logged and swallowed here." : "Click here or send focus:keys",
             NSFont.systemFont(ofSize: 11, weight: .medium), isFocused ? .controlAccentColor : .secondaryLabelColor),
            ("Held: " + (held.isEmpty ? "none" : held.joined(separator: " + ")),
             NSFont.monospacedSystemFont(ofSize: 13, weight: .semibold), .labelColor),
            ("Last: " + last, NSFont.monospacedSystemFont(ofSize: 11, weight: .regular), .labelColor),
            ("Events: \(count)", NSFont.systemFont(ofSize: 10), .secondaryLabelColor),
        ], in: bounds.insetBy(dx: 12, dy: 10), lineGap: 5)
    }
}
