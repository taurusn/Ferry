import Foundation
import ImageIO
import FerryKit

/// Photos from the phone for a Code reply (lane threads 2026-11-14, spike S14). Each one is checked, kept in an
/// owner-only folder outside any project (`~/Library/Application Support/Ferry Host/photos`, 700, files 600), and its
/// path is pasted into the session, which attaches the picture. Claude Code copies the bytes into the transcript, so
/// the file is only needed while the reply goes out and while Claude might still open it by its path: photos older than
/// `CodePhoto.keepPasted` are removed (at launch, every 15 minutes, per photo and per reply); a photo whose reply was
/// never sent goes within an hour; a reply that fails before any paste removes its photos at once.
enum CodePhotos {
    static let maxPixels = 4096

    private static let lock = NSLock()
    /// Photos a reply has pasted, by id; the rest are unsent (kept in memory: after a restart every photo counts as sent).
    nonisolated(unsafe) private static var pasted: Set<String> = []
    nonisolated(unsafe) private static var loaded = Date.distantPast

    static var folder: URL { HookInstaller.support.appendingPathComponent("photos", isDirectory: true) }

    nonisolated(unsafe) private static var timer: DispatchSourceTimer?

    /// Sweeps every 15 minutes while Ferry Host runs, so the keep limits hold on a Mac where Ferry Host stays
    /// up for weeks (review F5); also at launch, per photo and per reply.
    static func startSweeping() {
        lock.lock()
        defer { lock.unlock() }
        guard timer == nil else { return }
        let t = DispatchSource.makeTimerSource(queue: .global(qos: .utility))
        t.schedule(deadline: .now(), repeating: 15 * 60, leeway: .seconds(60))
        t.setEventHandler { sweep() }
        timer = t
        t.resume()
    }

    /// Where photo `id` is, if it is here.
    static func url(_ id: String) -> URL? {
        guard CodePhoto.validID(id) else { return nil }
        let u = folder.appendingPathComponent(id.lowercased() + ".jpg")
        return FileManager.default.fileExists(atPath: u.path) ? u : nil
    }

    /// Checks and keeps one photo; nil when it is kept, else why not.
    static func save(_ p: CodePhoto) -> CommandFailure? {
        guard CodePhoto.validID(p.id) else { return CommandFailure(.failed, "That photo has no valid name.") }
        guard p.jpeg.count <= CodePhoto.maxBytes else {
            return CommandFailure(.failed, "That photo is too large. Ferry makes photos smaller before sending; update Ferry on the iPhone.")
        }
        guard CodePhoto.looksLikeJPEG(p.jpeg), let src = CGImageSourceCreateWithData(p.jpeg as CFData, nil),
              CGImageSourceGetCount(src) == 1,
              let props = CGImageSourceCopyPropertiesAtIndex(src, 0, nil) as? [CFString: Any],
              let w = props[kCGImagePropertyPixelWidth] as? Int, let h = props[kCGImagePropertyPixelHeight] as? Int,
              w > 0, h > 0, w <= maxPixels, h <= maxPixels else {
            return CommandFailure(.failed, "That photo could not be read as a picture.")
        }
        let fm = FileManager.default
        do {
            try fm.createDirectory(at: folder, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
            try fm.setAttributes([.posixPermissions: 0o700], ofItemAtPath: folder.path)
        } catch {
            return CommandFailure(.failed, "Ferry Host could not keep the photo on the Mac.")
        }
        sweep()
        let dest = folder.appendingPathComponent(p.id.lowercased() + ".jpg")
        let temp = folder.appendingPathComponent(".\(UUID().uuidString).partial")
        guard fm.createFile(atPath: temp.path, contents: p.jpeg, attributes: [.posixPermissions: 0o600]) else {
            return CommandFailure(.failed, "Ferry Host could not keep the photo on the Mac.")
        }
        do {
            if fm.fileExists(atPath: dest.path) { try fm.removeItem(at: dest) }
            try fm.moveItem(at: temp, to: dest)
        } catch {
            try? fm.removeItem(at: temp)
            return CommandFailure(.failed, "Ferry Host could not keep the photo on the Mac.")
        }
        HostLog.write("code photo kept (\(p.jpeg.count) bytes, \(w)x\(h))")
        return nil
    }

    /// A reply pasted these: they now live as long as `CodePhoto.keepPasted`.
    static func markPasted(_ ids: [String]) {
        lock.lock()
        pasted.formUnion(ids.map { $0.lowercased() })
        lock.unlock()
    }

    /// A reply failed before anything was pasted: its photos go now.
    static func discard(_ ids: [String]) {
        for id in ids { if let u = url(id) { try? FileManager.default.removeItem(at: u) } }
    }

    /// Removes photos past their limit (`CodePhoto.keepLimit`): pasted, unsent, and stray partial files. Cheap.
    static func sweep(now: Date = Date()) {
        let fm = FileManager.default
        guard let names = try? fm.contentsOfDirectory(atPath: folder.path) else { return }
        lock.lock()
        if loaded == .distantPast {
            // After a restart nobody knows which were pasted: every photo already here counts as sent.
            pasted.formUnion(names.filter { $0.hasSuffix(".jpg") }.map { String($0.dropLast(4)) })
            loaded = now
        }
        let sent = pasted
        lock.unlock()
        var removed = 0
        for name in names {
            let u = folder.appendingPathComponent(name)
            guard let made = (try? fm.attributesOfItem(atPath: u.path))?[.modificationDate] as? Date else { continue }
            let age = now.timeIntervalSince(made)
            if age > CodePhoto.keepLimit(name, pasted: sent), (try? fm.removeItem(at: u)) != nil { removed += 1 }
        }
        if removed > 0 { HostLog.write("code photos: removed \(removed) past their time") }
    }
}
