import SwiftUI
import PhotosUI
import FerryKit

/// Ferry Code on the phone: the Mac's latest snapshot, the card queue, and the answers this phone sent
/// (PRD-code 6.2, 6.3). The Mac sends a whole snapshot on every change, so this only keeps what the phone itself
/// adds: which card is open, and what happened to an ask that left while its card was open.
@MainActor @Observable
final class CodeModel {
    /// Why an open card's ask is no longer waiting.
    enum Ended: Equatable {
        case withdrawn(CodeWithdrawal)
        /// It left the Mac's list without a recorded reason.
        case gone
    }

    private(set) var snapshot: CodeSnapshot?
    /// The card sheet is open.
    var cardOpen = false
    /// The ask the card shows. It stays set after the ask leaves the Mac's list, so the card can say what happened.
    private(set) var currentID: String?
    private(set) var ended: [String: Ended] = [:]
    /// Asks as last seen, so a card can still draw one that has left.
    private var lastSeen: [String: CodeAsk] = [:]
    /// Answers on their way, by ask ID.
    private(set) var sending: Set<String> = []
    /// The Mac took the answer; the card waits for Claude Code to move on.
    private(set) var sent: Set<String> = []
    /// Why an answer was refused or failed, by ask ID, shown in rust.
    private(set) var failures: [String: String] = [:]
    /// Code is on screen, so the Mac reads the session list more often (CODE-LIST-1).
    private(set) var watching = false
    private var advance: Task<Void, Never>?

    // MARK: Attention on every mode (CODE-NOTE-1, CODE-LIST-5)

    /// The banner under the top band: an ask that just started needing you, shown once, for a few seconds.
    private(set) var banner: CodeAsk?
    /// Every ask the banner has already considered, so none shows twice.
    private var bannered: Set<String> = []
    private var bannerClear: Task<Void, Never>?
    /// Asks whose leaving the journal already noted.
    private var loggedGone: Set<String> = []

    /// How many sessions need you: the top band's chip, the same count as the list's Needs you header.
    var needsYouCount: Int {
        var keys = Set(sessions.filter { $0.state == .needsYou }.map { "\($0.account)/\($0.sessionID)" })
        for a in asks { keys.insert("\(a.account)/\(a.sessionID)") }
        return keys.count
    }

    func dismissBanner() {
        bannerClear?.cancel()
        banner = nil
    }

    /// New asks since the last snapshot: one banner for the newest, unless the list or a card is already on screen.
    private func noteArrivals(_ snap: CodeSnapshot, quietly: Bool) {
        let fresh = snap.asks.filter { !bannered.contains($0.id) }
        for a in fresh {
            bannered.insert(a.id)
            ConnectionLog.write("code ask shown \(a.id.prefix(8)) \(a.kind) waited=\(Int(Date().timeIntervalSince(a.arrivedAt) * 1000))ms")
        }
        if bannered.count > 500 { bannered = Set(snap.asks.map(\.id)) }
        // Only what started needing you just now; asks already waiting when the link came up wait in the chip.
        guard !quietly, let newest = fresh.filter({ Date().timeIntervalSince($0.arrivedAt) < 120 }).max(by: { $0.arrivedAt < $1.arrivedAt }) else { return }
        let listOnScreen = visible && openRef == nil
        guard !listOnScreen, !cardOpen else { return }
        banner = newest
        bannerClear?.cancel()
        bannerClear = Task { [weak self] in
            try? await Task.sleep(for: .seconds(8))
            guard !Task.isCancelled, self?.banner?.id == newest.id else { return }
            self?.banner = nil
        }
    }

    // MARK: State for the session view (CODE-READ-1 to 4, CODE-SAY-1, 2)

    /// What the phone knew about a session when it opened it, for one not (yet, or no longer) in the list.
    struct SessionHint: Equatable {
        var title: String
        var folder: String
        var place: String
        var background: Bool
    }

    enum ReadState: Equatable { case loading, loaded, failed(String) }

    /// The session open in the session view; it follows `continuedIn` to the session's new id.
    private(set) var openRef: CodeSessionRef?
    private(set) var openHint: SessionHint?
    /// The conversation, oldest first.
    private(set) var entries: [CodeEntry] = []
    /// Older entries exist on the Mac before the first one here.
    private(set) var hasMore = false
    private(set) var facts: CodeSessionFacts?
    private(set) var readState: ReadState = .loading
    private(set) var loadingOlder = false
    /// A session started from the phone came up in another permission mode than the one asked for (CODE-SET-8).
    private(set) var startedNote: String?
    /// Code is on screen: the open session is followed only then.
    private var visible = false
    /// The Mac streams this session's new entries to this phone.
    private var following = false
    /// Bumped whenever the open session changes, so a late reply for another one is dropped.
    private var readGen = 0
    /// Bumped only when the open session itself changes (never by a re-read after a reconnect), so a reply, interrupt
    /// or stop that waited through a reconnect still settles the composer (lane c4, found 16:58).
    private var sessionGen = 0
    /// When the first page arrived: older pages load on scroll only after it has been drawn.
    private(set) var firstPageAt: Date?

    private var composers = CodeComposers<CodeDraftPhoto>()
    var editor: CodeComposer<CodeDraftPhoto> { composers.current }
    func hasDraft(_ ref: CodeSessionRef) -> Bool {
        guard let other = composers.editor(for: ref) else { return false }
        return other.hasDraft && !other.saying
    }

    var draft: String {
        get { editor.draft }
        set { editor.draft = newValue }
    }
    private(set) var photos: [CodeDraftPhoto] {
        get { editor.photos }
        set { editor.photos = newValue }
    }
    private(set) var photosPreparing: Int {
        get { editor.photosPreparing }
        set { editor.photosPreparing = newValue }
    }
    private(set) var saying: Bool {
        get { editor.saying }
        set { editor.saying = newValue }
    }
    private(set) var sayFailure: String? {
        get { editor.sayFailure }
        set { editor.sayFailure = newValue }
    }
    private var lastSent: String? {
        get { editor.lastSent }
        set { editor.lastSent = newValue }
    }
    private(set) var ttyWait: CodeSayOutcome? {
        get { editor.ttyWait }
        set { editor.ttyWait = newValue }
    }
    private(set) var queued: [String] {
        get { editor.queued }
        set { editor.queued = newValue }
    }
    private var queuedWhy: [CodeSayOutcome] {
        get { editor.queuedWhy }
        set { editor.queuedWhy = newValue }
    }
    private var queuedPhotos: [[CodeDraftPhoto]] {
        get { editor.queuedPhotos }
        set { editor.queuedPhotos = newValue }
    }

    private(set) var documents: [URL] {
        get { editor.documents }
        set { editor.documents = newValue }
    }

    func addDocuments(_ urls: [URL]) {
        guard openRef?.isCodex == true, !saying else { return }
        var seen = Set(documents)
        let added = urls.filter { seen.insert($0).inserted }
        guard documents.count + added.count <= 8 else {
            sayFailure = String(localized: "Choose up to 8 files per reply.")
            return
        }
        sayFailure = nil
        documents += added
    }

    func removeDocument(_ url: URL) {
        guard !saying else { return }
        documents.removeAll { $0 == url }
    }

    typealias Reply = CodeOutbox<CodeDraftPhoto>.Item
    private var outbox = CodeOutbox<CodeDraftPhoto>()
    var pendingReplies: [Reply] { outbox.session(openRef) }
    var trackedReplies: [Reply] { outbox.items }
    func attention(for ref: CodeSessionRef) -> Reply? { outbox.attention(for: ref) }

    /// The phone can inspect a blocked reply on Screen without disturbing its draft.
    var inspectedReply: UUID?
    func receipt(for id: UUID) -> CodeReply? {
        trackedReplies.first { $0.id == id }?.receipt ?? snapshot?.replies?.first { $0.id == id }
    }

    func restrictDrafts(to permissions: Permissions) {
        composers.discard { ref in
            ref.isCodex ? !permissions.contains(.codexReply) : !permissions.contains(.codeSteer)
        }
    }

    func forgetReplies() {
        inspectedReply = nil
        outbox = CodeOutbox()
        snapshot?.replies = nil
    }

