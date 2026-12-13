import AppKit
import SwiftUI
import FerryKit

/// Debug-only automation for test runs: opens pairing and answers the Allow sheet without clicks.
/// Compiled only into Debug builds, and active only when Ferry Host starts with FERRY_TEST_HOOKS=1.
enum TestHooks {
    @MainActor static func install() {
        #if DEBUG
        guard ProcessInfo.processInfo.environment["FERRY_TEST_HOOKS"] == "1" else { return }
        HostLog.write("test hooks on")
        DistributedNotificationCenter.default().addObserver(forName: .init("com.hatim.ferry.host.test"), object: nil, queue: .main) { note in
            let command = (note.object as? String) ?? ""
            MainActor.assumeIsolated {
                let host = HostController.shared
                switch command {
                case "pair":
                    host.openPairing()
                case "allow-all":
                    host.decide(allow: true, permissions: .all)
                case "allow-default":
                    host.decide(allow: true, permissions: .defaults)
                case "decline":
                    host.decide(allow: false, permissions: [])
                case "pause":
                    host.togglePause()
                case "stop":
                    host.stopSessions()
                case let c where c.hasPrefix("render-menu:"):
                    // Lane new-session: the menu drawn offscreen to a PNG (the Answer at the Mac rows), no window.
                    let target = URL(fileURLWithPath: String(c.dropFirst(12)))
                    host.codeMac = host.core?.code.macView()
                    let r = ImageRenderer(content: MenuView().environment(host))
                    r.scale = 2
                    if let img = r.nsImage, let tiff = img.tiffRepresentation, let rep = NSBitmapImageRep(data: tiff),
                       let png = rep.representation(using: .png, properties: [:]) {
                        try? png.write(to: target)
                        HostLog.write("test rendered the menu to \(target.path)")
                    }
                case let c where c.hasPrefix("render-settings:"):
                    // Lane c4: Settings drawn offscreen to a PNG, so no window opens on the owner's screen.
                    // `render-settings:code:<png>` draws the Claude Code section instead (lane rest: the progress tool row),
                    // after reading Claude Code as Settings does when it opens.
                    let code = c.dropFirst(16).hasPrefix("code:")
                    let target = URL(fileURLWithPath: String(c.dropFirst(code ? 21 : 16)))
                    if code { host.refreshCode() }
                    DispatchQueue.main.asyncAfter(deadline: .now() + (code ? 4 : 0)) {
                        MainActor.assumeIsolated {
                            // The section exactly as Settings lays it out (its scroll view would clip an offscreen render).
                            let content = code ? AnyView(CodeSettingsSection(previewFile: .constant(nil)).environment(host))
                                               : AnyView(CodeHistorySection().environment(host))
                            let r = ImageRenderer(content: content.padding(40).frame(width: 680).background(Tok.paper))
                            r.scale = 2
                            if let img = r.nsImage, let tiff = img.tiffRepresentation, let rep = NSBitmapImageRep(data: tiff),
                               let png = rep.representation(using: .png, properties: [:]) {
                                try? png.write(to: target)
                                HostLog.write("test rendered settings to \(target.path)")
                            }
                        }
                    }
                default:
                    if !code(command) { HostLog.write("test hook unknown: \(command)") }
                }
            }
        }
        #endif
    }

