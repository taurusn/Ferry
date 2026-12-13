import SwiftUI
import CoreImage.CIFilterBuiltins
import FerryKit

// MARK: Menu (PRD HOST-1)

struct MenuView: View {
    @Environment(HostController.self) private var host

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 10) {
                FerryMark().stroke(Tok.ink, style: StrokeStyle(lineWidth: 1.6, lineCap: .round))
                    .frame(width: 34, height: 15)
                Text("Ferry Host").font(Tok.serif(21)).foregroundStyle(Tok.ink)
            }
            .onAppear { host.refreshCode() }
            HStack(spacing: 8) {
                StatusDot(state: host.activeSession != nil ? .good : (host.paused || host.locked) ? .idle : .idle)
                Text(host.statusLine).font(Tok.sans(13.5, medium: true)).foregroundStyle(Tok.ink)
            }
            .padding(.vertical, 10)
            if let error = host.startupError {
                Text(error).font(Tok.sans(12.5)).foregroundStyle(Tok.paper)
                    .padding(8).frame(maxWidth: .infinity, alignment: .leading)
                    .background(RoundedRectangle(cornerRadius: Tok.corner).fill(Tok.rust))
                    .padding(.bottom, 8)
            }
            MenuRow(icon: "plus", title: "Pair a phone…") { host.openPairing() }
            MenuRow(icon: host.paused ? "play" : "pause", title: host.paused ? "Resume control" : "Pause control", hint: "⌃⌥⌘P") { host.togglePause() }
            if host.activeSession != nil {
                MenuRow(icon: "stop", title: "Stop the session") { host.stopSessions() }
            }
            Divider().overlay(Tok.rule).padding(.vertical, 6)
            Eyebrow(text: "Phones").padding(.vertical, 4)
            if host.phones.isEmpty {
                Text("No phones yet. Pair one to start.").font(Tok.sans(13)).foregroundStyle(Tok.ink2).padding(.vertical, 6)
            }
            ForEach(host.phones) { phone in
                let live = host.sessions.first(where: { $0.id == phone.id })
                HStack(spacing: 10) {
                    StatusDot(state: live?.active == true ? .good : live != nil ? .fair : .idle)
                    Text(phone.name).font(Tok.sans(13.5)).foregroundStyle(Tok.ink2)
                    Spacer()
                    Text(live != nil ? (live!.active ? "In control" : "Connected") : phone.blocked ? "Blocked" : lastSeen(phone))
                        .font(Tok.sans(12)).foregroundStyle(Tok.sage)
                }
                .frame(height: 30)
            }
            Divider().overlay(Tok.rule).padding(.vertical, 6)
            Eyebrow(text: "Claude Code").padding(.vertical, 4)
            MenuRow(icon: "chevron.right", title: host.codeLine) { host.refreshCode(); host.windows.showSettings() }
            // Starts a phone could not show Claude Code's question for (lane new-session): his click runs the launch in
            // his own terminal, where Claude Code asks him.
            if let waiting = host.codeMac?.atMac, !waiting.isEmpty {
                Text("Answer at the Mac: Claude Code asks first").font(Tok.sans(12)).foregroundStyle(Tok.sage).padding(.top, 4)
                ForEach(waiting) { a in
                    MenuRow(icon: "terminal", title: a.folder == NSHomeDirectory() ? "Home" : (a.folder as NSString).lastPathComponent,
                            hint: a.account) { host.answerAtMac(a) }
                }
            }
            Divider().overlay(Tok.rule).padding(.vertical, 6)
            Eyebrow(text: "Permissions").padding(.vertical, 4)
            PermissionRow(title: "Accessibility", ok: host.permissions.accessibility && host.permissions.postEvents)
            PermissionRow(title: "Screen Recording", ok: host.permissions.screenRecording)
            PermissionRow(title: "Local Network", ok: host.advertising == .advertising,
                          hint: host.advertising == .advertising ? "Advertising" : "Not advertising")
            Divider().overlay(Tok.rule).padding(.vertical, 6)
            MenuRow(title: "Set up…") { host.windows.showFirstRun() }
            MenuRow(title: "Settings…", hint: "⌘,") { host.windows.showSettings() }
            MenuRow(title: "Quit Ferry Host", hint: "⌘Q") { NSApp.terminate(nil) }
            if let n = host.notice {
                Text(n).font(Tok.sans(12.5)).foregroundStyle(Tok.ink2).padding(.top, 8)
            }
        }
        .padding(14)
        .frame(width: 318)
        .background(Tok.paper)
    }

    private func lastSeen(_ p: PairedPhone) -> String {
        guard let d = p.lastSeen else { return "Not yet connected" }
        return d.formatted(.relative(presentation: .named))
    }
}

