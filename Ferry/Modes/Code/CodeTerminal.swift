import SwiftUI
import UIKit
import FerryKit

// Ferry Code C3 (PRD-code 6.7, figure 09 of `docs/design/code-screens.src.html`): the real terminal of a background
// session. Ferry Host runs `claude attach` at this phone's size and streams it; FerryKit's TerminalEmulator keeps the
// screen; this file draws it in SF Mono on the Night ground in both appearances, sends the key row and the iOS
// keyboard, follows the phone's size, and detaches when the tab is left.

/// One terminal at a time, for the session view's Terminal tab.
@MainActor @Observable
final class CodeTerminalModel {
    enum Phase: Equatable {
        case idle
        case opening
        case open
        /// The Mac ended it (attach exited, the Mac locked, the grant was turned off); the words say why.
        case ended(String)
        case failed(String)
    }

    private(set) var phase: Phase = .idle
    private(set) var ref: CodeSessionRef?
    /// The phone's keyboard is up for the terminal.
    var keyboardUp = false {
        didSet { AppModel.shared.code.composing = keyboardUp }
    }
    /// Bumped when the screen changes, for observers that need it (the canvas is told directly).
    private(set) var frames = 0

    @ObservationIgnored private(set) var emulator = TerminalEmulator(cols: 58, rows: 30)
    @ObservationIgnored weak var canvas: TerminalCanvas?
    @ObservationIgnored private var id: UInt32?
    @ObservationIgnored private var early: [TerminalMessage] = []
    @ObservationIgnored private var earlyBytes = 0
    @ObservationIgnored private(set) var size = CodeTermSize(cols: 58, rows: 30)
    @ObservationIgnored private var gen = 0
    @ObservationIgnored private var resizeTask: Task<Void, Never>?
    /// The tab is on screen: the terminal stays open only while it is.
    @ObservationIgnored private var wanted = false
    /// A command typed into the terminal once it opens, not sent (CODE-CMD-4: menus only the terminal draws).
    @ObservationIgnored private var pendingType: String?

    /// Types `text` (no Enter) as soon as the terminal is open; at once if it already is.
    func typeWhenOpen(_ text: String) {
        if phase == .open { type(text) } else { pendingType = text }
    }

    var isOpen: Bool { phase == .open }

    // MARK: Lifecycle

    /// The Terminal tab came on screen for this session at this size.
    func show(_ r: CodeSessionRef, size s: CodeTermSize) {
        if ref == r, wanted, phase == .open || phase == .opening { return }
        if ref != r { detach() }
        ref = r
        size = s.clamped
        wanted = true
        open()
    }

    /// Leaving the tab detaches; the session keeps running (CODE-TERM-3).
    func hide() {
        wanted = false
        keyboardUp = false
        canvas?.resignFirstResponder()
        detach()
        phase = .idle
    }

    /// Open again after it ended or failed (the tab's own button).
    func retry() {
        guard ref != nil else { return }
        wanted = true
        open()
    }

    /// A new session with the Mac: its terminal went with the old one, so open again while the tab shows. A start's
    /// terminal is not opened again: the Mac hung its `claude --bg` up with the old session, so nothing started.
    func reconnected() {
        id = nil
        if ref == nil, phase == .open || phase == .opening {
            phase = .ended(String(localized: "The connection to the Mac dropped, so the start was cancelled. Nothing was started."))
            return
        }
        guard wanted, ref != nil else { return }
        open()
    }

    // MARK: A start in a terminal (lane new-session, CODE-ASK-7)

    /// A start is on its way to the Mac in a terminal of this size. If Claude Code asks, the reply names the terminal,
    /// and its first output can arrive just before that reply: held until `adopt`.
    func expectStart(size s: CodeTermSize) {
        hide()
        ref = nil
        size = s.clamped
        emulator = TerminalEmulator(cols: size.cols, rows: size.rows)
        emulator.respond = { [weak self] d in self?.send(d) }
        frames &+= 1
        canvas?.contentChanged()
        phase = .opening
    }

    /// Claude Code asked: the Mac's terminal is this phone's now, showing its question for the owner to answer.
    func adopt(_ o: CodeTermOpened) {
        id = o.id
        phase = .open
        let held = early
        early = []
        earlyBytes = 0
        for m in held where m.id == o.id { apply(m) }
        if size != o.size { sendResize() }
        if let f = TerminalInput.focus(true, modes: emulator.modes) { send(f) }
    }

    /// The start did not ask (it started, or was refused): nothing to show.
    func endStart() {
        guard ref == nil, phase == .opening else { return }
        early = []
        earlyBytes = 0
        phase = .idle
    }

