import SwiftUI
import FerryKit

/// A session's state by shape (CODE-LIST-3): a square needs you, the mark drawing works, a tick is done, the rust
/// diamond failed, a pale ring stopped or idle. Colour is never the only signal.
struct CodeMark: View {
    var state: CodeSessionState
    @Environment(\.palette) private var palette

    var body: some View {
        Group {
            switch state {
            case .needsYou:
                RoundedRectangle(cornerRadius: 1).fill(palette.head).frame(width: 10, height: 10)
            case .working:
                WeaveIndicator(lineWidth: 1.5).frame(width: 20, height: 9)
            case .done:
                Icon(name: "checkmark", size: 14).foregroundStyle(palette.head)
            case .failed:
                RoundedRectangle(cornerRadius: 1).fill(Tok.rust).frame(width: 8, height: 8).rotationEffect(.degrees(45))
            case .stopped, .idle:
                Circle().stroke(Tok.tint3, lineWidth: 1.5).frame(width: 10, height: 10)
            }
        }
        .frame(width: 20, height: 16)
        .accessibilityHidden(true)
    }
}

/// A small outlined label: the account, or a note such as "Terminal".
struct CodeTag: View {
    let text: String
    @Environment(\.palette) private var palette

    var body: some View {
        Text(verbatim: text).textCase(.uppercase).font(Tok.sans(9.5, medium: true, fixed: true)).tracking(1)
            .foregroundStyle(palette.text).lineLimit(1)
            .padding(.horizontal, 5).padding(.vertical, 2)
            .overlay(RoundedRectangle(cornerRadius: Tok.corner).stroke(palette.line, lineWidth: 1))
    }
}

/// A quiet notice on the tinted ground (the sketch's `c-notice`): a reason, a state, never a failure.
struct CodeNotice: View {
    var icon: String
    var text: Text
    @Environment(\.palette) private var palette

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Icon(name: icon, size: 18).foregroundStyle(palette.isNight ? Tok.paper : Tok.ink)
            text.font(Tok.sans(13)).foregroundStyle(palette.isNight ? Tok.paper : Tok.ink2).fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 12).padding(.vertical, 10)
        .background(RoundedRectangle(cornerRadius: Tok.corner).fill(palette.isNight ? Tok.paper.opacity(0.1) : Tok.tint1))
        .accessibilityElement(children: .combine)
    }
}

/// A refused or failed answer: paper on rust, the only rust on a card.
struct CodeFailLine: View {
    let text: String
    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Icon(name: "exclamationmark.circle", size: 18)
            Text(verbatim: MacWords.local(text)).font(Tok.sans(13, medium: true)).fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .foregroundStyle(Tok.paper)
        .padding(.horizontal, 12).padding(.vertical, 10)
        .background(RoundedRectangle(cornerRadius: Tok.corner).fill(Tok.rust))
    }
}

/// A line with a small icon: "Also waiting in iTerm", the countdown.
struct CodeAside: View {
    var icon: String
    var text: Text
    @Environment(\.palette) private var palette

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Icon(name: icon, size: 15).foregroundStyle(palette.quiet)
            text.font(Tok.sans(12.5)).foregroundStyle(palette.text).fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .accessibilityElement(children: .combine)
    }
}

/// Folder, branch and where it runs: `client-portal · main · iTerm`.
struct CodeWhere: View {
    var folder: String
    var branch: String?
    var place: String
    var title: String?
    @Environment(\.palette) private var palette

    var body: some View {
        HStack(spacing: 6) {
            if let title {
                Text(verbatim: title).font(Tok.sans(12.5, medium: true)).foregroundStyle(palette.head).lineLimit(1)
                Text(verbatim: "·").foregroundStyle(palette.quiet)
            } else {
                Icon(name: "folder", size: 14).foregroundStyle(palette.quiet)
            }
            Text(verbatim: [CodeWords.folderName(folder), branch].compactMap { $0 }.joined(separator: " · "))
                .lineLimit(1).truncationMode(.middle)
            Text(verbatim: "·").foregroundStyle(palette.quiet)
            Icon(name: place == "Background" ? "moon.zzz" : "macwindow", size: 14).foregroundStyle(palette.quiet)
            Text(verbatim: MacWords.local(place)).lineLimit(1)
        }
        .font(Tok.sans(12.5)).foregroundStyle(palette.text)
        .accessibilityElement(children: .combine)
    }
}

