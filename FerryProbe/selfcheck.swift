// selfcheck: a short, guarded injection into Ferry Probe's own window, then a read of the log.
//
//   swift FerryProbe/selfcheck.swift          (Probe must be running: FerryProbe/run.sh)
//
// Refuses to post anything unless: the process may post events, nobody has touched the Mac
// for over 60 s (HID idle counter), Probe is frontmost, and at every target point the
// frontmost normal window belongs to Probe. Then, at the session tap, it posts a click on r2c1,
// a double click on r2c3, a short scroll in the Scroll area and types "ok مرحبا" into the Text
// area with keyboardSetUnicodeString, puts the pointer back, and reports what Probe logged.
// Every posted event carries eventSourceUserData = 0x46455259 ("FERY") so the log can tell
// them apart from hardware. Injection stays well under 5 s and aborts if it runs past 4 s.
import AppKit
import CoreGraphics
import QuartzCore

let probeID = "com.hatim.ferry.probe"
let tag: Int64 = 0x4645_5259
let text = "ok مرحبا"
let commandName = Notification.Name("com.hatim.ferry.probe.command")

let script = URL(fileURLWithPath: #filePath, relativeTo: URL(fileURLWithPath: FileManager.default.currentDirectoryPath))
let logURL = script.deletingLastPathComponent().deletingLastPathComponent()
    .appendingPathComponent("build/logs/probe.jsonl").standardizedFileURL

func fail(_ message: String, code: Int32 = 1) -> Never {
    fputs("selfcheck: \(message)\n", stderr)
    exit(code)
}

func idleSeconds() -> Double {
    CGEventSource.secondsSinceLastEventType(.hidSystemState, eventType: CGEventType(rawValue: ~0)!)
}

func readLog() -> [[String: Any]] {
    guard let s = try? String(contentsOf: logURL, encoding: .utf8) else { return [] }
    return s.split(separator: "\n").compactMap { try? JSONSerialization.jsonObject(with: Data($0.utf8)) as? [String: Any] }
}

/// Posts a Probe command and waits for its acknowledgement line.
@discardableResult
func command(_ cmd: String, timeout: Double = 4) -> [String: Any] {
    let id = UUID().uuidString
    DistributedNotificationCenter.default().postNotificationName(
        commandName, object: cmd, userInfo: ["command": cmd, "id": id], deliverImmediately: true)
    let deadline = Date().addingTimeInterval(timeout)
    while Date() < deadline {
        for o in readLog() where (o["id"] as? String) == id {
            let type = o["type"] as? String
            if type == "cleared" || (type == "command" && cmd != "clear") { return o }
        }
        RunLoop.current.run(until: Date().addingTimeInterval(0.05))
    }
    fail("no acknowledgement for \(cmd)")
}

func point(_ v: Any?) -> CGPoint? {
    guard let d = v as? [String: Any], let x = d["x"] as? Double, let y = d["y"] as? Double else { return nil }
    return CGPoint(x: x, y: y)
}

func rect(_ v: Any?) -> CGRect? {
    guard let d = v as? [String: Any], let x = d["x"] as? Double, let y = d["y"] as? Double,
          let w = d["w"] as? Double, let h = d["h"] as? Double else { return nil }
    return CGRect(x: x, y: y, width: w, height: h)
}

/// The frontmost layer-0 window under `p`, and any higher-layer windows of other apps over it.
func windowsAt(_ p: CGPoint) -> (owner: pid_t?, overlays: [String]) {
    let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] ?? []
    var overlays: [String] = []
    for w in list {
        guard let b = w[kCGWindowBounds as String] as? [String: Any],
              let x = b["X"] as? Double, let y = b["Y"] as? Double,
              let width = b["Width"] as? Double, let height = b["Height"] as? Double,
              CGRect(x: x, y: y, width: width, height: height).contains(p) else { continue }
        let layer = w[kCGWindowLayer as String] as? Int ?? 0
        let owner = w[kCGWindowOwnerName as String] as? String ?? "?"
        let pid = w[kCGWindowOwnerPID as String] as? pid_t ?? 0
        let alpha = w[kCGWindowAlpha as String] as? Double ?? 1
        if layer == 0 { return (pid, overlays) }
        // The Dock's full-screen layer and the cursor are always there and take no clicks.
        let fullScreen = width >= 1000 && height >= 700
        if alpha > 0, layer > 0, !(owner == "Dock" && fullScreen), owner != "Window Server" {
            overlays.append("\(owner) layer \(layer)")
        }
    }
    return (nil, overlays)
}

// MARK: guards

