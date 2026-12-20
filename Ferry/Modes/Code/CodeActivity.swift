import SwiftUI
import FerryKit

extension CodeSessionInfo {
    var ref: CodeSessionRef { CodeSessionRef(account: account, sessionID: sessionID) }
}

extension AppModel {
    func canInspect(_ item: CodeModel.Reply) -> Bool {
        guard codeGrant.contains(.screen), isPreviewing || connection?.state == .connected else { return false }
        switch item.receipt.state {
        case .draft, .unclear, .typing, .uncertain: return true
        default: return false
        }
    }

    func checkOnScreen(_ id: UUID) {
        guard let item = code.trackedReplies.first(where: { $0.id == id }), canInspect(item) else { return }
        code.inspectedReply = id
        mode = .screen
    }
}

extension CodeModel {
    static func replyStatus(_ item: CodeModel.Reply) -> Text {
        if item.uploading { return Text("Sending to the Mac") }
        switch item.receipt.state {
        case .previous: return Text("Waiting for the previous reply")
        case .checking: return Text("Checking the session")
        case .reconnecting: return Text("Checking again. Claude’s session list is unavailable.")
        case .turn: return Text("Sends when Claude finishes this turn")
        case .question: return Text("Waits until Claude's question is answered")
        case .typing: return Text("Sends once no one is typing in that window at the Mac")
        case .draft: return Text("There’s a draft in Claude on the Mac. Your reply waits until the prompt is empty.")
        case .unclear: return Text("This could be a suggestion or a draft. Switch away from iTerm on the Mac so Ferry can check.")
        case .sending: return Text("Entering your reply")
        case .stopping: return Text("Stopping the reply")
        case .confirming: return Text("Checking delivery")
        case .cancelled: return Text("Cancelled before typing")
        case .failed, .uncertain: return Text(verbatim: MacWords.local(item.receipt.message ?? "Delivery is unknown. Check the session before sending again."))
        case .delivered: return Text("Delivered")
        }
    }

}

/// A per-Mac overview. Keep the same receipt IDs and wait reasons as the conversation.
@available(iOS 26.0, *)
struct CodeActivityStrip: View {
    @Environment(AppModel.self) private var model
    @Environment(\.palette) private var palette
    @State private var presented: Activity?
    @State private var jump: CodeSessionRef?
    @State private var review: String?
    @State private var inspect: UUID?
    @State private var restore: UUID?
    @State private var cancelID: UUID?
    @State private var failure: String?

    private enum Activity: String, Identifiable {
        case working, attention, pending
        var id: String { rawValue }
        var title: LocalizedStringKey {
            switch self {
            case .working: "Working"
            case .attention: "Needs you"
            case .pending: "Pending replies"
            }
        }
    }

    private var code: CodeModel { model.code }
    private var active: [CodeSessionInfo] { code.sessions.filter { $0.state == .working } }
    private var requests: [CodeSessionInfo] { code.sessions.filter { $0.state == .needsYou || code.ask(forSession: $0) != nil } }
    private var orphaned: [CodeAsk] {
        code.asks.filter { a in !code.sessions.contains { $0.account == a.account && $0.sessionID == a.sessionID } }
    }
    private var pending: [CodeModel.Reply] { code.trackedReplies.filter { !$0.receipt.state.final } }

    private var unresolved: [CodeModel.Reply] { code.trackedReplies.filter { $0.receipt.state.needsReview } }

