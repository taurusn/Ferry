import Foundation
import Testing
@testable import FerryKit

@Suite("Pairing window, backoff and handshake limiter (PRD PAIR-2, PAIR-3, section 9)")
struct PairingWindowTests {
    static let token = Data((0..<16).map { UInt8($0 + 1) })

    @Test("a fresh window lasts two minutes with a random 128-bit token")
    func defaults() {
        let w = PairingWindow(now: 1000)
        #expect(w.lifetime == 120)
        #expect(w.token.count == 16)
        #expect(w.isOpen && !w.consumed)
        #expect(PairingWindow(now: 1000).token != w.token)
        let tokens = Set((0..<200).map { _ in PairingWindow.randomToken() })
        #expect(tokens.count == 200)
    }

    @Test("the right token is accepted once; every later presentation is a reuse")
    func acceptedOnceThenReused() {
        var w = PairingWindow(now: 0, token: Self.token)
        #expect(w.check(Self.token, at: 1) == .accepted)
        #expect(w.consumed)
        #expect(w.check(Self.token, at: 2) == .reused)
        #expect(w.check(Self.token, at: 3) == .reused)
        #expect(w.check(Data(repeating: 0, count: 16), at: 4) == .wrong, "a wrong token is still wrong after use")
    }

    @Test("wrong tokens are refused and do not consume the window", arguments: [
        Data(repeating: 0, count: 16), Data((0..<16).map { UInt8($0 + 1) }).dropLast() + Data([0]),
        Data((0..<15).map { UInt8($0 + 1) }), Data((0..<17).map { UInt8($0 + 1) }), Data(),
    ])
    func wrong(presented: Data) {
        var w = PairingWindow(now: 0, token: Self.token)
        #expect(w.check(presented, at: 1) == .wrong)
        #expect(!w.consumed)
        #expect(w.check(Self.token, at: 2) == .accepted)
    }

    @Test("the token expires after its lifetime, not before")
    func expiry() {
        var w = PairingWindow(now: 100, token: Self.token)
        #expect(!w.isExpired(at: 220))
        #expect(w.isExpired(at: 220.001))
        #expect(w.check(Self.token, at: 220.5) == .expired)
        #expect(!w.consumed)
        var v = PairingWindow(now: 100, token: Self.token)
        #expect(v.check(Self.token, at: 220) == .accepted, "exactly at the lifetime still counts")
    }

    @Test("a closed window refuses everything")
    func closed() {
        var w = PairingWindow(now: 0, token: Self.token)
        w.close()
        #expect(!w.isOpen)
        #expect(w.check(Self.token, at: 1) == .closed)
        #expect(w.check(Data(repeating: 9, count: 16), at: 1) == .closed)
    }

    @Test("a reuse is reported as reuse even after the lifetime or after closing (PAIR-3)")
    func reuseAfterExpiry() {
        var w = PairingWindow(now: 0, token: Self.token)
        #expect(w.check(Self.token, at: 10) == .accepted)
        // A consumed token presented again always means someone else holds the QR, so the Allow sheet is cancelled.
        #expect(w.check(Self.token, at: 121) == .reused)
        w.close()
        #expect(w.check(Self.token, at: 125) == .reused)
        #expect(w.check(Data(repeating: 9, count: 16), at: 125) == .closed)
    }

    @Test("constant-time compare agrees with ==")
    func constantTime() {
        var rng = SeededRandom(seed: 8)
        for _ in 0..<500 {
            let n = Int.random(in: 0...20, using: &rng)
            let a = Data((0..<n).map { _ in UInt8.random(in: 0...3, using: &rng) })
            let b = Bool.random(using: &rng) ? a : Data((0..<Int.random(in: 0...20, using: &rng)).map { _ in UInt8.random(in: 0...3, using: &rng) })
            #expect(PairingWindow.constantTimeEqual(a, b) == (a == b))
        }
        let base = Data([1, 2, 3, 4])
        #expect(PairingWindow.constantTimeEqual(base[1...], Data([2, 3, 4])), "slices compare by content")
        #expect(PairingWindow.constantTimeEqual(Data(), Data()))
    }

    // MARK: PairingBackoff

