import SwiftUI
import FerryKit

/// "Sends": a key, a combination, a sequence or a Ferry action (LAY-14).
struct ActionEditor: View {
    @Binding var action: ControlAction
    @State private var nextModifiers: ModifierKeys = []
    @State private var apps: [RunningApp] = []
    @State private var shortcuts: [ShortcutInfo] = []
    @State private var shortcutsNote: String?
    @State private var bundleID = ""
    @Environment(\.dismiss) private var dismiss
    @Environment(\.palette) private var palette

    enum Tab: Hashable { case key, combo, sequence, ferry }

    private var tab: Binding<Tab> {
        Binding(get: {
            switch action {
            case .key: .key
            case .combo: .combo
            case .sequence: .sequence
            case .ferry: .ferry
            }
        }, set: { t in
            let codes = action.keyCodes.isEmpty ? [KeyCode.space] : action.keyCodes
            switch t {
            case .key:
                if case .key = action { return }
                action = .key(FerryKit.KeyPress(codes[0]))
            case .combo:
                if case .combo = action { return }
                action = .combo(Array(codes.prefix(ControlAction.maxComboKeys)))
            case .sequence:
                if case .sequence = action { return }
                if case .key(let k) = action { action = .sequence([SequenceStep(k)]) } else { action = .sequence(codes.map { SequenceStep(FerryKit.KeyPress($0)) }) }
            case .ferry:
                if case .ferry = action { return }
                action = .ferry(.media(.playPause))
            }
        })
    }

