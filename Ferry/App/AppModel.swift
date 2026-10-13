import SwiftUI
import Network
import FerryKit

enum Mode: String, CaseIterable, Identifiable, Codable {
    case pad, screen, media, apps, layouts
    var id: String { rawValue }

    var label: String {
        switch self {
        case .pad: String(localized: "Pad")
        case .screen: String(localized: "Screen")
        case .media: String(localized: "Media")
        case .apps: String(localized: "Apps")
        case .layouts: String(localized: "Layouts")
        }
    }

    var icon: String {
        switch self {
        case .pad: "rectangle.and.hand.point.up.left"
        case .screen: "display"
        case .media: "music.note"
        case .apps: "square.grid.2x2"
        case .layouts: "gamecontroller"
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
    var mode: Mode = .pad
    var keyboardOpen = false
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

    /// A session reached the Mac at this address: try it first next time (PRD CONN-17).
    func noteSuccess(address: String, hostID: String) {
        guard let i = macs.firstIndex(where: { $0.hostID == hostID }) else { return }
        let updated = RouteBook.recordSuccess(macs[i].routeBook, address: address, now: Date())
        guard updated != macs[i].routes else { return }
        macs[i].setRoutes(updated)
        store.save(macs)
    }

    func mac(_ hostID: String) -> PairedMac? { macs.first { $0.hostID == hostID } }

    var hasMac: Bool { connection != nil }

    // MARK: Pairing

    func open(url: URL) {
        if url.isFileURL, url.pathExtension.lowercased() == "ferrylayout" {
            LayoutLibrary.shared.importFile(at: url)
            mode = .layouts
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
        UserDefaults.standard.set(mac.hostID, forKey: "currentMac")
        let c = MacConnection(mac: mac)
        connection = c
        c.connect()
    }

    func forget(_ mac: PairedMac) {
        macs.removeAll { $0.hostID == mac.hostID }
        store.save(macs)
        if connection?.mac.hostID == mac.hostID {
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
