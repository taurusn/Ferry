import ActivityKit
import SwiftUI
import WidgetKit
import FerryKit

/// Lane push, step 3 (PRD-code CODE-ISL-1 to 6): the Live Activity on the Lock Screen and in the Dynamic Island.
/// Commands and diffs never show here (CODE-ISL-6); every update carries a 60 s stale date, after which it reads
/// "Last heard 14:20" (CODE-ISL-4).
@main
struct FerryWidgets: WidgetBundle {
    var body: some Widget { CodeLiveActivity() }
}

struct CodeLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: CodeActivityAttributes.self) { context in
            LockView(attributes: context.attributes, state: context.state, stale: context.isStale)
                .activityBackgroundTint(Tok.paper)
                .activitySystemActionForegroundColor(Tok.ink)
                .widgetURL(URL(string: "ferry://code"))
        } dynamicIsland: { context in
            let s = context.state
            return DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Text("Claude Code").font(Tok.sans(13, medium: true, fixed: true)).foregroundStyle(Tok.paper)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    CountText(state: s).font(Tok.sans(13, medium: true, fixed: true)).foregroundStyle(Tok.paper)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    ExpandedBottom(host: context.attributes.hostID, state: s, stale: context.isStale)
                }
            } compactLeading: {
                MarkView(mark: s.waiting > 0 ? .waiting : s.working > 0 ? .working : .quiet, color: Tok.paper)
            } compactTrailing: {
                CompactTrailing(state: s).foregroundStyle(Tok.paper)
            } minimal: {
                HStack(spacing: 3) {
                    MarkView(mark: s.waiting > 0 ? .waiting : .working, color: Tok.paper)
                    if s.waiting > 0 { Text("\(s.waiting)").font(Tok.sans(12, medium: true, fixed: true)).foregroundStyle(Tok.paper) }
                }
            }
            .keylineTint(Tok.sage)
            .widgetURL(URL(string: "ferry://code"))
        }
    }
}

/// The state's mark by shape, never by colour alone (CODE-LIST-3): a filled square waits, a ring works.
struct MarkView: View {
    let mark: CodeActivityState.Mark
    let color: Color

    var body: some View {
        switch mark {
        case .waiting: Rectangle().fill(color).frame(width: 9, height: 9)
        case .working: Circle().stroke(color, lineWidth: 1.5).frame(width: 9, height: 9)
        case .done: Image(systemName: "checkmark").font(.system(size: 9, weight: .bold)).foregroundStyle(color)
        case .failed: Rectangle().stroke(color, lineWidth: 1.5).frame(width: 9, height: 9)
        case .quiet: Circle().fill(color.opacity(0.5)).frame(width: 5, height: 5)
        }
    }
}

/// "1 needs you", "2 working".
struct CountText: View {
    let state: CodeActivityState
    var body: some View {
        if state.waiting > 0 { Text("\(state.waiting) needs you") } else if state.working > 0 { Text("\(state.working) working") } else { Text("Quiet") }
    }
}

/// The countdown in the system's own timer text, so it keeps counting between pushes (CODE-ISL-2, R2-17).
struct CompactTrailing: View {
    let state: CodeActivityState
    var body: some View {
        if state.waiting > 0, let end = state.blocksAt, end > Date() {
            Text(timerInterval: Date()...end, countsDown: true).monospacedDigit().font(Tok.sans(13, medium: true, fixed: true))
                .frame(maxWidth: 44)
        } else {
            Text("\(state.waiting > 0 ? state.waiting : state.working)").font(Tok.sans(13, medium: true, fixed: true))
        }
    }
}

/// The session's title: in the clear from the phone's own updates, or opened from the Mac's sealed copy with this
/// phone's push key for that Mac (shared keychain group); nil when the account shows counts only.
extension CodeActivityState.Row {
    func shownTitle(host: String) -> String? {
        if let title { return title }
        guard let s = sealed, let keys = PushKeys.load(hostID: host),
              let d = try? PushSeal.open(s.b, ephemeral: s.e, phone: keys.phone, macKey: keys.macKey) else { return nil }
        return String(decoding: d, as: UTF8.self)
    }
}

struct ExpandedBottom: View {
    let host: String
    let state: CodeActivityState
    let stale: Bool
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            if let ask = state.ask {
                Text(ask).font(Tok.sans(14, medium: true, fixed: true)).foregroundStyle(Tok.paper)
                if let account = state.askAccount { Text(account).font(Tok.sans(12, fixed: true)).foregroundStyle(Tok.sage) }
                Text("Open Ferry to read the whole command.").font(Tok.sans(12, fixed: true)).foregroundStyle(Tok.sage)
            } else if let row = state.rows.first {
                Text(row.shownTitle(host: host) ?? row.account).font(Tok.sans(14, medium: true, fixed: true)).foregroundStyle(Tok.paper).lineLimit(1)
                Text(row.line).font(Tok.sans(12, fixed: true)).foregroundStyle(Tok.sage)
            }
            Heard(state: state, stale: stale).font(Tok.sans(11, fixed: true)).foregroundStyle(Tok.sage)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// "as of 14:20", or "Last heard 14:20" once the stale date passed (CODE-ISL-4).
struct Heard: View {
    let state: CodeActivityState
    let stale: Bool
    var body: some View {
        let time = state.heard.formatted(date: .omitted, time: .shortened)
        Text(stale ? "Last heard \(time)" : "as of \(time)")
    }
}

struct LockView: View {
    let attributes: CodeActivityAttributes
    let state: CodeActivityState
    let stale: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                Text("Claude Code on \(attributes.hostName)").font(Tok.sans(13, medium: true, fixed: true)).foregroundStyle(Tok.ink).lineLimit(1)
                Spacer()
                Heard(state: state, stale: stale).font(Tok.sans(11, fixed: true)).foregroundStyle(Tok.sage)
            }
            if state.rows.isEmpty {
                Text("Nothing working or waiting.").font(Tok.sans(13, fixed: true)).foregroundStyle(Tok.sage)
            }
            ForEach(Array(state.rows.enumerated()), id: \.offset) { _, row in
                // The session's title first (what it is about), then its state, then the account as a small tag.
                HStack(spacing: 8) {
                    MarkView(mark: stale ? .quiet : row.mark, color: Tok.ink)
                    Text(row.shownTitle(host: attributes.hostID) ?? row.account)
                        .font(Tok.sans(13, medium: true, fixed: true)).foregroundStyle(Tok.ink2).lineLimit(1)
                    Text(row.line).font(Tok.sans(12, fixed: true)).foregroundStyle(Tok.sage).lineLimit(1).layoutPriority(1)
                    Spacer(minLength: 0)
                    if row.shownTitle(host: attributes.hostID) != nil {
                        Text(row.account.uppercased()).font(Tok.sans(9.5, medium: true, fixed: true)).tracking(0.6)
                            .foregroundStyle(Tok.sage).lineLimit(1).fixedSize()
                    }
                }
            }
        }
        .padding(14)
    }
}