struct MenuRow: View {
    var icon: String?
    var title: String
    var hint: String?
    var action: () -> Void
    @State private var hover = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                if let icon { Image(systemName: icon).font(.system(size: 12, weight: .medium)).frame(width: 16).foregroundStyle(Tok.ink) }
                Text(title).font(Tok.sans(13.5)).foregroundStyle(Tok.ink2)
                Spacer()
                if let hint { Text(hint).font(Tok.sans(12)).foregroundStyle(Tok.sage) }
            }
            .padding(.horizontal, 6)
            .frame(height: 30)
            .background(RoundedRectangle(cornerRadius: 4).fill(hover ? Tok.tint1 : .clear))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .padding(.horizontal, -6)
        .onHover { hover = $0 }
    }
}

struct PermissionRow: View {
    var title: String
    var ok: Bool
    var hint: String?

    var body: some View {
        HStack(spacing: 10) {
            ZStack {
                Circle().fill(ok ? Tok.ink : .clear).overlay(Circle().stroke(ok ? .clear : Tok.tint3, lineWidth: 1.5))
                if ok { Image(systemName: "checkmark").font(.system(size: 8, weight: .bold)).foregroundStyle(Tok.paper) }
            }
            .frame(width: 16, height: 16)
            Text(title).font(Tok.sans(13.5)).foregroundStyle(Tok.ink2)
            Spacer()
            if let hint { Text(hint).font(Tok.sans(12)).foregroundStyle(Tok.sage) }
        }
        .frame(height: 30)
    }
}

/// The connection dot: state in its shape, colour backing it up (PRD CONN-6).
struct StatusDot: View {
    enum State { case good, fair, lost, idle }
    var state: State

    var body: some View {
        Group {
            switch state {
            case .good: Circle().fill(Tok.ink)
            case .fair: Circle().stroke(Tok.ink, lineWidth: 2)
            case .lost: Rectangle().fill(Tok.rust).rotationEffect(.degrees(45)).padding(1)
            case .idle: Circle().fill(Tok.tint3)
            }
        }
        .frame(width: 9, height: 9)
    }
}

// MARK: Pair a phone (PRD PAIR-2)

struct PairView: View {
    @Environment(HostController.self) private var host

