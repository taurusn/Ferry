import AppKit
import CoreGraphics
import Synchronization
import FerryKit

/// Turns phone input into CGEvents on this Mac.
///
/// Events are posted at the session tap from a private event source, so they never reset the hardware idle
/// counter that "local input wins" watches (measured on this Mac, PRD section 9). All work runs on one serial
/// queue, in the order the phone sent it.
final class Injector: @unchecked Sendable {
    let queue = DispatchQueue(label: "ferry.host.injector", qos: .userInteractive)
    private let source: CGEventSource?
    let layout = KeyboardLayoutMap()

    // Pointer state (queue-confined).
    private var position: CGPoint
    private var buttonsDown: Set<MouseButton> = []
    private var lastClick: (button: MouseButton, time: TimeInterval, point: CGPoint, count: Int)?
    // Keyboard state (queue-confined).
    private var modifiersFromKeys: CGEventFlags = []
    private var keysDown: Set<UInt16> = []
    private var repeatTimer: DispatchSourceTimer?
    private var repeatingKey: UInt16?

    /// Time of the last event posted at the HID tap (media keys), so local-input detection can ignore it.
    let lastHIDPost = Mutex<TimeInterval>(0)
    /// Time of the last event Ferry posted anywhere.
    let lastPost = Mutex<TimeInterval>(0)
    /// Time Ferry last typed text, so its own caret moves do not end a typing epoch.
    let lastText = Mutex<TimeInterval>(0)

    init() {
        source = CGEventSource(stateID: .privateState)
        position = CGEvent(source: nil)?.location ?? .zero
    }

    // MARK: Pointer

    /// Moves the pointer by a delta in points; with `raw`, the deltas also travel unclamped for games.
    func move(dx: Double, dy: Double, raw: Bool, modifiers: CGEventFlags) {
        let bounds = Injector.desktopBounds()
        var p = currentPosition()
        p.x = min(max(p.x + dx, bounds.minX), bounds.maxX - 1)
        p.y = min(max(p.y + dy, bounds.minY), bounds.maxY - 1)
        position = p
        let type: CGEventType
        let button: CGMouseButton
        if buttonsDown.contains(.left) { type = .leftMouseDragged; button = .left }
        else if buttonsDown.contains(.right) { type = .rightMouseDragged; button = .right }
        else if buttonsDown.contains(.middle) { type = .otherMouseDragged; button = .center }
        else { type = .mouseMoved; button = .left }
        guard let e = CGEvent(mouseEventSource: source, mouseType: type, mouseCursorPosition: p, mouseButton: button) else { return }
        e.setIntegerValueField(.mouseEventDeltaX, value: Int64(dx.rounded()))
        e.setIntegerValueField(.mouseEventDeltaY, value: Int64(dy.rounded()))
        e.setDoubleValueField(.mouseEventDeltaX, value: dx)
        e.setDoubleValueField(.mouseEventDeltaY, value: dy)
        e.flags = modifiers.union(modifiersFromKeys)
        post(e)
        // Relative mode for games (PRD PAD-9): keep the cursor off the edges so deltas never stop.
        if raw, buttonsDown.isEmpty, p.x <= bounds.minX + 40 || p.x >= bounds.maxX - 41 || p.y <= bounds.minY + 40 || p.y >= bounds.maxY - 41 {
            let main = CGDisplayBounds(CGMainDisplayID())
            let c = CGPoint(x: main.midX, y: main.midY)
            CGWarpMouseCursorPosition(c)
            CGAssociateMouseAndMouseCursorPosition(1)
            position = c
        }
    }

    /// Moves the pointer to a normalised position on a display.
    func move(toDisplay id: CGDirectDisplayID, x: Double, y: Double) {
        let b = CGDisplayBounds(id)
        guard !b.isEmpty else { return }
        let target = CGPoint(x: b.minX + x * (b.width - 1), y: b.minY + y * (b.height - 1))
        let cur = currentPosition()
        move(dx: target.x - cur.x, dy: target.y - cur.y, raw: false, modifiers: [])
    }

