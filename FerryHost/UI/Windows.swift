import AppKit
import SwiftUI

/// Owns Ferry Host's windows. AppKit windows (not SwiftUI scenes) so an accessory app can raise them any time.
@MainActor
final class WindowManager {
    private var pair: NSWindow?
    private var allow: NSWindow?
    private var settings: NSWindow?
    private var firstRun: NSWindow?
    private var pill: PillPanel?

    private func window<V: View>(_ title: String, _ view: V, size: NSSize, hiddenFromCapture: Bool = false) -> NSWindow {
        let w = NSWindow(contentRect: NSRect(origin: .zero, size: size), styleMask: [.titled, .closable, .fullSizeContentView],
                         backing: .buffered, defer: false)
        w.title = title
        w.titlebarAppearsTransparent = true
        w.titleVisibility = .hidden
        w.isReleasedWhenClosed = false
        w.backgroundColor = NSColor(Tok.paper)
        w.contentView = NSHostingView(rootView: view.environment(HostController.shared))
        w.center()
        if hiddenFromCapture { w.sharingType = .none }
        return w
    }

    private func present(_ w: NSWindow) {
        // A lane's Debug host opens nothing on the owner's screen (HostLane); test hooks answer what it asks.
        if HostLane.on { HostLog.write("lane: window \"\(w.title)\" not shown"); return }
        NSApp.activate(ignoringOtherApps: true)
        w.makeKeyAndOrderFront(nil)
        w.orderFrontRegardless()
    }

    func showPair() {
        if pair == nil { pair = window("Pair a phone", PairView(), size: NSSize(width: 640, height: 340), hiddenFromCapture: true) }
        present(pair!)
    }
    func closePair() { pair?.close() }

    func showAllow() {
        if allow == nil { allow = window("Allow", AllowView(), size: NSSize(width: 640, height: 540), hiddenFromCapture: true) }
        allow?.level = .floating
        present(allow!)
    }
    func closeAllow() { allow?.close(); allow = nil }

    func showSettings() {
        if settings == nil { settings = window("Ferry Host Settings", SettingsView(), size: NSSize(width: 680, height: 560)) }
        present(settings!)
    }

    func showFirstRun() {
        if firstRun == nil { firstRun = window("Set up Ferry Host", FirstRunView(), size: NSSize(width: 640, height: 560)) }
        present(firstRun!)
    }
    func closeFirstRun() { firstRun?.close() }

    // MARK: Control pill (PRD HOST-3)

    func showPill(for session: String?) {
        if HostLane.on { return }
        if pill == nil { pill = PillPanel() }
        pill?.show(for: session)
    }
    func hidePill() { pill?.hide() }
    func pillActivity() { pill?.activity() }
}

/// Floats over every Space and full-screen app while a phone is connected.
final class PillPanel: NSPanel {
    private let model = PillModel()
    private var collapseWork: DispatchWorkItem?
    /// The session the pill was last shown for; a different one unfolds it.
    private var shownFor: String?

    init() {
        super.init(contentRect: NSRect(x: 0, y: 0, width: 460, height: 44), styleMask: [.borderless, .nonactivatingPanel],
                   backing: .buffered, defer: false)
        isFloatingPanel = true
        level = .statusBar
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        hidesOnDeactivate = false
        isMovableByWindowBackground = false
        let model = model
        contentView = NSHostingView(rootView: PillView(model: model, fold: { [weak self] in self?.fold() },
                                                       unfold: { [weak self] in self?.unfold() })
            .environment(HostController.shared))
    }

    override var canBecomeKey: Bool { false }

    func show(for session: String?) {
        position()
        orderFrontRegardless()
        // A phone that newly takes control always shows the full pill, even if the last one was folded.
        if session != shownFor {
            shownFor = session
            model.folded = false
        }
        activity()
    }

    func hide() {
        orderOut(nil)
        collapseWork?.cancel()
        shownFor = nil
        model.folded = false
    }

    /// A click on the pill folds it to the mark, and it stays folded through input and Screen until the mark is
    /// clicked. It never disappears while a phone is connected (PRD HOST-3).
    func fold() {
        collapseWork?.cancel()
        model.folded = true
        model.expanded = false
    }

    /// A click on the mark opens the pill again, exactly as it was, and normal behaviour resumes.
    func unfold() {
        model.folded = false
        activity()
    }

    func activity() {
        guard !model.folded else { return }
        model.expanded = true
        collapseWork?.cancel()
        let w = DispatchWorkItem { [weak self] in
            MainActor.assumeIsolated {
                guard let self else { return }
                if HostController.shared.activity?.screen == true { return }
                self.model.expanded = false
            }
        }
        collapseWork = w
        DispatchQueue.main.asyncAfter(deadline: .now() + 3, execute: w)
    }

    private func position() {
        guard let screen = NSScreen.main ?? NSScreen.screens.first else { return }
        let f = screen.frame
        let menuBar = f.maxY - screen.visibleFrame.maxY
        setFrameOrigin(NSPoint(x: f.midX - frame.width / 2, y: f.maxY - max(menuBar, 0) - frame.height - 6))
    }
}

@MainActor @Observable
final class PillModel {
    var expanded = true
    var folded = false
}
