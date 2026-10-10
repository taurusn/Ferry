import SwiftUI
import FerryKit

/// The editor's state: the layout being edited, the selection, and undo and redo as snapshots (LAY-15).
@MainActor @Observable
final class LayoutEditorModel {
    var layout: FerryLayout
    var selection: UUID?
    var showLayoutSettings = false
    var inspectorCollapsed = false
    /// The play canvas in points on this device, in the layout's orientation. Sets the 22-point grid.
    var playSize = CGSize(width: 390, height: 760)
    private(set) var undoStack: [FerryLayout] = []
    private(set) var redoStack: [FerryLayout] = []
    @ObservationIgnored private var coalesceKey: String?
    @ObservationIgnored private var coalesceTime = Date.distantPast

    static let gridPoints: Double = 22
    static let maxUndo = 200

    init(layout: FerryLayout) {
        self.layout = layout
    }

    var canUndo: Bool { !undoStack.isEmpty }
    var canRedo: Bool { !redoStack.isEmpty }
    var locked: Bool { layout.locked }

    var selected: Control? { selection.flatMap { layout.control($0) } }

    /// The grid step in canvas units.
    var grid: (x: Double, y: Double) {
        (Self.gridPoints / max(Double(playSize.width), 44), Self.gridPoints / max(Double(playSize.height), 44))
    }

    // MARK: Changes

    /// One undoable change. Changes with the same `key` within a moment (typing a label, dragging a
    /// slider) fold into one step.
    func edit(_ key: String? = nil, _ change: (inout FerryLayout) -> Void) {
        var after = layout
        change(&after)
        guard after != layout else { return }
        let now = Date()
        if !(key != nil && key == coalesceKey && now.timeIntervalSince(coalesceTime) < 1.5) {
            push(layout)
        }
        coalesceKey = key
        coalesceTime = now
        redoStack = []
        layout = after
    }

    /// A change while a finger is down: shown at once, recorded by `commit(from:)` when the finger lifts.
    func live(_ change: (inout FerryLayout) -> Void) {
        change(&layout)
    }

    func commit(from snapshot: FerryLayout) {
        guard snapshot != layout else { return }
        push(snapshot)
        coalesceKey = nil
        redoStack = []
    }

    private func push(_ l: FerryLayout) {
        undoStack.append(l)
        if undoStack.count > Self.maxUndo { undoStack.removeFirst(undoStack.count - Self.maxUndo) }
    }

    func undo() {
        guard let prev = undoStack.popLast() else { return }
        redoStack.append(layout)
        layout = prev
        coalesceKey = nil
        dropMissingSelection()
    }

    func redo() {
        guard let next = redoStack.popLast() else { return }
        undoStack.append(layout)
        layout = next
        coalesceKey = nil
        dropMissingSelection()
    }

    private func dropMissingSelection() {
        if let s = selection, layout.control(s) == nil { selection = nil }
    }

    func updateSelected(_ key: String?, _ change: (inout Control) -> Void) {
        guard let id = selection else { return }
        edit(key.map { "\(id):\($0)" }) { l in
            guard let i = l.controls.firstIndex(where: { $0.id == id }) else { return }
            change(&l.controls[i])
            l.controls[i] = l.controls[i].clamped()
        }
    }

    /// A binding to one field of the selected control, each change undoable.
    func field<T>(_ kp: WritableKeyPath<Control, T>, key: String?, default d: T) -> Binding<T> {
        Binding(get: { self.selected?[keyPath: kp] ?? d },
                set: { v in self.updateSelected(key) { $0[keyPath: kp] = v } })
    }

    /// A binding into the selected control's configuration, for the kind it has.
    func config<C, T>(_ path: WritableKeyPath<Control, C?>, _ kp: WritableKeyPath<C, T>, key: String?, default d: T) -> Binding<T> {
        Binding(get: { self.selected?[keyPath: path]?[keyPath: kp] ?? d },
                set: { v in self.updateSelected(key) { $0[keyPath: path]?[keyPath: kp] = v } })
    }

