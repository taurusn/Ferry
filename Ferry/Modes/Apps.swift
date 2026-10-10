import SwiftUI
import FerryKit

/// Running apps, launch anything, pinned apps (PRD 6.7).
struct AppsView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.palette) private var palette
    @State private var running: [RunningApp] = []
    @State private var installed: [InstalledApp] = []
    @State private var query = ""
    @State private var pinned: [String] = UserDefaults.standard.stringArray(forKey: "pinnedApps") ?? []
    @State private var confirmForceQuit: RunningApp?
    @State private var link = ""

    private var c: MacConnection? { model.connection }

    var body: some View {
        List {
            Section {
                HStack(spacing: 10) {
                    Icon(name: "magnifyingglass", size: 16).foregroundStyle(palette.quiet)
                    TextField("Open an app", text: $query).font(Tok.sans(16)).foregroundStyle(palette.head)
                        .textInputAutocapitalization(.never).autocorrectionDisabled()
                }
                .listRowBackground(Color.clear)
                if !query.isEmpty {
                    ForEach(installed.filter { $0.name.localizedCaseInsensitiveContains(query) }.prefix(12)) { app in
                        Button { c?.perform(.launchApp(bundleID: app.bundleID)); query = ""; refreshSoon() } label: {
                            AppRow(bundleID: app.bundleID, name: app.name, detail: "Open")
                        }
                        .buttonStyle(.plain).listRowBackground(Color.clear)
                    }
                }
            }
            if query.isEmpty {
                Section {
                    ForEach(running) { app in
                        Button { c?.perform(.activateApp(bundleID: app.bundleID)); refreshSoon() } label: {
                            AppRow(bundleID: app.bundleID, name: app.name,
                                   detail: app.isHidden ? "Hidden" : app.windowCount == 0 ? "No windows" : app.windowCount == 1 ? "1 window" : "\(app.windowCount) windows",
                                   pill: app.isFrontmost ? "In front" : nil)
                        }
                        .buttonStyle(.plain)
                        .listRowBackground(Color.clear)
                        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                            Button("Quit") { c?.perform(.quitApp(bundleID: app.bundleID)); refreshSoon() }.tint(Tok.ink)
                            Button("Hide") { c?.perform(.hideApp(bundleID: app.bundleID)); refreshSoon() }.tint(Tok.sage)
                        }
                        .contextMenu {
                            Button(pinned.contains(app.bundleID) ? "Unpin" : "Pin") { togglePin(app.bundleID) }
                            Button("Force quit", role: .destructive) { confirmForceQuit = app }
                        }
                    }
                } header: { Eyebrow(text: "Open now") }
                if !pinned.isEmpty {
                    Section {
                        LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 4), spacing: 14) {
                            ForEach(pinned, id: \.self) { id in
                                Button { c?.perform(.launchApp(bundleID: id)); refreshSoon() } label: {
                                    VStack(spacing: 6) {
                                        AppIcon(bundleID: id).frame(width: 52, height: 52)
                                        Text(name(for: id)).font(Tok.sans(12)).foregroundStyle(palette.text).lineLimit(1)
                                    }
                                }
                                .buttonStyle(.plain)
                                .contextMenu { Button("Unpin") { togglePin(id) } }
                            }
                        }
                        .listRowBackground(Color.clear)
                    } header: { Eyebrow(text: "Pinned") }
                }
                Section {
                    HStack(spacing: 10) {
                        TextField("Paste a link", text: $link).font(Tok.sans(15)).textInputAutocapitalization(.never).autocorrectionDisabled()
                            .keyboardType(.URL)
                        Button("Open on Mac") { c?.perform(.openURL(link)); link = "" }
                            .font(Tok.sans(14, medium: true)).foregroundStyle(palette.head).disabled(link.isEmpty)
                    }
                    .listRowBackground(Color.clear)
                    HStack(spacing: 8) {
                        gestureButton("Mission Control", .missionControl)
                        gestureButton("App Exposé", .appExpose)
                        gestureButton("Desktop", .showDesktop)
                    }
                    .listRowBackground(Color.clear)
                } header: { Eyebrow(text: "Windows and links") }
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .task(id: c?.state) { await poll() }
        .confirmationDialog("Force quit \(confirmForceQuit?.name ?? "")?", isPresented: Binding(get: { confirmForceQuit != nil }, set: { if !$0 { confirmForceQuit = nil } }), titleVisibility: .visible) {
            Button("Force quit", role: .destructive) {
                if let a = confirmForceQuit { c?.perform(.forceQuitApp(bundleID: a.bundleID)); refreshSoon() }
            }
        } message: { Text("Unsaved changes in it will be lost.") }
    }

    private func gestureButton(_ title: String, _ g: GestureShortcut) -> some View {
        Button { c?.send(.gesture(g)) } label: {
            Text(title).font(Tok.sans(12.5, medium: true)).foregroundStyle(palette.head).frame(maxWidth: .infinity).frame(height: 40).glass()
        }
        .buttonStyle(.plain)
    }

    private func name(for id: String) -> String {
        running.first { $0.bundleID == id }?.name ?? installed.first { $0.bundleID == id }?.name ?? id.components(separatedBy: ".").last ?? id
    }

    private func togglePin(_ id: String) {
        if let i = pinned.firstIndex(of: id) { pinned.remove(at: i) } else { pinned.append(id) }
        UserDefaults.standard.set(pinned, forKey: "pinnedApps")
    }

    private func refreshSoon() {
        Task { try? await Task.sleep(for: .milliseconds(500)); await refresh() }
    }

    private func poll() async {
        if installed.isEmpty, let c, case .installedApps(let list)? = try? await c.run(.listInstalledApps) { installed = list }
        while !Task.isCancelled {
            await refresh()
            try? await Task.sleep(for: .seconds(3))
        }
    }

    private func refresh() async {
        guard let c, case .runningApps(let list)? = try? await c.run(.listRunningApps) else { return }
        running = list
    }
}

