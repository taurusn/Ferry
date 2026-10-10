import Foundation
import Testing
@testable import FerryKit

@Suite("Clock sync, ping and pong, link quality (PRD section 4, CONN-6)")
struct SessionClockSyncTests {
    static let ms: Int64 = 1_000_000

    /// A pong for a ping sent at phone time `t0`, with the host clock `offset` ahead of the phone's.
    static func pong(id: UInt32 = 1, t0: Int64, offset: Int64, up: Int64, hostHold: Int64, down: Int64) -> (Pong, UInt64) {
        let t1 = t0 + up + offset
        let t2 = t1 + hostHold
        let t3 = t2 - offset + down
        return (Pong(id: id, phoneSent: UInt64(t0), hostReceived: UInt64(t1), hostSent: UInt64(t2)), UInt64(t3))
    }

    @Test("ping and pong round trip and reject truncated or trailing bytes")
    func codecs() throws {
        let ping = Ping(id: 0xDEAD_BEEF, phoneSent: 0x0102_0304_0506_0708)
        #expect(ping.encoded().count == 12)
        #expect(try Ping(decoding: ping.encoded()) == ping)
        let pong = Pong(id: 7, phoneSent: 1, hostReceived: .max, hostSent: 1 << 62)
        #expect(pong.encoded().count == 28)
        #expect(try Pong(decoding: pong.encoded()) == pong)
        for n in 0..<12 { #expect(throws: WireError.truncated) { try Ping(decoding: ping.encoded().prefix(n)) } }
        for n in 0..<28 { #expect(throws: WireError.truncated) { try Pong(decoding: pong.encoded().prefix(n)) } }
        #expect(throws: WireError.invalidValue("ping")) { try Ping(decoding: ping.encoded() + Data([0])) }
        #expect(throws: WireError.invalidValue("pong")) { try Pong(decoding: pong.encoded() + Data([0])) }
        #expect(pong.encoded().count <= FrameType.pong.maxPayload)
        #expect(ping.encoded().count <= FrameType.ping.maxPayload)
    }

    @Test("a constant offset with symmetric delays is recovered within 1 ms",
          arguments: [Int64(0), 123_456_789, -987_654_321, 3_600_000_000_000, -1])
    func symmetric(offset: Int64) throws {
        var c = ClockSync()
        let base: Int64 = 50_000_000_000_000
        for i in 0..<40 {
            let d = Int64(1 + i % 5) * Self.ms
            let (p, t3) = Self.pong(id: UInt32(i), t0: base + Int64(i) * 100 * Self.ms, offset: offset, up: d, hostHold: 200_000, down: d)
            c.add(p, phoneReceived: t3)
        }
        let est = try #require(c.offset)
        #expect(abs(est - offset) < Self.ms, "estimate \(est), truth \(offset)")
        #expect(c.count == 32, "the window keeps the newest 32")
        #expect(c.latestRTT == 2 * Int64(1 + 39 % 5) * Self.ms)
    }

    @Test("with asymmetric jitter the low-RTT samples win")
    func prefersLowRTT() {
        let offset: Int64 = 42 * Self.ms
        var c = ClockSync()
        var naive: [Int64] = []
        for i in 0..<32 {
            let fast = i % 4 == 0
            // A quarter of the pings travel quickly both ways; the rest wait 40 ms on the way back only.
            let up = 2 * Self.ms + Int64(i) * 10_000, down = fast ? 2 * Self.ms : 42 * Self.ms
            let (p, t3) = Self.pong(t0: 1_000_000_000 + Int64(i) * 100 * Self.ms, offset: offset, up: up, hostHold: 100_000, down: down)
            c.add(p, phoneReceived: t3)
            naive.append(((Int64(p.hostReceived) - Int64(p.phoneSent)) + (Int64(p.hostSent) - Int64(t3))) / 2)
        }
        let est = c.offset!
        #expect(abs(est - offset) < Self.ms, "estimate \(Double(est) / 1e6) ms")
        let mean = naive.reduce(0, +) / Int64(naive.count)
        #expect(abs(mean - offset) > 10 * Self.ms, "the test must be one a plain mean fails")
    }

    @Test("seeded Wi-Fi-like jitter: spikes in either direction, estimate within 1 ms", arguments: Array(UInt64(1)...8))
    func seededJitter(seed: UInt64) {
        var rng = SeededRandom(seed: seed)
        let offset = Int64.random(in: -10_000 * Self.ms...10_000 * Self.ms, using: &rng)
        func oneWay() -> Int64 {
            // Most packets are quick; some sit in a queue for up to 50 ms.
            Double.random(in: 0..<1, using: &rng) < 0.7
                ? 1 * Self.ms + Int64.random(in: 0...300_000, using: &rng)
                : 5 * Self.ms + Int64.random(in: 0...45 * Self.ms, using: &rng)
        }
        var c = ClockSync()
        for i in 0..<200 {
            let (p, t3) = Self.pong(id: UInt32(i), t0: 7_000_000_000_000 + Int64(i) * 100 * Self.ms, offset: offset,
                                    up: oneWay(), hostHold: Int64.random(in: 50_000...500_000, using: &rng), down: oneWay())
            c.add(p, phoneReceived: t3)
        }
        let est = c.offset!
        #expect(abs(est - offset) < Self.ms, "seed \(seed): off by \(Double(est - offset) / 1e6) ms")
    }

    @Test("round trip excludes the host's hold time; impossible samples are dropped")
    func rtt() {
        var c = ClockSync()
        #expect(c.offset == nil && c.latestRTT == nil && c.rtt(percentile: 0.5) == nil)
        let (p, t3) = Self.pong(t0: 1_000 * Self.ms, offset: 5 * Self.ms, up: 3 * Self.ms, hostHold: 50 * Self.ms, down: 4 * Self.ms)
        c.add(p, phoneReceived: t3)
        #expect(c.latestRTT == 7 * Self.ms)
        // A pong that claims the host held it longer than the whole round trip is nonsense.
        c.add(Pong(id: 2, phoneSent: 100, hostReceived: 0, hostSent: 1_000), phoneReceived: 200)
        #expect(c.count == 1)
    }

    @Test("percentiles over the window")
    func percentiles() {
        var c = ClockSync(window: 100)
        for i in 1...100 {
            let (p, t3) = Self.pong(t0: Int64(i) * 1_000 * Self.ms, offset: 0, up: Int64(i) * Self.ms, hostHold: 0, down: 0)
            c.add(p, phoneReceived: t3)
        }
        #expect(c.rtt(percentile: 0) == 1 * Self.ms)
        #expect(c.rtt(percentile: 1) == 100 * Self.ms)
        #expect(c.rtt(percentile: 0.5) == 51 * Self.ms)
        #expect(c.rtt(percentile: 0.95) == 95 * Self.ms)
        #expect(c.rtt(percentile: 7) == 100 * Self.ms)
        #expect(c.rtt(percentile: -1) == 1 * Self.ms)
    }

    @Test("link quality thresholds")
    func quality() {
        #expect(LinkQuality.from(rttP95: nil) == .good)
        #expect(LinkQuality.from(rttP95: 0) == .good)
        #expect(LinkQuality.from(rttP95: 39_999_999) == .good)
        #expect(LinkQuality.from(rttP95: 40_000_000) == .fair)
        #expect(LinkQuality.from(rttP95: 119_999_999) == .fair)
        #expect(LinkQuality.from(rttP95: 120_000_000) == .poor)
        #expect(LinkQuality.from(rttP95: .max) == .poor)
    }

    @Test("the monotonic clock moves forward")
    func monotonic() {
        let a = monotonicNanos()
        let b = monotonicNanos()
        #expect(b >= a)
        #expect(a > 0)
    }
}