    /// What an interrupt or stop did, for a moment.
    private(set) var controlNote: String?
    // Lane tty (CODE-TTY-8 to 10): a reply to a session in iTerm that waits for the owner's draft or typing at the
    // Mac, the words of the last reply sent (an Interrupt can hand them back), the sessions whose first-time line was
    // shown, and the menu command refused for an iTerm session (shown with Type at the Mac).
    private(set) var ttyIntroShown: Set<String> = []
    var ttyMenuRefusal: String?
    private var controlNoteClear: Task<Void, Never>?
    /// The composer has the keyboard, so the mode bar steps aside.
    var composing = false {
        // A Code field took the phone's keyboard: Ferry's Mac keyboard closes, or its hidden text view would take
        // the typing back and send it to the Mac unseen.
        didSet { if composing { closeMacKeyboard() } }
    }
    /// Keys on the bar while a session is open: the session view puts the keyboard where that session takes typing.
    var keysRequest = 0
    /// Closes Ferry's Mac keyboard; set by AppModel (a closure, since this model is built inside AppModel's init).
    @ObservationIgnored var closeMacKeyboard: () -> Void = {}

    /// The open session's terminal (CODE-TERM-1 to 3), for the Terminal tab.
    let terminal = CodeTerminalModel()

    // MARK: Commands and quick controls (lane rest: CODE-SAY-3, 4, CODE-CMD-1 to 6)

    /// The open session's command list, as the Mac read it for its folder and account.
    private(set) var commandList: CodeCommandList?
    private(set) var commandsFailure: String?
    private var commandsFor: CodeSessionRef?
    /// The palette sheet is open; `paletteQuery` is what follows the `/`.
    var paletteOpen = false
    var paletteQuery = ""
    /// The model or effort picker, or the mode picker, over the session (CODE-CMD-4).
    var pickerOpen: QuickPicker?
    enum QuickPicker: String, Identifiable { case model, effort, mode; var id: String { rawValue } }
    /// A quick control or Bring here is on its way.
    private(set) var controlBusy = false
    /// A command only the terminal can draw: the session view opens its Terminal tab with this typed, not sent.
    var terminalRequest: String?
    /// Bring here was asked from the Terminal side: the session it continues as opens on its terminal.
    var openTerminalNext = false
    /// When this phone last looked at the open session, before this look (CODE-PROG-3); nil the first time.
    private(set) var lastLooked: Date?
    /// The status table is open over the session (CODE-PROG-7).
    var statusOpen = false
    /// Commands used from the palette, newest first (CODE-CMD-2's Recent).
    private(set) var recentCommands: [String] = (UserDefaults.standard.stringArray(forKey: "codeRecentCommands") ?? [])

    /// The New session sheet (CODE-NEW-1 to 6).
    var newOpen = false
    /// How a start that asked ended (lane new-session, `HostEvent.codeStartDone`); the New sheet reads it.
    var startDone: CodeStartDone?
    var newTab: NewTab = .new
    enum NewTab: Hashable { case new, resume }

    /// The open session as the Mac's list has it now.
    var openInfo: CodeSessionInfo? {
        guard let r = openRef else { return nil }
        return sessions.first { $0.account == r.account && $0.sessionID == r.sessionID }
    }

    /// The oldest ask of the open session: while it waits, the composer sends nothing.
    var openAsk: CodeAsk? {
        guard let r = openRef else { return nil }
        return asks.first { $0.account == r.account && $0.sessionID == r.sessionID }
    }

    var asks: [CodeAsk] { snapshot?.asks ?? [] }
    var sessions: [CodeSessionInfo] { snapshot?.sessions ?? [] }

    func ask(_ id: String) -> CodeAsk? { asks.first { $0.id == id } ?? lastSeen[id] }

    /// The oldest ask for a session, for its row.
    func ask(forSession s: CodeSessionInfo) -> CodeAsk? {
        asks.first { $0.sessionID == s.sessionID && $0.account == s.account }
    }

    func accountName(_ id: String) -> String {
        MacWords.account(snapshot?.status.accounts.first { $0.id == id }?.name ?? String(id.split(separator: "-").last ?? Substring(id)))
    }

    /// More than one account has sessions or asks: rows and cards carry the account (CODE-LIST-2).
    var showsAccounts: Bool {
        Set(sessions.map(\.account)).union(asks.map(\.account)).count > 1
    }

    // MARK: Snapshots

    func apply(_ snap: CodeSnapshot) {
        // The first list after connecting brings what was already waiting: the chip and the list carry it, no banner.
        noteArrivals(snap, quietly: snapshot == nil)
        snapshot = snap
        if let receipts = snap.replies { outbox.apply(receipts) }
        for a in snap.asks { lastSeen[a.id] = a }
        let live = Set(snap.asks.map(\.id))
        if let b = banner, !live.contains(b.id) { dismissBanner() }
        sending.formIntersection(live)
        sent.formIntersection(live)
        if let id = currentID, !live.contains(id), ended[id] == nil {
            var w = snap.withdrawn.first { $0.askID == id }
            // "Answered here" names the phone that answered; on any other phone it was another phone's answer.
            if var x = w, x.reason == .answeredHere, let by = x.by, by != DeviceInfo.name {
                x.reason = .answeredByPhone
                w = x
            }
            ended[id] = w.map(Ended.withdrawn) ?? .gone
            failures[id] = nil
            scheduleAdvance(from: id, after: w?.reason == .answeredHere ? 1.5 : 3)
        }
        // The journal notes when this phone learned an ask had left, for the withdraw measure (section 4).
        for id in lastSeen.keys where !live.contains(id) && !loggedGone.contains(id) {
            loggedGone.insert(id)
            let w = snap.withdrawn.first { $0.askID == id }
            ConnectionLog.write("code ask gone \(id.prefix(8)) reason=\(w.map { "\($0.reason)" } ?? "none")")
        }
        if loggedGone.count > 200 { loggedGone = [] }
        lastSeen = lastSeen.filter { live.contains($0.key) || $0.key == currentID }
        // A card opened with nothing waiting (or whose queue emptied) closes.
        if cardOpen, currentID == nil { cardOpen = false }
        // A tapped alert waits for the list that carries its ask (after a launch or a reconnect).
        if let p = pendingAlert {
            if let a = snap.asks.first(where: { $0.id == p.id }) {
                dismissBanner()
                openFromAsk(a)
                ConnectionLog.write(String(format: "code open alert %@ after=%.0fms", String(p.id.prefix(8)), Date().timeIntervalSince(p.at) * 1000))
            } else if Date().timeIntervalSince(p.at) > 20 {
                pendingAlert = nil
                ConnectionLog.write("code open alert \(p.id.prefix(8)) gone")
            }
        }
    }

    /// An alert the owner tapped, waiting for a list that carries its ask; any session opening clears it.
    private var pendingAlert: (id: String, at: Date)?

    /// A tapped alert (lane push, CODE-NOTE-2): its ask's session opens with that ask's card on top. Right away when
    /// the list on hand carries the ask; otherwise when the next list after the launch or reconnect does, for up to
    /// 20 seconds. An ask that left the Mac in the meantime leaves the phone on the Code list, which says where
    /// things stand.
    func openAlert(_ askID: String) {
        dismissBanner()
        if let a = asks.first(where: { $0.id == askID }) {
            openFromAsk(a)
            ConnectionLog.write("code open alert \(askID.prefix(8)) at once")
            return
        }
        pendingAlert = (askID, Date())
    }

    func removeCodex() {
        if openRef?.isCodex == true { closeSession() }
        composers.discard { $0.isCodex }
        snapshot?.sessions.removeAll { $0.account == CodeSessionRef.codexAccount }
        snapshot?.status.accounts.removeAll { $0.id == CodeSessionRef.codexAccount }
    }

    /// The phone lost its grant or switched Macs: nothing from before may stay on screen.
    func reset() {
        snapshot = nil
        forgetReplies()
        cardOpen = false
        currentID = nil
        ended = [:]
        lastSeen = [:]
        sending = []
        sent = []
        failures = [:]
        advance?.cancel()
        clearSession()
        composers = CodeComposers()
        pendingAlert = nil
        newOpen = false
        terminal.reset()
        dismissBanner()
        bannered = []
    }

