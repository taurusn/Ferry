import Foundation
import Network
import os

/// A short on-disk journal of connection events (opens, paths, drops, app phases), so a drop on a real network can
/// be explained afterwards. Kept in Application Support as `connection.log`, rotated at 256 KB to one older file.
enum ConnectionLog {
    private static let logger = Logger(subsystem: "com.hatim.ferry", category: "connection")
    private static let queue = DispatchQueue(label: "ferry.connection.log")
    private static let maxBytes: UInt64 = 256 * 1024
    nonisolated(unsafe) private static var url: URL = {
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("connection.log")
    }()

    static func write(_ line: String) {
        let stamp = ISO8601DateFormatter.string(from: Date(), timeZone: .current, formatOptions: [.withInternetDateTime, .withFractionalSeconds])
        let uptime = String(format: "%.3f", ProcessInfo.processInfo.systemUptime)
        logger.log("\(line, privacy: .public)")
        #if DEBUG
        print("[conn] \(uptime) \(line)")
        #endif
        queue.async {
            let fm = FileManager.default
            if let size = (try? fm.attributesOfItem(atPath: url.path))?[.size] as? UInt64, size > maxBytes {
                let old = url.appendingPathExtension("1")
                try? fm.removeItem(at: old)
                try? fm.moveItem(at: url, to: old)
            }
            if !fm.fileExists(atPath: url.path) {
                fm.createFile(atPath: url.path, contents: nil, attributes: [.protectionKey: FileProtectionType.completeUntilFirstUserAuthentication])
            }
            guard let h = try? FileHandle(forWritingTo: url) else { return }
            defer { try? h.close() }
            h.seekToEndOfFile()
            h.write(Data("\(stamp) \(uptime) \(line)\n".utf8))
        }
    }

    static func interfaces(_ list: [NWInterface]) -> String {
        list.isEmpty ? "-" : list.map(\.name).joined(separator: ",")
    }
}

#if DEBUG
/// Test runs only: `-FerryTestEndpoint 127.0.0.1:47901[,127.0.0.1:47903]` sends every connection to those addresses
/// instead of Bonjour or the saved routes, so a fault relay with one or two routes can sit between the simulator and
/// Ferry Host.
enum TestOverrides {
    static let endpoints: [NWEndpoint] = {
        let args = ProcessInfo.processInfo.arguments
        guard let i = args.firstIndex(of: "-FerryTestEndpoint"), i + 1 < args.count else { return [] }
        return args[i + 1].split(separator: ",").compactMap { item in
            let parts = item.split(separator: ":")
            guard parts.count == 2, let port = NWEndpoint.Port(String(parts[1])) else { return nil }
            return .hostPort(host: NWEndpoint.Host(String(parts[0])), port: port)
        }
    }()
    static var endpoint: NWEndpoint? { endpoints.first }
    /// `-FerryTestRelayOnly`: races only the saved relay route, as on a network that cannot see the Mac (CONN-28).
    static let relayOnly = ProcessInfo.processInfo.arguments.contains("-FerryTestRelayOnly")
    /// `-FerryTestOneShot`: the app never connects by itself; one Siri-style command runs through the one-shot path.
    static let oneShotOnly = ProcessInfo.processInfo.arguments.contains("-FerryTestOneShot")
}
#endif
