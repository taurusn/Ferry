import SwiftUI
import FerryKit

/// The inspector for the selected control, or for the layout itself (PRD screen 11).
struct InspectorPanel: View {
    @Bindable var model: LayoutEditorModel
    let landscape: Bool
    @Environment(\.palette) private var palette

    var body: some View {
        let shape = landscape
            ? UnevenRoundedRectangle(topLeadingRadius: 14, bottomLeadingRadius: 14)
            : UnevenRoundedRectangle(topLeadingRadius: 14, topTrailingRadius: 14)
        VStack(spacing: 0) {
            Button { model.inspectorCollapsed.toggle() } label: {
                Capsule().fill(Tok.tint3).frame(width: 36, height: 5)
                    .frame(maxWidth: .infinity).frame(height: 22).contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(model.inspectorCollapsed ? "Show the inspector" : "Fold the inspector away")
            if model.inspectorCollapsed {
                HStack {
                    Eyebrow(text: model.showLayoutSettings ? "Layout" : "\(model.selected?.kind.type.name ?? "")")
                    Text(model.showLayoutSettings ? model.layout.name : model.selected?.label ?? "")
                        .font(Tok.sans(14, medium: true)).foregroundStyle(palette.head).lineLimit(1)
                    Spacer()
                }
                .padding(.horizontal, 22)
                Spacer(minLength: 0)
            } else {
                ScrollView {
                    Group {
                        if model.showLayoutSettings {
                            LayoutSettingsForm(model: model)
                        } else if let c = model.selected {
                            ControlInspector(model: model, control: c)
                        }
                    }
                    .padding(.horizontal, 22).padding(.bottom, 24)
                }
                .scrollDismissesKeyboard(.interactively)
            }
        }
        .background(shape.fill(palette.raised))
        .overlay(shape.stroke(palette.line, lineWidth: 1))
        .shadow(color: Tok.ink.opacity(0.22), radius: 15, y: -6)
        .ignoresSafeArea(edges: landscape ? [.trailing, .bottom] : .bottom)
    }
}

// MARK: - Control

struct ControlInspector: View {
    @Bindable var model: LayoutEditorModel
    let control: Control
    @State private var editingAction = false
    @State private var pickingKey: StickDirection?
    @Environment(\.palette) private var palette

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Eyebrow(text: "\(control.kind.type.name)")
            TextField("Label", text: model.field(\.label, key: "label", default: ""))
                .font(Tok.serif(24)).foregroundStyle(palette.head).padding(.top, 2)
                .submitLabel(.done)
            if model.locked {
                Text("This layout is locked. Unlock it in the layout's settings to edit.")
                    .font(Tok.sans(13)).foregroundStyle(palette.text).padding(.top, 6)
            }
            Group {
                kindFields
                InspectorField("Icon") {
                    HStack(spacing: 8) {
                        if let i = control.icon, UIImage(systemName: i) != nil { Icon(name: i, size: 16).foregroundStyle(palette.head) }
                        TextField("SF Symbol name", text: iconBinding)
                            .font(Tok.sans(14)).multilineTextAlignment(.trailing)
                            .textInputAutocapitalization(.never).autocorrectionDisabled()
                            .frame(maxWidth: 170)
                    }
                }
                InspectorField("Position") {
                    HStack(spacing: 10) {
                        GridStepper(label: "X", value: cells(\.x, model.grid.x), range: 0...cells(1 - control.frame.width, model.grid.x)) { set(\.x, $0, model.grid.x) }
                        GridStepper(label: "Y", value: cells(\.y, model.grid.y), range: 0...cells(1 - control.frame.height, model.grid.y)) { set(\.y, $0, model.grid.y) }
                    }
                }
                InspectorField("Size") {
                    HStack(spacing: 10) {
                        GridStepper(label: "W", value: cells(\.width, model.grid.x), range: 1...cells(1, model.grid.x)) { set(\.width, $0, model.grid.x) }
                        GridStepper(label: "H", value: cells(\.height, model.grid.y), range: 1...cells(1, model.grid.y)) { set(\.height, $0, model.grid.y) }
                    }
                }
                HStack(spacing: 10) {
                    Button { model.duplicateSelected() } label: { Label("Duplicate", systemImage: "plus.square.on.square") }
                        .buttonStyle(LoomButtonStyle(kind: .line, height: 42))
                    Button(role: .destructive) { model.deleteSelected() } label: { Label("Delete", systemImage: "trash") }
                        .buttonStyle(LoomButtonStyle(kind: .quiet, height: 42))
                }
                .padding(.top, 16)
            }
            .disabled(model.locked)
        }
        .sheet(isPresented: $editingAction) {
            ActionEditor(action: model.button(\.action, key: "action", default: .key(FerryKit.KeyPress(KeyCode.space))))
                .environment(\.palette, palette)
                .presentationDetents([.large])
        }
        .sheet(item: $pickingKey) { dir in
            KeyPickerSheet(title: "\(dir.name) key") { code in
                model.updateSelected(nil) { c in
                    guard var s = c.stickConfig else { return }
                    switch dir {
                    case .up: s.keys.up = code
                    case .left: s.keys.left = code
                    case .down: s.keys.down = code
                    case .right: s.keys.right = code
                    }
                    c.stickConfig = s
                }
            }
            .environment(\.palette, palette)
            .presentationDetents([.medium, .large])
        }
    }

    private var iconBinding: Binding<String> {
        Binding(get: { control.icon ?? "" },
                set: { v in model.updateSelected("icon") { $0.icon = v.isEmpty ? nil : v } })
    }

    // Grid cells for position and size (LAY-7).
    private func cells(_ kp: KeyPath<NormalizedFrame, Double>, _ step: Double) -> Int { cells(control.frame[keyPath: kp], step) }
    private func cells(_ v: Double, _ step: Double) -> Int { max(Int((v / step).rounded()), 0) }

    private func set(_ kp: WritableKeyPath<NormalizedFrame, Double>, _ n: Int, _ step: Double) {
        model.updateSelected(nil) { c in
            var f = c.frame
            f[keyPath: kp] = Double(n) * step
            if kp == \NormalizedFrame.width { f.width = min(f.width, 1); f.x = min(f.x, 1 - f.width) }
            if kp == \NormalizedFrame.height { f.height = min(f.height, 1); f.y = min(f.y, 1 - f.height) }
            c.frame = f.clamped()
        }
    }

    @ViewBuilder private var kindFields: some View {
        switch control.kind {
        case .button(let b):
            InspectorField("Sends") {
                Button { editingAction = true } label: {
                    HStack(spacing: 6) {
                        ActionCaps(action: b.action)
                        Icon(name: "chevron.right", size: 12).foregroundStyle(palette.quiet)
                    }
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Sends \(b.action.summaryForSpeech)")
            }
            InspectorField("Repeat while held", note: b.repeatWhileHeld ? "Held like a real key. The Mac repeats it." : "One press each time it is touched.") {
                Toggle("", isOn: model.button(\.repeatWhileHeld, key: nil, default: true)).labelsHidden()
            }
        case .joystick(let s):
            stickFields(s, tilt: false)
        case .tiltStick(let s):
            stickFields(s, tilt: true)
        case .touchRegion(let t):
            InspectorField("Mode", note: t.mode == .relative ? "Raw deltas for games and 3D apps." : "The region maps onto the whole Mac display.") {
                Segments(options: PointerMode.allCases.map { ($0, $0.name) }, selection: model.touch(\.mode, key: nil, default: .relative))
            }
            if t.mode == .relative {
                InspectorField("Speed") {
                    ValueSlider(value: model.touch(\.speed, key: "speed", default: 1.5), range: 0.3...5, text: String(format: "%.1f×", t.speed))
                }
            }
            InspectorField("Tap to click") {
                Toggle("", isOn: model.touch(\.tapClicks, key: nil, default: false)).labelsHidden()
            }
        case .clickRegion(let c):
            InspectorField("Button") {
                Segments(options: ClickButton.allCases.map { ($0, $0.name) }, selection: model.click(\.button, key: nil, default: .left))
            }
            InspectorField(c.button == .combined ? "Tap" : "Press", note: c.button == .combined ? "Hold half a second for a right click." : nil) {
                let presses = c.button == .combined ? [ClickPress.single, .double, .triple] : ClickPress.allCases
                Segments(options: presses.map { ($0, $0 == .long ? "Long" : $0.name) }, selection: model.click(\.press, key: nil, default: .single))
            }
        case .scrollRegion(let s):
            InspectorField("Direction") {
                Segments(options: ScrollAxis.allCases.map { ($0, $0.name) }, selection: model.scroll(\.axis, key: nil, default: .vertical))
            }
            InspectorField("Speed") {
                ValueSlider(value: model.scroll(\.speed, key: "speed", default: 1.4), range: 0.3...4, text: String(format: "%.1f×", s.speed))
            }
        case .slider(let s):
            InspectorField("Controls", note: s.binding == .volume ? "Sets the Mac's volume." : "Springs back to the middle when you let go.") {
                Segments(options: SliderBinding.allCases.map { ($0, $0.name) }, selection: model.slider(\.binding, key: nil, default: .volume))
            }
        }
    }

    @ViewBuilder private func stickFields(_ s: StickConfig, tilt: Bool) -> some View {
        InspectorField("Drives") {
            Segments(options: StickDrive.allCases.map { ($0, $0.name) }, selection: model.stick(\.drives, key: nil, default: .keys))
        }
        if s.drives == .keys {
            InspectorField("Keys") {
                HStack(spacing: 6) {
                    ForEach(StickDirection.allCases) { d in
                        Button { pickingKey = d } label: { Keycap(text: KeyCode.label(for: s.keys.code(d))) }
                            .buttonStyle(.plain)
                            .accessibilityLabel("\(d.name) key, \(KeyCode.spokenName(for: s.keys.code(d)))")
                    }
                    Menu {
                        Button("W A S D") { setKeys(.wasd) }
                        Button("Arrow keys") { setKeys(.arrows) }
                    } label: { Icon(name: "ellipsis", size: 16).foregroundStyle(palette.head).frame(width: 30, height: 28) }
                        .accessibilityLabel("Key presets")
                }
            }
            InspectorField("Directions", note: s.directions == .eight ? "Diagonals hold two keys." : "One key at a time.") {
                Segments(options: StickDirections.allCases.map { ($0, $0.name) }, selection: model.stick(\.directions, key: nil, default: .eight))
            }
        } else {
            InspectorField("Speed") {
                ValueSlider(value: model.stick(\.pointerSpeed, key: "speed", default: 1), range: 0.2...4, text: String(format: "%.1f×", s.pointerSpeed))
            }
        }
        InspectorField("Dead zone") {
            ValueSlider(value: model.stick(\.deadZone, key: "deadZone", default: 0.2), range: 0...0.8, text: "\(Int((s.deadZone * 100).rounded()))%")
        }
        if tilt {
            InspectorField("Sensitivity", note: "Full travel at \(Int(s.fullTiltDegrees.rounded())) degrees of tilt. Touch the stick while playing to recentre.") {
                ValueSlider(value: model.stick(\.sensitivity, key: "sensitivity", default: 0.5), range: 0...1, text: "\(Int((s.sensitivity * 100).rounded()))%")
            }
        }
    }

    private func setKeys(_ k: StickKeys) {
        model.updateSelected(nil) { c in
            guard var s = c.stickConfig else { return }
            s.keys = k
            c.stickConfig = s
        }
    }
}

