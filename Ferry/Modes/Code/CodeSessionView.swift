import SwiftUI
import UIKit
import FerryKit

/// One session: its conversation read from the transcript and followed live (CODE-READ-1 to 4), with the composer
/// for a background session (CODE-SAY-1, 2) or Type at the Mac for one living in a terminal app (CODE-SAY-4).
/// Figure 08 of `docs/design/code-screens.src.html`.
struct CodeSessionView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.palette) private var palette
    @State private var factsOpen = false
    /// Tool lines opened to their detail.
    @State private var opened: Set<String> = []
    @State private var confirmInterrupt = false
    @State private var confirmStop = false
    @State private var confirmRemove = false
    @State private var confirmBring = false
    @State private var typeFailure: String?
    /// The reader is at (or the conversation does not reach past) the top: older entries load.
    @State private var nearTop = false
    @FocusState private var field: Bool
    /// Conversation or Terminal (figure 09), for every session; a session in a terminal app explains its Terminal side.
    @State private var tab: SessionTab = .conversation
    @Environment(\.verticalSizeClass) private var vSize
    enum SessionTab: Hashable { case conversation, terminal }

    private var code: CodeModel { model.code }
    private var c: MacConnection? { model.connection }

    private var grant: Permissions {
        #if DEBUG
        if CodeFixture.active { return CodeFixture.grant }
        #endif
        return c?.permissions ?? []
    }

    private var info: CodeSessionInfo? { code.openInfo }
    private var hint: CodeModel.SessionHint? { code.openHint }
    private var title: String { info?.title ?? hint?.title ?? "" }
    private var folder: String { info?.folder ?? code.facts?.folder ?? hint?.folder ?? "" }
    private var branch: String? { info?.branch ?? code.facts?.branch }
    private var place: String { info?.place ?? hint?.place ?? "" }
    private var background: Bool { info.map { $0.kind == .background } ?? hint?.background ?? true }
    private var modelID: String? { code.facts?.model ?? info?.model }

    private var showsTerminal: Bool { tab == .terminal && background && code.openRef != nil }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if showsTerminal, vSize == .compact {
                compactHeader
            } else {
                header
            }
            if showsTerminal, let r = code.openRef {
                CodeTerminalPane(ref: r, granted: grant.normalizedForCode.contains(.codeTerminal))
                    .padding(.top, vSize == .compact ? 4 : 8).padding(.bottom, 8)
            } else if tab == .terminal, !background {
                // A session living in a terminal app has no terminal Ferry can attach to until it runs in the
                // background here (CODE-SAY-4): say so, and offer Bring here and Type at the Mac.
                terminalAppPane.padding(.top, 12)
                Spacer(minLength: 0)
                bottomNotes.padding(.bottom, 8)
            } else {
                conversation
                bottom.padding(.top, 6).padding(.bottom, 8)
            }
        }
        // A session brought here from the Terminal tab opens its terminal; any other change of session starts on
        // the conversation.
        .onChange(of: code.openRef) { _, _ in
            tab = code.openTerminalNext ? .terminal : .conversation
            code.openTerminalNext = false
        }
        .sheet(isPresented: $factsOpen) {
            CodeFactsSheet(title: title, accountName: code.openRef.map { code.accountName($0.account) } ?? "",
                           ref: code.openRef, facts: code.facts, info: info, folder: folder, place: place)
                .environment(\.palette, palette)
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
                .presentationBackground(palette.raised)
                .presentationCornerRadius(14)
        }
        .confirmationDialog("Interrupt this turn?", isPresented: $confirmInterrupt, titleVisibility: .visible) {
            Button("Interrupt") { code.interrupt() }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("The turn stops; the session stays.")
        }
        .confirmationDialog("Stop this session?", isPresented: $confirmStop, titleVisibility: .visible) {
            Button("Stop the session") { code.stop() }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("The session ends; its conversation is kept.")
        }
        .confirmationDialog("Remove this session from the list?", isPresented: $confirmRemove, titleVisibility: .visible) {
            Button("Remove from list") { if let r = code.openRef { code.remove(r) } }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("It stops if it is still working and leaves the list. Its conversation is kept, so Resume can open it again.")
        }
        .confirmationDialog("Bring this session here?", isPresented: $confirmBring, titleVisibility: .visible) {
            Button("Bring here") { code.bringHere() }
            Button("Cancel", role: .cancel) { code.openTerminalNext = false }
        } message: {
            Text("Ferry sends /bg to its iTerm window. The conversation goes on in the background, where you can reply from here. The first time, macOS asks at the Mac whether Ferry Host may control iTerm.")
        }
        .sheet(isPresented: Bindable(model.code).paletteOpen) {
            CodePaletteSheet()
                .environment(\.palette, palette)
                .presentationDetents([.large])
                .presentationDragIndicator(.visible)
                .presentationBackground(palette.raised)
                .presentationCornerRadius(14)
        }
        .sheet(isPresented: Bindable(model.code).statusOpen) {
            CodeStatusSheet()
                .environment(\.palette, palette)
                .presentationDetents([.large])
                .presentationDragIndicator(.visible)
                .presentationBackground(palette.raised)
                .presentationCornerRadius(14)
        }
        .sheet(item: Bindable(model.code).pickerOpen) { kind in
            CodeQuickPickerSheet(kind: kind)
                .environment(\.palette, palette)
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
                .presentationBackground(palette.raised)
                .presentationCornerRadius(14)
        }
        // A menu only the terminal draws: the Terminal tab with the command typed, not sent (CODE-CMD-4).
        .onChange(of: code.terminalRequest) { _, req in
            guard let req else { return }
            code.terminalRequest = nil
            field = false
            if background, grant.normalizedForCode.contains(.codeTerminal) {
                tab = .terminal
                code.terminal.typeWhenOpen(req)
            } else {
                typeFailure = String(localized: "\(req) opens a menu only the terminal draws. Turn on Terminal for this phone at the Mac, or run it at the Mac.")
            }
        }
        // Typing "/" first opens the palette, as the terminal's own menu does (CODE-CMD-2).
        .onChange(of: code.draft) { old, new in
            guard controls, new.hasPrefix("/"), !old.hasPrefix("/"), !code.paletteOpen else { return }
            code.openPalette(query: new)
        }
        .onChange(of: field) { _, on in code.composing = on }
        // Keys on the bar: the keyboard goes where this session takes typing, never blind to the Mac's front app.
        .onChange(of: code.keysRequest) { _, _ in keys() }
        #if DEBUG
        // Test runs only: `FERRY_CODE_FOCUS=1` puts the cursor in the composer, so the software keyboard shows.
        .task {
            guard CodeFixture.env["FERRY_CODE_FOCUS"] != nil else { return }
            try? await Task.sleep(for: .milliseconds(1500))
            field = true
        }
        #endif
        .onDisappear { code.composing = false }
        #if DEBUG
        .onChange(of: code.entries.count) { _, _ in
            // Test runs only: `FERRY_CODE_OPENTOOLS` opens tool lines (`1` for all, or ids separated by commas).
            guard let v = CodeFixture.env["FERRY_CODE_OPENTOOLS"] else { return }
            let tools = code.entries.filter { $0.kind == .tool }.map(\.id)
            opened = v == "1" ? Set(tools) : Set(v.split(separator: ",").map(String.init))
        }
        #endif
    }

    // MARK: Header (CODE-READ-4)

    private var header: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                CodeBack(title: "Sessions") {
                    field = false
                    code.closeSession()
                }
                Spacer()
                Button { factsOpen = true } label: {
                    HStack(spacing: 5) {
                        Icon(name: "info.circle", size: 16)
                        Text("Facts").font(Tok.sans(13, medium: true))
                    }
                    .foregroundStyle(palette.head)
                    .frame(height: 32).contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityHint("Model, permission mode, folder and session ID")
            }
            Button { factsOpen = true } label: {
                VStack(alignment: .leading, spacing: 3) {
                    HStack(alignment: .firstTextBaseline, spacing: 10) {
                        Text(verbatim: title).font(Tok.serif(22)).foregroundStyle(palette.head).lineLimit(1)
                        Spacer(minLength: 0)
                        if code.showsAccounts, let r = code.openRef { CodeTag(text: code.accountName(r.account)) }
                    }
                    whereLine
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .padding(.top, 2)
            // Where the work is, answered before the transcript (CODE-PROG-2 to 5, figure 19).
            if let p = info?.progress, !showsTerminal {
                CodeProgressHeader(progress: p, working: info?.state == .working || info?.state == .needsYou) { code.statusOpen = true }
                    .padding(.top, 8)
            }
            // Every session has both sides; a session in a terminal app explains its Terminal side (Hatim, 20:2x).
            tabs.padding(.top, 10)
        }
        .padding(.bottom, 6)
    }

    /// Sideways with the terminal open: one slim row, so the terminal keeps the height (CODE-TERM-3).
    private var compactHeader: some View {
        HStack(spacing: 12) {
            CodeBack(title: "Sessions") {
                field = false
                code.closeSession()
            }
            Text(verbatim: title).font(Tok.sans(13, medium: true)).foregroundStyle(palette.head).lineLimit(1)
            Spacer(minLength: 8)
            tabs.frame(width: 240)
        }
    }

    /// Conversation and Terminal, as figure 09 draws them.
    private var tabs: some View {
        HStack(spacing: 0) {
            tabButton("Conversation", .conversation)
            Rectangle().fill(palette.line).frame(width: 1)
            tabButton("Terminal", .terminal)
        }
        .frame(height: 34)
        .overlay(RoundedRectangle(cornerRadius: Tok.corner).stroke(palette.line, lineWidth: 1))
        .clipShape(RoundedRectangle(cornerRadius: Tok.corner))
    }

    private func tabButton(_ text: LocalizedStringKey, _ t: SessionTab) -> some View {
        let on = tab == t
        return Button {
            field = false
            withAnimation(Tok.feedback) { tab = t }
        } label: {
            Text(text).font(Tok.sans(13, medium: true))
                .foregroundStyle(on ? palette.onAccent : palette.head)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(on ? palette.head : Color.clear)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    /// `Satr  sync-p2p · Background · Opus 5.5`
    private var whereLine: some View {
        HStack(spacing: 5) {
            Icon(name: "folder", size: 13)
            Text(verbatim: CodeWords.folderName(folder)).lineLimit(1)
            if branch != nil {
                Icon(name: "arrow.triangle.branch", size: 13).padding(.leading, 2)
            }
            Text(verbatim: (branch == nil ? "· " : "") + [branch.map(CodeWords.ltr), MacWords.local(place), modelID.map(CodeWords.modelName)].compactMap { $0 }.joined(separator: " · "))
                .lineLimit(1).truncationMode(.middle)
        }
        .font(Tok.sans(12)).foregroundStyle(palette.quiet)
        .accessibilityElement(children: .combine)
    }

    // MARK: Conversation (CODE-READ-1 to 3)

    private var conversation: some View {
        let ids = Set(code.entries.map(\.id))
        // Entries inside a subagent's run fold under its task line; one whose task line is not loaded stays visible.
        var top = code.entries.filter { e in e.parent.map { !ids.contains($0) } ?? true }
        let kids = Dictionary(grouping: code.entries.filter { e in e.parent.map { ids.contains($0) } ?? false }, by: { $0.parent ?? "" })
        // The call still running is the working line; it is not drawn twice (one place per signal).
        if info?.state == .working, let i = top.lastIndex(where: { $0.kind == .tool }), top[i].result == nil, kids[top[i].id] == nil {
            top.remove(at: i)
        }
        return ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                switch code.readState {
                case .loading:
                    HStack(spacing: 10) {
                        WeaveIndicator(lineWidth: 1.6).frame(width: 34)
                        Text("Reading the conversation").font(Tok.sans(14)).foregroundStyle(palette.text)
                    }
                    .padding(.top, 24)
                case .failed(let why):
                    CodeFailLine(text: why).padding(.top, 16)
                case .loaded:
                    if code.hasMore { older }
                    if let note = code.startedNote {
                        CodeNotice(icon: "info.circle", text: Text(verbatim: note)).padding(.top, 12)
                    }
                    if top.isEmpty, code.queued.isEmpty {
                        Text("Nothing in this conversation yet.").font(Tok.sans(14)).foregroundStyle(palette.text).padding(.top, 20)
                    }
                    ForEach(top) { e in entry(e, kids: kids[e.id] ?? []) }
                    ForEach(Array(code.queued.enumerated()), id: \.offset) { _, q in queuedReply(q) }
                    working
                }
            }
            .padding(.top, 8).padding(.bottom, 14)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .scrollIndicators(.hidden)
        // Opens on the newest entries and stays there as new ones arrive; a short conversation still reads from the top.
        .defaultScrollAnchor(.bottom, for: .initialOffset)
        .defaultScrollAnchor(.bottom, for: .sizeChanges)
        .defaultScrollAnchor(.top, for: .alignment)
        .scrollDismissesKeyboard(.interactively)
        .onScrollGeometryChange(for: Bool.self) { g in g.contentOffset.y < 160 } action: { _, near in
            nearTop = near
            loadOlderIfNear()
        }
        // A page shorter than the screen never scrolls: keep loading until it fills or the start is reached.
        .onChange(of: code.entries.count) { _, _ in loadOlderIfNear() }
        .task(id: code.firstPageAt) {
            try? await Task.sleep(for: .milliseconds(900))
            loadOlderIfNear()
        }
        .mask {
            VStack(spacing: 0) {
                LinearGradient(colors: [.clear, .black], startPoint: .top, endPoint: .bottom).frame(height: 18)
                Rectangle()
            }
        }
    }

    /// Older entries load on scroll, once the first page has been drawn at the bottom.
    private func loadOlderIfNear() {
        guard nearTop, let at = code.firstPageAt, Date().timeIntervalSince(at) > 0.8 else { return }
        code.loadOlder()
    }

    private var older: some View {
        Button { code.loadOlder() } label: {
            HStack(spacing: 10) {
                if code.loadingOlder {
                    WeaveIndicator(lineWidth: 1.4).frame(width: 26, height: 11)
                    Text("Reading earlier entries").font(Tok.sans(12.5)).foregroundStyle(palette.text)
                } else {
                    Icon(name: "arrow.up", size: 14).foregroundStyle(palette.quiet)
                    Text("Earlier entries").font(Tok.sans(12.5, medium: true)).foregroundStyle(palette.head)
                }
                Spacer()
            }
            .frame(height: 36).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(code.loadingOlder)
    }

    @ViewBuilder private func entry(_ e: CodeEntry, kids: [CodeEntry]) -> some View {
        switch e.kind {
        case .prompt: prompt(e)
        case .reply: CodeMarkdown(text: e.text).padding(.vertical, 7)
        case .tool: tool(e, kids: kids)
        case .note: note(e)
        }
    }

    /// Your prompt: a rule on its leading edge, the time above (`c-you`).
    private func prompt(_ e: CodeEntry) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text("You · \(CodeWords.clock(e.time))").textCase(.uppercase)
                .font(Tok.sans(10, medium: true, fixed: true)).tracking(1.2).foregroundStyle(palette.quiet)
            Text(verbatim: e.text).font(Tok.sans(14.5)).foregroundStyle(palette.head)
                .fixedSize(horizontal: false, vertical: true).textSelection(.enabled)
        }
        .padding(.leading, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .overlay(alignment: .leading) { Rectangle().fill(palette.head).frame(width: 2) }
        // The whole block, rule included, takes the direction of what you wrote (section 10).
        .ownDirection(e.text)
        .padding(.top, 14).padding(.bottom, 8)
        .accessibilityElement(children: .combine)
    }

    /// A reply Ferry Host holds until Claude's question is answered (CODE-SAY-1).
    private func queuedReply(_ text: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text("You · queued").textCase(.uppercase)
                .font(Tok.sans(10, medium: true, fixed: true)).tracking(1.2).foregroundStyle(palette.quiet)
            Text(verbatim: text).font(Tok.sans(14.5)).foregroundStyle(palette.head.opacity(0.75))
                .fixedSize(horizontal: false, vertical: true)
                .ownDirection(text)
            HStack(spacing: 6) {
                Icon(name: "clock", size: 13)
                Text("Waits until Claude's question is answered")
            }
            .font(Tok.sans(12)).foregroundStyle(palette.text).padding(.top, 2)
        }
        .padding(.leading, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .overlay(alignment: .leading) { Rectangle().fill(Tok.tint3).frame(width: 2) }
        .padding(.top, 14).padding(.bottom, 8)
        .accessibilityElement(children: .combine)
    }

    /// One line per tool ("Ran make test"), opening to its input and result; a subagent's steps fold under it.
    private func tool(_ e: CodeEntry, kids: [CodeEntry]) -> some View {
        let isOpen = opened.contains(e.id)
        return VStack(alignment: .leading, spacing: 0) {
            Button {
                withAnimation(Tok.feedback) {
                    if isOpen { opened.remove(e.id) } else { opened.insert(e.id) }
                }
            } label: {
                HStack(alignment: .center, spacing: 9) {
                    Group {
                        if e.isError { CodeDiamond() } else { Icon(name: Self.icon(for: e.tool), size: 15).foregroundStyle(palette.quiet) }
                    }
                    .frame(width: 15)
                    toolLine(e, steps: kids.count)
                        .lineLimit(isOpen ? 4 : 1).truncationMode(.tail)
                    Spacer(minLength: 0)
                }
                .padding(.vertical, 5)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityHint(isOpen ? "Hides the detail" : "Shows the input and the result")
            if isOpen {
                toolDetail(e, kids: kids).padding(.leading, 24).padding(.top, 2).padding(.bottom, 8)
            }
        }
    }

    private func toolLine(_ e: CodeEntry, steps: Int) -> Text {
        var t = Text(verbatim: MacWords.local(e.text)).font(.system(size: 12, design: .monospaced)).foregroundStyle(palette.text)
        if e.isError {
            t = t + Text(verbatim: " · " + String(localized: "failed")).font(.system(size: 12, design: .monospaced)).foregroundStyle(palette.head)
        }
        if steps > 0 {
            t = t + Text(verbatim: " · " + String(localized: "\(steps) steps")).font(.system(size: 12, design: .monospaced)).foregroundStyle(palette.quiet)
        }
        return t
    }

    @ViewBuilder private func toolDetail(_ e: CodeEntry, kids: [CodeEntry]) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            if let d = e.detail, !d.isEmpty { mono(d) }
            if let r = e.result, !r.isEmpty {
                HStack(spacing: 6) {
                    if e.isError { CodeDiamond(size: 6) }
                    Eyebrow(text: e.isError ? "Failed" : "Result")
                }
                .padding(.top, 2)
                mono(r)
            } else if kids.isEmpty {
                Text("No result yet.").font(Tok.sans(12)).foregroundStyle(palette.quiet)
            }
            if e.truncated {
                Text("Cut short here; the whole of it is in the transcript on the Mac.").font(Tok.sans(12)).foregroundStyle(palette.quiet)
            }
            if !kids.isEmpty {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(kids) { k in nested(k) }
                }
                .padding(.leading, 10)
                .overlay(alignment: .leading) { Rectangle().fill(palette.line).frame(width: 1) }
                .padding(.top, 2)
            }
        }
    }

    /// A step inside a subagent's run: smaller, never opening further.
    @ViewBuilder private func nested(_ k: CodeEntry) -> some View {
        switch k.kind {
        case .tool:
            HStack(spacing: 8) {
                if k.isError { CodeDiamond(size: 6) } else { Icon(name: Self.icon(for: k.tool), size: 13).foregroundStyle(palette.quiet) }
                toolLine(k, steps: 0).lineLimit(1)
            }
            .padding(.vertical, 3)
        case .reply, .prompt:
            Text(verbatim: k.text).font(Tok.sans(13)).foregroundStyle(k.kind == .prompt ? palette.quiet : palette.text)
                .lineLimit(4).padding(.vertical, 4)
        case .note:
            Text(verbatim: MacWords.local(k.text)).font(Tok.sans(12)).foregroundStyle(palette.quiet).padding(.vertical, 3)
        }
    }

    private func mono(_ s: String) -> some View {
        Text(verbatim: CodeWords.revealHidden(s))
            .font(.system(size: 11.5, design: .monospaced)).lineSpacing(3)
            .foregroundStyle(palette.isNight ? Tok.paper : Tok.ink2)
            .multilineTextAlignment(.leading)
            .textSelection(.enabled)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(10)
            .background(RoundedRectangle(cornerRadius: Tok.corner).fill(palette.isNight ? Tok.ink2 : Tok.paper))
            .overlay(RoundedRectangle(cornerRadius: Tok.corner).stroke(palette.line, lineWidth: 1))
            .environment(\.layoutDirection, .leftToRight)
    }

    /// A quiet line from Claude Code or Ferry (`c-block`): interrupted, compacted, a blocked call. Rust only for an error.
    private func note(_ e: CodeEntry) -> some View {
        HStack(alignment: .top, spacing: 9) {
            Group {
                if e.isError { CodeDiamond().padding(.top, 2) } else { Icon(name: "info.circle", size: 14).foregroundStyle(palette.quiet) }
            }
            Text(verbatim: MacWords.local(e.text)).font(Tok.sans(12.5)).foregroundStyle(palette.text).fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 10).padding(.vertical, 8)
        .overlay(RoundedRectangle(cornerRadius: Tok.corner).stroke(palette.line, style: StrokeStyle(lineWidth: 1, dash: [3, 3])))
        .padding(.vertical, 6)
        .accessibilityElement(children: .combine)
    }

    /// The working line: the mark drawing and the latest step, while the session works (CODE-READ-2).
    @ViewBuilder private var working: some View {
        if let i = info, i.state == .working {
            HStack(spacing: 10) {
                WeaveIndicator(lineWidth: 1.6).frame(width: 30, height: 13)
                Text(verbatim: i.latest.map(MacWords.local) ?? String(localized: "Working")).font(Tok.sans(13.5)).foregroundStyle(palette.head).lineLimit(2)
            }
            .padding(.top, 12)
            .accessibilityElement(children: .combine)
        }
    }

    static func icon(for tool: String?) -> String {
        guard let tool else { return "gearshape" }
        switch tool {
        case "Bash", "BashOutput", "KillShell", "KillBash": return "terminal"
        case "Read", "NotebookRead": return "eye"
        case "Glob", "Grep", "LS", "ToolSearch": return "magnifyingglass"
        case "Edit", "MultiEdit", "Write", "NotebookEdit": return "pencil"
        case "WebFetch", "WebSearch": return "globe"
        case "Task", "Agent": return "square.stack"
        case "TodoWrite", "TaskCreate", "TaskUpdate": return "checklist"
        case "AskUserQuestion": return "questionmark.bubble"
        case "ExitPlanMode", "EnterPlanMode": return "list.bullet.rectangle"
        default: return tool.hasPrefix("mcp__") ? "puzzlepiece.extension" : "gearshape"
        }
    }

    // MARK: Terminal side of a session living in a terminal app

    private var terminalAppPane: some View {
        VStack(alignment: .leading, spacing: 12) {
            // One sentence says what this side offers: Bring here exists for iTerm only.
            if place.lowercased().hasPrefix("iterm") {
                CodeNotice(icon: "macwindow", text: Text("This session runs in \(MacWords.local(place)). Ferry shows a session's terminal once it runs in the background on the Mac. Bring it here to open it, or type at the Mac."))
            } else {
                CodeNotice(icon: "macwindow", text: Text("This session runs in \(MacWords.local(place)). Ferry shows a session's terminal once it runs in the background on the Mac, and only iTerm sessions can be brought there from the phone. Type at the Mac instead."))
            }
            if let ask = code.openAsk { waitingRow(ask) }
            if controls, place.lowercased().hasPrefix("iterm") {
                if grant.contains(.codeSteer) {
                    Button { code.openTerminalNext = true; confirmBring = true } label: {
                        HStack(spacing: 8) {
                            if code.controlBusy { WeaveIndicator(color: palette.onAccent, lineWidth: 1.2).frame(width: 20) }
                            else { Icon(name: "square.stack", size: 17) }
                            Text("Bring here")
                        }
                    }
                    .buttonStyle(LoomButtonStyle(kind: .fill, height: 52))
                    .disabled(code.openAsk != nil || code.controlBusy)
                } else {
                    quietField(icon: "lock", text: Text("Bringing it here needs Steer. Turn it on at the Mac."))
                }
            }
            Button { typeAtMac() } label: {
                HStack(spacing: 8) {
                    Icon(name: "keyboard", size: 17)
                    Text("Type at the Mac")
                }
            }
            .buttonStyle(LoomButtonStyle(kind: .line, height: 52))
        }
    }

    /// Failures and notes under the Terminal side, as under the composer.
    @ViewBuilder private var bottomNotes: some View {
        if let f = code.sayFailure ?? typeFailure {
            CodeFailLine(text: f)
        } else if let n = code.controlNote {
            CodeNotice(icon: "checkmark", text: Text(verbatim: n))
        }
    }

    // MARK: Bottom: the composer, or Type at the Mac (CODE-SAY-1, 2, 4)

    @ViewBuilder private var bottom: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let f = code.sayFailure ?? typeFailure {
                CodeFailLine(text: f)
            } else if let n = code.controlNote {
                CodeNotice(icon: "checkmark", text: Text(verbatim: n))
            }
            if !background {
                terminalApp
            } else if !grant.contains(.codeSteer) {
                quietField(icon: "lock", text: Text("Replying needs Steer. Turn it on at the Mac."))
            } else if let ask = code.openAsk {
                waitingRow(ask)
            } else if c?.state == .locked {
                quietField(icon: "lock", text: Text("The Mac is locked. Unlock it to reply."))
            } else {
                composer
            }
        }
    }

    private var composer: some View {
        @Bindable var code = model.code
        let stopped = info?.state == .stopped
        return VStack(alignment: .leading, spacing: 8) {
            // One row, as figure 08 draws it: Commands, how careful, the model, Interrupt or stop (CODE-SAY-2, 3).
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    if controls, !stopped {
                        chip(label: Text(verbatim: "/").font(.system(size: 14, weight: .semibold, design: .monospaced)), text: Text("Commands")) {
                            field = false
                            code.openPalette()
                        }
                        .accessibilityLabel("Commands")
                        chip(label: nil, text: Text(verbatim: CodeWords.mode(code.facts?.permissionMode ?? info?.permissionMode ?? "default")), down: true) {
                            field = false
                            code.pickerOpen = .mode
                        }
                        .accessibilityLabel("How careful: \(CodeWords.mode(code.facts?.permissionMode ?? "default"))")
                        if let m = modelID {
                            chip(label: nil, text: Text(verbatim: CodeWords.modelName(m)), down: true) {
                                field = false
                                code.pickerOpen = .model
                            }
                            .accessibilityLabel("Model: \(CodeWords.modelName(m))")
                        }
                    }
                    if !stopped {
                        Menu {
                            Button { confirmInterrupt = true } label: { Label("Interrupt the turn", systemImage: "stop.circle") }
                            Button { confirmStop = true } label: { Label("Stop the session", systemImage: "power") }
                            if removable {
                                Button { confirmRemove = true } label: { Label("Remove from list", systemImage: "trash") }
                            }
                        } label: {
                            HStack(spacing: 5) {
                                Icon(name: "stop.circle", size: 14)
                                Text("Interrupt or stop")
                                Icon(name: "chevron.down", size: 11).foregroundStyle(palette.quiet)
                            }
                            .font(Tok.sans(12, medium: true)).foregroundStyle(palette.head)
                            .padding(.horizontal, 10).frame(height: 30).glass()
                        }
                        .accessibilityLabel("Interrupt or stop the session")
                    } else if removable {
                        Button { confirmRemove = true } label: {
                            HStack(spacing: 5) {
                                Icon(name: "trash", size: 13)
                                Text("Remove from list")
                            }
                            .font(Tok.sans(12, medium: true)).foregroundStyle(palette.head)
                            .padding(.horizontal, 10).frame(height: 30).glass()
                        }
                        .buttonStyle(.plain)
                    }
                    if code.controlBusy { WeaveIndicator(lineWidth: 1.2).frame(width: 22) }
                }
                .padding(.vertical, 1)
            }
            HStack(alignment: .bottom, spacing: 8) {
                TextField("Reply to Claude", text: $code.draft, axis: .vertical)
                    .font(Tok.sans(15)).foregroundStyle(palette.head)
                    .lineLimit(1...5)
                    .focused($field)
                    .disabled(code.saying)
                    .padding(.vertical, 15)
                if code.draft.isEmpty {
                    // The iOS keyboard's own dictation: the mic here only brings the keyboard up.
                    Button { field = true } label: {
                        Icon(name: "mic", size: 20).foregroundStyle(palette.head).frame(width: 36, height: 52)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Dictate a reply")
                }
                Button { code.say() } label: {
                    Group {
                        if code.saying {
                            WeaveIndicator(color: palette.onAccent, lineWidth: 1.3).frame(width: 24)
                        } else {
                            Icon(name: "arrow.up", size: 20)
                        }
                    }
                    .foregroundStyle(palette.onAccent)
                    .frame(width: 40, height: 40)
                    .background(RoundedRectangle(cornerRadius: Tok.corner).fill(palette.accent))
                }
                .buttonStyle(.plain)
                .disabled(code.saying || code.draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                .opacity(code.draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && !code.saying ? 0.4 : 1)
                .padding(.bottom, 6)
                .accessibilityLabel("Send to Claude")
            }
            .padding(.leading, 14).padding(.trailing, 6)
            .frame(minHeight: 52)
            .glass()
        }
    }

    /// While the session waits on you nothing is typed into it; a tap opens what it asks.
    /// A background session on a Mac that can take it off Claude Code's list (2026-11-11).
    private var removable: Bool {
        guard background, grant.contains(.codeSteer) else { return false }
        #if DEBUG
        if CodeFixture.active { return true }
        #endif
        return c?.supportsRemove == true
    }

    /// The Mac serves the palette and the quick controls (lane rest).
    private var controls: Bool {
        #if DEBUG
        if CodeFixture.active { return true }
        #endif
        return c?.supportsControls == true
    }

    private func chip(label: Text?, text: Text, down: Bool = false, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 5) {
                if let label { label }
                text.lineLimit(1)
                if down { Icon(name: "chevron.down", size: 11).foregroundStyle(palette.quiet) }
            }
            .font(Tok.sans(12, medium: true)).foregroundStyle(palette.head)
            .padding(.horizontal, 10).frame(height: 30).glass()
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(code.controlBusy)
    }

    private func waitingRow(_ ask: CodeAsk) -> some View {
        Button { field = false; code.open(ask.id) } label: {
            HStack(spacing: 10) {
                CodeMark(state: .needsYou)
                Text("Waiting: Claude is asking you something").font(Tok.sans(14.5)).foregroundStyle(palette.head)
                    .lineLimit(2).multilineTextAlignment(.leading)
                Spacer(minLength: 4)
                Text("Open").font(Tok.sans(13, medium: true)).foregroundStyle(palette.head)
            }
            .padding(.horizontal, 14).frame(minHeight: 52).glass()
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityHint("Opens what Claude is asking")
    }

    private func quietField(icon: String, text: Text) -> some View {
        HStack(spacing: 10) {
            Icon(name: icon, size: 18).foregroundStyle(palette.quiet)
            text.font(Tok.sans(14)).foregroundStyle(palette.text).fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 14).padding(.vertical, 10).frame(minHeight: 52).glass()
        .accessibilityElement(children: .combine)
    }

    /// A session living in iTerm or Terminal: no composer here. Type at the Mac brings that window forward and opens
    /// Ferry's keyboard on the Pad; Bring here moves an iTerm session to the background, where the composer works.
    private var terminalApp: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let ask = code.openAsk { waitingRow(ask) }
            HStack(spacing: 8) {
                Icon(name: "macwindow", size: 16).foregroundStyle(palette.quiet)
                Text("Lives in \(MacWords.local(place))").font(Tok.sans(13.5)).foregroundStyle(palette.text)
                Spacer()
            }
            HStack(spacing: 8) {
                Button { typeAtMac() } label: {
                    HStack(spacing: 8) {
                        Icon(name: "keyboard", size: 17)
                        Text("Type at the Mac")
                    }
                }
                .buttonStyle(LoomButtonStyle(kind: .line, height: 52))
                // Bring here (CODE-SAY-4): iTerm only, with Steer, and only while nothing waits on you.
                if controls, place.lowercased().hasPrefix("iterm"), grant.contains(.codeSteer) {
                    Button { confirmBring = true } label: {
                        HStack(spacing: 8) {
                            if code.controlBusy { WeaveIndicator(color: palette.onAccent, lineWidth: 1.2).frame(width: 20) }
                            else { Icon(name: "square.stack", size: 17) }
                            Text("Bring here")
                        }
                    }
                    .buttonStyle(LoomButtonStyle(kind: .fill, height: 52))
                    .disabled(code.openAsk != nil || code.controlBusy)
                }
            }
        }
    }

    /// Keys pressed on the bar while this session is open: its terminal's keyboard on the Terminal tab, the reply
    /// field when it can reply, Type at the Mac for a session in a terminal app; Ferry's Mac keyboard (which shows
    /// what it types) only when the session takes no typing here.
    private func keys() {
        if showsTerminal, term.isOpen {
            term.canvas?.toggleKeyboard()
        } else if !background {
            typeAtMac()
        } else if let ask = code.openAsk {
            code.open(ask.id)
        } else if grant.contains(.codeSteer), c?.state != .locked {
            if tab != .conversation { withAnimation(Tok.feedback) { tab = .conversation } }
            field = true
        } else {
            model.keyboardOpen = true
        }
    }

    private var term: CodeTerminalModel { code.terminal }

    private func typeAtMac() {
        field = false
        typeFailure = nil
        let bundle = Self.bundleID(forPlace: place)
        #if DEBUG
        if CodeFixture.active {
            model.mode = .pad
            model.keyboardOpen = true
            return
        }
        #endif
        guard let c else {
            typeFailure = String(localized: "Not connected to the Mac.")
            return
        }
        let where_ = MacWords.local(place)
        Task {
            if let bundle {
                do { _ = try await c.run(.activateApp(bundleID: bundle)) } catch {
                    typeFailure = CodeModel.message(error)
                    return
                }
            } else {
                model.notice = String(localized: "Bring the \(where_) window to the front with the pad, then type.")
            }
            withAnimation(Tok.feedback) { model.mode = .pad }
            model.keyboardOpen = true
        }
    }

    /// The terminal app a session's `place` names.
    static func bundleID(forPlace place: String) -> String? {
        switch place.lowercased() {
        case "iterm", "iterm2": "com.googlecode.iterm2"
        case "terminal": "com.apple.Terminal"
        default: nil
        }
    }
}