    var body: some View {
        ZStack {
            WeaveBackground().ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    HStack {
                        Text("Sends").font(Tok.serif(28)).foregroundStyle(palette.head)
                        Spacer()
                        Button("Done") { dismiss() }.font(Tok.sans(15, medium: true)).foregroundStyle(palette.head)
                    }
                    .padding(.top, 22)
                    Segments(options: [(Tab.key, "Key"), (.combo, "Combination"), (.sequence, "Sequence"), (.ferry, "Ferry action")], selection: tab)
                    switch action {
                    case .key(let k): keyTab(k)
                    case .combo(let codes): comboTab(codes)
                    case .sequence(let steps): sequenceTab(steps)
                    case .ferry(let f): ferryTab(f)
                    }
                }
                .padding(.horizontal, 22).padding(.bottom, 30)
            }
        }
    }

    // MARK: Key

    @ViewBuilder private func keyTab(_ k: FerryKit.KeyPress) -> some View {
        Text("One key, with the modifiers held for it. Keys go by their place on the keyboard, so the layout works with any Mac input source.")
            .font(Tok.sans(13.5)).foregroundStyle(palette.text)
        HStack(spacing: 12) {
            Keycap(text: k.display, large: true)
            Spacer()
            ModifierToggles(modifiers: Binding(get: { k.modifiers }, set: { action = .key(FerryKit.KeyPress(k.code, modifiers: $0)) }))
        }
        KeyGrid(highlighted: [k.code]) { action = .key(FerryKit.KeyPress($0, modifiers: k.modifiers)) }
    }

    // MARK: Combination

    @ViewBuilder private func comboTab(_ codes: [UInt16]) -> some View {
        Text("Keys pressed together, in this order, and let go together. Tap a key to add it or take it out.")
            .font(Tok.sans(13.5)).foregroundStyle(palette.text)
        HStack(spacing: 6) {
            if codes.isEmpty {
                Text("No keys yet").font(Tok.sans(14)).foregroundStyle(palette.quiet)
            }
            ForEach(Array(codes.enumerated()), id: \.offset) { i, c in
                if i > 0 { Text("+").font(Tok.sans(15, fixed: true)).foregroundStyle(palette.quiet) }
                Keycap(text: KeyCode.label(for: c), large: true)
            }
            Spacer()
        }
        KeyGrid(highlighted: Set(codes)) { code in
            var list = codes
            if let i = list.firstIndex(of: code) { list.remove(at: i) } else if list.count < ControlAction.maxComboKeys { list.append(code) }
            action = .combo(list)
        }
    }

    // MARK: Sequence

    @ViewBuilder private func sequenceTab(_ steps: [SequenceStep]) -> some View {
        Text("Keys pressed one after another. Each waits its delay first. Tap keys below to add steps.")
            .font(Tok.sans(13.5)).foregroundStyle(palette.text)
        VStack(spacing: 0) {
            ForEach(Array(steps.enumerated()), id: \.offset) { i, step in
                HStack(spacing: 10) {
                    Text("\(i + 1)").font(Tok.serif(20, fixed: true)).foregroundStyle(palette.head).frame(width: 22)
                    Keycap(text: step.key.display)
                    Spacer()
                    Text("after").font(Tok.sans(12.5)).foregroundStyle(palette.quiet)
                    GridStepper(label: "", value: step.delayMs / 50, range: 0...(SequenceStep.maxDelayMs / 50)) { n in
                        var list = steps
                        list[i].delayMs = n * 50
                        action = .sequence(list)
                    }
                    Text("\(step.delayMs) ms").font(Tok.sans(12.5, medium: true, fixed: true)).monospacedDigit().foregroundStyle(palette.head).frame(width: 58, alignment: .trailing)
                    Button {
                        var list = steps
                        list.remove(at: i)
                        action = .sequence(list)
                    } label: { Icon(name: "minus.circle", size: 18).foregroundStyle(palette.head) }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Remove step \(i + 1)")
                }
                .frame(minHeight: 46)
                .overlay(alignment: .bottom) { Rectangle().fill(palette.line).frame(height: 1) }
            }
        }
        HStack {
            Text("Next step holds").font(Tok.sans(13.5)).foregroundStyle(palette.text)
            Spacer()
            ModifierToggles(modifiers: $nextModifiers)
        }
        KeyGrid { code in
            guard steps.count < ControlAction.maxSequenceSteps else { return }
            action = .sequence(steps + [SequenceStep(FerryKit.KeyPress(code, modifiers: nextModifiers), delayMs: steps.isEmpty ? 0 : 100)])
        }
    }

    // MARK: Ferry action

    @ViewBuilder private func ferryTab(_ current: FerryAction) -> some View {
        Text("Something Ferry does on the Mac. Restart and shut down stay in More, where they ask first.")
            .font(Tok.sans(13.5)).foregroundStyle(palette.text)
        VStack(spacing: 0) {
            ForEach(FerryAction.fixed, id: \.self) { f in
                actionRow(f, chosen: f == current)
            }
        }
        Eyebrow(text: "Open an app").padding(.top, 8)
        VStack(spacing: 0) {
            if case .openApp = current { actionRow(current, chosen: true) }
            ForEach(apps.filter { app in if case .openApp(let id, _) = current { app.bundleID != id } else { true } }) { app in
                actionRow(.openApp(bundleID: app.bundleID, name: app.name), chosen: false)
            }
            if apps.isEmpty {
                Text("Running apps appear here while the Mac is connected.").font(Tok.sans(13)).foregroundStyle(palette.quiet).padding(.vertical, 8)
            }
        }
        Eyebrow(text: "Run a Mac Shortcut").padding(.top, 8)
        VStack(spacing: 0) {
            ForEach(shortcuts) { s in
                actionRow(.shortcut(id: s.id, name: s.name), chosen: current == .shortcut(id: s.id, name: s.name))
            }
            if let shortcutsNote {
                Text(shortcutsNote).font(Tok.sans(13)).foregroundStyle(palette.quiet).padding(.vertical, 8)
            }
        }
        .task { await loadLists() }
    }

    private func actionRow(_ f: FerryAction, chosen: Bool) -> some View {
        Button { action = .ferry(f) } label: {
            HStack(spacing: 12) {
                Icon(name: f.symbol, size: 18).foregroundStyle(palette.head).frame(width: 32, height: 32)
                    .background(RoundedRectangle(cornerRadius: Tok.corner).fill(palette.isNight ? Tok.ink : Tok.tint1))
                Text(f.title).font(Tok.sans(15, medium: true)).foregroundStyle(palette.head)
                Spacer()
                if chosen { Icon(name: "checkmark", size: 16).foregroundStyle(palette.head) }
            }
            .frame(minHeight: 50)
            .overlay(alignment: .bottom) { Rectangle().fill(palette.line).frame(height: 1) }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(chosen ? .isSelected : [])
    }

    private func loadLists() async {
        guard let c = AppModel.shared.connection else {
            shortcutsNote = "Connect to the Mac to list its Shortcuts."
            return
        }
        if case .runningApps(let list)? = try? await c.run(.listRunningApps) {
            apps = list
            LayoutLibrary.shared.learn(list.map { ($0.bundleID, $0.name) })
        }
        do {
            if case .shortcuts(let list) = try await c.run(.listShortcuts) {
                shortcuts = list
                shortcutsNote = list.isEmpty ? "This Mac has no Shortcuts yet." : nil
            }
        } catch let f as CommandFailure {
            shortcutsNote = f.message
        } catch {
            shortcutsNote = "The Mac did not list its Shortcuts."
        }
    }
}

/// ⌃ ⌥ ⇧ ⌘ as caps that stay down when chosen.
struct ModifierToggles: View {
    @Binding var modifiers: ModifierKeys

    var body: some View {
        HStack(spacing: 5) {
            toggle("⌃", .control, "Control")
            toggle("⌥", .option, "Option")
            toggle("⇧", .shift, "Shift")
            toggle("⌘", .command, "Command")
        }
    }

    private func toggle(_ glyph: String, _ m: ModifierKeys, _ name: String) -> some View {
        let on = modifiers.contains(m)
        return Button {
            if on { modifiers.remove(m) } else { modifiers.insert(m) }
        } label: { Keycap(text: glyph, on: on) }
            .buttonStyle(.plain)
            .accessibilityLabel(name)
            .accessibilityAddTraits(on ? .isSelected : [])
    }
}