extension StickDirection {
    var name: String {
        switch self {
        case .up: "Up"
        case .left: "Left"
        case .down: "Down"
        case .right: "Right"
        }
    }
}

// MARK: - Layout

struct LayoutSettingsForm: View {
    @Bindable var model: LayoutEditorModel
    @State private var pickingApps = false
    @Environment(\.palette) private var palette

    var body: some View {
        let l = model.layout
        VStack(alignment: .leading, spacing: 0) {
            Eyebrow(text: "Layout")
            TextField("Name", text: model.setting(\.name, key: "name"))
                .font(Tok.serif(24)).foregroundStyle(palette.head).padding(.top, 2)
                .submitLabel(.done)
                .disabled(l.locked)
            Group {
                InspectorField("Background") {
                    HStack(spacing: 8) {
                        ForEach(LayoutBackground.allCases, id: \.self) { b in
                            Button { model.edit { $0.background = b } } label: {
                                RoundedRectangle(cornerRadius: Tok.corner).fill(LayoutTheme(background: b).ground)
                                    .frame(width: 28, height: 28)
                                    .overlay(RoundedRectangle(cornerRadius: Tok.corner).stroke(l.background == b ? palette.head : palette.line, lineWidth: l.background == b ? 2 : 1))
                                    .padding(2)
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(b.name)
                            .accessibilityAddTraits(l.background == b ? .isSelected : [])
                        }
                    }
                }
                InspectorField("Orientation") {
                    Segments(options: LayoutOrientation.allCases.map { ($0, $0.name) },
                             selection: Binding(get: { model.layout.orientation }, set: { o in
                                 model.edit { $0.orientation = o }
                                 LayoutStage.orient(o)
                             }))
                }
                InspectorField("Opens with", note: l.linkedApps.isEmpty ? "Link Mac apps and this layout opens by itself when one comes to the front." : nil) {
                    Button { pickingApps = true } label: {
                        HStack(spacing: 6) {
                            Text(l.linkedApps.isEmpty ? "No apps" : l.linkedApps.map { LayoutLibrary.shared.appName($0) }.joined(separator: ", "))
                                .font(Tok.sans(14, medium: true)).foregroundStyle(palette.head).lineLimit(1)
                            Icon(name: "chevron.right", size: 12).foregroundStyle(palette.quiet)
                        }
                    }
                    .buttonStyle(.plain)
                }
                InspectorField("Timer", note: "A running clock for talks while the layout plays.") {
                    Toggle("", isOn: model.setting(\.showsTimer, key: nil)).labelsHidden()
                }
                Eyebrow(text: "Exit button").padding(.top, 18)
                InspectorField("Size") {
                    ValueSlider(value: model.setting(\.exitButton.size, key: "exitSize"), range: ExitButtonSettings.sizeRange, text: "\(Int(l.exitButton.size)) pt")
                }
                InspectorField("Fades after") {
                    ValueSlider(value: model.setting(\.exitButton.fadeDelay, key: "exitFade"), range: ExitButtonSettings.fadeDelayRange, text: "\(Int(l.exitButton.fadeDelay)) s")
                }
                InspectorField("Resting opacity") {
                    ValueSlider(value: model.setting(\.exitButton.restingOpacity, key: "exitOpacity"), range: ExitButtonSettings.restingOpacityRange,
                                text: "\(Int((l.exitButton.restingOpacity * 100).rounded()))%")
                }
            }
            .disabled(l.locked)
            InspectorField("Lock layout", note: "A locked layout cannot be edited until you unlock it.") {
                Toggle("", isOn: model.setting(\.locked, key: nil)).labelsHidden()
            }
            .padding(.top, 10)
        }
        .sheet(isPresented: $pickingApps) {
            LinkedAppsSheet(linked: model.setting(\.linkedApps, key: nil))
                .environment(\.palette, palette)
                .presentationDetents([.medium, .large])
        }
    }
}

// MARK: - Pieces

/// A row in the inspector: the name on the left, the value on the right, a hairline below (sketch `.field`).
struct InspectorField<Value: View>: View {
    let title: String
    var note: String?
    @ViewBuilder var value: Value
    @Environment(\.palette) private var palette

