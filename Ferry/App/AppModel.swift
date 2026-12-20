import SwiftUI
import Network
import FerryKit

enum Mode: String, CaseIterable, Identifiable, Codable {
    case pad, screen, media, apps, layouts, code
    var id: String { rawValue }

    /// Every mode in the owner's order: the first five the Mac serves sit on the bar beside Keys, the rest in More
    /// (PRD-code section 7, figure 05). The default puts Code in Layouts' place once the Mac serves Claude Code, and
    /// Layouts moves to More (section 14, call 2); a layout linked to a Mac app still opens by itself (LAY-18).
    static let defaultOrder: [Mode] = [.pad, .screen, .code, .media, .apps, .layouts]

    /// A saved order made whole: unknown or repeated modes dropped, missing ones added where the default has them.
    static func complete(_ saved: [Mode]?) -> [Mode] {
        var order: [Mode] = []
        for m in saved ?? defaultOrder where !order.contains(m) { order.append(m) }
        for m in defaultOrder where !order.contains(m) {
            let i = defaultOrder.firstIndex(of: m) ?? order.count
            order.insert(m, at: min(i, order.count))
        }
        return order
    }

    static func bar(code: Bool, order: [Mode]? = nil) -> [Mode] {
        Array(complete(order).filter { code || $0 != .code }.prefix(5))
    }

    static func more(code: Bool, order: [Mode]? = nil) -> [Mode] {
        let bar = bar(code: code, order: order)
        return complete(order).filter { (code || $0 != .code) && !bar.contains($0) }
    }

    var label: String {
        switch self {
        case .pad: String(localized: "Pad")
        case .screen: String(localized: "Screen")
        case .media: String(localized: "Media")
        case .apps: String(localized: "Apps")
        case .layouts: String(localized: "Layouts")
        case .code: String(localized: "Code")
        }
    }

    var icon: String {
        switch self {
        case .pad: "rectangle.and.hand.point.up.left"
        case .screen: "display"
        case .media: "music.note"
        case .apps: "square.grid.2x2"
        case .layouts: "gamecontroller"
        case .code: "chevron.right.square"
        }
    }
}

/// Settings that shape input (PRD 6.14).
struct InputSettings: Codable, Equatable {
    var pointerSpeed: Double = 1.0
    var scrollSpeed: Double = 1.0
    var tapToClick = true
    var dragLock = false
    var haptics = true
    var gestureShortcuts = true
    /// Relative pointer for games: raw deltas, cursor recentred at the edges (PRD PAD-9).
    var relativePointer = false
    var clickButtons = true
    var followFocus: FollowFocus = .automatic
    /// Apps where Follow focus never opens the keyboard.
    var followFocusOffApps: [String] = []
    /// Apps that need the paste path because they ignore Unicode key events (PRD KEY-2).
    var pasteApps: [String] = []
    var autocorrect = true
    var appearance: Appearance = .system
    /// The owner's order of the modes; nil is the default (Mode.defaultOrder).
    var modeOrder: [Mode]?

    enum FollowFocus: String, Codable, CaseIterable { case automatic, ask, off }

    init() {}

