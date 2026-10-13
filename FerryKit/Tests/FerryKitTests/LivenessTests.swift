import Foundation
import Synchronization
import Testing
@testable import FerryKit

@Suite("Link liveness: stages from silence, judged off the main thread (PRD CONN-14)")
struct LivenessTests {
    final class Clock: @unchecked Sendable {
        let now = Mutex<TimeInterval>(100)
        let received = Mutex<TimeInterval>(100)
        let pings = Mutex(0)
        let stages = Mutex<[LinkLiveness.Stage]>([])
    }

    func make(_ c: Clock) -> LinkLiveness {
        LinkLiveness(lastReceived: { c.received.withLock { $0 } }, now: { c.now.withLock { $0 } },
                     sendPing: { _ in c.pings.withLock { $0 += 1 } }, report: { s, _ in c.stages.withLock { $0.append(s) } })
    }

    /// Advances the clock in 0.25 s steps, ticking each time.
    func run(_ l: LinkLiveness, _ c: Clock, seconds: Double, receiving: Bool = false) {
        for _ in 0..<Int(seconds / LinkLiveness.interval) {
            c.now.withLock { $0 += LinkLiveness.interval }
            if receiving { c.received.withLock { $0 = c.now.withLock { $0 } } }
            l.tick()
        }
    }

    @Test("silence walks through suspect, dead and hard; bytes bring it back to alive")
    func stages() {
        let c = Clock(), l = make(c)
        run(l, c, seconds: 2, receiving: true)
        #expect(c.stages.withLock { $0 }.isEmpty)
        run(l, c, seconds: 9)
        #expect(c.stages.withLock { $0 } == [.suspect, .dead, .hard])
        run(l, c, seconds: 0.25, receiving: true)
        #expect(c.stages.withLock { $0 }.last == .alive)
        #expect(c.pings.withLock { $0 } == 45)
    }

    @Test("a 0.6 s gap is not suspect; the threshold follows the round trip but stays under dead")
    func thresholds() {
        let c = Clock(), l = make(c)
        run(l, c, seconds: 0.5)
        run(l, c, seconds: 0.25, receiving: true)
        #expect(c.stages.withLock { $0 }.isEmpty)
        l.suspectAfter = 0.1
        #expect(l.suspectAfter == LinkLiveness.minimumSuspect)
        l.suspectAfter = 5
        #expect(l.suspectAfter == LinkLiveness.deadAfter - 0.25)
        l.suspectAfter = 1.0
        run(l, c, seconds: 0.75)
        #expect(c.stages.withLock { $0 }.isEmpty)
        run(l, c, seconds: 0.25)
        #expect(c.stages.withLock { $0 } == [.suspect])
    }

    @Test("a tick that runs late after the whole app stalled does not judge the silence")
    func starvedTick() {
        let c = Clock(), l = make(c)
        run(l, c, seconds: 0.5, receiving: true)
        // Two seconds pass with no tick at all (the app was frozen), and no bytes were read either.
        c.now.withLock { $0 += 2 }
        l.tick()
        #expect(c.stages.withLock { $0 }.isEmpty)
        // The next on-time tick does judge it: the Mac really has been quiet.
        run(l, c, seconds: 0.25)
        #expect(c.stages.withLock { $0 } == [.dead])
    }
}
