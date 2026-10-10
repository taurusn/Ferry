import CryptoKit
import Foundation
import Synchronization
import FerryKit

/// Writes files from the phone into ~/Downloads (PRD FILE-1): names sanitised, never overwriting, marked as
/// downloaded from elsewhere, size-capped, and checked against the phone's SHA-256 before they appear.
final class FileReceiver: @unchecked Sendable {
    /// The size cap from Ferry Host's settings (default 2 GB, PRD FILE-1).
    static var maxSize: UInt64 {
        let v = UserDefaults.standard.integer(forKey: "maxFileSizeMB")
        return UInt64(v > 0 ? v : 2048) * 1_048_576
    }
    static let maxConcurrent = 4
    static let maxQueuedBytes = 16 * 1_048_576
    static let maxQueuedMessages = 2048
    /// What a message without file bytes counts for in the queue.
    static let messageOverhead = 512

    private struct Incoming {
        var name: String
        var size: UInt64
        var received: UInt64 = 0
        var handle: FileHandle
        var temp: URL
        var hash = SHA256()
    }

    private let queue = DispatchQueue(label: "ferry.host.files")
    private var files: [UInt32: Incoming] = [:]
    /// Messages and bytes handed in but not yet handled; a phone that ignores progress messages, or floods
    /// offers and cancels, hits this and is cut off.
    private let queued = Mutex((bytes: 0, messages: 0))
    /// Set the moment the channel is abandoned (lock, revoke, close), before queued work runs. A file is moved
    /// into Downloads only under this lock while it is still false, so nothing appears after a lock.
    private let abandoned = Mutex(false)
    private let phoneName: String
    private let reply: @Sendable (BulkMessage) -> Void

    init(phoneName: String, reply: @escaping @Sendable (BulkMessage) -> Void) {
        self.phoneName = phoneName
        self.reply = reply
    }

    private var downloads: URL { FileManager.default.urls(for: .downloadsDirectory, in: .userDomainMask)[0] }

