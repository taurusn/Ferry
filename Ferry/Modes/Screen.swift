import AVFoundation
import SwiftUI
import UIKit
import FerryKit

/// The Mac's screen (PRD 6.5): picture above a trackpad on iPhone portrait, full screen sideways,
/// Touch mode to tap exactly where you point.
struct ScreenView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.palette) private var palette
    @Environment(\.verticalSizeClass) private var vSize
    @State private var session = ScreenSession()
    @State private var touchMode = UIDevice.current.userInterfaceIdiom == .pad
    @State private var quality: ScreenRequest.Quality = .automatic
    @State private var display: UInt32?

    var body: some View {
        let landscape = vSize == .compact
        VStack(spacing: 8) {
            picture(landscape: landscape)
            if !landscape {
                HStack(spacing: 8) {
                    Picker("Mode", selection: $touchMode) {
                        Text("Trackpad").tag(false)
                        Text("Touch").tag(true)
                    }
                    .pickerStyle(.segmented).frame(width: 190)
                    Spacer()
                    Menu {
                        Picker("Quality", selection: $quality) {
                            Text("Automatic").tag(ScreenRequest.Quality.automatic)
                            Text("Saver").tag(ScreenRequest.Quality.saver)
                            Text("Balanced").tag(ScreenRequest.Quality.balanced)
                            Text("Sharp").tag(ScreenRequest.Quality.sharp)
                        }
                    } label: {
                        Text(statusText).font(Tok.sans(12.5)).foregroundStyle(palette.text)
                    }
                }
                if !touchMode {
                    ZStack {
                        TrackpadRepresentable(onFirstUse: {}).environment(\.layoutDirection, .leftToRight)
                        if session.zoom > 1.01, session.state == .streaming {
                            Text("Glide to move the pointer. The zoomed picture follows it.")
                                .font(Tok.sans(12.5)).foregroundStyle(palette.text.opacity(0.7)).allowsHitTesting(false)
                        }
                    }
                    if model.settings.clickButtons { ClickButtons().frame(height: 58).environment(\.layoutDirection, .leftToRight) }
                } else {
                    Text("Tap to click. Hold to right click. Drag to drag. Two fingers scroll. Pinch the picture to zoom.")
                        .font(Tok.sans(13)).foregroundStyle(palette.text).frame(maxWidth: .infinity, alignment: .leading)
                    Spacer()
                }
            }
        }
        .onAppear { model.screen = session; begin() }
        .onDisappear {
            session.stop()
            if model.screen === session { model.screen = nil }
            UIApplication.shared.isIdleTimerDisabled = false
        }
        .onChange(of: quality) { _, _ in change() }
        .onChange(of: display) { _, _ in change() }
        .onChange(of: model.connection?.displays) { old, now in displaysChanged(from: old ?? [], to: now ?? []) }
        .onChange(of: model.connection?.sessionEpoch) { _, _ in
            // A new session (a reconnect, an unlock, or a swap to another link): the old screen channel belongs to
            // the old session, so start again on this one, with no tap (PRD CONN-27).
            guard model.connection?.state == .connected else { return }
            switch session.state {
            case .idle, .failed: begin()
            case .starting, .streaming:
                session.stop()
                begin()
            }
        }
    }

    private var displays: [DisplayInfo] { model.connection?.displays ?? [] }

    private func change() {
        guard let c = model.connection, c.state == .connected else { return }
        session.change(connection: c, maxPixels: maxPixels, quality: quality, display: display)
    }

    /// The display being shown went away (unplugged, or mirrored into another): show the main one and say so.
    private func displaysChanged(from old: [DisplayInfo], to now: [DisplayInfo]) {
        guard session.state != .idle, let showing = session.request?.display, !now.contains(where: { $0.id == showing }),
              let main = DisplayInfo.resolve(nil, in: now) else { return }
        if let gone = old.first(where: { $0.id == showing }) {
            model.notice = String(localized: "\(gone.name) was disconnected. Showing \(main.name).")
        }
        if display == nil { change() } else { display = nil }
    }

    private var statusText: String {
        switch session.state {
        case .streaming:
            let q = quality == .automatic ? "Auto" : quality.rawValue.capitalized
            // Latency against the moment the Mac itself shows the frame: at or below zero the phone keeps up with it.
            let lag = session.latencyMs.map { $0 <= 2 ? " · in step" : " · \(Int($0)) ms behind" } ?? ""
            return "\(q) · \(Int(session.fps.rounded())) fps" + lag
        case .starting: return "Starting"
        case .failed: return "Stopped"
        case .idle: return ""
        }
    }

    private var maxPixels: CGSize {
        let px = UIScreen.main.nativeBounds.size
        return CGSize(width: max(px.width, px.height), height: min(px.width, px.height))
    }

    private func begin() {
        guard let c = model.connection, c.state == .connected else { return }
        UIApplication.shared.isIdleTimerDisabled = true
        session.start(connection: c, maxPixels: maxPixels, quality: quality, display: display)
    }

    @ViewBuilder private func picture(landscape: Bool) -> some View {
        ZStack(alignment: .topTrailing) {
            Rectangle().fill(Tok.ink2)
            VideoLayerView(layer: session.layer, session: session, touchMode: touchMode || landscape)
            if landscape && !touchMode {
                TrackpadRepresentable(onFirstUse: {})
            }
            switch session.state {
            case .starting:
                WeaveIndicator(color: Tok.paper, lineWidth: 2).frame(width: 64).frame(maxWidth: .infinity, maxHeight: .infinity)
            case .failed(let why):
                VStack(spacing: 12) {
                    Text(why).font(Tok.sans(14)).foregroundStyle(Tok.paper).multilineTextAlignment(.center)
                    Button("Try again") { begin() }.buttonStyle(LoomButtonStyle(kind: .line, height: 40)).environment(\.palette, .night).frame(width: 160)
                }
                .padding(20).frame(maxWidth: .infinity, maxHeight: .infinity)
            default:
                EmptyView()
            }
            // Zoom only with a picture to zoom; without one the buttons covered the message under them.
            let streaming = session.state == .streaming
            if streaming || displays.count > 1 {
                HStack(spacing: 0) {
                    if displays.count > 1 { displayMenu }
                    if streaming {
                        zoomButton("minus.magnifyingglass", "Zoom out") { session.setZoom(session.zoom / 1.5) }
                        if session.zoom > 1.01 {
                            Text(String(format: "%.1f×", session.zoom)).font(Tok.sans(12.5, medium: true, fixed: true)).foregroundStyle(palette.head).padding(.horizontal, 6)
                        }
                        zoomButton("plus.magnifyingglass", "Zoom in") { session.setZoom(session.zoom * 1.5) }
                    }
                }
                .glass().padding(8)
            }
        }
        .aspectRatio(landscape ? nil : session.frameSize.width / max(session.frameSize.height, 1), contentMode: .fit)
        .clipShape(RoundedRectangle(cornerRadius: Tok.corner))
        .overlay(RoundedRectangle(cornerRadius: Tok.corner).stroke(palette.line))
        .accessibilityElement(children: .contain)
        .accessibilityLabel("The Mac's screen")
    }

    /// Which Mac display to show (PRD SCR-5). On the picture, so it is there in portrait and sideways alike.
    private var displayMenu: some View {
        let current = displays.first { $0.id == session.request?.display } ?? DisplayInfo.resolve(display, in: displays)
        return Menu {
            Picker("Display", selection: Binding(get: { current?.id ?? 0 }, set: { display = $0 })) {
                ForEach(displays) { Text($0.name).tag($0.id) }
            }
        } label: {
            HStack(spacing: 5) {
                Icon(name: "display", size: 16)
                Text(current?.name ?? "").font(Tok.sans(12.5, medium: true)).lineLimit(1).frame(maxWidth: 130, alignment: .leading)
            }
            .foregroundStyle(palette.head).padding(.leading, 9).padding(.trailing, 6).frame(height: 32)
        }
        .accessibilityLabel(String(localized: "Display: \(current?.name ?? "")"))
        .accessibilityHint("Shows another of the Mac's displays.")
    }

    private func zoomButton(_ icon: String, _ label: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) { Icon(name: icon, size: 16).foregroundStyle(palette.head).frame(width: 34, height: 32) }
            .buttonStyle(.plain).accessibilityLabel(label)
    }
}

