import SwiftUI
import AVFoundation
import FerryKit

/// Welcome, Find your Mac, Scan, Add by address (PRD section 7, screens 1 to 3).
struct OnboardingView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        @Bindable var model = model
        switch model.onboarding {
        case .welcome: WelcomeView()
        case .find: FindMacView()
        case .scan: ScanView()
        case .address: AddressView()
        }
    }
}

struct WelcomeView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.palette) private var palette

    var body: some View {
        VStack(spacing: 0) {
            Spacer()
            WeaveIndicator(lineWidth: 6, once: true).frame(width: 176)
            Text("Ferry").font(Tok.serif(54, fixed: true)).foregroundStyle(palette.head).padding(.top, 30)
            Text("Control your Mac from here: trackpad, keyboard, screen, sound and apps.")
                .font(Tok.sans(15)).foregroundStyle(palette.text).multilineTextAlignment(.center).padding(.top, 14).padding(.horizontal, 40)
            Spacer()
            Button("Find your Mac") { model.onboarding = .find; model.discovery.start() }
                .buttonStyle(LoomButtonStyle())
            Text("Ferry Host needs to be running on the Mac.").font(Tok.sans(12.5)).foregroundStyle(palette.text.opacity(0.8)).padding(.top, 14)
        }
        .padding(.horizontal, 22).padding(.bottom, 24)
    }
}

struct FindMacView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.palette) private var palette

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                Text("Find your Mac").font(Tok.serif(34)).foregroundStyle(palette.head)
                Text("Macs running Ferry Host on this Wi-Fi. A new Mac pairs by scanning its code.")
                    .font(Tok.sans(15)).foregroundStyle(palette.text).padding(.top, 8)
                HStack(spacing: 10) {
                    if case .denied = model.discovery.status {
                        Eyebrow(text: "Local Network is off")
                    } else {
                        WeaveIndicator(lineWidth: 1.6).frame(width: 32, height: 14)
                        Eyebrow(text: "Looking")
                    }
                }
                .padding(.top, 26)
                if case .denied(let why) = model.discovery.status {
                    Text("\(why) Turn it on in Settings, Privacy and Security, Local Network, or add the Mac by address.")
                        .font(Tok.sans(13.5)).foregroundStyle(palette.text).padding(.top, 8)
                }
                VStack(spacing: 0) {
                    ForEach(model.discovery.macs) { found in
                        let known = model.macs.first { $0.shortID == found.shortID }
                        Row(icon: "desktopcomputer", title: known.map { "\($0.name)" } ?? "A Mac with Ferry",
                            subtitle: known != nil ? "Paired · this Wi-Fi" : "Not paired · scan its code") {
                            if let known { model.select(known) } else { model.onboarding = .scan }
                        }
                    }
                }
                .overlay(alignment: .top) { Rectangle().fill(palette.line).frame(height: 1) }
                .padding(.top, 10)
                VStack(spacing: 0) {
                    Row(icon: "qrcode.viewfinder", title: "Scan the code on the Mac", subtitle: "Pairs with no typing") { model.onboarding = .scan }
                    Row(icon: "plus", title: "Add by address", subtitle: "For Tailscale or blocked networks") { model.onboarding = .address }
                }
                .overlay(alignment: .top) { Rectangle().fill(palette.line).frame(height: 1) }
                .padding(.top, 34)
            }
            .padding(.horizontal, 22).padding(.top, 20)
        }
        .onAppear { model.discovery.start() }
    }
}

/// A list row with a leading tinted icon, title, subtitle and chevron.
struct Row: View {
    var icon: String
    var title: LocalizedStringKey
    var subtitle: LocalizedStringKey?
    var action: () -> Void
    @Environment(\.palette) private var palette

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Icon(name: icon, size: 18).foregroundStyle(palette.head)
                    .frame(width: 36, height: 36)
                    .background(RoundedRectangle(cornerRadius: Tok.corner).fill(palette.isNight ? Tok.ink : Tok.tint1))
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(Tok.sans(15, medium: true)).foregroundStyle(palette.head)
                    if let subtitle { Text(subtitle).font(Tok.sans(12.5)).foregroundStyle(palette.quiet) }
                }
                Spacer()
                Icon(name: "chevron.right", size: 14).foregroundStyle(palette.quiet)
            }
            .padding(.vertical, 10)
            .frame(minHeight: 58)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .overlay(alignment: .bottom) { Rectangle().fill(palette.line).frame(height: 1) }
    }
}