    // MARK: The card queue (CODE-ASK-8)

    func open(_ askID: String? = nil) {
        guard let id = askID ?? asks.first?.id else { return }
        advance?.cancel()
        ended = ended.filter { $0.key == id }
        currentID = id
        cardOpen = true
    }

    func closed() {
        advance?.cancel()
        currentID = nil
        ended = [:]
        cardOpen = false
    }

    /// Position of the open card among the waiting asks, nil once it has left.
    var index: Int? { currentID.flatMap { id in asks.firstIndex { $0.id == id } } }

    func step(_ delta: Int) {
        guard !asks.isEmpty else { return }
        let i = index ?? -1
        let next = min(max(i + delta, 0), asks.count - 1)
        guard next != i else { return }
        advance?.cancel()
        if let id = currentID, ended[id] != nil { ended[id] = nil }
        currentID = asks[next].id
    }

    private func scheduleAdvance(from id: String, after seconds: Double) {
        advance?.cancel()
        advance = Task { [weak self] in
            try? await Task.sleep(for: .seconds(seconds))
            guard !Task.isCancelled, let self, self.currentID == id else { return }
            self.ended[id] = nil
            self.lastSeen[id] = nil
            if let next = self.asks.first {
                self.currentID = next.id
            } else {
                self.currentID = nil
                self.cardOpen = false
            }
        }
    }

    // MARK: Answers

    func answer(_ ask: CodeAsk, _ decision: CodeDecision, via connection: MacConnection?) {
        guard !sending.contains(ask.id), !sent.contains(ask.id), ended[ask.id] == nil else { return }
        failures[ask.id] = nil
        sending.insert(ask.id)
        let tapped = Date()
        ConnectionLog.write("code answer tap \(ask.id.prefix(8)) \(decision.logWord)")
        #if DEBUG
        if CodeFixture.active {
            Task { [weak self] in
                try? await Task.sleep(for: .milliseconds(600))
                self?.fixtureAnswered(ask, decision)
            }
            return
        }
        #endif
        guard let connection else {
            sending.remove(ask.id)
            failures[ask.id] = String(localized: "Not connected to the Mac. Nothing was sent.")
            return
        }
        Task { [weak self] in
            do {
                _ = try await connection.run(.codeAnswer(CodeAnswer(askID: ask.id, digest: ask.digest, decision: decision)))
                ConnectionLog.write("code answer done \(ask.id.prefix(8)) after=\(Int(Date().timeIntervalSince(tapped) * 1000))ms")
                guard let self else { return }
                self.sending.remove(ask.id)
                // The Mac withdraws it with "answered here" once Claude Code has it; until then the card says Sent.
                if self.asks.contains(where: { $0.id == ask.id }) { self.sent.insert(ask.id) }
            } catch let f as CommandFailure {
                self?.sending.remove(ask.id)
                self?.failures[ask.id] = MacWords.local(f.message)
            } catch {
                self?.sending.remove(ask.id)
                self?.failures[ask.id] = error.localizedDescription
            }
        }
    }

    // MARK: Watching (CODE-LIST-1)

    func setWatching(_ on: Bool, connection: MacConnection?) {
        watching = on
        sendWatch(connection)
    }

    /// A pull to refresh and reconnect both read the same per-phone snapshot.
    /// A read for a previous Mac, session or visibility state cannot replace it.
    func sendWatch(_ connection: MacConnection?) {
        guard let connection else { return }
        Task { [weak self] in _ = await self?.refreshStatus(connection) }
    }

    func refreshStatus(_ connection: MacConnection) async -> String? {
        guard connection === AppModel.shared.connection, connection.supportsCode, connection.permissions.seesCode else { return nil }
        let on = watching
        let epoch = connection.sessionEpoch
        let permissions = connection.permissions
        do {
            guard case .code(let snap) = try await connection.run(.codeWatch(on)),
                  connection === AppModel.shared.connection, on == watching,
                  connection.sessionEpoch == epoch, permissions == connection.permissions else { return nil }
            apply(snap)
            if !permissions.contains(.codexRead) || connection.state == .locked { removeCodex() }
            return nil
        } catch {
            guard connection === AppModel.shared.connection, connection.sessionEpoch == epoch else { return nil }
            return CodeModel.message(error)
        }
    }

    // MARK: Requests

    /// Every C2 request goes through here, so the Debug fixture can answer without a Mac.
    func run(_ command: Command, timeout: TimeInterval = 15) async throws -> ReplyValue {
        #if DEBUG
        if CodeFixture.active { return try await CodeFixture.reply(to: command, model: self) }
        #endif
        guard let connection = AppModel.shared.connection else {
            throw CommandFailure(.failed, String(localized: "Not connected to the Mac. Nothing was sent."))
        }
        return try await connection.run(command, timeout: timeout)
    }

    /// A failure in the phone's own words: the Mac's sentences go through MacWords (lane c4).
    static func message(_ error: Error) -> String {
        (error as? CommandFailure).map { MacWords.local($0.message) } ?? error.localizedDescription
    }

    // MARK: Following a session (CODE-READ-1 to 3)

    /// Opens the session view: the newest 200 entries, then the Mac streams new ones (`codeFollow`).
    func openSession(_ ref: CodeSessionRef, hint: SessionHint) {
        pendingAlert = nil
        guard openRef != ref else { return }
        if openRef != nil { stopFollowing() }
        clearSession()
        openRef = ref
        composers.select(ref)
        lastLooked = (UserDefaults.standard.dictionary(forKey: "codeLastLooked")?["\(ref.account)/\(ref.sessionID)"] as? Double)
            .map { Date(timeIntervalSince1970: $0) }
        openHint = hint
        readNewest()
    }

    /// Back to the list: the Mac stops streaming.
    func closeSession() {
        if let r = openRef {
            var d = UserDefaults.standard.dictionary(forKey: "codeLastLooked") ?? [:]
            d["\(r.account)/\(r.sessionID)"] = Date().timeIntervalSince1970
            if d.count > 200 { d = d.filter { ($0.value as? Double ?? 0) > Date().timeIntervalSince1970 - 30 * 86_400 } }
            UserDefaults.standard.set(d, forKey: "codeLastLooked")
        }
        stopFollowing()
        clearSession()
    }

    private func clearSession() {
        readGen += 1
        sessionGen += 1
        openRef = nil
        openHint = nil
        entries = []
        hasMore = false
        facts = nil
        readState = .loading
        loadingOlder = false
        startedNote = nil
        firstPageAt = nil
        following = false
        composers.select(nil)
        ttyMenuRefusal = nil
        controlNote = nil
        composing = false
        paletteOpen = false
        statusOpen = false
        pickerOpen = nil
        terminalRequest = nil
        controlBusy = false
    }

    /// Code came on screen or went away (another mode, the app in the background): follow only while it shows.
    func setVisible(_ on: Bool) {
        visible = on
        if on {
            if openRef != nil { readNewest() }
        } else {
            stopFollowing()
        }
    }

    /// A new session with the Mac: its follow is gone, so read again and follow again (CODE-READ-2).
    func reconnected() {
        following = false
        if visible, openRef != nil { readNewest() }
        terminal.reconnected()
    }

    /// The newest page, merged into what is shown (older pages stay), then follow.
    private func readNewest(after: Date? = nil) {
        guard let ref = openRef else { return }
        readGen += 1
        let gen = readGen
        Task { [weak self] in
            do {
                let v = try await self?.run(.codeRead(ref, before: nil, limit: 200), timeout: 20)
                guard let self, self.readGen == gen, self.openRef == ref, case .codeConversation(let conv)? = v else { return }
                let first = self.readState != .loaded
                self.merge(conv.entries, after: after)
                if first { self.hasMore = conv.hasMore }
                self.facts = conv.facts
                self.readState = .loaded
                if self.firstPageAt == nil { self.firstPageAt = Date() }
                if let next = conv.continuedIn, next != ref.sessionID {
                    self.continueIn(next)
                } else {
                    self.startFollowing(ref, gen: gen)
                }
            } catch {
                guard let self, self.readGen == gen else { return }
                if self.entries.isEmpty { self.readState = .failed(CodeModel.message(error)) }
            }
        }
    }

