import AppKit
import WebKit

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    static let commandName = Notification.Name("com.hatim.ferry.probe.command")
    static let requestedTopLeft = CGPoint(x: 40, y: 60)   // CG coordinates, top-left of the window frame
    static let requestedSize = CGSize(width: 1200, height: 780)   // window frame, title bar included

    private let log = ProbeLog.shared
    private var window: ProbeWindow!
    private let textArea = TextArea()
    private let webArea = WebArea()
    private let clicksArea = ClicksArea()
    private let scrollView = ProbeScrollView()
    private let keysView = KeysView()
    private let gameView = GameView()
    private let game = GameMonitor()
    private var boxes: [AreaBox] = []
    private let status = NSTextField(labelWithString: "")
    private var keyTracker = KeyTracker()
    private var keyMonitor: Any?
    private var signalSource: DispatchSourceSignal?
    private var statusTimer: Timer?

    private var runID: String?
    private var isReady = false
    private var pendingLayout: String?
    private var layoutGeneration = 0
    private var quitReason = "terminate"
    private var terminating = false   // "quit" is the last line; nothing is logged after it

    // MARK: launch

    func applicationDidFinishLaunching(_ notification: Notification) {
        runID = Self.argument("--run-id")
        log.write("app", "launch", fields: [
            ("run_id", .str(runID)),
            ("pid", .int(Int(ProcessInfo.processInfo.processIdentifier))),
            ("bundle_id", .str(Bundle.main.bundleIdentifier)),
            ("os", .string(ProcessInfo.processInfo.operatingSystemVersionString)),
            ("log", .string(log.path)),
        ])
        logScreens("launch")
        buildMenu()
        buildWindow()
        observe()
        installKeyMonitor()
        installSignalHandler()
        game.start()

        webArea.onRects = { [weak self] _ in self?.rectsArrived() }
        window.makeKeyAndOrderFront(nil)
        NSApp.activate()
        _ = window.makeFirstResponder(textArea.textView)

        statusTimer = Timer.scheduledTimer(withTimeInterval: 0.25, repeats: true) { _ in
            MainActor.assumeIsolated { self.refreshStatus() }
        }
        requestLayout("launch", timeout: .seconds(6))
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        quitReason = "window_closed"
        return true
    }

    func applicationWillTerminate(_ notification: Notification) {
        log.write("app", "quit", ["reason": .string(quitReason)])
        terminating = true
    }

    private static func argument(_ name: String) -> String? {
        let args = CommandLine.arguments
        guard let i = args.firstIndex(of: name), i + 1 < args.count else { return nil }
        return args[i + 1]
    }

    // MARK: window and layout

    private func buildMenu() {
        let main = NSMenu()
        let appItem = NSMenuItem()
        let appMenu = NSMenu()
        appMenu.addItem(withTitle: "Quit Ferry Probe", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        appItem.submenu = appMenu
        main.addItem(appItem)

        let editItem = NSMenuItem()
        let edit = NSMenu(title: "Edit")
        edit.addItem(withTitle: "Undo", action: Selector(("undo:")), keyEquivalent: "z")
        let redo = edit.addItem(withTitle: "Redo", action: Selector(("redo:")), keyEquivalent: "z")
        redo.keyEquivalentModifierMask = [.command, .shift]
        edit.addItem(.separator())
        edit.addItem(withTitle: "Cut", action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        edit.addItem(withTitle: "Copy", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        edit.addItem(withTitle: "Paste", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        edit.addItem(withTitle: "Select All", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
        editItem.submenu = edit
        main.addItem(editItem)
        NSApp.mainMenu = main
    }

    private var requestedFrameAppKit: NSRect {
        NSRect(x: Self.requestedTopLeft.x,
               y: Geo.mainHeight - Self.requestedTopLeft.y - Self.requestedSize.height,
               width: Self.requestedSize.width, height: Self.requestedSize.height)
    }

    private func buildWindow() {
        let frame = requestedFrameAppKit
        let w = ProbeWindow(contentRect: frame, styleMask: [.titled, .closable, .miniaturizable],
                            backing: .buffered, defer: false)
        w.title = "Ferry Probe"
        w.isRestorable = false
        w.tabbingMode = .disallowed
        w.isMovable = false
        w.isReleasedWhenClosed = false
        w.collectionBehavior = [.fullScreenNone]
        w.setFrame(frame, display: false)
        let root = FlippedView(frame: NSRect(origin: .zero, size: w.contentLayoutRect.size))
        w.contentView = root
        w.onFirstResponderChange = { [weak self] r in self?.firstResponderChanged(r) }
        window = w

        let specs: [(Int, String, String, String)] = [
            (1, "text", "Text", "NSTextView: keys, insertText, marked text, full text"),
            (2, "web", "Web", "WKWebView: DOM keys, input, composition, wheel, pointer"),
            (3, "clicks", "Clicks", "4 x 3 targets, 120 x 60 pt"),
            (4, "scroll", "Scroll", "every scrollWheel with phases and offset"),
            (5, "keys", "Keys", "hold time and auto-repeat"),
            (6, "game", "Game mouse", "GCMouse deltas and buttons"),
        ]
        boxes = specs.map { AreaBox(number: $0.0, area: $0.1, title: $0.2, hint: $0.3) }
        boxes.forEach { root.addSubview($0) }
        boxes[0].addSubview(textArea.scrollView)
        boxes[1].addSubview(webArea.webView)
        boxes[2].addSubview(clicksArea)
        scrollView.setUp()
        boxes[3].addSubview(scrollView)
        boxes[4].addSubview(keysView)
        boxes[5].addSubview(gameView)
        keysView.setAccessibilityIdentifier("probe.keys")
        gameView.setAccessibilityIdentifier("probe.game")
        status.font = .monospacedSystemFont(ofSize: 10.5, weight: .regular)
        status.textColor = .secondaryLabelColor
        status.lineBreakMode = .byTruncatingMiddle
        root.addSubview(status)
        layoutAreas(in: root.bounds)
    }

    /// Fixed layout inside the content view (1200 wide, 780 minus the title bar tall).
    private func layoutAreas(in b: NSRect) {
        let m: CGFloat = 12
        let statusH: CGFloat = 16
        let colW = (b.width - 3 * m) / 2
        let row1H: CGFloat = 330
        let row2Y = m + row1H + m
        let row2H = b.height - row2Y - m - statusH - 6
        boxes[0].frame = NSRect(x: m, y: m, width: colW, height: row1H)
        boxes[1].frame = NSRect(x: 2 * m + colW, y: m, width: colW, height: row1H)
        let clicksW: CGFloat = 540
        let scrollW: CGFloat = 300
        boxes[2].frame = NSRect(x: m, y: row2Y, width: clicksW, height: row2H)
        boxes[3].frame = NSRect(x: 2 * m + clicksW, y: row2Y, width: scrollW, height: row2H)
        let rightX = 3 * m + clicksW + scrollW
        let rightW = b.width - rightX - m
        let halfH = (row2H - m) / 2
        boxes[4].frame = NSRect(x: rightX, y: row2Y, width: rightW, height: halfH)
        boxes[5].frame = NSRect(x: rightX, y: row2Y + halfH + m, width: rightW, height: row2H - halfH - m)
        status.frame = NSRect(x: m + 4, y: row2Y + row2H + 5, width: b.width - 2 * m - 8, height: statusH)

        textArea.scrollView.frame = boxes[0].contentRect
        webArea.webView.frame = boxes[1].contentRect
        let c = boxes[2].contentRect
        let g = ClicksArea.gridSize
        clicksArea.frame = NSRect(x: c.minX + floor((c.width - g.width) / 2), y: c.minY + 6, width: g.width, height: g.height)
        scrollView.frame = boxes[3].contentRect
        keysView.frame = boxes[4].contentRect
        gameView.frame = boxes[5].contentRect
        boxes.forEach { $0.needsLayout = true }
    }

    /// Layout events need the web page's element rectangles, which arrive asynchronously.
    private func requestLayout(_ reason: String, timeout: Duration = .seconds(2)) {
        pendingLayout = reason
        layoutGeneration += 1
        let gen = layoutGeneration
        webArea.requestRects()
        Task { @MainActor in
            try? await Task.sleep(for: timeout)
            if self.layoutGeneration == gen, let r = self.pendingLayout {
                self.emitLayout(r, webRectsFresh: false)
            }
        }
    }

    private func rectsArrived() {
        if let r = pendingLayout { emitLayout(r, webRectsFresh: true) }
    }

    private func emitLayout(_ reason: String, webRectsFresh: Bool) {
        pendingLayout = nil
        window.contentView?.layoutSubtreeIfNeeded()
        window.displayIfNeeded()

        let frameAK = window.frame
        let frameCG = Geo.toCG(frameAK)
        let contentAK = window.convertToScreen(window.contentLayoutRect)
        let tolerance: CGFloat = 0.5
        let matches = abs(frameCG.minX - Self.requestedTopLeft.x) < tolerance
            && abs(frameCG.minY - Self.requestedTopLeft.y) < tolerance
            && abs(frameCG.width - Self.requestedSize.width) < tolerance
            && abs(frameCG.height - Self.requestedSize.height) < tolerance
        log.write("app", "layout", fields: [
            ("reason", .string(reason)),
            ("what", "window"),
            ("frame_cg", .rect(frameCG)),
            ("frame_appkit", .rect(frameAK)),
            ("content_cg", .rect(Geo.toCG(contentAK))),
            ("content_appkit", .rect(contentAK)),
            ("titlebar_height", .num(frameAK.height - contentAK.height)),
            ("requested_frame_cg", .rect(CGRect(origin: Self.requestedTopLeft, size: Self.requestedSize))),
            ("matches_request", .bool(matches)),
            ("main_display_cg", .rect(CGDisplayBounds(CGMainDisplayID()))),
            ("scale", .num(window.backingScaleFactor)),
            ("window_number", .int(window.windowNumber)),
        ])

        func area(_ name: String, _ box: AreaBox, _ view: NSView, _ extra: [(String, JSONValue)] = []) {
            var f: [(String, JSONValue)] = [("reason", .string(reason))]
            f += Geo.frameFields(view)
            let boxAK = Geo.screenRect(of: box)
            f.append(("box_cg", .rect(Geo.toCG(boxAK))))
            f.append(("box_appkit", .rect(boxAK)))
            log.write(name, "layout", fields: f + extra)
        }

        area("text", boxes[0], textArea.scrollView)

        let webCG = Geo.toCG(Geo.screenRect(of: webArea.webView))
        var elements: [(String, JSONValue)] = []
        for (id, r) in webArea.lastRects?.elements ?? [] {
            let cg = CGRect(x: webCG.minX + r.minX, y: webCG.minY + r.minY, width: r.width, height: r.height)
            let ak = CGRect(x: cg.minX, y: Geo.mainHeight - cg.maxY, width: cg.width, height: cg.height)
            elements.append((id, [
                "frame_cg": .rect(cg), "frame_appkit": .rect(ak),
                "center_cg": .point(CGPoint(x: cg.midX, y: cg.midY)), "css": .rect(r),
            ]))
        }
        area("web", boxes[1], webArea.webView, [
            ("elements", .object(elements)),
            ("elements_fresh", .bool(webRectsFresh)),
            ("page_loaded", .bool(webArea.loaded)),
            ("page", .object(webArea.lastRects?.page ?? [])),
        ])

        let targets: [JSONValue] = clicksArea.targets.map { t in
            .object([("id", .string(t.id)), ("row", .int(t.row)), ("col", .int(t.col))] + Geo.frameFields(t))
        }
        area("clicks", boxes[2], clicksArea, [("targets", .array(targets))])
        area("scroll", boxes[3], scrollView, [
            ("content_size", .size(ProbeScrollView.contentSize)),
            ("visible_size", .size(scrollView.contentView.bounds.size)),
            ("offset", .point(scrollView.offset)),
        ])
        area("keys", boxes[4], keysView)
        area("game", boxes[5], gameView, [("mice", .int(game.count))])

        if !isReady {
            isReady = true
            activateAtLaunch(thenReady: matches)
        }
    }

    /// `open` from a background process does not activate the app under cooperative
    /// activation, so Probe asks LaunchServices once, like a normal launch would.
    private func activateAtLaunch(thenReady matches: Bool) {
        if NSApp.isActive || CommandLine.arguments.contains("--no-activate") {
            writeReady(matches: matches)
            return
        }
        let config = NSWorkspace.OpenConfiguration()
        config.activates = true
        NSWorkspace.shared.openApplication(at: Bundle.main.bundleURL, configuration: config) { _, error in
            let message = error?.localizedDescription
            Task { @MainActor in
                for _ in 0..<20 where !NSApp.isActive {
                    try? await Task.sleep(for: .milliseconds(50))
                }
                self.window.makeKeyAndOrderFront(nil)
                self.log.write("app", "launch_activate", [
                    "active": .bool(NSApp.isActive), "error": .str(message), "frontmost": .str(self.frontmostBundleID),
                ])
                self.writeReady(matches: matches)
            }
        }
    }

    private func writeReady(matches: Bool) {
        game.rescan("ready")
        log.write("app", "ready", fields: [
            ("run_id", .str(runID)),
            ("pid", .int(Int(ProcessInfo.processInfo.processIdentifier))),
            ("log", .string(log.path)),
            ("active", .bool(NSApp.isActive)),
            ("key_window", .bool(window.isKeyWindow)),
            ("first_responder", .string(areaFor(window.firstResponder))),
            ("window_matches_request", .bool(matches)),
        ])
    }

    private func logScreens(_ reason: String) {
        let screens: [JSONValue] = NSScreen.screens.map { s in
            [
                "name": .string(s.localizedName),
                "frame_appkit": .rect(s.frame),
                "frame_cg": .rect(Geo.toCG(s.frame)),
                "scale": .num(s.backingScaleFactor),
            ]
        }
        log.write("app", "screens", [
            "reason": .string(reason),
            "main_display_cg": .rect(CGDisplayBounds(CGMainDisplayID())),
            "screens": .array(screens),
        ])
    }

    // MARK: focus, activation, observers

    private func areaFor(_ r: NSResponder?) -> String {
        guard let r else { return "none" }
        if r === textArea.textView { return "text" }
        if r === keysView { return "keys" }
        if r === window { return "window" }
        if let v = r as? NSView {
            if v === webArea.webView || v.isDescendant(of: webArea.webView) { return "web" }
            if v === clicksArea || v.isDescendant(of: clicksArea) { return "clicks" }
            if v.isDescendant(of: scrollView) { return "scroll" }
            if v.isDescendant(of: textArea.scrollView) { return "text" }
        }
        return "other"
    }

    private func firstResponderChanged(_ r: NSResponder?) {
        if terminating { return }
        log.write("app", "first_responder", [
            "focus": .string(areaFor(r)),
            "class": .str(r.map { String(describing: type(of: $0)) }),
            "key_window": .bool(window?.isKeyWindow ?? false),
        ])
    }

    private func observe() {
        let nc = NotificationCenter.default
        nc.addObserver(self, selector: #selector(didBecomeActive(_:)), name: NSApplication.didBecomeActiveNotification, object: nil)
        nc.addObserver(self, selector: #selector(didResignActive(_:)), name: NSApplication.didResignActiveNotification, object: nil)
        nc.addObserver(self, selector: #selector(screensChanged(_:)), name: NSApplication.didChangeScreenParametersNotification, object: nil)
        nc.addObserver(self, selector: #selector(windowKey(_:)), name: NSWindow.didBecomeKeyNotification, object: window)
        nc.addObserver(self, selector: #selector(windowKey(_:)), name: NSWindow.didResignKeyNotification, object: window)
        nc.addObserver(self, selector: #selector(windowMoved(_:)), name: NSWindow.didMoveNotification, object: window)
        NSWorkspace.shared.notificationCenter.addObserver(
            self, selector: #selector(otherAppActivated(_:)), name: NSWorkspace.didActivateApplicationNotification, object: nil)
        DistributedNotificationCenter.default().addObserver(
            self, selector: #selector(onCommand(_:)), name: Self.commandName, object: nil, suspensionBehavior: .deliverImmediately)
    }

    private var frontmostBundleID: String? { NSWorkspace.shared.frontmostApplication?.bundleIdentifier }

    @objc private func didBecomeActive(_ n: Notification) {
        if terminating { return }
        log.write("app", "activate", ["frontmost": .str(frontmostBundleID), "key_window": .bool(window.isKeyWindow)])
    }

    @objc private func didResignActive(_ n: Notification) {
        if terminating { return }
        log.write("app", "deactivate", ["frontmost": .str(frontmostBundleID)])
    }

    @objc private func otherAppActivated(_ n: Notification) {
        if terminating { return }
        guard let app = n.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication,
              app.processIdentifier != ProcessInfo.processInfo.processIdentifier else { return }
        log.write("app", "other_app_active", [
            "bundle_id": .str(app.bundleIdentifier), "name": .str(app.localizedName), "pid": .int(Int(app.processIdentifier)),
        ])
    }

    @objc private func windowKey(_ n: Notification) {
        if terminating { return }
        log.write("app", "key_window", ["key": .bool(window.isKeyWindow), "first_responder": .string(areaFor(window.firstResponder))])
    }

    @objc private func windowMoved(_ n: Notification) {
        if terminating { return }
        log.write("app", "window_moved", ["frame_cg": .rect(Geo.toCG(window.frame))])
        if isReady { requestLayout("window_moved") }
    }

    @objc private func screensChanged(_ n: Notification) {
        if terminating { return }
        logScreens("changed")
        if isReady { requestLayout("screens") }
    }

    // MARK: keys

    private func installKeyMonitor() {
        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: [.keyDown, .keyUp, .flagsChanged]) { [weak self] e in
            guard let self else { return e }
            return self.handleKey(e)
        }
    }

    /// Every key event the app receives, attributed to the area that has keyboard focus.
    /// Events for the Keys area are swallowed; all others continue to AppKit unchanged.
    private func handleKey(_ e: NSEvent) -> NSEvent? {
        let responder = e.window === window ? window.firstResponder : nil
        let area = e.window === window ? areaFor(responder) : "app"
        var type: String
        switch e.type {
        case .keyDown: type = "keyDown"
        case .keyUp: type = "keyUp"
        case .flagsChanged: type = "flagsChanged"
        default: return e
        }
        if area == "web" { type = "native_" + type }
        let hold = keyTracker.update(e)
        let logArea = ["text", "web", "keys", "clicks"].contains(area) ? area : "app"
        var f = Ev.keyFields(e) + hold
        if logArea == "app" { f.append(("responder", .string(area))) }
        log.write(logArea, type, fields: f)
        if area == "keys" {
            keysView.reflect(line: Self.keyLine(e, hold), held: keyTracker.heldNames)
            return nil
        }
        return e
    }

    private static func keyLine(_ e: NSEvent, _ hold: [(String, JSONValue)]) -> String {
        func value(_ k: String) -> JSONValue? { hold.first { $0.0 == k }?.1 }
        // characters must not be read on flagsChanged events (AppKit raises).
        var name = e.type == .flagsChanged ? "key\(e.keyCode)" : KeyTracker.displayName(e)
        var verb = e.type == .keyDown ? "down" : "up"
        if e.type == .flagsChanged {
            if case .string(let s)? = value("key") { name = s }
            if case .bool(let p)? = value("pressed") { verb = p ? "down" : "up" } else { verb = "flags" }
        }
        var line = "\(verb) \(name)"
        if e.type == .keyDown && e.isARepeat { line += " (repeat)" }
        if case .double(let s)? = value("held_s") { line += String(format: "  held %.3f s", s) }
        if case .int(let n)? = value("repeats"), n > 0 { line += "  \(n) repeats" }
        return line
    }

    // MARK: commands

    private func installSignalHandler() {
        signal(SIGTERM, SIG_IGN)
        let src = DispatchSource.makeSignalSource(signal: SIGTERM, queue: .main)
        src.setEventHandler {
            MainActor.assumeIsolated { self.quit("SIGTERM") }
        }
        src.resume()
        signalSource = src
    }

    private func quit(_ reason: String) {
        quitReason = reason
        NSApp.terminate(nil)
    }

    @objc private func onCommand(_ n: Notification) {
        let raw = (n.userInfo?["command"] as? String) ?? (n.object as? String) ?? ""
        let id = n.userInfo?["id"] as? String
        handle(raw.trimmingCharacters(in: .whitespacesAndNewlines), id: id)
    }

    private func ack(_ cmd: String, _ id: String?, ok: Bool, _ extra: [(String, JSONValue)] = []) {
        log.write("app", "command", fields: [
            ("command", .string(cmd)), ("id", .str(id)), ("ok", .bool(ok)),
            ("first_responder", .string(areaFor(window.firstResponder))),
            ("key_window", .bool(window.isKeyWindow)), ("active", .bool(NSApp.isActive)),
        ] + extra)
    }

    private func handle(_ cmd: String, id: String?) {
        switch cmd {
        case "focus:text":
            ack(cmd, id, ok: window.makeFirstResponder(textArea.textView) && window.firstResponder === textArea.textView)
        case "focus:keys":
            ack(cmd, id, ok: window.makeFirstResponder(keysView) && window.firstResponder === keysView)
        case "focus:clicks":
            ack(cmd, id, ok: window.makeFirstResponder(clicksArea) && window.firstResponder === clicksArea)
        case "focus:web-input", "focus:web-textarea", "focus:web-editable":
            let element = String(cmd.dropFirst("focus:web-".count))
            let nativeOK = window.makeFirstResponder(webArea.webView)
            webArea.focus(element) { [weak self] domOK in
                self?.ack(cmd, id, ok: nativeOK && domOK, [("element", .string(element)), ("dom_focused", .bool(domOK))])
            }
        case "clear":
            ack(cmd, id, ok: true)
            clear(id)
        case "activate":
            activate(cmd, id)
        case "layout":
            ack(cmd, id, ok: true)
            requestLayout("command")
        case "ping":
            ack(cmd, id, ok: true, [("ready", .bool(isReady)), ("run_id", .str(runID))])
        case "quit":
            ack(cmd, id, ok: true)
            quit("command")
        default:
            ack(cmd, id, ok: false, [("error", "unknown command")])
        }
    }

    private func clear(_ id: String?) {
        textArea.textView.clear()
        scrollView.resetOffset()
        clicksArea.resetDisplay()
        keysView.resetDisplay()
        webArea.clear { [weak self] in
            guard let self else { return }
            self.log.truncate()
            self.log.write("app", "cleared", ["id": .str(id), "run_id": .str(self.runID)])
            self.emitLayout("cleared", webRectsFresh: false)
        }
    }

    /// macOS 14+ activation is cooperative, so NSApp.activate() can be refused while
    /// another app is frontmost. If it is, ask LaunchServices, the path `open -a` uses.
    private func activate(_ cmd: String, _ id: String?) {
        let wasActive = NSApp.isActive
        NSApp.unhide(nil)
        if window.isMiniaturized { window.deminiaturize(nil) }
        NSApp.activate()
        window.makeKeyAndOrderFront(nil)
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(300))
            if NSApp.isActive {
                self.ack(cmd, id, ok: true, [("was_active", .bool(wasActive)), ("method", "NSApp.activate"),
                                              ("frontmost", .str(self.frontmostBundleID))])
                return
            }
            let config = NSWorkspace.OpenConfiguration()
            config.activates = true
            NSWorkspace.shared.openApplication(at: Bundle.main.bundleURL, configuration: config) { _, error in
                let message = error?.localizedDescription
                Task { @MainActor in
                    try? await Task.sleep(for: .milliseconds(300))
                    self.window.makeKeyAndOrderFront(nil)
                    self.ack(cmd, id, ok: NSApp.isActive, [
                        ("was_active", .bool(wasActive)), ("method", "LaunchServices"),
                        ("error", .str(message)), ("frontmost", .str(self.frontmostBundleID)),
                    ])
                }
            }
        }
    }

    // MARK: status

    private func refreshStatus() {
        let s = log.stats
        let fr = areaFor(window.firstResponder)
        status.stringValue = "\(log.path)   lines \(s.lines)   last \(s.last)   focus \(fr)   \(NSApp.isActive ? "active" : "inactive")"
        gameView.update(count: game.count, names: game.names, summary: game.acc.summary)
    }
}