    var body: some View {
        ZStack {
            Tok.paper
            WeaveBackground()
            HStack(spacing: 36) {
                if let url = host.pairingURL, let qr = QRCode.image(url.absoluteString) {
                    Image(nsImage: qr).interpolation(.none).resizable().frame(width: 210, height: 210)
                        .padding(10).background(Tok.paper2).overlay(Rectangle().stroke(Tok.rule))
                } else {
                    WeaveIndicator().frame(width: 80).frame(width: 230, height: 230)
                }
                VStack(alignment: .leading, spacing: 0) {
                    Text("Pair a phone").font(Tok.serif(34)).foregroundStyle(Tok.ink)
                    Text("Open Ferry on your phone and scan this code.").font(Tok.sans(15)).foregroundStyle(Tok.ink2).padding(.top, 8)
                    Text("It works once and ends in 2 minutes. This window never shows up in screen sharing or recordings.")
                        .font(Tok.sans(13)).foregroundStyle(Tok.ink2).padding(.top, 14)
                    if let exp = host.pairingExpires {
                        Text(timerInterval: Date()...max(exp, Date()), countsDown: true).font(Tok.sans(13, medium: true)).foregroundStyle(Tok.ink).padding(.top, 10)
                    }
                    Button("Cancel") { host.cancelPairing() }.buttonStyle(LoomButtonStyle(kind: .line, small: true)).padding(.top, 22)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(40)
        }
        .frame(width: 640, height: 340)
    }
}

enum QRCode {
    static func image(_ text: String) -> NSImage? {
        let f = CIFilter.qrCodeGenerator()
        f.message = Data(text.utf8)
        f.correctionLevel = "M"
        guard let out = f.outputImage else { return nil }
        let colored = out.applyingFilter("CIFalseColor", parameters: [
            "inputColor0": CIColor(red: 0.157, green: 0.278, blue: 0.204), "inputColor1": CIColor(red: 0.984, green: 0.976, blue: 0.957),
        ])
        let rep = NSCIImageRep(ciImage: colored.transformed(by: CGAffineTransform(scaleX: 8, y: 8)))
        let img = NSImage(size: rep.size)
        img.addRepresentation(rep)
        return img
    }
}

// MARK: Allow (PRD PAIR-3, PAIR-6)

struct AllowView: View {
    @Environment(HostController.self) private var host
    @State private var granted: Permissions = .defaults

    private let rows: [[(Permissions, String)]] = [
        [(.input, "Pointer and keyboard"), (.screen, "Screen")],
        [(.media, "Media, sound and brightness"), (.clipboard, "Clipboard")],
        [(.apps, "Apps"), (.files, "Files")],
        [(.lockAndDisplay, "Lock and display off"), (.shortcuts, "Shortcuts")],
        [(.sleep, "Sleep and keep awake"), (.restart, "Restart and shut down")],
        [(.codeAnswer, "Claude Code: see and answer"), (.codeSteer, "Claude Code: steer")],
    ]

    var body: some View {
        ZStack {
            Tok.paper
            WeaveBackground()
            if let r = host.allow {
                VStack(alignment: .leading, spacing: 0) {
                    Eyebrow(text: "\(r.phoneName) · \(r.model)")
                    Text("\(r.phoneName) wants to control this Mac").font(Tok.serif(30)).foregroundStyle(Tok.ink).padding(.top, 4)
                    HStack(alignment: .firstTextBaseline, spacing: 14) {
                        Text(r.matchCode).font(Tok.serif(40)).tracking(1.6).foregroundStyle(Tok.ink)
                        Text("Check that the phone shows the same code.").font(Tok.sans(13.5)).foregroundStyle(Tok.ink2)
                    }
                    .padding(.top, 12)
                    Grid(horizontalSpacing: 28, verticalSpacing: 0) {
                        ForEach(0..<rows.count, id: \.self) { i in
                            GridRow {
                                ForEach(rows[i], id: \.1) { p, label in
                                    Toggle(isOn: Binding(get: { granted.contains(p) }, set: { on in
                                        if on { granted.insert(p) } else { granted.remove(p) }
                                        if on, p == .codeSteer { granted.insert(.codeAnswer) }
                                        granted = granted.normalizedForCode
                                    })) {
                                        Text(label).font(Tok.sans(13.5)).foregroundStyle(Tok.ink2)
                                    }
                                    .toggleStyle(.switch).tint(Tok.ink).controlSize(.small)
                                    .frame(height: 40)
                                    .overlay(alignment: .bottom) { Rectangle().fill(Tok.rule).frame(height: 1) }
                                }
                            }
                        }
                    }
                    .padding(.top, 16)
                    .overlay(alignment: .top) { Rectangle().fill(Tok.rule).frame(height: 1).padding(.top, 16) }
                    Text("Pointer and keyboard let this phone do anything a person at this keyboard can. With permissions skipped, steering Claude Code can too.")
                        .font(Tok.sans(13)).foregroundStyle(Tok.ink2).padding(.top, 12)
                    HStack(spacing: 10) {
                        Spacer()
                        Button("Decline") { host.decide(allow: false, permissions: []) }.buttonStyle(LoomButtonStyle(kind: .line, small: true))
                        Button("Allow") { host.decide(allow: true, permissions: granted) }.buttonStyle(LoomButtonStyle(kind: .ink, small: true))
                            .keyboardShortcut(.defaultAction)
                    }
                    .padding(.top, 18)
                }
                .padding(40)
            }
        }
        .frame(width: 640, height: 540)
    }
}

// MARK: Control pill (PRD HOST-3)

struct PillView: View {
    @Environment(HostController.self) private var host
    let model: PillModel
    var fold: () -> Void = {}
    var unfold: () -> Void = {}

    var body: some View {
        HStack {
            Spacer(minLength: 0)
            Group {
                if model.expanded, let s = host.activeSession {
                    HStack(spacing: 10) {
                        HStack(spacing: 10) {
                            StatusDot(state: .good)
                            Text("\(s.phoneName) is controlling this Mac").font(Tok.sans(13, medium: true)).foregroundStyle(Tok.ink)
                            if let note = host.codeNote, Date().timeIntervalSince(note.at) < 3 {
                                Text(note.text).font(Tok.sans(12)).foregroundStyle(Tok.ink2).lineLimit(1)
                                    .task(id: note.at) { try? await Task.sleep(for: .seconds(3)); host.codeNote = nil }
                            } else {
                                Text((host.activity?.screen == true ? "Pointer, screen" : "Pointer") + " · ⌃⌥⌘P pauses")
                                    .font(Tok.sans(12)).foregroundStyle(Tok.sage)
                            }
                        }
                        .contentShape(Rectangle())
                        .onTapGesture(perform: fold)
                        .accessibilityElement(children: .combine)
                        .accessibilityAddTraits(.isButton)
                        .accessibilityHint("Folds this to the Ferry mark")
                        Button { host.stopSessions() } label: {
                            Text("Stop").font(Tok.sans(12.5, medium: true)).foregroundStyle(Tok.paper)
                                .padding(.horizontal, 12).frame(height: 28)
                                .background(Capsule().fill(Tok.ink))
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.leading, 14).padding(.trailing, 6)
                    .frame(height: 38)
                    .background(Capsule().fill(Tok.paper.opacity(0.92)))
                    .overlay(Capsule().stroke(Tok.rule))
                    .shadow(color: Tok.ink2.opacity(0.35), radius: 10, y: 6)
                    .transition(.opacity)
                } else if host.activeSession != nil {
                    // Faint between inputs; at full strength while the phone is watching the screen.
                    FerryMark().stroke(Tok.ink, style: StrokeStyle(lineWidth: 1.8, lineCap: .round))
                        .frame(width: 30, height: 13)
                        .padding(.horizontal, 10).frame(height: 24)
                        .background(Capsule().fill(Tok.paper.opacity(0.92)))
                        .opacity(host.activity?.screen == true ? 1 : 0.5)
                        .contentShape(Capsule())
                        .onTapGesture(perform: unfold)
                        .transition(.opacity)
                        .accessibilityElement()
                        .accessibilityLabel("A phone is connected")
                        .accessibilityAddTraits(.isButton)
                        .accessibilityHint("Shows who is controlling this Mac")
                }
            }
            Spacer(minLength: 0)
        }
        .animation(Tok.brandCurve, value: model.expanded)
        .frame(width: 460, height: 44)
    }
}

// MARK: Settings (PRD HOST-7)

struct SettingsView: View {
    @Environment(HostController.self) private var host
    private let names: [(Permissions, String)] = [
        (.input, "Pointer and keyboard"), (.media, "Media, sound and brightness"), (.apps, "Apps"),
        (.lockAndDisplay, "Lock and display off"), (.sleep, "Sleep and keep awake"), (.screen, "Screen"),
        (.clipboard, "Clipboard"), (.files, "Files"), (.shortcuts, "Shortcuts"), (.restart, "Restart and shut down"),
        (.codeAnswer, "Claude Code: see and answer"), (.codeSteer, "Claude Code: steer"),
        (.codeTerminal, "Claude Code: terminal"), (.codeWhileLocked, "Claude Code: also while the Mac is locked"),
        (.codexRead, "Codex: see sessions"), (.codexReply, "Codex: reply"),
        (.away, "Allow from away, through the relay"),
    ]
    @State private var previewFile: URL?

    var body: some View {
        ZStack {
            Tok.paper
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    Text("Settings").font(Tok.serif(34)).foregroundStyle(Tok.ink)
                    Eyebrow(text: "General").padding(.top, 22)
                    Toggle(isOn: Binding(get: { host.startsAtLogin }, set: { host.startsAtLogin = $0 })) {
                        Text("Start at login").font(Tok.sans(14)).foregroundStyle(Tok.ink2)
                    }.toggleStyle(.switch).tint(Tok.ink).padding(.vertical, 8)
                    Toggle(isOn: Binding(get: { HostLane.defaults.bool(forKey: "stayAwakeWhileConnected") },
                                         set: { HostLane.defaults.set($0, forKey: "stayAwakeWhileConnected") })) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Keep the Mac awake while a phone is connected").font(Tok.sans(14)).foregroundStyle(Tok.ink2)
                            Text("Only on power. The display may still sleep.").font(Tok.sans(12.5)).foregroundStyle(Tok.sage)
                        }
                    }.toggleStyle(.switch).tint(Tok.ink).padding(.vertical, 8)
                    RelaySettingsSection()
                    Eyebrow(text: "Phones").padding(.top, 18)
                    ForEach(host.phones) { phone in
                        VStack(alignment: .leading, spacing: 6) {
                            HStack {
                                Text(phone.name).font(Tok.serif(19)).foregroundStyle(Tok.ink)
                                Text(phone.model).font(Tok.sans(12.5)).foregroundStyle(Tok.sage)
                                Spacer()
                                Button(phone.blocked ? "Unblock" : "Block") { host.setBlocked(phone, !phone.blocked) }
                                    .buttonStyle(LoomButtonStyle(kind: .line, small: true))
                                Button("Forget") { host.forget(phone) }.buttonStyle(LoomButtonStyle(kind: .line, small: true))
                            }
                            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 0) {
                                ForEach(names, id: \.1) { p, label in
                                    Toggle(isOn: Binding(get: { phone.permissions.contains(p) }, set: { host.setPermission(phone, p, on: $0) })) {
                                        Text(label).font(Tok.sans(13)).foregroundStyle(Tok.ink2)
                                    }.toggleStyle(.switch).tint(Tok.ink).controlSize(.small).frame(height: 32)
                                }
                            }
                        }
                        .padding(.vertical, 12)
                        .overlay(alignment: .bottom) { Rectangle().fill(Tok.rule).frame(height: 1) }
                    }
                    CodeSettingsSection(previewFile: $previewFile)
                    Eyebrow(text: "History").padding(.top, 22)
                    ForEach((host.core?.history.entries ?? []).prefix(30)) { e in
                        HStack {
                            Text(e.phoneName).font(Tok.sans(13.5)).foregroundStyle(Tok.ink2)
                            Spacer()
                            Text(e.start.formatted(date: .abbreviated, time: .shortened)).font(Tok.sans(12.5)).foregroundStyle(Tok.sage)
                            Text(e.end.map { "until " + $0.formatted(date: .omitted, time: .shortened) } ?? "now").font(Tok.sans(12.5)).foregroundStyle(Tok.sage)
                        }
                        .frame(height: 28)
                    }
                    CodeHistorySection()
                }
                .padding(40)
            }
        }
        .frame(width: 680, height: 560)
        .onAppear { host.refreshCode() }
        .sheet(item: Binding(get: { previewFile.map(PreviewTarget.init) }, set: { previewFile = $0?.url })) { target in
            CodeConnectPreview(file: target.url) { previewFile = nil }.environment(host)
        }
    }
}

