import AppKit
import IOKit.pwr_mgt
import Synchronization
import FerryKit

/// Carries out phone commands after `ControlSession` has checked permission, lock state and control.
final class CommandRouter: @unchecked Sendable {
    weak var core: HostCore?
    let keepAwake = KeepAwake()
    private let work = DispatchQueue(label: "ferry.host.commands", attributes: .concurrent)
    /// Running Shortcuts by session and request ID (request IDs are only unique within one session).
    private let running = Mutex<[String: Process]>([:])

    typealias Done = @Sendable (Result<ReplyValue, CommandFailure>) -> Void

    func run(_ env: CommandEnvelope, for session: ControlSession, done: @escaping Done) {
        guard let core else { return }
        let injector = core.injector
        switch env.command {
        // Media and sound
        case .media(let a):
            injector.queue.async {
                injector.systemKey(a == .playPause ? .play : a == .next ? .next : .previous)
                done(.success(.done))
            }
        case .getVolume:
            done(.success(.volume(Audio.currentVolume())))
        case .setVolume(let v):
            done(Audio.setVolume(v) ? .success(.volume(Audio.currentVolume())) : .failure(noVolume()))
        case .stepVolume(let up):
            let cur = Audio.currentVolume()
            guard let level = cur.level else { done(.failure(noVolume())); return }
            _ = Audio.setVolume(level + (up ? 0.0625 : -0.0625))
            done(.success(.volume(Audio.currentVolume())))
        case .setMuted(let m):
            done(Audio.setMuted(m) ? .success(.volume(Audio.currentVolume())) : .failure(noVolume()))
        case .listOutputDevices:
            done(.success(.outputDevices(Audio.outputDevices())))
        case .setOutputDevice(let id):
            done(Audio.setDefaultOutput(id) ? .success(.volume(Audio.currentVolume())) : .failure(CommandFailure(.failed, "Could not switch to that output.")))
        case .stepBrightness(let up):
            guard SystemInfo.hasBuiltInDisplay else {
                done(.failure(CommandFailure(.unsupported, "Brightness works on the built-in display only. This Mac's screen is not open.")))
                return
            }
            injector.queue.async { injector.systemKey(up ? .brightnessUp : .brightnessDown); done(.success(.done)) }
        case .nowPlaying:
            DispatchQueue.main.async { done(.success(.nowPlaying(NowPlayingReader.read()))) }

        // Apps
        case .listRunningApps:
            DispatchQueue.main.async { done(.success(.runningApps(Apps.running()))) }
        case .listInstalledApps:
            work.async { done(.success(.installedApps(Apps.installed()))) }
        case .activateApp(let id):
            DispatchQueue.main.async { done(Apps.activate(id) ? .success(.done) : .failure(CommandFailure(.notFound, "That app is not open."))) }
        case .hideApp(let id):
            DispatchQueue.main.async { done(Apps.hide(id) ? .success(.done) : .failure(CommandFailure(.notFound, "That app is not open."))) }
        case .quitApp(let id):
            DispatchQueue.main.async { done(Apps.quit(id, force: false) ? .success(.done) : .failure(CommandFailure(.notFound, "That app is not open."))) }
        case .forceQuitApp(let id):
            DispatchQueue.main.async { done(Apps.quit(id, force: true) ? .success(.done) : .failure(CommandFailure(.notFound, "That app is not open."))) }
        case .launchApp(let id):
            Apps.launch(id) { ok in done(ok ? .success(.done) : .failure(CommandFailure(.notFound, "That app is not installed."))) }
        case .appIcon(let id, let size):
            DispatchQueue.main.async {
                if let png = Apps.icon(id, size: min(max(size, 16), 256)) { done(.success(.icon(png))) }
                else { done(.failure(CommandFailure(.notFound, "No icon."))) }
            }
        case .openURL(let s):
            guard let url = URL(string: s), let scheme = url.scheme?.lowercased(), ["http", "https"].contains(scheme) else {
                done(.failure(CommandFailure(.notPermitted, "Only web links open from the phone.")))
                return
            }
            DispatchQueue.main.async { NSWorkspace.shared.open(url); done(.success(.done)) }

        // System
        case .power(let a):
            power(a, done: done)
        case .keepAwake(let on):
            keepAwake.set(on, reason: "phone:\(session.phone.id)")
            done(.success(.systemStatus(status())))
        case .systemStatus:
            done(.success(.systemStatus(status())))

        // Shortcuts
        case .listShortcuts:
            work.async { [self] in done(listShortcuts()) }
        case .runShortcut(let id, let input):
            // Keyed by the session's random 128-bit ID, which no other session shares or reuses.
            let key = "\(session.sessionToken.base64EncodedString()):\(env.id)"
            work.async { [self] in done(runShortcut(id, input: input, key: key)) }
        case .cancel(let requestID):
            let key = "\(session.sessionToken.base64EncodedString()):\(requestID)"
            running.withLock { $0[key]?.terminate() }
            done(.success(.done))

        // Clipboard
        case .pasteToMac(let item):
            DispatchQueue.main.async { Clipboard.write(item); done(.success(.done)) }
        case .copyFromMac:
            DispatchQueue.main.async { done(.success(.clipboard(Clipboard.read()))) }

        case .keyboardClosed, .setPasteApps:
            done(.success(.done))
        case .openBulk:
            done(.failure(CommandFailure(.failed, "Handled by the session.")))
        case .startScreen, .updateScreen, .stopScreen, .requestKeyframe:
            done(.failure(CommandFailure(.unsupported, "Screen arrives in a later build.")))
        case .takeOver:
            done(.success(.done))
        case .codeWatch, .codeAnswer, .codeRead, .codeFollow, .codeSay, .codePhoto, .codeInterrupt, .codeStop, .codeRemove, .codeNew, .codeFolders,
             .codeHistory, .codeResume, .codeTermOpen, .codeTermResize, .codeTermClose, .codeBringHere, .codeCommands, .codeControl, .codeWatchSession,
             .codePushRegister, .codeActivityRegister, .codeITerm, .codeCancelReply, .codeStartIn:
            done(.failure(CommandFailure(.failed, "Handled by the session.")))
        }
    }

