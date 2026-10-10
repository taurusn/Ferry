import SwiftUI
import UniformTypeIdentifiers
import FerryKit

extension UTType {
    /// `.ferrylayout`: JSON underneath (LAY-12).
    static let ferryLayout = UTType(filenameExtension: FerryLayout.fileExtension, conformingTo: .json) ?? .json
}

/// The phone's layouts: JSON files in Documents/Layouts, one per layout (PRD section 9), the starters among
/// them, and the watcher that opens a linked layout when its app comes to the front on the Mac (LAY-18).
@MainActor @Observable
final class LayoutLibrary {
    static let shared = LayoutLibrary()

    private(set) var layouts: [FerryLayout] = []
    /// Open linked layouts whenever their app comes to the front, not only while Layouts is open. On by default.
    var autoOpen: Bool = UserDefaults.standard.object(forKey: "layoutsAutoOpen") as? Bool ?? true {
        didSet { UserDefaults.standard.set(autoOpen, forKey: "layoutsAutoOpen") }
    }
    /// Names of Mac apps by bundle ID, learned from the Mac, for "Opens with".
    private(set) var appNames: [String: String] = [:]

    @ObservationIgnored private var created: [UUID: Date] = [:]
    @ObservationIgnored private var lastFrontApp: String?
    @ObservationIgnored private var watching = false

    static let knownApps: [String: String] = [
        "com.apple.iWork.Keynote": "Keynote", "com.microsoft.Powerpoint": "PowerPoint",
        "com.apple.QuickTimePlayerX": "QuickTime Player", "org.videolan.vlc": "VLC", "com.colliderli.iina": "IINA",
        "com.apple.Safari": "Safari", "com.google.Chrome": "Chrome", "com.apple.Music": "Music", "com.spotify.client": "Spotify",
    ]

    private init() {
        if let d = UserDefaults.standard.dictionary(forKey: "layoutAppNames") as? [String: String] { appNames = d }
        load()
    }

    var directory: URL {
        URL.documentsDirectory.appending(path: "Layouts", directoryHint: .isDirectory)
    }

    private func url(for id: UUID) -> URL {
        directory.appending(path: "\(id.uuidString).\(Layout.fileExtension)")
    }

    // MARK: Files

    func load() {
        let fm = FileManager.default
        try? fm.createDirectory(at: directory, withIntermediateDirectories: true)
        if !UserDefaults.standard.bool(forKey: "layoutsSeeded") {
            for l in FerryLayout.starters { write(l) }
            UserDefaults.standard.set(true, forKey: "layoutsSeeded")
        }
        let files = (try? fm.contentsOfDirectory(at: directory, includingPropertiesForKeys: [.creationDateKey])) ?? []
        var list: [FerryLayout] = []
        for f in files where f.pathExtension == FerryLayout.fileExtension {
            guard let data = try? Data(contentsOf: f), let l = try? FerryLayout.decode(data) else { continue }
            list.append(l)
            created[l.id] = (try? f.resourceValues(forKeys: [.creationDateKey]).creationDate) ?? .distantPast
        }
        layouts = sorted(list)
    }

    /// Starters first in their own order, then yours in the order you made them.
    private func sorted(_ list: [FerryLayout]) -> [FerryLayout] {
        let starterOrder = FerryLayout.starters.map(\.id)
        return list.sorted { a, b in
            let ia = starterOrder.firstIndex(of: a.id), ib = starterOrder.firstIndex(of: b.id)
            switch (ia, ib) {
            case let (x?, y?): return x < y
            case (_?, nil): return true
            case (nil, _?): return false
            case (nil, nil): return (created[a.id] ?? .distantPast, a.name) < (created[b.id] ?? .distantPast, b.name)
            }
        }
    }

    @discardableResult
    private func write(_ l: FerryLayout) -> Bool {
        do {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            try l.fileData().write(to: url(for: l.id), options: .atomic)
            return true
        } catch {
            AppModel.shared.notice = "Ferry could not save \(l.name)."
            return false
        }
    }

    func save(_ layout: FerryLayout) {
        let l = layout.clamped()
        guard write(l) else { return }
        if created[l.id] == nil { created[l.id] = Date() }
        if let i = layouts.firstIndex(where: { $0.id == l.id }) { layouts[i] = l } else { layouts = sorted(layouts + [l]) }
    }

    func delete(_ id: UUID) {
        try? FileManager.default.removeItem(at: url(for: id))
        layouts.removeAll { $0.id == id }
    }

    @discardableResult
    func duplicate(_ l: FerryLayout) -> FerryLayout {
        let copy = l.duplicated()
        save(copy)
        return copy
    }