    func button<T>(_ kp: WritableKeyPath<ButtonConfig, T>, key: String?, default d: T) -> Binding<T> { config(\.buttonConfig, kp, key: key, default: d) }
    func stick<T>(_ kp: WritableKeyPath<StickConfig, T>, key: String?, default d: T) -> Binding<T> { config(\.stickConfig, kp, key: key, default: d) }
    func touch<T>(_ kp: WritableKeyPath<TouchRegionConfig, T>, key: String?, default d: T) -> Binding<T> { config(\.touchConfig, kp, key: key, default: d) }
    func click<T>(_ kp: WritableKeyPath<ClickRegionConfig, T>, key: String?, default d: T) -> Binding<T> { config(\.clickConfig, kp, key: key, default: d) }
    func scroll<T>(_ kp: WritableKeyPath<ScrollRegionConfig, T>, key: String?, default d: T) -> Binding<T> { config(\.scrollConfig, kp, key: key, default: d) }
    func slider<T>(_ kp: WritableKeyPath<SliderConfig, T>, key: String?, default d: T) -> Binding<T> { config(\.sliderConfig, kp, key: key, default: d) }

    /// A binding to a layout setting.
    func setting<T>(_ kp: WritableKeyPath<FerryLayout, T>, key: String?) -> Binding<T> {
        Binding(get: { self.layout[keyPath: kp] }, set: { v in self.edit(key) { $0[keyPath: kp] = v } })
    }

    // MARK: Controls

    func add(_ type: ControlType) {
        let size = type.defaultSize
        let g = grid
        let w = (size.width / Double(playSize.width) / g.x).rounded() * g.x
        let h = (size.height / Double(playSize.height) / g.y).rounded() * g.y
        let spot = freeSpot(width: w, height: h) ?? NormalizedFrame(x: (1 - w) / 2, y: (1 - h) / 2, width: w, height: h)
        let c = Control(kind: type.defaultKind, frame: spot.snapped(gridX: g.x, gridY: g.y), label: type.defaultLabel)
        edit { $0.controls.append(c) }
        selection = c.id
        showLayoutSettings = false
        inspectorCollapsed = false
    }

    /// The first place on the grid, top to bottom, where a frame of this size touches nothing.
    private func freeSpot(width w: Double, height h: Double) -> NormalizedFrame? {
        let g = grid
        var y = g.y * 3
        while y + h <= 1 - g.y + 1e-9 {
            var x = g.x
            while x + w <= 1 - g.x + 1e-9 {
                let f = NormalizedFrame(x: x, y: y, width: w, height: h)
                if !layout.controls.contains(where: { $0.frame.intersects(f) }) { return f }
                x += g.x
            }
            y += g.y
        }
        return nil
    }

    func duplicateSelected() {
        guard var c = selected else { return }
        let g = grid
        c.id = UUID()
        c.frame = c.frame.offsetBy(dx: g.x, dy: g.y).clamped()
        edit { $0.controls.append(c) }
        selection = c.id
    }

    func deleteSelected() {
        guard let id = selection else { return }
        edit { $0.controls.removeAll { $0.id == id } }
        selection = nil
    }

    func save() { LayoutLibrary.shared.save(layout) }
}

extension Control {
    var buttonConfig: ButtonConfig? {
        get { if case .button(let b) = kind { b } else { nil } }
        set { if let v = newValue, case .button = kind { kind = .button(v) } }
    }

    var stickConfig: StickConfig? {
        get {
            switch kind {
            case .joystick(let s), .tiltStick(let s): s
            default: nil
            }
        }
        set {
            guard let v = newValue else { return }
            switch kind {
            case .joystick: kind = .joystick(v)
            case .tiltStick: kind = .tiltStick(v)
            default: break
            }
        }
    }

    var touchConfig: TouchRegionConfig? {
        get { if case .touchRegion(let t) = kind { t } else { nil } }
        set { if let v = newValue, case .touchRegion = kind { kind = .touchRegion(v) } }
    }

    var clickConfig: ClickRegionConfig? {
        get { if case .clickRegion(let c) = kind { c } else { nil } }
        set { if let v = newValue, case .clickRegion = kind { kind = .clickRegion(v) } }
    }