    func button(_ b: MouseButton, down: Bool, modifiers: CGEventFlags) {
        let p = currentPosition()
        let now = ProcessInfo.processInfo.systemUptime
        if down {
            var count = 1
            if let last = lastClick, last.button == b, now - last.time <= NSEvent.doubleClickInterval,
               hypot(p.x - last.point.x, p.y - last.point.y) <= 5 {
                count = min(last.count + 1, 3)
            }
            lastClick = (b, now, p, count)
            buttonsDown.insert(b)
        } else {
            buttonsDown.remove(b)
        }
        let (type, cg): (CGEventType, CGMouseButton) = switch (b, down) {
        case (.left, true): (.leftMouseDown, .left)
        case (.left, false): (.leftMouseUp, .left)
        case (.right, true): (.rightMouseDown, .right)
        case (.right, false): (.rightMouseUp, .right)
        case (.middle, true): (.otherMouseDown, .center)
        case (.middle, false): (.otherMouseUp, .center)
        }
        guard let e = CGEvent(mouseEventSource: source, mouseType: type, mouseCursorPosition: p, mouseButton: cg) else { return }
        e.setIntegerValueField(.mouseEventClickState, value: Int64(lastClick?.count ?? 1))
        e.flags = modifiers.union(modifiersFromKeys)
        post(e)
    }

    /// Scrolls by a finger movement in points; natural scrolling follows the Mac's own setting.
    func scroll(fingerDX: Double, fingerDY: Double, phase: ScrollPhase, momentum: MomentumPhase) {
        let natural = Injector.naturalScrolling()
        let sign: Double = natural ? 1 : -1
        let wheelY = fingerDY * sign, wheelX = fingerDX * sign
        guard let e = CGEvent(scrollWheelEvent2Source: source, units: .pixel, wheelCount: 2,
                              wheel1: Int32(wheelY.rounded()), wheel2: Int32(wheelX.rounded()), wheel3: 0) else { return }
        e.setIntegerValueField(.scrollWheelEventIsContinuous, value: 1)
        e.setDoubleValueField(.scrollWheelEventPointDeltaAxis1, value: wheelY)
        e.setDoubleValueField(.scrollWheelEventPointDeltaAxis2, value: wheelX)
        e.setDoubleValueField(.scrollWheelEventFixedPtDeltaAxis1, value: wheelY)
        e.setDoubleValueField(.scrollWheelEventFixedPtDeltaAxis2, value: wheelX)
        e.setIntegerValueField(.scrollWheelEventScrollPhase, value: Injector.phaseValue(phase))
        e.setIntegerValueField(.scrollWheelEventMomentumPhase, value: Int64(momentum.rawValue))
        e.location = currentPosition()
        e.flags = modifiersFromKeys
        post(e)
    }

    // MARK: Keys

    func key(_ code: UInt16, down: Bool, modifiers: CGEventFlags) {
        if let mod = KeyCode.modifiers[code] {
            let flag = Injector.flags(for: mod)
            if down { modifiersFromKeys.insert(flag) } else { modifiersFromKeys.remove(flag) }
            guard let e = CGEvent(keyboardEventSource: source, virtualKey: code, keyDown: down) else { return }
            e.type = .flagsChanged
            e.flags = modifiersFromKeys.union(modifiers)
            post(e)
            return
        }
        if down { keysDown.insert(code) } else { keysDown.remove(code) }
        postKey(code, down: down, flags: modifiers.union(modifiersFromKeys).union(Injector.extraFlags(for: code)))
        if down { startRepeat(code, flags: modifiers) } else if repeatingKey == code { stopRepeat() }
    }

    /// Presses and releases a key with exactly these modifiers, independent of anything held.
    func tap(_ code: UInt16, flags: CGEventFlags) {
        let f = flags.union(Injector.extraFlags(for: code))
        postKey(code, down: true, flags: f)
        postKey(code, down: false, flags: f)
    }