    private func startFollowing(_ ref: CodeSessionRef, gen: Int) {
        guard visible else { return }
        Task { [weak self] in
            guard (try? await self?.run(.codeFollow(ref))) != nil else { return }
            guard let self, self.readGen == gen, self.openRef == ref else { return }
            // The Mac's first `codeEntries` after a follow repeats the newest 20 entries, which closes any gap
            // since the read; merging by id makes the repeat harmless.
            self.following = true
        }
    }

    private func stopFollowing() {
        guard following || openRef != nil else { return }
        following = false
        Task { [weak self] in _ = try? await self?.run(.codeFollow(nil)) }
    }

    /// Older entries, when the reader scrolls to the top (CODE-READ-3).
    func loadOlder() {
        guard let ref = openRef, hasMore, !loadingOlder, readState == .loaded, let first = entries.first?.id else { return }
        loadingOlder = true
        let gen = readGen
        Task { [weak self] in
            let v = try? await self?.run(.codeRead(ref, before: first, limit: 200), timeout: 20)
            guard let self, self.readGen == gen else { return }
            self.loadingOlder = false
            guard self.openRef == ref, case .codeConversation(let conv)? = v else { return }
            self.merge(conv.entries)
            self.hasMore = conv.hasMore
        }
    }

    /// A start that asked has ended: started, or why not (lane new-session).
    func applyStartDone(_ d: CodeStartDone) {
        startDone = d
    }

    /// New entries for the followed session: same id replaces (a tool line whose result arrived), new ones append.
    func applyEntries(_ d: CodeEntriesDelta) {
        guard let ref = openRef, d.session == ref else { return }
        merge(d.entries)
        if let f = d.facts { facts = f }
        if let next = d.continuedIn, next != ref.sessionID { continueIn(next) }
    }

    /// The conversation goes on under a new session id (`continued-in`, spike S4): the same view keeps its place and
    /// its entries; only what the new transcript adds after them joins it.
    private func continueIn(_ next: String) {
        guard let ref = openRef else { return }
        stopFollowing()
        let destination = CodeSessionRef(account: ref.account, sessionID: next)
        composers.continued(in: destination)
        openRef = destination
        readNewest(after: entries.last?.time)
    }

    /// Replaces by id and inserts new entries in time order. `after` drops entries no newer than it whose id is not
    /// already here (a continued transcript may repeat the history under new ids).
    private func merge(_ incoming: [CodeEntry], after: Date? = nil) {
        guard !incoming.isEmpty else { return }
        var list = entries
        var index: [String: Int] = [:]
        for (i, e) in list.enumerated() { index[e.id] = i }
        var added = false
        for e in incoming {
            if let i = index[e.id] {
                list[i] = e
            } else {
                if let after, e.time <= after { continue }
                index[e.id] = list.count
                list.append(e)
                added = true
                settleQueued(by: e)
            }
        }
        if added {
            // Stable by time: entries keep their order when times tie.
            list = list.enumerated().sorted { a, b in
                a.element.time == b.element.time ? a.offset < b.offset : a.element.time < b.element.time
            }.map(\.element)
        }
        entries = list
    }

    /// A queued reply leaves once it shows in the transcript. One Ferry Host gave up on (an error note whose id
    /// starts with `ferry-`, within 10 minutes) leaves too, and its text comes back to an empty field.
    private func settleQueued(by e: CodeEntry) {
        if e.kind == .prompt, let q = queued.indices.first(where: { i in
            let pics = i < queuedPhotos.count ? queuedPhotos[i].count : 0
            // A photo-only reply shows as its count, so it settles by a prompt with pictures and no words.
            return pics > 0 && e.text.isEmpty ? (e.images ?? 0) > 0 : CodeModel.same(queued[i], e.text)
        }) {
            queued.remove(at: q)
            if q < queuedPhotos.count { queuedPhotos.remove(at: q) }
            if q < queuedWhy.count { queuedWhy.remove(at: q) }
            if queued.isEmpty { ttyWait = nil }
        } else if e.kind == .note, e.isError, e.id.hasPrefix("ferry-"), !queued.isEmpty {
            ttyWait = nil
            let text = queued.removeFirst()
            let pics = queuedPhotos.isEmpty ? [] : queuedPhotos.removeFirst()
            if !queuedWhy.isEmpty { queuedWhy.removeFirst() }
            // The words and the photos come back; a photo-only reply's count word never lands in the field.
            if pics.isEmpty || text != CodeModel.photoCount(pics.count),
               draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { draft = text }
            photos = Array((pics + photos.filter { p in !pics.contains { $0.id == p.id } }).prefix(CodePhoto.maxPerReply))
        }
    }

    /// The same words, whitespace and Claude Code's `<pasted_content>` wrapper aside, so a long reply's bubble settles
    /// when the transcript shows it (lead 05:46, review F19).
    private static func same(_ a: String, _ b: String) -> Bool {
        CodeDelivery.squash(a) == CodeDelivery.squash(b)
    }

    // MARK: Replying, interrupting, stopping (CODE-SAY-1, 2)

    func say() {
        guard photosPreparing == 0 else { return }
        // A slash command goes alone: Claude Code would read "[Image #1] /compact" as a prompt. The photos stay in
        // the strip for the next reply (review F23).
        let command = openRef?.isCodex != true && draft.trimmingCharacters(in: .whitespacesAndNewlines).hasPrefix("/")
        say(text: draft, photos: command ? [] : photos)
    }

    /// The Mac takes photos into a reply (its welcome lists `codePhotosFeature`).
    var photosSupported: Bool {
        #if DEBUG
        if CodeFixture.active { return true }
        #endif
        return AppModel.shared.connection?.welcome?.features?.contains(openRef?.isCodex == true ? codexPhotosFeature : codePhotosFeature) == true
    }

    var canAddPhoto: Bool { photos.count + photosPreparing < CodePhoto.maxPerReply }

    /// The open session lives in iTerm and this Mac types into it (its welcome lists `TerminalTyping.feature`): the
    /// composer works as for a background session (lane tty, CODE-TTY-8).
    func typesIntoITerm(place: String, background: Bool) -> Bool {
        guard openRef?.isCodex != true, !background, place.lowercased().hasPrefix("iterm") else { return false }
        #if DEBUG
        if CodeFixture.active { return true }
        #endif
        return AppModel.shared.connection?.welcome?.features?.contains(TerminalTyping.feature) == true
    }

    /// The first time a session in iTerm is opened, one quiet line says where the words go.
    func ttyIntroSeen(_ ref: CodeSessionRef) { ttyIntroShown.insert("\(ref.account)/\(ref.sessionID)") }
    func ttyIntroPending(_ ref: CodeSessionRef) -> Bool { !ttyIntroShown.contains("\(ref.account)/\(ref.sessionID)") }

    /// Cancel on a reply waiting for the owner at the Mac: the Mac gives it up and the words come back here.
    func cancelWaiting() {
        guard let ref = openRef else { return }
        ttyWait = nil
        Task { [weak self] in
            do { _ = try await self?.run(.codeITerm(CodeITermAction(session: ref, kind: .cancelReply)), timeout: 15) } catch {
                self?.sayFailure = CodeModel.message(error)
            }
        }
    }

    /// Wait: the notice goes; the reply keeps waiting on the Mac (within its limit).
    func keepWaiting() { ttyWait = nil }

    /// "Photo", "2 photos": whole phrases, so Arabic says each its own way: one (صورة), two in the dual (صورتان,
    /// review F13), and three or four, the most a reply holds (CodePhoto.maxPerReply), in the plural of 3 to 10.
    static func photoCount(_ n: Int) -> String {
        switch n {
        case 1: String(localized: "code.photo.one", defaultValue: "Photo")
        case 2: String(localized: "code.photo.two", defaultValue: "2 photos")
        default: String(localized: "\(n) photos")
        }
    }

    /// Picked items count as preparing the moment they are picked, before their bytes load (an iCloud original can
    /// take seconds), so a tile shows and Send waits for them (review F1). Returns how many fit.
    func reservePhotos(_ n: Int) -> Int {
        let k = min(n, max(0, CodePhoto.maxPerReply - photos.count - photosPreparing))
        photosPreparing += k
        return k
    }