    init(_ title: String, note: String? = nil, @ViewBuilder value: () -> Value) {
        self.title = title
        self.note = note
        self.value = value()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 12) {
                Text(title).font(Tok.sans(15)).foregroundStyle(palette.text).layoutPriority(1)
                Spacer(minLength: 8)
                value
            }
            .frame(minHeight: 46)
            if let note {
                Text(note).font(Tok.sans(12.5)).foregroundStyle(palette.text.opacity(0.8)).padding(.bottom, 8)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .overlay(alignment: .bottom) { Rectangle().fill(palette.line).frame(height: 1) }
    }
}

/// Loom's segmented choice: a hairline box, the chosen part in ink (sketch `.seg`).
struct Segments<T: Hashable>: View {
    let options: [(T, String)]
    @Binding var selection: T
    @Environment(\.palette) private var palette
    @Environment(\.isEnabled) private var enabled

    var body: some View {
        HStack(spacing: 0) {
            ForEach(Array(options.enumerated()), id: \.offset) { _, option in
                let on = option.0 == selection
                Button { selection = option.0 } label: {
                    Text(option.1).font(Tok.sans(12.5, medium: true, fixed: true)).lineLimit(1)
                        .padding(.horizontal, 9).frame(height: 30)
                        .foregroundStyle(on ? palette.onAccent : palette.head)
                        .background(on ? palette.accent : .clear)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(option.1)
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
        .background(palette.glass)
        .clipShape(RoundedRectangle(cornerRadius: Tok.corner))
        .overlay(RoundedRectangle(cornerRadius: Tok.corner).stroke(palette.line, lineWidth: 1))
        .opacity(enabled ? 1 : 0.5)
    }
}

/// A key as a cap: ink edge at 45 percent (PRD section 8).
struct Keycap: View {
    let text: String
    var on = false
    var large = false
    @Environment(\.palette) private var palette

    var body: some View {
        Text(text).font(keyFont(text, size: large ? 20 : 13)).lineLimit(1).minimumScaleFactor(0.7)
            .padding(.horizontal, large ? 14 : 7)
            .frame(minWidth: large ? 56 : 30, minHeight: large ? 48 : 28)
            .foregroundStyle(on ? palette.onAccent : palette.head)
            .background(RoundedRectangle(cornerRadius: Tok.corner).fill(on ? palette.accent : palette.cap))
            .overlay(RoundedRectangle(cornerRadius: Tok.corner).stroke(on ? palette.accent : palette.capEdge, lineWidth: 1))
    }
}

/// What a button sends, as caps: "⌥⌘P", "⇧ + W", or the Ferry action's name.
struct ActionCaps: View {
    let action: ControlAction
    @Environment(\.palette) private var palette

    var body: some View {
        switch action {
        case .key(let k):
            Keycap(text: k.display)
        case .combo(let codes):
            HStack(spacing: 3) {
                ForEach(Array(codes.prefix(4).enumerated()), id: \.offset) { i, c in
                    if i > 0 { Text("+").font(Tok.sans(12, fixed: true)).foregroundStyle(palette.quiet) }
                    Keycap(text: KeyCode.label(for: c))
                }
            }
        case .sequence(let steps):
            HStack(spacing: 3) {
                ForEach(Array(steps.prefix(3).enumerated()), id: \.offset) { i, s in
                    if i > 0 { Icon(name: "arrow.right", size: 10).foregroundStyle(palette.quiet) }
                    Keycap(text: s.key.display)
                }
                if steps.count > 3 { Text("+\(steps.count - 3)").font(Tok.sans(12, fixed: true)).foregroundStyle(palette.quiet) }
            }
        case .ferry(let f):
            HStack(spacing: 6) {
                Icon(name: f.symbol, size: 14)
                Text(f.title).font(Tok.sans(14, medium: true)).lineLimit(1)
            }
            .foregroundStyle(palette.head)
        }
    }
}

/// A number of grid cells with minus and plus.
struct GridStepper: View {
    let label: String
    let value: Int
    let range: ClosedRange<Int>
    let set: (Int) -> Void
    @Environment(\.palette) private var palette

    var body: some View {
        HStack(spacing: 2) {
            Text(label).font(Tok.sans(11, medium: true, fixed: true)).foregroundStyle(palette.quiet).frame(width: 14)
            step("minus", value - 1, "Less \(label)")
            Text("\(value)").font(Tok.sans(14, medium: true, fixed: true)).monospacedDigit().foregroundStyle(palette.head).frame(minWidth: 22)
            step("plus", value + 1, "More \(label)")
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
        .accessibilityValue("\(value)")
        .accessibilityAdjustableAction { d in
            if d == .increment { set(min(value + 1, range.upperBound)) } else { set(max(value - 1, range.lowerBound)) }
        }
    }

    private func step(_ icon: String, _ to: Int, _ name: String) -> some View {
        Button { set(min(max(to, range.lowerBound), range.upperBound)) } label: {
            Icon(name: icon, size: 12).foregroundStyle(palette.head).frame(width: 26, height: 26)
                .background(RoundedRectangle(cornerRadius: Tok.corner).fill(palette.cap))
                .overlay(RoundedRectangle(cornerRadius: Tok.corner).stroke(palette.capEdge, lineWidth: 1))
        }
        .buttonStyle(.plain)
        .disabled(!range.contains(to))
        .accessibilityLabel(name)
    }
}

/// A slider with its value written beside it.
struct ValueSlider: View {
    @Binding var value: Double
    let range: ClosedRange<Double>
    let text: String
    @Environment(\.palette) private var palette

    var body: some View {
        HStack(spacing: 10) {
            Slider(value: $value, in: range).frame(maxWidth: 150).tint(palette.accent)
            Text(text).font(Tok.sans(13, medium: true, fixed: true)).monospacedDigit().foregroundStyle(palette.head).frame(minWidth: 42, alignment: .trailing)
        }
    }
}