// MARK: Scan (PRD PAIR-2)

struct ScanView: View {
    @Environment(AppModel.self) private var model
    @State private var cameraDenied = AVCaptureDevice.authorizationStatus(for: .video) == .denied

    var body: some View {
        ZStack {
            Color(hex: 0x151E19).ignoresSafeArea()
            if cameraDenied {
                VStack(spacing: 14) {
                    Text("The camera is off for Ferry").font(Tok.serif(28)).foregroundStyle(Tok.paper)
                    Text("Turn it on in Settings, Ferry, Camera, or add the Mac by address.").font(Tok.sans(14)).foregroundStyle(Tok.paper.opacity(0.8))
                        .multilineTextAlignment(.center)
                }
                .padding(32)
            } else {
                QRScanner { code in
                    if let url = URL(string: code), url.scheme == "ferry" { model.open(url: url) }
                } denied: { cameraDenied = true }
                .ignoresSafeArea()
                VStack(spacing: 8) {
                    Text("Point at the code on your Mac").font(Tok.serif(30)).foregroundStyle(Tok.paper).multilineTextAlignment(.center)
                    Text("In the Ferry menu: Pair a phone.").font(Tok.sans(14)).foregroundStyle(Tok.paper.opacity(0.8))
                    Spacer()
                }
                .padding(.top, 40).padding(.horizontal, 30)
                Viewfinder().frame(width: 250, height: 250)
            }
            VStack {
                Spacer()
                Button("Add by address instead") { model.onboarding = .address }
                    .buttonStyle(LoomButtonStyle(kind: .line))
                    .environment(\.palette, .night)
                Button("Back") { model.onboarding = model.hasMac ? .find : .find }
                    .buttonStyle(LoomButtonStyle(kind: .quiet, height: 44)).environment(\.palette, .night)
            }
            .padding(.horizontal, 22).padding(.bottom, 20)
        }
    }
}

struct Viewfinder: View {
    var body: some View {
        GeometryReader { g in
            let w = g.size.width, h = g.size.height, l: CGFloat = 40
            Path { p in
                p.move(to: CGPoint(x: 0, y: l)); p.addLine(to: .zero); p.addLine(to: CGPoint(x: l, y: 0))
                p.move(to: CGPoint(x: w - l, y: 0)); p.addLine(to: CGPoint(x: w, y: 0)); p.addLine(to: CGPoint(x: w, y: l))
                p.move(to: CGPoint(x: 0, y: h - l)); p.addLine(to: CGPoint(x: 0, y: h)); p.addLine(to: CGPoint(x: l, y: h))
                p.move(to: CGPoint(x: w - l, y: h)); p.addLine(to: CGPoint(x: w, y: h)); p.addLine(to: CGPoint(x: w, y: h - l))
            }
            .stroke(Tok.paper, lineWidth: 3)
        }
        .allowsHitTesting(false)
    }
}

/// AVFoundation QR reader.
struct QRScanner: UIViewRepresentable {
    var found: (String) -> Void
    var denied: () -> Void

    func makeUIView(context: Context) -> ScannerView {
        let v = ScannerView()
        v.onCode = found
        v.onDenied = denied
        v.start()
        return v
    }

    func updateUIView(_ uiView: ScannerView, context: Context) {}

    final class ScannerView: UIView, AVCaptureMetadataOutputObjectsDelegate {
        var onCode: ((String) -> Void)?
        var onDenied: (() -> Void)?
        private let session = AVCaptureSession()
        private var preview: AVCaptureVideoPreviewLayer?
        private var done = false

        func start() {
            AVCaptureDevice.requestAccess(for: .video) { ok in
                DispatchQueue.main.async {
                    MainActor.assumeIsolated {
                        if ok { self.configure() } else { self.onDenied?() }
                    }
                }
            }
        }