    /// Ferry Code test hooks (PRD-code section 13): connect hooks to a test settings file, answer as a test phone.
    /// `code-connect:<settings path>`, `code-remove:<settings path>`, `code-answer:<CodeAnswer JSON>`.
    @MainActor private static func code(_ command: String) -> Bool {
        #if DEBUG
        guard let core = HostController.shared.core else { return false }
        if command.hasPrefix("code-connect:") {
            do { try core.code.connect(file: URL(fileURLWithPath: String(command.dropFirst(13)))); HostLog.write("test code connected") }
            catch { HostLog.write("test code connect failed: \(error.localizedDescription)") }
            return true
        }
        if command.hasPrefix("code-remove:") {
            do { try core.code.remove(file: URL(fileURLWithPath: String(command.dropFirst(12)))); HostLog.write("test code removed") }
            catch { HostLog.write("test code remove failed: \(error.localizedDescription)") }
            return true
        }
        // `code-grant:<phone name>:answer,steer,terminal,locked` sets that phone's Claude Code switches.
        if command.hasPrefix("code-grant:") {
            // An empty list turns every switch off (`code-grant:<name>:`), so the empty part must be kept.
            let parts = command.dropFirst(11).split(separator: ":", maxSplits: 1, omittingEmptySubsequences: false).map(String.init)
            guard parts.count == 2 else { return true }
            let words = Set(parts[1].split(separator: ","))
            var want: Permissions = []
            if words.contains("answer") { want.insert(.codeAnswer) }
            if words.contains("steer") { want.insert(.codeSteer) }
            if words.contains("terminal") { want.insert(.codeTerminal) }
            if words.contains("locked") { want.insert(.codeWhileLocked) }
            if words.contains("codex") { want.insert(.codexRead) }
            if words.contains("reply") { want.insert(.codexReply) }
            let host = HostController.shared
            for phone in host.phones where phone.name == parts[0] {
                for flag in [Permissions.codeAnswer, .codeSteer, .codeTerminal, .codeWhileLocked, .codexRead, .codexReply] {
                    host.setPermission(phone, flag, on: want.contains(flag))
                }
                HostLog.write("test code grant \(phone.name): \(parts[1])")
            }
            return true
        }
        if c2(command, core: core) { return true }
        if c3(command, core: core) { return true }
        if command.hasPrefix("code-answer:") {
            guard let a = try? JSONDecoder().decode(CodeAnswer.self, from: Data(command.dropFirst(12).utf8)) else {
                HostLog.write("test code answer: bad JSON")
                return true
            }
            DispatchQueue.global().async {
                let r = core.code.answer(a, from: .init(phoneName: "Test", permissions: Permissions.code, macLocked: false))
                HostLog.write("test code answer \(a.askID.prefix(8)): \(r)")
            }
            return true
        }
        #endif
        return false
    }

