import Foundation
import Testing
@testable import FerryKit

/// One seeded session over a faulty memory link: handshake, then the phone sends heartbeat input frames and the
/// host acknowledges every fifth one. The host side watches for silence the way Ferry Host does (CONN-4).
final class FaultSession: @unchecked Sendable {
    enum Outcome: Sendable, Equatable {
        case complete
        case closed(CloseReason)
        /// The host heard nothing for the silence timeout; `lag` is how long after the last frame it noticed.
        case lost(lag: TimeInterval)
        case stuck
    }

    struct Report: Sendable {
        var seed: UInt64
        var plan: FaultPlan
        var outcome: Outcome
        var received: [UInt32]
        var acks: [UInt32]
        var violations: [String]
        var heldAfterRelease: Bool
        var elapsed: TimeInterval
    }

    let seed: UInt64
    let plan: FaultPlan
    let frameCount: Int
    let silence: TimeInterval
    let handshakeTimeout: TimeInterval
    let deadline: TimeInterval
    let gap: TimeInterval

    private let lock = NSLock()
    private var outcome: Outcome?
    private var continuation: CheckedContinuation<Outcome, Never>?
    private var received: [UInt32] = []
    private var acks: [UInt32] = []
    private var violations: [String] = []
    private var watch: HeartbeatWatch?
    private var held = HeldInput()
    private var stopSending = false
    private let queue: DispatchQueue
    private var timer: DispatchSourceTimer?
    private var initiator: SecureChannel?
    private var responder: SecureChannel?
    private let startedAt = ProcessInfo.processInfo.systemUptime

    init(seed: UInt64, plan: FaultPlan, frameCount: Int, silence: TimeInterval, handshakeTimeout: TimeInterval,
         deadline: TimeInterval, gap: TimeInterval) {
        self.seed = seed
        self.plan = plan
        self.frameCount = frameCount
        self.silence = silence
        self.handshakeTimeout = handshakeTimeout
        self.deadline = deadline
        self.gap = gap
        self.queue = DispatchQueue(label: "test.fault.\(seed)")
    }

    private var now: TimeInterval { ProcessInfo.processInfo.systemUptime }

    func run() async -> Report {
        let (a, b) = MemoryLink.pair(plan: plan)
        let iKeys = NoiseKeyPair.generate(), rKeys = NoiseKeyPair.generate()
        do {
            initiator = try SecureChannel(link: a, side: .initiator(role: .control, remoteStatic: rKeys.publicKey),
                                          localStatic: iKeys, handshakeTimeout: handshakeTimeout, label: "test.fault.i")
            responder = try SecureChannel(link: b, side: .responder(allowed: [.control]), localStatic: rKeys,
                                          handshakeTimeout: handshakeTimeout, label: "test.fault.r")
        } catch {
            return report(.closed(.other("init: \(error)")))
        }
        responder?.start(.init(
            authorize: { _, key in key == iKeys.publicKey },
            ready: { [self] _ in responderReady() },
            closed: { [self] e in finish(.closed(CloseReason(e))) }
        ))
        initiator?.start(.init(
            ready: { [self] _ in initiatorReady() },
            closed: { [self] _ in lock.withLock { stopSending = true } }
        ))
        let t = DispatchSource.makeTimerSource(queue: queue)
        t.schedule(deadline: .now() + 0.005, repeating: 0.005, leeway: .milliseconds(1))
        t.setEventHandler { [self] in tick() }
        lock.withLock { timer = t }
        t.resume()
        let result = await withCheckedContinuation { (c: CheckedContinuation<Outcome, Never>) in
            lock.withLock {
                if let o = outcome { c.resume(returning: o) } else { continuation = c }
            }
        }
        return report(result)
    }

    private func report(_ o: Outcome) -> Report {
        lock.withLock {
            Report(seed: seed, plan: plan, outcome: o, received: received, acks: acks, violations: violations,
                   heldAfterRelease: !held.isEmpty, elapsed: now - startedAt)
        }
    }

    // MARK: Host side (responder)

    private func responderReady() {
        lock.withLock { watch = HeartbeatWatch(timeout: silence, now: now) }
        responder?.attach(frames: { [self] f in hostFrame(f) }, closed: { [self] e in finish(.closed(CloseReason(e))) })
    }

