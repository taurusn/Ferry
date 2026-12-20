#if DEBUG
import Foundation
import FerryKit

/// Test runs only: Code screens without a Mac, from seeded states (the product build method's "seeded states, not
/// live plans").
///
/// Environment, set with `SIMCTL_CHILD_` in front when launching through `xcrun simctl launch`:
/// - `FERRY_CODE_FIXTURE`: `demo` for the built-in states below, or base64 of a `CodeSnapshot` JSON.
/// - `FERRY_CODE_OPEN`: an ask ID to open its card at launch, or `first`.
/// - `FERRY_CODE_WITHDRAW`: seconds after launch at which the Mac "answers" the open card itself (answered on the Mac).
/// - `FERRY_CODE_GRANT`: `answer` for a phone with Answer only (Steer controls hide), `none` for a phone without Claude
///   Code; default is Answer, Steer and Terminal.
/// C2 (the session view, the composer, New and Resume):
/// - `FERRY_CODE_SESSION`: a session ID to open in the session view at launch (`s-tests`, `s-sync`, `s-sketch`, `s-hero`).
/// - `FERRY_CODE_COMPOSER`: `queued` or `failed` seeds the composer; `draft` puts text in it.
/// - `FERRY_CODE_SAY`: what Send gets back: `delivered` (default), `queued`, `queuedfail` (queued, then Ferry Host's
///   error note after 3 s) or `fail`.
/// - `FERRY_CODE_NEW`: opens the New sheet: `new`, `filled`, `folders`, `untrusted`, `trust`, `resume`, `personal`, `personal-folders`.
/// - `FERRY_CODE_PAGE`: entries per page, to see older entries load on scroll.
/// - `FERRY_CODE_OPENTOOLS`: `1` opens every tool line to its detail.
/// C4 (attention on every mode, Settings):
/// - `FERRY_CODE_MODE`: the mode to show at launch (`pad`, `screen`, `media`, `apps`, `layouts`, `code`).
/// - `FERRY_CODE_ARRIVE`: seconds after launch at which a new approval arrives (the banner and the chip).
/// - `FERRY_CODE_SETTINGS`: `settings` opens More, Settings; `bar` opens More, Bottom bar; `more` opens More.
enum CodeFixture {
    static let env = ProcessInfo.processInfo.environment
    static let active = env["FERRY_CODE_FIXTURE"] != nil

    static var grant: Permissions {
        if env["FERRY_NATIVE_PREVIEW"] == "1" { return [.codeAnswer, .codeSteer, .apps, .screen, .codexRead, .codexReply] }
        return switch env["FERRY_CODE_GRANT"] {
        case "codex": [.codexRead, .codexReply, .files]
        case "tracked": [.codeAnswer, .codeSteer, .apps]
        case "answer": [.codeAnswer]
        case "none": []
        default: [.codeAnswer, .codeSteer, .codeTerminal]
        }
    }

    static func snapshot() -> CodeSnapshot? {
        guard let value = env["FERRY_CODE_FIXTURE"] else { return nil }
        if env["FERRY_NATIVE_PREVIEW"] == "1" { return nativeExample() }
        if value == "codex" {
            var session = CodeSessionInfo(account: CodeSessionRef.codexAccount, sessionID: "s-codex",
                                          title: "Review the brief", folder: "/tmp", branch: nil, kind: .interactive,
                                          place: "Codex", state: .idle, since: Date())
            session.codexCanReply = true
            return demo().forPhone(claude: false, codex: [session])
        }
        if value == "demo" { return demo() }
        guard let data = Data(base64Encoded: value) else { return nil }
        return try? WireJSON.decode(CodeSnapshot.self, from: data)
    }

