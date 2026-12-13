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
    @State private var showSettings = MoreSheet.fixtureOpens("settings") || MoreSheet.fixtureOpens("code")
    @State private var showBar = MoreSheet.fixtureOpens("bar")
    @State private var photos: [PhotosPickerItem] = []
    @State private var importing = false

    private var c: MacConnection? { model.connection }

    var body: some View {
        NavigationStack {
            ZStack {
                WeaveBackground().ignoresSafeArea()
                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        // The Mac's name is the bar's large title; its system and battery line sits under it, kept
                        // blank (its height held) until the status arrives, so "Mac" never shows twice (review F26).
                        Eyebrow(text: "\(statusLine)")
                            .opacity(status == nil ? 0 : 1)
                            .accessibilityHidden(status == nil)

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
                            // Modes the bar has no room for live here (PRD-code figure 05); by default Layouts, once
                            // Code took its place (section 14, call 2). Settings, Bottom bar pins one back.
                            ForEach(model.moreModes) { m in
                                Button { model.mode = m; dismiss() } label: {
                                    RowLabel(icon: m.icon, title: LocalizedStringKey(m.label), subtitle: m == .layouts ? "Linked layouts still open with their app" : nil, chevron: false)
                                }.buttonStyle(.plain)
                            }
                            Button { showSettings = true } label: { RowLabel(icon: "gearshape", title: "Settings", chevron: false) }.buttonStyle(.plain)
                        }
                        .padding(.top, 20)
                    }
                    .padding(.horizontal, 20).padding(.top, 4).padding(.bottom, 30)
                }
            }
            // Apple's navigation bar and its close button (lane threads T3); the pages it opens get the system back
            // button.
            .navigationTitle(c?.welcome?.hostName ?? c?.mac.name ?? "Mac")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) { CloseButton { dismiss() } }
            }
            .navigationDestination(isPresented: $showAllShortcuts) { AllShortcuts(shortcuts: shortcuts, pinned: $pinned, run: run) }
            .navigationDestination(isPresented: $showSettings) { SettingsView() }
            .navigationDestination(isPresented: $showBar) { BarSettingsView() }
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

    /// Test runs only: the fixture opens Settings or the bottom bar page at launch.
    static func fixtureOpens(_ page: String) -> Bool {
        #if DEBUG
        return CodeFixture.env["FERRY_CODE_SETTINGS"] == page
        #else
        return false
        #endif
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
            ScrollViewReader { proxy in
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
                .listRowBackground(palette.raised)
                Section("Keyboard") {
                    Picker("Open the keyboard on Mac text fields", selection: $model.settings.followFocus) {
                        Text("Automatically").tag(InputSettings.FollowFocus.automatic)
                        Text("Ask").tag(InputSettings.FollowFocus.ask)
                        Text("Never").tag(InputSettings.FollowFocus.off)
                    }
                    Toggle("Autocorrect and capitals", isOn: $model.settings.autocorrect)
                }
                .listRowBackground(palette.raised)
                Section("This phone") {
                    TextField("Name the Mac sees", text: Binding(
                        get: { UserDefaults.standard.string(forKey: "deviceName") ?? "" },
                        set: { UserDefaults.standard.set($0, forKey: "deviceName") }), prompt: Text(DeviceInfo.name))
                    .textInputAutocapitalization(.words)
                }
                .listRowBackground(palette.raised)
                CodeGrantSection().id("claude-code")
                Section("Bottom bar") {
                    NavigationLink {
                        BarSettingsView()
                    } label: {
                        LabeledContent("Modes on the bar", value: model.barModes.map(\.label).joined(separator: ", "))
                    }
                }
                .listRowBackground(palette.raised)
                Section("Look") {
                    Picker("Appearance", selection: $model.settings.appearance) {
                        ForEach(Appearance.allCases, id: \.self) { Text($0.label).tag($0) }
                    }
                }
                .listRowBackground(palette.raised)
                Section("Diagnostics") {
                    LabeledContent("Round trip", value: model.connection?.rttMs.map { String(format: "%.1f ms", $0) } ?? "–")
                    LabeledContent("Input latency", value: model.connection?.inputLatencyMs.map { String(format: "p50 %.1f ms · p95 %.1f ms", $0.p50, $0.p95) } ?? "Measuring")
                    LabeledContent("Link", value: model.connection?.quality.rawValue.capitalized ?? "–")
                    LabeledContent("This build expires", value: BuildExpiry.text)
                }
                .listRowBackground(palette.raised)
            }
            .font(Tok.sans(15))
            .scrollContentBackground(.hidden)
            .onAppear {
                // Test runs only: the fixture opens Settings at its Claude Code section.
                if MoreSheet.fixtureOpens("code") { proxy.scrollTo("claude-code", anchor: .top) }
            }
            }
        }
        .navigationTitle("Settings")
    }
}