    /// The phone lost its grant or switched Macs.
    func reset() {
        hide()
        ref = nil
    }

    private func detach() {
        gen += 1
        resizeTask?.cancel()
        if let id, let c = AppModel.shared.connection, c.supportsTerminal {
            Task { _ = try? await c.run(.codeTermClose(id: id), timeout: 5) }
        }
        id = nil
        early = []
        earlyBytes = 0
    }

    private func open() {
        guard let r = ref else { return }
        detach()
        gen += 1
        let g = gen
        emulator = TerminalEmulator(cols: size.cols, rows: size.rows)
        emulator.respond = { [weak self] d in self?.send(d) }
        frames += 1
        canvas?.contentChanged()
        guard let c = AppModel.shared.connection, c.state == .connected else {
            phase = .failed(String(localized: "Not connected to the Mac."))
            return
        }
        guard c.supportsTerminal else {
            phase = .failed(String(localized: "Ferry Host on this Mac is too old for the terminal. Update it on the Mac."))
            return
        }
        phase = .opening
        let want = size
        Task { [weak self] in
            do {
                let v = try await c.run(.codeTermOpen(CodeTermOpen(session: r, size: want)), timeout: 20)
                guard let self else { return }
                guard case .codeTermOpened(let o) = v else { throw CommandFailure(.failed, "Unexpected reply.") }
                guard g == self.gen, self.wanted else {
                    Task { _ = try? await c.run(.codeTermClose(id: o.id), timeout: 5) }
                    return
                }
                self.id = o.id
                self.phase = .open
                let held = self.early
                self.early = []
                self.earlyBytes = 0
                for m in held where m.id == o.id { self.apply(m) }
                if self.size != o.size { self.sendResize() }
                if let f = TerminalInput.focus(true, modes: self.emulator.modes) { self.send(f) }
                if let p = self.pendingType {
                    self.pendingType = nil
                    // Let attach draw its prompt first.
                    Task { [weak self] in
                        try? await Task.sleep(for: .milliseconds(600))
                        self?.type(p)
                    }
                }
            } catch {
                guard let self, g == self.gen else { return }
                self.phase = .failed(CodeModel.message(error))
            }
        }
    }

    // MARK: From the Mac

    func receive(_ m: TerminalMessage) {
        switch phase {
        case .opening:
            // Output can arrive before the reply that names its id: hold it (up to 4 MB) until then.
            if case .output(_, let d) = m { earlyBytes += d.count }
            if earlyBytes < 4 << 20 { early.append(m) }
        case .open:
            guard m.id == id else { return }
            apply(m)
        default:
            return
        }
    }

    private func apply(_ m: TerminalMessage) {
        switch m {
        case .output(_, let d):
            emulator.feed(d)
            frames &+= 1
            canvas?.contentChanged()
        case .ended(_, let reason):
            id = nil
            phase = .ended(reason)
            keyboardUp = false
            canvas?.resignFirstResponder()
        case .input:
            break
        }
    }

    // MARK: To the Mac

    private func send(_ d: Data) {
        guard phase == .open, let id, !d.isEmpty, let c = AppModel.shared.connection else { return }
        for m in TerminalMessage.split(d, id: id, input: true) { c.sendTerminal(m) }
    }

    /// The key row (CODE-TERM-2), in the form the terminal asked for.
    func key(_ k: TerminalKey) {
        canvas?.scrollToLive()
        send(k.bytes(applicationCursor: emulator.modes.applicationCursor, kittyFlags: emulator.kittyFlags))
    }

    /// Text from the iOS keyboard: one character as typed, anything longer as one bracketed paste.
    func type(_ text: String) {
        canvas?.scrollToLive()
        send(TerminalInput.text(text, bracketedPaste: emulator.modes.bracketedPaste))
    }

    /// A wheel step for Claude Code's full-screen view; false when the program does not take the mouse.
    func wheel(up: Bool, col: Int, row: Int) -> Bool {
        guard let d = TerminalInput.wheel(up: up, col: col, row: row, modes: emulator.modes) else { return false }
        send(d)
        return true
    }

    /// The view's size in cells changed (rotation, keyboard up or down): the screen follows at once, the Mac
    /// after a short pause so a rotation sends one resize.
    func resize(_ s: CodeTermSize) {
        let s = s.clamped
        guard s != size else { return }
        size = s
        emulator.resize(cols: s.cols, rows: s.rows)
        frames &+= 1
        canvas?.contentChanged()
        guard phase == .open else { return }
        resizeTask?.cancel()
        resizeTask = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(150))
            guard !Task.isCancelled else { return }
            self?.sendResize()
        }
    }

    private func sendResize() {
        guard let id, phase == .open, let c = AppModel.shared.connection else { return }
        let s = size
        Task { _ = try? await c.run(.codeTermResize(id: id, size: s), timeout: 8) }
    }
}

