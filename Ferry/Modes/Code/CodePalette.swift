import SwiftUI
import FerryKit

// Lane rest (PRD-code CODE-CMD-1 to 6, CODE-SAY-3; figure 03 of `docs/design/code-screens.src.html`): every command
// after the `/`, read from the session's own Claude Code, and the quick controls for model, effort and mode.

/// The palette: the session's commands, matched like the terminal's menu, grouped, with their hints and aliases.
struct CodePaletteSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.palette) private var palette
    @FocusState private var searching: Bool
    @FocusState private var arguing: Bool
    /// A command that takes an argument, waiting for it (CODE-CMD-3).
    @State private var chosen: CodeSlashCommand?
    @State private var argument = ""
    /// A command that ends, resets or moves the session, waiting for its confirmation (CODE-CMD-5).
    @State private var confirming: CodeSlashCommand?

    private var code: CodeModel { model.code }
    private var title: String { code.openInfo?.title ?? code.openHint?.title ?? "" }

    var body: some View {
        @Bindable var code = model.code
        // Apple's navigation inside the sheet: the title and close in the bar, a command's argument pushed with the
        // system back button (lane threads T3). The "/" line stays Ferry's own: it is the terminal's command line,
        // typed with its slash, which the system search field cannot show.
        NavigationStack {
            VStack(alignment: .leading, spacing: 10) {
                searchField(query: $code.paletteQuery)
                list
            }
            .padding(.horizontal, 16).padding(.top, 6)
            .background(palette.raised)
            .navigationTitle("Commands")
            .navigationBarTitleDisplayMode(.inline)
            .modifier(NavSubtitle(text: [title, code.openRef.map { code.accountName($0.account) } ?? ""].filter { !$0.isEmpty }.joined(separator: " · ")))
            .toolbar { ToolbarItem(placement: .topBarTrailing) { CloseButton { code.paletteOpen = false } } }
            .navigationDestination(isPresented: Binding(get: { chosen != nil }, set: { if !$0 { chosen = nil; searching = true } })) {
                if let c = chosen {
                    argumentStage(c)
                        .padding(.horizontal, 16).padding(.top, 6)
                        .background(palette.raised)
                        .navigationTitle(Text(verbatim: "/\(c.name)"))
                        .navigationBarTitleDisplayMode(.inline)
                }
            }
        }
        .confirmationDialog(confirming.map { "/\($0.name)" } ?? "", isPresented: Binding(get: { confirming != nil }, set: { if !$0 { confirming = nil } }),
                            titleVisibility: .visible) {
            if let c = confirming {
                Button(String(localized: "Run /\(c.name)")) { go(c, argument: nil, confirmed: true) }
            }
            Button("Cancel", role: .cancel) { confirming = nil }
        } message: {
            Text(verbatim: confirming.flatMap { CodeModel.confirmation($0.name) } ?? "")
        }
        .onAppear { searching = true }
    }

    // MARK: Search

    private func searchField(query: Binding<String>) -> some View {
        let text = Binding<String>(
            get: { query.wrappedValue.hasPrefix("/") ? String(query.wrappedValue.dropFirst()) : query.wrappedValue },
            set: { query.wrappedValue = $0 })
        let prompt = String(localized: "Search \(allCommands.count) commands")
        return HStack(spacing: 6) {
            Text(verbatim: "/").font(.system(size: 17, weight: .medium, design: .monospaced)).foregroundStyle(palette.head)
            TextField(prompt, text: text)
                .font(Tok.sans(16)).foregroundStyle(palette.head)
                .textInputAutocapitalization(.never).autocorrectionDisabled()
                .focused($searching)
                .submitLabel(.go)
                .onSubmit { if let first = matches.first { choose(first) } else { sendTyped() } }
                .environment(\.layoutDirection, .leftToRight)
        }
        .padding(.horizontal, 12).frame(height: 46)
        .background(RoundedRectangle(cornerRadius: Tok.corner).fill(palette.ground))
        .overlay(RoundedRectangle(cornerRadius: Tok.corner).stroke(palette.line, lineWidth: 1))
    }

    private var allCommands: [CodeSlashCommand] { code.commandList?.commands ?? [] }

    private var query: String { code.paletteQuery.trimmingCharacters(in: CharacterSet(charactersIn: "/ ")) }

    /// Matches by the start of a name or of a word in it, then aliases (CODE-CMD-2).
    private var matches: [CodeSlashCommand] {
        let q = query
        let scored: [(CodeSlashCommand, Int)] = allCommands.map { c in (c, c.match(q)) }.filter { $0.1 > 0 }
        let sorted = scored.sorted { (a: (CodeSlashCommand, Int), b: (CodeSlashCommand, Int)) -> Bool in
            a.1 != b.1 ? a.1 > b.1 : a.0.name < b.0.name
        }
        return sorted.map { $0.0 }
    }

    private enum Group: Int, CaseIterable {
        case recent, session, model, skills, project, plugins, other
        var title: LocalizedStringKey {
            switch self {
            case .recent: "Recent"
            case .session: "Session"
            case .model: "Model and effort"
            case .skills: "Your skills"
            case .project: "Project"
            case .plugins: "Plugins and MCP"
            case .other: "Everything else"
            }
        }
    }

    private static let sessionNames: Set<String> = ["clear", "compact", "resume", "background", "fork", "rename", "rewind", "export",
                                                    "exit", "stop", "cd", "add-dir", "context", "usage", "plan", "btw", "goal",
                                                    "recap", "branch", "copy", "diff", "tasks", "remote-control"]
    private static let modelNames: Set<String> = ["model", "effort", "fast", "advisor", "output-style", "autocompact"]

    private func group(_ c: CodeSlashCommand) -> Group {
        switch c.source {
        case .user: return .skills
        case .project: return .project
        case .plugin: return .plugins
        case .builtin, .terminal:
            if Self.modelNames.contains(c.name) { return .model }
            if Self.sessionNames.contains(c.name) { return .session }
            return .other
        }
    }

    @ViewBuilder private var list: some View {
        if code.commandList == nil {
            if let f = code.commandsFailure {
                CodeFailLine(text: f)
            } else {
                HStack(spacing: 10) {
                    WeaveIndicator(lineWidth: 1.4).frame(width: 30)
                    Text("Reading this session's commands").font(Tok.sans(14)).foregroundStyle(palette.text)
                }
                .padding(.top, 14)
            }
            Spacer()
        } else {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0) {
                    if code.commandList?.fromSession == false {
                        CodeNotice(icon: "info.circle", text: Text("Claude Code's own commands only: this account has not trusted the folder, so Ferry did not start Claude Code there to read its skills."))
                            .padding(.bottom, 8)
                    }
                    if query.isEmpty {
                        ForEach(Group.allCases, id: \.rawValue) { g in
                            let rows = g == .recent ? code.recentCommands.compactMap { n in allCommands.first { $0.name == n } }
                                                    : allCommands.filter { group($0) == g }
                            if !rows.isEmpty {
                                Eyebrow(text: g.title).padding(.top, 12).padding(.bottom, 2)
                                ForEach(rows, id: \.self) { row($0) }
                            }
                        }
                    } else {
                        ForEach(matches.prefix(80), id: \.self) { row($0) }
                        if matches.isEmpty {
                            Button { sendTyped() } label: {
                                HStack {
                                    Text(verbatim: "/\(query)").font(.system(size: 15, weight: .semibold, design: .monospaced))
                                    Text("Send as typed").font(Tok.sans(13)).foregroundStyle(palette.quiet)
                                    Spacer()
                                }
                                .foregroundStyle(palette.head).frame(minHeight: 48).contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .accessibilityHint("Claude Code may know commands Ferry does not list")
                        }
                    }
                }
                .padding(.bottom, 24)
            }
            .scrollDismissesKeyboard(.interactively)
        }
    }

    private func tag(_ c: CodeSlashCommand) -> String? {
        switch CodeModel.action(for: c, argument: nil) {
        case .picker: return String(localized: "This session")
        case .terminal, .resume: return c.name == "resume" ? String(localized: "Resume") : String(localized: "Terminal")
        case .send:
            if CodeModel.confirmation(c.name) != nil { return String(localized: "Asks first") }
            if c.hint != nil { return String(localized: "Asks for text") }
            return nil
        }
    }

    private func row(_ c: CodeSlashCommand) -> some View {
        Button { choose(c) } label: {
            HStack(alignment: .top, spacing: 10) {
                VStack(alignment: .leading, spacing: 3) {
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text(verbatim: "/\(c.name)").font(.system(size: 15, weight: .semibold, design: .monospaced)).foregroundStyle(palette.head)
                        if let h = c.hint {
                            Text(verbatim: h).font(.system(size: 12.5, design: .monospaced)).italic().foregroundStyle(palette.quiet).lineLimit(1)
                        }
                        if !c.aliases.isEmpty {
                            Text(verbatim: c.aliases.map { "/\($0)" }.joined(separator: " ")).font(.system(size: 12, design: .monospaced))
                                .foregroundStyle(palette.quiet).lineLimit(1)
                        }
                    }
                    .environment(\.layoutDirection, .leftToRight)
                    if !c.description.isEmpty {
                        Text(verbatim: c.description).font(Tok.sans(13)).foregroundStyle(palette.text).lineLimit(2)
                            .multilineTextAlignment(.leading)
                    }
                }
                Spacer(minLength: 6)
                if let t = tag(c) { CodeTag(text: t) }
            }
            .padding(.vertical, 9)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
            .overlay(alignment: .bottom) { Rectangle().fill(palette.line).frame(height: 1) }
        }
        .buttonStyle(.plain)
    }

    // MARK: Choosing

    private func choose(_ c: CodeSlashCommand) {
        if c.hint != nil, CodeModel.action(for: c, argument: nil) == .send("/\(c.name)") {
            chosen = c
            argument = ""
            arguing = true
            return
        }
        go(c, argument: nil, confirmed: false)
    }

    private func go(_ c: CodeSlashCommand, argument: String?, confirmed: Bool) {
        if !confirmed, CodeModel.confirmation(c.name) != nil {
            confirming = c
            return
        }
        confirming = nil
        code.perform(c, argument: argument)
    }

    /// Any `/name` goes as typed, so commands Ferry does not list stay reachable (CODE-CMD-1).
    private func sendTyped() {
        let q = query
        guard !q.isEmpty else { return }
        let name = String(q.split(separator: " ").first ?? "")
        let rest = q.dropFirst(name.count).trimmingCharacters(in: .whitespaces)
        go(CodeSlashCommand(name: name, description: "", source: .builtin), argument: rest, confirmed: false)
    }

    /// The command with its hint as the placeholder; dictation works here as in the composer (CODE-CMD-3).
    private func argumentStage(_ c: CodeSlashCommand) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            if !c.description.isEmpty {
                Text(verbatim: c.description).font(Tok.sans(14)).foregroundStyle(palette.text).fixedSize(horizontal: false, vertical: true)
            }
            TextField(c.hint ?? "", text: $argument, axis: .vertical)
                .font(Tok.sans(16)).foregroundStyle(palette.head).lineLimit(1...4)
                .focused($arguing)
                .padding(12)
                .background(RoundedRectangle(cornerRadius: Tok.corner).fill(palette.ground))
                .overlay(RoundedRectangle(cornerRadius: Tok.corner).stroke(palette.line, lineWidth: 1))
            Button { go(c, argument: argument, confirmed: false) } label: { Text("Send /\(c.name)") }
                .buttonStyle(LoomButtonStyle(kind: .fill, height: 50))
            Spacer()
        }
    }
}