/// The facts behind a session's title (CODE-READ-4): model, effort, permission mode, account, folder, branch,
/// started, and the session ID with Copy.
struct CodeFactsSheet: View {
    let title: String
    let accountName: String
    let ref: CodeSessionRef?
    let facts: CodeSessionFacts?
    let info: CodeSessionInfo?
    let folder: String
    let place: String
    @Environment(\.palette) private var palette
    @State private var copied = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                Eyebrow(text: "Facts")
                Text(verbatim: title).font(Tok.serif(25)).foregroundStyle(palette.head).padding(.top, 8)
                    .fixedSize(horizontal: false, vertical: true)
                VStack(spacing: 0) {
                    if let m = facts?.model ?? info?.model { row("Model", CodeWords.modelName(m)) }
                    if let e = facts?.effort { row("Effort", e.prefix(1).uppercased() + e.dropFirst()) }
                    if let p = facts?.permissionMode ?? info?.permissionMode { row("Permission mode", CodeWords.mode(p)) }
                    row("Account", accountName)
                    row("Folder", CodeWords.shortPath(folder), mono: true)
                    if let b = facts?.branch ?? info?.branch { row("Branch", b, mono: true) }
                    if !place.isEmpty { row("Runs in", MacWords.local(place)) }
                    if let s = facts?.started { row("Started", s.formatted(date: .abbreviated, time: .shortened)) }
                    if let b = facts?.backgroundID { row("Background ID", b, mono: true) }
                }
                .padding(.top, 10)
                if let id = ref?.sessionID {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text("Session ID").font(Tok.sans(14)).foregroundStyle(palette.text)
                            Spacer()
                            Button {
                                UIPasteboard.general.string = id
                                copied = true
                            } label: {
                                HStack(spacing: 5) {
                                    Icon(name: copied ? "checkmark" : "doc.on.doc", size: 15)
                                    Text(copied ? "Copied" : "Copy")
                                }
                                .font(Tok.sans(13, medium: true)).foregroundStyle(palette.head)
                                .frame(height: 32).contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                        }
                        Text(verbatim: id).font(.system(size: 12.5, design: .monospaced)).foregroundStyle(palette.head)
                            .textSelection(.enabled).environment(\.layoutDirection, .leftToRight)
                    }
                    .padding(.vertical, 12)
                    .overlay(alignment: .bottom) { Rectangle().fill(palette.line).frame(height: 1) }
                }
            }
            .padding(.horizontal, 20).padding(.top, 22).padding(.bottom, 24)
        }
        .task(id: copied) {
            guard copied else { return }
            try? await Task.sleep(for: .seconds(2))
            copied = false
        }
    }

    private func row(_ key: LocalizedStringKey, _ value: String, mono: Bool = false) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Text(key).font(Tok.sans(14)).foregroundStyle(palette.text)
            Spacer(minLength: 12)
            Text(verbatim: value)
                .font(mono ? .system(size: 12.5, design: .monospaced) : Tok.sans(14.5, medium: true))
                .foregroundStyle(palette.head).multilineTextAlignment(.trailing).lineLimit(2).truncationMode(.middle)
        }
        .frame(minHeight: 44)
        .overlay(alignment: .bottom) { Rectangle().fill(palette.line).frame(height: 1) }
        .accessibilityElement(children: .combine)
    }
}