// MARK: - The canvas

/// Draws the emulator's screen, cell by cell on a fixed grid, and takes the iOS keyboard (UIKeyInput).
final class TerminalCanvas: UIView, UIKeyInput {
    weak var model: CodeTerminalModel?
    var onCells: ((CodeTermSize) -> Void)?
    var onKeyboard: ((Bool) -> Void)?

    static let inset: CGFloat = 6
    private var fontSize: CGFloat = 10.5
    private var regular = UIFont.monospacedSystemFont(ofSize: 10.5, weight: .regular)
    private var boldFont = UIFont.monospacedSystemFont(ofSize: 10.5, weight: .bold)
    private(set) var cellW: CGFloat = 6.3
    private(set) var cellH: CGFloat = 13
    private var lastCells: CodeTermSize?
    /// Lines scrolled back into the main screen's history (0 shows the live screen).
    private var back = 0
    private var panCarry: CGFloat = 0
    private var syncFallback: DispatchWorkItem?
    private var glyphWidth: [String: CGFloat] = [:]

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = Tone.color(.ink2)
        isOpaque = true
        contentMode = .redraw
        measure()
        addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(tapped)))
        let pan = UIPanGestureRecognizer(target: self, action: #selector(panned(_:)))
        pan.maximumNumberOfTouches = 1
        addGestureRecognizer(pan)
        isAccessibilityElement = true
        accessibilityTraits = [.staticText, .allowsDirectInteraction]
    }

    required init?(coder: NSCoder) { fatalError() }

    private func measure() {
        regular = UIFont.monospacedSystemFont(ofSize: fontSize, weight: .regular)
        boldFont = UIFont.monospacedSystemFont(ofSize: fontSize, weight: .bold)
        cellW = ("M" as NSString).size(withAttributes: [.font: regular]).width
        cellH = ceil(regular.lineHeight)
        glyphWidth = [:]
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        let cols = Int((bounds.width - 2 * Self.inset) / cellW)
        let rows = Int((bounds.height - 2 * Self.inset) / cellH)
        guard cols > 0, rows > 0 else { return }
        let s = CodeTermSize(cols: cols, rows: rows)
        if s != lastCells {
            lastCells = s
            onCells?(s)
        }
    }

    /// New output: draw on the next frame, or when the program's synchronised frame ends (at most 200 ms later).
    func contentChanged() {
        guard let e = model?.emulator else { return }
        if e.modes.synchronized {
            if syncFallback == nil {
                let w = DispatchWorkItem { [weak self] in self?.syncFallback = nil; self?.setNeedsDisplay() }
                syncFallback = w
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.2, execute: w)
            }
            return
        }
        syncFallback?.cancel()
        syncFallback = nil
        back = min(back, e.scrollback.count)
        setNeedsDisplay()
        accessibilityValue = nil
    }

    func scrollToLive() {
        if back != 0 { back = 0; setNeedsDisplay() }
    }

    // MARK: Drawing

    private func row(_ y: Int, _ e: TerminalEmulator) -> [TermCell] {
        guard back > 0 else { return e.line(y) }
        let sb = e.scrollback
        let i = sb.count - back + y
        if i < sb.count { return i >= 0 ? sb[i] : [] }
        return e.line(i - sb.count)
    }

    override func draw(_ rect: CGRect) {
        guard let ctx = UIGraphicsGetCurrentContext(), let e = model?.emulator else { return }
        ctx.setFillColor(Tone.color(.ink2).cgColor)
        ctx.fill(bounds)
        let rows = e.rows, cols = e.cols
        let ox = Self.inset, oy = Self.inset
        let textY = (cellH - regular.lineHeight) / 2
        for y in 0..<rows {
            let line = row(y, e)
            guard !line.isEmpty else { continue }
            let top = oy + CGFloat(y) * cellH
            // Grounds first, one rectangle per run of the same ground, so no seam shows between cells.
            var gx = 0
            let n = min(cols, line.count)
            while gx < n {
                guard let bg = Self.colors(line[gx].style).bg else { gx += 1; continue }
                var end = gx + 1
                while end < n, Self.colors(line[end].style).bg == bg { end += 1 }
                ctx.setFillColor(bg.cgColor)
                ctx.fill(CGRect(x: floor(ox + CGFloat(gx) * cellW), y: floor(top), width: ceil(CGFloat(end - gx) * cellW), height: ceil(cellH)))
                gx = end
            }
            var run = ""
            var runX = 0
            var runStyle = TermStyle()
            func flush() {
                guard !run.isEmpty else { return }
                draw(run, style: runStyle, at: CGPoint(x: ox + CGFloat(runX) * cellW, y: top + textY), cells: run.count)
                run = ""
            }
            for x in 0..<min(cols, line.count) {
                let c = line[x]
                if c.width == 0 { continue }
                if c.text.isEmpty || c.text == " " || c.style.attrs.contains(.hidden) {
                    flush()
                    if c.style.attrs.contains(.underline), !c.style.attrs.contains(.hidden) {
                        draw(" ", style: c.style, at: CGPoint(x: ox + CGFloat(x) * cellW, y: top + textY), cells: 1)
                    }
                    continue
                }
                if c.width == 1, c.text.utf8.count == 1 {
                    if !run.isEmpty, runStyle == c.style, runX + run.count == x {
                        run += c.text
                    } else {
                        flush()
                        run = c.text
                        runX = x
                        runStyle = c.style
                    }
                } else {
                    // Anything outside ASCII sits in its own cell or two, whatever font draws it, so the grid holds.
                    // Box-drawing lines and block elements are drawn as shapes, so borders and Claude's mark join up.
                    flush()
                    let cellRect = CGRect(x: ox + CGFloat(x) * cellW, y: top, width: cellW * CGFloat(Int(c.width)), height: cellH)
                    if !drawShape(c.text, style: c.style, in: cellRect, ctx: ctx) {
                        draw(c.text, style: c.style, at: CGPoint(x: cellRect.minX, y: top + textY), cells: Int(c.width))
                    }
                }
            }
            flush()
        }
        // The terminal's own cursor, when the program shows it (Claude Code draws its own and hides this one).
        if back == 0, e.modes.cursorVisible, e.cursorY < rows, e.cursorX < cols {
            ctx.setFillColor(Tone.color(.paper).withAlphaComponent(0.55).cgColor)
            ctx.fill(CGRect(x: ox + CGFloat(e.cursorX) * cellW, y: oy + CGFloat(e.cursorY) * cellH, width: cellW, height: cellH))
        }
        if back > 0 {
            // A thin rule on the trailing edge says this is history, not the live screen.
            ctx.setFillColor(Tone.color(.sage).cgColor)
            let h = max(20, bounds.height * CGFloat(rows) / CGFloat(rows + e.scrollback.count))
            let pos = (bounds.height - h) * (1 - CGFloat(back) / CGFloat(max(1, e.scrollback.count)))
            ctx.fill(CGRect(x: bounds.width - 3, y: pos, width: 2, height: h))
        }
    }

    /// Light box drawing (straight, rounded corners, tees, cross), heavy and double lines drawn as light ones, and the
    /// block elements (halves, quadrants, eighths, shades), drawn with rectangles and paths. False for anything else.
    private func drawShape(_ s: String, style: TermStyle, in r: CGRect, ctx: CGContext) -> Bool {
        guard s.unicodeScalars.count == 1, let v = s.unicodeScalars.first?.value, (0x2500...0x259F).contains(v) else { return false }
        let fg = Self.colors(style).fg.withAlphaComponent(style.attrs.contains(.dim) ? 0.6 : 1)
        let cx = r.midX, cy = r.midY
        if v >= 0x2580 {
            ctx.saveGState()
            defer { ctx.restoreGState() }
            // Whole pixels, no smoothing: blocks and their quarters meet without a seam.
            ctx.setShouldAntialias(false)
            ctx.setFillColor(fg.cgColor)
            // Each part is widened to whole pixels, so neighbouring blocks meet without a seam.
            let scale = max(1, traitCollection.displayScale)
            let r = CGRect(x: floor(r.minX * scale) / scale, y: floor(r.minY * scale) / scale,
                           width: (ceil(r.maxX * scale) - floor(r.minX * scale)) / scale, height: (ceil(r.maxY * scale) - floor(r.minY * scale)) / scale)
            let w = r.width, h = r.height
            func q(_ ql: Bool, _ qr: Bool, _ bl: Bool, _ br: Bool) {
                if ql { ctx.fill(CGRect(x: r.minX, y: r.minY, width: w / 2, height: h / 2)) }
                if qr { ctx.fill(CGRect(x: r.minX + w / 2, y: r.minY, width: w / 2, height: h / 2)) }
                if bl { ctx.fill(CGRect(x: r.minX, y: r.minY + h / 2, width: w / 2, height: h / 2)) }
                if br { ctx.fill(CGRect(x: r.minX + w / 2, y: r.minY + h / 2, width: w / 2, height: h / 2)) }
            }
            switch v {
            case 0x2580: ctx.fill(CGRect(x: r.minX, y: r.minY, width: w, height: h / 2))
            case 0x2581...0x2588:
                let k = CGFloat(v - 0x2580) / 8
                ctx.fill(CGRect(x: r.minX, y: r.maxY - h * k, width: w, height: h * k))
            case 0x2589...0x258F:
                let k = CGFloat(0x2590 - v) / 8
                ctx.fill(CGRect(x: r.minX, y: r.minY, width: w * k, height: h))
            case 0x2590: ctx.fill(CGRect(x: r.minX + w / 2, y: r.minY, width: w / 2, height: h))
            case 0x2591, 0x2592, 0x2593:
                ctx.setFillColor(fg.withAlphaComponent(CGFloat(v - 0x2590) * 0.25).cgColor)
                ctx.fill(r)
            case 0x2594: ctx.fill(CGRect(x: r.minX, y: r.minY, width: w, height: h / 8))
            case 0x2595: ctx.fill(CGRect(x: r.maxX - w / 8, y: r.minY, width: w / 8, height: h))
            case 0x2596: q(false, false, true, false)
            case 0x2597: q(false, false, false, true)
            case 0x2598: q(true, false, false, false)
            case 0x2599: q(true, false, true, true)
            case 0x259A: q(true, false, false, true)
            case 0x259B: q(true, true, true, false)
            case 0x259C: q(true, true, false, true)
            case 0x259D: q(false, true, false, false)
            case 0x259E: q(false, true, true, false)
            case 0x259F: q(false, true, true, true)
            default: return false
            }
            return true
        }
        // Which arms leave the centre: up, right, down, left.
        let arms: (Bool, Bool, Bool, Bool)?
        var rounded = false
        switch v {
        case 0x2500, 0x2501, 0x2550, 0x254C, 0x254D, 0x2504, 0x2505, 0x2508, 0x2509: arms = (false, true, false, true)
        case 0x2502, 0x2503, 0x2551, 0x254E, 0x254F, 0x2506, 0x2507, 0x250A, 0x250B: arms = (true, false, true, false)
        case 0x250C...0x250F, 0x2552...0x2554: arms = (false, true, true, false)
        case 0x2510...0x2513, 0x2555...0x2557: arms = (false, false, true, true)
        case 0x2514...0x2517, 0x2558...0x255A: arms = (true, true, false, false)
        case 0x2518...0x251B, 0x255B...0x255D: arms = (true, false, false, true)
        case 0x251C...0x2523, 0x255E...0x2560: arms = (true, true, true, false)
        case 0x2524...0x252B, 0x2561...0x2563: arms = (true, false, true, true)
        case 0x252C...0x2533, 0x2564...0x2566: arms = (false, true, true, true)
        case 0x2534...0x253B, 0x2567...0x2569: arms = (true, true, false, true)
        case 0x253C...0x254B, 0x256A...0x256C: arms = (true, true, true, true)
        case 0x256D: arms = (false, true, true, false); rounded = true
        case 0x256E: arms = (false, false, true, true); rounded = true
        case 0x256F: arms = (true, false, false, true); rounded = true
        case 0x2570: arms = (true, true, false, false); rounded = true
        case 0x2574: arms = (false, false, false, true)
        case 0x2575: arms = (true, false, false, false)
        case 0x2576: arms = (false, true, false, false)
        case 0x2577: arms = (false, false, true, false)
        default: arms = nil
        }
        guard let (up, right, down, left) = arms else { return false }
        let heavy = [0x2501, 0x2503, 0x250F, 0x2513, 0x2517, 0x251B, 0x2523, 0x252B, 0x2533, 0x253B, 0x254B].contains(Int(v))
        let lw: CGFloat = max(1, (heavy ? 2 : 1) * (traitCollection.displayScale >= 3 ? 1.0 : 1.0))
        ctx.setStrokeColor(fg.cgColor)
        ctx.setLineWidth(lw)
        ctx.setLineCap(.butt)
        let px = 1 / max(1, traitCollection.displayScale)
        let mx = (cx / px).rounded() * px + (lw.truncatingRemainder(dividingBy: 2) == 1 ? px / 2 : 0)
        let my = (cy / px).rounded() * px + (lw.truncatingRemainder(dividingBy: 2) == 1 ? px / 2 : 0)
        if rounded {
            let rad = min(r.width, r.height) / 2
            let path = CGMutablePath()
            let start = CGPoint(x: up ? mx : (down ? mx : 0), y: up ? r.minY : r.maxY)
            let end = CGPoint(x: right ? r.maxX : r.minX, y: my)
            path.move(to: start)
            path.addArc(tangent1End: CGPoint(x: mx, y: my), tangent2End: end, radius: rad)
            path.addLine(to: end)
            ctx.addPath(path)
            ctx.strokePath()
            return true
        }
        if up { ctx.move(to: CGPoint(x: mx, y: r.minY)); ctx.addLine(to: CGPoint(x: mx, y: my)) }
        if down { ctx.move(to: CGPoint(x: mx, y: r.maxY)); ctx.addLine(to: CGPoint(x: mx, y: my)) }
        if left { ctx.move(to: CGPoint(x: r.minX, y: my)); ctx.addLine(to: CGPoint(x: mx, y: my)) }
        if right { ctx.move(to: CGPoint(x: r.maxX, y: my)); ctx.addLine(to: CGPoint(x: mx, y: my)) }
        // Arms meet at the centre without a notch.
        if (up || down) && (left || right) {
            ctx.move(to: CGPoint(x: mx - lw / 2, y: my)); ctx.addLine(to: CGPoint(x: mx + lw / 2, y: my))
        }
        ctx.strokePath()
        return true
    }

    /// A character that has an emoji form is drawn in its text form, so colour comes only from Ferry's tokens.
    private static func textForm(_ s: String) -> String {
        guard s.unicodeScalars.count == 1, let u = s.unicodeScalars.first, u.properties.isEmoji, u.value > 0xFF else { return s }
        return s + "\u{FE0E}"
    }

    private func draw(_ raw: String, style: TermStyle, at p: CGPoint, cells: Int) {
        let s = raw.utf8.count > 1 ? Self.textForm(raw) : raw
        let (fg, _) = Self.colors(style)
        var font = style.attrs.contains(.bold) ? boldFont : regular
        if style.attrs.contains(.italic), let d = font.fontDescriptor.withSymbolicTraits(.traitItalic) { font = UIFont(descriptor: d, size: fontSize) }
        var attrs: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: style.attrs.contains(.dim) ? fg.withAlphaComponent(0.6) : fg]
        if style.attrs.contains(.underline) { attrs[.underlineStyle] = NSUnderlineStyle.single.rawValue }
        if style.attrs.contains(.strike) { attrs[.strikethroughStyle] = NSUnderlineStyle.single.rawValue }
        let room = cellW * CGFloat(cells)
        if s.utf8.count > 1 {
            // A glyph from a fallback font wider than its cells is scaled to fit them.
            let w = glyphWidth[s] ?? { let v = (s as NSString).size(withAttributes: [.font: font]).width; glyphWidth[s] = v; return v }()
            if w > room * 1.04, w > 0 {
                let scaled = font.withSize(fontSize * room / w)
                attrs[.font] = scaled
                let dy = (font.lineHeight - scaled.lineHeight) / 2
                (s as NSString).draw(at: CGPoint(x: p.x, y: p.y + dy), withAttributes: attrs)
                return
            }
            (s as NSString).draw(at: CGPoint(x: p.x + (room - w) / 2, y: p.y), withAttributes: attrs)
            return
        }
        (s as NSString).draw(at: p, withAttributes: attrs)
    }

    /// Foreground and ground from Ferry's tokens; inverse swaps them on the Night ground.
    static func colors(_ s: TermStyle) -> (fg: UIColor, bg: UIColor?) {
        var fg = TermTone.foreground(s.fg)
        var bg = TermTone.background(s.bg)
        if s.attrs.contains(.inverse) {
            let f = bg ?? .ink2
            bg = fg
            fg = f
        }
        return (Tone.color(fg), bg.map { Tone.color($0) })
    }

    // MARK: Touch

    @objc private func tapped() {
        if isFirstResponder { return }
        _ = becomeFirstResponder()
    }

    @objc private func panned(_ g: UIPanGestureRecognizer) {
        guard let m = model else { return }
        if g.state == .began { panCarry = 0 }
        let dy = g.translation(in: self).y
        g.setTranslation(.zero, in: self)
        panCarry += dy
        let p = g.location(in: self)
        let col = max(0, Int((p.x - Self.inset) / cellW)), row = max(0, Int((p.y - Self.inset) / cellH))
        while abs(panCarry) >= cellH {
            let up = panCarry > 0 // the finger moves down: earlier lines come into view
            panCarry -= up ? cellH : -cellH
            if m.wheel(up: up, col: col, row: row) { continue }
            let limit = m.emulator.scrollback.count
            back = min(max(0, back + (up ? 1 : -1)), limit)
            setNeedsDisplay()
        }
    }

    func toggleKeyboard() {
        if isFirstResponder { _ = resignFirstResponder() } else { _ = becomeFirstResponder() }
    }

    override var canBecomeFirstResponder: Bool { true }

    override func becomeFirstResponder() -> Bool {
        let ok = super.becomeFirstResponder()
        if ok { onKeyboard?(true) }
        return ok
    }

    override func resignFirstResponder() -> Bool {
        let ok = super.resignFirstResponder()
        if ok { onKeyboard?(false) }
        return ok
    }

    // MARK: UIKeyInput

    var hasText: Bool { true }
    func insertText(_ text: String) { model?.type(text) }
    func deleteBackward() { model?.key(.backspace) }

    var autocorrectionType: UITextAutocorrectionType = .no
    var autocapitalizationType: UITextAutocapitalizationType = .none
    var spellCheckingType: UITextSpellCheckingType = .no
    var smartQuotesType: UITextSmartQuotesType = .no
    var smartDashesType: UITextSmartDashesType = .no
    var smartInsertDeleteType: UITextSmartInsertDeleteType = .no
    var inlinePredictionType: UITextInlinePredictionType = .no
    var keyboardAppearance: UIKeyboardAppearance = .dark
    var returnKeyType: UIReturnKeyType = .default

    // MARK: Accessibility

    override var accessibilityLabel: String? {
        get { String(localized: "Terminal") }
        set {}
    }

    override var accessibilityValue: String? {
        get { model.map { $0.emulator.text().trimmingCharacters(in: .newlines) } }
        set {}
    }
}