/// Exactly what will run (principle 3): a command, a diff, a URL or the tool's arguments, in SF Mono, wrapping and
/// scrolling, never cut short; hidden characters shown as visible marks (review r1 F16). Commands keep their own
/// left-to-right direction inside Arabic screens.
struct CodeInputView: View {
    let input: CodeInput
    @Environment(\.palette) private var palette

    private var ground: Color { palette.isNight ? Tok.ink2 : Tok.paper }
    private var ink: Color { palette.isNight ? Tok.paper : Tok.ink2 }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            switch input.kind {
            case .diff: diff
            case .command, .url, .text: block(input.text)
            }
            if CodeWords.hasHidden(input.text) || (input.lines ?? []).contains(where: { CodeWords.hasHidden($0.text) }) {
                CodeNotice(icon: "eye", text: Text("This has hidden or direction-changing characters. Each one is shown as ⟦U+…⟧ where it sits."))
            }
        }
        .environment(\.layoutDirection, .leftToRight)
    }

    private func block(_ text: String) -> some View {
        Text(verbatim: CodeWords.revealHidden(text))
            .font(.system(size: 13, design: .monospaced)).lineSpacing(4)
            .foregroundStyle(ink)
            .multilineTextAlignment(.leading)
            .textSelection(.enabled)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(12)
            .background(RoundedRectangle(cornerRadius: Tok.corner).fill(ground))
            .overlay(RoundedRectangle(cornerRadius: Tok.corner).stroke(palette.line, lineWidth: 1))
            .accessibilityLabel(Text(verbatim: text))
    }

    private var diff: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text(verbatim: input.path ?? "").font(Tok.sans(12, medium: true)).lineLimit(1).truncationMode(.middle)
                Spacer()
                Text(verbatim: input.text).font(Tok.sans(12, medium: true))
            }
            .foregroundStyle(palette.text)
            .padding(.horizontal, 10).padding(.vertical, 7)
            .overlay(alignment: .bottom) { Rectangle().fill(palette.line).frame(height: 1) }
            ForEach(Array((input.lines ?? []).enumerated()), id: \.offset) { _, line in
                HStack(alignment: .firstTextBaseline, spacing: 0) {
                    Text(verbatim: line.kind == .removed ? "−" : line.kind == .added ? "+" : " ")
                        .font(.system(size: 12, weight: .medium, design: .monospaced))
                        .foregroundStyle(palette.quiet)
                        .frame(width: 22, alignment: .center)
                    Text(verbatim: CodeWords.revealHidden(line.text))
                        .font(.system(size: 11.6, design: .monospaced)).lineSpacing(3)
                        .foregroundStyle(ink.opacity(line.kind == .removed ? 0.7 : 1))
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .padding(.vertical, 2).padding(.trailing, 8)
                .background(lineGround(line.kind))
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text(verbatim: "\(line.kind == .removed ? String(localized: "Removed") : line.kind == .added ? String(localized: "Added") : ""): \(line.text)"))
            }
        }
        .background(RoundedRectangle(cornerRadius: Tok.corner).fill(ground))
        .clipShape(RoundedRectangle(cornerRadius: Tok.corner))
        .overlay(RoundedRectangle(cornerRadius: Tok.corner).stroke(palette.line, lineWidth: 1))
    }

    private func lineGround(_ k: CodeDiffLine.Kind) -> Color {
        switch k {
        case .removed: palette.isNight ? Tok.paper.opacity(0.04) : Tok.ink.opacity(0.06)
        case .added: palette.isNight ? Tok.paper.opacity(0.12) : Tok.tint1
        case .context: .clear
        }
    }
}