// MARK: From away (CONN-29, CONN-30)

/// The relay switch, its address and what the link is doing, in words.
struct RelaySettingsSection: View {
    @Environment(HostController.self) private var host
    @State private var address = RelayClient.address
    @State private var badAddress = false

    var body: some View {
        @Bindable var host = host
        VStack(alignment: .leading, spacing: 0) {
            Eyebrow(text: "From away").padding(.top, 18)
            Toggle(isOn: $host.relayEnabled) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Reach this Mac from away").font(Tok.sans(14)).foregroundStyle(Tok.ink2)
                    Text("Phones with Allow from away reach this Mac from any network through the relay. The relay passes only encrypted data and cannot pair a phone.")
                        .font(Tok.sans(12.5)).foregroundStyle(Tok.sage).fixedSize(horizontal: false, vertical: true)
                }
            }.toggleStyle(.switch).tint(Tok.ink).padding(.vertical, 8)
            if host.relayEnabled {
                HStack(spacing: 10) {
                    Text("Relay").font(Tok.sans(13)).foregroundStyle(Tok.ink2)
                    TextField("host:port", text: $address)
                        .textFieldStyle(.roundedBorder).font(.system(size: 12, design: .monospaced)).frame(width: 220)
                        .onSubmit { badAddress = !host.setRelayAddress(address) }
                    if badAddress { Text("Write it as host:port").font(Tok.sans(12)).foregroundStyle(Tok.rust) }
                }
                .padding(.vertical, 4)
                Text(statusText).font(Tok.sans(12.5)).foregroundStyle(statusIsTrouble ? Tok.rust : Tok.sage)
                    .fixedSize(horizontal: false, vertical: true).textSelection(.enabled).padding(.vertical, 4)
            }
        }
    }

    private var statusIsTrouble: Bool {
        switch host.relay {
        case .refused, .failed: true
        default: false
        }
    }

    private var statusText: String {
        let dial = host.core?.relay.dial ?? ""
        switch host.relay {
        case .off: return "Starting."
        case .connecting: return "Connecting to the relay."
        case .registered: return "Connected to the relay. This Mac's relay ID: \(dial)"
        case .refused(let why) where why.hasPrefix("not-allowed"):
            return "The relay does not know this Mac yet. Add its relay ID to the relay's list: \(dial)"
        case .refused(let why): return "The relay refused this Mac (\(why))."
        case .failed(let why): return "Cannot reach the relay (\(why)). Trying again."
        }
    }
}