struct AppRow: View {
    var bundleID: String
    var name: String
    var detail: String
    var pill: String?
    @Environment(\.palette) private var palette

    var body: some View {
        HStack(spacing: 12) {
            AppIcon(bundleID: bundleID).frame(width: 36, height: 36)
            VStack(alignment: .leading, spacing: 2) {
                Text(name).font(Tok.sans(15, medium: true)).foregroundStyle(palette.head)
                Text(detail).font(Tok.sans(12.5)).foregroundStyle(palette.quiet)
            }
            Spacer()
            if let pill {
                Text(pill.uppercased()).font(Tok.sans(10, medium: true, fixed: true)).tracking(1.2).foregroundStyle(palette.head)
                    .padding(.horizontal, 7).padding(.vertical, 4)
                    .overlay(RoundedRectangle(cornerRadius: Tok.corner).stroke(palette.line))
            }
        }
        .padding(.vertical, 4)
        .contentShape(Rectangle())
    }
}

/// App icons fetched from the Mac once and kept for the session.
struct AppIcon: View {
    let bundleID: String
    @State private var image: UIImage?
    @Environment(AppModel.self) private var model
    @Environment(\.palette) private var palette

    @MainActor static var cache: [String: UIImage] = [:]

    var body: some View {
        Group {
            if let image {
                Image(uiImage: image).resizable().scaledToFit()
            } else {
                RoundedRectangle(cornerRadius: 9).fill(palette.isNight ? Tok.ink : Tok.tint1)
            }
        }
        .task(id: bundleID) {
            if let cached = AppIcon.cache[bundleID] { image = cached; return }
            guard let c = model.connection, case .icon(let png)? = try? await c.run(.appIcon(bundleID: bundleID, size: 64)),
                  let img = UIImage(data: png) else { return }
            AppIcon.cache[bundleID] = img
            image = img
        }
        .accessibilityHidden(true)
    }
}
