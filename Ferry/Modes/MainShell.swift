import SwiftUI
import FerryKit

/// Top band, the current mode, and the bottom bar with the Keys key (PRD section 7).
struct MainShell: View {
    @Environment(AppModel.self) private var model
    @Environment(\.palette) private var palette
    @Environment(\.verticalSizeClass) private var vSize

    var body: some View {
        @Bindable var model = model
        Group {
            if #available(iOS 26.0, *) {
                NativeShell()
            } else {
                classic
            }
        }
        .sheet(isPresented: $model.showMore) { MoreSheet().environment(\.palette, palette).presentationDetents([.large]) }
        .sheet(isPresented: $model.showMacs) { MacSwitcher().environment(\.palette, palette).presentationDetents([.medium, .large]) }
        .overlay(alignment: .bottom) {
            if model.keyboardOpen { KeyboardBridge().frame(width: 1, height: 1).opacity(0.01) }
        }
        .overlay(alignment: .topTrailing) {
            // Ask mode: a small chip offers the keyboard when a Mac text field has focus (PRD KEY-4).
            if !model.keyboardOpen, model.mode == .pad || model.mode == .screen, let f = model.connection?.focus, KeyboardBridge.offers(f) {
                Button { model.keyboardOpen = true } label: {
                    Label("Keyboard", systemImage: "keyboard").font(Tok.sans(13, medium: true)).foregroundStyle(palette.head)
                        .padding(.horizontal, 12).frame(height: 36).glass()
                }
                .buttonStyle(.plain)
                .padding(.top, 60).padding(.trailing, 12)
                .accessibilityLabel("Open the keyboard for \(f.appName)")
            }
        }
        .onChange(of: model.connection?.focus) { _, field in KeyboardBridge.focusChanged(field) }
        // A Mac without Ferry Code: never leave the phone on a mode the bar no longer has.
        .onChange(of: model.codeAvailable) { _, available in if !available, model.mode == .code { model.mode = .pad } }
        .persistentSystemOverlays(.hidden)
        .defersSystemGestures(on: .bottom)
        .onAppear {
            model.connection?.connect()
            LayoutLibrary.shared.startWatching()
            if BuildExpiry.warnSoon {
                model.notice = BuildExpiry.warning
            }
        }
    }

    @ViewBuilder private var classic: some View {
        let landscape = vSize == .compact
        // One container for both orientations: turning the phone keeps the mode's view, so a running screen
        // stream, its display and its zoom carry on instead of stopping and starting again.
        let layout = landscape ? AnyLayout(HStackLayout(spacing: 8)) : AnyLayout(VStackLayout(spacing: 8))
        VStack(spacing: 0) {
            layout {
                if !landscape {
                    TopBand()
                    if let c = model.connection, case .lost(let why) = c.state { FailNotice(text: "\(why) \(String(localized: "Keys and clicks were released."))").padding(.horizontal, 12) }
                    if let n = model.notice { NoticeLine(text: n) }
                }
                // A session that starts needing you shows once, over the top of any mode, which keeps working under
                // it (CODE-NOTE-1, figure 16).
                content.overlay(alignment: .top) {
                    if let ask = model.code.banner, model.codeGrant.contains(.codeAnswer) {
                        CodeBanner(ask: ask)
                            .transition(.move(edge: .top).combined(with: .opacity))
                    }
                }
                .animation(Tok.brandCurve, value: model.code.banner?.id)
                // While the keyboard is open the key row's Done closes it, so the mode bar steps aside; so does the
                // Code composer while it has the phone's keyboard, so the reply field sits on the keyboard. A pushed
                // Code session hides it too, as iOS hides a tab bar on push: the page is for reading, and the back
                // button returns to the list and the bar (review F8). The session keeps its own ways to type: the
                // reply field, the terminal's keyboard key, and Type at the Mac.
                if !model.keyboardOpen, !model.code.composing, !(model.mode == .code && model.code.openRef != nil) {
                    ModeBar(vertical: landscape)
                }
            }
            .padding(.horizontal, landscape ? 8 : 12).padding(.vertical, landscape ? 6 : 4)
            // Takes exactly the space above the key row: content taller than that (sideways, above the keyboard) is
            // clipped here instead of pushing the key row down behind the keyboard.
            .frame(minHeight: 0, maxHeight: .infinity)
            .clipped()
            // The Mac keys rest on the keyboard: the keyboard's safe area ends this stack at its top edge.
            if model.keyboardOpen { KeyAccessory() }
        }
    }

    @ViewBuilder private var content: some View {
        switch model.mode {
        case .pad: PadView()
        case .screen: ScreenView()
        case .media: MediaView()
        case .apps: AppsView()
        case .layouts: LayoutsView()
        case .code: CodeView()
        }
    }
}

/// The Mac name with the connection dot (the one place connection state lives), and More.
struct TopBand: View {
    @Environment(AppModel.self) private var model
    @Environment(\.palette) private var palette