    @MainActor static func start(_ model: CodeModel) {
        guard let snap = snapshot() else { return }
        if env["FERRY_NATIVE_PREVIEW"] == "1", let receipt = snap.replies?.first {
            model.seedOriginal(receipt)
        }
        model.apply(snap)
        if let open = env["FERRY_CODE_OPEN"] {
            model.open(open == "first" ? nil : open)
        }
        let initial = env["FERRY_CODE_SESSION"] ?? (env["FERRY_NATIVE_PREVIEW"] == "1" ? "arabic" : nil)
        if let id = initial, let s = snap.sessions.first(where: { $0.sessionID == id }) {
            model.openFromList(s)
            if s.state == .needsYou, env["FERRY_CODE_OPEN"] == nil { model.closed() }
            switch env["FERRY_CODE_COMPOSER"] {
            case "tracked":
                if var snapshot = model.snapshot, let ref = model.openRef {
                    let first = CodeSay(session: ref, text: "Check the route again.", replyID: UUID())
                    let next = CodeSay(session: ref, text: "Check the route again.", photos: ["fixture"], replyID: UUID())
                    snapshot.replies = [CodeReply(first, id: first.replyID!, state: .unclear),
                                        CodeReply(next, id: next.replyID!, state: .previous)]
                    model.apply(snapshot)
                }
            case "queued": model.fixtureSeed(queued: ["Also log which route won, at info level, so the next stall is easy to read."])
            case "turnwait": model.fixtureSeed(queued: ["Also log which route won, at info level, so the next stall is easy to read."], why: .waitingTurn)
            case "failed": model.fixtureSeed(draft: "Also log which route won.", failure: MacWords.local("The reply did not show in the conversation. Check the session before sending it again."))
            case "draft": model.fixtureSeed(draft: "Also log which route won, at info level.")
            default: break
            }
        }
        if let n = env["FERRY_CODE_NEW"] {
            model.openNew(n == "resume" ? .resume : .new)
        }
        if env["FERRY_CODE_STATUS"] != nil {
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(600))
                model.statusOpen = true
            }
        }
        // Lane rest: `PALETTE=<query>` opens the command palette, `PICKER=model|effort|mode` a quick picker.
        if let q = env["FERRY_CODE_PALETTE"] {
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(600))
                model.openPalette(query: q == "-" ? "" : q)
            }
        }
        if let p = env["FERRY_CODE_PICKER"], let kind = CodeModel.QuickPicker(rawValue: p) {
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(600))
                model.loadCommands()
                model.pickerOpen = kind
            }
        }
        if let s = env["FERRY_CODE_ARRIVE"], let seconds = Double(s) {
            Task { @MainActor in
                try? await Task.sleep(for: .seconds(seconds))
                guard var snap = model.snapshot else { return }
                let at = Date()
                let ask = CodeAsk(
                    id: "ask-push", digest: "d-push", account: "~/.claude-humain", sessionID: "s-runner", sessionTitle: "Runner fleet rollout",
                    folder: "/Users/hatim/Desktop/Humain/Projects/DeployNow", branch: "task/ci-runner", place: "iTerm", kind: .permission,
                    tool: "Bash", what: "Claude wants to run a command", summary: "Push the branch for review",
                    input: CodeInput(kind: .command, text: "git push -u origin task/ci-runner"),
                    permissionMode: "default", alsoWaitingIn: "iTerm", arrivedAt: at)
                snap.asks.append(ask)
                snap.sessions.insert(CodeSessionInfo(account: "~/.claude-humain", sessionID: "s-runner", title: "Runner fleet rollout",
                                                     folder: ask.folder, branch: ask.branch, kind: .interactive, place: "iTerm",
                                                     state: .needsYou, waitingFor: "permission prompt", since: at), at: 0)
                snap.at = at
                model.apply(snap)
            }
        }
        if let s = env["FERRY_CODE_WITHDRAW"], let seconds = Double(s) {
            Task { @MainActor in
                try? await Task.sleep(for: .seconds(seconds))
                model.fixtureWithdrawCurrent(reason: .answeredOnMac, outcome: .allowed)
            }
        }
    }

    private static func nativeExample() -> CodeSnapshot {
        let now = Date()
        let personal = "~/.claude"
        let codex = CodeSessionRef.codexAccount
        let accounts = [CodeAccount(id: personal, name: "Claude", canStart: false),
                        CodeAccount(id: codex, name: "Codex", canStart: false)]
        let folder = "~/Ferry"
        let ask = CodeAsk(id: "photo-choice", digest: "preview", account: personal,
                          sessionID: "photos", sessionTitle: "Photo picker", folder: folder,
                          branch: "main", place: "Background", kind: .question,
                          tool: "AskUserQuestion", what: "Choose a photo limit",
                          questions: [CodeQuestion(question: "How many photos should a reply allow?", header: "Photos",
                              options: [.init(label: "One photo", description: "Keep the picker simple"),
                                        .init(label: "Up to four", description: "Send several screenshots together")],
                              multiSelect: false)], permissionMode: "default", arrivedAt: now)
        var thread = CodeSessionInfo(account: codex, sessionID: "arabic", title: "Arabic layout",
                                     folder: folder, branch: "main", kind: .interactive, place: "Codex",
                                     state: .working, latest: "Checking the title on a smaller screen", since: now.addingTimeInterval(-60))
        thread.codexCanReply = true
        let other = CodeSessionInfo(account: personal, sessionID: "reconnect", title: "Hotspot retry",
                                    folder: folder, branch: "main", kind: .interactive, place: "iTerm",
                                    state: .idle, latest: "Waiting for input", since: now.addingTimeInterval(-120))
        let choice = CodeSessionInfo(account: personal, sessionID: "photos", title: ask.sessionTitle,
                                     folder: folder, branch: "main", kind: .background, place: "Background",
                                     state: .needsYou, waitingFor: "input needed", since: now)
        let say = CodeSay(session: CodeSessionRef(account: personal, sessionID: other.sessionID), text: "Try twice with the same words.", replyID: UUID())
        var snap = CodeSnapshot(status: CodeStatus(hooks: .connected, claudeVersion: "", accounts: accounts),
                                sessions: [thread, choice, other], asks: [ask], withdrawn: [], at: now)
        var receipt = CodeReply(say, id: say.replyID!, state: .draft)
        if env["FERRY_PREVIEW_REPLY"] == "uncertain" {
            receipt.state = .uncertain
            receipt.message = "Delivery is unknown. Check the session before sending again."
        }
        snap.replies = [receipt]
        return snap
    }

    static func demo() -> CodeSnapshot {
        let now = Date()
        let humain = "~/.claude-humain", personal = "~/.claude-personal"
        let accounts = [CodeAccount(id: personal, name: "Personal", plan: "Claude Max", canStart: true),
                        CodeAccount(id: humain, name: "HUMAIN", plan: "Claude Team", canStart: true)]
        let removal = CodeAsk(
            id: "ask-rm", digest: "d-rm", account: humain, sessionID: "s-intake", sessionTitle: "Intake form review",
            folder: "/Users/hatim/Desktop/Humain/Projects/client-portal", branch: "main", place: "iTerm", kind: .permission,
            tool: "Bash", what: "Claude wants to remove files", summary: "Clear the old build output before rebuilding",
            input: CodeInput(kind: .command, text: "rm -rf \"$BUILD_DIR\"/*"),
            danger: "A folder named by a shell variable: if it is empty, this removes from the root",
            blocksAt: now.addingTimeInterval(102), permissionMode: "bypassPermissions", alsoWaitingIn: "iTerm",
            arrivedAt: now.addingTimeInterval(-18))
        let question = CodeAsk(
            id: "ask-q", digest: "d-q", account: personal, sessionID: "s-sync", sessionTitle: "Linen sync on hotspot",
            folder: "/Users/hatim/Developer/Satr", branch: "sync-p2p", place: "Background", kind: .question,
            tool: "AskUserQuestion", what: "Claude is asking you",
            questions: [
                CodeQuestion(question: "Which link should sync try first?", header: "Transport", options: [
                    .init(label: "Peer-to-peer Wi-Fi", description: "Fastest when both phones are close; no router needed"),
                    .init(label: "The hotspot", description: "Works across the room; slower, and the hotspot phone pays the battery"),
                    .init(label: "Race both", description: "Use whichever connects first; a little more radio time"),
                ], multiSelect: false),
                CodeQuestion(question: "Which checks should run before it ships?", header: "Checks", options: [
                    .init(label: "Unit tests", description: "LinenKit, about 40 s"),
                    .init(label: "Loopback link", description: "Two helpers on this Mac"),
                    .init(label: "On the iPhone", description: "Needs the phone on the desk"),
                ], multiSelect: true),
            ], permissionMode: "bypassPermissions", arrivedAt: now.addingTimeInterval(-240))
        let plan = CodeAsk(
            id: "ask-plan", digest: "d-plan", account: personal, sessionID: "s-hero", sessionTitle: "Loom hero copy",
            folder: "/Users/hatim/Desktop/Loom/loom-site", branch: "main", place: "iTerm", kind: .plan,
            tool: "ExitPlanMode", what: "Claude has a plan", summary: "Rewrite the hero around one promise",
            plan: """
            # Rewrite the hero around one promise

            ## What changes
            1. One headline from the brand line; the three claims move below the fold.
            2. The weave animation starts after the text, not with it.
            3. Arabic headline set in Thmanyah Serif Display at the same weight.

            ## Files
            - `src/Hero.tsx`, `src/copy/ar.json`

            ## Checks
            - `npm run build`, screenshots at 1176 and 390
            """,
            planModes: ["bypassPermissions", "auto", "default"], permissionMode: "plan", arrivedAt: now.addingTimeInterval(-60))
        let edit = CodeAsk(
            id: "ask-edit", digest: "d-edit", account: personal, sessionID: "s-hero", sessionTitle: "Loom hero copy",
            folder: "/Users/hatim/Desktop/Loom/loom-site", branch: "main", place: "iTerm", kind: .permission,
            tool: "Edit", what: "Claude wants to edit a file",
            input: CodeInput(kind: .diff, text: "+2 −1", path: "src/Hero.tsx", lines: [
                .init(.context, "export function Hero() {"),
                .init(.removed, "  return <h1>{copy.claims.join(' · ')}</h1>"),
                .init(.added, "  return <h1>{copy.promise}</h1>"),
                .init(.added, "  // claims move below the fold"),
                .init(.context, "}"),
            ]),
            allowAlways: "Edit files in loom-site for this session", canSwitchToAuto: true,
            permissionMode: "default", alsoWaitingIn: "iTerm", arrivedAt: now.addingTimeInterval(-30))
        let sessions = [
            CodeSessionInfo(account: humain, sessionID: "s-intake", title: "Intake form review",
                            folder: removal.folder, branch: "main", kind: .interactive, place: "iTerm", state: .needsYou,
                            waitingFor: "permission prompt", since: removal.arrivedAt, permissionMode: "bypassPermissions"),
            CodeSessionInfo(account: personal, sessionID: "s-sync", title: "Linen sync on hotspot",
                            folder: question.folder, branch: "sync-p2p", kind: .background, place: "Background", state: .needsYou,
                            waitingFor: "input needed", since: question.arrivedAt),
            CodeSessionInfo(account: personal, sessionID: "s-hero", title: "Loom hero copy",
                            folder: plan.folder, branch: "main", kind: .interactive, place: "iTerm", state: .needsYou,
                            waitingFor: "permission prompt", since: plan.arrivedAt),
            CodeSessionInfo(account: personal, sessionID: "s-sketch", title: "Code section sketches",
                            folder: "/Users/hatim/Desktop/ferry", branch: "code-mode", kind: .interactive, place: "iTerm",
                            state: .working, latest: "Editing code-screens.src.html", since: now.addingTimeInterval(-52 * 60)),
            CodeSessionInfo(account: personal, sessionID: "s-tests", title: "Sync retry on hotspot",
                            folder: "/Users/hatim/Developer/Satr", branch: "sync-p2p", kind: .background, place: "Background",
                            state: .working, latest: "Running make test-sync", since: now.addingTimeInterval(-11 * 60),
                            permissionMode: "bypassPermissions", model: "claude-opus-5-5",
                            progress: CodeProgress(step: "Rerun the sync tests on the hotspot", done: 4, total: 6,
                                                   nextVisible: "a green test run you can try on both phones", estimate: "about 10 min",
                                                   reportedAt: now.addingTimeInterval(-90), added: 1,
                                                   steps: [CodeStep(name: "Read the link code", at: now.addingTimeInterval(-10 * 60)),
                                                           CodeStep(name: "Found the single try", at: now.addingTimeInterval(-8 * 60)),
                                                           CodeStep(name: "Retry three times", at: now.addingTimeInterval(-5 * 60)),
                                                           CodeStep(name: "Log the winning route", at: now.addingTimeInterval(-3 * 60))],
                                                   lastActivity: now.addingTimeInterval(-20), contextTokens: 412_000, contextWindow: 1_000_000,
                                                   workingSince: now.addingTimeInterval(-11 * 60), watching: true,
                                                   watchReason: "Claude reported progress", keepingAwake: true)),
            CodeSessionInfo(account: personal, sessionID: "s-sim", title: "sim follow-up messages",
                            folder: "/Users/hatim/Desktop/sim", branch: "main", kind: .background, place: "Background",
                            state: .done, latest: "Finished", since: now.addingTimeInterval(-40 * 60)),
            // Lane threads (T2): reading states, every Markdown shape Claude writes, in English and in Arabic.
            CodeSessionInfo(account: personal, sessionID: "s-read", title: "Ferry photo path review",
                            folder: "/Users/hatim/Desktop/ferry", branch: "main", kind: .background, place: "Background",
                            state: .done, latest: "Finished", since: now.addingTimeInterval(-6 * 60), model: "claude-opus-5-5"),
            CodeSessionInfo(account: personal, sessionID: "s-arabic", title: "مراجعة نصوص سطر",
                            folder: "/Users/hatim/Developer/Satr", branch: "main", kind: .background, place: "Background",
                            state: .done, latest: "Finished", since: now.addingTimeInterval(-8 * 60), model: "claude-opus-5-5"),
            CodeSessionInfo(account: humain, sessionID: "s-term", title: "Runner fleet notes",
                            folder: "/Users/hatim/Desktop/Humain/Projects/DeployNow", branch: "task/ci-runner", kind: .interactive,
                            place: "Terminal", state: .done, latest: "Turn finished · at its prompt", since: now.addingTimeInterval(-9 * 60)),
            CodeSessionInfo(account: personal, sessionID: "s-fail", title: "Expo opener render",
                            folder: "/Users/hatim/Desktop/Humain/Projects/Riyadh Expo", branch: "main", kind: .background,
                            place: "Background", state: .failed, latest: "API error · overloaded", since: now.addingTimeInterval(-3 * 3600)),
            CodeSessionInfo(account: personal, sessionID: "s-stop", title: "Old spike",
                            folder: "/Users/hatim/Desktop/ferry/spikes", branch: nil, kind: .background,
                            place: "Background", state: .stopped, latest: "Stopped", since: now.addingTimeInterval(-5 * 3600)),
        ]
        return CodeSnapshot(
            status: CodeStatus(hooks: .connected, claudeVersion: "2.1.322", accounts: accounts),
            sessions: sessions, asks: [question, plan, edit, removal],
            withdrawn: [CodeWithdrawal(askID: "ask-old", reason: .answeredOnMac, outcome: .denied, at: now.addingTimeInterval(-20))],
            at: now)
    }
}