guard CGPreflightPostEventAccess() else { fail("this process may not post events (Accessibility)") }
guard let probe = NSRunningApplication.runningApplications(withBundleIdentifier: probeID).first else {
    fail("Ferry Probe is not running; start it with FerryProbe/run.sh")
}
let idleBefore = idleSeconds()
guard idleBefore > 60 else { fail(String(format: "the Mac is in use (HID idle %.1f s, need > 60 s); nothing posted", idleBefore), code: 4) }

command("clear")
let activated = command("activate")
let focused = command("focus:text")
guard (activated["ok"] as? Bool) == true, (focused["ok"] as? Bool) == true else { fail("could not activate Probe or focus the Text area") }

let layout = readLog().filter { ($0["type"] as? String) == "layout" }
func layoutOf(_ area: String) -> [String: Any]? { layout.last { ($0["area"] as? String) == area } }
guard let clicks = layoutOf("clicks"), let targets = clicks["targets"] as? [[String: Any]],
      let scrollLayout = layoutOf("scroll"), let scrollCenter = point(scrollLayout["center_cg"]),
      let window = layoutOf("app"), let windowFrame = rect(window["frame_cg"]) else { fail("layout events missing from the log") }
func center(_ id: String) -> CGPoint {
    guard let t = targets.first(where: { ($0["id"] as? String) == id }), let c = point(t["center_cg"]) else { fail("no target \(id)") }
    return c
}
let single = center("r2c1")
let double = center("r2c3")
let points = [single, double, scrollCenter]

guard NSWorkspace.shared.frontmostApplication?.bundleIdentifier == probeID else {
    fail("Ferry Probe is not frontmost (\(NSWorkspace.shared.frontmostApplication?.bundleIdentifier ?? "none")); nothing posted")
}
for p in points {
    guard windowFrame.contains(p) else { fail("\(p) is outside Probe's window") }
    let w = windowsAt(p)
    guard w.owner == probe.processIdentifier else { fail("another window is over Probe at \(p); nothing posted") }
    guard w.overlays.isEmpty else { fail("overlay over Probe at \(p): \(w.overlays); nothing posted") }
}
let idleNow = idleSeconds()
guard idleNow > 60 else { fail(String(format: "the Mac was touched while preparing (HID idle %.1f s); nothing posted", idleNow), code: 4) }

// MARK: injection

let source = CGEventSource(stateID: .hidSystemState)
let saved = CGEvent(source: nil)?.location ?? CGPoint(x: 960, y: 540)
let t0 = CACurrentMediaTime()

func check() { if CACurrentMediaTime() - t0 > 4 { CGWarpMouseCursorPosition(saved); fail("injection ran past 4 s; stopped") } }
func pause(_ ms: Double) { usleep(useconds_t(ms * 1000)) }
func post(_ e: CGEvent?) {
    guard let e else { return }
    e.setIntegerValueField(.eventSourceUserData, value: tag)
    e.post(tap: .cgSessionEventTap)
    check()
}
func mouse(_ type: CGEventType, _ p: CGPoint, clicks: Int64 = 1) {
    let e = CGEvent(mouseEventSource: source, mouseType: type, mouseCursorPosition: p, mouseButton: .left)
    if type != .mouseMoved { e?.setIntegerValueField(.mouseEventClickState, value: clicks) }
    post(e)
}
func scroll(_ dy: Int32, phase: Int64?, units: CGScrollEventUnit = .pixel) {
    let e = CGEvent(scrollWheelEvent2Source: source, units: units, wheelCount: 1, wheel1: dy, wheel2: 0, wheel3: 0)
    if let phase {
        e?.setIntegerValueField(.scrollWheelEventIsContinuous, value: 1)
        e?.setIntegerValueField(.scrollWheelEventScrollPhase, value: phase)
    }
    post(e)
}
func typeUnit(_ unit: UniChar) {
    var u = unit
    for down in [true, false] {
        let e = CGEvent(keyboardEventSource: source, virtualKey: 0, keyDown: down)
        e?.keyboardSetUnicodeString(stringLength: 1, unicodeString: &u)
        post(e)
        pause(15)
    }
}

