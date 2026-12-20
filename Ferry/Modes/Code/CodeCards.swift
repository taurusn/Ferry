import SwiftUI
import UIKit
import FerryKit

/// The card sheet: one waiting ask at a time, oldest first, swipe or tap the arrows between them (CODE-ASK-8).
struct CodeCardSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.palette) private var palette

    var body: some View {
        let code = model.code
        Group {
            if let id = code.currentID, let ask = code.ask(id) {
                CodeCard(ask: ask).id(id)
            } else {
                Color.clear
            }
        }
        .background(palette.raised)
    }
}

/// What every card shares: the header, the body for its kind, and the fixed answer band at the bottom.
struct CodeCard: View {
    let ask: CodeAsk
    @Environment(AppModel.self) private var model
    @Environment(\.palette) private var palette
    /// Buttons ignore taps for 0.4 s after a card appears, so a tap meant for the screen underneath never answers it
    /// (CODE-ASK-10).
    @State private var armed = false
    // Permission
    @State private var noteOpen = false
    @State private var note = ""
    @State private var confirmAlways = false
    @State private var confirmAuto = false
    // Question
    @State private var page = 0
    @State private var picked: [Int: Set<String>] = [:]
    @State private var other: [Int: String] = [:]
    // Plan
    @State private var planMode: String?
    @FocusState private var typing: Bool

