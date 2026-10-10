import SwiftUI
import FerryKit

/// Now Playing, transport, volume, output, brightness (PRD 6.6).
struct MediaView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.palette) private var palette
    @State private var level: Double = 0.5
    @State private var editing = false
    @State private var outputs: [OutputDevice] = []
    @State private var volume: VolumeState?
    @State private var playing: NowPlaying?

    private var c: MacConnection? { model.connection }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                if let n = playing {
                    Eyebrow(text: "Now playing in \(n.app)")
                    HStack(spacing: 16) {
                        Artwork(data: n.artwork).frame(width: 112, height: 112)
                        VStack(alignment: .leading, spacing: 4) {
                            Text(n.title).font(Tok.serif(28)).foregroundStyle(palette.head).lineLimit(2)
                            Text(n.artist).font(Tok.sans(15)).foregroundStyle(palette.text).lineLimit(1)
                        }
                    }
                    .padding(.top, 12)
                } else {
                    Eyebrow(text: "Media")
                    Text("Play, pause and skip reach Music, Spotify and Safari, and most other players.")
                        .font(Tok.sans(14)).foregroundStyle(palette.text).padding(.top, 8)
                }
                HStack(spacing: 0) {
                    transport("backward.end", "Previous") { c?.perform(.media(.previous)) }
                    Button { c?.perform(.media(.playPause)); refreshSoon() } label: {
                        Icon(name: (playing?.isPlaying ?? false) ? "pause" : "play", size: 30)
                            .foregroundStyle(palette.onAccent).frame(width: 76, height: 76)
                            .background(RoundedRectangle(cornerRadius: Tok.corner).fill(palette.accent))
                    }
                    .buttonStyle(.plain).accessibilityLabel("Play or pause")
                    transport("forward.end", "Next") { c?.perform(.media(.next)); refreshSoon() }
                }
                .padding(.top, 18)

                Eyebrow(text: "Volume").padding(.top, 26)
                if let v = volume, let _ = v.level {
                    HStack(spacing: 12) {
                        Button { c?.perform(.setMuted(!(v.muted ?? false))) ; refreshSoon() } label: {
                            Icon(name: v.muted == true ? "speaker.slash" : "speaker.wave.2", size: 20).foregroundStyle(palette.head)
                        }.buttonStyle(.plain).accessibilityLabel(v.muted == true ? "Unmute" : "Mute")
                        Slider(value: $level, in: 0...1) { e in
                            editing = e
                            if !e { c?.perform(.setVolume(Float(level))) }
                        }
                        .onChange(of: level) { _, newValue in if editing { throttledVolume(newValue) } }
                        .accessibilityLabel("Volume")
                        Text("\(Int((level * 100).rounded()))").font(Tok.sans(13, medium: true)).foregroundStyle(palette.head).frame(width: 30, alignment: .trailing)
                    }
                    .padding(.top, 6)
                } else {
                    Text("\(volume?.deviceName ?? "This output") has no volume control on the Mac. Use the device's own remote.")
                        .font(Tok.sans(14)).foregroundStyle(palette.text).padding(.top, 8)
                }
                VStack(spacing: 0) {
                    Menu {
                        ForEach(outputs) { o in
                            Button { c?.perform(.setOutputDevice(id: o.id)); refreshSoon() } label: {
                                Label(o.name, systemImage: o.isDefault ? "checkmark" : "")
                            }
                        }
                    } label: {
                        RowLabel(icon: "hifispeaker", title: LocalizedStringKey(volume?.deviceName ?? String(localized: "Output")), subtitle: "Output")
                    }
                    if c?.welcome?.capabilities.brightnessAvailable == true {
                        HStack(spacing: 12) {
                            RowLabel(icon: "sun.max", title: "Brightness", subtitle: "Built-in display", chevron: false)
                            stepper("minus", "Dimmer") { c?.perform(.stepBrightness(up: false)) }
                            stepper("plus", "Brighter") { c?.perform(.stepBrightness(up: true)) }
                        }
                    }
                }
                .padding(.top, 10)
            }
            .padding(.horizontal, 10).padding(.top, 10)
        }
        .task(id: c?.state) { await poll() }
        .onAppear { UIApplication.shared.isIdleTimerDisabled = playing?.isPlaying ?? false }
        .onDisappear { UIApplication.shared.isIdleTimerDisabled = false }
    }

    private func transport(_ icon: String, _ label: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Icon(name: icon, size: 28).foregroundStyle(palette.head).frame(maxWidth: .infinity).frame(height: 56).contentShape(Rectangle())
        }
        .buttonStyle(.plain).accessibilityLabel(label)
    }

    private func stepper(_ icon: String, _ label: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Icon(name: icon, size: 16).foregroundStyle(palette.head).frame(width: 44, height: 36)
                .background(RoundedRectangle(cornerRadius: Tok.corner).fill(palette.cap))
                .overlay(RoundedRectangle(cornerRadius: Tok.corner).stroke(palette.capEdge))
        }
        .buttonStyle(.plain).accessibilityLabel(label)
    }

    @State private var lastVolumeSend = Date.distantPast
    private func throttledVolume(_ v: Double) {
        guard Date().timeIntervalSince(lastVolumeSend) > 0.08 else { return }
        lastVolumeSend = Date()
        c?.perform(.setVolume(Float(v)))
    }

    private func refreshSoon() {
        Task {
            try? await Task.sleep(for: .milliseconds(400))
            await refresh()
        }
    }

    private func poll() async {
        while !Task.isCancelled {
            await refresh()
            try? await Task.sleep(for: .seconds(3))
        }
    }

    private func refresh() async {
        guard let c, c.state == .connected || c.state == .locked else { return }
        if case .outputDevices(let list)? = try? await c.run(.listOutputDevices) { outputs = list }
        if case .volume(let v)? = try? await c.run(.getVolume) {
            volume = v
            if !editing, let l = v.level { level = Double(l) }
        }
        if case .nowPlaying(let n)? = try? await c.run(.nowPlaying) { playing = n }
        UIApplication.shared.isIdleTimerDisabled = playing?.isPlaying ?? false
    }
}