// MARK: - C2: the Mac's answers without a Mac

extension CodeFixture {
    static let trustSentence = "Personal has not trusted this folder yet. Run claude there once at the Mac and accept its trust prompt."

    /// What a Mac would answer, a moment later, as Ferry Host does.
    // Simulator-only messages are kept in memory across Code reads. No Mac,
    // terminal or network commands participate in the sample delivery.
    @MainActor private static var simulatedEntries: [CodeSessionRef: [CodeEntry]] = [:]
    @MainActor private static var simulatedSends: [UUID: CodeSay] = [:]

    @MainActor static func finishSampleDraft(_ id: UUID, model: CodeModel) {
        guard env["FERRY_NATIVE_PREVIEW"] == "1",
              let item = model.trackedReplies.first(where: { $0.id == id && $0.receipt.state == .draft }) else { return }
        advancePreview(item.receipt.session, model: model)
    }

    @MainActor private static func advancePreview(_ ref: CodeSessionRef, model: CodeModel) {
        guard var snap = model.snapshot, let index = snap.replies?.firstIndex(where: { $0.session == ref && !$0.state.final }),
              var receipt = snap.replies?[index], [.draft, .previous, .checking].contains(receipt.state) else { return }
        receipt.revision += 1
        receipt.state = .sending
        snap.replies?[index] = receipt
        model.apply(snap)
        let id = receipt.id
        Task { @MainActor [weak model] in
            for state in [CodeReply.State.confirming, .delivered] {
                try? await Task.sleep(for: .milliseconds(700))
                guard let model, var next = model.snapshot, let i = next.replies?.firstIndex(where: { $0.id == id }),
                      var updated = next.replies?[i], !updated.state.final else { return }
                updated.revision += 1
                updated.state = state
                next.replies?[i] = updated
                model.apply(next)
                if state == .delivered {
                    let text = simulatedSends.removeValue(forKey: id)?.text ?? receipt.preview
                    let entry = CodeEntry(id: id.uuidString, kind: .prompt, text: text, time: Date(), images: updated.photos)
                    simulatedEntries[ref, default: []].append(entry)
                    model.applyEntries(CodeEntriesDelta(session: ref, entries: [entry]))
                    advancePreview(ref, model: model)
                }
            }
        }
    }