    /// Settings saved by an older build may lack newer keys; each missing key keeps its default.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = InputSettings()
        pointerSpeed = try c.decodeIfPresent(Double.self, forKey: .pointerSpeed) ?? d.pointerSpeed
        scrollSpeed = try c.decodeIfPresent(Double.self, forKey: .scrollSpeed) ?? d.scrollSpeed
        tapToClick = try c.decodeIfPresent(Bool.self, forKey: .tapToClick) ?? d.tapToClick
        dragLock = try c.decodeIfPresent(Bool.self, forKey: .dragLock) ?? d.dragLock
        haptics = try c.decodeIfPresent(Bool.self, forKey: .haptics) ?? d.haptics
        gestureShortcuts = try c.decodeIfPresent(Bool.self, forKey: .gestureShortcuts) ?? d.gestureShortcuts
        relativePointer = try c.decodeIfPresent(Bool.self, forKey: .relativePointer) ?? d.relativePointer
        clickButtons = try c.decodeIfPresent(Bool.self, forKey: .clickButtons) ?? d.clickButtons
        followFocus = try c.decodeIfPresent(FollowFocus.self, forKey: .followFocus) ?? d.followFocus
        followFocusOffApps = try c.decodeIfPresent([String].self, forKey: .followFocusOffApps) ?? d.followFocusOffApps
        pasteApps = try c.decodeIfPresent([String].self, forKey: .pasteApps) ?? d.pasteApps
        autocorrect = try c.decodeIfPresent(Bool.self, forKey: .autocorrect) ?? d.autocorrect
        appearance = try c.decodeIfPresent(Appearance.self, forKey: .appearance) ?? d.appearance
        modeOrder = try? c.decodeIfPresent([Mode].self, forKey: .modeOrder)
    }

    static func load() -> InputSettings {
        guard let d = UserDefaults.standard.data(forKey: "inputSettings"), let s = try? JSONDecoder().decode(InputSettings.self, from: d) else { return InputSettings() }
        return s
    }

    func save() {
        if let d = try? JSONEncoder().encode(self) { UserDefaults.standard.set(d, forKey: "inputSettings") }
    }
}

@MainActor @Observable
final class AppModel {
    static let shared = AppModel()

    let identity = PhoneIdentity.loadOrCreate()
    let discovery = Discovery()
    private let store = MacStore()

    private(set) var macs: [PairedMac] = []
    var connection: MacConnection?
    var pairing: PairingFlow?
    var screen: ScreenSession?
    let files = FileSender()
    /// Ferry Code: the Mac's Claude Code sessions and what they ask (PRD-code).
    let code = CodeModel()
    var mode: Mode = .pad
    var keyboardOpen = false
    /// What Ferry's keyboard has typed into the Mac since the last Return, Tab or reset, shown above the Mac keys so
    /// typing at the Mac is never blind (Hatim, 2026-11-10: "I can't see the text I'm writing").
    var typedEcho = ""
    var showMore = false
    var showMacs = false
    var notice: String?
    var settings = InputSettings.load() {
        didSet {
            settings.save()
            if settings.pasteApps != oldValue.pasteApps { connection?.perform(.setPasteApps(settings.pasteApps)) }
        }
    }
    var onboarding: Onboarding = .welcome
    private var didSendSample = false
    /// The phone's own network: a change is a hint to try the Mac again at once (PRD CONN-16).
    private let pathMonitor = NWPathMonitor()
    private var pathKick: DispatchWorkItem?

    enum Onboarding: Equatable { case welcome, find, scan, address }

    private init() {
        macs = store.load()
        code.closeMacKeyboard = { [weak self] in
            if self?.keyboardOpen == true { self?.keyboardOpen = false }
        }
        #if DEBUG
        // Test runs only: Code screens from a seeded snapshot, with no Mac connection at all.
        if CodeFixture.active {
            if isPreviewing { macs = [] }
            mode = CodeFixture.env["FERRY_CODE_MODE"].flatMap(Mode.init(rawValue:)) ?? .code
            if CodeFixture.env["FERRY_CODE_SETTINGS"] != nil { showMore = true }
            CodeFixture.start(code)
            return
        }
        // Test runs against a real Mac: `FERRY_START_MODE=code` opens on that mode, so a driven run never taps the
        // pad (whose taps click on the Mac) on its way there (lane threads, 2026-11-14).
        if let m = CodeFixture.env["FERRY_START_MODE"].flatMap(Mode.init(rawValue:)) { mode = m }
        #endif
        if let last = UserDefaults.standard.string(forKey: "currentMac"), let mac = macs.first(where: { $0.hostID == last }) ?? macs.first {
            connection = MacConnection(mac: mac)
        } else if let mac = macs.first {
            connection = MacConnection(mac: mac)
        }
        pathMonitor.pathUpdateHandler = { path in
            let summary = "\(path.status) \(ConnectionLog.interfaces(path.availableInterfaces))"
            DispatchQueue.main.async { MainActor.assumeIsolated { AppModel.shared.networkChanged(summary) } }
        }
        pathMonitor.start(queue: DispatchQueue(label: "ferry.path"))
        #if DEBUG
        // Test runs only: one Siri-style command through the one-shot path, its outcome in the connection log.
        if TestOverrides.oneShotOnly {
            Task { @MainActor in
                try? await Task.sleep(for: .seconds(1))
                let t0 = ProcessInfo.processInfo.systemUptime
                do {
                    _ = try await OneShot.run(.systemStatus)
                    ConnectionLog.write(String(format: "oneshot result ok after=%.0fms", (ProcessInfo.processInfo.systemUptime - t0) * 1000))
                } catch {
                    ConnectionLog.write(String(format: "oneshot result failed after=%.0fms %@", (ProcessInfo.processInfo.systemUptime - t0) * 1000, "\(error)"))
                }
            }
        }
        #endif
    }

