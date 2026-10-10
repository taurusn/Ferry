import SwiftUI
import PhotosUI
import UniformTypeIdentifiers
import FerryKit

/// Everything used less often, in a sheet from the top band (PRD 6.8 to 6.10, 6.14).
struct MoreSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.palette) private var palette
    @Environment(\.dismiss) private var dismiss
    @State private var status: SystemStatus?
    @State private var shortcuts: [ShortcutInfo] = []
    @State private var pinned: [String] = UserDefaults.standard.stringArray(forKey: "pinnedShortcuts") ?? []
    @State private var confirm: PowerAction?
    @State private var running: String?
    @State private var output: String?
    @State private var showAllShortcuts = false
    @State private var showSettings = false
    @State private var photos: [PhotosPickerItem] = []
    @State private var importing = false

    private var c: MacConnection? { model.connection }

    var body: some View {
        NavigationStack {
            ZStack {
                WeaveBackground().ignoresSafeArea()
                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        HStack {
                            Eyebrow(text: "\(statusLine)")
                            Spacer()
                            Button("Close") { dismiss() }.font(Tok.sans(14, medium: true)).foregroundStyle(palette.head)
                        }
                        Text(c?.welcome?.hostName ?? c?.mac.name ?? "Mac").font(Tok.serif(34)).foregroundStyle(palette.head).padding(.top, 8)

                        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 3), spacing: 8) {
                            tile("lock", "Lock") { c?.perform(.power(.lock)) }
                            tile("display", "Screen off") { c?.perform(.power(.displayOff)) }
                            tile("moon", "Sleep") { c?.perform(.power(.sleep)) }
                            tile("cup.and.saucer", "Keep awake", on: status?.keepingAwake == true) {
                                Task {
                                    if case .systemStatus(let s)? = try? await c?.run(.keepAwake(!(status?.keepingAwake ?? false))) { status = s }
                                }
                            }
                            tile("arrow.counterclockwise", "Restart") { confirm = .restart }
                            tile("power", "Shut down") { confirm = .shutDown }
                        }
                        .padding(.top, 14)

                        Eyebrow(text: "Shortcuts").padding(.top, 24)
                        VStack(spacing: 0) {
                            ForEach(shortcuts.filter { pinned.contains($0.id) }) { s in shortcutRow(s) }
                            Button { showAllShortcuts = true } label: {
                                RowLabel(icon: "bolt", title: shortcuts.isEmpty ? "Shortcuts on the Mac" : "All \(shortcuts.count) shortcuts", chevron: false)
                            }.buttonStyle(.plain)
                        }
                        if let running { Text("Running \(running)…").font(Tok.sans(13)).foregroundStyle(palette.text).padding(.top, 8) }
                        if let output, !output.isEmpty {
                            Text(output).font(.system(size: 13, design: .monospaced)).foregroundStyle(palette.text)
                                .padding(10).frame(maxWidth: .infinity, alignment: .leading).glass().padding(.top, 8)
                        }

                        Eyebrow(text: "Clipboard").padding(.top, 24)
                        HStack(spacing: 8) {
                            PasteButton(supportedContentTypes: [.url, .plainText, .png, .image]) { providers in
                                Task { await paste(providers) }
                            }
                            .buttonBorderShape(.roundedRectangle(radius: Tok.corner))
                            .tint(palette.accent)
                            .labelStyle(.titleAndIcon)
                            Button {
                                Task { await copyFromMac() }
                            } label: {
                                Label("Copy from Mac", systemImage: "doc.on.clipboard").font(Tok.sans(14, medium: true))
                            }
                            .buttonStyle(LoomButtonStyle(kind: .line, height: 44))
                        }
                        .padding(.top, 10)

                        Eyebrow(text: "Files").padding(.top, 24)
                        HStack(spacing: 8) {
                            PhotosPicker(selection: $photos, maxSelectionCount: 20, matching: .any(of: [.images, .videos])) {
                                Label("Send photos", systemImage: "photo.on.rectangle").font(Tok.sans(14, medium: true))
                                    .frame(maxWidth: .infinity).frame(height: 44)
                                    .foregroundStyle(palette.head)
                                    .overlay(RoundedRectangle(cornerRadius: Tok.corner).stroke(palette.head))
                            }
                            Button { importing = true } label: {
                                Label("Send a file", systemImage: "doc").font(Tok.sans(14, medium: true))
                            }
                            .buttonStyle(LoomButtonStyle(kind: .line, height: 44))
                        }
                        .padding(.top, 10)
                        ForEach(model.files.items) { item in
                            VStack(alignment: .leading, spacing: 4) {
                                HStack {
                                    Text(item.name).font(Tok.sans(13.5, medium: true)).foregroundStyle(palette.head).lineLimit(1)
                                    Spacer()
                                    switch item.state {
                                    case .saved: Text("In Downloads").font(Tok.sans(12.5)).foregroundStyle(palette.quiet)
                                    case .failed: Text("Not sent").font(Tok.sans(12.5)).foregroundStyle(palette.quiet)
                                    default: Text("\(Int(item.fraction * 100))%").font(Tok.sans(12.5)).foregroundStyle(palette.quiet)
                                    }
                                }
                                if case .failed(let why) = item.state { FailNotice(text: "\(why)") }
                                else { ProgressView(value: item.fraction).tint(palette.accent) }
                            }
                            .padding(.top, 10)
                        }
                        Text("Files go to the Downloads folder on the Mac, marked as coming from this phone.")
                            .font(Tok.sans(12.5)).foregroundStyle(palette.text).padding(.top, 8)

                        VStack(spacing: 0) {
                            Button { showSettings = true } label: { RowLabel(icon: "gearshape", title: "Settings", chevron: false) }.buttonStyle(.plain)
                        }
                        .padding(.top, 20)
                    }
                    .padding(.horizontal, 22).padding(.top, 20).padding(.bottom, 30)
                }
            }
            .navigationDestination(isPresented: $showAllShortcuts) { AllShortcuts(shortcuts: shortcuts, pinned: $pinned, run: run) }
            .navigationDestination(isPresented: $showSettings) { SettingsView() }
            .toolbar(.hidden, for: .navigationBar)
        }
        .onChange(of: photos) { _, items in
            guard !items.isEmpty else { return }
            let picked = items
            photos = []
            Task {
                for (i, item) in picked.enumerated() {
                    guard let data = try? await item.loadTransferable(type: Data.self) else { continue }
                    let ext = item.supportedContentTypes.first?.preferredFilenameExtension ?? "jpg"
                    let stamp = Date().formatted(.iso8601.year().month().day().time(includingFractionalSeconds: false)).replacingOccurrences(of: ":", with: ".")
                    model.files.add(name: "Photo \(stamp) \(i + 1).\(ext)", source: .data(data), size: UInt64(data.count))
                }
            }
        }
        .fileImporter(isPresented: $importing, allowedContentTypes: [.item], allowsMultipleSelection: true) { result in
            guard case .success(let urls) = result else { return }
            for url in urls {
                let scoped = url.startAccessingSecurityScopedResource()
                let size = (try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize).map { UInt64($0) } ?? 0
                if scoped { url.stopAccessingSecurityScopedResource() }
                model.files.add(name: url.lastPathComponent, source: .file(url), size: size)
            }
        }
        .confirmationDialog(confirm == .restart ? "Restart the Mac?" : "Shut down the Mac?", isPresented: Binding(get: { confirm != nil }, set: { if !$0 { confirm = nil } }), titleVisibility: .visible) {
            Button(confirm == .restart ? "Restart" : "Shut down", role: .destructive) { if let a = confirm { c?.perform(.power(a)) } }
        } message: { Text("Open documents may ask to be saved on the Mac first.") }
        .task {
            if case .systemStatus(let s)? = try? await c?.run(.systemStatus) { status = s }
            if case .shortcuts(let list)? = try? await c?.run(.listShortcuts) { shortcuts = list }
        }
    }

    private var statusLine: String {
        var parts: [String] = []
        if let s = status { parts.append(s.osVersion) }
        if let b = status?.batteryPercent {
            parts.append(status?.charging == true ? String(localized: "\(b)% charging") : String(localized: "\(b)%"))
        }
        return parts.isEmpty ? "Mac" : parts.joined(separator: " · ")
    }

    private func tile(_ icon: String, _ label: LocalizedStringKey, on: Bool = false, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(alignment: .leading) {
                Icon(name: icon, size: 22)
                Spacer()
                Text(label).font(Tok.sans(13, medium: true))
            }
            .foregroundStyle(on ? palette.onAccent : palette.head)
            .padding(12).frame(maxWidth: .infinity, minHeight: 84, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: Tok.corner).fill(on ? palette.accent : palette.raised))
            .overlay(RoundedRectangle(cornerRadius: Tok.corner).stroke(on ? .clear : palette.line))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    private func shortcutRow(_ s: ShortcutInfo) -> some View {
        Button { run(s) } label: { RowLabel(icon: "bolt.fill", title: "\(s.name)", chevron: false) }.buttonStyle(.plain)
    }

    private func run(_ s: ShortcutInfo) {
        running = s.name
        output = nil
        Task {
            do {
                if case .shortcutOutput(let out) = try await c?.run(.runShortcut(id: s.id, input: nil), timeout: 70) { output = out }
            } catch let f as CommandFailure {
                model.notice = f.message
            } catch {}
            running = nil
        }
    }

    private func paste(_ providers: [NSItemProvider]) async {
        guard let p = providers.first else { return }
        if p.hasItemConformingToTypeIdentifier(UTType.url.identifier), let url = try? await p.loadItem(forTypeIdentifier: UTType.url.identifier) as? URL {
            c?.perform(.pasteToMac(.url(url.absoluteString)))
        } else if p.hasItemConformingToTypeIdentifier(UTType.plainText.identifier),
                  let text = try? await p.loadItem(forTypeIdentifier: UTType.plainText.identifier) as? String {
            c?.perform(.pasteToMac(.text(text)))
        } else if p.hasItemConformingToTypeIdentifier(UTType.image.identifier),
                  let data = try? await p.loadItem(forTypeIdentifier: UTType.png.identifier) as? Data {
            c?.perform(.pasteToMac(.png(data)))
        }
        model.notice = "Sent to the Mac's clipboard."
    }

    private func copyFromMac() async {
        do {
            guard case .clipboard(let item) = try await c?.run(.copyFromMac) else { return }
            switch item {
            case .text(let s)?: UIPasteboard.general.string = s
            case .url(let s)?: UIPasteboard.general.url = URL(string: s)
            case .png(let d)?: UIPasteboard.general.image = UIImage(data: d)
            case nil: model.notice = "The Mac's clipboard is empty."; return
            }
            model.notice = "Copied from the Mac."
        } catch let f as CommandFailure {
            model.notice = f.message
        } catch {}
    }
}