    /// Picked from the library, already reserved: loaded and made ready one at a time, so only one original is in
    /// memory at once (a ProRAW original can pass 50 MB; review F23), then added in the order picked; a picture whose
    /// bytes did not load is reported, never dropped silently. The session is the one open when they were picked: the
    /// captured editor also receives the photos if the owner leaves the chat during preparation.
    func addPhotos(_ items: [PhotosPickerItem], reserved: Int) {
        guard let ref = openRef else { photosPreparing = max(0, photosPreparing - reserved); return }
        let owner = editor
        Task { [weak owner] in
            var made: [CodeDraftPhoto?] = []
            for item in items {
                let data = try? await item.loadTransferable(type: Data.self)
                made.append(await Task.detached(priority: .userInitiated) { data.flatMap { CodePhotoMaker.make($0, for: ref) } }.value)
            }
            guard let owner else { return }
            owner.photosPreparing = max(0, owner.photosPreparing - reserved)
            owner.photos += made.compactMap { $0 }
            if made.contains(where: { $0 == nil }) {
                owner.sayFailure = String(localized: "That picture could not be read. Try another one.")
            }
        }
    }

    /// Taken with the camera.
    func addPhoto(_ image: UIImage) {
        guard let ref = openRef, canAddPhoto else { return }
        photosPreparing += 1
        let owner = editor
        Task.detached(priority: .userInitiated) { [weak owner] in
            let made = CodePhotoMaker.make(image, for: ref)
            await MainActor.run { [weak owner] in
                guard let owner else { return }
                owner.photosPreparing = max(0, owner.photosPreparing - 1)
                if let made { owner.photos.append(made) } else { owner.sayFailure = String(localized: "That picture could not be read. Try another one.") }
            }
        }
    }

    func removePhoto(_ id: String) {
        guard !saying else { return }
        photos.removeAll { $0.id == id }
    }

    private var tracksReplies: Bool {
        #if DEBUG
        if CodeFixture.active { return CodeFixture.env["FERRY_CODE_SAY"] == "tracked" }
        #endif
        return AppModel.shared.connection?.welcome?.features?.contains(codeReplyFeature) == true
    }

    /// Start before the first upload. The connection is pinned so a Mac switch can never
    /// route the second photo or the final command to another computer.
    private func submit(_ ref: CodeSessionRef, text: String, sending: [CodeDraftPhoto]) {
        let id = UUID()
        let say = CodeSay(session: ref, text: text, photos: sending.map(\.id), turnWait: true, replyID: id)
        let connection = AppModel.shared.connection
        outbox.prepare(say, photos: sending)
        if CodeModel.same(draft, text) { draft = "" }
        photos.removeAll { p in sending.contains { $0.id == p.id } }
        sayFailure = nil
        saying = true
        let owner = editor
        Task { [weak self] in
            guard let self else { return }
            defer { owner.saying = false }
            @MainActor func current() -> Bool {
                connection === AppModel.shared.connection && self.outbox.items.contains { $0.id == id }
            }
            var submitted = false
            do {
                for p in sending {
                    guard current() else { return }
                    _ = try await self.run(.codePhoto(CodePhoto(session: ref, id: p.id, jpeg: p.jpeg)), timeout: 30)
                }
                guard current(), self.tracksReplies else {
                    throw CommandFailure(.unsupported, "Update Ferry Host to track replies.")
                }
                submitted = true
                _ = try await self.run(.codeSay(say))
                self.outbox.acknowledge(id)
                owner.lastSent = text
            } catch {
                guard current() else { return }
                let failure = error as? CommandFailure
                let uncertain = submitted && (failure?.kind == .timedOut || failure?.message == String(localized: "This may have run on the Mac.")
                                               || failure?.message == "The connection closed.")
                self.outbox.failed(id, message: uncertain ? "Delivery is unknown. Check the session before sending again." : CodeModel.message(error),
                                   uncertain: uncertain)
                if uncertain { self.sendWatch(connection) }
            }
        }
    }

    func cancel(_ item: Reply, onFailure: (@MainActor (String) -> Void)? = nil) {
        guard tracksReplies, item.receipt.state.canCancel, !item.uploading else { return }
        let connection = AppModel.shared.connection
        Task { [weak self] in
            guard let self, connection === AppModel.shared.connection else { return }
            do {
                _ = try await self.run(.codeCancelReply(item.receipt.session, item.id))
                // The command only requests cancellation. Wait for the matching receipt.
            } catch {
                if connection === AppModel.shared.connection {
                    let message = CodeModel.message(error)
                    onFailure?(message)
                    if self.openRef == item.receipt.session { self.sayFailure = message }
                    self.sendWatch(connection)
                }
            }
        }
    }

    func dismiss(_ item: Reply, restore: Bool) {
        guard let latest = pendingReplies.first(where: { $0.id == item.id }), latest.receipt.state.final else { return }
        if restore {
            guard latest.hasOriginal, draft.isEmpty, photos.isEmpty, photosPreparing == 0, !saying else { return }
            draft = latest.text
            photos = latest.photos
        }
        outbox.dismiss(item.id)
    }

    /// Sends `raw` as the next prompt (a reply, or a slash command from the palette), with `photos` attached ahead of
    /// the words (spike S14). The draft and the photos clear only when they are what was sent.
    func say(text raw: String, photos sending: [CodeDraftPhoto] = []) {
        guard let ref = openRef, !saying else { return }
        let text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        let uploads = ref.isCodex ? documents : []
        guard !text.isEmpty || !sending.isEmpty || !uploads.isEmpty else { return }
        if !ref.isCodex && tracksReplies {
            guard !pendingReplies.contains(where: { $0.uploading }) else {
                sayFailure = String(localized: "Wait for the previous upload to finish.")
                return
            }
            submit(ref, text: text, sending: sending)
            return
        }
        saying = true
        sayFailure = nil
        let owner = editor
        let connection = AppModel.shared.connection
        let generation = connection?.teardowns
        Task { [weak self] in
            guard let self else { return }
            defer { owner.saying = false }
            // Returning to the list is allowed. A change of Mac or lost access
            // must stop all later uploads, even on the untracked and Codex paths.
            @MainActor func current() -> Bool {
                connection === AppModel.shared.connection && self.composers.editor(for: ref) === owner
            }
            do {
                @MainActor func checkTarget() throws {
                    guard current(),
                          generation == connection?.teardowns else {
                        throw CommandFailure(.failed, String(localized: "The connection closed before it finished. Send it again."))
                    }
                }
                var paths: [String] = []
                for url in uploads {
                    try checkTarget()
                    guard let connection else { throw CommandFailure(.failed, String(localized: "Not connected to the Mac.")) }
                    let name = try await AppModel.shared.files.attach(url, to: connection)
                    paths.append("~/Downloads/" + name)
                }
                for p in sending {
                    try checkTarget()
                    _ = try await self.run(.codePhoto(CodePhoto(session: ref, id: p.id, jpeg: p.jpeg)), timeout: 30)
                }
                try checkTarget()
                var prompt = text
                if !paths.isEmpty {
                    let list = try JSONEncoder().encode(paths)
                    prompt += (text.isEmpty ? "" : "\n\n") + "Files on this Mac: " + String(decoding: list, as: UTF8.self)
                }
                let v = try await self.run(.codeSay(CodeSay(session: ref, text: prompt, photos: sending.map(\.id), turnWait: true)), timeout: 45)
                guard case .codeSaid(let outcome) = v else { return }
                if CodeModel.same(owner.draft, text) { owner.draft = "" }
                owner.photos.removeAll { p in sending.contains { $0.id == p.id } }
                owner.documents.removeAll { uploads.contains($0) }
                owner.lastSent = prompt
                if outcome == .waitingDraft || outcome == .waitingTyping { owner.ttyWait = outcome }
                let shown = self.openRef == ref && self.entries.contains {
                    $0.kind == .prompt && CodeModel.same($0.text, prompt) && $0.time > Date().addingTimeInterval(-60)
                }
                if !shown && [.queued, .waitingTurn, .waitingDraft, .waitingTyping].contains(outcome) {
                    owner.queued.append(prompt.isEmpty ? CodeModel.photoCount(sending.count) : prompt)
                    owner.queuedPhotos.append(sending)
                    owner.queuedWhy.append(outcome)
                }
            } catch {
                owner.sayFailure = CodeModel.message(error)
            }
        }
    }