    var scrollConfig: ScrollRegionConfig? {
        get { if case .scrollRegion(let s) = kind { s } else { nil } }
        set { if let v = newValue, case .scrollRegion = kind { kind = .scrollRegion(v) } }
    }

    var sliderConfig: SliderConfig? {
        get { if case .slider(let s) = kind { s } else { nil } }
        set { if let v = newValue, case .slider = kind { kind = .slider(v) } }
    }
}

// MARK: - The editor screen

/// The layout editor (PRD screen 11, LAY-7, LAY-8, LAY-12, LAY-15): a canvas the shape of the play screen
/// with the 22-point weave grid, controls you drag and resize, and an inspector for the selection.
struct LayoutEditorView: View {
    @State private var model: LayoutEditorModel
    @State private var adding = false
    @Environment(\.palette) private var palette

    init(layout: FerryLayout) {
        _model = State(initialValue: LayoutEditorModel(layout: layout))
    }

    var body: some View {
        GeometryReader { outer in
            let landscape = outer.size.width > outer.size.height
            VStack(spacing: 8) {
                EditorTopBar(model: model, adding: $adding)
                GeometryReader { geo in
                    let play = outer.size
                    let scale = min(geo.size.width / max(play.width, 1), geo.size.height / max(play.height, 1))
                    let canvas = CGSize(width: play.width * scale, height: play.height * scale)
                    EditorCanvas(model: model, size: canvas, scale: scale)
                        .frame(width: canvas.width, height: canvas.height)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                }
            }
            .padding(.horizontal, 12).padding(.top, 4).padding(.bottom, 6)
            .overlay(alignment: landscape ? .trailing : .bottom) {
                if model.selected != nil || model.showLayoutSettings {
                    InspectorPanel(model: model, landscape: landscape)
                        .frame(width: landscape ? min(340, outer.size.width * 0.46) : nil)
                        .frame(maxHeight: landscape ? .infinity : (model.inspectorCollapsed ? 64 : min(330, outer.size.height * 0.46)))
                        // In landscape the panel runs down the side, under the top bar so Done stays in reach.
                        .padding(.top, landscape ? 52 : 0)
                        .transition(.move(edge: landscape ? .trailing : .bottom))
                }
            }
            .onAppear { model.playSize = outer.size }
            .onChange(of: outer.size) { _, s in model.playSize = s }
        }
        .background { WeaveBackground().ignoresSafeArea() }
        .animation(Tok.brandCurve, value: model.selection)
        .animation(Tok.brandCurve, value: model.showLayoutSettings)
        .animation(Tok.brandCurve, value: model.inspectorCollapsed)
        .sheet(isPresented: $adding) {
            AddControlSheet { model.add($0) }
                .environment(\.palette, palette)
                .presentationDetents([.medium, .large])
        }
        .onDisappear { model.save() }
    }
}

struct EditorTopBar: View {
    @Bindable var model: LayoutEditorModel
    @Binding var adding: Bool
    @Environment(\.palette) private var palette

    var body: some View {
        HStack(spacing: 8) {
            Button {
                model.selection = nil
                model.showLayoutSettings.toggle()
                model.inspectorCollapsed = false
            } label: {
                HStack(spacing: 8) {
                    if model.locked { Icon(name: "lock", size: 14).foregroundStyle(palette.quiet) }
                    Text(model.layout.name).font(Tok.sans(15, medium: true)).foregroundStyle(palette.head).lineLimit(1)
                    Icon(name: "slider.horizontal.3", size: 14).foregroundStyle(palette.quiet)
                }
                .padding(.horizontal, 12).frame(height: 40).glass()
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Layout settings for \(model.layout.name)")
            Spacer(minLength: 4)
            iconButton("arrow.uturn.backward", "Undo", enabled: model.canUndo) { model.undo() }
            iconButton("arrow.uturn.forward", "Redo", enabled: model.canRedo) { model.redo() }
            iconButton("plus", "Add a control", enabled: !model.locked) { adding = true }
            Button {
                model.save()
                LayoutStage.dismiss()
            } label: {
                Text("Done").font(Tok.sans(14, medium: true)).foregroundStyle(palette.head)
                    .padding(.horizontal, 14).frame(height: 40).glass()
            }
            .buttonStyle(.plain)
        }
    }

    private func iconButton(_ icon: String, _ label: String, enabled: Bool, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Icon(name: icon, size: 18).foregroundStyle(palette.head).frame(width: 40, height: 40).glass()
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
        .opacity(enabled ? 1 : 0.4)
        .accessibilityLabel(label)
    }
}

/// The canvas: the layout's ground, the grid as dots every 22 play points, and the controls.
struct EditorCanvas: View {
    @Bindable var model: LayoutEditorModel
    let size: CGSize
    let scale: CGFloat
    @Environment(\.palette) private var palette

