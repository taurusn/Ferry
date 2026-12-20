import SwiftUI
import UIKit
import PhotosUI
import UniformTypeIdentifiers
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
    /// A reply starting with `!` runs a shell command in that iTerm window: asked first (CODE-TTY-10).
    @State private var confirmShell = false
    @State private var typeFailure: String?
    /// Photos for the reply (spike S14): Apple's library picker and the system camera.
    @State private var libraryOpen = false
    @State private var picked: [PhotosPickerItem] = []
    @State private var cameraOpen = false
    @State private var filesOpen = false
    @State private var fileTarget: CodeSessionRef?
    /// The reader is at (or the conversation does not reach past) the top: older entries load.
    @State private var nearTop = false
    @FocusState private var field: Bool
    /// Conversation or Terminal (figure 09), for every session; a session in a terminal app explains its Terminal side.
    @State private var tab: SessionTab = .conversation
    @Environment(\.verticalSizeClass) private var vSize
    /// The app's own direction, for a block with no words to decide it (a photo sent alone, review F14).
    @Environment(\.layoutDirection) private var appDirection
    enum SessionTab: Hashable { case conversation, terminal }

    private var code: CodeModel { model.code }
    private var c: MacConnection? { model.connection }

    private var grant: Permissions {
        #if DEBUG
        if CodeFixture.active { return CodeFixture.grant }
        #endif
        return c?.permissions ?? []
    }

    private var isCodex: Bool { code.openRef?.isCodex == true }
    private var info: CodeSessionInfo? { code.openInfo }
    private var hint: CodeModel.SessionHint? { code.openHint }
    private var title: String { info?.title ?? hint?.title ?? "" }
    private var folder: String { info?.folder ?? code.facts?.folder ?? hint?.folder ?? "" }
    private var branch: String? { info?.branch ?? code.facts?.branch }
    private var place: String { info?.place ?? hint?.place ?? "" }
    private var background: Bool { info.map { $0.kind == .background } ?? hint?.background ?? true }
    private var modelID: String? { code.facts?.model ?? info?.model }

    private var showsTerminal: Bool { !isCodex && tab == .terminal && background && code.openRef != nil }

    /// The session lives in iTerm and this Mac types into it (lane tty, CODE-TTY-8): the composer, photos and
    /// Interrupt as for a background session; Bring here and Type at the Mac in the bar's menu.
    private var iTermTyping: Bool { code.typesIntoITerm(place: place, background: background) }

    var body: some View {
        withShellConfirm(withSheets(withNavigation(page)))
    }

    /// A reply starting with `!` typed into iTerm runs a shell command there: asked first (CODE-TTY-10).
    private func withShellConfirm(_ content: some View) -> some View {
        content
        .confirmationDialog("Run a shell command?", isPresented: $confirmShell, titleVisibility: .visible) {
            Button("Send") { code.say() }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This runs a shell command in that window.")
        }
    }

    private var page: some View {
        VStack(alignment: .leading, spacing: 0) {
            if !(showsTerminal && vSize == .compact) {
                header
            }
            if showsTerminal, let r = code.openRef {
                CodeTerminalPane(ref: r, granted: grant.normalizedForCode.contains(.codeTerminal))
                    .padding(.top, vSize == .compact ? 4 : 8).padding(.bottom, 8)
            } else if !isCodex, tab == .terminal, !background {
                // A session living in a terminal app has no terminal Ferry can attach to until it runs in the
                // background here (CODE-SAY-4): say so, and offer Bring here and Type at the Mac.
                terminalAppPane.padding(.top, 12)
                Spacer(minLength: 0)
                bottomNotes.padding(.bottom, 8)
            } else {
                conversation
                if #available(iOS 26.0, *), !field, !code.composing {
                    CodeActivityStrip().padding(.top, 6)
                }
                bottom.padding(.top, 6).padding(.bottom, 8)
            }
        }
    }

    private func withNavigation(_ content: some View) -> some View {
        content
        // Apple's navigation bar: the title, where it runs under it, the other side and Facts in the toolbar, the
        // system back button (lane threads T3).
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
        .modifier(NavSubtitle(text: whereText))
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                if iTermTyping {
                    // A session typed into iTerm (CODE-TTY-9): Bring here and Type at the Mac in Apple's menu; the
                    // terminal and the model stay in iTerm, each with one line why.
                    Menu {
                        Section {
                            if grant.contains(.codeSteer), controls {
                                Button { confirmBring = true } label: { Label("Bring here", systemImage: "square.stack") }
                                    .disabled(code.openAsk != nil || code.controlBusy)
                            }
                            Button { typeAtMac() } label: { Label("Type at the Mac", systemImage: "keyboard") }
                        }
                        Section {
                            Text("The terminal stays in iTerm on the Mac. Bring here to open it on the phone.")
                            Text("The model and effort stay as the session in iTerm has them.")
                        }
                    } label: { Label("Session", systemImage: "ellipsis.circle") }
                    .accessibilityLabel("Session actions")
                } else if !isCodex {
                // Conversation or Terminal (figure 09): one bar button that shows the other side, so the switch takes
                // no row of the page (review F8). The bar's only native two-way switch is a segmented control in its
                // middle, which would take the session's title.
                Button { withAnimation(Tok.feedback) { tab = tab == .terminal ? .conversation : .terminal } } label: {
                    if tab == .terminal {
                        Label("Show the conversation", systemImage: "text.bubble")
                    } else {
                        Label("Show the terminal", systemImage: "apple.terminal")
                    }
                }
                }
                Button { field = false; factsOpen = true } label: { Label("Facts", systemImage: "info.circle") }
                    .accessibilityHint("Model, permission mode, folder and session ID")
            }
        }
        .onChange(of: tab) { _, _ in field = false }
    }

    private func withSheets(_ content: some View) -> some View {
        withDialogs(content)
        // A session brought here from the Terminal tab opens its terminal; any other change of session starts on
        // the conversation.
        .onChange(of: code.openRef) { _, _ in
            field = false
            typeFailure = nil
            confirmShell = false
            tab = code.openTerminalNext ? .terminal : .conversation
            code.openTerminalNext = false
            // A photo being taken or picked belongs to the session it was meant for: another session opening (a
            // banner, an alert) closes the camera and the library (review F23).
            cameraOpen = false
            libraryOpen = false
            filesOpen = false
            fileTarget = nil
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
            guard field, controls, new.hasPrefix("/"), !old.hasPrefix("/"), !code.paletteOpen else { return }
            code.openPalette(query: new)
        }
        .onChange(of: field) { _, on in code.composing = on }
    }

    private func withDialogs(_ content: some View) -> some View {
        content
        .fileImporter(isPresented: $filesOpen, allowedContentTypes: [.data], allowsMultipleSelection: true) { result in
            guard let fileTarget, code.openRef == fileTarget else { return }
            switch result {
            case .success(let urls): code.addDocuments(urls)
            case .failure(let error): typeFailure = error.localizedDescription
            }
        }
        .photosPicker(isPresented: $libraryOpen, selection: $picked,
                      maxSelectionCount: max(1, CodePhoto.maxPerReply - code.photos.count - code.photosPreparing),
                      selectionBehavior: .ordered, matching: .images)
        .onChange(of: picked) { _, items in
            guard !items.isEmpty else { return }
            picked = []
            // Counted before the bytes load, so the tile shows and Send waits (review F1).
            let n = code.reservePhotos(items.count)
            guard n > 0 else { return }
            code.addPhotos(Array(items.prefix(n)), reserved: n)
        }
        .fullScreenCover(isPresented: $cameraOpen) {
            CodeCamera { image in
                cameraOpen = false
                if let image { code.addPhoto(image) }
            }
            .ignoresSafeArea()
        }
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

    /// Under the navigation bar: where it runs (only before iOS 26, which puts it in the bar) and where the work is,
    /// in one line (review F8). Conversation and Terminal switch from the bar.
    private var header: some View {
        VStack(alignment: .leading, spacing: 0) {
            if #unavailable(iOS 26.0) {
                whereLine.padding(.top, 2)
            }
            // Where the work is, answered before the transcript (CODE-PROG-2 to 5, figure 19); the rest in Status.
            if let p = info?.progress, !showsTerminal {
                CodeProgressHeader(progress: p, working: info?.state == .working || info?.state == .needsYou) { code.statusOpen = true }
                    .padding(.top, 6)
            }
        }
        .padding(.bottom, 4)
    }

    /// The bar's subtitle, most telling first so a narrow bar cuts the least (review F20): the account when there is
    /// more than one, the folder, the model, then the branch and where it runs.
    private var whereText: String {
        [accountWord, CodeWords.folderName(folder), modelID.map(CodeWords.modelName), branch.map(CodeWords.ltr), isCodex && place == "Codex" ? nil : MacWords.local(place)]
            .compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " · ")
    }

    private var accountWord: String? { (isCodex || code.showsAccounts) ? code.openRef.map { code.accountName($0.account) } : nil }

    /// Before iOS 26, under the bar: `Personal · Satr · Opus 5.5 · sync-p2p · Background`, the account too, since the
    /// bar has no subtitle there (review F20).
    private var whereLine: some View {
        HStack(spacing: 5) {
            Icon(name: "folder", size: 13)
            Text(verbatim: whereText).lineLimit(1).truncationMode(.tail)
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
                    if top.isEmpty, code.queued.isEmpty, code.pendingReplies.isEmpty {
                        Text("Nothing in this conversation yet.").font(Tok.sans(14)).foregroundStyle(palette.text).padding(.top, 20)
                    }
                    ForEach(top) { e in entry(e, kids: kids[e.id] ?? []) }
                    ForEach(Array(code.queued.enumerated()), id: \.offset) { i, q in queuedReply(q, why: code.queuedReason(i)) }
                    working
                }
                ForEach(code.pendingReplies) { item in trackedReply(item) }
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
        case .reply: CodeMarkdown(text: e.text).textSelection(.enabled).padding(.top, 8).padding(.bottom, 10)
        case .tool: tool(e, kids: kids)
        case .note: note(e)
        }
    }

    /// Your prompt: on its own quiet ground with a rule on its leading edge, the time above (`c-you`), so your words
    /// never read as Claude's (lane threads T2).
    private func prompt(_ e: CodeEntry) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("You · \(CodeWords.clock(e.time))").textCase(.uppercase)
                .font(Tok.sans(10, medium: true, fixed: true)).tracking(1.2).foregroundStyle(palette.quiet)
            if let n = e.images, n > 0 {
                // Pictures came with it (from the phone, or pasted at the Mac): one quiet line, the words below.
                HStack(spacing: 6) {
                    Icon(name: "photo", size: 14)
                    Text(verbatim: CodeModel.photoCount(n))
                }
                .font(Tok.sans(12.5, medium: true)).foregroundStyle(palette.text)
            }
            if !e.text.isEmpty {
                Text(verbatim: e.text).font(Tok.sans(15.5)).foregroundStyle(palette.head).lineSpacing(3)
                    .fixedSize(horizontal: false, vertical: true).textSelection(.enabled)
            }
        }
        .padding(.leading, 14).padding(.trailing, 12).padding(.vertical, 10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: Tok.corner).fill(promptGround))
        .overlay(alignment: .leading) { Rectangle().fill(palette.head).frame(width: 2) }
        // The whole block, rule included, takes the direction of what you wrote (section 10); a photo sent alone
        // takes the app's.
        .ownDirection(e.text, rtl: e.text.isEmpty ? appDirection == .rightToLeft : CodeWords.isRightToLeft(e.text))
        .padding(.top, 14).padding(.bottom, 6)
        .accessibilityElement(children: .combine)
    }

    /// Your words' ground: the sage tint on Paper; on Night the pressed ink, so your words never share the code
    /// blocks' raised ink (review F22; tokens only).
    private var promptGround: Color { palette.isNight ? Tok.inkPressed : Tok.tint1 }

    private func trackedReply(_ item: CodeModel.Reply) -> some View {
        let state = item.receipt.state
        let count = item.receipt.photos
        return VStack(alignment: .leading, spacing: 6) {
            Group {
                if state == .uncertain { Text("Check the session") }
                else if state.final { Text("Not sent") }
                else { Text("Your reply") }
            }
            .textCase(.uppercase).font(Tok.sans(10, medium: true, fixed: true)).tracking(1.2).foregroundStyle(palette.quiet)
            if !item.text.isEmpty {
                Text(verbatim: item.text).font(Tok.sans(15.5)).foregroundStyle(palette.head).lineLimit(5).ownDirection(item.text)
            }
            if count > 0 {
                Text(verbatim: CodeModel.photoCount(count)).font(Tok.sans(12)).foregroundStyle(palette.text)
            }
            CodeModel.replyStatus(item).font(Tok.sans(13)).foregroundStyle(palette.text).fixedSize(horizontal: false, vertical: true)
            if #available(iOS 26.0, *), model.canInspect(item) {
                Button {
                    field = false
                    model.checkOnScreen(item.id)
                } label: {
                    Label("Check on Screen", systemImage: "display").frame(maxWidth: .infinity)
                }.buttonStyle(.glass)
            }
            if state == .unclear, grant.contains(.apps) {
                Button("Switch Mac to Finder") {
                    Task {
                        guard code.pendingReplies.contains(where: { $0.id == item.id && $0.receipt.state == .unclear }) else { return }
                        do { _ = try await code.run(.activateApp(bundleID: "com.apple.finder")) }
                        catch { typeFailure = CodeModel.message(error) }
                    }
                }
                .buttonStyle(LoomButtonStyle(kind: .line, height: 40))
            }
            if state.canCancel && !item.uploading {
                Button("Cancel") { code.cancel(item) }
                    .disabled(!model.isPreviewing && c?.state != .connected)
                    .buttonStyle(LoomButtonStyle(kind: .line, height: 40))
            } else if state.final {
                HStack(spacing: 8) {
                    if item.hasOriginal {
                        Button("Edit reply") { code.dismiss(item, restore: true) }
                            .disabled(!code.draft.isEmpty || !code.photos.isEmpty || code.photosPreparing > 0 || code.saying)
                    }
                    Button("Dismiss") { code.dismiss(item, restore: false) }
                }
                .buttonStyle(LoomButtonStyle(kind: .line, height: 40))
            }
        }
        .padding(.horizontal, 14).padding(.vertical, 10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: Tok.corner).stroke(palette.line, style: StrokeStyle(lineWidth: 1, dash: [3, 3])))
        .overlay(alignment: .leading) { Rectangle().fill(Tok.tint3).frame(width: 2) }
        .padding(.top, 14).padding(.bottom, 6)
        .accessibilityElement(children: .contain)
    }

    /// A reply Ferry Host holds (CODE-SAY-1, CODE-TTY-10), with why it waits: Claude's question, Claude's turn (lane
    /// busy-fix: never worded as a question when there is none), or the prompt at the Mac.
    private func queuedReply(_ text: String, why: CodeSayOutcome) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text("You · queued").textCase(.uppercase)
                .font(Tok.sans(10, medium: true, fixed: true)).tracking(1.2).foregroundStyle(palette.quiet)
            Text(verbatim: text).font(Tok.sans(15.5)).foregroundStyle(palette.head.opacity(0.75)).lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)
                .ownDirection(text)
            HStack(spacing: 6) {
                Icon(name: "clock", size: 13)
                switch why {
                case .waitingTurn: Text("Sends when Claude finishes this turn")
                case .waitingDraft: Text("Sends once Claude's prompt at the Mac is empty")
                case .waitingTyping: Text("Sends once no one is typing in that window at the Mac")
                default: Text("Waits until Claude's question is answered")
                }
            }
            .font(Tok.sans(12)).foregroundStyle(palette.text).padding(.top, 2)
        }
        .padding(.leading, 14).padding(.trailing, 12).padding(.vertical, 10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: Tok.corner).stroke(palette.line, style: StrokeStyle(lineWidth: 1, dash: [3, 3])))
        .overlay(alignment: .leading) { Rectangle().fill(Tok.tint3).frame(width: 2) }
        .padding(.top, 14).padding(.bottom, 6)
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

    /// "Edited PeerLink.swift · +3 −2": what was done in medium, the detail after the first " · " in regular, both in
    /// the text colour (the quiet sage was about 2.4:1 on Paper, review F16); all in SF Mono, so a step never reads as
    /// prose (lane threads T2).
    private func toolLine(_ e: CodeEntry, steps: Int) -> Text {
        let words = MacWords.local(e.text)
        let split = words.range(of: " · ")
        let head = split.map { String(words[..<$0.lowerBound]) } ?? words
        var t = Text(verbatim: head).font(.system(size: 12.5, weight: .medium, design: .monospaced)).foregroundStyle(palette.text)
        if let split {
            t = t + Text(verbatim: String(words[split.lowerBound...])).font(.system(size: 12.5, design: .monospaced)).foregroundStyle(palette.text)
        }
        if e.isError {
            t = t + Text(verbatim: " · " + String(localized: "failed")).font(.system(size: 12.5, design: .monospaced)).foregroundStyle(palette.head)
        }
        if steps > 0 {
            t = t + Text(verbatim: " · " + String(localized: "\(steps) steps")).font(.system(size: 12.5, design: .monospaced)).foregroundStyle(palette.text)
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

    private func mono(_ s: String) -> some View { CodeOutputBlock(text: s) }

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
            if isCodex {
                if c?.state == .locked {
                    quietField(icon: "lock", text: Text("The Mac is locked. Unlock it to reply."))
                } else if info?.state == .needsYou {
                    quietField(icon: "macbook", text: Text("Answer in Codex on the Mac."))
                } else if info?.codexCanReply != true {
                    quietField(icon: "macbook", text: Text("Reply in Codex on the Mac."))
                } else if !grant.contains(.codexReply) {
                    quietField(icon: "lock", text: Text("Allow Codex replies for this phone in Ferry Host settings."))
                } else {
                    if !code.documents.isEmpty { documentStrip }
                    if !code.photos.isEmpty || code.photosPreparing > 0 { photoStrip }
                    replyField
                }
            } else if !background, !iTermTyping {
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
                        // How careful and the model: Apple's menus with their checkmarks (lane threads T3).
                        modeMenu
                        if !iTermTyping, let m = modelID { modelMenu(m) }
                    }
                    if iTermTyping {
                        if info?.state == .working {
                            // Interrupt only: ending a session in someone's window is the window's job (CODE-TTY-8).
                            Button { confirmInterrupt = true } label: {
                                // A button, not a menu: no chevron.
                                HStack(spacing: 5) {
                                    Icon(name: "stop.circle", size: 15)
                                    Text("Interrupt").lineLimit(1)
                                }
                                .font(Tok.sans(12, medium: true)).foregroundStyle(palette.head)
                                .padding(.horizontal, 10).frame(height: 30).glass()
                            }
                                .buttonStyle(.plain)
                                .accessibilityLabel("Interrupt the turn")
                        }
                    } else if !stopped {
                        Menu {
                            if info?.state == .working {
                                Button { confirmInterrupt = true } label: { Label("Interrupt the turn", systemImage: "stop.circle") }
                            }
                            Button { confirmStop = true } label: { Label("Stop the session", systemImage: "power") }
                            if removable {
                                Button { confirmRemove = true } label: { Label("Remove from list", systemImage: "trash") }
                            }
                        } label: {
                            // The icon alone, so the row fits the phone's width instead of running off its edge (the
                            // menu's items say what each does).
                            HStack(spacing: 5) {
                                Icon(name: "stop.circle", size: 15)
                                Icon(name: "chevron.down", size: 11).foregroundStyle(palette.quiet)
                            }
                            .font(Tok.sans(12, medium: true)).foregroundStyle(palette.head)
                            .padding(.horizontal, 10).frame(height: 30).glass()
                        }
                        .accessibilityLabel(info?.state == .working ? "Interrupt or stop the session" : "Stop the session")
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
            if iTermTyping { ttyNotes }
            if !code.photos.isEmpty || code.photosPreparing > 0 { photoStrip }
            replyField
        }
    }

    @ViewBuilder private var replyField: some View {
        if #available(iOS 26.0, *) {
            @Bindable var editor = code.editor
            HStack(alignment: .bottom, spacing: 6) {
                if code.photosSupported { photoMenu }
                TextField(isCodex ? "Reply to Codex" : (iTermTyping ? "Reply in iTerm on the Mac" : "Reply to Claude"),
                          text: $editor.draft, axis: .vertical)
                    .font(Tok.sans(17)).foregroundStyle(palette.head)
                    .lineLimit(1...5).focused($field).disabled(code.saying)
                    .padding(.vertical, 12)
                if field {
                    Button { field = false } label: {
                        Label("Close the keyboard", systemImage: "keyboard.chevron.compact.down").labelStyle(.iconOnly)
                            .frame(width: 40, height: 44)
                    }.buttonStyle(.plain).foregroundStyle(palette.head)
                }
                Button { send() } label: {
                    if code.saying { ProgressView() } else { Image(systemName: "arrow.up").font(.body.bold()).frame(width: 28, height: 30).foregroundStyle(sendable ? palette.onAccent : .secondary) }
                }
                .buttonStyle(.glassProminent).buttonBorderShape(.circle).tint(palette.accent)
                .disabled(code.saying || !sendable)
                .accessibilityLabel(isCodex ? "Send to Codex" : "Send to Claude")
            }
            .padding(.leading, code.photosSupported ? 6 : 18).padding(.trailing, 5).padding(.vertical, 5)
            .glassEffect(.regular, in: .rect(cornerRadius: 28))
        } else {
            classicField
        }
    }

    private var classicField: some View {
        @Bindable var editor = code.editor
        return HStack(alignment: .bottom, spacing: 8) {
            if code.photosSupported { photoMenu }
            TextField(isCodex ? "Reply to Codex" : (iTermTyping ? "Reply in iTerm on the Mac" : "Reply to Claude"), text: $editor.draft, axis: .vertical)
                .font(Tok.sans(15)).foregroundStyle(palette.head)
                .lineLimit(1...5)
                .focused($field)
                .disabled(code.saying)
                .padding(.vertical, 15)
            Button { send() } label: {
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
            .disabled(code.saying || !sendable)
            .opacity(!sendable && !code.saying ? 0.4 : 1)
            .padding(.bottom, 6)
            .accessibilityLabel(isCodex ? "Send to Codex" : "Send to Claude")
        }
        .padding(.leading, code.photosSupported ? 4 : 14).padding(.trailing, 6)
        .frame(minHeight: 52)
        .glass()
    }

    /// Send, asking first for a shell command typed into iTerm.
    private func send() {
        if iTermTyping, TerminalTyping.isShellCommand(code.draft) { field = false; confirmShell = true } else { code.say() }
    }

    /// Lane tty's lines over the composer (CODE-TTY-8, 10): where the words go (first time per session), a reply that
    /// waits for the owner's words or typing at the Mac, a menu command refused.
    @ViewBuilder private var ttyNotes: some View {
        if let r = code.openRef, code.ttyIntroPending(r) {
            CodeNotice(icon: "macwindow", text: Text("Types into iTerm on the Mac"))
                .onDisappear { code.ttyIntroSeen(r) }
                .task { try? await Task.sleep(for: .seconds(6)); code.ttyIntroSeen(r) }
        }
        if code.ttyWait == .waitingDraft {
            VStack(alignment: .leading, spacing: 8) {
                CodeNotice(icon: "text.cursor", text: Text("You left words in Claude's prompt at the Mac. The reply goes once the prompt is empty."))
                HStack(spacing: 8) {
                    Button("Wait") { code.keepWaiting() }.buttonStyle(LoomButtonStyle(kind: .line, height: 40))
                    Button("Cancel") { code.cancelWaiting() }.buttonStyle(LoomButtonStyle(kind: .line, height: 40))
                    Button("Type at the Mac") { typeAtMac() }.buttonStyle(LoomButtonStyle(kind: .line, height: 40))
                }
            }
        } else if code.ttyWait == .waitingTyping {
            CodeNotice(icon: "keyboard", text: Text("Waiting: someone is typing in that window at the Mac."))
        }
        if let m = code.ttyMenuRefusal {
            VStack(alignment: .leading, spacing: 8) {
                CodeNotice(icon: "list.bullet", text: Text(verbatim: m))
                HStack(spacing: 8) {
                    Button("Type at the Mac") { code.ttyMenuRefusal = nil; typeAtMac() }.buttonStyle(LoomButtonStyle(kind: .line, height: 40))
                    Button("Close") { code.ttyMenuRefusal = nil }.buttonStyle(LoomButtonStyle(kind: .line, height: 40))
                }
            }
        }
    }

    /// Words or a photo to send.
    private var sendable: Bool {
        // Never while a photo is still being prepared: the words would go without it (review F1).
        code.photosPreparing == 0 && (!code.draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || !code.photos.isEmpty || !code.documents.isEmpty)
    }

    private var documentStrip: some View {
        VStack(alignment: .leading, spacing: 4) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(code.documents, id: \.self) { url in
                        Button { code.removeDocument(url) } label: {
                            HStack(spacing: 6) {
                                Icon(name: "doc", size: 15)
                                Text(verbatim: url.lastPathComponent).lineLimit(1).truncationMode(.middle)
                                Icon(name: "xmark.circle.fill", size: 18)
                            }
                            .font(Tok.sans(13)).foregroundStyle(palette.head)
                            .padding(.horizontal, 10).frame(maxWidth: 240, minHeight: 44).glass()
                        }
                        .buttonStyle(.plain).disabled(code.saying)
                        .accessibilityHint("Remove file")
                    }
                }
            }
            Text("Files are saved to Downloads on your Mac when you send.")
                .font(Tok.sans(12)).foregroundStyle(palette.text)
        }
    }

    private var photoMenu: some View {
        Menu {
            if CodeCamera.available {
                Button { field = false; cameraOpen = true } label: { Label("Take Photo", systemImage: "camera") }.disabled(!code.canAddPhoto)
            }
            Button { field = false; libraryOpen = true } label: { Label("Choose from Library", systemImage: "photo.on.rectangle") }.disabled(!code.canAddPhoto)
            if isCodex {
                Button {
                    field = false
                    if grant.contains(.files) {
                        typeFailure = nil
                        fileTarget = code.openRef
                        filesOpen = true
                    } else { typeFailure = String(localized: "Allow Files for this phone in Ferry Host settings.") }
                } label: { Label("Choose Files", systemImage: "folder") }
                .disabled(code.documents.count >= 8)
            }
        } label: {
            Icon(name: isCodex ? "paperclip" : "photo", size: 20).foregroundStyle(palette.head).frame(width: 44, height: 52).contentShape(Rectangle())
        }
        .disabled(code.saying || (!isCodex && !code.canAddPhoto))
        .accessibilityLabel(isCodex ? "Add attachment" : "Add a photo")
    }

    /// The photos going with the reply, each with its own remove button, in the order they will reach Claude.
    private var photoStrip: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(Array(code.photos.enumerated()), id: \.element.id) { i, p in
                    Image(uiImage: p.thumb)
                        .resizable().scaledToFill()
                        .frame(width: 64, height: 64)
                        .clipShape(RoundedRectangle(cornerRadius: Tok.corner))
                        .overlay(RoundedRectangle(cornerRadius: Tok.corner).stroke(palette.line, lineWidth: 1))
                        .overlay(alignment: .topTrailing) {
                            Button { code.removePhoto(p.id) } label: {
                                Image(systemName: "xmark.circle.fill")
                                    .font(.system(size: 20))
                                    .symbolRenderingMode(.palette)
                                    .foregroundStyle(palette.onAccent, palette.accent)
                                    .frame(width: 32, height: 32)
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .offset(x: 9, y: -9)
                            .disabled(code.saying)
                            .accessibilityLabel("Remove photo \(i + 1)")
                        }
                        .accessibilityElement(children: .contain)
                        .accessibilityLabel("Photo \(i + 1)")
                }
                ForEach(0..<code.photosPreparing, id: \.self) { _ in
                    RoundedRectangle(cornerRadius: Tok.corner).fill(palette.isNight ? palette.raised : Tok.tint1)
                        .frame(width: 64, height: 64)
                        .overlay { WeaveIndicator(lineWidth: 1.2).frame(width: 26) }
                        .accessibilityLabel("Preparing a photo")
                }
            }
            .padding(.top, 10).padding(.trailing, 10).padding(.leading, 2)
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
        if isCodex { return false }
        #if DEBUG
        if CodeFixture.active { return true }
        #endif
        return c?.supportsControls == true
    }

    private var currentMode: String { code.facts?.permissionMode ?? info?.permissionMode ?? "default" }

    /// The permission mode for this session only, as Shift+Tab sets it in the terminal (CODE-SAY-3).
    private var modeMenu: some View {
        Menu {
            // Toggles: the menu draws the checkmark on the current one and each item's detail under its title.
            ForEach(["default", "acceptEdits", "plan", "auto", "bypassPermissions"], id: \.self) { m in
                Toggle(isOn: Binding(get: { m == currentMode }, set: { on in if on, m != currentMode { code.control(mode: m) } })) {
                    MenuItemText(title: CodeWords.mode(m), detail: CodeWords.modeDetail(m))
                }
            }
        } label: {
            chipLabel(Text(verbatim: CodeWords.mode(currentMode)))
        }
        .disabled(code.controlBusy)
        .accessibilityLabel("How careful: \(CodeWords.mode(currentMode))")
    }

    /// The model and its effort for this session only; the account's default stays (CODE-SAY-3, CODE-CMD-4).
    private func modelMenu(_ id: String) -> some View {
        // Only a list the palette already fetched; opening a session never starts a probe on the Mac (review F6).
        let fetched = Array((code.commandList?.models ?? []).prefix { !$0.value.hasPrefix("claude-") })
        let models = fetched.isEmpty
            ? [("opus", "Opus"), ("sonnet", "Sonnet"), ("haiku", "Haiku"), ("fable", "Fable")].map { CodeModelOption(value: $0.0, displayName: $0.1) }
            : fetched
        let current = models.first { m in m.value != "default" && id.lowercased().contains(m.value) }
        let efforts = current?.efforts ?? models.first { !$0.efforts.isEmpty }?.efforts ?? []
        return Menu {
            if models.isEmpty {
                Text("No model list for this folder")
            } else {
                ForEach(models, id: \.value) { m in
                    Toggle(isOn: Binding(get: { m == current }, set: { on in if on, m != current { code.control(model: m.value) } })) {
                        MenuItemText(title: m.displayName, detail: m.description)
                    }
                }
                Menu("Effort") {
                    ForEach(efforts.isEmpty ? ["low", "medium", "high", "xhigh", "max"] : efforts, id: \.self) { e in
                        Button(CodeWords.effortWord(e)) { code.control(effort: e) }
                    }
                }
            }
        } label: {
            chipLabel(Text(verbatim: CodeWords.modelName(id)))
        }
        .disabled(code.controlBusy)
        .accessibilityLabel("Model: \(CodeWords.modelName(id))")
    }

    private func chipLabel(_ text: Text) -> some View {
        HStack(spacing: 5) {
            text.lineLimit(1)
            Icon(name: "chevron.down", size: 11).foregroundStyle(palette.quiet)
        }
        .font(Tok.sans(12, medium: true)).foregroundStyle(palette.head)
        .padding(.horizontal, 10).frame(height: 30).glass()
        .contentShape(Rectangle())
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
        if isCodex {
            field = info?.codexCanReply == true && grant.contains(.codexReply) && c?.state != .locked
        } else if showsTerminal, term.isOpen {
            term.canvas?.toggleKeyboard()
        } else if !background, !iTermTyping {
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
        // On a Mac that types into iTerm, Type at the Mac selects that session's own window, tab and pane first
        // (CODE-TTY-14), never just the app.
        let selectSession = place.lowercased().hasPrefix("iterm") && c.welcome?.features?.contains(TerminalTyping.feature) == true
        Task {
            // Selecting the session needs Steer; without it, or if it fails, iTerm comes forward as before (review F17).
            if selectSession, let ref = code.openRef, (try? await c.run(.codeITerm(CodeITermAction(session: ref, kind: .select)))) != nil {
                withAnimation(Tok.feedback) { model.mode = .pad }
                model.keyboardOpen = true
                return
            }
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

/// A tool's input or output (CODE-READ-1): SF Mono on the raised ground, wrapping so a long command reads whole on the
/// phone; past 12 lines it folds to the first 12 with Show all, so one test run never buries the conversation (lane
/// threads T2).
struct CodeOutputBlock: View {
    let text: String
    @Environment(\.palette) private var palette
    @State private var open = false
    static let fold = 12

    var body: some View {
        let lines = text.components(separatedBy: "\n")
        let folded = !open && lines.count > Self.fold + 3
        VStack(alignment: .leading, spacing: 0) {
            Text(verbatim: CodeWords.revealHidden(folded ? lines.prefix(Self.fold).joined(separator: "\n") : text))
                .font(.system(size: 11.5, design: .monospaced)).lineSpacing(3)
                .foregroundStyle(palette.isNight ? Tok.paper : Tok.ink2)
                .multilineTextAlignment(.leading)
                .textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(10)
            if folded {
                Button { withAnimation(Tok.feedback) { open = true } } label: {
                    HStack(spacing: 6) {
                        Icon(name: "chevron.down", size: 13)
                        Text("Show all \(lines.count) lines").font(Tok.sans(12.5, medium: true))
                    }
                    .foregroundStyle(palette.head)
                    .frame(maxWidth: .infinity, minHeight: 36)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .overlay(alignment: .top) { Rectangle().fill(palette.line).frame(height: 1) }
            }
        }
        .background(RoundedRectangle(cornerRadius: Tok.corner).fill(palette.raised))
        .overlay(RoundedRectangle(cornerRadius: Tok.corner).stroke(palette.line, lineWidth: 1))
        .environment(\.layoutDirection, .leftToRight)
    }
}

/// A menu item's title and, under it, its detail: the two lines Apple's menus draw for one item.
private struct MenuItemText: View {
    let title: String
    let detail: String?
    var body: some View {
        Text(verbatim: title)
        if let detail, !detail.isEmpty { Text(verbatim: detail) }
    }
}