/// Ferry's tokens as UIKit colours, for the terminal's drawing (Design/Tokens.swift holds the values).
enum Tone {
    private static let table: [TermTone: UIColor] = [
        .paper: UIColor(Tok.paper), .paper2: UIColor(Tok.paper2), .tint1: UIColor(Tok.tint1), .tint2: UIColor(Tok.tint2),
        .tint3: UIColor(Tok.tint3), .sage: UIColor(Tok.sage), .ink: UIColor(Tok.ink), .ink2: UIColor(Tok.ink2), .rust: UIColor(Tok.rust),
    ]
    static func color(_ t: TermTone) -> UIColor { table[t] ?? .white }
}

struct TerminalCanvasView: UIViewRepresentable {
    let model: CodeTerminalModel

    func makeUIView(context: Context) -> TerminalCanvas {
        let v = TerminalCanvas(frame: .zero)
        v.model = model
        model.canvas = v
        v.onCells = { [weak model] s in model?.resize(s) }
        v.onKeyboard = { [weak model] up in model?.keyboardUp = up }
        return v
    }

    func updateUIView(_ v: TerminalCanvas, context: Context) {
        v.model = model
        model.canvas = v
    }

    static func dismantleUIView(_ v: TerminalCanvas, coordinator: ()) {
        _ = v.resignFirstResponder()
    }
}