    private func hostFrame(_ frame: Frame) {
        let t = now
        var ack: UInt32?
        var done = false
        lock.withLock {
            guard outcome == nil else { return }
            guard frame.type == .input, let m = try? InputMessage(decoding: frame.payload),
                  case let .heartbeat(keys, buttons) = m.event else {
                violations.append("unexpected frame \(frame.type)")
                return
            }
            if m.seq != UInt32(received.count) {
                violations.append("got seq \(m.seq) after \(received.count) frames (out of order or duplicated)")
            }
            received.append(m.seq)
            watch?.heard(at: t)
            _ = held.reconcile(heldKeys: keys, heldButtons: buttons)
            if received.count % 5 == 0 { ack = m.seq }
            done = received.count == frameCount
        }
        if let ack, let json = try? WireJSON.encode(Reply(id: ack, result: .success(.done))) {
            responder?.send(Frame(.reply, json))
        }
        if done { finish(.complete) }
    }

    private func tick() {
        let t = now
        var verdict: Outcome?
        lock.withLock {
            guard outcome == nil else { return }
            if let w = watch, w.isSilent(at: t) {
                verdict = .lost(lag: t - w.lastHeard)
            } else if t - startedAt > deadline {
                verdict = .stuck
            }
        }
        if let verdict { finish(verdict) }
    }

    private func finish(_ o: Outcome) {
        let (won, c): (Bool, CheckedContinuation<Outcome, Never>?) = lock.withLock {
            guard outcome == nil else { return (false, nil) }
            outcome = o
            stopSending = true
            // Whatever ended the session, the host lets go of everything this phone held.
            _ = held.releaseAll()
            timer?.cancel()
            timer = nil
            let c = continuation
            continuation = nil
            return (true, c)
        }
        guard won else { return }
        initiator?.close()
        responder?.close()
        c?.resume(returning: o)
    }

    // MARK: Phone side (initiator)

    private func initiatorReady() {
        initiator?.attach(frames: { [self] f in phoneFrame(f) }, closed: { [self] _ in lock.withLock { stopSending = true } })
        sendNext(0)
    }

    private func phoneFrame(_ frame: Frame) {
        lock.withLock {
            guard frame.type == .reply, let r = try? WireJSON.decode(Reply.self, from: frame.payload) else {
                violations.append("phone got unexpected frame \(frame.type)")
                return
            }
            if let last = acks.last, r.id <= last { violations.append("ack \(r.id) after ack \(last)") }
            acks.append(r.id)
        }
    }

    private func sendNext(_ i: Int) {
        let stop = lock.withLock { stopSending }
        guard i < frameCount, !stop, let initiator else { return }
        let keys: [UInt16] = i % 3 == 0 ? [] : [KeyCode.a]
        let m = InputMessage(seq: UInt32(i), touchTime: monotonicNanos(), event: .heartbeat(heldKeys: keys, heldButtons: i % 4 == 0 ? [.left] : []))
        initiator.send(Frame(.input, m.encoded()))
        queue.asyncAfter(deadline: .now() + gap) { [self] in sendNext(i + 1) }
    }
}

@Suite("Seeded fault runs over the memory link (PRD section 13)")
struct SessionFaultRunTests {
    /// Every seed derives from this constant, so a pass always runs the same sessions.
    static let masterSeed: UInt64 = 0xF3_2026_1010_0013
    static let sessionCount = 2000
    static let framesPerSession = 30
    static let concurrency = 48
    /// Faults are scaled down about 10x (jitter) and 30 to 100x (stalls) so 2,000 sessions fit in seconds.
    static let jitters: [TimeInterval] = [0, 0.0005, 0.002, 0.005]
    static let stallChances: [Double] = [0, 0, 0.02, 0.1]
    static let stallDurations: [TimeInterval] = [0.01, 0.03]
    static let silence: TimeInterval = 0.25
    static let handshakeTimeout: TimeInterval = 0.5

    static func seeds() -> [UInt64] {
        let env = ProcessInfo.processInfo.environment
        if let s = env["FERRY_FAULT_SEED"], let seed = UInt64(s.replacingOccurrences(of: "0x", with: ""), radix: s.hasPrefix("0x") ? 16 : 10) {
            return [seed]
        }
        let count = env["FERRY_FAULT_SESSIONS"].flatMap { Int($0) } ?? sessionCount
        var r = SeededRandom(seed: masterSeed)
        return (0..<count).map { _ in r.next() }
    }