    @MainActor static func reply(to command: Command, model: CodeModel) async throws -> ReplyValue {
        try? await Task.sleep(for: .milliseconds(350))
        let now = Date()
        switch command {
        case .codeRead(let ref, let before, let limit):
            let all = conversation(ref.sessionID, now: now) + (simulatedEntries[ref] ?? [])
            let page = Int(env["FERRY_CODE_PAGE"] ?? "") ?? limit
            var upTo = all.count
            if let before, let i = all.firstIndex(where: { $0.id == before }) { upTo = i }
            let from = max(0, upTo - page)
            return .codeConversation(CodeConversation(session: ref, entries: Array(all[from..<upTo]), hasMore: from > 0,
                                                      facts: facts(ref.sessionID, now: now)))
        case .codeFollow:
            return .done
        case .activateApp(bundleID: "com.apple.finder"):
            if var snap = model.snapshot, let i = snap.replies?.firstIndex(where: { $0.state == .unclear }) {
                snap.replies?[i].state = .draft
                snap.replies?[i].revision += 1
                model.apply(snap)
            }
            return .done
        case .codeCancelReply(_, let id):
            if var snap = model.snapshot, let i = snap.replies?.firstIndex(where: { $0.id == id }) {
                guard let receipt = snap.replies?[i], receipt.state.canCancel else {
                    throw CommandFailure(.busy, "Delivery is unknown. Check the session before sending again.")
                }
                snap.replies?[i].state = .cancelled
                snap.replies?[i].revision += 1
                model.apply(snap)
                simulatedSends[id] = nil
                if env["FERRY_NATIVE_PREVIEW"] == "1", receipt.state != .previous {
                    if receipt.state == .draft, let next = snap.replies?.firstIndex(where: { $0.session == receipt.session && $0.state == .previous }) {
                        // Cancelling a phone reply never clears the draft on the Mac.
                        snap.replies?[next].state = .draft
                        snap.replies?[next].revision += 1
                        model.apply(snap)
                    } else {
                        advancePreview(receipt.session, model: model)
                    }
                }
            }
            return .done
        case .codeSay(let say):
            if env["FERRY_NATIVE_PREVIEW"] == "1" {
                if let id = say.replyID, var snap = model.snapshot {
                    let behind = snap.replies?.contains { $0.session == say.session && !$0.state.final } == true
                    let receipt = CodeReply(say, id: id, state: behind ? .previous : .checking)
                    simulatedSends[id] = say
                    snap.replies = (snap.replies ?? []) + [receipt]
                    model.apply(snap)
                    if !behind { advancePreview(say.session, model: model) }
                    return .done
                }
                let entry = CodeEntry(id: UUID().uuidString, kind: .prompt, text: say.text, time: now)
                simulatedEntries[say.session, default: []].append(entry)
                model.applyEntries(CodeEntriesDelta(session: say.session, entries: [entry]))
                return .codeSaid(.delivered)
            }
            if let id = say.replyID, var snap = model.snapshot {
                snap.replies = (snap.replies ?? []) + [CodeReply(say, id: id, state: .turn)]
                model.apply(snap)
                return .done
            }
            switch env["FERRY_CODE_SAY"] {
            case "queued":
                return .codeSaid(.queued)
            case "turnwait":
                return .codeSaid(say.turnWait == true ? .waitingTurn : .queued)
            case "queuedfail":
                // Ferry Host held it, then gave up: an error note whose id starts with `ferry-` (lane c2-mac).
                Task { @MainActor in
                    try? await Task.sleep(for: .seconds(3))
                    model.applyEntries(CodeEntriesDelta(session: say.session, entries: [
                        CodeEntry(id: "ferry-queued-1", kind: .note, text: "Your reply was not sent: Claude's question stayed open for 10 minutes.",
                                  isError: true, time: Date())]))
                }
                return .codeSaid(.queued)
            case "fail":
                throw CommandFailure(.failed, "Not sent: the session did not take the reply within 15 seconds. Your text is still here.")
            default:
                model.applyEntries(CodeEntriesDelta(session: say.session, entries: [
                    CodeEntry(id: "said-\(Int(now.timeIntervalSince1970 * 1000))", kind: .prompt, text: say.text, time: now,
                              images: say.photos?.count)]))
                return .codeSaid(.delivered)
            }
        case .codePhoto:
            return .done
        case .codeInterrupt, .codeStop:
            return .done
        case .codeRemove(let ref):
            if var snap = model.snapshot {
                snap.sessions.removeAll { $0.account == ref.account && $0.sessionID == ref.sessionID }
                model.apply(snap)
            }
            return .done
        case .codeFolders(let account):
            return .codeFolders(folders(account, now: now))
        case .codeHistory(let account, let query):
            let list = history(account, now: now).filter { p in
                guard let q = query, !q.isEmpty else { return true }
                return p.title.localizedCaseInsensitiveContains(q) || p.folder.localizedCaseInsensitiveContains(q)
                    || (p.lastPrompt ?? "").localizedCaseInsensitiveContains(q)
            }
            return .codeHistory(list)
        case .codeNew(let new):
            try? await Task.sleep(for: .milliseconds(900))
            let known = folders(new.account, now: now).first { $0.path == new.folder }
            let trustsNothing = !folders(new.account, now: now).contains { $0.trusted == true }
            if CodeWords.isHome(new.folder) {
                throw CommandFailure(.permissionMissing, "Claude Code trusts the home folder one session at a time; pick a project folder.")
            }
            if known?.trusted == false || (known == nil && trustsNothing) {
                throw CommandFailure(.permissionMissing, new.account.hasSuffix("personal") ? trustSentence
                    : "HUMAIN has not trusted this folder yet. Run claude there once at the Mac and accept its trust prompt.")
            }
            lastPrompt = new.prompt
            lastFolder = new.folder
            // A Personal start in Ask first comes up in Manual, as asked; one in Auto shows the CODE-SET-8 line.
            let mode = new.care == .auto ? "default" : new.care.permissionMode
            return .codeStarted(CodeStarted(session: CodeSessionRef(account: new.account, sessionID: "s-new"), backgroundID: "b7f3c2",
                                            permissionMode: mode))
        case .codeCommands:
            return .codeCommands(fixtureCommands(now: now))
        case .codeControl(let c):
            try? await Task.sleep(for: .milliseconds(900))
            if let m = c.model {
                let name = fixtureCommands(now: now).models.first { $0.value == m }?.displayName ?? m
                return .codeControlled(CodeControlled(said: "Set model to \(name) for this session only" + (c.effort.map { " with \($0) effort" } ?? "")))
            }
            if let e = c.effort { return .codeControlled(CodeControlled(said: "Kept model as Opus 5.5 with \(e) effort for this session only")) }
            return .codeControlled(CodeControlled(mode: c.mode))
        case .codeWatchSession:
            return .done
        case .codeITerm:
            return .done
        case .codeBringHere(let ref):
            try? await Task.sleep(for: .milliseconds(1100))
            return .codeStarted(CodeStarted(session: CodeSessionRef(account: ref.account, sessionID: "s-tests"), backgroundID: "9b9dd83f"))
        case .codeResume(let ref):
            try? await Task.sleep(for: .milliseconds(700))
            return .codeStarted(CodeStarted(session: ref, backgroundID: "c19e04", permissionMode: "bypassPermissions"))
        default:
            throw CommandFailure(.unsupported, "Not in the fixture.")
        }
    }