    /// Esc: the turn stops, the session stays.
    func interrupt() { control(.interrupt) }
    /// A background session ends; its conversation is kept.
    func stop() { control(.stop) }

    private enum Control { case interrupt, stop }

    /// Takes a background session off the Mac's list (`claude rm`): it stops first if it is working; its conversation
    /// is kept, so Resume can open it again. From the session view it goes back to the list; the line under the top
    /// band says what happened.
    func remove(_ ref: CodeSessionRef) {
        if openRef == ref { sayFailure = nil }
        Task { [weak self] in
            do {
                _ = try await self?.run(.codeRemove(ref), timeout: 45)
                guard let self else { return }
                if self.openRef == ref { self.closeSession() }
                self.composers.discard { $0 == ref }
                AppModel.shared.notice = String(localized: "Removed from the list. Its conversation is kept; Resume can open it.")
            } catch {
                guard let self else { return }
                if self.openRef == ref { self.sayFailure = CodeModel.message(error) } else { AppModel.shared.notice = CodeModel.message(error) }
            }
        }
    }

    private func control(_ what: Control) {
        guard let ref = openRef else { return }
        sayFailure = nil
        let gen = sessionGen
        Task { [weak self] in
            do {
                // Both go through `claude attach` or `claude stop` on the Mac: allow it time.
                let v = try await self?.run(what == .interrupt ? .codeInterrupt(ref) : .codeStop(ref), timeout: 45)
                guard let self, self.sessionGen == gen else { return }
                // Esc came before Claude's answer began: Claude Code put the reply back in its box at the Mac, Ferry
                // took it out, and the words come back here (CODE-TTY-11).
                if case .codeSaid(.putBack)? = v {
                    if let t = self.lastSent, self.draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { self.draft = t }
                    self.showControlNote(String(localized: "Interrupted before Claude answered. Your words are back in the reply field."))
                    return
                }
                self.showControlNote(what == .interrupt
                    ? String(localized: "Esc sent. The turn stops; the session stays.")
                    : String(localized: "Stop sent. The session ends; its conversation is kept."))
            } catch {
                guard let self, self.sessionGen == gen else { return }
                self.sayFailure = CodeModel.message(error)
            }
        }
    }

    private func showControlNote(_ s: String) {
        controlNote = s
        controlNoteClear?.cancel()
        controlNoteClear = Task { [weak self] in
            try? await Task.sleep(for: .seconds(5))
            guard !Task.isCancelled else { return }
            self?.controlNote = nil
        }
    }

    // MARK: Starting and resuming (CODE-NEW-1 to 6)

    func openNew(_ tab: NewTab = .new) {
        newTab = tab
        // Its fields take the phone's keyboard; Ferry's Mac keyboard would take the typing back.
        closeMacKeyboard()
        newOpen = true
    }

    /// A session started or resumed from the sheet opens at once in its view (CODE-NEW-3).
    func started(_ s: CodeStarted, hint: SessionHint, asked: CodeCare?) {
        newOpen = false
        closeSession()
        openSession(s.session, hint: hint)
        if let asked, let mode = s.permissionMode, mode != asked.permissionMode {
            startedNote = String(localized: "Started in \(CodeWords.mode(mode)), not \(asked.word): the account's settings on the Mac decided.")
        }
    }

    /// Opens a session from the list, the card first when it waits on you.
    func openFromList(_ s: CodeSessionInfo) {
        openSession(CodeSessionRef(account: s.account, sessionID: s.sessionID),
                    hint: SessionHint(title: s.title, folder: s.folder, place: s.place, background: s.kind == .background))
        if s.state == .needsYou, let a = ask(forSession: s) { open(a.id) }
    }

    func openFromAsk(_ a: CodeAsk) {
        openSession(CodeSessionRef(account: a.account, sessionID: a.sessionID),
                    hint: SessionHint(title: a.sessionTitle, folder: a.folder, place: a.place, background: a.place == "Background"))
        open(a.id)
    }

    /// Why the queued reply at `i` waits (lane busy-fix); a question when not known.
    func queuedReason(_ i: Int) -> CodeSayOutcome { i < queuedWhy.count ? queuedWhy[i] : .queued }

    #if DEBUG
    func seedOriginal(_ receipt: CodeReply) {
        outbox.prepare(CodeSay(session: receipt.session, text: receipt.preview, replyID: receipt.id), photos: [])
    }

    /// Test runs only: seeds the composer's states for screenshots.
    func fixtureSeed(draft: String? = nil, queued: [String] = [], why: CodeSayOutcome = .queued, failure: String? = nil) {
        if let draft { self.draft = draft }
        self.queued = queued
        self.queuedWhy = queued.map { _ in why }
        sayFailure = failure
    }
    #endif

    #if DEBUG
    private func fixtureAnswered(_ ask: CodeAsk, _ decision: CodeDecision) {
        guard var snap = snapshot else { return }
        snap.asks.removeAll { $0.id == ask.id }
        if CodeFixture.env["FERRY_NATIVE_PREVIEW"] == "1",
           let i = snap.sessions.firstIndex(where: { $0.account == ask.account && $0.sessionID == ask.sessionID }) {
            snap.sessions[i].state = .working
            snap.sessions[i].waitingFor = nil
        }
        let outcome: CodeWithdrawal.Outcome
        switch decision {
        case .deny, .keepPlanning: outcome = .denied
        default: outcome = .allowed
        }
        snap.withdrawn.insert(CodeWithdrawal(askID: ask.id, reason: .answeredHere, outcome: outcome, at: Date()), at: 0)
        snap.at = Date()
        apply(snap)
    }

    /// Test runs only: the Mac answers the open card itself (`FERRY_CODE_WITHDRAW` seconds after launch).
    func fixtureWithdrawCurrent(reason: CodeWithdrawal.Reason, outcome: CodeWithdrawal.Outcome) {
        guard var snap = snapshot, let id = currentID else { return }
        snap.asks.removeAll { $0.id == id }
        snap.withdrawn.insert(CodeWithdrawal(askID: id, reason: reason, outcome: outcome, at: Date()), at: 0)
        snap.at = Date()
        apply(snap)
    }
    #endif
}

// MARK: - Words shared by the list and the cards

enum CodeWords {
    /// Effort levels in words (CODE-SAY-3).
    static func effortWord(_ e: String) -> String {
        switch e {
        case "low": String(localized: "Low")
        case "medium": String(localized: "Medium")
        case "high": String(localized: "High")
        case "xhigh": String(localized: "Extra high")
        case "max": String(localized: "Max")
        default: e
        }
    }

    /// One line under each mode in the mode picker.
    static func modeDetail(_ m: String) -> String? {
        switch m {
        case "default": String(localized: "Claude asks before edits and commands.")
        case "acceptEdits": String(localized: "Edits go ahead; commands still ask.")
        case "plan": String(localized: "Claude plans first and changes nothing until you approve.")
        case "auto": String(localized: "A classifier approves what is safe and asks for the rest.")
        case "bypassPermissions": String(localized: "Runs commands without asking.")
        default: nil
        }
    }

    /// "4 m", "2 h", "3 d": how long a session has been in its state.
    /// "40 s", "12 min", "1 h 12 min": a span of time, for "Active 20 s ago" and "working 41 min" (CODE-PROG-2, 4).
    static func span(_ seconds: TimeInterval) -> String {
        let s = max(0, Int(seconds))
        if s < 60 { return String(localized: "\(s) s") }
        if s < 3600 { return String(localized: "\(s / 60) min") }
        return String(localized: "\(s / 3600) h \((s % 3600) / 60) min")
    }

    static func age(_ since: Date, now: Date) -> String {
        let s = max(0, Int(now.timeIntervalSince(since)))
        if s < 60 { return String(localized: "now") }
        if s < 3600 { return String(localized: "\(s / 60) m") }
        if s < 86_400 { return String(localized: "\(s / 3600) h") }
        return String(localized: "\(s / 86_400) d")
    }