    private func noVolume() -> CommandFailure {
        CommandFailure(.unsupported, "\(Audio.currentVolume().deviceName) has no volume control on the Mac. Use the device's own controls.")
    }

    func status() -> SystemStatus {
        let b = SystemInfo.battery()
        return SystemStatus(batteryPercent: b?.percent, charging: b?.charging, onPower: SystemInfo.onPower,
                            keepingAwake: keepAwake.isOn, osVersion: SystemInfo.osVersion, model: SystemInfo.model)
    }

    // MARK: Power (PRD SYS-1 to SYS-3)

    private func power(_ a: PowerAction, done: @escaping Done) {
        guard let core else { return }
        switch a {
        case .lock:
            core.injector.queue.async { core.injector.lockScreen() }
            // Report success only once the session reads as locked.
            work.asyncAfter(deadline: .now() + 1.5) {
                done(SessionStateMonitor.readLocked() ? .success(.done) : .failure(CommandFailure(.failed, "The Mac did not lock. Its lock shortcut may be changed or turned off.")))
            }
        case .displayOff:
            work.async { done(CommandRouter.exec("/usr/bin/pmset", ["displaysleepnow"]) == 0 ? .success(.done) : .failure(CommandFailure(.failed, "Could not turn the display off."))) }
        case .sleep:
            work.asyncAfter(deadline: .now() + 0.3) {
                let port = IOPMFindPowerManagement(mach_port_t(MACH_PORT_NULL))
                let r = IOPMSleepSystem(port)
                IOServiceClose(port)
                done(r == kIOReturnSuccess ? .success(.done) : .failure(CommandFailure(.failed, "The Mac refused to sleep.")))
            }
        case .restart, .shutDown:
            let verb = a == .restart ? "restart" : "shut down"
            DispatchQueue.main.async {
                let script = NSAppleScript(source: "tell application \"System Events\" to \(verb)")
                var error: NSDictionary?
                script?.executeAndReturnError(&error)
                if let error {
                    done(.failure(CommandFailure(.permissionMissing, "The Mac did not \(verb): \(error[NSAppleScript.errorMessage] ?? "Automation is not allowed"). An open document may also be waiting at the Mac.")))
                } else {
                    done(.success(.done))
                }
            }
        }
    }