struct Artwork: View {
    var data: Data?
    var body: some View {
        ZStack {
            if let data, let img = UIImage(data: data) {
                Image(uiImage: img).resizable().scaledToFill()
            } else {
                RadialGradient(colors: [Tok.sage, Tok.ink, Tok.ink2], center: UnitPoint(x: 0.3, y: 0.25), startRadius: 0, endRadius: 120)
                FerryMark().stroke(Tok.paper.opacity(0.85), style: StrokeStyle(lineWidth: 2.4, lineCap: .round)).padding(20)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: Tok.corner))
        .accessibilityHidden(true)
    }
}

struct RowLabel: View {
    var icon: String
    var title: LocalizedStringKey
    var subtitle: LocalizedStringKey?
    var chevron = true
    @Environment(\.palette) private var palette

    var body: some View {
        HStack(spacing: 12) {
            Icon(name: icon, size: 18).foregroundStyle(palette.head).frame(width: 36, height: 36)
                .background(RoundedRectangle(cornerRadius: Tok.corner).fill(palette.isNight ? Tok.ink : Tok.tint1))
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(Tok.sans(15, medium: true)).foregroundStyle(palette.head).lineLimit(1)
                if let subtitle { Text(subtitle).font(Tok.sans(12.5)).foregroundStyle(palette.quiet) }
            }
            Spacer()
            if chevron { Icon(name: "chevron.up.chevron.down", size: 14).foregroundStyle(palette.quiet) }
        }
        .padding(.vertical, 10).frame(minHeight: 58)
        .overlay(alignment: .bottom) { Rectangle().fill(palette.line).frame(height: 1) }
        .contentShape(Rectangle())
    }
}