    /// The palette's list as a HUMAIN session in a trusted folder reports it (spike S6), cut short.
    static func fixtureCommands(now: Date) -> CodeCommandList {
        let b: [CodeSlashCommand] = [
            .init(name: "compact", hint: "<optional custom summarization instructions>", description: "Free up context by summarizing the conversation so far", source: .builtin),
            .init(name: "clear", aliases: ["reset", "new"], hint: "[name]", description: "Start a new session with empty context; previous session stays available in /resume", source: .builtin),
            .init(name: "model", hint: "<model>", description: "Set the AI model for Claude Code", source: .builtin),
            .init(name: "effort", hint: "<low|medium|high|xhigh|max|auto>", description: "Set effort level for model usage", source: .builtin),
            .init(name: "context", description: "Show current context usage", source: .builtin),
            .init(name: "mcp", hint: "[reconnect|enable|disable [<server>|all]]", description: "Manage MCP servers", source: .builtin),
            .init(name: "config", aliases: ["settings"], hint: "key=value", description: "Set a setting by key", source: .builtin),
            .init(name: "rename", aliases: ["name"], hint: "[name]", description: "Rename the current conversation", source: .builtin),
            .init(name: "code-review", aliases: ["review"], hint: "[low|medium|high|xhigh|max] [--fix] [<pr#>|<branch>|<path>]", description: "Review the current diff, or a PR number/branch/path target", source: .builtin),
            .init(name: "obsidian-world", description: "Load your identity, values, priorities, and current state in one shot", source: .user),
            .init(name: "loom-study", description: "Run a full Loom client study on any Saudi business from its website", source: .user),
            .init(name: "vercel:deploy", description: "Deploy the current project to Vercel", source: .plugin),
            .init(name: "resume", hint: "[session]", description: "Resume a conversation by ID or name, or open the session picker", source: .terminal),
            .init(name: "rewind", aliases: ["checkpoint", "undo"], description: "Rewind the conversation and/or code to a previous point", source: .terminal),
            .init(name: "exit", aliases: ["quit"], description: "Exit the CLI", source: .terminal),
            .init(name: "background", aliases: ["bg"], hint: "[prompt]", description: "Detach the current session to run as a background agent", source: .terminal),
        ]
        let efforts = ["low", "medium", "high", "xhigh", "max"]
        let models: [CodeModelOption] = [
            .init(value: "default", displayName: "Default (recommended)", description: "Opus 5.5 · Best for everyday, complex tasks", efforts: efforts),
            .init(value: "opus", displayName: "Opus 5.5", description: "For complex work and everyday tasks", efforts: efforts),
            .init(value: "fable", displayName: "Fable 5.2", description: "For your toughest challenges", efforts: efforts),
            .init(value: "sonnet", displayName: "Sonnet 5.5", description: "Most efficient for simpler tasks", efforts: efforts),
            .init(value: "haiku", displayName: "Haiku 5.5", description: "Fastest for quick answers", efforts: efforts),
        ]
        return CodeCommandList(commands: b, models: models, fromSession: true, at: now)
    }

    @MainActor static var lastPrompt = "Start the C3 terminal view."
    @MainActor static var lastFolder = "/Users/hatim"

    @MainActor static func facts(_ id: String, now: Date) -> CodeSessionFacts {
        switch id {
        case "arabic", "photos", "reconnect":
            CodeSessionFacts(folder: "~/Ferry", branch: "main", started: now.addingTimeInterval(-180))
        case "s-tests":
            CodeSessionFacts(model: "claude-opus-5-5", effort: "high", permissionMode: "bypassPermissions",
                             folder: "/Users/hatim/Developer/Satr", branch: "sync-p2p", started: now.addingTimeInterval(-11 * 60), backgroundID: "a41f9c")
        case "s-sync":
            CodeSessionFacts(model: "claude-opus-5-5[1m]", effort: "high", permissionMode: "bypassPermissions",
                             folder: "/Users/hatim/Developer/Satr", branch: "sync-p2p", started: now.addingTimeInterval(-26 * 60), backgroundID: "5d02e1")
        case "s-sketch":
            CodeSessionFacts(model: "claude-opus-5-5", effort: "medium", permissionMode: "bypassPermissions",
                             folder: "/Users/hatim/Desktop/ferry", branch: "code-mode", started: now.addingTimeInterval(-52 * 60))
        case "s-hero":
            CodeSessionFacts(model: "claude-sonnet-5-5", permissionMode: "plan", folder: "/Users/hatim/Desktop/Loom/loom-site", branch: "main",
                             started: now.addingTimeInterval(-24 * 60))
        default:
            CodeSessionFacts(model: "claude-haiku-4-5-20251001", permissionMode: "bypassPermissions", folder: lastFolder,
                             started: now.addingTimeInterval(-5), backgroundID: "b7f3c2")
        }
    }