// MARK: - The tab

/// The Terminal tab: the canvas on the Night ground, its states, and the key row (CODE-TERM-1 to 3).
struct CodeTerminalPane: View {
    /// The session to attach to; nil for a start's terminal, which the New sheet opens and closes itself (lane new-session).
    let ref: CodeSessionRef?
    let granted: Bool
    @Environment(AppModel.self) private var model
    @Environment(\.palette) private var palette
    @Environment(\.scenePhase) private var scenePhase

    private var term: CodeTerminalModel { model.code.terminal }

    var body: some View {
        VStack(spacing: 6) {
            if !granted {
                quiet(icon: "lock", Text("The terminal needs Terminal for this phone. Turn it on at the Mac, in Ferry Host's settings, Phones."))
                Spacer(minLength: 0)
            } else {
                ZStack(alignment: .top) {
                    TerminalCanvasView(model: term)
                        .clipShape(RoundedRectangle(cornerRadius: Tok.corner))
                        .overlay(RoundedRectangle(cornerRadius: Tok.corner).stroke(Tok.paper.opacity(0.14), lineWidth: 1))
                        .environment(\.layoutDirection, .leftToRight)
                    // A start's end is said by the New sheet under the screen, so Claude Code's last words stay visible.
                    if ref != nil || !startEnded { status.padding(10) }
                }
                keyRow
            }
        }
        .onAppear { if granted, let ref { term.show(ref, size: term.size) } }
        .onDisappear { if ref != nil { term.hide() } }
        .onChange(of: granted) { _, on in
            guard let ref else { return }
            if on { term.show(ref, size: term.size) } else { term.hide() }
        }
        .onChange(of: scenePhase) { _, phase in
            guard let ref else { return }
            if phase == .background { term.hide() } else if phase == .active, granted { term.show(ref, size: term.size) }
        }
    }

