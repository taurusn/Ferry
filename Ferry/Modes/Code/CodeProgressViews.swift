import SwiftUI
import FerryKit

// Lane rest (PRD-code 6.12, 6.13; figures 19 and 20 of `docs/design/code-screens.src.html`): where the work is, in the
// list, the session header and the status table, without asking Claude; the watchdog's word on it.

/// A thin segmented bar with "4/8". Claude's own count is drawn dotted, a task list solid (figure 19).
struct CodeStepsBar: View {
    let done: Int
    let total: Int
    /// Claude's count from `report_progress` (dotted), else the task tools (solid).
    var claudes: Bool = true
    /// The bar's widest; the session header's one line keeps it short.
    var width: CGFloat = 160
    @Environment(\.palette) private var palette

    var body: some View {
        HStack(spacing: 8) {
            HStack(spacing: 2) {
                ForEach(0..<min(total, 24), id: \.self) { i in
                    let on = i < Int((Double(done) / Double(max(total, 1)) * Double(min(total, 24))).rounded())
                    Rectangle().fill(on ? palette.head : palette.line).frame(height: claudes ? 3 : 4)
                        .overlay { if claudes, !on { Rectangle().stroke(palette.line, style: StrokeStyle(lineWidth: 1, dash: [2, 2])) } }
                }
            }
            .frame(maxWidth: width)
            Text(verbatim: "\(done)/\(total)").font(Tok.sans(12, medium: true)).foregroundStyle(palette.text).monospacedDigit()
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(claudes ? String(localized: "Claude's count: \(done) of \(total) steps") : String(localized: "\(done) of \(total) tasks"))
    }
}

/// Under the session's title, in one line (review F8): the count and what Claude is doing now, with how long; the
/// working-memory mark past 80 percent; the watchdog's word under it when it has one. Next, the estimate and the
/// health line are in the status table, one tap away (CODE-PROG-2, 4, 5, 7; CODE-WATCH-5).
struct CodeProgressHeader: View {
    let progress: CodeProgress
    let working: Bool
    var openTable: () -> Void
    @Environment(\.palette) private var palette

    var body: some View {
        TimelineView(.periodic(from: .now, by: 10)) { ctx in
            Button(action: openTable) {
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 8) {
                        if let c = progress.counted {
                            CodeStepsBar(done: c.done, total: c.total, claudes: progress.done != nil, width: 56).fixedSize()
                        }
                        Text(verbatim: nowLine(ctx.date) ?? health(ctx.date)).font(Tok.sans(13)).foregroundStyle(palette.text)
                            .lineLimit(1).truncationMode(.tail)
                        Spacer(minLength: 4)
                        if let share = progress.contextShare, share > 0.8 {
                            Text("Working memory \(Int((share * 100).rounded()))%").font(Tok.sans(12, medium: true)).foregroundStyle(Tok.rust).lineLimit(1)
                        }
                        if progress.watching { Icon(name: "eye", size: 12).foregroundStyle(palette.quiet) }
                        Icon(name: "chevron.forward", size: 10).foregroundStyle(palette.quiet)
                    }
                    .frame(minHeight: 28)
                    if let n = progress.notice {
                        Text(verbatim: MacWords.local(n)).font(Tok.sans(12.5, medium: true)).foregroundStyle(progress.alarm ? Tok.rust : palette.head)
                    }
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .combine)
            .accessibilityHint("Opens the status table")
        }
    }

    /// The step and how long it has been going; the estimate is in the table.
    private func nowLine(_ now: Date) -> String? {
        var parts: [String] = []
        if let s = progress.step, !s.isEmpty { parts.append(CodeWords.own(s)) }
        if working, let since = progress.workingSince { parts.append(String(localized: "working \(CodeWords.span(now.timeIntervalSince(since)))")) }
        // Claude added steps: said once beside the grown bar (CODE-PROG-1).
        if let a = progress.added, a > 0 { parts.append(String(localized: "+\(a) steps")) }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }

    private func health(_ now: Date) -> String {
        var parts: [String] = []
        if let a = progress.lastActivity { parts.append(String(localized: "Active \(CodeWords.span(now.timeIntervalSince(a))) ago")) }
        if let share = progress.contextShare {
            parts.append(String(localized: "Working memory \(Int((share * 100).rounded()))%") + (share > 0.8 ? " ●" : ""))
        } else if let t = progress.contextTokens {
            parts.append(String(localized: "\(t / 1000)k tokens in context"))
        }
        if progress.keepingAwake { parts.append(String(localized: "Mac kept awake")) }
        return parts.joined(separator: " · ")
    }
}

