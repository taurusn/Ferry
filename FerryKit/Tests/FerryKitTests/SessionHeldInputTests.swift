import Foundation
import Testing
@testable import FerryKit

@Suite("Held input and heartbeat watch (PRD CONN-4)")
struct SessionHeldInputTests {
    @Test("note tracks key and button downs and ups, and ignores everything else")
    func note() {
        var h = HeldInput()
        h.note(.key(code: KeyCode.a, down: true, modifiers: []))
        h.note(.key(code: KeyCode.shift, down: true, modifiers: [.shift]))
        h.note(.button(.left, down: true, modifiers: []))
        h.note(.move(dx: 1, dy: 1, raw: false))
        h.note(.text(epoch: 0, delete: 0, insert: "x"))
        h.note(.heartbeat(heldKeys: [KeyCode.z], heldButtons: [.right]))
        #expect(h.keys == [KeyCode.a, KeyCode.shift])
        #expect(h.buttons == [.left])
        h.note(.key(code: KeyCode.a, down: false, modifiers: []))
        h.note(.button(.left, down: false, modifiers: []))
        h.note(.button(.right, down: false, modifiers: []))
        #expect(h.keys == [KeyCode.shift])
        #expect(h.buttons.isEmpty)
        #expect(!h.isEmpty)
    }

    @Test("reconcile releases what the phone let go, then presses what it still holds")
    func reconcile() {
        var h = HeldInput()
        h.note(.key(code: KeyCode.a, down: true, modifiers: []))
        h.note(.key(code: KeyCode.command, down: true, modifiers: []))
        h.note(.button(.left, down: true, modifiers: []))
        let changes = h.reconcile(heldKeys: [KeyCode.command, KeyCode.up], heldButtons: [.right])
        #expect(changes == [.releaseKey(KeyCode.a), .releaseButton(.left), .pressKey(KeyCode.up), .pressButton(.right)])
        #expect(h.keys == [KeyCode.command, KeyCode.up])
        #expect(h.buttons == [.right])
        #expect(h.reconcile(heldKeys: [KeyCode.up, KeyCode.command], heldButtons: [.right]) == [], "a matching heartbeat changes nothing")
    }

    @Test("after a stall, reconcile re-presses keys still held and releases the rest")
    func stallRecovery() {
        var h = HeldInput()
        h.note(.key(code: KeyCode.left, down: true, modifiers: []))
        h.note(.key(code: KeyCode.shift, down: true, modifiers: []))
        // The link stalled: the host released everything.
        #expect(h.releaseAll() == [.releaseKey(KeyCode.shift), .releaseKey(KeyCode.left)])
        #expect(h.isEmpty)
        // The heartbeat after recovery still holds the arrow.
        #expect(h.reconcile(heldKeys: [KeyCode.left], heldButtons: []) == [.pressKey(KeyCode.left)])
    }

    @Test("changes come out sorted, keys by code and buttons by number")
    func sorted() {
        var h = HeldInput()
        _ = h.reconcile(heldKeys: [0x7E, 0x00, 0x31, 0x0C], heldButtons: [.middle, .left, .right])
        #expect(h.releaseAll() == [.releaseKey(0x00), .releaseKey(0x0C), .releaseKey(0x31), .releaseKey(0x7E),
                                   .releaseButton(.left), .releaseButton(.right), .releaseButton(.middle)])
        #expect(h.releaseAll() == [], "releasing twice releases nothing")
    }

    @Test("a random sequence never leaves anything held after releaseAll", arguments: Array(UInt64(1)...10))
    func randomNeverStuck(seed: UInt64) {
        var rng = SeededRandom(seed: seed)
        var h = HeldInput()
        var model = Set<UInt16>()
        for _ in 0..<500 {
            let k = UInt16.random(in: 0..<6, using: &rng)
            if Bool.random(using: &rng) {
                let down = Bool.random(using: &rng)
                h.note(.key(code: k, down: down, modifiers: []))
                if down { model.insert(k) } else { model.remove(k) }
            } else {
                let want = Set((0..<6).filter { _ in Bool.random(using: &rng) }.map(UInt16.init))
                let changes = h.reconcile(heldKeys: Array(want), heldButtons: [])
                var after = model
                for c in changes {
                    switch c {
                    case .pressKey(let k): #expect(!after.contains(k)); after.insert(k)
                    case .releaseKey(let k): #expect(after.contains(k)); after.remove(k)
                    default: Issue.record("unexpected \(c)")
                    }
                }
                #expect(after == want)
                model = want
            }
            #expect(h.keys == model)
        }
        let released = h.releaseAll()
        #expect(released == model.sorted().map(HeldInput.Change.releaseKey))
        #expect(h.isEmpty)
    }

    @Test("the heartbeat watch goes silent only after the timeout")
    func heartbeatWatch() {
        var w = HeartbeatWatch(now: 10)
        #expect(w.timeout == 1.0)
        #expect(!w.isSilent(at: 10.5))
        #expect(!w.isSilent(at: 11.0))
        #expect(w.isSilent(at: 11.001))
        w.heard(at: 11.5)
        #expect(w.lastHeard == 11.5)
        #expect(!w.isSilent(at: 12.4))
        #expect(w.isSilent(at: 12.6))
        var short = HeartbeatWatch(timeout: 0.25, now: 0)
        #expect(short.isSilent(at: 0.26))
        short.timeout = 2
        #expect(!short.isSilent(at: 1.9))
    }
}