private struct PreviewTarget: Identifiable {
    let url: URL
    var id: String { url.path }
}

// MARK: Claude Code history in Settings (PRD-code CODE-HOST-4)

/// What phones did with Claude Code, newest first: who, what, where, when, and why a refused one was refused.
struct CodeHistorySection: View {
    @Environment(HostController.self) private var host

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Eyebrow(text: "Claude Code history").padding(.top, 22)
            // Read again every 2 s while Settings is open, so an answer from a phone shows without reopening it.
            TimelineView(.periodic(from: .now, by: 2)) { _ in
                let rows = host.core?.codeHistory.entries ?? []
                VStack(alignment: .leading, spacing: 0) {
                    if rows.isEmpty {
                        Text("Nothing yet. Every answer, reply, start, resume, stop, interrupt and terminal a phone opens shows here, kept for 30 days.")
                            .font(Tok.sans(12.5)).foregroundStyle(Tok.sage).fixedSize(horizontal: false, vertical: true).padding(.top, 6)
                    }
                    ForEach(rows.prefix(60)) { e in CodeHistoryRow(entry: e) }
                }
            }
        }
    }
}

struct CodeHistoryRow: View {
    let entry: CodeHistory.Entry

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(alignment: .firstTextBaseline) {
                Text("\(entry.phoneName) \(entry.decision)").font(Tok.sans(13.5)).foregroundStyle(Tok.ink2).lineLimit(1).truncationMode(.middle)
                Spacer()
                Text(Self.when(entry.at)).font(Tok.sans(12.5)).foregroundStyle(Tok.sage)
            }
            Text(details).font(.system(size: 11, design: .monospaced)).foregroundStyle(Tok.sage).lineLimit(1).truncationMode(.middle)
            if !entry.ok, let note = entry.note {
                Text("Refused: \(note)").font(Tok.sans(12)).foregroundStyle(Tok.rust).fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.vertical, 7)
        .overlay(alignment: .bottom) { Rectangle().fill(Tok.rule).frame(height: 1) }
        .accessibilityElement(children: .combine)
    }

    private var details: String {
        var parts = [entry.account]
        if let t = entry.title, !t.isEmpty { parts.append(t) } else if let s = entry.sessionID { parts.append(String(s.prefix(8))) }
        if let tool = entry.tool { parts.append(tool) }
        if let d = entry.digest { parts.append("#" + d) }
        return parts.joined(separator: " · ")
    }

    static func when(_ d: Date) -> String {
        Calendar.current.isDateInToday(d) ? d.formatted(date: .omitted, time: .standard) : d.formatted(date: .abbreviated, time: .shortened)
    }
}