/// Hosts the display layer and, in Touch mode, turns touches into absolute pointer input.
struct VideoLayerView: UIViewRepresentable {
    let layer: AVSampleBufferDisplayLayer
    let session: ScreenSession
    let touchMode: Bool

    func makeUIView(context: Context) -> VideoTouchView {
        let v = VideoTouchView()
        v.attach(layer)
        v.session = session
        return v
    }

    func updateUIView(_ v: VideoTouchView, context: Context) {
        v.touchMode = touchMode
        v.isUserInteractionEnabled = true
    }
}

final class VideoTouchView: UIView {
    weak var session: ScreenSession?
    var touchMode = false {
        didSet {
            // Leaving Touch mode mid-drag must not leave the button held.
            if !touchMode, dragging, !scrolling { connection?.send(.button(.left, down: false, modifiers: [])) }
            if !touchMode { dragging = false; scrolling = false; active = [:] }
        }
    }
    private weak var videoLayer: AVSampleBufferDisplayLayer?
    private var active: [UITouch: CGPoint] = [:]
    private var start: CGPoint = .zero
    private var startTime: TimeInterval = 0
    private var dragging = false
    private var scrolling = false
    private var longTimer: Timer?
    private var longFired = false
    private var pinchBase: Double = 1

    func attach(_ l: AVSampleBufferDisplayLayer) {
        layer.addSublayer(l)
        videoLayer = l
        isMultipleTouchEnabled = true
        let pinch = UIPinchGestureRecognizer(target: self, action: #selector(pinched(_:)))
        pinch.cancelsTouchesInView = false
        addGestureRecognizer(pinch)
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        videoLayer?.frame = bounds
        CATransaction.commit()
    }

    @objc private func pinched(_ g: UIPinchGestureRecognizer) {
        // Nothing to zoom without a picture.
        guard let s = session, s.state == .streaming else { return }
        if g.state == .began { pinchBase = s.zoom }
        if g.state == .changed || g.state == .ended { s.setZoom(pinchBase * Double(g.scale)) }
    }

    private var connection: MacConnection? { AppModel.shared.connection }

    /// The rectangle the video occupies inside the view (aspect fit).
    private var videoRect: CGRect {
        guard let s = session else { return bounds }
        return AVMakeRect(aspectRatio: s.frameSize, insideRect: bounds)
    }

    private func displayPoint(_ p: CGPoint) -> CGPoint? {
        guard let s = session else { return nil }
        let r = videoRect
        guard r.width > 0, r.height > 0 else { return nil }
        let u = CGPoint(x: min(max((p.x - r.minX) / r.width, 0), 1), y: min(max((p.y - r.minY) / r.height, 0), 1))
        return s.displayPoint(fromPicture: u)
    }

    private func moveTo(_ p: CGPoint) {
        // Until a frame arrives there is no picture to point at.
        guard let s = session, let shown = s.shownDisplay, let d = displayPoint(p) else { return }
        connection?.send(.moveTo(display: shown, x: Float(d.x), y: Float(d.y)))
    }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard touchMode else { return }
        for t in touches { active[t] = t.location(in: self) }
        if active.count == 1, let p = active.values.first {
            start = p
            startTime = event?.timestamp ?? CACurrentMediaTime()
            dragging = false
            scrolling = false
            longFired = false
            longTimer?.invalidate()
            longTimer = Timer.scheduledTimer(withTimeInterval: 0.45, repeats: false) { [weak self] _ in
                MainActor.assumeIsolated {
                    guard let self, !self.dragging, !self.scrolling, self.active.count == 1 else { return }
                    self.longFired = true
                    self.moveTo(self.start)
                    self.connection?.send(.button(.right, down: true, modifiers: []))
                    self.connection?.send(.button(.right, down: false, modifiers: []))
                    UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                }
            }
        } else if active.count == 2 {
            longTimer?.invalidate()
            // A drag that gains a second finger becomes a scroll: let go of the button first.
            if dragging, !scrolling { connection?.send(.button(.left, down: false, modifiers: [])) }
            dragging = false
            scrolling = true
        }
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard touchMode else { return }
        let before = centroid()
        for t in touches { active[t] = t.location(in: self) }
        let after = centroid()
        if scrolling, active.count == 2 {
            connection?.send(.scroll(dx: Float(after.x - before.x) * 1.5, dy: Float(after.y - before.y) * 1.5,
                                     phase: dragging ? .changed : .began, momentum: .none))
            dragging = true
            return
        }
        guard active.count == 1, let p = touches.first?.location(in: self) else { return }
        if !dragging, hypot(p.x - start.x, p.y - start.y) > 8, !longFired {
            dragging = true
            longTimer?.invalidate()
            moveTo(start)
            connection?.send(.button(.left, down: true, modifiers: StickyModifiers.shared.consume()))
        }
        if dragging { moveTo(p) }
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) { finish(touches, cancelled: false) }
    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) { finish(touches, cancelled: true) }

    private func finish(_ touches: Set<UITouch>, cancelled: Bool) {
        guard touchMode else { return }
        for t in touches { active[t] = nil }
        guard active.isEmpty else { return }
        longTimer?.invalidate()
        if scrolling {
            if dragging { connection?.send(.scroll(dx: 0, dy: 0, phase: .ended, momentum: .none)) }
        } else if dragging {
            connection?.send(.button(.left, down: false, modifiers: []))
        } else if cancelled {
            // Nothing to send: no button went down.
        } else if !longFired, !cancelled {
            moveTo(start)
            let m = StickyModifiers.shared.consume()
            connection?.send(.button(.left, down: true, modifiers: m))
            connection?.send(.button(.left, down: false, modifiers: m))
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
        }
        dragging = false
        scrolling = false
    }

    private func centroid() -> CGPoint {
        guard !active.isEmpty else { return .zero }
        let s = active.values.reduce(CGPoint.zero) { CGPoint(x: $0.x + $1.x, y: $0.y + $1.y) }
        return CGPoint(x: s.x / CGFloat(active.count), y: s.y / CGFloat(active.count))
    }
}
