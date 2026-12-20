import SwiftUI
import UIKit
import FerryKit

/// The keyboard (PRD 6.4): the iOS keyboard typing into the Mac through the typing shadow. The Mac keys and
/// shortcuts above it (`KeyAccessory`) are part of the main layout, not an input accessory view.
struct KeyboardBridge: UIViewRepresentable {
    @Environment(AppModel.self) private var model
    @Environment(\.palette) private var palette

    func makeUIView(context: Context) -> FerryTextView {
        let v = FerryTextView()
        v.configure(settings: model.settings, palette: palette)
        DispatchQueue.main.async { _ = v.becomeFirstResponder() }
        return v
    }

    func updateUIView(_ v: FerryTextView, context: Context) {
        let resets = model.connection?.epochResets ?? 0
        let epoch = model.connection?.typingEpoch ?? 0
        if resets != v.seenResets {
            v.seenResets = resets
            v.resetShadow(epoch: epoch)
        }
        v.limitToWord = model.connection?.focus == nil
        if !v.isFirstResponder { DispatchQueue.main.async { _ = v.becomeFirstResponder() } }
    }

    static func dismantleUIView(_ v: FerryTextView, coordinator: ()) {
        v.resignFirstResponder()
        AppModel.shared.typedEcho = ""
    }

    // MARK: Follow focus (PRD KEY-4)

    @MainActor private static var suppressedField: String?
    @MainActor private static var autoOpened = false

    @MainActor static func focusChanged(_ field: FocusedField?) {
        let m = AppModel.shared
        guard m.settings.followFocus == .automatic else { return }
        if let f = field {
            guard f.id != suppressedField, !m.settings.followFocusOffApps.contains(f.appBundleID) else { return }
            // Someone at the Mac moved the focus themselves; the phone stays out of their way.
            if let c = m.connection, Date().timeIntervalSince(c.lastLocalInput) < 3 { return }
            suppressedField = nil
            guard m.mode == .pad || m.mode == .screen, m.connection?.canSendInput == true,
                  !m.keyboardOpen, !m.code.cardOpen, !m.showMore, !m.showMacs,
                  m.code.inspectedReply == nil else { return }
            m.keyboardOpen = true
            autoOpened = true
        } else {
            suppressedField = nil
            if autoOpened { m.keyboardOpen = false }
            autoOpened = false
        }
    }

    /// Whether Ask mode should offer the keyboard for this field (PRD KEY-4).
    @MainActor static func offers(_ field: FocusedField) -> Bool {
        let m = AppModel.shared
        return m.settings.followFocus == .ask && field.id != suppressedField && !m.settings.followFocusOffApps.contains(field.appBundleID)
    }

    @MainActor static func userClosed(_ field: FocusedField) {
        suppressedField = field.id
        autoOpened = false
        AppModel.shared.connection?.perform(.keyboardClosed(fieldID: field.id))
    }
}

/// A text view that is never seen: it holds exactly what Ferry typed in this epoch.
final class FerryTextView: UITextView, UITextViewDelegate {
    private var shadow = TypingShadow()
    var seenResets = -1
    var limitToWord = false { didSet { shadow.limitToCurrentWord = limitToWord } }
    private var inDelete = false

    func configure(settings: InputSettings, palette: Palette) {
        delegate = self
        autocorrectionType = settings.autocorrect ? .yes : .no
        autocapitalizationType = settings.autocorrect ? .sentences : .none
        spellCheckingType = settings.autocorrect ? .yes : .no
        smartQuotesType = .no
        smartDashesType = .no
        smartInsertDeleteType = .no
        keyboardAppearance = palette.isNight ? .dark : .light
        backgroundColor = .clear
        textColor = .clear
        tintColor = .clear
        // No input accessory view: a SwiftUI host inside the keyboard made the keyboard's space come out about one
        // accessory too tall on the iPhone (not in the simulator), lifting the click buttons far above the keys.
    }

    private var connection: MacConnection? { AppModel.shared.connection }

    func resetShadow(epoch: UInt32) {
        shadow.reset(epoch: epoch)
        if !text.isEmpty, markedTextRange == nil { text = "" }
        echo()
    }

    /// After a Return or Tab the Mac's caret has moved on; start fresh locally.
    private func localReset() {
        shadow.reset(epoch: shadow.epoch)
        text = ""
    }

    /// What this view holds is what the Mac received since the last reset: shown above the Mac keys.
    private func echo() {
        if AppModel.shared.typedEcho != text { AppModel.shared.typedEcho = text }
    }

    func textViewDidChange(_ textView: UITextView) {
        defer { echo() }
        guard !inDelete, markedTextRange == nil else { return }
        let edits = shadow.update(to: text)
        for e in edits {
            #if DEBUG && targetEnvironment(simulator)
            if AppModel.shared.isPreviewing { SampleMac.shared.edit(delete: e.delete, insert: e.insert) }
            #endif
            connection?.send(e.inputEvent)
        }
        if let last = text.last, last == "\n" || last == "\t" { localReset() }
    }