// MARK: Claude Code in Settings (PRD-code CODE-HOST-2, CODE-SET-2)

struct CodeSettingsSection: View {
    @Environment(HostController.self) private var host
    @Binding var previewFile: URL?

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Eyebrow(text: "Claude Code").padding(.top, 22)
            if let m = host.codeMac {
                Text(m.claudePath.map { "\($0) · \(m.version ?? "version unknown")" } ?? "Claude Code was not found in your login shell.")
                    .font(Tok.sans(12.5)).foregroundStyle(m.versionSupported ? Tok.sage : Tok.rust).padding(.top, 6)
                if m.claudePath != nil, !m.versionSupported {
                    Text("Ferry needs Claude Code \(ClaudeEnvironment.minimumVersion.map(String.init).joined(separator: ".")) or newer.")
                        .font(Tok.sans(12.5)).foregroundStyle(Tok.ink2)
                }
                ForEach(m.files, id: \.file.path) { f in
                    VStack(alignment: .leading, spacing: 4) {
                        HStack(alignment: .firstTextBaseline) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(f.accounts.count > 1 ? "\(Self.list(f.accounts)) share this settings file" : "\(f.accounts.first ?? "") settings")
                                    .font(Tok.sans(14)).foregroundStyle(Tok.ink2)
                                Text(ClaudeEnvironment.tilde(f.file)).font(.system(size: 11.5, design: .monospaced)).foregroundStyle(Tok.sage)
                            }
                            Spacer()
                            Text(f.managedOnly ? "Blocked by policy" : f.connected ? (m.helperRuns ? "Connected" : "Helper missing") : f.partial ? "Partly connected" : "Not connected")
                                .font(Tok.sans(12.5, medium: true)).foregroundStyle(Tok.ink)
                            if f.connected {
                                Button("Remove") { host.removeCode(f.file) }.buttonStyle(LoomButtonStyle(kind: .line, small: true))
                            }
                            if !f.connected || !m.helperRuns {
                                Button("Connect…") { previewFile = f.file }.buttonStyle(LoomButtonStyle(kind: .ink, small: true))
                                    .disabled(m.claudePath == nil || !m.versionSupported || f.managedOnly)
                            }
                        }
                        if f.accounts.count > 1 {
                            Text("Connecting one connects all \(f.accounts.count).").font(Tok.sans(12)).foregroundStyle(Tok.sage)
                        }
                        if let e = f.error { Text(e).font(Tok.sans(12)).foregroundStyle(Tok.rust) }
                    }
                    .padding(.vertical, 10)
                    .overlay(alignment: .bottom) { Rectangle().fill(Tok.rule).frame(height: 1) }
                }
                ForEach(m.accounts, id: \.id) { a in
                    HStack {
                        Text(a.name).font(Tok.sans(13.5, medium: true)).foregroundStyle(Tok.ink2)
                        Text(a.id).font(.system(size: 11.5, design: .monospaced)).foregroundStyle(Tok.sage)
                        if let plan = a.plan { Text(plan).font(Tok.sans(12)).foregroundStyle(Tok.sage) }
                        Spacer()
                        Text(m.lastEvent[a.id].map { "Last event " + $0.formatted(.relative(presentation: .named)) } ?? (a.canStart ? "No events yet" : "Read and answer only"))
                            .font(Tok.sans(12)).foregroundStyle(Tok.sage)
                    }
                    .frame(height: 28)
                }
                Text("Answering from a phone also needs \"Claude Code\" turned on for that phone above.")
                    .font(Tok.sans(12)).foregroundStyle(Tok.sage).padding(.top, 6)
                CodeProgressRow()
                CodePushRow()
            } else {
                Text("Reading Claude Code…").font(Tok.sans(12.5)).foregroundStyle(Tok.sage).padding(.top, 6)
            }
        }
    }

    static func list(_ names: [String]) -> String {
        names.count <= 1 ? names.joined() : names.dropLast().joined(separator: ", ") + " and " + names.last!
    }
}

/// Lane push (CODE-NOTE-2, CODE-PROG-12): the owner's push key, and per account what may pass through Apple.
struct CodePushRow: View {
    @Environment(HostController.self) private var host
    @State private var modes: [String: PushMode] = [:]

