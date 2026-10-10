import AppKit
import FerryKit

/// Running and installed apps (PRD APP-1, APP-2). Call from the main thread.
enum Apps {
    @MainActor static func running() -> [RunningApp] {
        let front = NSWorkspace.shared.frontmostApplication?.bundleIdentifier
        let windows = windowCounts()
        return NSWorkspace.shared.runningApplications
            .filter { $0.activationPolicy == .regular && $0.bundleIdentifier != nil }
            .map { app in
                RunningApp(bundleID: app.bundleIdentifier!, name: app.localizedName ?? app.bundleIdentifier!,
                           isFrontmost: app.bundleIdentifier == front, isHidden: app.isHidden,
                           windowCount: windows[app.processIdentifier] ?? 0)
            }
            .sorted { ($0.isFrontmost ? 0 : 1, $0.name) < ($1.isFrontmost ? 0 : 1, $1.name) }
    }

    /// On-screen window counts per process, from the window list (no Screen Recording needed for counts).
    private static func windowCounts() -> [pid_t: Int] {
        guard let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] else { return [:] }
        var out: [pid_t: Int] = [:]
        for w in list where (w[kCGWindowLayer as String] as? Int) == 0 {
            if let pid = w[kCGWindowOwnerPID as String] as? pid_t { out[pid, default: 0] += 1 }
        }
        return out
    }

    static func installed() -> [InstalledApp] {
        let fm = FileManager.default
        let roots = ["/Applications", "/System/Applications", "/System/Applications/Utilities",
                     NSHomeDirectory() + "/Applications", "/Applications/Utilities"]
        var seen = Set<String>()
        var out: [InstalledApp] = []
        for root in roots {
            guard let items = try? fm.contentsOfDirectory(atPath: root) else { continue }
            for item in items where item.hasSuffix(".app") {
                let path = root + "/" + item
                guard let bundle = Bundle(path: path), let id = bundle.bundleIdentifier, !seen.contains(id) else { continue }
                seen.insert(id)
                let name = (bundle.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String)
                    ?? (bundle.object(forInfoDictionaryKey: "CFBundleName") as? String)
                    ?? String(item.dropLast(4))
                out.append(InstalledApp(bundleID: id, name: name))
            }
        }
        return out.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    @MainActor private static func app(_ id: String) -> NSRunningApplication? {
        NSRunningApplication.runningApplications(withBundleIdentifier: id).first
    }

    @MainActor static func activate(_ id: String) -> Bool {
        guard let a = app(id) else { return false }
        a.unhide()
        return a.activate()
    }

    @MainActor static func hide(_ id: String) -> Bool { app(id)?.hide() ?? false }

    @MainActor static func quit(_ id: String, force: Bool) -> Bool {
        guard let a = app(id) else { return false }
        return force ? a.forceTerminate() : a.terminate()
    }

    static func launch(_ id: String, done: @escaping @Sendable (Bool) -> Void) {
        guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: id) else { done(false); return }
        let config = NSWorkspace.OpenConfiguration()
        config.activates = true
        NSWorkspace.shared.openApplication(at: url, configuration: config) { app, error in done(app != nil && error == nil) }
    }

    @MainActor static func icon(_ id: String, size: Int) -> Data? {
        guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: id) else { return nil }
        let image = NSWorkspace.shared.icon(forFile: url.path)
        let px = size * 2
        guard let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: px, pixelsHigh: px, bitsPerSample: 8,
                                         samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
                                         bytesPerRow: 0, bitsPerPixel: 0) else { return nil }
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
        image.draw(in: NSRect(x: 0, y: 0, width: px, height: px))
        NSGraphicsContext.restoreGraphicsState()
        return rep.representation(using: .png, properties: [:])
    }
}

/// The phone's clipboard to the Mac and back (PRD CLIP-1, CLIP-2). Call from the main thread.
enum Clipboard {
    @MainActor static func write(_ item: ClipboardItem) {
        let pb = NSPasteboard.general
        pb.clearContents()
        switch item {
        case .text(let s): pb.setString(s, forType: .string)
        case .url(let s):
            pb.setString(s, forType: .URL)
            pb.setString(s, forType: .string)
        case .png(let d): pb.setData(d, forType: .png)
        }
    }

    /// Everything here fits one control reply (256 KB as JSON): text is capped and images are scaled down.
    static let maxImageBytes = 170_000

    @MainActor static func read() -> ClipboardItem? {
        let pb = NSPasteboard.general
        if let s = pb.string(forType: .URL), s.count < 8192 { return .url(s) }
        if let s = pb.string(forType: .string) { return .text(String(s.prefix(60_000))) }
        if let image = NSImage(pasteboard: pb), let fitted = fit(image) { return .png(fitted) }
        return nil
    }

    /// PNG if it is small enough, else a JPEG scaled down until it fits.
    @MainActor static func fit(_ image: NSImage) -> Data? {
        guard let cg = image.cgImage(forProposedRect: nil, context: nil, hints: nil) else { return nil }
        var rep = NSBitmapImageRep(cgImage: cg)
        if let png = rep.representation(using: .png, properties: [:]), png.count <= maxImageBytes { return png }
        var side = CGFloat(max(cg.width, cg.height))
        while side > 64 {
            side = min(side * 0.75, 1600)
            let scale = side / CGFloat(max(cg.width, cg.height))
            let w = max(1, Int(CGFloat(cg.width) * scale)), h = max(1, Int(CGFloat(cg.height) * scale))
            guard let ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0,
                                      space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
            ctx.interpolationQuality = .high
            ctx.draw(cg, in: CGRect(x: 0, y: 0, width: w, height: h))
            guard let small = ctx.makeImage() else { return nil }
            rep = NSBitmapImageRep(cgImage: small)
            if let jpg = rep.representation(using: .jpeg, properties: [.compressionFactor: 0.8]), jpg.count <= maxImageBytes { return jpg }
        }
        return nil
    }
}

/// Now Playing for Music and Spotify through their scripting support (PRD MED-5).
enum NowPlayingReader {
    static func read() -> NowPlaying? {
        for (bundle, name) in [("com.spotify.client", "Spotify"), ("com.apple.Music", "Music")] {
            guard !NSRunningApplication.runningApplications(withBundleIdentifier: bundle).isEmpty else { continue }
            let src = """
            tell application "\(name)"
              if player state is playing or player state is paused then
                return (name of current track) & "\\n" & (artist of current track) & "\\n" & (player state as string)
              end if
            end tell
            """
            var error: NSDictionary?
            guard let out = NSAppleScript(source: src)?.executeAndReturnError(&error).stringValue, error == nil else { continue }
            let parts = out.components(separatedBy: "\n")
            guard parts.count >= 3 else { continue }
            return NowPlaying(app: name, title: parts[0], artist: parts[1], isPlaying: parts[2] == "playing", artwork: nil)
        }
        return nil
    }
}
