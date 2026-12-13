import Foundation

/// Debug test runs beside the installed Ferry Host (lane busy-fix, 2026-11-16): Hatim keeps using his own Ferry Host
/// while a lane checks a build. A Debug build started with `FERRY_TEST_HOOKS=1` and `FERRY_LANE_DIR=<folder>` keeps
/// everything of its own in that folder (the single-instance lock, phones, history, the hook socket, photos, the log),
/// its settings in the `com.hatim.ferry.host.lane` defaults, listens only on 127.0.0.1 at `FERRY_LANE_PORT` with no
/// Bonjour service, registers no hotkey, and opens no window or pill on the owner's screen. Release builds, and any
/// launch without both variables, never take this path.
enum HostLane {
    static let dir: URL? = {
        #if DEBUG
        let env = ProcessInfo.processInfo.environment
        guard env["FERRY_TEST_HOOKS"] == "1", let d = env["FERRY_LANE_DIR"], d.hasPrefix("/") else { return nil }
        return URL(fileURLWithPath: d, isDirectory: true)
        #else
        return nil
        #endif
    }()

    static var on: Bool { dir != nil }

    /// The loopback port a lane host listens on.
    static let port: UInt16 = {
        UInt16(ProcessInfo.processInfo.environment["FERRY_LANE_PORT"] ?? "") ?? 47_811
    }()

    /// Ferry Host's own folder: `~/Library/Application Support/Ferry Host`, or the lane's.
    static var support: URL {
        if let dir { return dir.appendingPathComponent("support", isDirectory: true) }
        return FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent("Ferry Host", isDirectory: true)
    }

    /// `~/Library/Logs/Ferry Host.log`, or the lane's `host.log`.
    static var log: URL {
        if let dir { return dir.appendingPathComponent("host.log") }
        return FileManager.default.urls(for: .libraryDirectory, in: .userDomainMask)[0].appendingPathComponent("Logs/Ferry Host.log")
    }

    nonisolated(unsafe) static let defaults: UserDefaults = on ? (UserDefaults(suiteName: "com.hatim.ferry.host.lane") ?? .standard) : .standard
}