    var body: some View {
        let push = host.core?.push
        let key = push?.keyID
        let accounts = host.codeMac?.accounts ?? []
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Lock screen through Apple").font(Tok.sans(14)).foregroundStyle(Tok.ink2)
                    Text(key != nil
                         ? "This Mac sends alerts to Apple's push service itself, sealed to each phone. Apple carries only ciphertext."
                         : "Put your APNs key (AuthKey_….p8) in Ferry Host's apns folder to send alerts to the lock screen.")
                        .font(Tok.sans(12)).foregroundStyle(Tok.sage).fixedSize(horizontal: false, vertical: true)
                }
                Spacer()
                Text(key.map { "Key \($0)" } ?? "No push key").font(Tok.sans(12.5, medium: true)).foregroundStyle(Tok.ink)
            }
            if key != nil {
                ForEach(accounts, id: \.id) { a in
                    HStack {
                        Text(a.name).font(Tok.sans(13.5, medium: true)).foregroundStyle(Tok.ink2)
                        Spacer()
                        let now = modes[a.id] ?? push?.current.mode(a.id) ?? .counts
                        ForEach(PushMode.allCases, id: \.self) { mode in
                            Button(mode.label) { modes[a.id] = mode; push?.setMode(mode, account: a.id) }
                                .buttonStyle(LoomButtonStyle(kind: mode == now ? .ink : .line, small: true))
                        }
                    }
                    .frame(height: 30)
                }
                Text("Off sends nothing through Apple for that account. Alerts are sealed to the phone either way. Titles shows each session's title on the Lock Screen, sealed to the phone so Apple cannot read it; Counts only shows counts.")
                    .font(Tok.sans(12)).foregroundStyle(Tok.sage).fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.vertical, 10)
    }
}

/// Ferry's progress tool (CODE-PROG-6): where each account stands, and Add… with the exact changes first.
struct CodeProgressRow: View {
    @Environment(HostController.self) private var host
    @State private var previewOpen = false

    var body: some View {
        let states = host.core?.code.progressStates() ?? []
        let all = !states.isEmpty && states.allSatisfy { $0.server && $0.line }
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Progress tool").font(Tok.sans(14)).foregroundStyle(Tok.ink2)
                    Text("Claude reports where long work is, so the phone shows it without asking.").font(Tok.sans(12)).foregroundStyle(Tok.sage)
                }
                Spacer()
                Text(all ? "Added" : states.contains { $0.server || $0.line } ? "Partly added" : "Not added")
                    .font(Tok.sans(12.5, medium: true)).foregroundStyle(Tok.ink)
                if !all {
                    Button("Add…") { previewOpen = true }.buttonStyle(LoomButtonStyle(kind: .ink, small: true))
                }
            }
            ForEach(states, id: \.account) { s in
                Text("\(s.account): \(s.server ? "server added" : "no server") · \(s.line ? "line in CLAUDE.md" : "no line")")
                    .font(Tok.sans(12)).foregroundStyle(Tok.sage)
            }
        }
        .padding(.vertical, 10)
        .sheet(isPresented: $previewOpen) {
            CodeProgressPreview { previewOpen = false }.environment(host)
        }
    }
}

struct CodeProgressPreview: View {
    @Environment(HostController.self) private var host
    let close: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Add the progress tool").font(Tok.serif(26)).foregroundStyle(Tok.ink)
            Text("Ferry adds its report_progress server to each account through Claude Code's own command, and one line at the end of each account's CLAUDE.md, after a backup. The server is Ferry's signed helper talking to Ferry Host over its own socket; no port is opened. If Ferry Host is not running, Claude Code lists the server as failed and the session carries on.")
                .font(Tok.sans(13)).foregroundStyle(Tok.ink2).fixedSize(horizontal: false, vertical: true)
            ScrollView {
                Text(host.core?.code.progressPreview() ?? "").font(.system(size: 11, design: .monospaced)).foregroundStyle(Tok.ink2)
                    .textSelection(.enabled).frame(maxWidth: .infinity, alignment: .leading).padding(10)
            }
            .background(RoundedRectangle(cornerRadius: Tok.corner).fill(Tok.paper2))
            .overlay(RoundedRectangle(cornerRadius: Tok.corner).stroke(Tok.rule))
            HStack {
                Spacer()
                Button("Cancel", action: close).buttonStyle(LoomButtonStyle(kind: .line, small: true))
                Button("Add") { host.addProgressTool(); close() }.buttonStyle(LoomButtonStyle(kind: .ink, small: true))
                    .keyboardShortcut(.defaultAction)
            }
        }
        .padding(28)
        .frame(width: 640, height: 480)
        .background(Tok.paper)
    }
}