    override func deleteBackward() {
        // An explicit backspace always goes through as the Delete key, even with nothing typed here.
        let before = text.count
        inDelete = true
        super.deleteBackward()
        inDelete = false
        if markedTextRange != nil { return }
        let removed = max(1, before - text.count)
        #if DEBUG && targetEnvironment(simulator)
        if AppModel.shared.isPreviewing { SampleMac.shared.edit(delete: removed, insert: "") }
        #endif
        for _ in 0..<removed { connection?.tap(KeyCode.delete) }
        shadow.adopt(text)
        echo()
    }
}

/// Mac keys in pages, and the shortcut strip, above the iOS keyboard (PRD KEY-3, KEY-5). Sits at the bottom of the
/// main layout while the keyboard is open, so it rests on the keyboard's top edge.
struct KeyAccessory: View {
    @Environment(AppModel.self) private var model
    @Environment(\.palette) private var palette
    @State private var mods = StickyModifiers.shared
    @State private var page = 0

    private let keysPage: [(String, UInt16)] = [
        ("esc", KeyCode.escape), ("tab", KeyCode.tab), ("←", KeyCode.left), ("↑", KeyCode.up), ("↓", KeyCode.down),
        ("→", KeyCode.right), ("⌦", KeyCode.forwardDelete), ("return", KeyCode.returnKey),
    ]
    private var functionPage: [(String, UInt16)] {
        KeyCode.functionKeys.enumerated().map { ("F\($0.offset + 1)", $0.element) } +
            [("home", KeyCode.home), ("end", KeyCode.end), ("pg up", KeyCode.pageUp), ("pg dn", KeyCode.pageDown)]
    }
    private let shortcuts: [(LocalizedStringKey, String, UInt16, ModifierKeys)] = [
        ("Copy", "⌘C", KeyCode.c, .command), ("Paste", "⌘V", KeyCode.v, .command), ("Cut", "⌘X", KeyCode.x, .command),
        ("Undo", "⌘Z", KeyCode.z, .command), ("Redo", "⇧⌘Z", KeyCode.z, [.command, .shift]),
        ("Select all", "⌘A", KeyCode.a, .command), ("Find", "⌘F", KeyCode.f, .command),
        ("Spotlight", "⌘ space", KeyCode.space, .command), ("New tab", "⌘T", KeyCode.t, .command),
        ("Close", "⌘W", KeyCode.w, .command), ("Quit app", "⌘Q", KeyCode.q, .command),
        ("Screenshot", "⇧⌘5", KeyCode.five, [.command, .shift]),
    ]

