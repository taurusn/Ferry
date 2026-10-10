import Foundation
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
                default:
                    HostLog.write("test hook unknown: \(command)")
                }
            }
        }
        #endif
    }

    /// Debug builds log the pairing link so the simulator (which has no camera) can open it.
    static func logInvite(_ url: URL) {
        #if DEBUG
        if ProcessInfo.processInfo.environment["FERRY_TEST_HOOKS"] == "1" { HostLog.write("invite \(url.absoluteString)") }
        #endif
    }
}