    /// Debounced: one change often arrives as several updates.
    private func networkChanged(_ summary: String) {
        ConnectionLog.write("network \(summary)")
        pathKick?.cancel()
        let work = DispatchWorkItem { MainActor.assumeIsolated { AppModel.shared.connection?.kick(reason: "network") } }
        pathKick = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2, execute: work)
    }

    /// The Mac reported its addresses (welcome or event): merge them into its saved routes (PRD CONN-17).
    func noteHostAddresses(_ list: [HostAddress], port: UInt16? = nil, hostID: String) {
        guard let i = macs.firstIndex(where: { $0.hostID == hostID }) else { return }
        let merged = RouteBook.merge(macs[i].routeBook, host: list, now: Date())
        let newPort = port ?? macs[i].port
        guard merged != macs[i].routes || newPort != macs[i].port else { return }
        macs[i].setRoutes(merged)
        macs[i].port = newPort
        store.save(macs)
    }

    /// The Mac's relay route as it says now (CONN-28); nil forgets it.
    func noteRelay(_ route: RelayRoute?, hostID: String) {
        guard let i = macs.firstIndex(where: { $0.hostID == hostID }), macs[i].relay != route else { return }
        macs[i].relay = route
        store.save(macs)
        ConnectionLog.write("relay route \(route.map { "\($0.host):\($0.port)" } ?? "forgotten")")
    }

    /// A session reached the Mac at this address: try it first next time (PRD CONN-17).
    func noteSuccess(address: String, hostID: String) {
        guard let i = macs.firstIndex(where: { $0.hostID == hostID }) else { return }
        let updated = RouteBook.recordSuccess(macs[i].routeBook, address: address, now: Date())
        guard updated != macs[i].routes else { return }
        macs[i].setRoutes(updated)
        store.save(macs)
    }

    func mac(_ hostID: String) -> PairedMac? { macs.first { $0.hostID == hostID } }

    var hasMac: Bool {
        #if DEBUG
        if CodeFixture.active { return true }
        #endif
        return connection != nil
    }

    /// The connected Mac serves Ferry Code, so Code is on the bar.
    var codeAvailable: Bool {
        #if DEBUG
        if CodeFixture.active { return true }
        #endif
        return connection?.supportsCode == true
    }

    /// What this phone may do with Claude Code, as the Mac granted it (CODE-SET-5).
    var codeGrant: Permissions {
        #if DEBUG
        if CodeFixture.active { return CodeFixture.grant }
        #endif
        return connection?.permissions ?? []
    }

    var barModes: [Mode] { Mode.bar(code: codeAvailable, order: settings.modeOrder) }
    /// Modes the bar has no room for: they open from More (PRD-code figure 05).
    var moreModes: [Mode] { Mode.more(code: codeAvailable, order: settings.modeOrder) }

    /// Reorders the bar: `from` and `to` are positions on the bar as shown.
    func moveBar(from source: IndexSet, to destination: Int) {
        var bar = barModes
        bar.move(fromOffsets: source, toOffset: destination)
        // The bar's modes take the same places in the whole order, so a mode the Mac does not serve now (Code) keeps
        // its own place for when it does.
        var order = Mode.complete(settings.modeOrder)
        let places = order.indices.filter { bar.contains(order[$0]) }
        for (place, m) in zip(places, bar) { order[place] = m }
        settings.modeOrder = order
    }

    /// Pins a mode from More to the bar in place of one the owner chose, which moves to More.
    func pin(_ mode: Mode, replacing out: Mode) {
        var order = Mode.complete(settings.modeOrder)
        guard let a = order.firstIndex(of: mode), let b = order.firstIndex(of: out) else { return }
        order.swapAt(a, b)
        settings.modeOrder = order
        if self.mode == out { self.mode = mode }
    }

    // MARK: Pairing

    func open(url: URL) {
        if url.isFileURL, url.pathExtension.lowercased() == "ferrylayout" {
            LayoutLibrary.shared.importFile(at: url)
            mode = .layouts
            return
        }
        // The Live Activity and the island open Code (lane push, CODE-ISL-1).
        if url.scheme == "ferry", url.host == "code" {
            mode = .code
            return
        }
        guard let invite = try? PairingInvite(url: url) else {
            notice = "That is not a Ferry pairing code."
            return
        }
        startPairing(invite)
    }

    func startPairing(_ invite: PairingInvite) {
        pairing?.cancel()
        let flow = PairingFlow(invite: invite)
        pairing = flow
        flow.start()
    }

    func paired(_ mac: PairedMac) {
        macs.removeAll { $0.hostID == mac.hostID }
        macs.append(mac)
        store.save(macs)
        select(mac)
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) {
            MainActor.assumeIsolated { AppModel.shared.pairing = nil }
        }
    }

    func select(_ mac: PairedMac) {
        connection?.disconnect()
        code.reset()
        UserDefaults.standard.set(mac.hostID, forKey: "currentMac")
        let c = MacConnection(mac: mac)
        connection = c
        c.connect()
    }

    func forget(_ mac: PairedMac) {
        macs.removeAll { $0.hostID == mac.hostID }
        store.save(macs)
        if connection?.mac.hostID == mac.hostID {
            code.reset()
            connection?.disconnect()
            connection = macs.first.map { MacConnection(mac: $0) }
            connection?.connect()
        }
    }

    func macConnected(_ c: MacConnection, welcome: Welcome) {
        if !settings.pasteApps.isEmpty { c.perform(.setPasteApps(settings.pasteApps)) }
        files.sessionStarted()
        #if DEBUG
        // Test runs only: send a small generated file once, to check the bulk channel end to end.
        if ProcessInfo.processInfo.arguments.contains("-FerryTestSendSample"), !didSendSample {
            didSendSample = true
            let body = Data((0..<300_000).map { UInt8($0 % 251) })
            files.add(name: "Ferry test \(Int(Date().timeIntervalSince1970)).bin", source: .data(body), size: UInt64(body.count))
        }
        #endif
        // Keep the Mac's name and permissions fresh.
        if let i = macs.firstIndex(where: { $0.hostID == c.mac.hostID }) {
            macs[i].name = welcome.hostName
            macs[i].permissions = welcome.permissions
            store.save(macs)
        }
    }

    // MARK: App lifecycle (PRD CONN-3, CONN-4)

    func scenePhase(_ phase: ScenePhase) {
        ConnectionLog.write("phase \(phase)")
        switch phase {
        case .active:
            discovery.start()
            connection?.connect()
        case .background:
            screen?.stop()
            connection?.releaseAll()
            connection?.disconnect(reason: "background")
            keyboardOpen = false
        case .inactive:
            connection?.releaseAll()
        @unknown default:
            break
        }
    }
}
