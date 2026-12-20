import SwiftUI
import FerryKit

/// Code: every Claude Code and Codex session on the Mac in one list, the ones that need you on top (PRD-code 6.2).
struct CodeView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.palette) private var palette
    var nativeShell = false
    @State private var showFolded = false
    @Environment(\.verticalSizeClass) private var vSize
    /// The row whose Remove from list waits for its confirmation.
    @State private var removing: CodeSessionInfo?

    private var code: CodeModel { model.code }
    private var c: MacConnection? { model.connection }

    private var grant: Permissions {
        #if DEBUG
        if CodeFixture.active { return CodeFixture.grant }
        #endif
        return c?.permissions ?? []
    }

    var body: some View {
        @Bindable var code = model.code
        // Read here, so a session the model opens (a row, the chip, a banner, an alert) pushes at once: the binding's
        // getter alone is not watched.
        let open = code.openRef != nil
        // Apple's own navigation: the "Sessions" title, New in the toolbar, and a session pushed with the system
        // back button (lane threads T3; Hatim, 2026-11-14: every control is the native one by default). The model
        // still decides which session is open, so the chip, a banner and an alert push it the same way.
        NavigationStack {
            list
                .navigationTitle("Sessions")
                // Inline, so New shares the title's row and the first session sits higher under Ferry's own band
                // (review F8).
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    if nativeShell && !model.isPreviewing {
                        ToolbarItem(placement: .topBarLeading) {
                            Button { model.showMore = true } label: { Label("More", systemImage: "ellipsis") }
                        }
                    }
                    // New session (figure 01): shown once the Mac's list is here; the sheet explains a missing Steer.
                    if grant.contains(.codeAnswer), code.snapshot != nil {
                        ToolbarItem(placement: .topBarTrailing) {
                            Button { code.openNew() } label: { Label("New session", systemImage: "plus") }
                        }
                    }
                }
                .containerBackground(.clear, for: .navigation)
                // Only a back from Code itself closes the session (review F7): if SwiftUI writes false while the
                // stack is torn down for another mode, the session, its draft and its photos stay for the way back.
                .navigationDestination(isPresented: Binding(get: { open },
                                                            set: { if !$0, code.openRef != nil, model.mode == .code { code.closeSession() } })) {
                    CodeSessionView()
                        .padding(.horizontal, 16)
                        .containerBackground(.clear, for: .navigation)
                }
        }
        // The bar spans the screen, as Apple's does; the shell's side margin is taken back here.
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if #available(iOS 26.0, *), nativeShell, !open {
                CodeActivityStrip().padding(.horizontal, 16).padding(.bottom, 6)
            }
        }
        .padding(.horizontal, nativeShell ? 0 : (vSize == .compact ? -8 : -12))
        .onAppear {
            code.setWatching(true, connection: c)
            code.setVisible(true)
        }
        .onDisappear {
            code.setWatching(false, connection: c)
            code.setVisible(false)
        }
        .sheet(isPresented: nativeShell ? .constant(false) : $code.cardOpen, onDismiss: { code.closed() }) {
            CodeCardSheet()
                .environment(\.palette, palette)
                .presentationDetents([.fraction(0.86), .large])
                .presentationDragIndicator(.visible)
                .presentationBackground(palette.raised)
                .presentationCornerRadius(14)
        }
        .confirmationDialog("Remove this session from the list?", isPresented: Binding(get: { removing != nil }, set: { if !$0 { removing = nil } }),
                            titleVisibility: .visible, presenting: removing) { s in
            Button("Remove from list") { code.remove(CodeSessionRef(account: s.account, sessionID: s.sessionID)) }
            Button("Cancel", role: .cancel) {}
        } message: { _ in
            Text("It stops if it is still working and leaves the list. Its conversation is kept, so Resume can open it again.")
        }
        .sheet(isPresented: $code.newOpen) {
            CodeNewSheet()
                .environment(\.palette, palette)
                .presentationDetents([.large])
                .presentationDragIndicator(.visible)
                .presentationBackground(palette.raised)
                .presentationCornerRadius(14)
        }
    }

    private var list: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                content
            }
            .padding(.horizontal, 16).padding(.bottom, 24)
        }
        .scrollIndicators(.hidden)
        .refreshable {
            if let c, let error = await code.refreshStatus(c) { model.notice = error }
        }
    }

    @ViewBuilder private var content: some View {
        if !grant.seesCode {
            empty(icon: "lock", title: "Code is off for this phone",
                  text: "Allow Codex or Claude Code for this phone in Ferry Host settings on the Mac.")
        } else if c?.state == .locked && !grant.contains(.codeWhileLocked) {
            empty(icon: "lock", title: "The Mac is locked", text: "Unlock the Mac to see sessions.")
        } else if let snap = code.snapshot {
            notices(snap.status)
            if snap.sessions.isEmpty && snap.asks.isEmpty {
                empty(icon: "terminal", title: "No sessions right now",
                      text: "Open a session on the Mac. Sessions allowed for this phone appear here.")
            } else {
                TimelineView(.periodic(from: .now, by: 1)) { ctx in
                    groups(snap, now: ctx.date)
                }
            }
        } else {
            HStack(spacing: 10) {
                WeaveIndicator(lineWidth: 1.6).frame(width: 34)
                Text("Reading the sessions on the Mac").font(Tok.sans(14)).foregroundStyle(palette.text)
            }
            .padding(.top, 28)
        }
    }

    // MARK: States

    @ViewBuilder private func notices(_ status: CodeStatus) -> some View {
        if c?.state == .locked, !grant.contains(.codeWhileLocked) {
            CodeNotice(icon: "lock", text: Text("The Mac is locked. Unlock it to answer, or turn on \"Also while the Mac is locked\" for this phone in Ferry Host."))
                .padding(.top, 12)
        }
        if grant.contains(.codeAnswer), status.hooks != .connected {
            CodeNotice(icon: "link", text: Text(verbatim: status.message.map(MacWords.local) ?? hookWords(status.hooks))).padding(.top, 12)
        }
    }

    private func hookWords(_ s: CodeHookState) -> String {
        switch s {
        case .connected: ""
        case .notConnected: String(localized: "Connect Claude Code in Ferry Host's settings on the Mac. Until then sessions show here, but nothing can be answered.")
        case .blockedByPolicy: String(localized: "A policy on the Mac lets only managed hooks run, so sessions cannot be answered from the phone.")
        case .tooOld: String(localized: "Claude Code on the Mac is older than Ferry supports. Update it there.")
        case .noClaude: String(localized: "Ferry Host could not find Claude Code on the Mac.")
        case .helperMissing: String(localized: "Ferry's helper is missing on the Mac. Connect Claude Code again in Ferry Host's settings.")
        }
    }

    private func empty(icon: String, title: LocalizedStringKey, text: LocalizedStringKey) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Icon(name: icon, size: 22).foregroundStyle(palette.head)
            Text(title).font(Tok.serif(22)).foregroundStyle(palette.head)
            Text(text).font(Tok.sans(14)).foregroundStyle(palette.text).fixedSize(horizontal: false, vertical: true)
        }
        .padding(.top, 28)
    }

    // MARK: Groups (CODE-LIST-4)

    private enum SectionKind { case attention, check, pending, draft, working, done, folded }

    @ViewBuilder private func groups(_ snap: CodeSnapshot, now: Date) -> some View {
        // Keep actual questions first. Never put an idle session with an
        // outstanding reply, a delivery failure or a local draft under Done.
        let grouped = Dictionary(grouping: snap.sessions) { session -> SectionKind in
            let ref = session.ref
            if session.state == .needsYou || code.ask(forSession: session) != nil { return .attention }
            if let reply = code.attention(for: ref) {
                return reply.receipt.state.needsReview ? .check : .pending
            }
            if code.hasDraft(ref) { return .draft }
            if session.state == .working { return .working }
            return session.state == .failed || session.state == .stopped ? .folded : .done
        }
        let newest: ([CodeSessionInfo]) -> [CodeSessionInfo] = { $0.sorted { $0.since > $1.since } }
        let needs = (grouped[.attention] ?? []).sorted { a, b in
            // Oldest waiting first among needs-you, the order the cards come in.
            (code.ask(forSession: a)?.arrivedAt ?? a.since) < (code.ask(forSession: b)?.arrivedAt ?? b.since)
        }
        let working = newest(grouped[.working] ?? [])
        let done = newest(grouped[.done] ?? [])
        let folded = newest(grouped[.folded] ?? [])
        // Asks whose session is not in the list yet still need a row.
        let orphanAsks = snap.asks.filter { a in !snap.sessions.contains { $0.sessionID == a.sessionID && $0.account == a.account } }

        if !needs.isEmpty || !orphanAsks.isEmpty {
            header("Needs you", count: needs.count + orphanAsks.count)
            ForEach(needs) { s in row(s, now: now) }
            ForEach(orphanAsks) { a in orphanRow(a, now: now) }
        }
        if let check = grouped[.check] {
            header("Check delivery", count: check.count)
            ForEach(newest(check)) { s in row(s, now: now) }
        }
        if let pending = grouped[.pending] {
            header("Pending replies", count: pending.count)
            ForEach(newest(pending)) { s in row(s, now: now) }
        }
        if let drafts = grouped[.draft] {
            header("Drafts", count: drafts.count)
            ForEach(newest(drafts)) { s in row(s, now: now) }
        }
        if !working.isEmpty {
            header("Working", count: working.count)
            ForEach(working) { s in row(s, now: now) }
        }
        if !done.isEmpty {
            // Its own key: "Done" is also the buttons' word, and Arabic says them differently (انتهت, تم).
            header("\(String(localized: "code.group.done", defaultValue: "Done"))", count: done.count)
            ForEach(done) { s in row(s, now: now) }
        }
        if !folded.isEmpty {
            // Apple's disclosure control folds them (lane threads T3).
            DisclosureGroup(isExpanded: $showFolded) {
                ForEach(folded) { s in row(s, now: now) }
            } label: {
                HStack(spacing: 8) {
                    if folded.contains(where: { $0.state == .failed }) { CodeMark(state: .failed) } else { CodeMark(state: .stopped) }
                    Text("Failed and stopped · \(folded.count)").font(Tok.sans(13)).foregroundStyle(palette.text)
                }
                .frame(minHeight: 44)
            }
            .tint(palette.quiet)
            .padding(.top, 6)
        }
    }

    private func header(_ title: LocalizedStringKey, count: Int) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Eyebrow(text: title)
            Text(verbatim: count.formatted()).font(Tok.sans(11, medium: true, fixed: true)).foregroundStyle(palette.quiet)
            Spacer()
        }
        .padding(.top, 18).padding(.bottom, 6)
        .overlay(alignment: .bottom) { Rectangle().fill(palette.line).frame(height: 1) }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }

    // MARK: Rows (CODE-LIST-2, 3)

    @ViewBuilder private func row(_ s: CodeSessionInfo, now: Date) -> some View {
        let ask = code.ask(forSession: s)
        let body = rowBody(title: s.title, mark: s.state, ask: ask, latest: s.latest ?? s.waitingFor,
                           folder: s.folder, branch: s.branch, place: s.place,
                           time: timeWord(s, ask: ask, now: now), account: s.account,
                           progress: s.state == .working || s.state == .needsYou ? s.progress : nil,
                           draft: code.hasDraft(s.ref), reply: code.attention(for: s.ref))
        // Any row opens its session; a needs-you row opens its card on top first (CODE-READ-1).
        Button { code.openFromList(s) } label: { body }
            .buttonStyle(.plain)
            .accessibilityHint(ask != nil ? "Opens what it asks, then the session" : "Opens the conversation")
            // Press and hold: a background session can leave the list (2026-11-11).
            .contextMenu {
                if removable(s) {
                    Button { removing = s } label: { Label("Remove from list", systemImage: "trash") }
                }
            }
    }

    private func removable(_ s: CodeSessionInfo) -> Bool {
        guard s.kind == .background, grant.contains(.codeSteer) else { return false }
        #if DEBUG
        if CodeFixture.active { return true }
        #endif
        return c?.supportsRemove == true
    }

    private func orphanRow(_ a: CodeAsk, now: Date) -> some View {
        Button { code.openFromAsk(a) } label: {
            rowBody(title: a.sessionTitle, mark: .needsYou, ask: a, latest: nil, folder: a.folder, branch: a.branch, place: a.place,
                    time: a.blocksAt.map { CodeWords.left($0, now: now) } ?? CodeWords.age(a.arrivedAt, now: now), account: a.account)
        }
        .buttonStyle(.plain)
    }

    private func timeWord(_ s: CodeSessionInfo, ask: CodeAsk?, now: Date) -> String {
        if let until = ask?.blocksAt, until > now { return CodeWords.left(until, now: now) }
        switch s.state {
        case .done, .failed, .stopped: return CodeWords.clock(s.since)
        default: return CodeWords.age(ask?.arrivedAt ?? s.since, now: now)
        }
    }

    private func rowBody(title: String, mark: CodeSessionState, ask: CodeAsk?, latest: String?, folder: String,
                         branch: String?, place: String, time: String, account: String, progress: CodeProgress? = nil,
                         draft: Bool = false, reply: CodeModel.Reply? = nil) -> some View {
        HStack(alignment: .top, spacing: 10) {
            CodeMark(state: mark).padding(.top, 1)
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: title).font(Tok.sans(15, medium: true)).foregroundStyle(palette.head).lineLimit(2)
                if let ask {
                    waiting(ask).font(Tok.sans(13)).foregroundStyle(palette.text).lineLimit(2)
                } else if let reply {
                    HStack(spacing: 5) {
                        Image(systemName: reply.receipt.state.needsReview ? "exclamationmark.circle" : "clock")
                        CodeModel.replyStatus(reply)
                    }
                    .font(Tok.sans(13, medium: true)).foregroundStyle(palette.head).lineLimit(3)
                } else if let latest {
                    Text(verbatim: MacWords.local(latest)).font(Tok.sans(13)).foregroundStyle(palette.text).lineLimit(2)
                }
                Text(verbatim: [CodeWords.ltr([CodeWords.folderName(folder), branch].compactMap { $0 }.joined(separator: " · ")), MacWords.local(place)].joined(separator: " · "))
                    .font(Tok.sans(12)).foregroundStyle(palette.quiet).lineLimit(1).truncationMode(.middle)
                // Where the work is, in the row (CODE-PROG-10): a thin segmented bar and "4/8", only when counted.
                if let p = progress {
                    if let c = p.counted { CodeStepsBar(done: c.done, total: c.total, claudes: p.done != nil).padding(.top, 4) }
                    if let n = p.notice {
                        Text(verbatim: MacWords.local(n)).font(Tok.sans(12, medium: true)).foregroundStyle(p.alarm ? Tok.rust : palette.text)
                    }
                }
            }
            Spacer(minLength: 4)
            VStack(alignment: .trailing, spacing: 6) {
                Text(verbatim: time).font(Tok.sans(12)).foregroundStyle(palette.text).monospacedDigit().lineLimit(1)
                if code.showsAccounts || account == CodeSessionRef.codexAccount { CodeTag(text: code.accountName(account)) }
                if draft {
                    Label("Draft", systemImage: "pencil").font(Tok.sans(12, medium: true)).foregroundStyle(palette.head)
                }
            }
        }
        .padding(.vertical, 10)
        .overlay(alignment: .bottom) { Rectangle().fill(palette.line).frame(height: 1) }
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }

    /// "Approval · `rm -rf …`": the command in mono when it is a command.
    private func waiting(_ ask: CodeAsk) -> Text {
        // The list counts sessions; a session with more than one ask says how many more, so the card's
        // "n waiting" never contradicts the group count.
        let more = code.asks.filter { $0.sessionID == ask.sessionID && $0.account == ask.account }.count - 1
        let tail = more > 0 ? Text(verbatim: " · " + String(localized: "\(more) more waiting")) : Text(verbatim: "")
        if ask.kind == .permission, let input = ask.input, input.kind == .command {
            let first = input.text.split(separator: "\n").first.map(String.init) ?? input.text
            return Text(verbatim: "\(CodeWords.kindWord(.permission)) · ")
                + Text(verbatim: CodeWords.ltr(CodeWords.revealHidden(first))).font(.system(size: 12, design: .monospaced)) + tail
        }
        return Text(verbatim: CodeWords.waitingLine(ask)) + tail
    }
}