    private var code: CodeModel { model.code }
    private var grant: Permissions {
        #if DEBUG
        if CodeFixture.active { return CodeFixture.grant }
        #endif
        return model.connection?.permissions ?? []
    }
    private var steer: Bool { grant.contains(.codeSteer) }
    private var ended: CodeModel.Ended? { code.ended[ask.id] }
    private var busy: Bool { code.sending.contains(ask.id) || code.sent.contains(ask.id) }
    private var canAnswer: Bool { armed && ended == nil && !busy && ask.answerAtMac == nil }

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    header
                    switch ask.kind {
                    case .permission: permissionBody
                    case .question: questionBody
                    case .plan: planBody
                    }
                }
                .padding(.horizontal, 20).padding(.top, 18).padding(.bottom, 16)
                .opacity(ended == nil ? 1 : 0.4)
            }
            .scrollDismissesKeyboard(.interactively)
            band
                .padding(.horizontal, 20).padding(.top, 12).padding(.bottom, 8)
                .background(palette.raised)
                .overlay(alignment: .top) { Rectangle().fill(palette.line).frame(height: 1) }
        }
        .simultaneousGesture(DragGesture(minimumDistance: 24).onEnded { v in
            // A clear sideways swipe moves between waiting asks; vertical drags stay with the scroll and the sheet.
            guard abs(v.translation.width) > 70, abs(v.translation.width) > abs(v.translation.height) * 1.6 else { return }
            withAnimation(Tok.feedback) { code.step(v.translation.width < 0 ? 1 : -1) }
        })
        .task(id: ask.id) {
            // The card closes the keyboard when it opens, the phone's and the Mac's (CODE-ASK-10).
            UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
            model.keyboardOpen = false
            armed = false
            planMode = ask.planModes.first
            try? await Task.sleep(for: .milliseconds(400))
            armed = true
        }
        .confirmationDialog("Always allow this?", isPresented: $confirmAlways, titleVisibility: .visible) {
            Button("Always allow") { send(.allowAlways) }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text(verbatim: MacWords.local(ask.allowAlways ?? ""))
        }
        .confirmationDialog("Allow this and switch to auto mode?", isPresented: $confirmAuto, titleVisibility: .visible) {
            Button("Allow and switch to auto") { send(.allowAndAuto) }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("From now on Claude Code's own classifier decides what runs in \(ask.sessionTitle), without asking.")
        }
    }

    private func send(_ decision: CodeDecision) {
        guard canAnswer else { return }
        typing = false
        code.answer(ask, decision, via: model.connection)
    }

    // MARK: Header

    private var header: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 8) {
                Eyebrow(text: "\(eyebrow)")
                Spacer()
                if code.showsAccounts { CodeTag(text: code.accountName(ask.account)) }
            }
            if code.asks.count > 1 {
                pager.padding(.top, 8)
            }
            if ask.kind == .question {
                CodeWhere(folder: ask.folder, branch: nil, place: ask.place, title: ask.sessionTitle).padding(.top, 8)
            } else {
                Text(verbatim: ask.kind == .plan ? (ask.summary ?? ask.sessionTitle) : ask.sessionTitle)
                    .font(Tok.serif(25)).foregroundStyle(palette.head).padding(.top, 8)
                    .fixedSize(horizontal: false, vertical: true)
                CodeWhere(folder: ask.folder, branch: ask.branch, place: ask.place,
                          title: ask.kind == .plan ? ask.sessionTitle : nil).padding(.top, 5)
            }
        }
    }

    private var eyebrow: String {
        switch ask.kind {
        case .permission: return CodeWords.kindWord(.permission)
        case .plan: return CodeWords.kindWord(.plan)
        case .question:
            let q = ask.questions.indices.contains(page) ? ask.questions[page] : nil
            let n = ask.questions.count
            let head = n > 1 ? String(localized: "Question \(page + 1) of \(n)") : CodeWords.kindWord(.question)
            return [head, q?.header].compactMap { $0 }.joined(separator: " · ")
        }
    }

    /// "1 of 3 waiting", with arrows; the queue is counted here only, never inside a question (review r1 F13).
    private var pager: some View {
        let i = code.index
        return HStack(spacing: 4) {
            Button { withAnimation(Tok.feedback) { code.step(-1) } } label: {
                Icon(name: "chevron.backward", size: 16).frame(width: 32, height: 28)
            }
            .disabled((i ?? 0) == 0)
            .accessibilityLabel("Previous waiting item")
            Text(verbatim: i.map { String(localized: "\($0 + 1) of \(code.asks.count) waiting") } ?? String(localized: "\(code.asks.count) waiting"))
                .font(Tok.sans(12.5)).foregroundStyle(palette.text).monospacedDigit()
            Button { withAnimation(Tok.feedback) { code.step(1) } } label: {
                Icon(name: "chevron.forward", size: 16).frame(width: 32, height: 28)
            }
            .disabled((i ?? code.asks.count) >= code.asks.count - 1)
            .accessibilityLabel("Next waiting item")
            Spacer()
        }
        .foregroundStyle(palette.head)
        .buttonStyle(.plain)
        .padding(.leading, -8)
    }

    // MARK: Permission (CODE-ASK-1)

    @ViewBuilder private var permissionBody: some View {
        VStack(alignment: .leading, spacing: 5) {
            Eyebrow(text: "\(MacWords.local(ask.what))")
            if let s = ask.summary {
                Text(verbatim: s).font(Tok.sans(15)).foregroundStyle(palette.head).fixedSize(horizontal: false, vertical: true)
                    .ownDirection(s)
            }
        }
        .padding(.top, 18)
        .accessibilityElement(children: .combine)
        if let input = ask.input {
            CodeInputView(input: input).padding(.top, 10)
        }
        if let d = ask.danger {
            CodeNotice(icon: "lock", text: Text(verbatim: MacWords.local(d))).padding(.top, 12)
        }
        VStack(alignment: .leading, spacing: 6) {
            if let until = ask.blocksAt {
                CodeAside(icon: "timer", text: Text("The terminal blocks this at about \(CodeWords.clock(until)) if nobody answers."))
            }
            if let place = ask.alsoWaitingIn {
                CodeAside(icon: "macwindow.on.rectangle", text: Text("Also waiting in \(MacWords.local(place)); the first answer wins."))
            }
        }
        .padding(.top, 12)
    }

    // MARK: Question (CODE-ASK-4)

    @ViewBuilder private var questionBody: some View {
        if ask.questions.indices.contains(page) {
            let q = ask.questions[page]
            Text(verbatim: q.question).font(Tok.serif(24)).foregroundStyle(palette.head).padding(.top, 10)
                .fixedSize(horizontal: false, vertical: true)
                .ownDirection(q.question)
            if q.multiSelect {
                Text("Pick any that fit.").font(Tok.sans(12.5)).foregroundStyle(palette.quiet).padding(.top, 4)
            }
            VStack(spacing: 8) {
                ForEach(q.options, id: \.label) { o in option(o, in: q).ownDirection(q.question + " " + o.label) }
            }
            .padding(.top, 10)
            otherField(q)
        }
    }

    private func option(_ o: CodeQuestion.Option, in q: CodeQuestion) -> some View {
        let on = picked[page, default: []].contains(o.label)
        return Button {
            guard ended == nil, !busy else { return }
            var set = picked[page, default: []]
            if q.multiSelect {
                if on { set.remove(o.label) } else { set.insert(o.label) }
            } else {
                set = on ? [] : [o.label]
                other[page] = nil
            }
            picked[page] = set
        } label: {
            HStack(alignment: .top, spacing: 12) {
                Group {
                    if q.multiSelect {
                        RoundedRectangle(cornerRadius: Tok.corner).stroke(on ? palette.head : Tok.tint3, lineWidth: 1.5)
                            .overlay { if on { Icon(name: "checkmark", size: 13).foregroundStyle(palette.head) } }
                    } else {
                        Circle().strokeBorder(on ? palette.head : Tok.tint3, lineWidth: on ? 6 : 1.5)
                    }
                }
                .frame(width: 18, height: 18).padding(.top, 1)
                VStack(alignment: .leading, spacing: 2) {
                    Text(verbatim: o.label).font(Tok.sans(15, medium: true)).foregroundStyle(palette.head)
                    // Claude sometimes repeats the label as its description ("Red" / "Red", C1 live run): shown once.
                    if let d = o.description, !d.isEmpty, d.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() != o.label.lowercased() {
                        Text(verbatim: d).font(Tok.sans(13)).foregroundStyle(palette.text).fixedSize(horizontal: false, vertical: true)
                    }
                }
                Spacer(minLength: 0)
            }
            .padding(12)
            .background(RoundedRectangle(cornerRadius: Tok.corner).fill(palette.isNight ? Tok.ink2 : Tok.paper))
            .overlay(RoundedRectangle(cornerRadius: Tok.corner).stroke(on ? palette.head : palette.line, lineWidth: on ? 1.5 : 1))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    @ViewBuilder private func otherField(_ q: CodeQuestion) -> some View {
        if steer {
            HStack(spacing: 10) {
                TextField("Other", text: Binding(get: { other[page] ?? "" }, set: { v in
                    other[page] = v
                    if !q.multiSelect, !v.isEmpty { picked[page] = [] }
                }), axis: .vertical)
                .font(Tok.sans(15)).foregroundStyle(palette.head)
                .focused($typing)
                .lineLimit(1...4)
                Icon(name: "mic", size: 18).foregroundStyle(palette.head).accessibilityHidden(true)
            }
            .frame(minHeight: 44)
            .overlay(alignment: .bottom) { Rectangle().fill(Tok.tint3).frame(height: 1.5) }
            .padding(.top, 14)
        } else {
            Text("Other answers are the phone's own words, which need Steer for this phone.")
                .font(Tok.sans(12.5)).foregroundStyle(palette.quiet).padding(.top, 14)
        }
    }

    private func answered(_ i: Int) -> Bool {
        !picked[i, default: []].isEmpty || !(other[i] ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private func answerMap() -> [String: String] {
        var map: [String: String] = [:]
        for (i, q) in ask.questions.enumerated() {
            // Labels in the order Claude offered them, then the phone's own words.
            var parts = q.options.map(\.label).filter { picked[i, default: []].contains($0) }
            let words = (other[i] ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            if !words.isEmpty { parts.append(words) }
            map[q.question] = parts.joined(separator: ", ")
        }
        return map
    }

    // MARK: Plan (CODE-ASK-5)

    @ViewBuilder private var planBody: some View {
        // Copyable, as before the new renderer (review F19).
        CodeMarkdown(text: ask.plan ?? "", skipHeading: ask.summary).textSelection(.enabled).padding(.top, 14)
    }

    // MARK: The answer band (CODE-ASK-10)

    @ViewBuilder private var band: some View {
        VStack(alignment: .leading, spacing: 10) {
            if let ended {
                endedNotice(ended)
            } else if let why = ask.answerAtMac {
                CodeNotice(icon: "desktopcomputer", text: Text(verbatim: why))
            } else if let f = code.failures[ask.id] {
                CodeFailLine(text: f)
            } else if code.sent.contains(ask.id) {
                CodeNotice(icon: "paperplane", text: Text("Sent. Waiting for Claude Code to move on."))
            }
            if ask.answerAtMac == nil {
                switch ask.kind {
                case .permission: permissionButtons
                case .question: questionButtons
                case .plan: planButtons
                }
            }
        }
        .disabled(!canAnswer)
        .opacity(ended == nil ? 1 : 1)
    }

    private func endedNotice(_ e: CodeModel.Ended) -> some View {
        // The headline in Thmanyah Medium, the rest regular: the font has no bold face, so Markdown bold would not show.
        let head: String
        var rest: String?
        let icon: String
        switch e {
        case .gone:
            icon = "checkmark"
            head = String(localized: "No longer waiting.")
            rest = String(localized: "Nothing was sent from this phone.")
        case .withdrawn(let w):
            switch w.reason {
            case .answeredOnMac:
                icon = "checkmark"
                head = String(localized: "Answered on the Mac.")
                rest = outcomeWords(w.outcome, past: true)
            case .answeredByPhone:
                icon = "iphone"
                head = String(localized: "Answered on \(w.by ?? String(localized: "another phone")).")
            case .answeredHere:
                icon = "checkmark"
                head = String(localized: "Sent.")
                rest = outcomeWords(w.outcome, past: false) ?? String(localized: "Claude Code has it.")
            case .countdownBlocked:
                icon = "timer"
                head = String(localized: "Blocked when the countdown ran out.")
                rest = String(localized: "Claude Code denied it at the Mac.")
            case .heldTooLong:
                icon = "desktopcomputer"
                head = String(localized: "Still waiting at the Mac.")
                rest = String(localized: "Ferry let go after 10 minutes; answer it in the terminal.")
            case .sessionEnded:
                icon = "stop.circle"
                head = String(localized: "The session moved on.")
                rest = String(localized: "Nothing was sent.")
            case .revoked:
                icon = "lock"
                head = String(localized: "Claude Code was turned off for this phone at the Mac.")
            }
        }
        var text = Text(verbatim: head).font(Tok.sans(13, medium: true))
        if let rest { text = text + Text(verbatim: " " + rest) }
        if let next = code.asks.first {
            text = text + Text(verbatim: "\n" + String(localized: "Next: \(next.sessionTitle)."))
        }
        return CodeNotice(icon: icon, text: text)
    }

    /// The outcome in words that fit the kind: a question is answered, a plan approved or sent back.
    private func outcomeWords(_ o: CodeWithdrawal.Outcome, past: Bool) -> String? {
        switch (ask.kind, o) {
        case (_, .unknown): return nil
        case (.question, _): return past ? nil : String(localized: "Claude Code has your answers.")
        case (.plan, .allowed): return past ? String(localized: "The plan was approved.") : String(localized: "Claude Code has it: approved.")
        case (.plan, .denied): return past ? String(localized: "It went back to planning.") : String(localized: "Claude Code has it: back to planning.")
        case (.permission, .allowed): return past ? String(localized: "It was allowed.") : String(localized: "Claude Code has it: allowed.")
        case (.permission, .denied): return past ? String(localized: "It was denied.") : String(localized: "Claude Code has it: denied.")
        }
    }

    @ViewBuilder private var permissionButtons: some View {
        let truncated = ask.input?.truncated == true
        if noteOpen {
            VStack(alignment: .leading, spacing: 8) {
                Eyebrow(text: "Tell Claude why, or what to do instead")
                TextField("Use make test instead", text: $note, axis: .vertical)
                    .font(Tok.sans(15)).foregroundStyle(palette.head)
                    .lineLimit(1...5).focused($typing)
                    .padding(10)
                    .background(RoundedRectangle(cornerRadius: Tok.corner).fill(palette.isNight ? Tok.ink2 : Tok.paper))
                    .overlay(RoundedRectangle(cornerRadius: Tok.corner).stroke(palette.line, lineWidth: 1))
                HStack(spacing: 8) {
                    Button("Cancel") { noteOpen = false; note = ""; typing = false }
                        .buttonStyle(LoomButtonStyle(kind: .line, height: 50))
                    Button("Deny and send") { send(.deny(note: note)) }
                        .buttonStyle(LoomButtonStyle(kind: .fill, height: 50))
                        .disabled(note.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        } else {
            VStack(spacing: 8) {
                if truncated {
                    CodeNotice(icon: "text.alignleft", text: Text("Too long to show whole here, so it cannot be allowed from the phone. Answer at the Mac, or deny it."))
                } else {
                    Button { send(.allowOnce) } label: { busyLabel("Allow once") }
                        .buttonStyle(LoomButtonStyle(kind: .fill, height: 54))
                }
                if !truncated, steer, ask.allowAlways != nil {
                    Button("Allow always") { confirmAlways = true }
                        .buttonStyle(LoomButtonStyle(kind: .line, height: 54))
                }
                Button("Deny") { send(.deny(note: nil)) }
                    .buttonStyle(LoomButtonStyle(kind: .line, height: 54))
            }
            if steer {
                HStack {
                    Button { noteOpen = true; typing = true } label: {
                        Label("Deny and tell Claude", systemImage: "pencil.line")
                    }
                    Spacer()
                    if ask.canSwitchToAuto, !truncated {
                        Button("Switch to auto mode") { confirmAuto = true }
                    }
                }
                .font(Tok.sans(13, medium: true)).foregroundStyle(palette.head)
                .buttonStyle(.plain)
                .padding(.top, 4)
            } else if ask.allowAlways != nil || ask.canSwitchToAuto {
                Text("Notes, Allow always and mode changes need Steer for this phone.")
                    .font(Tok.sans(12)).foregroundStyle(palette.quiet)
            }
        }
    }

    @ViewBuilder private var questionButtons: some View {
        let n = ask.questions.count
        let last = page >= n - 1
        HStack(spacing: 8) {
            if n > 1 {
                Button("Back") { withAnimation(Tok.feedback) { page = max(0, page - 1) } }
                    .modifier(QuestionAction(primary: false))
                    .disabled(page == 0 || ended != nil || busy)
            }
            Button {
                if last {
                    send(.answers(answerMap()))
                } else {
                    typing = false
                    withAnimation(Tok.feedback) { page += 1 }
                }
            } label: { busyLabel(last ? (n > 1 ? "Send answers" : "Send answer") : "Next question") }
                .modifier(QuestionAction(primary: true))
                .disabled(!answered(page) || (last && !(0..<n).allSatisfy(answered)))
        }
    }

    @ViewBuilder private var planButtons: some View {
        if ask.planModes.count > 1 {
            VStack(alignment: .leading, spacing: 6) {
                Eyebrow(text: "Then continue in")
                if steer {
                    // Apple's segmented control (lane threads T3).
                    Picker("Then continue in", selection: $planMode) {
                        ForEach(ask.planModes, id: \.self) { m in Text(verbatim: CodeWords.mode(m)).tag(Optional(m)) }
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                } else if let m = ask.planModes.first {
                    Text("\(CodeWords.mode(m)), as the session started. Another mode needs Steer for this phone.")
                        .font(Tok.sans(12.5)).foregroundStyle(palette.text)
                }
            }
        }
        if noteOpen {
            VStack(alignment: .leading, spacing: 8) {
                Eyebrow(text: "What should Claude change in the plan?")
                TextField("Keep the claims above the fold", text: $note, axis: .vertical)
                    .font(Tok.sans(15)).foregroundStyle(palette.head).lineLimit(1...5).focused($typing)
                    .padding(10)
                    .background(RoundedRectangle(cornerRadius: Tok.corner).fill(palette.isNight ? Tok.ink2 : Tok.paper))
                    .overlay(RoundedRectangle(cornerRadius: Tok.corner).stroke(palette.line, lineWidth: 1))
                HStack(spacing: 8) {
                    Button("Cancel") { noteOpen = false; note = ""; typing = false }
                        .buttonStyle(LoomButtonStyle(kind: .line, height: 50))
                    Button("Send back") { send(.keepPlanning(note: note)) }
                        .buttonStyle(LoomButtonStyle(kind: .fill, height: 50))
                        .disabled(note.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        } else {
            HStack(spacing: 8) {
                if steer {
                    Button("Keep planning") { noteOpen = true; typing = true }
                        .buttonStyle(LoomButtonStyle(kind: .line, height: 54))
                }
                Button {
                    let first = ask.planModes.first
                    send(.approvePlan(mode: planMode == nil || planMode == first ? nil : planMode))
                } label: { busyLabel("Approve plan") }
                    .buttonStyle(LoomButtonStyle(kind: .fill, height: 54))
            }
        }
    }

    private func busyLabel(_ title: LocalizedStringKey) -> some View {
        HStack(spacing: 8) {
            if code.sending.contains(ask.id) {
                WeaveIndicator(color: palette.onAccent, lineWidth: 1.4).frame(width: 22)
            }
            Text(title)
        }
    }
}

private struct QuestionAction: ViewModifier {
    let primary: Bool
    @Environment(\.palette) private var palette

    func body(content: Content) -> some View {
        if #available(iOS 26.0, *) {
            if primary {
                content.buttonStyle(.glassProminent).controlSize(.large)
                    .buttonSizing(.flexible).tint(palette.accent).foregroundStyle(palette.onAccent)
            } else {
                content.buttonStyle(.glass).controlSize(.large)
            }
        } else {
            content.buttonStyle(LoomButtonStyle(kind: primary ? .fill : .line, height: 54))
        }
    }
}

/// A folder the account has not trusted yet (CODE-ASK-7). Used by C2's New session; Ferry never answers Claude
/// Code's trust dialog itself.
struct CodeTrustCard: View {
    var accountName: String
    var folder: String
    /// The Mac's own sentence when a start was refused ("Personal has not trusted this folder yet. …").
    var message: String? = nil
    /// How this phone could answer Claude Code's question itself, when it cannot yet (lane new-session).
    var phoneWay: String? = nil
    var onClose: () -> Void
    @Environment(\.palette) private var palette

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Eyebrow(text: "Trust this folder")
                Spacer()
                CodeTag(text: accountName)
            }
            Text(verbatim: CodeWords.folderName(folder)).font(Tok.serif(25)).foregroundStyle(palette.head).padding(.top, 8)
            Text(verbatim: folder).font(.system(size: 12.5, design: .monospaced)).foregroundStyle(palette.text)
                .padding(.top, 4).environment(\.layoutDirection, .leftToRight)
            if let message {
                CodeNotice(icon: "lock", text: Text(verbatim: MacWords.local(message))).padding(.top, 16)
                if let phoneWay {
                    Text(verbatim: phoneWay).font(Tok.sans(13)).foregroundStyle(palette.text).padding(.top, 10)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Text("Nothing was started. Ferry never answers Claude Code's trust question for you.")
                    .font(Tok.sans(13)).foregroundStyle(palette.text).padding(.top, 10)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                CodeNotice(icon: "lock", text: Text("\(accountName) has not trusted this folder yet, so Claude Code would not start there. Trust it once at the Mac by running claude in this folder and answering its question. Ferry never answers it for you."))
                    .padding(.top, 16)
            }
            Spacer(minLength: 20)
            Button("Done", action: onClose).buttonStyle(LoomButtonStyle(kind: .line, height: 54))
        }
        .padding(20)
    }
}