struct AllShortcuts: View {
    let shortcuts: [ShortcutInfo]
    @Binding var pinned: [String]
    let run: (ShortcutInfo) -> Void
    @Environment(\.palette) private var palette

    var body: some View {
        ZStack {
            WeaveBackground().ignoresSafeArea()
            List(shortcuts) { s in
                HStack {
                    Button { run(s) } label: { Text(s.name).font(Tok.sans(15, medium: true)).foregroundStyle(palette.head) }.buttonStyle(.plain)
                    Spacer()
                    Button {
                        if let i = pinned.firstIndex(of: s.id) { pinned.remove(at: i) } else { pinned.append(s.id) }
                        UserDefaults.standard.set(pinned, forKey: "pinnedShortcuts")
                    } label: { Icon(name: pinned.contains(s.id) ? "pin.fill" : "pin", size: 16).foregroundStyle(palette.head) }
                        .buttonStyle(.plain).accessibilityLabel(pinned.contains(s.id) ? "Unpin" : "Pin")
                }
                .listRowBackground(Color.clear)
            }
            .listStyle(.plain).scrollContentBackground(.hidden)
        }
        .navigationTitle("Shortcuts")
    }
}

/// Phone settings (PRD 6.14).
struct SettingsView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.palette) private var palette

    var body: some View {
        @Bindable var model = model
        ZStack {
            WeaveBackground().ignoresSafeArea()
            Form {
                Section("Pointer") {
                    LabeledSlider(title: "Pointer speed", value: $model.settings.pointerSpeed, range: 0.4...2.5)
                    LabeledSlider(title: "Scroll speed", value: $model.settings.scrollSpeed, range: 0.4...2.5)
                    Toggle("Tap to click", isOn: $model.settings.tapToClick)
                    Toggle("Drag lock", isOn: $model.settings.dragLock)
                    Toggle("Relative pointer for games", isOn: $model.settings.relativePointer)
                    Toggle("Click buttons at the bottom", isOn: $model.settings.clickButtons)
                    Toggle("Three-finger shortcuts", isOn: $model.settings.gestureShortcuts)
                    Toggle("Haptics", isOn: $model.settings.haptics)
                }
                Section("Keyboard") {
                    Picker("Open the keyboard on Mac text fields", selection: $model.settings.followFocus) {
                        Text("Automatically").tag(InputSettings.FollowFocus.automatic)
                        Text("Ask").tag(InputSettings.FollowFocus.ask)
                        Text("Never").tag(InputSettings.FollowFocus.off)
                    }
                    Toggle("Autocorrect and capitals", isOn: $model.settings.autocorrect)
                }
                Section("This phone") {
                    TextField("Name the Mac sees", text: Binding(
                        get: { UserDefaults.standard.string(forKey: "deviceName") ?? "" },
                        set: { UserDefaults.standard.set($0, forKey: "deviceName") }), prompt: Text(DeviceInfo.name))
                    .textInputAutocapitalization(.words)
                }
                Section("Look") {
                    Picker("Appearance", selection: $model.settings.appearance) {
                        ForEach(Appearance.allCases, id: \.self) { Text($0.label).tag($0) }
                    }
                }
                Section("Diagnostics") {
                    LabeledContent("Round trip", value: model.connection?.rttMs.map { String(format: "%.1f ms", $0) } ?? "–")
                    LabeledContent("Input latency", value: model.connection?.inputLatencyMs.map { String(format: "p50 %.1f ms · p95 %.1f ms", $0.p50, $0.p95) } ?? "Measuring")
                    LabeledContent("Link", value: model.connection?.quality.rawValue.capitalized ?? "–")
                    LabeledContent("This build expires", value: BuildExpiry.text)
                }
            }
            .font(Tok.sans(15))
            .scrollContentBackground(.hidden)
        }
        .navigationTitle("Settings")
    }
}