    private var startEnded: Bool { if case .ended = term.phase { true } else { false } }

    @ViewBuilder private var status: some View {
        switch term.phase {
        case .opening:
            HStack(spacing: 10) {
                WeaveIndicator(color: Tok.paper, lineWidth: 1.4).frame(width: 30, height: 12)
                Text(ref == nil ? "Starting Claude Code on the Mac" : "Opening the session's terminal on the Mac").font(Tok.sans(13)).foregroundStyle(Tok.paper)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 12).padding(.vertical, 10)
            .background(RoundedRectangle(cornerRadius: Tok.corner).fill(Tok.ink))
        case .ended(let why), .failed(let why):
            VStack(alignment: .leading, spacing: 10) {
                if case .failed = term.phase { CodeFailLine(text: why) } else {
                    HStack(alignment: .top, spacing: 10) {
                        Icon(name: "info.circle", size: 18)
                        Text(verbatim: MacWords.local(why)).font(Tok.sans(13)).fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 0)
                    }
                    .foregroundStyle(Tok.paper)
                    .padding(.horizontal, 12).padding(.vertical, 10)
                    .background(RoundedRectangle(cornerRadius: Tok.corner).fill(Tok.ink))
                }
                if ref != nil {
                    Button { term.retry() } label: {
                        HStack(spacing: 8) { Icon(name: "arrow.clockwise", size: 16); Text("Open the terminal again") }
                    }
                    .buttonStyle(LoomButtonStyle(kind: .fill, height: 44))
                    .environment(\.palette, .night)
                }
            }
        default:
            EmptyView()
        }
    }

    /// esc, tab, ⇧⇥, ↑ ↓ ← →, ⌃C, ⌃R, Enter, and the keyboard (CODE-TERM-2).
    private var keyRow: some View {
        HStack(spacing: 4) {
            key("esc", .escape, label: "Escape")
            key("tab", .tab, label: "Tab")
            key("⇧⇥", .backTab, label: "Shift Tab, cycles the mode")
            key("↑", .up, label: "Up")
            key("↓", .down, label: "Down")
            key("←", .left, label: "Left")
            key("→", .right, label: "Right")
            key("⌃C", .controlC, label: "Control C")
            key("⌃R", .controlR, label: "Control R")
            key("⏎", .enter, label: "Return")
            Button { term.canvas?.toggleKeyboard() } label: {
                Icon(name: term.keyboardUp ? "keyboard.chevron.compact.down" : "keyboard", size: 17)
                    .foregroundStyle(palette.head)
                    .frame(maxWidth: .infinity).frame(height: 38)
                    .background(RoundedRectangle(cornerRadius: Tok.corner).fill(palette.cap))
                    .overlay(RoundedRectangle(cornerRadius: Tok.corner).stroke(palette.capEdge, lineWidth: 1))
            }
            .buttonStyle(.plain)
            .accessibilityLabel(term.keyboardUp ? "Hide the keyboard" : "Show the keyboard")
        }
        .disabled(!term.isOpen)
        .opacity(term.isOpen ? 1 : 0.45)
        .environment(\.layoutDirection, .leftToRight)
    }

    private func key(_ text: String, _ k: TerminalKey, label: LocalizedStringKey) -> some View {
        Button { term.key(k) } label: {
            Text(verbatim: text)
                .font(Tok.sans(12.5, medium: true, fixed: true))
                .lineLimit(1).minimumScaleFactor(0.7)
                .foregroundStyle(palette.head)
                .frame(maxWidth: .infinity).frame(height: 38)
                .background(RoundedRectangle(cornerRadius: Tok.corner).fill(palette.cap))
                .overlay(RoundedRectangle(cornerRadius: Tok.corner).stroke(palette.capEdge, lineWidth: 1))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }

    private func quiet(icon: String, _ text: Text) -> some View {
        HStack(spacing: 10) {
            Icon(name: icon, size: 18).foregroundStyle(palette.quiet)
            text.font(Tok.sans(14)).foregroundStyle(palette.text).fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 14).padding(.vertical, 10).frame(minHeight: 52).glass()
        .accessibilityElement(children: .combine)
    }
}