    var body: some View {
        HStack(spacing: 8) {
            Button { model.showMacs = true } label: {
                HStack(spacing: 9) {
                    StatusDot(state: model.connection?.dotState ?? .idle)
                    Text(model.connection?.welcome?.hostName ?? model.connection?.mac.name ?? "Mac")
                        .font(Tok.sans(14, medium: true)).foregroundStyle(palette.head).lineLimit(1)
                    if let w = model.connection?.statusWord {
                        Text(w).font(Tok.sans(12.5)).foregroundStyle(palette.quiet)
                    } else {
                        Icon(name: "chevron.down", size: 12).foregroundStyle(palette.quiet)
                    }
                }
                .padding(.horizontal, 12).frame(height: 40).glass()
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Mac: \(model.connection?.mac.name ?? ""), \(model.connection?.statusWord ?? "connected")")
            Spacer()
            CodeChip()
            Button { model.showMore = true } label: {
                Icon(name: "ellipsis", size: 18).foregroundStyle(palette.head).frame(width: 40, height: 40).glass()
            }
            .buttonStyle(.plain)
            .accessibilityLabel("More")
        }
    }
}

/// The count of sessions that need you, on every mode while any does (CODE-LIST-5); a tap opens the oldest waiting
/// card. The count lives only here and in the list's Needs you header.
struct CodeChip: View {
    @Environment(AppModel.self) private var model
    @Environment(\.palette) private var palette

    var body: some View {
        let n = model.code.needsYouCount
        if n > 0, model.codeAvailable, model.codeGrant.contains(.codeAnswer), let oldest = model.code.asks.first {
            Button {
                model.code.dismissBanner()
                model.reviewHere(oldest)
            } label: {
                HStack(spacing: 6) {
                    Icon(name: Mode.code.icon, size: 16)
                    Text(verbatim: n.formatted()).font(Tok.sans(14, medium: true)).monospacedDigit()
                }
                .foregroundStyle(palette.onAccent)
                .padding(.leading, 10).padding(.trailing, 12).frame(height: 40)
                .background(RoundedRectangle(cornerRadius: Tok.corner).fill(palette.accent))
            }
            .buttonStyle(.plain)
            .accessibilityLabel(n == 1 ? Text("1 session needs you") : Text("\(n) sessions need you"))
            .accessibilityHint(Text("Opens the oldest waiting item"))
        }
    }
}

/// "Intake form review needs you": under the top band for a few seconds, then only the chip stays (figure 16).
struct CodeBanner: View {
    let ask: CodeAsk
    @Environment(AppModel.self) private var model
    @Environment(\.palette) private var palette

    var body: some View {
        HStack(spacing: 10) {
            CodeMark(state: .needsYou)
            VStack(alignment: .leading, spacing: 1) {
                Text("\(ask.sessionTitle) needs you").font(Tok.sans(13.5, medium: true)).foregroundStyle(palette.head).lineLimit(1)
                Text(verbatim: detail).font(.system(size: 11.5, design: ask.input?.kind == .command ? .monospaced : .default))
                    .foregroundStyle(palette.text).lineLimit(1).truncationMode(.tail)
            }
            Spacer(minLength: 6)
            Button(action: review) { Text("Review") }
                .buttonStyle(CodeSmallButtonStyle())
        }
        .padding(.leading, 12).padding(.trailing, 8).padding(.vertical, 9)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: Tok.corner))
        .background(palette.glass, in: RoundedRectangle(cornerRadius: Tok.corner))
        .overlay(RoundedRectangle(cornerRadius: Tok.corner).stroke(palette.line, lineWidth: 1))
        .overlay(alignment: .leading) { Rectangle().fill(palette.head).frame(width: 3) }
        .clipShape(RoundedRectangle(cornerRadius: Tok.corner))
        .shadow(color: Tok.ink2.opacity(palette.isNight ? 0.5 : 0.25), radius: 12, y: 8)
        .padding(.top, 4)
        // A tap anywhere on it reviews, as a notification does; a swipe up puts it away.
        .contentShape(Rectangle())
        .onTapGesture(perform: review)
        .gesture(DragGesture(minimumDistance: 12).onEnded { v in if v.translation.height < 0 { model.code.dismissBanner() } })
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { review() }
        .onAppear {
            AccessibilityNotification.Announcement(String(localized: "\(ask.sessionTitle) needs you")).post()
        }
    }

    private func review() {
        model.code.dismissBanner()
        model.reviewHere(ask)
    }

    /// The command for an approval, the question for a question, the plan's title for a plan.
    private var detail: String {
        switch ask.kind {
        case .permission:
            if let i = ask.input, i.kind == .command { return CodeWords.ltr(CodeWords.revealHidden(i.text.split(separator: "\n").first.map(String.init) ?? i.text)) }
            return ask.summary ?? ask.what
        case .question: return ask.questions.first?.question ?? ask.what
        case .plan: return ask.summary ?? ask.what
        }
    }
}