struct LabeledSlider: View {
    let title: String
    @Binding var value: Double
    let range: ClosedRange<Double>
    var body: some View {
        VStack(alignment: .leading) {
            Text(title)
            Slider(value: $value, in: range)
        }
    }
}

/// Free-account builds expire after 7 days; read the embedded profile so it never fails silently (PRD INT-4).
enum BuildExpiry {
    static var date: Date? {
        guard let url = Bundle.main.url(forResource: "embedded", withExtension: "mobileprovision"),
              let data = try? Data(contentsOf: url),
              let start = data.range(of: Data("<plist".utf8)), let end = data.range(of: Data("</plist>".utf8)) else { return nil }
        let plist = data[start.lowerBound..<end.upperBound]
        let dict = (try? PropertyListSerialization.propertyList(from: plist, format: nil)) as? [String: Any]
        return dict?["ExpirationDate"] as? Date
    }

    private static var days: Int? {
        date.map { Calendar.current.dateComponents([.day], from: Date(), to: $0).day ?? 0 }
    }

    static var text: String {
        guard let days else { return String(localized: "Not from a profile") }
        return days <= 0 ? String(localized: "Today") : days == 1 ? String(localized: "Tomorrow") : String(localized: "In \(days) days")
    }

    /// Whole sentences per case, so each language words them its own way.
    static var warning: String {
        (days ?? 0) <= 0
            ? String(localized: "This build of Ferry stops opening today. Plug the iPhone into the Mac to reinstall it.")
            : String(localized: "This build of Ferry stops opening tomorrow. Plug the iPhone into the Mac to reinstall it.")
    }

    static var warnSoon: Bool {
        guard let d = date else { return false }
        return d.timeIntervalSinceNow < 48 * 3600
    }
}