/// The status table (CODE-PROG-7): since you looked, steps with the time each took, health, and where each number
/// comes from; Watch by hand; Ask Claude queues "status in a table" (Steer).
struct CodeStatusSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.palette) private var palette
    @Environment(\.dismiss) private var dismiss

    private var code: CodeModel { model.code }

    var body: some View {
        let p = code.openInfo?.progress ?? CodeProgress()
        let since = code.lastLooked
        ScrollView {
            VStack(alignment: .leading, spacing: 6) {
                Text("Status").font(Tok.serif(24)).foregroundStyle(palette.head)
                Eyebrow(text: "Since you looked").padding(.top, 10)
                let changes = code.changesSinceLooked
                if changes.isEmpty {
                    Text(since.map { String(localized: "No change since \(CodeWords.clock($0))") } ?? String(localized: "First look at this session."))
                        .font(Tok.sans(14)).foregroundStyle(palette.text)
                } else {
                    ForEach(Array(changes.enumerated()), id: \.offset) { _, line in
                        Text(verbatim: line).font(Tok.sans(14)).foregroundStyle(palette.text)
                    }
                }
                Eyebrow(text: "Steps").padding(.top, 12)
                if p.steps.isEmpty, p.counted == nil {
                    Text("No count: Claude has not reported steps and the session keeps no task list.").font(Tok.sans(14)).foregroundStyle(palette.text)
                }
                ForEach(Array(p.steps.enumerated()), id: \.offset) { i, s in
                    let took = i > 0 ? s.at.timeIntervalSince(p.steps[i - 1].at) : nil
                    row(String(localized: "Done"), s.name, took.map { CodeWords.span($0) } ?? CodeWords.clock(s.at))
                }
                if let now = p.step { row(String(localized: "Now"), now, p.counted.map { "\($0.done)/\($0.total)" } ?? "") }
                if let next = p.nextVisible { row(String(localized: "Next"), next, p.estimate ?? "") }
                Eyebrow(text: "Health").padding(.top, 12)
                if let a = p.lastActivity { row(String(localized: "Last activity"), CodeWords.clock(a), "") }
                if let share = p.contextShare { row(String(localized: "Working memory"), "\(Int((share * 100).rounded()))%", "") }
                else if let t = p.contextTokens { row(String(localized: "Context"), "\(t / 1000)k tokens", String(localized: "window unknown")) }
                if let r = p.reportedAt { row(String(localized: "Claude's report"), CodeWords.clock(r), "") }
                if let n = p.notice { row(String(localized: "Watchdog"), MacWords.local(n), "") }
                Text("Steps and the estimate are Claude's own report through Ferry's tool; tasks come from Claude Code's task list; activity and working memory from the transcript. Ferry never makes a number up from time.")
                    .font(Tok.sans(12)).foregroundStyle(palette.quiet).fixedSize(horizontal: false, vertical: true).padding(.top, 8)
                Toggle(isOn: Binding(get: { p.watching }, set: { code.watchSession($0) })) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Watch this session").font(Tok.sans(15, medium: true)).foregroundStyle(palette.head)
                        Text(p.watchReason.map { String(localized: "Watching: \(MacWords.local($0))") } ?? String(localized: "Ferry Host keeps an eye on it at the Mac and says once if it goes quiet or stops."))
                            .font(Tok.sans(12.5)).foregroundStyle(palette.text)
                    }
                }
                .tint(palette.accent)
                .padding(.top, 12)
                if canSteer {
                    Button {
                        code.say(text: String(localized: "Status in a table, please: where it is, what changed, what is next, anything stuck."))
                        dismiss()
                    } label: { Text("Ask Claude for a status table") }
                    .buttonStyle(LoomButtonStyle(kind: .line, height: 48))
                    .padding(.top, 10)
                }
            }
            .padding(.horizontal, 16).padding(.top, 20).padding(.bottom, 24)
        }
    }

    private var canSteer: Bool {
        #if DEBUG
        if CodeFixture.active { return true }
        #endif
        return (model.connection?.permissions ?? []).contains(.codeSteer)
    }

    private func row(_ label: String, _ value: String, _ trail: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Text(verbatim: label).font(Tok.sans(12.5, medium: true)).foregroundStyle(palette.quiet).frame(width: 96, alignment: .leading)
            Text(verbatim: CodeWords.own(value)).font(Tok.sans(14)).foregroundStyle(palette.head).lineLimit(2)
            Spacer(minLength: 4)
            Text(verbatim: trail).font(Tok.sans(12)).foregroundStyle(palette.text).monospacedDigit()
        }
        .padding(.vertical, 5)
        .overlay(alignment: .bottom) { Rectangle().fill(palette.line).frame(height: 1) }
    }
}