struct NoticeLine: View {
    let text: String
    @Environment(AppModel.self) private var model
    @Environment(\.palette) private var palette

    var body: some View {
        HStack {
            Text(LocalizedStringKey(text)).font(Tok.sans(13)).foregroundStyle(palette.text)
            Spacer()
            Button { model.notice = nil } label: { Icon(name: "xmark", size: 12).foregroundStyle(palette.quiet) }
                .accessibilityLabel("Dismiss")
        }
        .padding(.horizontal, 12).padding(.vertical, 8).glass()
        .task(id: text) {
            try? await Task.sleep(for: .seconds(6))
            if model.notice == text { model.notice = nil }
        }
    }
}

/// Five modes and the Keys key (PRD section 7; PRD-code section 14, call 2). A rail on the trailing edge in landscape.
struct ModeBar: View {
    var vertical: Bool
    @Environment(AppModel.self) private var model
    @Environment(\.palette) private var palette

    var body: some View {
        let layout = vertical ? AnyLayout(VStackLayout(spacing: 2)) : AnyLayout(HStackLayout(spacing: 2))
        layout {
            ForEach(model.barModes) { m in
                item(icon: m.icon, label: m.label, on: model.mode == m) {
                    withAnimation(Tok.feedback) { model.mode = m }
                }
            }
            Rectangle().fill(palette.line).frame(width: vertical ? nil : 1, height: vertical ? 1 : nil).padding(vertical ? .horizontal : .vertical, 8)
            item(icon: "keyboard", label: String(localized: "Keys"), on: model.keyboardOpen) {
                // In an open Code session the keyboard is for the session: its reply, its terminal, or its terminal
                // app at the Mac; the session view decides which (Hatim, 2026-11-10: typing there went to the Mac
                // unseen).
                if model.mode == .code, model.code.openRef != nil, !model.keyboardOpen {
                    model.code.keysRequest += 1
                    return
                }
                model.keyboardOpen.toggle()
                if !model.keyboardOpen, let f = model.connection?.focus { KeyboardBridge.userClosed(f) }
            }
        }
        .padding(4)
        .frame(width: vertical ? 64 : nil, height: vertical ? nil : 64)
        .glass()
    }

    private func item(icon: String, label: String, on: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 4) {
                Icon(name: icon, size: 21)
                Text(label).textCase(.uppercase).font(Tok.sans(9.5, medium: true, fixed: true)).tracking(1)
            }
            .foregroundStyle(on ? palette.onAccent : palette.head)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(RoundedRectangle(cornerRadius: Tok.corner).fill(on ? palette.accent : .clear))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
        .accessibilityAddTraits(on ? .isSelected : [])
    }
}

/// Switch between paired Macs, pair another, or forget one (PRD PAIR-8).
struct MacSwitcher: View {
    @Environment(AppModel.self) private var model
    @Environment(\.palette) private var palette
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ZStack {
            WeaveBackground().ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    Text("Macs").font(Tok.serif(34)).foregroundStyle(palette.head).padding(.top, 24)
                    ForEach(model.macs) { mac in
                        Row(icon: "desktopcomputer", title: "\(mac.name)",
                            subtitle: model.connection?.mac.hostID == mac.hostID ? "In use" : "Paired \(mac.pairedAt.formatted(date: .abbreviated, time: .omitted))") {
                            model.select(mac)
                            dismiss()
                        }
                        .contextMenu { Button("Forget this Mac", role: .destructive) { model.forget(mac) } }
                    }
                    Row(icon: "qrcode.viewfinder", title: "Pair another Mac", subtitle: "Scan its code") {
                        dismiss()
                        model.pairing = nil
                        model.onboarding = .scan
                        model.connection?.disconnect()
                        model.connection = nil
                    }
                    .padding(.top, 20)
                    if let c = model.connection, case .stopped(let why) = c.state {
                        Text(why).font(Tok.sans(13.5)).foregroundStyle(palette.text).padding(.top, 20)
                        Button("Connect again") { c.reconnectNow(); dismiss() }.buttonStyle(LoomButtonStyle()).padding(.top, 10)
                    }
                }
                .padding(.horizontal, 22)
            }
        }
    }
}

struct ScreenPlaceholder: View {
    @Environment(\.palette) private var palette
    var body: some View {
        VStack(spacing: 12) {
            Spacer()
            WeaveIndicator(lineWidth: 2).frame(width: 64)
            Text("Screen is on its way").font(Tok.serif(24)).foregroundStyle(palette.head)
            Text("It arrives in the next build. The pad and keys work now.").font(Tok.sans(14)).foregroundStyle(palette.text)
            Spacer()
        }
        .frame(maxWidth: .infinity)
    }
}