    static func plan(seed: UInt64) -> FaultPlan {
        var r = SeededRandom(seed: seed ^ 0xA5A5_A5A5_A5A5_A5A5)
        let pick = { (n: Int, r: inout SeededRandom) in Int.random(in: 0..<n, using: &r) }
        let jitter = jitters[pick(jitters.count, &r)]
        let stallChance = stallChances[pick(stallChances.count, &r)]
        let stallDuration = stallDurations[pick(stallDurations.count, &r)]
        let halfOpen: Int? = Double.random(in: 0..<1, using: &r) < 0.25 ? Int.random(in: 0...framesPerSession + 2, using: &r) : nil
        let drop: Int? = Double.random(in: 0..<1, using: &r) < 0.2 ? Int.random(in: 0...framesPerSession + 2, using: &r) : nil
        return FaultPlan(jitter: jitter, stallChance: stallChance, stallDuration: stallDuration,
                         halfOpenAfter: halfOpen, dropAfter: drop, seed: seed)
    }

    static func hex(_ s: UInt64) -> String { "0x" + String(s, radix: 16) }

    @Test("2,000 seeded sessions: delivery is in order and complete, or the session reports closed or lost",
          .timeLimit(.minutes(1)))
    func faultRuns() async {
        let seeds = Self.seeds()
        let started = ContinuousClock.now
        var reports: [FaultSession.Report] = []
        reports.reserveCapacity(seeds.count)
        await withTaskGroup(of: FaultSession.Report.self) { group in
            var next = seeds.makeIterator()
            func add(_ seed: UInt64) {
                group.addTask {
                    await FaultSession(seed: seed, plan: Self.plan(seed: seed), frameCount: Self.framesPerSession,
                                       silence: Self.silence, handshakeTimeout: Self.handshakeTimeout,
                                       deadline: 3, gap: 0.0005).run()
                }
            }
            for _ in 0..<Self.concurrency { if let s = next.next() { add(s) } }
            while let r = await group.next() {
                reports.append(r)
                if let s = next.next() { add(s) }
            }
        }
        let elapsed = ContinuousClock.now - started

        var complete = 0, lost = 0, closed: [String: Int] = [:], maxLag: TimeInterval = 0
        var failures = 0
        for r in reports {
            let tag = "seed \(Self.hex(r.seed)) (FERRY_FAULT_SEED=\(Self.hex(r.seed))) plan \(r.plan)"
            var bad: [String] = []
            if r.outcome == .stuck { bad.append("no outcome within the deadline (deadlock?)") }
            if !r.violations.isEmpty { bad.append("violations: \(r.violations.prefix(3))") }
            if r.received != (0..<UInt32(r.received.count)).map({ $0 }) { bad.append("received \(r.received.prefix(40))") }
            if r.heldAfterRelease { bad.append("input still held after the session ended") }
            switch r.outcome {
            case .complete:
                complete += 1
                if r.received.count != Self.framesPerSession { bad.append("complete with \(r.received.count) frames") }
            case .lost(let lag):
                lost += 1
                maxLag = max(maxLag, lag)
                // Released within the silence timeout plus scheduling slack: PRD section 4 asks for <= 1 s after the
                // last heartbeat, here scaled to the 0.25 s test timeout.
                if lag > Self.silence + 0.5 { bad.append("lost noticed \(lag) s after the last frame") }
            case .closed(let reason):
                closed["\(reason)", default: 0] += 1
                switch reason {
                case .link, .channel(.handshakeTimeout), .channel(.closed): break
                default: bad.append("closed for a reason no fault explains: \(reason)")
                }
            case .stuck:
                break
            }
            if r.plan.halfOpenAfter == nil, r.plan.dropAfter == nil, r.outcome != .complete {
                bad.append("no lossy fault, yet the session ended \(r.outcome) after \(r.received.count) frames")
            }
            if !bad.isEmpty {
                failures += 1
                if failures <= 20 { Issue.record("\(tag): \(bad.joined(separator: "; "))") }
            }
        }
        print("""
            fault runs: \(reports.count) sessions in \(elapsed): complete \(complete), lost \(lost), \
            closed \(closed.sorted { $0.key < $1.key }), max release lag \(String(format: "%.3f", maxLag)) s, failures \(failures)
            """)
        #expect(reports.count == seeds.count)
        #expect(failures == 0, "\(failures) of \(reports.count) sessions failed; seeds are printed above")
        if seeds.count == Self.sessionCount {
            // The mix must actually exercise every outcome, or the run proves little.
            #expect(complete > 1000)
            #expect(lost > 100)
            #expect(closed.values.reduce(0, +) > 100)
        }
    }

    @Test("the seed list is fixed by the master seed")
    func seedsAreFixed() {
        var r = SeededRandom(seed: Self.masterSeed)
        let first = r.next()
        #expect(Self.plan(seed: first) == Self.plan(seed: first))
        #expect(Self.plan(seed: first).seed == first)
    }
}