    @MainActor static func conversation(_ id: String, now: Date) -> [CodeEntry] {
        func at(_ minutesAgo: Double) -> Date { now.addingTimeInterval(-minutesAgo * 60) }
        switch id {
        case "arabic", "photos", "reconnect":
            let prompt = id == "arabic" ? "Check the title on a small iPhone." : id == "photos" ? "Let me attach photos to a reply." : "Keep my draft when the hotspot drops."
            let reply = id == "arabic" ? "The title now starts on the right. I’m checking the longest Arabic session name at the largest text size." : id == "photos" ? "I can add a photo picker. Which limit would you like?" : "Your draft survives a reconnect. I tested the connection dropping while typing."
            return [CodeEntry(id: "user", kind: .prompt, text: prompt, time: at(3)),
                    CodeEntry(id: "reply", kind: .reply, text: reply, time: at(1))]
        case "s-tests":
            var list: [CodeEntry] = []
            // An earlier exchange, so paging has something to load.
            for i in 0..<6 {
                let t = at(Double(240 - i * 6))
                list.append(CodeEntry(id: "old-p\(i)", kind: .prompt, text: ["Run the sync tests on the loopback link.", "Why did the second run take longer?",
                    "Note that in the PR description.", "Try it once more with logging on.", "Good. Summarise what you found.", "Leave the hotspot path for now."][i], time: t))
                list.append(CodeEntry(id: "old-r\(i)", kind: .reply, text: ["All 41 pass on loopback in 38 s.", "The helper rebuilt its index first; the tests themselves took the same time.",
                    "Added under *Testing*.", "Same result, 39 s; the log is in `logs/loopback.log`.", "Loopback is stable; the stall only shows with two phones on the hotspot.",
                    "Leaving it. Ask when you want it looked at."][i], time: t.addingTimeInterval(40)))
            }
            list += [
                CodeEntry(id: "t-p1", kind: .prompt, text: "When both phones are on my hotspot, sync stalls. Find why and fix it.", time: at(11)),
                CodeEntry(id: "t-r1", kind: .reply, text: "Reading the link code and the last connection log first.", time: at(10.8)),
                CodeEntry(id: "t-read", kind: .tool, text: "Read 4 files · PeerLink.swift, Route.swift…", tool: "Read",
                          detail: "Sources/LinenSync/PeerLink.swift\nSources/LinenSync/Route.swift\nSources/LinenSync/Hotspot.swift\nlogs/sync-2026-11-10.log",
                          result: "4 files, 812 lines", time: at(10.6)),
                CodeEntry(id: "t-test1", kind: .tool, text: "Ran make test-sync", tool: "Bash", detail: "make test-sync",
                          result: "Test Suite 'SyncTests' started\nPeerLinkTests.testRetryBeforeHotspot: XCTAssertEqual failed: (\"hotspot\") is not equal to (\"peer\")\nRouteTests.testPeerWinsWhenClose: XCTAssertEqual failed: (\"hotspot\") is not equal to (\"peer\")\nExecuted 41 tests, with 2 failures (0 unexpected) in 38.2 s",
                          isError: true, time: at(9.9)),
                CodeEntry(id: "t-r2", kind: .reply, text: """
                The peer link gives up after **one** try, so the hotspot route always wins the race.

                ## What I'll change
                1. `PeerLink.connect()` retries three times, 400 ms apart, before it reports a failure.
                2. `Route.pick()` waits for the peer attempt instead of taking the first answer.
                3. One log line names the route that won, so the next stall is easy to read.

                ## Why not a longer timeout
                A longer timeout slows every sync on a bad link. Retrying keeps the fast case fast.

                ```swift
                for attempt in 1...3 {
                    if try await link.open(timeout: .milliseconds(900)) { return .peer }
                    try await Task.sleep(for: .milliseconds(400))
                }
                ```
                """, time: at(9.2)),
                CodeEntry(id: "t-edit1", kind: .tool, text: "Edited PeerLink.swift · +3 −2", tool: "Edit", detail: "Sources/LinenSync/PeerLink.swift",
                          result: "The file Sources/LinenSync/PeerLink.swift has been updated.", time: at(8.4)),
                CodeEntry(id: "t-edit2", kind: .tool, text: "Edited Route.swift · +5 −1", tool: "Edit", detail: "Sources/LinenSync/Route.swift",
                          result: "The file Sources/LinenSync/Route.swift has been updated.", time: at(7.9)),
                CodeEntry(id: "t-note", kind: .note, text: "Claude Code compacted the conversation to make room.", time: at(6)),
                CodeEntry(id: "t-task", kind: .tool, text: "Ran a subagent: check the retry timing", tool: "Task",
                          detail: "Check that three tries at 900 ms with 400 ms between stay under the 4 s sync budget.",
                          result: "Worst case 3.5 s, under the 4 s budget.", time: at(5)),
                CodeEntry(id: "t-task-1", kind: .tool, text: "Read Route.swift", tool: "Read", detail: "Sources/LinenSync/Route.swift", parent: "t-task", time: at(4.9)),
                CodeEntry(id: "t-task-2", kind: .tool, text: "Ran swift test --filter RouteTests", tool: "Bash", parent: "t-task", time: at(4.6)),
                CodeEntry(id: "t-task-3", kind: .reply, text: "Worst case 3 × 900 ms + 2 × 400 ms = 3.5 s, under the 4 s budget.", parent: "t-task", time: at(4.2)),
                CodeEntry(id: "t-r3", kind: .reply, text: "Timing holds. Running the sync tests again.", time: at(4)),
                CodeEntry(id: "t-test2", kind: .tool, text: "Running make test-sync", tool: "Bash", detail: "make test-sync", time: at(3.8)),
            ]
            return list
        case "s-sync":
            return [
                CodeEntry(id: "y-p1", kind: .prompt, text: "Make Linen sync work over the hotspot. Ask me which link to try first.", time: at(26)),
                CodeEntry(id: "y-read", kind: .tool, text: "Read 3 files · Transport.swift, Hotspot.swift…", tool: "Read", result: "3 files", time: at(25)),
                CodeEntry(id: "y-r1", kind: .reply, text: "Two links can carry it: peer-to-peer Wi-Fi and the hotspot itself. Asking which comes first.", time: at(4.2)),
                CodeEntry(id: "y-ask", kind: .tool, text: "Asked you: which link should sync try first?", tool: "AskUserQuestion", time: at(4)),
            ]
        case "s-sketch":
            return [
                CodeEntry(id: "k-p1", kind: .prompt, text: "Start the sketches and use the product build method.", time: at(52)),
                CodeEntry(id: "k-r1", kind: .reply, text: "Reading the method and the existing sketch, then drafting the Code section figure by figure.", time: at(51)),
                CodeEntry(id: "k-read", kind: .tool, text: "Read code-screens.src.html", tool: "Read", result: "1,623 lines", time: at(50)),
                CodeEntry(id: "k-edit", kind: .tool, text: "Edited code-screens.src.html · +88 −12", tool: "Edit", result: "Updated.", time: at(3)),
                CodeEntry(id: "k-block", kind: .note, text: "Countdown ran out, denied: rm -rf \"$OUT\"/*", time: at(2)),
            ]
        case "s-hero":
            return [
                CodeEntry(id: "h-p1", kind: .prompt, text: "Tighten the hero copy and rebuild.", time: at(24)),
                CodeEntry(id: "h-edit", kind: .tool, text: "Edited Hero.tsx · +8 −14", tool: "Edit", result: "Updated.", time: at(20)),
                CodeEntry(id: "h-r1", kind: .reply, text: "Here is the plan for the headline; approve it and I'll rebuild.", time: at(1)),
            ]
        case "s-read":
            return readingFixture(at)
        case "s-arabic":
            return arabicFixture(at)
        case "s-new":
            return [CodeEntry(id: "n-p1", kind: .prompt, text: lastPrompt, time: at(0.05))]
        default:
            return []
        }
    }