/// Every key Ferry knows by name, in groups, from FerryKit's key codes.
struct KeyGrid: View {
    var highlighted: Set<UInt16> = []
    let pick: (UInt16) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            ForEach(KeyCode.pickerGroups, id: \.name) { group in
                Eyebrow(text: "\(group.name)").padding(.top, 6)
                LazyVGrid(columns: [GridItem(.adaptive(minimum: group.codes.contains(KeyCode.rightShift) ? 70 : 46), spacing: 6)], spacing: 6) {
                    ForEach(group.codes, id: \.self) { code in
                        Button { pick(code) } label: {
                            Keycap(text: KeyCode.pickerLabel(for: code), on: highlighted.contains(code)).frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(KeyCode.spokenName(for: code))
                        .accessibilityAddTraits(highlighted.contains(code) ? .isSelected : [])
                    }
                }
            }
        }
    }
}

/// Picks one key, for a stick's direction.
struct KeyPickerSheet: View {
    let title: String
    let pick: (UInt16) -> Void
    @Environment(\.dismiss) private var dismiss
    @Environment(\.palette) private var palette

    var body: some View {
        ZStack {
            WeaveBackground().ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 8) {
                    Text(title).font(Tok.serif(28)).foregroundStyle(palette.head).padding(.top, 22)
                    KeyGrid { code in
                        pick(code)
                        dismiss()
                    }
                }
                .padding(.horizontal, 22).padding(.bottom, 30)
            }
        }
    }
}

/// "Opens with": the Mac apps that bring this layout up when they come to the front (LAY-18).
struct LinkedAppsSheet: View {
    @Binding var linked: [String]
    @State private var running: [RunningApp] = []
    @State private var typed = ""
    @State private var loaded = false
    @Environment(\.dismiss) private var dismiss
    @Environment(\.palette) private var palette

    var body: some View {
        ZStack {
            WeaveBackground().ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    HStack {
                        Text("Opens with").font(Tok.serif(28)).foregroundStyle(palette.head)
                        Spacer()
                        Button("Done") { dismiss() }.font(Tok.sans(15, medium: true)).foregroundStyle(palette.head)
                    }
                    .padding(.top, 22)
                    Text("This layout opens by itself when one of these apps comes to the front on the Mac.")
                        .font(Tok.sans(13.5)).foregroundStyle(palette.text).padding(.top, 6).padding(.bottom, 8)
                    ForEach(linked, id: \.self) { id in
                        row(id: id, name: LayoutLibrary.shared.appName(id), linkedNow: true)
                    }
                    let others = running.filter { !linked.contains($0.bundleID) }
                    if !others.isEmpty || !loaded {
                        Eyebrow(text: "Open on the Mac").padding(.top, 18).padding(.bottom, 4)
                    }
                    ForEach(others) { app in row(id: app.bundleID, name: app.name, linkedNow: false) }
                    if !loaded {
                        Text("Running apps appear here while the Mac is connected.").font(Tok.sans(13)).foregroundStyle(palette.quiet)
                    }
                    Eyebrow(text: "By bundle ID").padding(.top, 18)
                    HStack(spacing: 10) {
                        TextField("com.apple.iWork.Keynote", text: $typed)
                            .font(Tok.sans(15)).textInputAutocapitalization(.never).autocorrectionDisabled().keyboardType(.URL)
                            .submitLabel(.done).onSubmit(addTyped)
                        Button("Add", action: addTyped).font(Tok.sans(14, medium: true)).foregroundStyle(palette.head)
                            .disabled(!validTyped)
                    }
                    .frame(minHeight: 46)
                    .overlay(alignment: .bottom) { Rectangle().fill(palette.line).frame(height: 1) }
                }
                .padding(.horizontal, 22).padding(.bottom, 30)
            }
        }
        .task {
            guard let c = AppModel.shared.connection, case .runningApps(let list)? = try? await c.run(.listRunningApps) else { return }
            running = list
            loaded = true
            LayoutLibrary.shared.learn(list.map { ($0.bundleID, $0.name) })
        }
    }

    private var validTyped: Bool {
        let t = typed.trimmingCharacters(in: .whitespaces)
        return t.contains(".") && !t.contains(" ") && !linked.contains(t)
    }

    private func addTyped() {
        guard validTyped else { return }
        linked.append(typed.trimmingCharacters(in: .whitespaces))
        typed = ""
    }

    private func row(id: String, name: String, linkedNow: Bool) -> some View {
        Button {
            if linkedNow { linked.removeAll { $0 == id } } else if linked.count < FerryLayout.maxLinkedApps { linked.append(id) }
        } label: {
            HStack(spacing: 12) {
                AppIcon(bundleID: id).frame(width: 32, height: 32)
                VStack(alignment: .leading, spacing: 2) {
                    Text(name).font(Tok.sans(15, medium: true)).foregroundStyle(palette.head)
                    Text(id).font(.system(size: 11.5, design: .monospaced)).foregroundStyle(palette.quiet).lineLimit(1)
                }
                Spacer()
                Icon(name: linkedNow ? "minus.circle" : "plus.circle", size: 18).foregroundStyle(palette.head)
            }
            .frame(minHeight: 54)
            .overlay(alignment: .bottom) { Rectangle().fill(palette.line).frame(height: 1) }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(linkedNow ? "Unlink \(name)" : "Link \(name)")
    }
}
