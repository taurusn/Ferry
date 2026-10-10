import Foundation
import Testing
@testable import FerryKit

/// A lock-protected value for collecting results from link and channel callbacks.
final class SyncBox<Value>: @unchecked Sendable {
    private let lock = NSLock()
    private var value: Value

    init(_ value: Value) { self.value = value }

    func with<R>(_ body: (inout Value) -> R) -> R {
        lock.lock()
        defer { lock.unlock() }
        return body(&value)
    }

    var current: Value { with { $0 } }
}

/// Polls `condition` every 2 ms until it holds or `timeout` passes; returns whether it held.
func pollUntil(timeout: Duration = .seconds(3), _ condition: @Sendable () -> Bool) async -> Bool {
    let clock = ContinuousClock()
    let deadline = clock.now + timeout
    while clock.now < deadline {
        if condition() { return true }
        try? await Task.sleep(for: .milliseconds(2))
    }
    return condition()
}

@Suite("MemoryLink fault injection")
struct SessionMemoryLinkTests {
    static func chunk(_ i: Int) -> Data {
        var w = ByteWriter()
        w.u32(UInt32(i))
        return w.data
    }

    static func index(_ d: Data) -> Int {
        var r = ByteReader(d)
        return Int((try? r.u32()) ?? UInt32.max)
    }

    /// Sends `count` numbered chunks from a to b and returns what b received, in arrival order.
    static func deliver(count: Int, plan: FaultPlan, timeout: Duration = .seconds(5)) async -> [Int] {
        let (a, b) = MemoryLink.pair(plan: plan)
        let got = SyncBox<[Int]>([])
        a.start(onReceive: { _ in }, onClose: { _ in })
        b.start(onReceive: { d in got.with { $0.append(index(d)) } }, onClose: { _ in })
        for i in 0..<count { a.send(chunk(i)) }
        _ = await pollUntil(timeout: timeout) { got.current.count >= count }
        a.close()
        return got.current
    }

    @Test("a clean link delivers every chunk once, in order")
    func cleanOrder() async {
        let got = await Self.deliver(count: 500, plan: .clean)
        #expect(got == Array(0..<500))
    }

    @Test("jitter keeps chunks in order, as TCP would", arguments: [UInt64(1), 2, 3, 4, 5])
    func jitterOrder(seed: UInt64) async {
        let got = await Self.deliver(count: 3000, plan: FaultPlan(jitter: 0.004, seed: seed))
        #expect(got.count == 3000, "seed \(seed)")
        #expect(got == Array(0..<got.count), "seed \(seed): first misordered index \(got.enumerated().first { $0.offset != $0.element }.map(\.offset) ?? -1)")
    }

    @Test("stalls delay but keep order", arguments: [UInt64(11), 12, 13])
    func stallOrder(seed: UInt64) async {
        let got = await Self.deliver(count: 1000, plan: FaultPlan(jitter: 0.002, stallChance: 0.01, stallDuration: 0.03, seed: seed))
        #expect(got == Array(0..<1000), "seed \(seed)")
    }

    @Test("the same seed gives the same delay schedule")
    func seededRandomIsDeterministic() {
        var x = SeededRandom(seed: 42), y = SeededRandom(seed: 42), z = SeededRandom(seed: 43)
        let xs = (0..<16).map { _ in x.next() }, ys = (0..<16).map { _ in y.next() }, zs = (0..<16).map { _ in z.next() }
        #expect(xs == ys)
        #expect(xs != zs)
    }

    @Test("half-open: traffic stops both ways and neither side hears a close")
    func halfOpen() async {
        let (a, b) = MemoryLink.pair(plan: FaultPlan(halfOpenAfter: 3))
        let atB = SyncBox<[Int]>([]), atA = SyncBox<[Int]>([]), closes = SyncBox(0)
        a.start(onReceive: { d in atA.with { $0.append(Self.index(d)) } }, onClose: { _ in closes.with { $0 += 1 } })
        b.start(onReceive: { d in atB.with { $0.append(Self.index(d)) } }, onClose: { _ in closes.with { $0 += 1 } })
        for i in 0..<10 { a.send(Self.chunk(i)) }
        #expect(await pollUntil { atB.current.count == 3 })
        b.send(Self.chunk(99))
        try? await Task.sleep(for: .milliseconds(50))
        #expect(atB.current == [0, 1, 2])
        #expect(atA.current.isEmpty, "the far end's traffic is lost too")
        #expect(closes.current == 0)
    }

    @Test("a close on a half-open link does not reach the far end")
    func halfOpenClose() async {
        let (a, b) = MemoryLink.pair(plan: FaultPlan(halfOpenAfter: 1))
        let closedA = SyncBox(0), closedB = SyncBox(0), atB = SyncBox(0)
        a.start(onReceive: { _ in }, onClose: { _ in closedA.with { $0 += 1 } })
        b.start(onReceive: { _ in atB.with { $0 += 1 } }, onClose: { _ in closedB.with { $0 += 1 } })
        a.send(Self.chunk(0))
        a.send(Self.chunk(1))
        #expect(await pollUntil { atB.current == 1 })
        try? await Task.sleep(for: .milliseconds(10))
        a.close()
        #expect(await pollUntil { closedA.current == 1 })
        try? await Task.sleep(for: .milliseconds(50))
        #expect(closedB.current == 0, "the far end of a dead line hears nothing")
        b.close()
        #expect(await pollUntil { closedB.current == 1 })
    }

    @Test("dropAfter closes both ends with an error")
    func drop() async {
        let (a, b) = MemoryLink.pair(plan: FaultPlan(dropAfter: 2))
        let atB = SyncBox<[Int]>([]), errors = SyncBox<[String]>([])
        a.start(onReceive: { _ in }, onClose: { e in errors.with { $0.append("a:\(e.map { "\(type(of: $0))" } ?? "nil")") } })
        b.start(onReceive: { d in atB.with { $0.append(Self.index(d)) } },
                onClose: { e in errors.with { $0.append("b:\(e.map { "\(type(of: $0))" } ?? "nil")") } })
        for i in 0..<5 { a.send(Self.chunk(i)) }
        #expect(await pollUntil { errors.current.count == 2 })
        #expect(Set(errors.current) == ["a:MemoryLinkError", "b:MemoryLinkError"])
        #expect(atB.current == [0, 1])
    }

    @Test("close reaches the far end with no error, and later sends go nowhere")
    func gracefulClose() async {
        let (a, b) = MemoryLink.pair()
        let closedB = SyncBox<[Bool]>([]), atB = SyncBox(0)
        a.start(onReceive: { _ in }, onClose: { _ in })
        b.start(onReceive: { _ in atB.with { $0 += 1 } }, onClose: { e in closedB.with { $0.append(e == nil) } })
        a.send(Self.chunk(0))
        #expect(await pollUntil { atB.current == 1 })
        a.close()
        #expect(await pollUntil { closedB.current == [true] })
        a.send(Self.chunk(1))
        try? await Task.sleep(for: .milliseconds(20))
        #expect(atB.current == 1)
    }

    @Test("chunks that arrive before start are delivered on start")
    func backlog() async {
        let (a, b) = MemoryLink.pair()
        a.start(onReceive: { _ in }, onClose: { _ in })
        for i in 0..<5 { a.send(Self.chunk(i)) }
        try? await Task.sleep(for: .milliseconds(20))
        let got = SyncBox<[Int]>([])
        b.start(onReceive: { d in got.with { $0.append(Self.index(d)) } }, onClose: { _ in })
        #expect(await pollUntil { got.current.count == 5 })
        #expect(got.current == [0, 1, 2, 3, 4])
    }
}