    var body: some View {
        let theme = LayoutTheme(background: model.layout.background)
        ZStack(alignment: .topLeading) {
            Rectangle().fill(theme.ground)
                .contentShape(Rectangle())
                .onTapGesture {
                    model.selection = nil
                    model.showLayoutSettings = false
                }
                .accessibilityLabel("Canvas")
                .accessibilityHint("Double tap to clear the selection.")
            GridDots(step: CGFloat(LayoutEditorModel.gridPoints) * scale, color: theme.ink.opacity(theme.dark ? 0.22 : 0.28))
            ForEach(model.layout.controls) { c in
                EditorControl(model: model, control: c, canvas: size, scale: scale, theme: theme)
            }
            if model.layout.controls.isEmpty {
                VStack(spacing: 6) {
                    Text("An empty layout").font(Tok.serif(22, fixed: true)).foregroundStyle(theme.ink)
                    Text("Add a control with the plus button.").font(Tok.sans(13, fixed: true)).foregroundStyle(theme.hint)
                }
                .frame(width: size.width, height: size.height)
                .allowsHitTesting(false)
            }
        }
        .frame(width: size.width, height: size.height)
        .overlay(RoundedRectangle(cornerRadius: Tok.corner).stroke(palette.line, lineWidth: 1).allowsHitTesting(false))
        .coordinateSpace(.named("canvas"))
    }
}

struct GridDots: View {
    let step: CGFloat
    let color: Color