    /// Lane threads (T2): what a working session really reads like: a status table with bold and code in its cells, a
    /// table too wide for the phone, nested lists, a quote, a code block with long lines, long commands and their
    /// output, a prompt that came with a photo.
    @MainActor static func readingFixture(_ at: (Double) -> Date) -> [CodeEntry] {
        [
            CodeEntry(id: "r-p1", kind: .prompt, text: "Check the photo path end to end and tell me where it stands, as a table.", time: at(14)),
            CodeEntry(id: "r-r1", kind: .reply, text: "Reading the reply path first, then running the spike against a real Haiku session.", time: at(13.8)),
            CodeEntry(id: "r-read", kind: .tool, text: "Read 3 files · CodeRunner.swift, CodePhotos.swift…", tool: "Read",
                      detail: "FerryHost/Code/CodeRunner.swift\nFerryHost/Code/CodePhotos.swift\nFerryKit/Sources/FerryKit/Wire/CodeSession.swift",
                      result: "3 files, 1,412 lines", time: at(13.5)),
            CodeEntry(id: "r-bash1", kind: .tool,
                      text: "Ran CLAUDE_CONFIG_DIR=~/.claude-humain claude --bg --model haiku --setting-sources local --permission-mode default --name ferry-photo-spike \"Reply with the single word ready.\"",
                      tool: "Bash",
                      detail: "CLAUDE_CONFIG_DIR=~/.claude-humain claude --bg --model haiku --setting-sources local --permission-mode default --name ferry-photo-spike \"Reply with the single word ready. Use no tools in this session.\"",
                      result: "backgrounded · 676beb8d · ferry-photo-spike\n  claude agents             list sessions\n  claude attach 676beb8d    open in this terminal\n  claude logs 676beb8d      show recent output\n  claude stop 676beb8d      stop this session",
                      time: at(12)),
            CodeEntry(id: "r-test", kind: .tool, text: "Ran python3 -I spikes/code-photo/host_photo.py", tool: "Bash",
                      detail: "python3 -I spikes/code-photo/host_photo.py",
                      result: (1...40).map { i in String(format: "%7.2fs  CHECK step %02d: PASS", Double(i) * 0.8, i) }.joined(separator: "\n") + "\n  33.55s  RESULT PASS 17/17",
                      time: at(9)),
            CodeEntry(id: "r-r2", kind: .reply, text: """
            The photo reaches Claude. Claude Code attaches a pasted image path, so Ferry needs **no new interface**: only the paste order matters.

            **Where it stands**

            | Step | State | Evidence |
            |---|---|---|
            | Phone makes the photo | Done | `CodePhotoMaker`, 1568 px, under 180 KB |
            | Mac keeps it | Done | `~/Library/Application Support/Ferry Host/photos`, 700 |
            | Paste into the session | Done | `[Image #1]` drawn before the words |
            | Claude sees it | **Proven** | named "PLUM HERON 731" with no tools |
            | On the iPhone | Waiting | needs Hatim's hand for the camera |

            ### What changed in the reply path
            1. Each photo is its own paste of its path; the words follow in a second paste.
               - A path pasted *with* words stays text.
               - Ctrl+U drops a pasted photo, so a resend pastes it again.
            2. The delivery check reads a prompt that is a list: words and image blocks.
            3. A reply that fails before any paste removes its photos at once.

            > Claude Code copies the picture's bytes into the transcript, so Ferry's copy only has to live while the reply goes out.

            Timings from the spike, per variant:

            | Variant | Pasted | Image blocks | Claude's answer | Seconds to delivered | Verdict |
            |:--|:--|--:|:--|--:|:--|
            | alone | path, then words | 1 | AMBER KITE 418 | 2.6 | attaches |
            | together | words and path in one paste | 0 | could not open the file | 2.4 | does not attach |
            | clear | path, Ctrl+U, words | 0 | NO PICTURE | 2.5 | dropped |
            | two | two paths, then words | 2 | OLIVE CRANE 55, RUBY STAG 310 | 2.9 | attaches |

            The delivery check now strips the placeholders before it compares:

            ```swift
            static func words(_ s: String, paths: [String] = []) -> String {
                var t = s.replacing(imageMark, with: " ")
                for p in paths { t = t.replacingOccurrences(of: p, with: " ") }
                return squash(t)
            }
            ```

            Next: the simulator run against the real Ferry Host, then `make device` once Eight is reachable.
            """, time: at(8)),
            CodeEntry(id: "r-p2", kind: .prompt, text: "This is what the composer looks like on my phone. Is the send button too close to the photo strip?", time: at(5), images: 1),
            CodeEntry(id: "r-r3", kind: .reply, text: "No: the strip sits above the field with 10 points between, and Send stays at the field's trailing end, as in Messages.", time: at(4.5)),
            CodeEntry(id: "r-note", kind: .note, text: "Interrupted", time: at(4)),
            CodeEntry(id: "r-edit", kind: .tool, text: "Edited Ferry/Modes/Code/CodeSessionView.swift · +42 −7", tool: "Edit",
                      detail: "Ferry/Modes/Code/CodeSessionView.swift", result: "The file Ferry/Modes/Code/CodeSessionView.swift has been updated.", time: at(3)),
        ]
    }

