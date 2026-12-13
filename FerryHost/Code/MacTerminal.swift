import AppKit
import Foundation

/// Answer at the Mac (lane new-session, CODE-ASK-7): the owner's launch run in a new window of his own terminal, on his
/// click in Ferry Host's menu, so Claude Code asks him there; Ferry never answers it. iTerm when it runs (a new window of
/// his default profile through Ferry's iTerm channel, the line passed as a parameter, never as script source);
/// otherwise a one-off `.command` file that Terminal opens. Tests never click it (it opens a window on his screen).
enum MacTerminal {
    /// Nil when the window opened; else why not, in words.
    static func open(typing line: String) -> String? {
        if ITermChannel.isRunning {
            switch ITermWriter.shared.channel.openWindow(typing: line) {
            case .success: return nil
            case .failure(let f): HostLog.write("code answer at the Mac: iTerm said \(f); Terminal instead")
            }
        }
        let dir = HookInstaller.support.appendingPathComponent("answer", isDirectory: true)
        let fm = FileManager.default
        try? fm.createDirectory(at: dir, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
        // Yesterday's files are no longer needed.
        for old in (try? fm.contentsOfDirectory(at: dir, includingPropertiesForKeys: [.contentModificationDateKey])) ?? [] {
            if let d = try? old.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate, Date().timeIntervalSince(d) > 86_400 {
                try? fm.removeItem(at: old)
            }
        }
        let file = dir.appendingPathComponent("answer-\(Int(Date().timeIntervalSince1970)).command")
        do {
            try Data(("#!/bin/zsh\n" + line + "\n").utf8).write(to: file, options: .atomic)
            try fm.setAttributes([.posixPermissions: 0o700], ofItemAtPath: file.path)
        } catch {
            return "Could not prepare the terminal window: \(error.localizedDescription)"
        }
        return NSWorkspace.shared.open(file) ? nil : "Could not open Terminal on the Mac."
    }
}