    private func postKey(_ code: UInt16, down: Bool, flags: CGEventFlags, autorepeat: Bool = false) {
        guard let e = CGEvent(keyboardEventSource: source, virtualKey: code, keyDown: down) else { return }
        e.flags = flags
        if autorepeat { e.setIntegerValueField(.keyboardEventAutorepeat, value: 1) }
        post(e)
    }

    private func startRepeat(_ code: UInt16, flags: CGEventFlags) {
        stopRepeat()
        repeatingKey = code
        let t = DispatchSource.makeTimerSource(queue: queue)
        let delay = max(0.15, NSEvent.keyRepeatDelay), interval = max(0.015, NSEvent.keyRepeatInterval)
        t.schedule(deadline: .now() + delay, repeating: interval)
        t.setEventHandler { [weak self] in
            guard let self, self.keysDown.contains(code) else { self?.stopRepeat(); return }
            self.postKey(code, down: true, flags: flags.union(self.modifiersFromKeys).union(Injector.extraFlags(for: code)), autorepeat: true)
        }
        repeatTimer = t
        t.resume()
    }

    private func stopRepeat() {
        repeatTimer?.cancel()
        repeatTimer = nil
        repeatingKey = nil
    }

    /// Releases every key, modifier and button this injector holds.
    func releaseEverything() {
        stopRepeat()
        for code in keysDown { postKey(code, down: false, flags: []) }
        keysDown = []
        if !modifiersFromKeys.isEmpty {
            modifiersFromKeys = []
            if let e = CGEvent(keyboardEventSource: source, virtualKey: KeyCode.command, keyDown: false) {
                e.type = .flagsChanged
                e.flags = []
                post(e)
            }
        }
        for b in buttonsDown { button(b, down: false, modifiers: []) }
        buttonsDown = []
    }

    // MARK: Text (PRD KEY-2)

    enum TextPath: String, Sendable { case keys, unicode, paste }

    /// Types text one grapheme cluster at a time, each through one path.
    func type(_ text: String, deleting: Int, pasteApp: Bool) {
        lastText.withLock { $0 = ProcessInfo.processInfo.systemUptime }
        defer { lastText.withLock { $0 = ProcessInfo.processInfo.systemUptime } }
        for _ in 0..<deleting { tap(KeyCode.delete, flags: []) }
        guard !text.isEmpty else { return }
        if pasteApp, text.contains(where: { layout.lookup($0) == nil && !$0.isNewline }) {
            Paster.paste(text) { [weak self] in self?.tap(KeyCode.v, flags: .maskCommand) }
            return
        }
        for ch in text.precomposedStringWithCanonicalMapping {
            if ch == "\n" || ch == "\r\n" || ch == "\r" { tap(KeyCode.returnKey, flags: []); continue }
            if ch == "\t" { tap(KeyCode.tab, flags: []); continue }
            if let (code, flags) = layout.lookup(ch) {
                tap(code, flags: flags)
            } else {
                typeUnicode(String(ch))
            }
        }
    }

    private func typeUnicode(_ s: String) {
        let units = Array(s.utf16)
        for chunk in stride(from: 0, to: units.count, by: 20).map({ Array(units[$0..<min($0 + 20, units.count)]) }) {
            for down in [true, false] {
                guard let e = CGEvent(keyboardEventSource: source, virtualKey: 0, keyDown: down) else { continue }
                e.flags = []
                e.keyboardSetUnicodeString(stringLength: chunk.count, unicodeString: chunk)
                post(e)
            }
        }
    }

    // MARK: Gestures, media, system keys

    func gesture(_ g: GestureShortcut) {
        switch g {
        case .missionControl:
            NSWorkspace.shared.open(URL(fileURLWithPath: "/System/Applications/Mission Control.app"))
        case .appExpose:
            tap(KeyCode.down, flags: .maskControl)
        case .spaceLeft:
            tap(KeyCode.left, flags: .maskControl)
        case .spaceRight:
            tap(KeyCode.right, flags: .maskControl)
        case .showDesktop:
            tap(KeyCode.f11, flags: [])
        case .zoomIn:
            tap(KeyCode.equal, flags: .maskCommand)
        case .zoomOut:
            tap(KeyCode.minus, flags: .maskCommand)
        }
    }