    var body: some View {
        Canvas { ctx, size in
            guard step > 4 else { return }
            var p = Path()
            var y = step
            while y < size.height {
                var x = step
                while x < size.width {
                    p.addEllipse(in: CGRect(x: x - 1.1, y: y - 1.1, width: 2.2, height: 2.2))
                    x += step
                }
                y += step
            }
            ctx.fill(p, with: .color(color))
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// One control on the canvas: tap to select, drag to move, corner handles to resize. Everything snaps.
struct EditorControl: View {
    @Bindable var model: LayoutEditorModel
    let control: Control
    let canvas: CGSize
    let scale: CGFloat
    let theme: LayoutTheme
    @State private var snapshot: FerryLayout?
    @State private var startFrame: NormalizedFrame?
    @Environment(\.palette) private var palette

    private var selected: Bool { model.selection == control.id }

    var body: some View {
        let f = control.frame
        let r = CGRect(x: f.x * canvas.width, y: f.y * canvas.height, width: f.width * canvas.width, height: f.height * canvas.height)
        let basis = CGSize(width: f.width * model.playSize.width, height: f.height * model.playSize.height)
        ControlFace(control: control, theme: theme, size: r.size, editing: true, shapeBasis: basis)
            .overlay {
                if selected {
                    Rectangle().stroke(theme.ink, lineWidth: 2)
                }
            }
            .overlay(alignment: .topLeading) { if selected && !model.locked { handle(.topLeading) } }
            .overlay(alignment: .bottomTrailing) { if selected && !model.locked { handle(.bottomTrailing) } }
            .contentShape(Rectangle())
            .onTapGesture { select() }
            .gesture(move, including: model.locked ? .none : .all)
            .position(x: r.midX, y: r.midY)
            .accessibilityElement()
            .accessibilityLabel("\(control.kind.type.name), \(control.label)")
            .accessibilityValue(control.summary)
            .accessibilityAddTraits(selected ? [.isButton, .isSelected] : .isButton)
            .accessibilityAction { select() }
    }

    private func select() {
        model.selection = control.id
        model.showLayoutSettings = false
        model.inspectorCollapsed = false
    }

    private var move: some Gesture {
        DragGesture(minimumDistance: 4, coordinateSpace: .named("canvas"))
            .onChanged { v in
                if startFrame == nil {
                    startFrame = control.frame
                    snapshot = model.layout
                    select()
                }
                guard let s = startFrame else { return }
                let g = model.grid
                let moved = s.offsetBy(dx: v.translation.width / canvas.width, dy: v.translation.height / canvas.height)
                    .snapped(gridX: g.x, gridY: g.y)
                // Moving keeps the size; snapping only places the corner.
                let placed = NormalizedFrame(x: moved.x, y: moved.y, width: s.width, height: s.height).clamped()
                setFrame(placed)
            }
            .onEnded { _ in finish() }
    }

    private func handle(_ corner: Alignment) -> some View {
        Rectangle().fill(palette.raised)
            .overlay(Rectangle().stroke(theme.ink, lineWidth: 2))
            .frame(width: 11, height: 11)
            .frame(width: 34, height: 34)
            .contentShape(Rectangle())
            .offset(x: corner == .topLeading ? -17 : 17, y: corner == .topLeading ? -17 : 17)
            .gesture(
                DragGesture(minimumDistance: 1, coordinateSpace: .named("canvas"))
                    .onChanged { v in
                        if startFrame == nil {
                            startFrame = control.frame
                            snapshot = model.layout
                        }
                        guard let s = startFrame else { return }
                        resize(from: s, corner: corner, dx: v.translation.width / canvas.width, dy: v.translation.height / canvas.height)
                    }
                    .onEnded { _ in finish() }
            )
            .accessibilityHidden(true)
    }

    private func resize(from s: NormalizedFrame, corner: Alignment, dx: Double, dy: Double) {
        let g = model.grid
        func snap(_ v: Double, _ step: Double) -> Double { (v / step).rounded() * step }
        var f = s
        if corner == .bottomTrailing {
            f.width = max(snap(s.width + dx, g.x), g.x)
            f.height = max(snap(s.height + dy, g.y), g.y)
            f.width = min(f.width, 1 - f.x)
            f.height = min(f.height, 1 - f.y)
        } else {
            // The far corner stays put.
            let minX = min(max(snap(s.x + dx, g.x), 0), s.maxX - g.x)
            let minY = min(max(snap(s.y + dy, g.y), 0), s.maxY - g.y)
            f = NormalizedFrame(x: minX, y: minY, width: s.maxX - minX, height: s.maxY - minY)
        }
        setFrame(f.clamped())
    }

    private func setFrame(_ f: NormalizedFrame) {
        let id = control.id
        model.live { l in
            if let i = l.controls.firstIndex(where: { $0.id == id }) { l.controls[i].frame = f }
        }
    }

    private func finish() {
        if let s = snapshot { model.commit(from: s) }
        snapshot = nil
        startFrame = nil
    }
}

/// Every kind of control, to add one.
struct AddControlSheet: View {
    let add: (ControlType) -> Void
    @Environment(\.dismiss) private var dismiss
    @Environment(\.palette) private var palette

    var body: some View {
        ZStack {
            WeaveBackground().ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    Text("Add a control").font(Tok.serif(28)).foregroundStyle(palette.head).padding(.top, 22).padding(.bottom, 8)
                    ForEach(ControlType.allCases, id: \.self) { t in
                        Button {
                            add(t)
                            dismiss()
                        } label: {
                            HStack(alignment: .top, spacing: 12) {
                                Icon(name: t.symbol, size: 18).foregroundStyle(palette.head).frame(width: 36, height: 36)
                                    .background(RoundedRectangle(cornerRadius: Tok.corner).fill(palette.isNight ? Tok.ink : Tok.tint1))
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(t.name).font(Tok.sans(15, medium: true)).foregroundStyle(palette.head)
                                    Text(t.blurb).font(Tok.sans(13)).foregroundStyle(palette.text).fixedSize(horizontal: false, vertical: true)
                                }
                                Spacer(minLength: 0)
                            }
                            .padding(.vertical, 10)
                            .overlay(alignment: .bottom) { Rectangle().fill(palette.line).frame(height: 1) }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 22)
            }
        }
    }
}