    /// "1:42 left" for a terminal countdown.
    static func left(_ until: Date, now: Date) -> String {
        let s = max(0, Int(until.timeIntervalSince(now).rounded(.up)))
        return String(localized: "\(s / 60):\((s % 60).formatted(.number.precision(.integerLength(2...2)))) left")
    }

    static func clock(_ d: Date) -> String { d.formatted(date: .omitted, time: .shortened) }

    /// The last part of a folder path: `client-portal`. The Mac's home folder (`/Users/<name>`) reads "Home",
    /// where Hatim starts his Personal sessions (spike S8).
    static func folderName(_ path: String) -> String {
        let parts = (path as NSString).pathComponents
        if parts.count == 3, parts[0] == "/", parts[1] == "Users" { return String(localized: "Home") }
        let name = (path as NSString).lastPathComponent
        return name.isEmpty ? path : name
    }

    static func kindWord(_ k: CodeAskKind) -> String {
        switch k {
        case .permission: String(localized: "Approval")
        case .question: String(localized: "Question")
        case .plan: String(localized: "Plan")
        }
    }

    /// The line under a needs-you row's title: what it waits for, with the command when it is short.
    static func waitingLine(_ ask: CodeAsk) -> String {
        switch ask.kind {
        case .permission:
            if let input = ask.input, input.kind == .command {
                return "\(kindWord(.permission)) · \(ltr(input.text.split(separator: "\n").first.map(String.init) ?? input.text))"
            }
            return "\(kindWord(.permission)) · \(own(ask.summary ?? ask.tool))"
        case .question: return "\(kindWord(.question)) · \(own(ask.questions.first?.question ?? ""))"
        case .plan: return "\(kindWord(.plan)) · \(ask.summary.map(own) ?? String(localized: "ready to approve"))"
        }
    }

    /// Permission modes in words, for plan approvals.
    static func mode(_ m: String) -> String {
        switch m {
        case "bypassPermissions": String(localized: "Skip")
        case "auto": String(localized: "Auto")
        case "acceptEdits": String(localized: "Accept edits")
        case "default", "manual": String(localized: "Ask each time")
        case "plan": String(localized: "Plan")
        case "dontAsk": String(localized: "Don't ask")
        default: m
        }
    }

    /// Makes invisible and direction-changing characters visible, so a command reads exactly as it will run
    /// (review r1 F16). Each becomes a bracketed code point.
    static func revealHidden(_ s: String) -> String {
        var out = ""
        for scalar in s.unicodeScalars {
            let v = scalar.value
            let hidden = (0x200B...0x200F).contains(v) || (0x202A...0x202E).contains(v) || (0x2066...0x2069).contains(v)
                || v == 0xFEFF || v == 0x00AD || v == 0x061C || v == 0x180E
                || (scalar.properties.generalCategory == .format && v != 0x200D)
            if hidden {
                out += "⟦U+\(String(format: "%04X", v))⟧"
            } else {
                out.unicodeScalars.append(scalar)
            }
        }
        return out
    }

    static func hasHidden(_ s: String) -> Bool { revealHidden(s) != s }

    /// Commands, paths and code keep their own left-to-right order inside an Arabic line (PRD-code section 10):
    /// wrapped in a left-to-right isolate, so a trailing `/*` or `"` never jumps to the other end.
    static func ltr(_ s: String) -> String { "\u{2066}\(s)\u{2069}" }

    /// Claude's words inside one of Ferry's lines keep the direction they were written in (a first-strong isolate), so
    /// an English question's "?" stays at its end inside an Arabic line.
    static func own(_ s: String) -> String { "\u{2068}\(s)\u{2069}" }

    /// The first strong character decides: Arabic, Hebrew and their kin read right to left; any other letter left to
    /// right. Text with no letters follows the left-to-right default of code.
    static func isRightToLeft(_ s: String) -> Bool {
        for u in s.unicodeScalars {
            let v = u.value
            if (0x0590...0x08FF).contains(v) || (0xFB1D...0xFDFF).contains(v) || (0xFE70...0xFEFF).contains(v) { return true }
            if u.properties.isAlphabetic { return false }
        }
        return false
    }

    /// "Opus 5.5" from `claude-opus-5-5[1m]`, "Haiku 4.5" from `claude-haiku-4-5-20251001`; anything else as it is.
    static func modelName(_ id: String) -> String {
        var s = id.lowercased()
        let wide = s.hasSuffix("[1m]")
        if wide { s = String(s.dropLast(4)) }
        guard s.hasPrefix("claude-") else { return id }
        let parts = s.dropFirst(7).split(separator: "-").map(String.init)
        guard let family = parts.first, family.allSatisfy(\.isLetter) else { return id }
        let version = parts.dropFirst().filter { $0.count <= 2 && $0.allSatisfy(\.isNumber) }.prefix(2).joined(separator: ".")
        let name = family.prefix(1).uppercased() + family.dropFirst() + (version.isEmpty ? "" : " " + version)
        return wide ? name + " · 1M" : name
    }

    /// "today", "yesterday", "Sun" within the week, else "3 Nov".
    static func day(_ d: Date, now: Date) -> String {
        let cal = Calendar.current
        if cal.isDate(d, inSameDayAs: now) { return String(localized: "today") }
        if let y = cal.date(byAdding: .day, value: -1, to: now), cal.isDate(d, inSameDayAs: y) { return String(localized: "yesterday") }
        if now.timeIntervalSince(d) < 6 * 86_400 { return d.formatted(.dateTime.weekday(.abbreviated)) }
        return d.formatted(.dateTime.day().month(.abbreviated))
    }

    /// The time for a past item: the clock today, else the day.
    static func when(_ d: Date, now: Date) -> String {
        Calendar.current.isDate(d, inSameDayAs: now) ? clock(d) : day(d, now: now)
    }

    /// A path with the home folder as `~`: `~/Desktop/Humain/Projects`.
    static func shortPath(_ path: String) -> String {
        let parts = (path as NSString).pathComponents
        if parts.count >= 3, parts[0] == "/", parts[1] == "Users" {
            return (["~"] + parts.dropFirst(3)).joined(separator: "/")
        }
        return path
    }

    /// The folder that holds this one, short: `~/Desktop`.
    static func parentPath(_ path: String) -> String {
        shortPath((path as NSString).deletingLastPathComponent)
    }

    /// The Mac's home folder, `/Users/<name>`, when this path is inside it.
    static func home(of path: String) -> String? {
        let parts = (path as NSString).pathComponents
        guard parts.count >= 3, parts[0] == "/", parts[1] == "Users" else { return nil }
        return "/Users/" + parts[2]
    }

    static func isHome(_ path: String) -> Bool {
        let parts = (path as NSString).pathComponents
        return path == "~" || (parts.count == 3 && parts[0] == "/" && parts[1] == "Users")
    }
}

/// How careful a new session is, in the sheet's words and in Claude Code's flags (CODE-NEW-1).
extension CodeCare {
    var word: String {
        switch self {
        case .skip: String(localized: "Skip")
        case .auto: String(localized: "Auto")
        case .askFirst: String(localized: "Ask first")
        case .planFirst: String(localized: "Plan first")
        }
    }

    /// The permission mode the transcript should report once it starts.
    var permissionMode: String {
        switch self {
        case .skip: "bypassPermissions"
        case .auto: "auto"
        case .askFirst: "default"
        case .planFirst: "plan"
        }
    }

    /// The flag Ferry Host starts it with, for the launch line.
    var flag: String {
        switch self {
        case .skip: "--dangerously-skip-permissions"
        case .auto: "--permission-mode auto"
        case .askFirst: "--permission-mode default"
        case .planFirst: "--permission-mode plan"
        }
    }
}

// MARK: - Commands, quick controls and Bring here (lane rest: CODE-SAY-3, 4, CODE-CMD-1 to 6)

extension CodeModel {
    /// The open session's list, read once per session (the Mac caches it per account and folder).
    func loadCommands() {
        guard let ref = openRef, commandsFor != ref || commandList == nil else { return }
        commandsFor = ref
        commandsFailure = nil
        let gen = sessionGen
        Task { [weak self] in
            do {
                let v = try await self?.run(.codeCommands(ref), timeout: 20)
                guard let self, self.sessionGen == gen, case .codeCommands(let list)? = v else { return }
                self.commandList = list
            } catch {
                guard let self, self.sessionGen == gen else { return }
                self.commandsFor = nil
                self.commandsFailure = CodeModel.message(error)
            }
        }
    }