    func layout(_ id: UUID) -> FerryLayout? { layouts.first { $0.id == id } }

    var missingStarters: [FerryLayout] { FerryLayout.starters.filter { s in !layouts.contains { $0.id == s.id } } }

    func restoreStarters() {
        for s in missingStarters { save(s) }
    }

    /// Reads a `.ferrylayout` from Files or another app. A layout whose ID is already here arrives as a new one.
    @discardableResult
    func importFile(at url: URL) -> FerryLayout? {
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        do {
            var l = try FerryLayout.decode(try Self.readLayoutFile(url))
            if layouts.contains(where: { $0.id == l.id }) { l.id = UUID() }
            save(l)
            AppModel.shared.notice = "Added \(l.name)."
            return l
        } catch let e as LayoutFileError {
            AppModel.shared.notice = e.message
        } catch {
            AppModel.shared.notice = "Ferry could not read that file."
        }
        return nil
    }

    /// Reads at most one byte past the layout size limit, whatever size the file provider reports.
    private static func readLayoutFile(_ url: URL) throws -> Data {
        var result: Result<Data, Error> = .failure(LayoutFileError.notALayout)
        var coordinationError: NSError?
        NSFileCoordinator().coordinate(readingItemAt: url, options: [], error: &coordinationError) { readURL in
            result = Result {
                let h = try FileHandle(forReadingFrom: readURL)
                defer { try? h.close() }
                let data = try h.read(upToCount: FerryLayout.maxFileBytes + 1) ?? Data()
                guard data.count <= FerryLayout.maxFileBytes else { throw LayoutFileError.tooLarge }
                return data
            }
        }
        if let coordinationError { throw coordinationError }
        return try result.get()
    }

    // MARK: App names

    func appName(_ bundleID: String) -> String {
        appNames[bundleID] ?? Self.knownApps[bundleID] ?? bundleID.components(separatedBy: ".").last ?? bundleID
    }

    func learn(_ apps: [(String, String)]) {
        var changed = false
        for (id, name) in apps where appNames[id] != name {
            appNames[id] = name
            changed = true
        }
        if changed { UserDefaults.standard.set(appNames, forKey: "layoutAppNames") }
    }

    // MARK: Play and edit

    func play(_ l: FerryLayout) {
        LayoutStage.show(.play(l.id), orientation: l.orientation) {
            LayoutPlayView(layout: l).id(l.id)
        }
    }

    func edit(_ l: FerryLayout) {
        LayoutStage.show(.edit(l.id), orientation: l.orientation) {
            LayoutEditorView(layout: l)
        }
    }

    // MARK: Linked apps (LAY-18)

    /// Starts watching the Mac's front app. Safe to call more than once.
    func startWatching() {
        guard !watching else { return }
        watching = true
        lastFrontApp = AppModel.shared.connection?.frontApp?.bundleID
        observe()
    }

    private func observe() {
        withObservationTracking {
            _ = AppModel.shared.connection?.frontApp?.bundleID
        } onChange: {
            Task { @MainActor in
                LayoutLibrary.shared.frontAppChanged()
                LayoutLibrary.shared.observe()
            }
        }
    }

    private func frontAppChanged() {
        guard let front = AppModel.shared.connection?.frontApp else { lastFrontApp = nil; return }
        guard front.bundleID != lastFrontApp else { return }
        lastFrontApp = front.bundleID
        learn([(front.bundleID, front.name)])
        guard autoOpen || AppModel.shared.mode == .layouts, AppModel.shared.hasMac else { return }
        // Never pull the editor out from under someone.
        if case .edit? = LayoutStage.kind { return }
        guard let match = linked(to: front.bundleID) else { return }
        if case .play(let playing)? = LayoutStage.kind, playing == match.id { return }
        if AppModel.shared.mode != .layouts { AppModel.shared.mode = .layouts }
        play(match)
    }

    /// The layout linked to an app: your own layouts before the starters.
    func linked(to bundleID: String) -> FerryLayout? {
        let candidates = layouts.filter { $0.linkedApps.contains(bundleID) }
        return candidates.first { !FerryLayout.isStarter($0.id) } ?? candidates.first
    }
}

/// A layout as a file to share (LAY-12).
struct LayoutFile: Transferable {
    let layout: FerryLayout

    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(exportedContentType: .ferryLayout) { file in
            let dir = FileManager.default.temporaryDirectory.appending(path: "Share/\(UUID().uuidString)", directoryHint: .isDirectory)
            try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            let url = dir.appending(path: file.layout.fileName)
            try file.layout.fileData().write(to: url, options: .atomic)
            return SentTransferredFile(url)
        }
    }
}
