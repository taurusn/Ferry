import Foundation
import CryptoKit

/// The host's rules for one-time pairing tokens (PRD PAIR-2, PAIR-3).
///
/// A token is shown in the QR code, works once, expires after `lifetime`, and is compared in constant time.
public struct PairingWindow: Sendable {
    public enum Check: Sendable, Equatable {
        /// Valid and now consumed: show the Allow sheet.
        case accepted
        /// This window's token was already used by someone: cancel any pending Allow and warn.
        case reused
        case expired
        case wrong
        case closed
    }

    public let token: Data
    public let openedAt: TimeInterval
    public let lifetime: TimeInterval
    public private(set) var consumed = false
    public private(set) var isOpen = true

    public init(now: TimeInterval, lifetime: TimeInterval = 120, token: Data? = nil) {
        self.token = token ?? PairingWindow.randomToken()
        self.openedAt = now
        self.lifetime = lifetime
    }

    public static func randomToken() -> Data {
        Data(SymmetricKey(size: .bits128).withUnsafeBytes { Array($0) })
    }

    public func isExpired(at now: TimeInterval) -> Bool { now - openedAt > lifetime }

    /// Checks a token from a phone's first transport message and consumes it if valid.
    public mutating func check(_ presented: Data, at now: TimeInterval) -> Check {
        let matches = PairingWindow.constantTimeEqual(presented, token)
        // Reuse of a consumed token is always reported as reuse, whatever else is true now.
        if matches, consumed { return .reused }
        guard isOpen else { return .closed }
        guard !isExpired(at: now) else { return .expired }
        guard matches else { return .wrong }
        consumed = true
        return .accepted
    }

    public mutating func close() { isOpen = false }

    public static func constantTimeEqual(_ a: Data, _ b: Data) -> Bool {
        guard a.count == b.count else { return false }
        var diff: UInt8 = 0
        for (x, y) in zip(a, b) { diff |= x ^ y }
        return diff == 0
    }
}

/// Exponential backoff for wrong pairing tokens, persisted by the host across restarts.
public struct PairingBackoff: Codable, Sendable, Equatable {
    public private(set) var failures = 0
    public private(set) var blockedUntil: TimeInterval = 0

    public init() {}

    /// A block never runs more than the 300 s cap past `now`: if the clock restarted (a reboot resets uptime), a
    /// persisted `blockedUntil` from the old clock must not lock pairing out for the old uptime.
    public func isBlocked(at now: TimeInterval) -> Bool { now < blockedUntil && blockedUntil - now <= 300 }

    public mutating func failed(at now: TimeInterval) {
        failures += 1
        let delay = min(300, pow(2, Double(failures - 1)))
        blockedUntil = now + delay
    }

    public mutating func succeeded() {
        failures = 0
        blockedUntil = 0
    }
}

/// Limits unauthenticated handshakes: 10 per second overall, 3 per second per source (PRD section 9).
public struct HandshakeLimiter: Sendable {
    private var recent: [(time: TimeInterval, source: String)] = []
    public let overall: Int
    public let perSource: Int

    public init(overall: Int = 10, perSource: Int = 3) {
        self.overall = overall
        self.perSource = perSource
    }

    public mutating func allow(source: String, at now: TimeInterval) -> Bool {
        recent.removeAll { now - $0.time >= 1 }
        guard recent.count < overall, recent.filter({ $0.source == source }).count < perSource else { return false }
        recent.append((now, source))
        return true
    }
}