    func openPalette(query: String = "") {
        paletteQuery = query
        closeMacKeyboard()
        paletteOpen = true
        loadCommands()
    }

    /// What choosing a command does (CODE-CMD-3 to 5). The palette asks first for the ones in `confirm`.
    enum CommandAction: Equatable {
        /// Sent as the next prompt, exactly as written.
        case send(String)
        /// A native picker (CODE-CMD-4).
        case picker(QuickPicker)
        /// The Resume tab of the New sheet (CODE-NEW-6).
        case resume
        /// A menu only the terminal draws: the Terminal tab opens with the command typed and not sent.
        case terminal(String)
    }

    /// Commands that end, reset or move a session ask once more and say what changes (CODE-CMD-5).
    static func confirmation(_ name: String) -> String? {
        switch name {
        case "clear", "reset", "new":
            String(localized: "Starts a new conversation with empty context. This one is kept, and Resume finds it.")
        case "exit", "quit":
            String(localized: "Ends Ferry's own attachment to the session. A background session keeps running.")
        case "stop":
            String(localized: "Stops the session. Its conversation is kept.")
        case "logout":
            String(localized: "Signs this account out on the Mac. Its sessions stop working until you sign in again at the Mac.")
        case "rewind", "checkpoint", "undo":
            String(localized: "Rewinds the conversation or the code to an earlier point. You pick the point in the Terminal tab.")
        case "cd":
            String(localized: "Moves this session to another folder. Claude Code applies that folder's settings and hooks at once.")
        case "remote-control", "rc":
            String(localized: "Makes this session reachable from Remote Control on claude.ai.")
        default: nil
        }
    }

    /// Menus Claude Code draws only in the terminal when given no argument.
    static let menuCommands: Set<String> = TerminalTyping.menuCommands.subtracting(["resume", "continue"])

    static func action(for c: CodeSlashCommand, argument: String?) -> CommandAction {
        let arg = (argument ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let text = arg.isEmpty ? "/\(c.name)" : "/\(c.name) \(arg)"
        switch c.name {
        case "model" where arg.isEmpty: return .picker(.model)
        case "effort" where arg.isEmpty: return .picker(.effort)
        case "resume" where arg.isEmpty: return .resume
        default: break
        }
        if c.source == .terminal || (arg.isEmpty && menuCommands.contains(c.name)) { return .terminal(text) }
        return .send(text)
    }

    func noteRecent(_ name: String) {
        var list = recentCommands.filter { $0 != name }
        list.insert(name, at: 0)
        recentCommands = Array(list.prefix(6))
        UserDefaults.standard.set(recentCommands, forKey: "codeRecentCommands")
    }

    /// Runs a palette choice. The draft clears when it held the `/` query.
    func perform(_ c: CodeSlashCommand, argument: String?) {
        noteRecent(c.name)
        paletteOpen = false
        if draft.hasPrefix("/") { draft = "" }
        // A session in iTerm (lane tty): plain commands are typed there; a menu only the terminal draws is refused with
        // Type at the Mac; the model and effort stay as they are; the mode works.
        if let info = openInfo, typesIntoITerm(place: info.place, background: info.kind == .background) {
            switch Self.action(for: c, argument: argument) {
            case .send(let text):
                switch TerminalTyping.commandKind(text) {
                case .plain: say(text: text)
                case .menu: ttyMenuRefusal = String(localized: "/\(c.name) opens a menu in iTerm. Type at the Mac to use it.")
                case .modelOrEffort: showControlNote(String(localized: "A session in iTerm keeps its model and effort. Bring it here to change them."))
                case .endsSession: showControlNote(String(localized: "Ferry does not end a session in an iTerm window. Type at the Mac to do it there."))
                case .background: showControlNote(String(localized: "Use Bring here in the session's menu to move it to the background."))
                }
            case .picker(.mode): pickerOpen = .mode
            case .picker: showControlNote(String(localized: "A session in iTerm keeps its model and effort. Bring it here to change them."))
            case .resume, .terminal: ttyMenuRefusal = String(localized: "/\(c.name) opens a menu in iTerm. Type at the Mac to use it.")
            }
            return
        }
        switch Self.action(for: c, argument: argument) {
        case .send(let text): say(text: text)
        case .picker(let p): pickerOpen = p
        case .resume: openNew(.resume)
        case .terminal(let text): terminalRequest = text
        }
    }

    /// Model, effort or mode for this session only, through the Mac (CODE-SAY-3).
    func control(model: String? = nil, effort: String? = nil, mode: String? = nil) {
        guard let ref = openRef, !controlBusy else { return }
        controlBusy = true
        sayFailure = nil
        let gen = sessionGen
        Task { [weak self] in
            do {
                let v = try await self?.run(.codeControl(CodeControl(session: ref, model: model, effort: effort, mode: mode)), timeout: 60)
                guard let self, self.sessionGen == gen else { return }
                self.controlBusy = false
                if case .codeControlled(let r)? = v {
                    if let said = r.said, !said.isEmpty {
                        self.showControlNote(MacWords.local(said))
                    } else if let m = r.mode {
                        self.showControlNote(String(localized: "Now in \(CodeWords.mode(m)) for this session."))
                    }
                    if let m = r.mode { self.facts?.permissionMode = m }
                }
            } catch {
                guard let self, self.sessionGen == gen else { return }
                self.controlBusy = false
                self.sayFailure = CodeModel.message(error)
            }
        }
    }

    /// A session living in iTerm goes to the background, and this view follows it there (CODE-SAY-4).
    func bringHere() {
        guard let ref = openRef, !controlBusy else { return }
        controlBusy = true
        sayFailure = nil
        let gen = sessionGen
        let hint = openHint
        Task { [weak self] in
            do {
                let v = try await self?.run(.codeBringHere(ref), timeout: 60)
                guard let self, self.sessionGen == gen else { return }
                self.controlBusy = false
                guard case .codeStarted(let s)? = v else { return }
                let next = SessionHint(title: hint?.title ?? "", folder: hint?.folder ?? "", place: "Background", background: true)
                if s.session != ref {
                    self.closeSession()
                    self.openSession(s.session, hint: next)
                }
                self.showControlNote(String(localized: "In the background now. Reply from here."))
            } catch {
                guard let self, self.sessionGen == gen else { return }
                self.controlBusy = false
                self.openTerminalNext = false
                self.sayFailure = CodeModel.message(error)
            }
        }
    }
}

// MARK: - Where the work is (lane rest: CODE-PROG-3, CODE-WATCH-1)

extension CodeModel {
    /// What happened since this phone last looked, from the conversation it has: files written, commands run, steps
    /// finished, then the newest few tool lines (CODE-PROG-3).
    var changesSinceLooked: [String] {
        guard let since = lastLooked else { return [] }
        let tools = entries.filter { $0.kind == .tool && $0.time > since }
        let steps = (openInfo?.progress?.steps ?? []).filter { $0.at > since }
        guard !tools.isEmpty || !steps.isEmpty else { return [] }
        let edits = tools.filter { t in ["Edited", "Wrote", "Created"].contains { t.text.hasPrefix($0) } }.count
        let runs = tools.filter { $0.text.hasPrefix("Ran") }.count
        var head: [String] = []
        if edits > 0 { head.append(String(localized: "\(edits) file changes")) }
        if runs > 0 { head.append(String(localized: "\(runs) commands run")) }
        if !steps.isEmpty { head.append(String(localized: "\(steps.count) steps finished")) }
        var out = [String(localized: "Since \(CodeWords.clock(since)): \(head.joined(separator: ", "))")]
        out += steps.suffix(3).map { "✓ " + $0.name }
        out += tools.suffix(4).map { "· " + $0.text }
        return out
    }

    /// Watch this session by hand, or stop (CODE-WATCH-1).
    func watchSession(_ on: Bool) {
        guard let ref = openRef else { return }
        Task { [weak self] in
            do { _ = try await self?.run(.codeWatchSession(ref, on), timeout: 10) } catch { self?.sayFailure = CodeModel.message(error) }
        }
    }
}