    @Test("backoff doubles from 1 s and caps at 300 s")
    func backoffGrowth() {
        var b = PairingBackoff()
        #expect(!b.isBlocked(at: 0))
        var delays: [Double] = []
        var t = 1000.0
        for _ in 0..<14 {
            b.failed(at: t)
            delays.append(b.blockedUntil - t)
            #expect(b.isBlocked(at: t))
            #expect(b.isBlocked(at: b.blockedUntil - 0.001))
            #expect(!b.isBlocked(at: b.blockedUntil))
            t = b.blockedUntil
        }
        #expect(delays == [1, 2, 4, 8, 16, 32, 64, 128, 256, 300, 300, 300, 300, 300])
        #expect(b.failures == 14)
    }

    @Test("the cap holds even after a very long run of failures")
    func backoffNoOverflow() {
        var b = PairingBackoff()
        for _ in 0..<5000 { b.failed(at: 0) }
        #expect(b.blockedUntil == 300)
    }

    @Test("success clears the backoff")
    func backoffReset() {
        var b = PairingBackoff()
        for _ in 0..<5 { b.failed(at: 50) }
        b.succeeded()
        #expect(b.failures == 0)
        #expect(!b.isBlocked(at: 50))
        b.failed(at: 60)
        #expect(b.blockedUntil == 61)
    }

    @Test("backoff survives encoding, as the host persists it across restarts")
    func backoffCodable() throws {
        var b = PairingBackoff()
        for _ in 0..<4 { b.failed(at: 10) }
        let back = try JSONDecoder().decode(PairingBackoff.self, from: JSONEncoder().encode(b))
        #expect(back == b)
        #expect(back.isBlocked(at: 17.9))
    }

    @Test("a persisted block from before a reboot (uptime restarted) does not lock pairing out")
    func backoffAfterClockRestart() throws {
        var b = PairingBackoff()
        // Ten days of uptime, then a run of failures that hits the cap.
        for _ in 0..<12 { b.failed(at: 864_000) }
        #expect(b.isBlocked(at: 864_000 + 299))
        let persisted = try JSONDecoder().decode(PairingBackoff.self, from: JSONEncoder().encode(b))
        // After a reboot, uptime starts near zero: the old deadline is ten days away on the new clock.
        #expect(!persisted.isBlocked(at: 120))
        // The failure count survives, so the next wrong token is blocked for the full cap again.
        var next = persisted
        next.failed(at: 120)
        #expect(next.isBlocked(at: 120 + 299))
        #expect(!next.isBlocked(at: 120 + 300))
    }

    // MARK: HandshakeLimiter

    @Test("at most 10 handshakes per sliding second overall")
    func overallLimit() {
        var l = HandshakeLimiter()
        func allow(_ source: String, _ t: Double) -> Bool { l.allow(source: source, at: t) }
        for i in 0..<10 { #expect(allow("10.0.0.\(i)", 5 + Double(i) * 0.01)) }
        #expect(!allow("10.0.0.99", 5.5))
        #expect(!allow("10.0.0.99", 5.999))
        // The first one (t = 5.00) leaves the window at t = 6.00.
        #expect(allow("10.0.0.99", 6.0))
        #expect(!allow("10.0.0.98", 6.005))
        #expect(allow("10.0.0.98", 6.011))
    }

    @Test("at most 3 handshakes per source per sliding second")
    func perSourceLimit() {
        var l = HandshakeLimiter()
        func allow(_ source: String, _ t: Double) -> Bool { l.allow(source: source, at: t) }
        #expect(allow("a", 0))
        #expect(allow("a", 0.3))
        #expect(allow("a", 0.6))
        #expect(!allow("a", 0.9))
        #expect(allow("b", 0.9), "another source is not affected")
        #expect(allow("a", 1.0))
        #expect(!allow("a", 1.2))
        #expect(allow("a", 1.31))
    }

    @Test("refused attempts do not use up the budget")
    func refusalsAreFree() {
        var l = HandshakeLimiter()
        func allow(_ source: String, _ t: Double) -> Bool { l.allow(source: source, at: t) }
        for _ in 0..<3 { #expect(allow("flood", 0)) }
        for i in 0..<1000 { #expect(!allow("flood", 0.5 + Double(i) / 10_000)) }
        #expect(allow("flood", 1.0))
        for i in 0..<9 { #expect(allow("s\(i)", 1.0)) }
        #expect(!allow("late", 1.0))
    }

    @Test("custom limits apply")
    func customLimits() {
        var l = HandshakeLimiter(overall: 2, perSource: 1)
        func allow(_ source: String, _ t: Double) -> Bool { l.allow(source: source, at: t) }
        #expect(allow("a", 0))
        #expect(!allow("a", 0))
        #expect(allow("b", 0))
        #expect(!allow("c", 0))
    }
}