    // MARK: Shortcuts (PRD SC-1)

    private func listShortcuts() -> Result<ReplyValue, CommandFailure> {
        let (code, out) = CommandRouter.run("/usr/bin/shortcuts", ["list", "--show-identifiers"], timeout: 20)
        guard code == 0 else { return .failure(CommandFailure(.failed, "Could not read the Shortcuts library.")) }
        let list = out.split(separator: "\n").compactMap { line -> ShortcutInfo? in
            let s = String(line)
            guard s.hasSuffix(")"), let open = s.range(of: " (", options: .backwards) else { return nil }
            let id = String(s[open.upperBound..<s.index(before: s.endIndex)])
            return ShortcutInfo(id: id, name: String(s[..<open.lowerBound]))
        }
        return .success(.shortcuts(list))
    }

    private func runShortcut(_ id: String, input: String?, key: String) -> Result<ReplyValue, CommandFailure> {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("ferry-shortcut-\(UUID().uuidString)")
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        var args = ["run", id, "--output-path", dir.appendingPathComponent("out.txt").path, "--output-type", "public.plain-text"]
        if let input {
            let inURL = dir.appendingPathComponent("in.txt")
            try? Data(String(input.prefix(100_000)).utf8).write(to: inURL)
            args += ["--input-path", inURL.path]
        }
        let (code, _) = CommandRouter.run("/usr/bin/shortcuts", args, timeout: 60, register: { [weak self] p in
            self?.running.withLock { $0[key] = p }
        })
        running.withLock { $0[key] = nil }
        if code == -2 { return .failure(CommandFailure(.timedOut, "The shortcut took longer than 60 seconds. It may be waiting for an answer on the Mac.")) }
        if code == 15 || code == -15 { return .failure(CommandFailure(.cancelled, "Stopped.")) }
        guard code == 0 else { return .failure(CommandFailure(.failed, "The shortcut stopped with an error.")) }
        let out = (try? String(contentsOf: dir.appendingPathComponent("out.txt"), encoding: .utf8)) ?? ""
        return .success(.shortcutOutput(String(out.prefix(20_000))))
    }

    // MARK: Processes

    @discardableResult
    static func exec(_ path: String, _ args: [String]) -> Int32 { run(path, args, timeout: 10).0 }

    /// Runs a tool with an argument array (never a shell string). Returns (-2, "") on timeout.
    static func run(_ path: String, _ args: [String], timeout: TimeInterval,
                    register: ((Process) -> Void)? = nil) -> (Int32, String) {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: path)
        p.arguments = args
        let pipe = Pipe()
        p.standardOutput = pipe
        p.standardError = Pipe()
        do { try p.run() } catch { return (-1, "") }
        register?(p)
        let deadline = Date().addingTimeInterval(timeout)
        var data = Data()
        let reader = DispatchQueue(label: "ferry.proc.read")
        let group = DispatchGroup()
        group.enter()
        let box = DataBox()
        reader.async {
            box.data = pipe.fileHandleForReading.readDataToEndOfFile()
            group.leave()
        }
        while p.isRunning, Date() < deadline { usleep(20_000) }
        if p.isRunning {
            p.terminate()
            _ = group.wait(timeout: .now() + 1)
            return (-2, "")
        }
        _ = group.wait(timeout: .now() + 2)
        data = box.data
        return (p.terminationStatus, String(decoding: data, as: UTF8.self))
    }
}

private final class DataBox: @unchecked Sendable { var data = Data() }