/// The exact lines Connect adds, approved before anything is written (CODE-SET-2).
struct CodeConnectPreview: View {
    @Environment(HostController.self) private var host
    let file: URL
    let close: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Connect Claude Code").font(Tok.serif(26)).foregroundStyle(Tok.ink)
            Text("Ferry adds these entries to \(ClaudeEnvironment.tilde(file)), after a backup. Your own hooks stay. Only the permission hook waits for an answer; the rest run in the background and never slow a session. If Ferry Host is not running, the helper says nothing and sessions carry on as before.")
                .font(Tok.sans(13)).foregroundStyle(Tok.ink2).fixedSize(horizontal: false, vertical: true)
            ScrollView {
                Text(HookInstaller.preview()).font(.system(size: 11, design: .monospaced)).foregroundStyle(Tok.ink2)
                    .textSelection(.enabled).frame(maxWidth: .infinity, alignment: .leading).padding(10)
            }
            .background(RoundedRectangle(cornerRadius: Tok.corner).fill(Tok.paper2))
            .overlay(RoundedRectangle(cornerRadius: Tok.corner).stroke(Tok.rule))
            HStack {
                Spacer()
                Button("Cancel", action: close).buttonStyle(LoomButtonStyle(kind: .line, small: true))
                Button("Connect") { host.connectCode(file); close() }.buttonStyle(LoomButtonStyle(kind: .ink, small: true))
                    .keyboardShortcut(.defaultAction)
            }
        }
        .padding(28)
        .frame(width: 600, height: 520)
        .background(Tok.paper)
    }
}

// MARK: First run (PRD HOST-2)

struct FirstRunView: View {
    @Environment(HostController.self) private var host

    var body: some View {
        ZStack {
            Tok.paper
            WeaveBackground()
            VStack(alignment: .leading, spacing: 0) {
                Eyebrow(text: "Ferry Host · set up")
                Text("A few switches, then you are done").font(Tok.serif(30)).foregroundStyle(Tok.ink).padding(.top, 4)
                VStack(spacing: 0) {
                    step(1, "Accessibility", "Lets Ferry move the pointer, click and type.", ok: host.permissions.accessibility && host.permissions.postEvents) {
                        let opts = ["AXTrustedCheckOptionPrompt": true] as CFDictionary
                        _ = AXIsProcessTrustedWithOptions(opts)
                        _ = CGRequestPostEventAccess()
                        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!)
                    }
                    step(2, "Screen Recording", "Lets your phone show this screen. Only while Screen is open.", ok: host.permissions.screenRecording) {
                        _ = CGRequestScreenCaptureAccess()
                        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture")!)
                    }
                    step(3, "Local Network", "Lets your phone find this Mac. Without it, add the Mac by address.",
                         ok: host.advertising == .advertising, okText: "Advertising", action: nil)
                    // Denied once, macOS never asks again; only System Settings can turn it back on.
                    step(4, "Automation", "Lets Ferry restart and shut down, and read what Music and Spotify are playing.",
                         ok: host.automation == .allowed, actionTitle: host.automation == .denied ? "Open Settings" : "Allow now") {
                        if host.automation == .denied {
                            NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Automation")!)
                        } else {
                            host.refreshAutomation(ask: true)
                        }
                    }
                    // Lane tty (CODE-TTY-15): Ferry Host never asks by itself; this button lets macOS ask while the
                    // owner is at the Mac.
                    step(5, "Control iTerm", "Lets your phone type into Claude Code sessions that live in iTerm.",
                         ok: host.itermAutomation == .allowed, actionTitle: host.itermAutomation == .denied ? "Open Settings" : "Allow now") {
                        if host.itermAutomation == .denied {
                            NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Automation")!)
                        } else {
                            host.refreshITermAutomation(ask: true)
                        }
                    }
                    .onAppear { host.refreshITermAutomation() }
                }
                .padding(.top, 14)
                .overlay(alignment: .top) { Rectangle().fill(Tok.rule).frame(height: 1).padding(.top, 14) }
                HStack {
                    Spacer()
                    Button("Done") { host.windows.closeFirstRun() }.buttonStyle(LoomButtonStyle(kind: .ink, small: true))
                        .disabled(!host.permissions.allRequired).opacity(host.permissions.allRequired ? 1 : 0.4)
                }
                .padding(.top, 20)
            }
            .padding(40)
        }
        .frame(width: 640, height: 560)
    }

    @ViewBuilder
    private func step(_ n: Int, _ title: String, _ detail: String, ok: Bool, okText: String = "Allowed",
                      actionTitle: String = "Open Settings", action: (() -> Void)?) -> some View {
        HStack(spacing: 16) {
            Text("\(n)").font(Tok.serif(30)).foregroundStyle(Tok.ink).frame(width: 26)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(Tok.sans(15, medium: true)).foregroundStyle(Tok.ink)
                Text(detail).font(Tok.sans(13.5)).foregroundStyle(Tok.ink2)
            }
            Spacer()
            if ok {
                HStack(spacing: 8) {
                    PermissionRow(title: "", ok: true).frame(width: 18)
                    Text(okText).font(Tok.sans(13, medium: true)).foregroundStyle(Tok.ink)
                }
            } else if let action {
                Button(actionTitle, action: action).buttonStyle(LoomButtonStyle(kind: actionTitle == "Allow now" ? .line : .ink, small: true))
            } else {
                Text("Not advertising").font(Tok.sans(13)).foregroundStyle(Tok.ink2)
            }
        }
        .padding(.vertical, 16)
        .overlay(alignment: .bottom) { Rectangle().fill(Tok.rule).frame(height: 1) }
    }
}
