#if DEBUG && targetEnvironment(simulator)
import SwiftUI

/// An offline target for trying the real controls without a paired Mac.
@MainActor @Observable final class SampleMac {
    static let shared = SampleMac()
    var position = CGPoint(x: 0.68, y: 0.63)
    var text = ""
    func edit(delete: Int, insert: String) {
        text.removeLast(min(delete, text.count))
        text.append(insert)
    }

    func move(dx: CGFloat, dy: CGFloat, bounds: CGSize) {
        position.x = max(0.01, min(0.93, position.x + dx / max(1, bounds.width)))
        position.y = max(0.04, min(0.93, position.y + dy / max(1, bounds.height)))
    }
}

struct SampleCursor: View {
    var body: some View {
        GeometryReader { g in
            Image(systemName: "cursorarrow").font(.system(size: 26, weight: .semibold))
                .foregroundStyle(.black).shadow(color: .white, radius: 1)
                .shadow(color: .white, radius: 1).shadow(color: .black.opacity(0.28), radius: 3, y: 2)
                .position(x: g.size.width * SampleMac.shared.position.x, y: g.size.height * SampleMac.shared.position.y)
        }.environment(\.layoutDirection, .leftToRight).allowsHitTesting(false).accessibilityHidden(true)
    }
}

struct SampleDesktop: View {
    @Environment(AppModel.self) private var model
    var zoom: Double

    var body: some View {
        GeometryReader { g in
            ZStack {
                landscape
                VStack(spacing: 0) {
                    HStack(spacing: 5) {
                        ForEach([Color.red, .yellow, .green], id: \.self) { color in
                            Circle().fill(color).frame(width: 9, height: 9)
                        }
                        Spacer()
                    }
                    .overlay { Text(model.code.inspectedReply == nil ? "Notes" : "Demo Mac").font(.caption.weight(.semibold)) }
                    .padding(13).background(Color.black.opacity(0.05))
                    Divider()
                    VStack(alignment: .leading, spacing: 8) {
                        if let id = model.code.inspectedReply {
                            samplePrompt(id)
                        } else {
                            note
                        }
                    }.frame(maxWidth: .infinity, alignment: .leading).padding(20)
                }
                .foregroundStyle(Tok.ink2).background(Tok.paper2.opacity(0.97), in: RoundedRectangle(cornerRadius: 14))
                .shadow(color: .black.opacity(0.25), radius: 18, y: 12)
                .frame(width: min(g.size.width * 0.86, 440))
                .offset(y: model.keyboardOpen ? -15 : -g.size.height * 0.045)
            }
            .frame(width: g.size.width, height: g.size.height)
            .scaleEffect(zoom, anchor: UnitPoint(x: SampleMac.shared.position.x, y: SampleMac.shared.position.y))
            .overlay { SampleCursor() }
            .clipped()
        }
    }

    @ViewBuilder private func samplePrompt(_ id: UUID) -> some View {
        Text(verbatim: "Claude · iTerm").font(.caption.weight(.medium))
        if model.code.receipt(for: id)?.state == .draft {
            Text("Unfinished Mac draft").font(Tok.serif(25))
            Text("Check the hotspot again…").font(.system(.subheadline, design: .monospaced))
            Button("Simulate finishing the draft") {
                CodeFixture.finishSampleDraft(id, model: model.code)
            }.buttonStyle(.borderedProminent).tint(Tok.ink).foregroundStyle(Tok.paper).controlSize(.large).padding(.top, 8)
        } else {
            Text("Hotspot retry").font(Tok.serif(27))
            if let receipt = model.code.receipt(for: id), receipt.state == .delivered {
                Text(verbatim: receipt.preview).font(Tok.sans(17))
            } else if let item = model.code.trackedReplies.first(where: { $0.id == id && !$0.receipt.state.final }) {
                CodeModel.replyStatus(item).font(Tok.sans(16))
            } else {
                Text("Check the session").font(Tok.sans(16))
            }
        }
    }

    private var note: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Field journal").font(Tok.sans(13, medium: true)).foregroundStyle(Tok.ink.opacity(0.72))
            Text("Last light").font(Tok.serif(32))
            (Text("We made it just before sunset.") + Text(verbatim: " " + SampleMac.shared.text)
             + Text(verbatim: "│").foregroundStyle(.orange)).font(Tok.sans(17)).lineLimit(4)
        }
        .frame(maxWidth: .infinity, alignment: .leading).contentShape(Rectangle())
        .onTapGesture { model.keyboardOpen = true }
    }

    private var landscape: some View {
        Canvas { ctx, size in
            let w = size.width, h = size.height
            ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .linearGradient(
                Gradient(colors: [Color(hex: 0x244E5B), Color(hex: 0x8CB2B6), Color(hex: 0xFFD39A), Color(hex: 0xF5B570), Color(hex: 0x466F75), Color(hex: 0x102C32)]),
                startPoint: .zero, endPoint: CGPoint(x: w * 0.22, y: h * 0.87)))
            let r = min(w, h) * 0.09
            let center = CGPoint(x: w * 0.69, y: h * 0.27)
            ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .radialGradient(Gradient(colors: [Color(hex: 0xFFF3B2), .clear]), center: center, startRadius: r, endRadius: 4 * r))
            ctx.fill(Path(ellipseIn: CGRect(x: center.x-r, y: center.y-r, width: 2*r, height: 2*r)), with: .color(Color(hex: 0xFFF4C4)))
            for (i, color) in [0xB87969, 0x765E62, 0x35545A, 0x173E43, 0x0E292D].enumerated() {
                var path = Path()
                path.move(to: CGPoint(x: 0, y: h))
                for j in 0...120 {
                    let x = CGFloat(j)/120
                    let v = CGFloat(i)
                    let wave = sin(11*x+v*4.3)*0.073 + sin(27*x+v*2.87)*0.028 + cos(96*x+v)*0.008 + cos(231*x)*0.005
                    let y = 0.39 + 0.115*v + wave - abs(x-0.5)*0.19
                    path.addLine(to: CGPoint(x: x*w, y: y*h))
                }
                path.addLine(to: CGPoint(x: w, y: h))
                path.closeSubpath()
                ctx.fill(path, with: .color(Color(hex: UInt32(color))))
            }
        }
    }
}
#endif