    /// Ferry Code C2 test hooks (PRD-code section 12, C2): the same service calls a phone's commands reach.
    /// `code-new:<CodeNewSession>`, `code-say:<CodeSay>`, `code-interrupt:<CodeSessionRef>`, `code-stop:<ref>`,
    /// `code-read:<ref>` (or `{"ref":…,"before":…,"limit":…}`), `code-follow:<ref>`, `code-unfollow`,
    /// `code-folders:<account>`, `code-history:<account>`, `code-resume:<ref>`. Each result goes to the host log and
    /// to `test-code-c2.json`; followed entries to `test-code-c2-follow.jsonl`.
    @MainActor private static func c2(_ command: String, core: HostCore) -> Bool {
        #if DEBUG
        guard let colon = command.firstIndex(of: ":") ?? (command == "code-unfollow" ? command.endIndex : nil) else { return false }
        let hook = String(command[..<colon])
        let arg = colon < command.endIndex ? String(command[command.index(after: colon)...]) : ""
        let service = core.code
        func decode<T: Decodable>(_ type: T.Type) -> T? {
            guard let v = try? JSONDecoder().decode(type, from: Data(arg.utf8)) else {
                HostLog.write("test \(hook): bad JSON")
                return nil
            }
            return v
        }
        let record: @Sendable (Result<ReplyValue, CommandFailure>) -> Void = { C2Test.record(hook, arg, $0) }
        switch hook {
        case "code-new":
            guard let n = decode(CodeNewSession.self) else { return true }
            service.start(n, done: record)
        case "code-say":
            guard let s = decode(CodeSay.self) else { return true }
            service.say(s, done: record)
        case "code-photo":
            // `code-photo:{"id":"<uuid>","file":"<jpeg path>"}`: kept as a phone's `codePhoto` is (spike S14).
            struct PhotoArg: Decodable { var id: String; var file: String }
            guard let p = decode(PhotoArg.self) else { return true }
            guard let d = FileManager.default.contents(atPath: p.file) else { record(.failure(CommandFailure(.notFound, "no such file"))); return true }
            let f = CodePhotos.save(CodePhoto(session: CodeSessionRef(account: "", sessionID: ""), id: p.id, jpeg: d))
            record(f.map { .failure($0) } ?? .success(.done))
        case "code-say-as":
            // `code-say-as:<phone name>|<CodeSay>`: as a phone's reply, with that phone's Steer and the lock checked
            // again before it is typed (review rest R2).
            guard let bar = arg.firstIndex(of: "|"),
                  let s = try? JSONDecoder().decode(CodeSay.self, from: Data(arg[arg.index(after: bar)...].utf8)),
                  let phone = HostController.shared.phones.first(where: { $0.name == String(arg[..<bar]) }) else {
                HostLog.write("test code-say-as: bad argument")
                return true
            }
            let phoneID = phone.id
            service.say(s, allowed: { core.codeSteerRefusal(phoneID: phoneID) }, done: record)
        case "code-interrupt":
            guard let r = decode(CodeSessionRef.self) else { return true }
            service.interrupt(r, done: record)
        case "code-stop":
            guard let r = decode(CodeSessionRef.self) else { return true }
            service.stop(r, done: record)
        case "code-resume":
            guard let r = decode(CodeSessionRef.self) else { return true }
            service.resume(r, done: record)
        case "code-read":
            struct Page: Decodable { var ref: CodeSessionRef; var before: String?; var limit: Int? }
            let page = (try? JSONDecoder().decode(Page.self, from: Data(arg.utf8)))
                ?? (try? JSONDecoder().decode(CodeSessionRef.self, from: Data(arg.utf8))).map { Page(ref: $0, before: nil, limit: nil) }
            guard let page else { HostLog.write("test code-read: bad JSON"); return true }
            DispatchQueue.global().async { record(service.read(page.ref, before: page.before, limit: page.limit ?? 200)) }
        case "code-follow":
            guard let r = decode(CodeSessionRef.self) else { return true }
            let ok = service.follow(r, for: ObjectIdentifier(C2Test.follower)) { C2Test.followed($0) }
            record(ok ? .success(.done) : .failure(CommandFailure(.notFound, "unknown account")))
        case "code-unfollow":
            service.follow(nil, for: ObjectIdentifier(C2Test.follower)) { _ in }
            record(.success(.done))
        case "code-folders":
            DispatchQueue.global().async { record(service.folders(arg)) }
        case "code-history":
            DispatchQueue.global().async { record(service.history(arg, query: nil)) }
        // Lane rest: `code-bring:<ref>`, `code-commands:<ref>`, `code-control:<CodeControl>`.
        case "code-bring":
            guard let r = decode(CodeSessionRef.self) else { return true }
            service.bringHere(r, done: record)
        case "code-commands":
            guard let r = decode(CodeSessionRef.self) else { return true }
            DispatchQueue.global().async { record(service.commands(r)) }
        case "code-control":
            guard let c = decode(CodeControl.self) else { return true }
            service.control(c, done: record)
        case "code-watch":
            guard let r = decode(CodeSessionRef.self) else { return true }
            service.watchSession(r, true)
            record(.success(.done))
        // Lane tty: `code-iterm:<CodeITermAction>` (Type at the Mac's select, Cancel), and
        // `code-tty-typing:<seconds>`, which makes gate 4 read the owner as typing for that long, so the check never
        // fakes his keyboard (0 ends it).
        case "code-iterm":
            guard let a = decode(CodeITermAction.self) else { return true }
            service.iTerm(a, done: record)
        case "code-tty-vim":
            ITermWriter.testVimAccount = arg.isEmpty ? nil : arg
            record(.success(.done))
        case "code-tty-typing":
            let secs = Double(arg) ?? 0
            ITermWriter.testTyping = secs > 0 ? Date().addingTimeInterval(secs) : nil
            record(.success(.done))
        // `code-tty-broadcast:<tty>`: the window holding that session counts as one where Ferry's text showed up in
        // another session just now (Broadcast Input, review F7); empty clears every window.
        case "code-tty-broadcast":
            DispatchQueue.global().async {
                record(ITermWriter.shared.testBroadcast(tty: arg) ? .success(.done)
                       : .failure(CommandFailure(.notFound, "No iTerm session on that tty.")))
            }
        default:
            return false
        }
        return true
        #else
        return false
        #endif
    }

    /// Ferry Code C3 test hooks (PRD-code section 12, C3): the terminal a phone's `codeTermOpen` reaches, driven from a
    /// script. `code-term-open:<CodeTermOpen>`, `code-term-input:<base64>`, `code-term-resize:<cols>x<rows>`,
    /// `code-term-close`. Output is appended to `test-code-term.bin`; events go to the host log.
    @MainActor private static func c3(_ command: String, core: HostCore) -> Bool {
        #if DEBUG
        let hook = command.split(separator: ":", maxSplits: 1).first.map(String.init) ?? command
        let arg = command.count > hook.count + 1 ? String(command.dropFirst(hook.count + 1)) : ""
        switch hook {
        case "code-term-open":
            guard let o = try? JSONDecoder().decode(CodeTermOpen.self, from: Data(arg.utf8)) else { HostLog.write("test code-term-open: bad JSON"); return true }
            C3Test.terminal?.close()
            C3Test.terminal = nil
            try? Data().write(to: C3Test.file)
            core.code.openTerminal(o, id: 9000, output: { C3Test.append($0) }, ended: { HostLog.write("test code-term ended: \($0)") }) { r in
                DispatchQueue.main.async {
                    switch r {
                    case .success(let t): C3Test.terminal = t; HostLog.write("test code-term-open: opened bg=\(t.backgroundID) pid=\(t.pid)")
                    case .failure(let f): HostLog.write("test code-term-open: failed \(f.kind): \(f.message)")
                    }
                }
            }
        case "code-term-input":
            guard let d = Data(base64Encoded: arg) else { return true }
            C3Test.terminal?.write(d)
        case "code-term-resize":
            let n = arg.split(separator: "x").compactMap { Int($0) }
            if n.count == 2 { C3Test.terminal?.resize(CodeTermSize(cols: n[0], rows: n[1])) }
        case "code-term-close":
            C3Test.terminal?.close()
            C3Test.terminal = nil
            HostLog.write("test code-term-close")
        default:
            return false
        }
        return true
        #else
        return false
        #endif
    }

