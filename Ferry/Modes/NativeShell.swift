import SwiftUI
import FerryKit

extension AppModel {
    /// A transient question should leave the current view (including a live screen) mounted.
    func reviewHere(_ ask: CodeAsk) {
        if #available(iOS 26.0, *) {
            if keyboardOpen { closeKeys() }
            code.open(ask.id)
        } else {
            withAnimation(Tok.feedback) { mode = .code }
            code.openFromAsk(ask)
        }
    }

    func closeKeys() {
        keyboardOpen = false
        if let f = connection?.focus { KeyboardBridge.userClosed(f) }
    }

    var isPreviewing: Bool {
        #if DEBUG && targetEnvironment(simulator)
        CodeFixture.active && CodeFixture.env["FERRY_NATIVE_PREVIEW"] == "1"
        #else
        false
        #endif
    }
}

@available(iOS 26.0, *)
struct NativeShell: View {
    @Environment(AppModel.self) private var model
    @Environment(\.palette) private var palette
    @Environment(\.verticalSizeClass) private var size

    // Keep the selected item reachable even when launched by a shortcut from More.
    private var tabs: [Mode] {
        var list = model.barModes
        if !list.contains(model.mode), !list.isEmpty { list[list.count - 1] = model.mode }
        return list
    }

    var body: some View {
        @Bindable var model = model
        @Bindable var code = model.code
        Group {
            // Screen owns the display. A tab bar hidden with toolbar visibility alone
            // reappears on iOS 26 when the system keyboard is dismissed.
            if model.mode == .screen {
                stage(.screen)
            } else {
                TabView(selection: $model.mode) {
                    ForEach(tabs) { item in
                        Tab(item.label, systemImage: item.icon, value: item) {
                            if item == .screen {
                                Color.clear
                            } else {
                                stage(item)
                                    .toolbarVisibility(model.keyboardOpen || code.composing ? .hidden : .visible, for: .tabBar)
                            }
                        }
                    }
                }
                .tabViewStyle(.tabBarOnly)
            }
        }
        .tint(palette.head)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if model.keyboardOpen {
                KeyAccessory().padding(.top, 6).background(.regularMaterial)
                    .transition(.move(edge: .bottom))
            }
        }
        .sheet(isPresented: $code.cardOpen, onDismiss: { code.closed() }) {
            CodeCardSheet()
                .environment(\.palette, palette)
                .presentationDetents([.fraction(0.72), .large])
                .presentationDragIndicator(.visible)
                .presentationBackground(palette.raised)
        }
        .onChange(of: model.mode) { _, mode in
            if mode != .screen { code.inspectedReply = nil }
            // Type at Mac selects Pad and opens the keyboard in the same transaction.
            if mode != .pad && mode != .screen && model.keyboardOpen { model.closeKeys() }
        }
    }

    private func stage(_ item: Mode) -> some View {
        VStack(spacing: 0) {
            if let c = model.connection, case .lost(let why) = c.state {
                FailNotice(text: "\(why) \(String(localized: "Keys and clicks were released."))").padding(.horizontal)
            }
            if let n = model.notice { NoticeLine(text: n) }
            if item != .screen && item != .pad && item != .code && size != .compact {
                NativeHeader().padding(.horizontal).padding(.bottom, 6)
            }
            Group {
                switch item {
                case .pad: NativePad()
                case .screen: ScreenView()
                case .code: CodeView(nativeShell: true)
                case .media: MediaView().padding(.horizontal, 12)
                case .apps: AppsView().padding(.horizontal, 12)
                case .layouts: LayoutsView().padding(.horizontal, 12)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .overlay(alignment: .top) {
                if model.mode == item, let ask = model.code.banner, model.codeGrant.contains(.codeAnswer) {
                    CodeBanner(ask: ask).padding(.horizontal)
                        .transition(.move(edge: .top).combined(with: .opacity))
                }
            }
            .animation(Tok.brandCurve, value: model.code.banner?.id)
        }
        .background(WeaveBackground().ignoresSafeArea())
    }
}

@available(iOS 26.0, *)
struct NativeHeader: View {
    @Environment(AppModel.self) private var model
    @Environment(\.palette) private var palette
    @State private var about = false

    private var moreLabel: some View {
        Label("More", systemImage: "ellipsis").labelStyle(.iconOnly).frame(width: 28, height: 30)
    }

    var body: some View {
        GlassEffectContainer(spacing: 12) {
            HStack(spacing: 10) {
                Button {
                    if model.isPreviewing { about = true } else { model.showMacs = true }
                } label: {
                    HStack(spacing: 8) {
                        StatusDot(state: model.isPreviewing ? .good : model.connection?.dotState ?? .idle)
                        Text(model.isPreviewing ? String(localized: "Demo Mac") : model.connection?.welcome?.hostName ?? model.connection?.mac.name ?? "Mac")
                            .lineLimit(1).font(Tok.sans(15, medium: true))
                        if let word = model.connection?.statusWord {
                            Text(word).font(Tok.sans(12)).lineLimit(1)
                        } else { Image(systemName: "chevron.down").font(.caption2.bold()) }
                    }
                    .frame(minHeight: 30)
                }
                .buttonStyle(.glass)
                .alert("Demo Mac", isPresented: $about) { Button("Done") {} } message: {
                    Text("This simulator uses a sample desktop and sessions. Nothing is sent to a Mac.")
                }
                Spacer(minLength: 0)
                NativeAskButton()
                if model.isPreviewing {
                    Menu {
                        Button { model.mode = .pad } label: { Label("Pad", systemImage: Mode.pad.icon) }
                        Button { model.mode = .screen } label: { Label("Screen", systemImage: Mode.screen.icon) }
                        Button { model.mode = .code } label: { Label("Code", systemImage: Mode.code.icon) }
                    } label: { moreLabel }
                    .buttonStyle(.glass).buttonBorderShape(.circle)
                } else {
                    Button { model.showMore = true } label: { moreLabel }
                        .buttonStyle(.glass).buttonBorderShape(.circle)
                }
            }
        }
    }
}

@available(iOS 26.0, *)
struct NativeAskButton: View {
    @Environment(AppModel.self) private var model
    @Environment(\.palette) private var palette
    var body: some View {
        if model.codeGrant.contains(.codeAnswer), let ask = model.code.asks.first {
            Button {
                model.code.dismissBanner()
                model.reviewHere(ask)
            } label: {
                Label(model.code.asks.count.formatted(), systemImage: "bubble.left.and.exclamationmark.bubble.right")
                    .font(.subheadline.weight(.semibold)).frame(minHeight: 30)
                    .foregroundStyle(palette.onAccent)
            }
            .accessibilityLabel("Needs you")
            .accessibilityValue(model.code.asks.count.formatted())
            .buttonStyle(.glassProminent).tint(palette.accent)
        }
    }
}

@available(iOS 26.0, *)
struct NativePad: View {
    @Environment(AppModel.self) private var model
    @Environment(\.palette) private var palette
    @Environment(\.layoutDirection) private var direction
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shortcuts = false
    @State private var holdingClick = false
    @State private var used = UserDefaults.standard.bool(forKey: "padUsed")

    var body: some View {
        ZStack {
            RadialGradient(colors: [Tok.sage.opacity(0.23), .clear], center: .bottomTrailing,
                           startRadius: 0, endRadius: 440).ignoresSafeArea().allowsHitTesting(false)
            TrackpadRepresentable {
                if !used {
                    used = true
                    if !model.isPreviewing { UserDefaults.standard.set(true, forKey: "padUsed") }
                }
            }
            .accessibilityLabel("Trackpad")
            .accessibilityHint("Move one finger to move the pointer. Tap to click.")
            .environment(\.layoutDirection, .leftToRight)
            if (!used || model.isPreviewing) && !shortcuts && !model.keyboardOpen {
                VStack(spacing: 9) {
                    FerryMark().stroke(palette.head.opacity(0.58), style: StrokeStyle(lineWidth: 3, lineCap: .round))
                        .aspectRatio(FerryMark.aspect, contentMode: .fit).frame(width: 92).accessibilityHidden(true)
                    Text("Glide to move").font(Tok.serif(36)).foregroundStyle(palette.head)
                    Text("Tap to click. Two fingers scroll.").font(Tok.sans(16)).foregroundStyle(palette.text.opacity(0.78))
                }.multilineTextAlignment(.center).allowsHitTesting(false)
            }
            // While one finger holds Click, a second finger must still be able to drag.
            if shortcuts && !holdingClick {
                Color.clear.contentShape(Rectangle()).onTapGesture { shortcuts = false }
            }
            #if DEBUG && targetEnvironment(simulator)
            if model.isPreviewing { SampleCursor() }
            #endif
            if let c = model.connection, !c.canSendInput, c.state == .connected { InputBlockedNote(connection: c) }
        }
        .overlay(alignment: .top) {
            if !model.keyboardOpen { NativeHeader().padding(.horizontal).padding(.top, 6) }
        }
        .overlay(alignment: .trailing) {
            if !model.keyboardOpen {
                if shortcuts {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Text("Shortcuts").font(Tok.sans(17, medium: true))
                            Spacer()
                            Button { shortcuts = false } label: {
                                Label("Close", systemImage: "xmark").labelStyle(.iconOnly)
                            }.buttonStyle(.glass).buttonBorderShape(.circle)
                        }
                        Menu {
                            ForEach([("Copy", KeyCode.c), ("Paste", KeyCode.v), ("Undo", KeyCode.z), ("Select all", KeyCode.a)], id: \.1) { name, key in
                                Button(LocalizedStringKey(name)) {
                                    model.connection?.tap(key, modifiers: .command)
                                    shortcuts = false
                                }
                            }
                        } label: { Label("Edit", systemImage: "doc.on.doc").frame(maxWidth: .infinity) }
                            .buttonStyle(.glass).controlSize(.large)
                        Button { model.keyboardOpen = true } label: {
                            Label("Keyboard", systemImage: "keyboard").frame(maxWidth: .infinity)
                                .foregroundStyle(palette.onAccent)
                        }.buttonStyle(.glassProminent).controlSize(.large)
                        ModifierChips().environment(\.layoutDirection, .leftToRight)
                        if model.settings.clickButtons {
                            ClickButtons { holdingClick = $0 }.frame(height: 50).environment(\.layoutDirection, .leftToRight)
                        }
                    }
                    .padding(16).frame(width: 246)
                    .glassEffect(.regular, in: .rect(cornerRadius: 32))
                    .padding(.trailing, 14)
                    .transition(.move(edge: .trailing).combined(with: .opacity))
                } else {
                    Button { shortcuts = true } label: {
                        Image(systemName: "chevron.backward").font(.callout.bold()).frame(width: 20, height: 60)
                            .foregroundStyle(palette.onAccent)
                    }
                    .buttonStyle(.glassProminent).accessibilityLabel("Shortcuts")
                    .frame(width: 48, height: 84)
                    .simultaneousGesture(DragGesture(minimumDistance: 8).onEnded { value in
                        if (direction == .rightToLeft ? 1 : -1) * value.translation.width > 12 { shortcuts = true }
                    })
                    .accessibilityIdentifier("pad.shortcuts")
                }
            }
        }
        .overlay(alignment: .bottom) {
            if !model.keyboardOpen && !shortcuts {
                HStack {
                    if !StickyModifiers.shared.active.isEmpty { ModifierChips().environment(\.layoutDirection, .leftToRight) }
                    Spacer()
                    Button { model.keyboardOpen = true } label: { Label("Keys", systemImage: "keyboard") }
                        .buttonStyle(.glass).controlSize(.large).accessibilityIdentifier("pad.keys")
                }.padding(.horizontal, 22).padding(.bottom, 12)
            }
        }
        .onChange(of: model.keyboardOpen) { _, on in if on { shortcuts = false } }
        .animation(reduceMotion ? nil : .snappy, value: shortcuts)
    }
}