// Single click on r2c1.
mouse(.mouseMoved, single); pause(40)
mouse(.leftMouseDown, single); pause(50)
mouse(.leftMouseUp, single); pause(150)
// Double click on r2c3.
mouse(.mouseMoved, double); pause(40)
mouse(.leftMouseDown, double, clicks: 1); pause(50)
mouse(.leftMouseUp, double, clicks: 1); pause(70)
mouse(.leftMouseDown, double, clicks: 2); pause(50)
mouse(.leftMouseUp, double, clicks: 2); pause(150)
// Short scroll: a continuous gesture with CG phases began(1), changed(2) x3, ended(4), then one line notch.
mouse(.mouseMoved, scrollCenter); pause(40)
scroll(-6, phase: 1); pause(16)
for _ in 0..<3 { scroll(-12, phase: 2); pause(16) }
scroll(0, phase: 4); pause(120)
scroll(-1, phase: nil, units: .line); pause(150)
// Type into the Text area (focused by focus:text).
for unit in text.utf16 { typeUnit(unit); pause(15) }
// Pointer back where it was (a warp posts no event).
CGWarpMouseCursorPosition(saved)
_ = CGAssociateMouseAndMouseCursorPosition(1)
let t1 = CACurrentMediaTime()
let idleAfter = idleSeconds()

// MARK: verification

pause(700)   // let offset_settled and the last text events land
let all = readLog()
let window_ = all.filter { ($0["t"] as? Double ?? 0) >= t0 - 0.05 && ($0["t"] as? Double ?? 0) <= t1 + 0.6 }
func src(_ o: [String: Any]) -> [String: Any] { o["src"] as? [String: Any] ?? [:] }
func tagged(_ o: [String: Any]) -> Bool { (src(o)["user_data"] as? Int).map(Int64.init) == tag }
func ofType(_ area: String, _ type: String) -> [[String: Any]] {
    window_.filter { ($0["area"] as? String) == area && ($0["type"] as? String) == type }
}

let clickEvents = window_.filter { ($0["area"] as? String) == "clicks" && ($0["type"] as? String) != "layout" }
let clickSummary = clickEvents.map { "\($0["type"] ?? "?") \($0["target"] ?? "nil") clickCount=\($0["clickCount"] ?? "?") cg_click_state=\($0["cg_click_state"] ?? "?") src=\(src($0))" }
let wheels = ofType("scroll", "scrollWheel")
let wheelSummary = wheels.map {
    "phase=\($0["phase"] ?? "?") momentumPhase=\($0["momentumPhase"] ?? "?") precise=\($0["hasPreciseScrollingDeltas"] ?? "?") scrollingDeltaY=\($0["scrollingDeltaY"] ?? "?") deltaY=\($0["deltaY"] ?? "?") offset_after=\($0["offset_after"] ?? "?") cg=\($0["cg"] ?? "?")"
}
let settled = ofType("scroll", "offset_settled").last?["offset"]
let keyDowns = ofType("text", "keyDown")
let inserts = ofType("text", "insertText").compactMap { $0["string"] as? String }
let finalText = ofType("text", "textChanged").last?["text"] as? String
let game = window_.filter { ($0["area"] as? String) == "game" && ["moved", "button", "scroll"].contains($0["type"] as? String ?? "") }
let foreign = window_.filter { o in o["src"] != nil && !tagged(o) }

print("injection: \(String(format: "%.3f", t1 - t0)) s, HID idle before \(String(format: "%.1f", idleBefore)) s, after \(String(format: "%.1f", idleAfter)) s")
print("pointer restored to \(saved), now \(CGEvent(source: nil)?.location ?? .zero)")
print("clicks (\(clickEvents.count)):"); clickSummary.forEach { print("  " + $0) }
print("scrollWheel (\(wheels.count)):"); wheelSummary.forEach { print("  " + $0) }
print("offset_settled: \(settled ?? "none")")
print("text keyDown characters: \(keyDowns.map { $0["characters"] as? String ?? "?" })  keyCodes: \(Set(keyDowns.compactMap { $0["keyCode"] as? Int }))")
print("text insertText: \(inserts)")
print("text final: \(finalText ?? "none")  intact: \(finalText == text)")
print("scalars sent \(text.unicodeScalars.map { String(format: "U+%04X", $0.value) })")
print("scalars got  \((finalText ?? "").unicodeScalars.map { String(format: "U+%04X", $0.value) })")
print("game events during injection: \(game.count) \(game.prefix(5).map { "\($0["type"] ?? "?")" })")
print("events not from this script during injection: \(foreign.count)")
let pass = clickEvents.contains { ($0["type"] as? String) == "mouseDown" && ($0["target"] as? String) == "r2c1" && ($0["clickCount"] as? Int) == 1 }
    && clickEvents.contains { ($0["type"] as? String) == "mouseDown" && ($0["target"] as? String) == "r2c3" && ($0["clickCount"] as? Int) == 2 }
    && !wheels.isEmpty && finalText == text
print(pass ? "RESULT: pass" : "RESULT: fail")
exit(pass ? 0 : 1)