    var body: some View {
        if code.snapshot != nil, model.codeGrant.seesCode {
            HStack(spacing: 2) {
                item(.working, "waveform", active.count, "Working")
                item(.attention, "bubble.left", code.needsYouCount, "Needs you")
                if unresolved.isEmpty {
                    item(.pending, "clock", pending.count, "Pending")
                } else {
                    let total = pending.count + unresolved.count
                    item(.pending, "exclamationmark.circle", total, total == 1 ? "Reply" : "Replies")
                }
            }
            .padding(4)
            .glassEffect(.regular, in: .capsule)
            .sheet(item: $presented, onDismiss: finish) { which in
                NavigationStack {
                    List {
                        if let c = model.connection, c.state != .connected {
                            Label("Last known status. Reconnect to the Mac for updates.", systemImage: "wifi.slash")
                                .font(.subheadline)
                        }
                        if let failure {
                            Text(verbatim: failure).foregroundStyle(Tok.rust)
                        }
                        switch which {
                        case .pending:
                            if !unresolved.isEmpty {
                                Section("Check delivery") {
                                    ForEach(unresolved) { pendingRow($0) }
                                }
                            }
                            if code.trackedReplies.isEmpty { Text("No pending replies") }
                            ForEach(pending) { pendingRow($0) }
                            let recent = code.trackedReplies.filter { $0.receipt.state == .cancelled }
                            if !recent.isEmpty {
                                Section("Recent replies") {
                                    ForEach(recent) { pendingRow($0) }
                                }
                            }
                        case .attention:
                            if requests.isEmpty && orphaned.isEmpty { Text("No requests right now") }
                            ForEach(requests) { sessionRow($0) }
                            ForEach(orphaned) { ask in
                                Button { review = ask.id; presented = nil } label: { Text(verbatim: ask.sessionTitle) }
                            }
                        case .working:
                            if active.isEmpty { Text("No sessions running") }
                            ForEach(active) { sessionRow($0) }
                        }
                    }
                    .refreshable {
                        if let connection = model.connection {
                            failure = await code.refreshStatus(connection)
                        }
                    }
                    .scrollContentBackground(.hidden)
                    .background(palette.ground)
                    .navigationTitle(which == .pending && !unresolved.isEmpty ? "Replies" : which.title)
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        ToolbarItem(placement: .confirmationAction) {
                            Button("Done") { presented = nil }
                        }
                    }
                    .confirmationDialog("Cancel this reply?", isPresented: Binding(
                        get: { cancelID != nil }, set: { if !$0 { cancelID = nil } }
                    ), presenting: cancelID) { id in
                        Button("Cancel reply", role: .destructive) {
                            guard let item = pending.first(where: { $0.id == id }) else { return }
                            code.cancel(item) { failure = $0 }
                        }
                        Button("Keep waiting", role: .cancel) {}
                    }
                }
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
            }
        }
    }

    private func item(_ activity: Activity, _ symbol: String, _ count: Int, _ title: LocalizedStringKey) -> some View {
        let urgent = (activity == .attention && count > 0) || (activity == .pending && !unresolved.isEmpty)
        return Button {
            failure = nil
            presented = activity
        } label: {
            HStack(spacing: 4) {
                Image(systemName: symbol).imageScale(.small)
                Text(count.formatted()).monospacedDigit()
                Text(title).lineLimit(1).minimumScaleFactor(0.75)
            }
            .font(Tok.sans(13, medium: true))
            .foregroundStyle(urgent ? palette.onAccent : palette.head)
            .padding(.horizontal, 4)
            .frame(maxWidth: .infinity, minHeight: 44)
            .background(urgent ? palette.accent : .clear, in: Capsule())
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(title))
        .accessibilityValue(count.formatted())
        .accessibilityIdentifier("activity.\(activity.id)")
    }

    private func sessionRow(_ s: CodeSessionInfo) -> some View {
        let ref = CodeSessionRef(account: s.account, sessionID: s.sessionID)
        let ask = code.ask(forSession: s)
        return Button {
            if let ask { review = ask.id } else { jump = ref }
            presented = nil
        } label: {
            VStack(alignment: .leading, spacing: 6) {
                Text(verbatim: s.title).font(Tok.sans(17, medium: true))
                Text(verbatim: ref.isCodex ? "Codex" : "Claude").font(.caption).foregroundStyle(.secondary)
                if code.hasDraft(ref) {
                    Label("Draft", systemImage: "pencil").font(.caption)
                }
                if s.state == .needsYou && ref.isCodex {
                    Text("Answer in Codex on the Mac.").font(Tok.sans(14))
                } else if let line = ask?.what ?? s.latest {
                    Text(verbatim: line).font(Tok.sans(14)).foregroundStyle(.secondary)
                }
            }
        }
    }

    private func pendingRow(_ item: CodeModel.Reply) -> some View {
        let ref = item.receipt.session
        let session = code.sessions.first { $0.sessionID == ref.sessionID && $0.account == ref.account }
        return VStack(alignment: .leading, spacing: 12) {
            Text(verbatim: session?.title ?? "Claude").font(Tok.sans(16, medium: true))
            if !item.text.isEmpty { Text(verbatim: item.text).lineLimit(5).font(Tok.sans(17)) }
            if item.receipt.photos > 0 { Text(verbatim: CodeModel.photoCount(item.receipt.photos)) }
            CodeModel.replyStatus(item).font(Tok.sans(15)).foregroundStyle(.secondary)
            if model.canInspect(item) {
                Button {
                    inspect = item.id
                    presented = nil
                } label: {
                    Label("Check on Screen", systemImage: "display").frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent).tint(palette.accent).foregroundStyle(palette.onAccent)
            }
            HStack {
                if item.receipt.state.canCancel && !item.uploading {
                    Button("Cancel reply", role: .destructive) { cancelID = item.id }
                        .buttonStyle(.bordered)
                        .disabled(!model.isPreviewing && model.connection?.state != .connected)
                }
                if session != nil {
                    Button("Open chat") { jump = ref; presented = nil }
                        .buttonStyle(.bordered)
                    if item.receipt.state.final && item.hasOriginal && !code.hasDraft(ref) && item.receipt.state != .uncertain {
                        Button("Edit reply") { jump = ref; restore = item.id; presented = nil }
                            .buttonStyle(.borderedProminent).tint(palette.accent).foregroundStyle(palette.onAccent)
                    }
                }
            }
        }.padding(.vertical, 6)
    }

    private func finish() {
        defer { jump = nil; review = nil; cancelID = nil; inspect = nil; restore = nil }
        if let inspect { model.checkOnScreen(inspect); return }
        if let review, let ask = code.asks.first(where: { $0.id == review }) { model.reviewHere(ask) }
        if let jump, code.openRef != jump,
           let session = code.sessions.first(where: { $0.account == jump.account && $0.sessionID == jump.sessionID }) {
            code.openFromList(session)
        }
        if let restore, code.openRef == jump, let item = code.pendingReplies.first(where: { $0.id == restore }) {
            code.dismiss(item, restore: true)
        }
    }
}