    /// Debug builds log the pairing link so the simulator (which has no camera) can open it.
    static func logInvite(_ url: URL) {
        #if DEBUG
        if ProcessInfo.processInfo.environment["FERRY_TEST_HOOKS"] == "1" { HostLog.write("invite \(url.absoluteString)") }
        #endif
    }
}

#if DEBUG
/// The C3 test hooks' one terminal and its output file (Debug, FERRY_TEST_HOOKS=1 only).
@MainActor enum C3Test {
    static var terminal: PhoneTerminal?
    nonisolated static var file: URL { HookInstaller.support.appendingPathComponent("test-code-term.bin") }
    nonisolated static func append(_ d: Data) {
        if let h = try? FileHandle(forWritingTo: file) {
            h.seekToEndOfFile()
            h.write(d)
            try? h.close()
        }
    }
}

/// Where the C2 test hooks write their results for `spikes/code-c2/c2.py` (Debug, FERRY_TEST_HOOKS=1 only).
enum C2Test {
    private static let lock = NSLock()
    nonisolated(unsafe) private static var seq = 0
    static var file: URL { HookInstaller.support.appendingPathComponent("test-code-c2.json") }
    static var followFile: URL { HookInstaller.support.appendingPathComponent("test-code-c2-follow.jsonl") }
    /// The test phone's identity for `code-follow`.
    final class Follower: Sendable {}
    static let follower = Follower()

    static func record(_ hook: String, _ input: String, _ r: Result<ReplyValue, CommandFailure>) {
        lock.lock()
        defer { lock.unlock() }
        seq += 1
        let reply = (try? WireJSON.encode(Reply(id: UInt32(seq), result: r))).flatMap { try? JSONSerialization.jsonObject(with: $0) } ?? [:]
        var list = (try? Data(contentsOf: file)).flatMap { try? JSONSerialization.jsonObject(with: $0) as? [[String: Any]] } ?? []
        list.append(["hook": hook, "seq": seq, "at": Date().timeIntervalSince1970, "input": String(input.prefix(2000)), "reply": reply])
        if list.count > 200 { list.removeFirst(list.count - 200) }
        if let d = try? JSONSerialization.data(withJSONObject: list, options: [.prettyPrinted, .sortedKeys]) { try? d.write(to: file, options: .atomic) }
        let said: String
        switch r {
        case .success(let v):
            switch v {
            case .codeSaid(let o): said = "said \(o.rawValue)"
            case .codeStarted(let s): said = "started \(s.session.sessionID) bg=\(s.backgroundID ?? "-") mode=\(s.permissionMode ?? "-")"
            case .codeConversation(let c): said = "conversation \(c.entries.count) entries hasMore=\(c.hasMore)"
            case .codeFolders(let f): said = "folders \(f.count)"
            case .codeHistory(let h): said = "history \(h.count)"
            default: said = "done"
            }
        case .failure(let f): said = "failed \(f.kind): \(f.message)"
        }
        HostLog.write("test \(hook) #\(seq): \(said)")
    }

    static func followed(_ delta: CodeEntriesDelta) {
        lock.lock()
        defer { lock.unlock() }
        guard let d = try? WireJSON.encode(delta), let obj = try? JSONSerialization.jsonObject(with: d),
              let line = try? JSONSerialization.data(withJSONObject: ["at": Date().timeIntervalSince1970, "delta": obj]) else { return }
        if let h = try? FileHandle(forWritingTo: followFile) {
            h.seekToEndOfFile()
            h.write(line + Data([0x0A]))
            try? h.close()
        } else {
            try? (line + Data([0x0A])).write(to: followFile)
        }
    }
}
#endif