/// Model, effort and mode for this session only (CODE-SAY-3, CODE-CMD-4). The Mac switches the model and effort
/// through Claude Code's own picker with "use this session only", and the mode with Shift+Tab.
struct CodeQuickPickerSheet: View {
    let kind: CodeModel.QuickPicker
    @Environment(AppModel.self) private var model
    @Environment(\.palette) private var palette
    @Environment(\.dismiss) private var dismiss
    @State private var effortFor: CodeModelOption?

    private var code: CodeModel { model.code }
    private var models: [CodeModelOption] {
        // The picker's first page: the aliases Claude Code lists first (full ids live under "More models").
        Array((code.commandList?.models ?? []).prefix { !$0.value.hasPrefix("claude-") })
    }
    private var currentModel: CodeModelOption? {
        guard let id = code.facts?.model?.lowercased() else { return nil }
        return models.first { m in m.value != "default" && id.contains(m.value) }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(heading).font(Tok.serif(22)).foregroundStyle(palette.head)
            Text(note).font(Tok.sans(13)).foregroundStyle(palette.text).fixedSize(horizontal: false, vertical: true)
                .padding(.bottom, 8)
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    switch kind {
                    case .model:
                        ForEach(models, id: \.self) { m in modelRow(m) }
                        // Effort lives beside the model, as in Claude Code's own picker.
                        pickRow(String(localized: "Effort…"), detail: String(localized: "How hard the model thinks, for this session only."), on: false) {
                            code.pickerOpen = .effort
                        }
                    case .effort: ForEach(efforts, id: \.self) { e in pickRow(CodeWords.effortWord(e), detail: nil, on: false) { pick(effort: e) } }
                    case .mode:
                        ForEach(["default", "acceptEdits", "plan", "auto", "bypassPermissions"], id: \.self) { m in
                            pickRow(CodeWords.mode(m), detail: CodeWords.modeDetail(m), on: code.facts?.permissionMode == m) { pick(mode: m) }
                        }
                    }
                }
            }
            if code.commandList == nil, kind != .mode {
                HStack(spacing: 10) {
                    WeaveIndicator(lineWidth: 1.4).frame(width: 30)
                    Text("Reading this session's models").font(Tok.sans(14)).foregroundStyle(palette.text)
                }
            }
        }
        .padding(.horizontal, 16).padding(.top, 20)
        .onAppear { code.loadCommands() }
    }

    private var heading: LocalizedStringKey {
        switch kind {
        case .model: "Model"
        case .effort: "Effort"
        case .mode: "How careful"
        }
    }

    private var note: LocalizedStringKey {
        switch kind {
        case .model, .effort: "For this session only. The account's default for new sessions stays as it is."
        case .mode: "For this session only, as Shift+Tab sets it in the terminal. Claude Code offers only the modes this session allows."
        }
    }

    private var efforts: [String] {
        let list = currentModel?.efforts ?? models.first { !$0.efforts.isEmpty }?.efforts ?? []
        return list.isEmpty ? ["low", "medium", "high", "xhigh", "max"] : list
    }

    private func modelRow(_ m: CodeModelOption) -> some View {
        pickRow(m.displayName, detail: m.description, on: currentModel == m) { pick(model: m.value) }
    }

    private func pickRow(_ title: String, detail: String?, on: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(alignment: .top, spacing: 10) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(verbatim: title).font(Tok.sans(16, medium: true)).foregroundStyle(palette.head)
                    if let d = detail, !d.isEmpty { Text(verbatim: d).font(Tok.sans(13)).foregroundStyle(palette.text) }
                }
                Spacer()
                if on { Icon(name: "checkmark", size: 16).foregroundStyle(palette.head) }
            }
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
            .overlay(alignment: .bottom) { Rectangle().fill(palette.line).frame(height: 1) }
        }
        .buttonStyle(.plain)
        .disabled(code.controlBusy)
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    private func pick(model m: String? = nil, effort e: String? = nil, mode: String? = nil) {
        code.control(model: m, effort: e, mode: mode)
        dismiss()
    }
}
