import SwiftUI
import FerryKit

/// New session and Resume (CODE-NEW-1, 2, 5, 6; figures 10 to 12): the account first, as a switch with its launch
/// under it; the folder, which brings back the account that last ran there; the prompt; how careful; Start names
/// the account. Resume lists the account's past sessions, newest first.
struct CodeNewSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.palette) private var palette

    @State private var tab: CodeModel.NewTab = .new
    @State private var account = ""
    /// Why the switch shows this account ("HUMAIN ran here last").
    @State private var reason: String?
    @State private var folder: String?
    /// The person picked the folder; until then it follows the account.
    @State private var folderPicked = false
    @State private var prompt = ""
    @State private var name = ""
    @State private var modelAlias: String?
    @State private var care: CodeCare = .skip
    /// Each account's folders, as that account's own history has them.
    @State private var folders: [String: [CodeFolder]] = [:]
    @State private var foldersLoaded = false
    @State private var foldersFailure: String?
    @State private var choosingFolder = false
    @State private var folderQuery = ""
    @State private var starting = false
    @State private var failure: String?
    /// The Mac refused a start in a folder the account has not trusted: the trust card shows its sentence.
    @State private var trust: (folder: String, message: String)?
    // Resume
    @State private var query = ""
    @State private var history: [CodePastSession]?
    @State private var historyFailure: String?
    @State private var resuming: String?
    @FocusState private var focus: Field?
    private enum Field { case prompt, name }

    private var code: CodeModel { model.code }
    private var grant: Permissions {
        #if DEBUG
        if CodeFixture.active { return CodeFixture.grant }
        #endif
        return model.connection?.permissions ?? []
    }
    private var accounts: [CodeAccount] { code.snapshot?.status.accounts.filter(\.canStart) ?? [] }
    private var accountName: String { code.accountName(account) }

    var body: some View {
        // Apple's navigation inside the sheet: Cancel and the New/Resume switch in the bar, the folder picker pushed
        // with the system back button and searched with the system search field (lane threads T3).
        NavigationStack {
            Group {
                if let trust {
                    CodeTrustCard(accountName: accountName, folder: trust.folder, message: trust.message) { self.trust = nil }
                } else {
                    main
                }
            }
            .background(palette.raised)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                if trust == nil {
                    ToolbarItem(placement: .cancellationAction) { Button("Cancel") { code.newOpen = false } }
                    ToolbarItem(placement: .principal) {
                        Picker("Start", selection: $tab) {
                            Text("New").tag(CodeModel.NewTab.new)
                            Text("Resume").tag(CodeModel.NewTab.resume)
                        }
                        .pickerStyle(.segmented)
                        .labelsHidden()
                        .frame(width: 200)
                    }
                }
            }
            .navigationDestination(isPresented: $choosingFolder) {
                folderPicker
                    .background(palette.raised)
                    .navigationTitle("Folder")
                    .navigationBarTitleDisplayMode(.inline)
                    .searchable(text: $folderQuery, placement: .navigationBarDrawer(displayMode: .always), prompt: Text("Search folders, or type a path"))
                    .onDisappear { folderQuery = "" }
            }
        }
        .task { setUp() }
    }

    // MARK: The sheet

    private var main: some View {
        VStack(spacing: 0) {
            if !grant.contains(.codeSteer) {
                explain(title: "Starting needs Steer",
                        text: "Starting or resuming a session puts your own words into Claude Code on the Mac, so it needs Steer for this phone. Turn it on at the Mac, in Ferry Host's settings under Claude Code.")
            } else if accounts.isEmpty {
                explain(title: "No account can start here",
                        text: "Add an account in Ferry Host's settings on the Mac, under Claude Code. Sessions of the others can still be read and answered.")
            } else if tab == .new {
                newForm
            } else {
                // The system search field, attached here so only the Resume side has it and switching sides keeps
                // the sheet's own views as they are (review F15).
                resumeList
                    .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: Text("Search past sessions"))
            }
        }
    }

    private func explain(title: LocalizedStringKey, text: LocalizedStringKey) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Icon(name: "lock", size: 22).foregroundStyle(palette.head).padding(.top, 28)
            Text(title).font(Tok.serif(25)).foregroundStyle(palette.head)
            Text(text).font(Tok.sans(14)).foregroundStyle(palette.text).fixedSize(horizontal: false, vertical: true)
            Spacer()
            Button("Done") { code.newOpen = false }.buttonStyle(LoomButtonStyle(kind: .line, height: 54)).padding(.bottom, 8)
        }
        .padding(.horizontal, 20)
    }

    /// Personal and HUMAIN, each with its config folder; the person's change is remembered for the folder.
    private var accountSwitch: some View {
        CodeSegments(items: accounts.map { CodeSegments<String>.Item(value: $0.id, title: MacWords.account($0.name), detail: $0.id) },
                     selection: Binding(get: { account }, set: { pick(account: $0) }),
                     height: 54, strong: true)
    }

    // MARK: New (CODE-NEW-1, 2, 5)

    private var newForm: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    accountSwitch.padding(.top, 16)
                    Text(verbatim: launchLine)
                        .font(.system(size: 11.5, design: .monospaced)).foregroundStyle(palette.text)
                        .multilineTextAlignment(.center).lineLimit(2)
                        .frame(maxWidth: .infinity).padding(.top, 7)
                        .environment(\.layoutDirection, .leftToRight)
                        .accessibilityLabel(Text("Starts as \(launchLine)"))
                    if let reason { why(icon: "checkmark", Text(verbatim: reason)).padding(.top, 7) }
                    folderField.padding(.top, 4)
                    if untrusted {
                        CodeNotice(icon: "lock", text: Text("\(accountName) has not trusted this folder yet, so Claude Code would not start there. Trust it once at the Mac, or pick a folder it trusts."))
                            .padding(.top, 10)
                    }
                    promptBox.padding(.top, 14)
                    Eyebrow(text: "How careful").padding(.top, 18)
                    Picker("How careful", selection: $care.animation(Tok.feedback)) {
                        ForEach(CodeCare.allCases, id: \.self) { c in Text(verbatim: c.word).tag(c) }
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                    .padding(.top, 6)
                    why(icon: care == .skip ? "bolt" : "info.circle", careLine).padding(.top, 7)
                    modelField.padding(.top, 6)
                    nameField
                }
                .padding(.horizontal, 20).padding(.bottom, 16)
            }
            .scrollDismissesKeyboard(.interactively)
            VStack(spacing: 9) {
                if let failure { CodeFailLine(text: failure) }
                Button { start() } label: {
                    HStack(spacing: 8) {
                        if starting { WeaveIndicator(color: palette.onAccent, lineWidth: 1.4).frame(width: 22) }
                        Text("Start in \(accountName)")
                    }
                }
                .buttonStyle(LoomButtonStyle(kind: .fill, height: 54))
                // While starting it stays ink with the mark drawing; `start()` ignores a second tap.
                .disabled(!canStart && !starting)
                Text("Runs on the Mac in the background, with Chrome. It shows in agent view there too.")
                    .font(Tok.sans(12)).foregroundStyle(palette.text).multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, 20).padding(.top, 12).padding(.bottom, 8)
            .background(palette.raised)
            .overlay(alignment: .top) { Rectangle().fill(palette.line).frame(height: 1) }
        }
    }

    /// The account's launch as it will run, updated by the choices below (CODE-NEW-1).
    private var launchLine: String {
        "claude \(care.flag) --chrome" + (modelAlias.map { " --model \($0)" } ?? "")
    }

    private var careLine: Text {
        switch care {
        case .skip: Text("Runs commands without asking, as your \(accountName) launch does.")
        case .auto: Text("Claude Code's classifier decides what runs; some steps still ask.")
        case .askFirst: Text("Asks before it runs a command or edits a file.")
        case .planFirst: Text("Plans first; nothing changes until you approve the plan.")
        }
    }

    private func why(icon: String, _ text: Text) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Icon(name: icon, size: 14).foregroundStyle(palette.quiet)
            text.font(Tok.sans(12.5)).foregroundStyle(palette.text).fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
    }

    private var folderField: some View {
        Button {
            focus = nil
            choosingFolder = true
        } label: {
            HStack(spacing: 10) {
                Text("Folder").font(Tok.sans(14)).foregroundStyle(palette.text)
                Spacer()
                if let folder {
                    VStack(alignment: .trailing, spacing: 1) {
                        Text(verbatim: CodeWords.folderName(folder)).font(Tok.sans(14.5, medium: true)).foregroundStyle(palette.head)
                        Text(verbatim: CodeWords.isHome(folder) ? "~" : CodeWords.parentPath(folder))
                            .font(.system(size: 11.5, design: .monospaced)).foregroundStyle(palette.quiet).lineLimit(1)
                    }
                } else {
                    Text(foldersLoaded ? "Choose" : "Reading folders").font(Tok.sans(14.5, medium: true)).foregroundStyle(palette.head)
                }
                Icon(name: "chevron.forward", size: 15).foregroundStyle(palette.quiet)
            }
            .frame(minHeight: 54)
            .overlay(alignment: .bottom) { Rectangle().fill(palette.line).frame(height: 1) }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private var promptBox: some View {
        ZStack(alignment: .bottomTrailing) {
            TextField("What should Claude do?", text: $prompt, axis: .vertical)
                .font(Tok.sans(15)).foregroundStyle(palette.head)
                .lineLimit(4...10)
                .focused($focus, equals: .prompt)
                .padding(.horizontal, 12).padding(.vertical, 12)
        }
        .frame(minHeight: 104, alignment: .top)
        .background(RoundedRectangle(cornerRadius: Tok.corner).fill(palette.isNight ? Tok.ink2 : Tok.paper))
        .overlay(RoundedRectangle(cornerRadius: Tok.corner).stroke(palette.line, lineWidth: 1))
    }

    private static let models: [(alias: String, name: String)] = [("opus", "Opus"), ("sonnet", "Sonnet"), ("haiku", "Haiku"), ("fable", "Fable")]

    private var modelField: some View {
        Menu {
            Picker("Model", selection: $modelAlias) {
                Text("The account's default").tag(String?.none)
                ForEach(Self.models, id: \.alias) { m in Text(verbatim: m.name).tag(Optional(m.alias)) }
            }
        } label: {
            HStack(spacing: 10) {
                Text("Model").font(Tok.sans(14)).foregroundStyle(palette.text)
                Spacer()
                Text(verbatim: Self.models.first { $0.alias == modelAlias }?.name ?? String(localized: "Account default"))
                    .font(Tok.sans(14.5, medium: true)).foregroundStyle(palette.head)
                Icon(name: "chevron.up.chevron.down", size: 14).foregroundStyle(palette.quiet)
            }
            .frame(minHeight: 50)
            .overlay(alignment: .bottom) { Rectangle().fill(palette.line).frame(height: 1) }
            .contentShape(Rectangle())
        }
    }

    private var nameField: some View {
        HStack(spacing: 10) {
            Text("Name").font(Tok.sans(14)).foregroundStyle(palette.text)
            TextField("Optional", text: $name)
                .font(Tok.sans(14.5, medium: true)).foregroundStyle(palette.head)
                .multilineTextAlignment(.trailing)
                .focused($focus, equals: .name)
                .submitLabel(.done)
        }
        .frame(minHeight: 50)
        .overlay(alignment: .bottom) { Rectangle().fill(palette.line).frame(height: 1) }
    }

    private var canStart: Bool {
        !starting && folder != nil && !account.isEmpty && !prompt.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private func start() {
        guard let folder, canStart else { return }
        focus = nil
        starting = true
        failure = nil
        remember(folder: folder, account: account)
        UserDefaults.standard.set(account, forKey: "codeLastAccount")
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let request = CodeNewSession(account: account, folder: folder, prompt: prompt.trimmingCharacters(in: .whitespacesAndNewlines),
                                     name: trimmedName.isEmpty ? nil : trimmedName, model: modelAlias, care: care)
        let asked = care
        Task {
            do {
                // `claude --bg`, then the Mac finds its session id: allow it time.
                let v = try await code.run(.codeNew(request), timeout: 45)
                starting = false
                guard case .codeStarted(let s) = v else { return }
                code.started(s, hint: .init(title: request.name ?? request.prompt, folder: request.folder, place: "Background", background: true),
                             asked: asked)
            } catch {
                starting = false
                let m = CodeModel.message(error)
                if Self.isTrust(error) { trust = (request.folder, m) } else { failure = m }
            }
        }
    }

    /// The Mac's "not trusted" refusal (`Workspace not trusted`, CODE-ASK-7): kind `permissionMissing`, as lane
    /// c2-mac sends it; the sentence is the fallback.
    static func isTrust(_ error: Error) -> Bool {
        guard let f = error as? CommandFailure else { return false }
        return f.kind == .permissionMissing || f.message.range(of: "not trusted", options: .caseInsensitive) != nil
    }

    // MARK: Accounts and folders (CODE-NEW-5)

    private func setUp() {
        tab = code.newTab
        let last = UserDefaults.standard.string(forKey: "codeLastAccount")
        if account.isEmpty { account = accounts.first { $0.id == last }?.id ?? accounts.first?.id ?? "" }
        #if DEBUG
        if CodeFixture.active { fixtureSeed() }
        #endif
        loadFolders()
    }

    private func loadFolders() {
        let ids = accounts.map(\.id)
        guard !ids.isEmpty else { return }
        Task {
            var got: [String: [CodeFolder]] = [:]
            var problem: String?
            for id in ids {
                do {
                    if case .codeFolders(let list) = try await code.run(.codeFolders(account: id)) { got[id] = list }
                } catch {
                    problem = CodeModel.message(error)
                }
            }
            folders = got
            foldersFailure = got.isEmpty ? problem : nil
            foldersLoaded = true
            if !folderPicked { folder = defaultFolder(for: account) }
        }
    }

    /// The Mac's home folder, from any path it has sent.
    private var home: String {
        let paths = folders.values.flatMap { $0.map(\.path) } + code.sessions.map(\.folder)
        return paths.lazy.compactMap(CodeWords.home(of:)).first ?? "~"
    }

    /// The folder this account used last, never Home: Claude Code trusts the home folder one session at a time, so
    /// a session started from the phone can never run there (lane c2-mac). Nil when the account has no other folder.
    private func defaultFolder(for id: String) -> String? {
        (folders[id] ?? []).filter { !CodeWords.isHome($0.path) }.max { $0.lastUsed < $1.lastUsed }?.path
    }

    static let homeReason = String(localized: "Claude Code trusts the home folder one session at a time; pick a project folder.")

    private func trustsNothing(_ id: String) -> Bool {
        !(folders[id] ?? []).contains { $0.trusted == true }
    }

    /// The chosen folder is one this account has not trusted, said before Start (CODE-NEW-5).
    private var untrusted: Bool {
        guard let folder, foldersLoaded, !CodeWords.isHome(folder) else { return false }
        if let f = folders[account]?.first(where: { $0.path == folder }) { return f.trusted == false }
        return trustsNothing(account)
    }

    private func pick(account id: String) {
        guard id != account else { return }
        account = id
        reason = nil
        if folderPicked, let folder { remember(folder: folder, account: id) } else { folder = defaultFolder(for: id) }
    }

    private func pick(folder path: String, ranBy: String?) {
        folder = path
        folderPicked = true
        choosingFolder = false
        folderQuery = ""
        let names = Set(accounts.map(\.id))
        if let chosen = remembered[path], names.contains(chosen) {
            account = chosen
            reason = String(localized: "You chose \(code.accountName(chosen)) for this folder before.")
        } else if let ran = ranBy, names.contains(ran) {
            account = ran
            reason = String(localized: "\(code.accountName(ran)) ran here last. Change it any time.")
        } else {
            reason = nil
        }
    }

    private var remembered: [String: String] {
        UserDefaults.standard.dictionary(forKey: "codeFolderAccounts") as? [String: String] ?? [:]
    }

    private func remember(folder: String, account: String) {
        var map = remembered
        map[folder] = account
        UserDefaults.standard.set(map, forKey: "codeFolderAccounts")
    }

    /// Every account's folders in one list, each under the account that ran there last, newest first.
    private var recent: [CodeFolder] {
        var newest: [String: CodeFolder] = [:]
        for f in folders.values.flatMap({ $0 }) where !CodeWords.isHome(f.path) {
            if let have = newest[f.path], have.lastUsed >= f.lastUsed { continue }
            newest[f.path] = f
        }
        let q = folderQuery.trimmingCharacters(in: .whitespaces)
        return newest.values
            .filter { q.isEmpty || $0.path.localizedCaseInsensitiveContains(q) }
            .sorted { $0.lastUsed > $1.lastUsed }
    }

    /// Who ran a session in Home last, for its tag.
    private var homeFolder: CodeFolder? {
        folders.values.flatMap { $0 }.filter { CodeWords.isHome($0.path) }.max { $0.lastUsed < $1.lastUsed }
    }

    /// A path typed into the search: `~/x` or `/Users/…`.
    private var typedPath: String? {
        let q = folderQuery.trimmingCharacters(in: .whitespaces)
        if q.hasPrefix("/") { return q.count > 1 ? q : nil }
        if q.hasPrefix("~/"), q.count > 2 { return home == "~" ? q : home + String(q.dropFirst()) }
        return nil
    }

    private var folderPicker: some View {
        VStack(alignment: .leading, spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    if let p = typedPath {
                        folderRow(icon: "plus", title: CodeWords.folderName(p), sub: CodeWords.shortPath(p), account: nil, when: nil,
                                  disabledReason: CodeWords.isHome(p) ? Self.homeReason : nil) {
                            pick(folder: p, ranBy: nil)
                        }
                    }
                    groupHeader("Recent").padding(.top, 14)
                    if folderQuery.isEmpty, let h = homeFolder {
                        // Home stays in the list, so it is clear why it cannot be picked.
                        folderRow(icon: "house", title: String(localized: "Home"), sub: "~", account: h.account, when: h.lastUsed,
                                  disabledReason: Self.homeReason) {}
                    }
                    ForEach(recent) { f in
                        folderRow(icon: "folder", title: CodeWords.folderName(f.path), sub: CodeWords.parentPath(f.path),
                                  account: f.account, when: f.lastUsed) { pick(folder: f.path, ranBy: f.account) }
                    }
                    if !foldersLoaded {
                        HStack(spacing: 10) {
                            WeaveIndicator(lineWidth: 1.5).frame(width: 30)
                            Text("Reading each account's folders").font(Tok.sans(13.5)).foregroundStyle(palette.text)
                        }
                        .padding(.top, 16)
                    } else if let f = foldersFailure {
                        CodeFailLine(text: f).padding(.top, 12)
                    } else if recent.isEmpty, !folderQuery.isEmpty, typedPath == nil {
                        Text("No folder matches. Type a path that starts with ~/ to use another one.")
                            .font(Tok.sans(13)).foregroundStyle(palette.text).padding(.top, 14)
                    }
                }
                .padding(.bottom, 20)
            }
            .scrollDismissesKeyboard(.interactively)
        }
        .padding(.horizontal, 20)
    }

    private func groupHeader(_ title: LocalizedStringKey) -> some View {
        Eyebrow(text: title)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.bottom, 6)
            .overlay(alignment: .bottom) { Rectangle().fill(palette.line).frame(height: 1) }
            .accessibilityAddTraits(.isHeader)
    }

    private func folderRow(icon: String, title: String, sub: String, account: String?, when: Date?, disabledReason: String? = nil,
                           action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Icon(name: icon, size: 17).foregroundStyle(palette.isNight ? Tok.paper : Tok.ink)
                    .frame(width: 36, height: 36)
                    .background(RoundedRectangle(cornerRadius: Tok.corner).fill(palette.isNight ? Tok.paper.opacity(0.1) : Tok.tint1))
                    .opacity(disabledReason == nil ? 1 : 0.5)
                VStack(alignment: .leading, spacing: 1) {
                    Text(verbatim: title).font(Tok.sans(15, medium: true)).foregroundStyle(palette.head).lineLimit(1)
                        .opacity(disabledReason == nil ? 1 : 0.5)
                    Text(verbatim: sub).font(.system(size: 11.5, design: .monospaced)).foregroundStyle(palette.quiet)
                        .lineLimit(1).truncationMode(.middle)
                    if let disabledReason {
                        Text(verbatim: disabledReason).font(Tok.sans(12.5)).foregroundStyle(palette.text)
                            .fixedSize(horizontal: false, vertical: true).padding(.top, 3)
                    }
                }
                Spacer(minLength: 6)
                VStack(alignment: .trailing, spacing: 5) {
                    if let account { CodeTag(text: code.accountName(account)) }
                    if let when {
                        TimelineView(.everyMinute) { ctx in
                            Text(verbatim: CodeWords.day(when, now: ctx.date)).font(Tok.sans(12)).foregroundStyle(palette.text)
                        }
                    }
                }
            }
            .frame(minHeight: 60)
            .padding(.vertical, disabledReason == nil ? 0 : 6)
            .overlay(alignment: .bottom) { Rectangle().fill(palette.line).frame(height: 1) }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(disabledReason != nil)
        .accessibilityElement(children: .combine)
    }

    // MARK: Resume (CODE-NEW-6)

    private var resumeList: some View {
        VStack(alignment: .leading, spacing: 0) {
            accountSwitch.padding(.top, 16)
            if let f = historyFailure { CodeFailLine(text: f).padding(.top, 10) }
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    if let history {
                        let now = Date()
                        let cal = Calendar.current
                        let today = history.filter { cal.isDate($0.lastActive, inSameDayAs: now) }
                        let week = history.filter { !cal.isDate($0.lastActive, inSameDayAs: now) && now.timeIntervalSince($0.lastActive) < 7 * 86_400 }
                        let earlier = history.filter { now.timeIntervalSince($0.lastActive) >= 7 * 86_400 && !cal.isDate($0.lastActive, inSameDayAs: now) }
                        if history.isEmpty {
                            Text(query.isEmpty ? "No past sessions under \(accountName) yet." : "Nothing matches.")
                                .font(Tok.sans(14)).foregroundStyle(palette.text).padding(.top, 18)
                        }
                        if !today.isEmpty { pastGroup("Today", today, now: now) }
                        if !week.isEmpty { pastGroup("This week", week, now: now) }
                        if !earlier.isEmpty { pastGroup("Earlier", earlier, now: now) }
                    } else {
                        HStack(spacing: 10) {
                            WeaveIndicator(lineWidth: 1.5).frame(width: 30)
                            Text("Reading \(accountName)'s past sessions").font(Tok.sans(13.5)).foregroundStyle(palette.text)
                        }
                        .padding(.top, 18)
                    }
                }
                .padding(.bottom, 20)
            }
            .scrollDismissesKeyboard(.interactively)
        }
        .padding(.horizontal, 20)
        .task(id: "\(account)|\(query)") { await loadHistory() }
    }

    private func loadHistory() async {
        let id = account, q = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !id.isEmpty else { return }
        // Typing settles before the Mac reads the transcripts again.
        if !q.isEmpty { try? await Task.sleep(for: .milliseconds(300)) }
        guard !Task.isCancelled else { return }
        do {
            let v = try await code.run(.codeHistory(account: id, query: q.isEmpty ? nil : q), timeout: 20)
            guard !Task.isCancelled, id == account, case .codeHistory(let list) = v else { return }
            history = list.sorted { $0.lastActive > $1.lastActive }
            historyFailure = nil
        } catch {
            guard !Task.isCancelled else { return }
            if history == nil { history = [] }
            historyFailure = CodeModel.message(error)
        }
    }

    private func pastGroup(_ title: LocalizedStringKey, _ list: [CodePastSession], now: Date) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            groupHeader(title).padding(.top, 16)
            ForEach(list) { p in pastRow(p, now: now) }
        }
    }

    private func pastRow(_ p: CodePastSession, now: Date) -> some View {
        Button { resume(p) } label: {
            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(verbatim: p.title).font(Tok.sans(15, medium: true)).foregroundStyle(palette.head).lineLimit(1)
                    Text(verbatim: [CodeWords.isHome(p.folder) ? String(localized: "home folder") : CodeWords.folderName(p.folder),
                                    p.lastPrompt.map { "“\($0)”" }].compactMap { $0 }.joined(separator: " · "))
                        .font(Tok.sans(12.5)).foregroundStyle(palette.text).lineLimit(1)
                }
                Spacer(minLength: 6)
                if resuming == p.id {
                    WeaveIndicator(lineWidth: 1.4).frame(width: 26, height: 11)
                } else if p.running {
                    HStack(spacing: 6) {
                        WeaveIndicator(lineWidth: 1.3).frame(width: 22, height: 10)
                        Text("Running").font(Tok.sans(11, medium: true)).foregroundStyle(palette.head)
                    }
                } else {
                    Text(verbatim: CodeWords.when(p.lastActive, now: now)).font(Tok.sans(12)).foregroundStyle(palette.text)
                }
            }
            .padding(.vertical, 9)
            .frame(minHeight: 58)
            .overlay(alignment: .bottom) { Rectangle().fill(palette.line).frame(height: 1) }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(resuming != nil)
        .accessibilityHint(p.running ? "Running now: opens it" : "Resumes it on the Mac in the background")
    }

    /// One tap: a running session opens; any other resumes in the background with the account's launch.
    private func resume(_ p: CodePastSession) {
        let hint = CodeModel.SessionHint(title: p.title, folder: p.folder, place: "Background", background: true)
        if p.running {
            code.started(CodeStarted(session: p.session, backgroundID: nil), hint: hint, asked: nil)
            return
        }
        resuming = p.id
        historyFailure = nil
        Task {
            do {
                let v = try await code.run(.codeResume(p.session), timeout: 45)
                resuming = nil
                guard case .codeStarted(let s) = v else { return }
                code.started(s, hint: hint, asked: nil)
            } catch {
                resuming = nil
                let m = CodeModel.message(error)
                if Self.isTrust(error) { trust = (p.folder, m) } else { historyFailure = m }
            }
        }
    }

    #if DEBUG
    /// Test runs only: `FERRY_CODE_NEW` seeds the sheet for screenshots.
    private func fixtureSeed() {
        let humain = "~/.claude-humain", personal = "~/.claude-personal"
        switch CodeFixture.env["FERRY_CODE_NEW"] {
        case "filled":
            account = humain
            folder = "/Users/hatim/Desktop/Humain/Projects/client-portal"
            folderPicked = true
            reason = String(localized: "HUMAIN ran here last. Change it any time.")
            prompt = "Check the intake form on empty and day-first dates, fix what fails, and add a test for each case."
        case "folders":
            choosingFolder = true
        case "personal":
            // Personal's default folder: the newest one it ran in, never Home.
            account = personal
        case "personal-folders":
            account = personal
            choosingFolder = true
        case "untrusted":
            account = personal
            folder = "/Users/hatim/Desktop/ferry"
            folderPicked = true
            reason = String(localized: "Personal ran here last. Change it any time.")
            prompt = "Draft the C3 terminal view."
        case "trust":
            account = personal
            trust = ("/Users/hatim/Desktop/ferry", CodeFixture.trustSentence)
        default:
            break
        }
    }
    #endif
}