    /// Lane threads (T2): Arabic prose reads right to left; commands, paths and code keep left to right inside it.
    @MainActor static func arabicFixture(_ at: (Double) -> Date) -> [CodeEntry] {
        [
            CodeEntry(id: "a-p1", kind: .prompt, text: "راجع نصوص الواجهة العربية في سطر، وأعطني جدولاً بما يحتاج تعديلاً.", time: at(12)),
            CodeEntry(id: "a-grep", kind: .tool, text: "Ran rg -n \"String(localized:\" Sources/Satr --glob '*.swift'", tool: "Bash",
                      detail: "rg -n \"String(localized:\" Sources/Satr --glob '*.swift'", result: "Sources/Satr/Reader.swift:41: String(localized: \"Open in Linen\")\nSources/Satr/Board.swift:88: String(localized: \"\\(n) boxes\")", time: at(11)),
            CodeEntry(id: "a-r1", kind: .reply, text: """
            وجدت **ثلاث** مشكلات في النصوص العربية. أغلبها في الجمل المركّبة داخل الشيفرة.

            ## ما يحتاج تعديلاً

            | الملف | المشكلة | الاقتراح |
            |---|---|---|
            | `Reader.swift` | عبارة "Open in Linen" بلا ترجمة | افتح في سطر |
            | `Board.swift` | العدد يُلصق قبل الكلمة | استخدم صيغة الجمع في الكتالوج |
            | `Share.swift` | التاريخ بصيغة إنجليزية | `Date.FormatStyle` مع اللغة |

            ### الخطوات
            1. أضيف المفاتيح الناقصة إلى `Localizable.xcstrings`.
            2. أشغّل `make test` للتأكد من أن لا شيء انكسر.

            > ملاحظة: الأسماء مثل Claude Code وLinen تبقى كما هي.

            ```bash
            python3 -I scripts/merge_ar.py && make test
            ```
            """, time: at(10)),
            CodeEntry(id: "a-p2", kind: .prompt, text: "Good. Apply the first two and leave Share.swift for later.", time: at(6)),
            CodeEntry(id: "a-edit", kind: .tool, text: "Edited Sources/Satr/Board.swift · +2 −1", tool: "Edit", result: "Updated.", time: at(5)),
            CodeEntry(id: "a-r2", kind: .reply, text: "Done. `Board.swift` now uses the catalog's plural; the Arabic reads **٣ مربعات** and **١١ مربعاً**.", time: at(4)),
            // Two photos sent with no words (review F13 and F14): the dual in Arabic, and the app's own direction.
            CodeEntry(id: "a-p3", kind: .prompt, text: "", time: at(3), images: 2),
        ]
    }

    static func folders(_ account: String, now: Date) -> [CodeFolder] {
        func at(_ hoursAgo: Double) -> Date { now.addingTimeInterval(-hoursAgo * 3600) }
        if account.hasSuffix("humain") {
            return [
                CodeFolder(path: "/Users/hatim/Desktop/Humain/Projects/client-portal", account: account, lastUsed: at(1), trusted: true),
                CodeFolder(path: "/Users/hatim/Desktop/Humain/Projects/DeployNow", account: account, lastUsed: at(30), trusted: true),
                CodeFolder(path: "/Users/hatim/Desktop/Humain/Projects/Riyadh Expo", account: account, lastUsed: at(80), trusted: true),
            ]
        }
        // Personal trusts nothing on disk (spike S8), and Home is trusted one session at a time, so nothing starts there.
        return [
            CodeFolder(path: "/Users/hatim", account: account, lastUsed: at(0.5), trusted: false),
            CodeFolder(path: "/Users/hatim/Desktop/ferry", account: account, lastUsed: at(2), trusted: false),
            CodeFolder(path: "/Users/hatim/Developer/Satr", account: account, lastUsed: at(3), trusted: false),
            CodeFolder(path: "/Users/hatim/Desktop/sim", account: account, lastUsed: at(52), trusted: false),
        ]
    }

    static func history(_ account: String, now: Date) -> [CodePastSession] {
        func ref(_ id: String) -> CodeSessionRef { CodeSessionRef(account: account, sessionID: id) }
        func at(_ hoursAgo: Double) -> Date { now.addingTimeInterval(-hoursAgo * 3600) }
        if account.hasSuffix("humain") {
            return [
                CodePastSession(session: ref("s-intake"), title: "Intake form review", folder: "/Users/hatim/Desktop/Humain/Projects/client-portal",
                                lastPrompt: "Check the intake form on empty and day-first dates", lastActive: at(0.1), running: true),
                CodePastSession(session: ref("p-runner"), title: "Runner fleet notes", folder: "/Users/hatim/Desktop/Humain/Projects/DeployNow",
                                lastPrompt: "write up why the runners were idle overnight", lastActive: at(26), running: false),
                CodePastSession(session: ref("p-expo"), title: "Expo opener v4", folder: "/Users/hatim/Desktop/Humain/Projects/Riyadh Expo",
                                lastPrompt: "make the map card gates readable at 390", lastActive: at(80), running: false),
                CodePastSession(session: ref("p-yer"), title: "Year-end work list", folder: "/Users/hatim/Desktop/Humain",
                                lastPrompt: "check git history for every project since September", lastActive: at(200), running: false),
            ]
        }
        let sod = Calendar.current.startOfDay(for: now)
        return [
            CodePastSession(session: ref("s-sync"), title: "Linen sync on hotspot", folder: "/Users/hatim/Developer/Satr",
                            lastPrompt: "When both phones are on my hotspot, sync stalls…", lastActive: at(0.05), running: true),
            CodePastSession(session: ref("p-sketch"), title: "Code section sketches", folder: "/Users/hatim/Desktop/ferry",
                            lastPrompt: "start the sketches and use the product build method", lastActive: sod.addingTimeInterval(2.5 * 3600 + 60), running: false),
            CodePastSession(session: ref("p-disk"), title: "Mac storage advice", folder: "/Users/hatim",
                            lastPrompt: "I was thinking to buy a hard disk for the photos", lastActive: sod.addingTimeInterval(2.3 * 3600), running: false),
            CodePastSession(session: ref("p-expo"), title: "Expo opener v4", folder: "/Users/hatim/Desktop/Humain/Projects/Riyadh Expo",
                            lastPrompt: "make the map card gates readable", lastActive: at(76), running: false),
            CodePastSession(session: ref("p-sim"), title: "sim follow-up messages", folder: "/Users/hatim/Desktop/sim",
                            lastPrompt: "send the reminder after 24 hours", lastActive: at(54), running: false),
            CodePastSession(session: ref("p-cv"), title: "CV update", folder: "/Users/hatim/Documents/CV",
                            lastPrompt: "tighten the summary to three lines", lastActive: at(300), running: false),
        ]
    }
}
#endif
