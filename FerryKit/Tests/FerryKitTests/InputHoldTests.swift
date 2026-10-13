import Foundation
import Testing
@testable import FerryKit

@Suite("Input held through a stall: what is sent when the link speaks again (PRD CONN-21)")
struct InputHoldTests {
    func h(_ e: InputEvent, _ at: TimeInterval, _ t: UInt64 = 0) -> InputHold.Held { InputHold.Held(e, touchTime: t, at: at) }

    @Test("runs of relative moves sum into one delta; absolute moves keep the latest of each run")
    func moves() {
        let held = [h(.move(dx: 1, dy: 2, raw: false), 9.0, 1), h(.move(dx: 3, dy: -1, raw: false), 9.1, 2),
                    h(.moveTo(display: 1, x: 0.1, y: 0.1), 9.2, 3), h(.moveTo(display: 1, x: 0.5, y: 0.6), 9.3, 4),
                    h(.move(dx: 5, dy: 5, raw: true), 9.4, 5), h(.move(dx: 1, dy: 1, raw: false), 9.5, 6)]
        let out = InputHold.flush(held, now: 10)
        #expect(out.map(\.event) == [.move(dx: 4, dy: 1, raw: false), .moveTo(display: 1, x: 0.5, y: 0.6),
                                     .move(dx: 5, dy: 5, raw: true), .move(dx: 1, dy: 1, raw: false)])
        #expect(out.map(\.touchTime) == [2, 4, 5, 6])
    }

    @Test("a recent click goes as a pair, an old one is dropped as a pair, never half")
    func clicks() {
        let held = [h(.button(.left, down: true, modifiers: []), 8.0), h(.button(.left, down: false, modifiers: []), 9.8),
                    h(.button(.right, down: true, modifiers: []), 9.7), h(.button(.right, down: false, modifiers: []), 9.75),
                    h(.key(code: 36, down: true, modifiers: []), 9.9), h(.key(code: 36, down: false, modifiers: []), 9.95)]
        let out = InputHold.flush(held, now: 10).map(\.event)
        #expect(out == [.button(.right, down: true, modifiers: []), .button(.right, down: false, modifiers: []),
                        .key(code: 36, down: true, modifiers: []), .key(code: 36, down: false, modifiers: [])])
    }

    @Test("a press or release without its partner is left to the heartbeat")
    func unpaired() {
        let held = [h(.button(.left, down: false, modifiers: []), 9.9), h(.key(code: 56, down: true, modifiers: []), 9.9)]
        #expect(InputHold.flush(held, now: 10).isEmpty)
    }

    @Test("old scrolls and gestures are dropped, recent ones kept; text always goes, in order")
    func scrollGestureText() {
        let held = [h(.text(epoch: 3, delete: 0, insert: "hel"), 2.0), h(.scroll(dx: 0, dy: 4, phase: .began, momentum: .none), 9.0),
                    h(.gesture(.missionControl), 9.2), h(.scroll(dx: 0, dy: 2, phase: .changed, momentum: .none), 9.8),
                    h(.text(epoch: 3, delete: 0, insert: "lo"), 9.9), h(.heartbeat(heldKeys: [], heldButtons: []), 9.9)]
        let out = InputHold.flush(held, now: 10).map(\.event)
        #expect(out == [.text(epoch: 3, delete: 0, insert: "hel"), .scroll(dx: 0, dy: 2, phase: .changed, momentum: .none),
                        .text(epoch: 3, delete: 0, insert: "lo")])
    }
}
