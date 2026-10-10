import AppKit

/// Area 1. Key events are logged by the app-wide key monitor (so menu shortcuts and
/// Command key-ups are not lost); this view logs what the text system does with them.
@MainActor
final class ProbeTextView: NSTextView {
    static let textCap = 2000

    private func log(_ type: String, _ fields: [(String, JSONValue)]) {
        ProbeLog.shared.write("text", type, fields: fields)
    }

    static func plain(_ s: Any) -> String {
        if let a = s as? NSAttributedString { return a.string }
        if let s = s as? String { return s }
        return String(describing: s)
    }

    override func insertText(_ string: Any, replacementRange: NSRange) {
        log("insertText", [
            ("string", .string(Self.plain(string))),
            ("replacementRange", .range(replacementRange)),
            ("selectedRange", .range(selectedRange())),
            ("hadMarkedText", .bool(hasMarkedText())),
        ])
        super.insertText(string, replacementRange: replacementRange)
    }

    override func setMarkedText(_ string: Any, selectedRange: NSRange, replacementRange: NSRange) {
        log("setMarkedText", [
            ("string", .string(Self.plain(string))),
            ("selectedRange", .range(selectedRange)),
            ("replacementRange", .range(replacementRange)),
            ("markedRange_before", hasMarkedText() ? .range(markedRange()) : .null),
        ])
        super.setMarkedText(string, selectedRange: selectedRange, replacementRange: replacementRange)
    }

    override func unmarkText() {
        log("unmarkText", [("markedRange", hasMarkedText() ? .range(markedRange()) : .null)])
        super.unmarkText()
    }

    override func doCommand(by selector: Selector) {
        log("doCommand", [("selector", .string(NSStringFromSelector(selector)))])
        super.doCommand(by: selector)
    }

    override func didChangeText() {
        super.didChangeText()
        logText()
    }

    func logText() {
        let s = string
        let count = s.count
        log("textChanged", [
            ("text", .string(String(s.prefix(Self.textCap)))),
            ("truncated", .bool(count > Self.textCap)),
            ("characters", .int(count)),
            ("length_utf16", .int((s as NSString).length)),
            ("selectedRange", .range(selectedRange())),
            ("markedRange", hasMarkedText() ? .range(markedRange()) : .null),
        ])
    }

    func clear() {
        string = ""
        undoManager?.removeAllActions()
    }
}

@MainActor
final class TextArea {
    let scrollView: NSScrollView
    let textView: ProbeTextView

    init() {
        scrollView = NSScrollView(frame: NSRect(x: 0, y: 0, width: 400, height: 200))
        scrollView.hasVerticalScroller = true
        scrollView.borderType = .lineBorder
        scrollView.autohidesScrollers = true
        let size = scrollView.contentSize
        textView = ProbeTextView(frame: NSRect(origin: .zero, size: size))
        textView.minSize = NSSize(width: 0, height: size.height)
        textView.maxSize = NSSize(width: CGFloat.greatestFiniteMagnitude, height: CGFloat.greatestFiniteMagnitude)
        textView.isVerticallyResizable = true
        textView.isHorizontallyResizable = false
        textView.autoresizingMask = [.width]
        textView.textContainer?.containerSize = NSSize(width: size.width, height: CGFloat.greatestFiniteMagnitude)
        textView.textContainer?.widthTracksTextView = true

        // A witness must not rewrite what arrives.
        textView.isRichText = false
        textView.importsGraphics = false
        textView.allowsUndo = true
        textView.smartInsertDeleteEnabled = false
        textView.isAutomaticQuoteSubstitutionEnabled = false
        textView.isAutomaticDashSubstitutionEnabled = false
        textView.isAutomaticTextReplacementEnabled = false
        textView.isAutomaticSpellingCorrectionEnabled = false
        textView.isContinuousSpellCheckingEnabled = false
        textView.isGrammarCheckingEnabled = false
        textView.isAutomaticLinkDetectionEnabled = false
        textView.isAutomaticDataDetectionEnabled = false
        textView.isAutomaticTextCompletionEnabled = false
        textView.inlinePredictionType = .no
        textView.writingToolsBehavior = .none
        textView.font = NSFont.systemFont(ofSize: 15)
        textView.textContainerInset = NSSize(width: 4, height: 6)
        textView.setAccessibilityIdentifier("probe.text")
        scrollView.documentView = textView
    }
}