/// What this phone may do with Claude Code, read only: the Mac decides, so the phone only says where to change it
/// (PRD-code CODE-SET-5, 6).
struct CodeGrantSection: View {
    @Environment(AppModel.self) private var model
    @Environment(\.palette) private var palette

    private var grant: Permissions? { model.connection?.welcome != nil || model.hasMac && model.connection == nil ? model.codeGrant : nil }

    var body: some View {
        Section {
            if let grant, model.codeAvailable {
                row("See and answer", on: grant.contains(.codeAnswer))
                row("Steer", on: grant.contains(.codeSteer))
                row("Terminal", on: grant.contains(.codeTerminal))
                row("Also while the Mac is locked", on: grant.contains(.codeWhileLocked))
                if model.connection?.welcome?.features?.contains(codexFeature) == true {
                    row("See Codex sessions", on: grant.contains(.codexRead))
                    row("Reply to Codex", on: grant.contains(.codexReply))
                }
            } else if grant != nil {
                Text("Ferry Host on this Mac has no Claude Code yet. Update Ferry Host on the Mac.")
            } else {
                Text("Connect to the Mac to see what this phone may do.")
            }
        } header: {
            Text("Code")
        } footer: {
            Text("The Mac decides. Change these on the Mac: Ferry Host, Settings, Phones, \(DeviceInfo.name).")
        }
        .listRowBackground(palette.raised)
    }

    private func row(_ title: LocalizedStringKey, on: Bool) -> some View {
        // Their own keys: "Off" elsewhere is a button's verb in Arabic (إيقاف); here it is a state (مطفأ).
        LabeledContent(title) {
            Text(on ? String(localized: "code.grant.on", defaultValue: "On") : String(localized: "code.grant.off", defaultValue: "Off"))
        }
    }
}

/// The bottom bar (PRD-code figure 05): five modes beside Keys, in the owner's order; the rest wait in More, and
/// pinning one asks which mode moves to More.
struct BarSettingsView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.palette) private var palette
    @State private var pinning: Mode?

    var body: some View {
        ZStack {
            WeaveBackground().ignoresSafeArea()
            List {
                Section {
                    ForEach(model.barModes) { m in
                        Label { Text(m.label) } icon: { Icon(name: m.icon, size: 20).foregroundStyle(palette.head) }
                    }
                    .onMove { from, to in model.moveBar(from: from, to: to) }
                } header: {
                    HStack { Text("On the bar"); Spacer(); Text(verbatim: model.barModes.count.formatted()) }
                } footer: {
                    Text("Five modes fit beside Keys. Hold and drag to reorder.")
                }
                .listRowBackground(palette.raised)
                Section {
                    if model.moreModes.isEmpty {
                        Text("Every mode is on the bar.").foregroundStyle(palette.quiet)
                    }
                    ForEach(model.moreModes) { m in
                        HStack(spacing: 12) {
                            Icon(name: m.icon, size: 20).foregroundStyle(palette.head)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(m.label)
                                if m == .layouts {
                                    Text("Linked layouts still open with their app").font(Tok.sans(12.5)).foregroundStyle(palette.quiet)
                                }
                            }
                            Spacer()
                            Button { pinning = m } label: {
                                Label("Pin to bar", systemImage: "pin").font(Tok.sans(13, medium: true)).foregroundStyle(palette.head)
                                    .padding(.horizontal, 10).frame(height: 32)
                                    .overlay(RoundedRectangle(cornerRadius: Tok.corner).stroke(palette.head, lineWidth: 1))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                } header: {
                    HStack { Text("In More"); Spacer(); Text(verbatim: model.moreModes.count.formatted()) }
                } footer: {
                    Text("Pinning a mode asks which mode moves to More.")
                }
                .listRowBackground(palette.raised)
            }
            .environment(\.editMode, .constant(.active))
            // Drawn afresh when the bar changes: a row swapped in by a pin otherwise came without its grip.
            .id(model.barModes.map(\.rawValue).joined(separator: ","))
            .scrollContentBackground(.hidden)
            .font(Tok.sans(15))
        }
        .navigationTitle("Bottom bar")
        .navigationBarTitleDisplayMode(.inline)
        .confirmationDialog(Text("Which mode moves to More?"), isPresented: Binding(get: { pinning != nil }, set: { if !$0 { pinning = nil } }),
                            titleVisibility: .visible) {
            ForEach(model.barModes) { out in
                Button(out.label) { if let p = pinning { model.pin(p, replacing: out) }; pinning = nil }
            }
        } message: {
            if let p = pinning { Text("\(p.label) takes its place on the bar.") }
        }
    }
}

struct LabeledSlider: View {
    let title: LocalizedStringKey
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

/// The system's close button for a sheet: `Button(role: .close)` on iOS 26, Done before it (lane threads T3).
struct CloseButton: View {
    let action: () -> Void
    var body: some View {
        if #available(iOS 26.0, *) {
            Button(role: .close, action: action)
        } else {
            Button("Done", action: action)
        }
    }
}