    var body: some View {
        VStack(spacing: 6) {
            HStack(spacing: 8) {
                if let f = model.connection?.focus {
                    Menu {
                        let paste = model.settings.pasteApps.contains(f.appBundleID)
                        Button(paste ? "Type into \(f.appName) normally" : "Paste into \(f.appName) instead of typing") {
                            if paste { model.settings.pasteApps.removeAll { $0 == f.appBundleID } } else { model.settings.pasteApps.append(f.appBundleID) }
                        }
                        Button("Do not open the keyboard for \(f.appName)") {
                            model.settings.followFocusOffApps.append(f.appBundleID)
                            KeyboardBridge.userClosed(f)
                            model.keyboardOpen = false
                        }
                    } label: {
                        if let e = echoText {
                            echoLine(app: f.appName, e)
                        } else {
                            Text("Typing into ").font(Tok.sans(12.5, fixed: true)).foregroundStyle(palette.text)
                                + Text(f.appName).font(Tok.sans(12.5, medium: true, fixed: true)).foregroundStyle(palette.head)
                                + Text(f.label.isEmpty ? "" : " · \(f.label)").font(Tok.sans(12.5, fixed: true)).foregroundStyle(palette.text)
                        }
                    }
                } else if let e = echoText {
                    echoLine(app: model.connection?.frontApp?.name, e)
                } else if let app = model.connection?.frontApp {
                    Text("Typing into \(app.name)").font(Tok.sans(12.5, fixed: true)).foregroundStyle(palette.text)
                }
                Spacer()
                Button {
                    if let f = model.connection?.focus { KeyboardBridge.userClosed(f) }
                    model.keyboardOpen = false
                } label: {
                    if #available(iOS 26.0, *) {
                        Text("Done").font(.subheadline.weight(.semibold)).foregroundStyle(palette.head)
                            .frame(minWidth: 50, minHeight: 36).contentShape(Rectangle())
                    } else {
                        Text("Done").font(Tok.sans(13, medium: true, fixed: true)).foregroundStyle(palette.head)
                    }
                }
                .accessibilityLabel("Close the keyboard")
            }
            .padding(.horizontal, 12)
            if #available(iOS 26.0, *) {
                HStack(spacing: 8) {
                    Menu {
                        ForEach(Array(shortcuts.enumerated()), id: \.offset) { _, item in
                            Button {
                                model.connection?.tap(item.2, modifiers: item.3.union(mods.consume()))
                            } label: {
                                Text(item.0)
                                Text(verbatim: item.1)
                            }
                        }
                    } label: {
                        Label("Shortcuts", systemImage: "ellipsis").labelStyle(.iconOnly).frame(width: 28, height: 30)
                    }
                    .buttonStyle(.glass).buttonBorderShape(.circle)
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 6) { macKeys }.padding(.trailing, 12)
                    }
                }
                .padding(.leading, 12)
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) { macKeys }.padding(.horizontal, 12)
                }
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        ForEach(Array(shortcuts.enumerated()), id: \.offset) { _, item in
                            let (name, hint, code, m) = item
                            Button {
                                model.connection?.tap(code, modifiers: m.union(mods.consume()))
                                UIImpactFeedbackGenerator(style: .light).impactOccurred()
                            } label: {
                                HStack(spacing: 6) {
                                    Text(name).font(Tok.sans(12.5, medium: true, fixed: true)).foregroundStyle(palette.head)
                                    Text(hint).font(.system(size: 11, weight: .medium)).foregroundStyle(palette.quiet)
                                }
                                .padding(.horizontal, 11).frame(height: 32).glass()
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(name)
                        }
                    }
                    .padding(.horizontal, 12)
                }
            }
        }
        .padding(.vertical, 6)
        .frame(height: accessoryHeight)
        // In the app's own window a scroll would otherwise dismiss the keyboard (scrollable content does, since iOS 16).
        .scrollDismissesKeyboard(.never)
        // Mac keys stay in keyboard order in every language.
        .environment(\.layoutDirection, .leftToRight)
    }

    private var accessoryHeight: CGFloat {
        if #available(iOS 26.0, *) { return 98 }
        return 116
    }

    @ViewBuilder private var macKeys: some View {
        Button { page = 1 - page } label: {
            cap(page == 0 ? "fn" : "keys", active: false, wide: true)
        }.buttonStyle(.plain).accessibilityLabel(page == 0 ? "Function keys" : "Keys")
        if page == 0 {
            modifier("⌘", .command, "Command"); modifier("⌥", .option, "Option")
            modifier("⌃", .control, "Control"); modifier("⇧", .shift, "Shift")
            ForEach(keysPage, id: \.1) { label, code in key(label, code) }
        } else {
            ForEach(functionPage, id: \.1) { label, code in key(label, code) }
        }
    }

    /// What was typed since the last Return, so typing at the Mac is never blind. Only for a field the Mac reported:
    /// it never reports a password field (FocusWatcher), so a password is never shown here.
    private var echoText: String? {
        let t = model.typedEcho.trimmingCharacters(in: .newlines)
        guard !t.isEmpty else { return nil }
        #if DEBUG
        if CodeFixture.active { return t }
        #endif
        return model.connection?.focus != nil ? t : nil
    }

    /// `iTerm  please rerun the tests▏`: the newest characters stay in view.
    private func echoLine(app: String?, _ text: String) -> some View {
        HStack(spacing: 7) {
            if let app { Text(verbatim: app).font(Tok.sans(12.5, fixed: true)).foregroundStyle(palette.quiet).lineLimit(1).layoutPriority(1) }
            Text(verbatim: text).font(Tok.sans(14.5, fixed: true)).foregroundStyle(palette.head)
                .lineLimit(1).truncationMode(.head)
            Rectangle().fill(palette.head).frame(width: 1.5, height: 17)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Typed at the Mac: \(text)"))
    }

    private func cap(_ label: String, active: Bool, wide: Bool = false, locked: Bool = false) -> some View {
        // Mac key symbols come from the system font; Thmanyah has no glyphs for them.
        let symbolic = label.unicodeScalars.allSatisfy { "⌘⌥⌃⇧←↑↓→⌦⇥⎋".unicodeScalars.contains($0) }
        let radius: CGFloat
        if #available(iOS 26.0, *) { radius = 22 } else { radius = Tok.corner }
        return Text(label).font(symbolic ? .system(size: 15, weight: .medium) : Tok.sans(14, medium: true, fixed: true))
            .frame(minWidth: wide ? 52 : 38).frame(height: 34).padding(.horizontal, 4)
            .foregroundStyle(active ? palette.onAccent : palette.head)
            .background(RoundedRectangle(cornerRadius: radius).fill(active ? palette.accent : palette.cap))
            .overlay(RoundedRectangle(cornerRadius: radius).stroke(locked ? palette.head : palette.capEdge, lineWidth: locked ? 2 : 1))
    }

    private func key(_ label: String, _ code: UInt16) -> some View {
        Button {
            model.connection?.tap(code, modifiers: mods.consume())
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
        } label: { cap(label, active: false, wide: label.count > 2) }
        .buttonStyle(.plain)
        .accessibilityLabel(KeyCode.label(for: code))
    }

    private func modifier(_ glyph: String, _ m: ModifierKeys, _ name: String) -> some View {
        let s = mods.state(m)
        return Button { mods.tap(m) } label: { cap(glyph, active: s > 0, locked: s == 2) }
            .buttonStyle(.plain)
            .accessibilityLabel(name)
            .accessibilityValue(s == 2 ? "Locked" : s == 1 ? "Next key" : "Off")
    }
}
