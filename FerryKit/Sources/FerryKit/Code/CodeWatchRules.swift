import Foundation

/// When the watchdog may say a watched session stopped (bug from Hatim's live use, 2026-11-21, lane new-session; the
/// trigger proven on a lane host, lane log 15:17). Ferry Host used to say "Stopped unexpectedly" whenever a review did
/// not find the session among the sessions it knew, which is also true right after a restart, before Claude Code's
/// lists are read, and between one account's read and the next; and nothing took the notice back.
///
/// Now only reads count: after each good read of the session's account's list, a session that is missing (or listed
/// with its process gone) adds a miss, and one that is there starts again at zero. Two misses in a row say it stopped.
/// Seen alive again, the notice goes and may be said again later.
public enum CodeWatchRules {
    public static let stoppedNotice = "Stopped unexpectedly"
    /// Good reads in a row without the session before Ferry says it stopped.
    public static let missesToStop = 2

    /// The consecutive misses after one good read of the session's account's list. `previous` is nil before the first
    /// read since Ferry Host started.
    public static func missed(after previous: Int?, seen: Bool, pidGone: Bool) -> Int {
        seen && !pidGone ? 0 : (previous ?? 0) + 1
    }

    /// The session may be said to have stopped.
    public static func stopped(missed: Int?) -> Bool {
        (missed ?? 0) >= missesToStop
    }

    /// Seen alive in a good read: "Stopped unexpectedly" is taken back, and may be said again if it really stops.
    public static func seenAlive(notice: String?, said: Set<String>) -> (notice: String?, said: Set<String>) {
        (notice == stoppedNotice ? nil : notice, said.subtracting([stoppedNotice]))
    }
}