    enum SystemKey: Int32 {
        case soundUp = 0, soundDown = 1, brightnessUp = 2, brightnessDown = 3, mute = 7
        case play = 16, next = 17, previous = 18
    }

    /// Media and brightness keys go through the HID tap, where the system's media key handler listens.
    func systemKey(_ key: SystemKey) {
        for down in [true, false] {
            let flags = NSEvent.ModifierFlags(rawValue: down ? 0xA00 : 0xB00)
            let data1 = Int((key.rawValue << 16) | ((down ? 0xA : 0xB) << 8))
            guard let ev = NSEvent.otherEvent(with: .systemDefined, location: .zero, modifierFlags: flags,
                                              timestamp: 0, windowNumber: 0, context: nil, subtype: 8,
                                              data1: data1, data2: -1),
                  let cg = ev.cgEvent else { continue }
            lastHIDPost.withLock { $0 = ProcessInfo.processInfo.systemUptime }
            cg.post(tap: .cghidEventTap)
        }
    }

    /// Locks the screen with the system shortcut ⌃⌘Q.
    func lockScreen() { tap(KeyCode.q, flags: [.maskControl, .maskCommand]) }

    // MARK: Helpers

    private func post(_ e: CGEvent) {
        lastPost.withLock { $0 = ProcessInfo.processInfo.systemUptime }
        e.post(tap: .cgSessionEventTap)
    }

    /// The real pointer position when nothing of ours is in flight, else our tracked one.
    private func currentPosition() -> CGPoint {
        let real = CGEvent(source: nil)?.location ?? position
        if hypot(real.x - position.x, real.y - position.y) > 2, buttonsDown.isEmpty { position = real }
        return position
    }

    static func desktopBounds() -> CGRect {
        var count: UInt32 = 0
        CGGetActiveDisplayList(0, nil, &count)
        var ids = [CGDirectDisplayID](repeating: 0, count: Int(count))
        CGGetActiveDisplayList(count, &ids, &count)
        return ids.map { CGDisplayBounds($0) }.reduce(CGRect.null) { $0.union($1) }
    }

    static func naturalScrolling() -> Bool {
        let v = UserDefaults(suiteName: ".GlobalPreferences")?.object(forKey: "com.apple.swipescrolldirection") as? Bool
        return v ?? true
    }

    static func phaseValue(_ p: ScrollPhase) -> Int64 {
        switch p {
        case .none: 0
        case .began: 1
        case .changed: 4
        case .ended: 8
        case .cancelled: 16
        case .mayBegin: 128
        }
    }

    static func flags(for m: ModifierKeys) -> CGEventFlags {
        var f: CGEventFlags = []
        if m.contains(.shift) { f.insert(.maskShift) }
        if m.contains(.control) { f.insert(.maskControl) }
        if m.contains(.option) { f.insert(.maskAlternate) }
        if m.contains(.command) { f.insert(.maskCommand) }
        if m.contains(.function) { f.insert(.maskSecondaryFn) }
        if m.contains(.capsLock) { f.insert(.maskAlphaShift) }
        return f
    }

    /// Arrow and function keys carry these flags on a real keyboard; some shortcuts only match with them.
    static func extraFlags(for code: UInt16) -> CGEventFlags {
        let arrows: Set<UInt16> = [KeyCode.left, KeyCode.right, KeyCode.up, KeyCode.down]
        if arrows.contains(code) { return [.maskNumericPad, .maskSecondaryFn] }
        if KeyCode.functionKeys.contains(code) || [KeyCode.home, KeyCode.end, KeyCode.pageUp, KeyCode.pageDown, KeyCode.forwardDelete].contains(code) {
            return [.maskSecondaryFn]
        }
        return []
    }
}