        private func configure() {
            guard let device = AVCaptureDevice.default(for: .video), let input = try? AVCaptureDeviceInput(device: device),
                  session.canAddInput(input) else { return }
            session.addInput(input)
            let out = AVCaptureMetadataOutput()
            guard session.canAddOutput(out) else { return }
            session.addOutput(out)
            out.setMetadataObjectsDelegate(self, queue: .main)
            out.metadataObjectTypes = [.qr]
            let layer = AVCaptureVideoPreviewLayer(session: session)
            layer.videoGravity = .resizeAspectFill
            self.layer.addSublayer(layer)
            preview = layer
            setNeedsLayout()
            let s = session
            DispatchQueue.global(qos: .userInitiated).async { s.startRunning() }
        }

        override func layoutSubviews() {
            super.layoutSubviews()
            preview?.frame = bounds
        }

        nonisolated func metadataOutput(_ output: AVCaptureMetadataOutput, didOutput objects: [AVMetadataObject], from connection: AVCaptureConnection) {
            let codes = objects.compactMap { ($0 as? AVMetadataMachineReadableCodeObject)?.stringValue }
            MainActor.assumeIsolated {
                guard !done, let code = codes.first(where: { $0.hasPrefix("ferry://") }) else { return }
                done = true
                UINotificationFeedbackGenerator().notificationOccurred(.success)
                session.stopRunning()
                onCode?(code)
            }
        }
    }
}

// MARK: Add by address (PRD CONN-2)

struct AddressView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.palette) private var palette

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Add by address").font(Tok.serif(34)).foregroundStyle(palette.head)
            Text("A Mac you have not paired with still needs its code once: open Pair a phone in the Ferry menu on the Mac, then scan it. After pairing, Ferry remembers the Mac's addresses, including a Tailscale address, and tries them when Bonjour cannot find it.")
                .font(Tok.sans(15)).foregroundStyle(palette.text).padding(.top, 10)
            Spacer()
            Button("Scan the code") { model.onboarding = .scan }.buttonStyle(LoomButtonStyle())
            Button("Back") { model.onboarding = .find }.buttonStyle(LoomButtonStyle(kind: .quiet, height: 44))
        }
        .padding(.horizontal, 22).padding(.top, 20).padding(.bottom, 20)
    }
}

// MARK: Pairing in progress (PRD PAIR-3)

struct PairingView: View {
    let flow: PairingFlow
    @Environment(AppModel.self) private var model
    @Environment(\.palette) private var palette

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            switch flow.step {
            case .connecting:
                Text("Reaching \(flow.invite.hostName)").font(Tok.serif(34)).foregroundStyle(palette.head)
                WeaveIndicator(lineWidth: 2.4).frame(width: 80).padding(.top, 40)
            case .waitingForAllow(let code):
                Text("Check the code").font(Tok.serif(34)).foregroundStyle(palette.head)
                Text("\(flow.invite.hostName) is asking you to confirm. It should show the same six digits.")
                    .font(Tok.sans(15)).foregroundStyle(palette.text).padding(.top, 8)
                Text(code).font(Tok.serif(64, fixed: true)).tracking(2.5).foregroundStyle(palette.head).padding(.top, 40)
                    .accessibilityLabel("Code \(code.replacingOccurrences(of: " ", with: ""))")
                HStack(spacing: 10) {
                    WeaveIndicator(lineWidth: 1.6).frame(width: 32, height: 14)
                    Text("Waiting for Allow on the Mac").font(Tok.sans(14)).foregroundStyle(palette.text)
                }
                .padding(.top, 40)
                Text("If the Mac shows different digits, click Decline there. Someone else may be trying to pair.")
                    .font(Tok.sans(13)).foregroundStyle(palette.text).padding(.top, 14)
            case .paired(let mac):
                Text("Paired").font(Tok.serif(34)).foregroundStyle(palette.head)
                Text("\(mac.name) is ready.").font(Tok.sans(15)).foregroundStyle(palette.text).padding(.top, 8)
            case .failed(let why):
                Text("Not paired").font(Tok.serif(34)).foregroundStyle(palette.head)
                FailNotice(text: "\(why)").padding(.top, 16)
            }
            Spacer()
            if case .failed = flow.step {
                Button("Scan again") { model.pairing = nil; model.onboarding = .scan }.buttonStyle(LoomButtonStyle())
            }
            Button("Cancel") { flow.cancel(); model.pairing = nil }.buttonStyle(LoomButtonStyle(kind: .quiet, height: 44))
        }
        .padding(.horizontal, 22).padding(.top, 20).padding(.bottom, 20)
    }
}
