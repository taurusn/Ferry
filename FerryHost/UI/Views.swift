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
                                    Toggle(isOn: Binding(get: { granted.contains(p) }, set: { on in if on { granted.insert(p) } else { granted.remove(p) } })) {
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
                    Text("Pointer and keyboard let this phone do anything a person at this keyboard can.")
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
        .frame(width: 640, height: 500)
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
                            Text((host.activity?.screen == true ? "Pointer, screen" : "Pointer") + " · ⌃⌥⌘P pauses")
                                .font(Tok.sans(12)).foregroundStyle(Tok.sage)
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
    ]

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
                    Toggle(isOn: Binding(get: { UserDefaults.standard.bool(forKey: "stayAwakeWhileConnected") },
                                         set: { UserDefaults.standard.set($0, forKey: "stayAwakeWhileConnected") })) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Keep the Mac awake while a phone is connected").font(Tok.sans(14)).foregroundStyle(Tok.ink2)
                            Text("Only on power. The display may still sleep.").font(Tok.sans(12.5)).foregroundStyle(Tok.sage)
                        }
                    }.toggleStyle(.switch).tint(Tok.ink).padding(.vertical, 8)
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
                }
                .padding(40)
            }
        }
        .frame(width: 680, height: 560)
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