    /// Takes one message; returns false when the phone broke the rules and the channel should close.
    func handle(_ m: BulkMessage) -> Bool {
        guard !abandoned.withLock({ $0 }) else { return false }
        var bytes = FileReceiver.messageOverhead
        switch m {
        case let .chunk(_, _, data): bytes += data.count
        case let .offer(_, _, name): bytes += name.utf8.count
        default: break
        }
        let ok = queued.withLock { q -> Bool in
            guard q.bytes + bytes <= FileReceiver.maxQueuedBytes, q.messages < FileReceiver.maxQueuedMessages else { return false }
            q.bytes += bytes
            q.messages += 1
            return true
        }
        guard ok else { return false }
        let counted = bytes
        queue.async { [self] in
            defer { queued.withLock { $0.bytes -= counted; $0.messages -= 1 } }
            guard !abandoned.withLock({ $0 }) else { return }
            switch m {
            case let .offer(id, size, name):
                guard files[id] == nil else { reply(.failed(id: id, message: "That file is already on its way.")); return }
                guard files.count < FileReceiver.maxConcurrent else { reply(.failed(id: id, message: "Too many files at once. Send fewer.")); return }
                guard size <= FileReceiver.maxSize else {
                    reply(.failed(id: id, message: "Files over \(FileReceiver.maxSize / 1_048_576) MB do not go across. Change the limit in Ferry Host's settings."))
                    return
                }
                let values = try? downloads.resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey])
                if let free = values?.volumeAvailableCapacityForImportantUsage, UInt64(free) < size + 100_000_000 {
                    reply(.failed(id: id, message: "The Mac does not have room for this file."))
                    return
                }
                let temp = downloads.appendingPathComponent(".ferry-\(UUID().uuidString).partial")
                guard FileManager.default.createFile(atPath: temp.path, contents: nil),
                      let h = try? FileHandle(forWritingTo: temp) else {
                    reply(.failed(id: id, message: "Could not write to Downloads."))
                    return
                }
                files[id] = Incoming(name: BulkMessage.safeName(name), size: size, handle: h, temp: temp)
            case let .chunk(id, offset, data):
                guard var f = files[id], offset == f.received, f.received + UInt64(data.count) <= f.size else {
                    fail(id, "The file arrived out of order.")
                    return
                }
                f.handle.write(data)
                f.hash.update(data: data)
                let before = f.received
                f.received += UInt64(data.count)
                files[id] = f
                if f.received / 1_048_576 != before / 1_048_576 { reply(.progress(id: id, received: f.received)) }
            case let .done(id, sha):
                guard let f = files.removeValue(forKey: id) else { return }
                try? f.handle.close()
                let digest = Data(f.hash.finalize())
                guard f.received == f.size, digest == sha else {
                    try? FileManager.default.removeItem(at: f.temp)
                    reply(.failed(id: id, message: "The file was damaged on the way. Send it again."))
                    return
                }
                let final = uniqueURL(for: f.name)
                do {
                    // Mark it before it appears under its real name; an unmarked file never shows up.
                    guard FileReceiver.quarantine(f.temp, from: phoneName) else {
                        try? FileManager.default.removeItem(at: f.temp)
                        reply(.failed(id: id, message: "Could not mark the file as downloaded. It was not saved."))
                        return
                    }
                    let moved = try abandoned.withLock { gone -> Bool in
                        guard !gone else { return false }
                        try FileManager.default.moveItem(at: f.temp, to: final)
                        return true
                    }
                    guard moved else {
                        try? FileManager.default.removeItem(at: f.temp)
                        return
                    }
                    reply(.saved(id: id, name: final.lastPathComponent))
                    HostLog.write("file saved \(final.lastPathComponent) (\(f.size) bytes)")
                } catch {
                    try? FileManager.default.removeItem(at: f.temp)
                    reply(.failed(id: id, message: "Could not save the file."))
                }
            case let .cancel(id):
                fail(id, nil)
            case .saved, .failed, .progress, .ready:
                break
            }
        }
        return true
    }

    /// Stops at once: no queued chunk or done is handled after this, and partial files are removed.
    func abandon() {
        abandoned.withLock { $0 = true }
        queue.async { [self] in
            for (id, _) in files { fail(id, nil) }
        }
    }

    private func fail(_ id: UInt32, _ message: String?) {
        if let f = files.removeValue(forKey: id) {
            try? f.handle.close()
            try? FileManager.default.removeItem(at: f.temp)
        }
        if let message { reply(.failed(id: id, message: message)) }
    }

    /// "photo.jpg", then "photo 2.jpg", and so on; never replaces an existing file.
    private func uniqueURL(for name: String) -> URL {
        let base = (name as NSString).deletingPathExtension, ext = (name as NSString).pathExtension
        var candidate = downloads.appendingPathComponent(name)
        var n = 2
        while FileManager.default.fileExists(atPath: candidate.path) {
            candidate = downloads.appendingPathComponent(ext.isEmpty ? "\(base) \(n)" : "\(base) \(n).\(ext)")
            n += 1
        }
        return candidate
    }

    /// Marks the file as downloaded from another device, as Safari and AirDrop do.
    @discardableResult
    static func quarantine(_ url: URL, from phone: String) -> Bool {
        let value = String(format: "0081;%08x;Ferry;", Int(Date().timeIntervalSince1970))
        let marked = value.withCString { setxattr(url.path, "com.apple.quarantine", $0, strlen($0), 0, 0) } == 0
        if let plist = try? PropertyListSerialization.data(fromPropertyList: ["Ferry", phone], format: .binary, options: 0) {
            _ = plist.withUnsafeBytes { setxattr(url.path, "com.apple.metadata:kMDItemWhereFroms", $0.baseAddress, plist.count, 0, 0) }
        }
        return marked
    }
}