/// The list header's small ink button (figure 01's New).
struct CodeSmallButtonStyle: ButtonStyle {
    @Environment(\.palette) private var palette
    @Environment(\.isEnabled) private var enabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(Tok.sans(14, medium: true))
            .foregroundStyle(palette.onAccent)
            .padding(.leading, 10).padding(.trailing, 12)
            .frame(height: 34)
            .background(RoundedRectangle(cornerRadius: Tok.corner).fill(palette.accent.opacity(configuration.isPressed ? 0.85 : 1)))
            .opacity(enabled ? 1 : 0.4)
            .contentShape(Rectangle())
    }
}

/// A row of equal segments, the chosen one filled with ink (the sketch's `c-seg4` and `c-acct`).
struct CodeSegments<Value: Hashable>: View {
    struct Item { var value: Value; var title: String; var detail: String? }
    let items: [Item]
    @Binding var selection: Value
    var height: CGFloat = 40
    /// The account switch draws its frame in ink; other segments in the hairline.
    var strong = false
    @Environment(\.palette) private var palette

    var body: some View {
        HStack(spacing: 0) {
            ForEach(Array(items.enumerated()), id: \.offset) { i, item in
                let on = item.value == selection
                Button { withAnimation(Tok.feedback) { selection = item.value } } label: {
                    VStack(spacing: 2) {
                        Text(verbatim: item.title).font(Tok.sans(item.detail == nil ? 12.5 : 15, medium: true)).lineLimit(1)
                            .minimumScaleFactor(0.8)
                        if let d = item.detail {
                            Text(verbatim: d).font(.system(size: 11, design: .monospaced)).lineLimit(1)
                                .foregroundStyle(on ? (palette.isNight ? Tok.ink : Tok.tint2) : palette.quiet)
                        }
                    }
                    .foregroundStyle(on ? palette.onAccent : palette.head)
                    .frame(maxWidth: .infinity).frame(height: height)
                    .background(on ? palette.accent : .clear)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(on ? .isSelected : [])
                if i < items.count - 1, !strong {
                    Rectangle().fill(palette.line).frame(width: 1, height: height)
                }
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: Tok.corner))
        .overlay(RoundedRectangle(cornerRadius: Tok.corner).stroke(strong ? palette.head : palette.line, lineWidth: 1))
    }
}

/// The failed shape: a small rust diamond, the only rust, always next to a word.
struct CodeDiamond: View {
    var size: CGFloat = 7
    var body: some View {
        RoundedRectangle(cornerRadius: 1).fill(Tok.rust).frame(width: size, height: size).rotationEffect(.degrees(45))
            .frame(width: size * 1.5, height: size * 1.5)
            .accessibilityHidden(true)
    }
}

extension View {
    /// Claude's words keep their own direction (PRD-code section 10): an English plan or reply reads left to right
    /// inside Arabic Ferry, and Arabic prose reads right to left inside English Ferry. The block fills the width, so its
    /// own start edge is where it lines up.
    func ownDirection(_ text: String) -> some View {
        ownDirection(text, rtl: CodeWords.isRightToLeft(text))
    }

    /// The same, with the direction already decided (Markdown blocks look past code spans, lane threads T2).
    func ownDirection(_ text: String, rtl: Bool) -> some View {
        frame(maxWidth: .infinity, alignment: .leading)
            .environment(\.layoutDirection, rtl ? .rightToLeft : .leftToRight)
    }
}

/// A navigation bar's subtitle on iOS 26 (`navigationSubtitle`); earlier systems leave it out, and the caller draws it
/// under the bar if it matters there (lane threads T3).
struct NavSubtitle: ViewModifier {
    let text: String
    func body(content: Content) -> some View {
        // Always applied on iOS 26, empty or not, so a session whose facts arrive later keeps its page (review F15).
        if #available(iOS 26.0, *) {
            content.navigationSubtitle(text)
        } else {
            content
        }
    }
}
