import Foundation
import Testing
@testable import FerryKit

@Suite("Wire input: InputMessage binary codec")
struct WireInputTests {
    /// One or more samples of every InputEvent case. `caseName` is an exhaustive switch, so a new case
    /// fails to compile until it is named there, and `everyCaseIsSampled` then fails until it has a sample.
    static let samples: [InputEvent] = {
        var out: [InputEvent] = [
            .move(dx: 0, dy: 0, raw: false),
            .move(dx: -12.5, dy: 3.25, raw: true),
            .move(dx: .greatestFiniteMagnitude, dy: -.greatestFiniteMagnitude, raw: false),
            .moveTo(display: 0, x: 0, y: 0),
            .moveTo(display: 1, x: 1, y: 1),
            .moveTo(display: .max, x: 0.5, y: 0.25),
            .key(code: KeyCode.a, down: true, modifiers: [.command, .shift]),
            .key(code: KeyCode.f12, down: false, modifiers: []),
            .key(code: .max, down: true, modifiers: ModifierKeys(rawValue: 0x3F)),
            .text(epoch: 0, delete: 0, insert: ""),
            .text(epoch: 7, delete: 3, insert: "the "),
            .text(epoch: .max, delete: .max, insert: "مرحبا 👨‍👩‍👧‍👦 🇸🇦 e\u{301}"),
            .text(epoch: 1, delete: 0, insert: String(repeating: "a", count: InputMessage.maxTextBytes)),
            .text(epoch: 1, delete: 0, insert: String(repeating: "😀", count: InputMessage.maxTextBytes / 4)),
            .heartbeat(heldKeys: [], heldButtons: []),
            .heartbeat(heldKeys: [KeyCode.a, KeyCode.shift], heldButtons: [.left]),
            .heartbeat(heldKeys: (0..<32).map { UInt16($0) }, heldButtons: [.left, .right, .middle]),
        ]
        for b in MouseButton.allCases {
            out.append(.button(b, down: true, modifiers: [.option]))
            out.append(.button(b, down: false, modifiers: []))
        }
        let phases: [ScrollPhase] = [.none, .mayBegin, .began, .changed, .ended, .cancelled]
        let momenta: [MomentumPhase] = [.none, .began, .changed, .ended]
        for p in phases { for m in momenta { out.append(.scroll(dx: 1.5, dy: -40, phase: p, momentum: m)) } }
        out += GestureShortcut.allCases.map { .gesture($0) }
        return out
    }()

    static func caseName(_ e: InputEvent) -> String {
        switch e {
        case .move: "move"
        case .moveTo: "moveTo"
        case .button: "button"
        case .scroll: "scroll"
        case .key: "key"
        case .text: "text"
        case .heartbeat: "heartbeat"
        case .gesture: "gesture"
        }
    }

    static let allCaseNames: Set<String> = ["move", "moveTo", "button", "scroll", "key", "text", "heartbeat", "gesture"]

    @Test("every InputEvent case has a sample")
    func everyCaseIsSampled() {
        #expect(Set(Self.samples.map(Self.caseName)) == Self.allCaseNames)
    }

    @Test("every sample round trips, with seq and touch time")
    func roundTrips() throws {
        for (i, e) in Self.samples.enumerated() {
            let m = InputMessage(seq: UInt32(i) &* 2_654_435_761, touchTime: UInt64(i) << 40 | 0xFFFF, event: e)
            let bytes = m.encoded()
            #expect(bytes.count <= FrameType.input.maxPayload)
            #expect(try InputMessage(decoding: bytes) == m, "\(e)")
        }
    }

    @Test("header layout: subtype, u32 seq, u64 touch time, all little-endian")
    func layout() {
        let m = InputMessage(seq: 0x0102_0304, touchTime: 0x1112_1314_1516_1718, event: .gesture(.showDesktop))
        #expect(m.encoded() == Data([8, 4, 3, 2, 1, 0x18, 0x17, 0x16, 0x15, 0x14, 0x13, 0x12, 0x11, 2]))
        let k = InputMessage(seq: 1, touchTime: 2, event: .key(code: 0x0102, down: true, modifiers: [.command]))
        #expect(k.encoded().suffix(4) == Data([0x02, 0x01, 1, 0x08]))
    }

    @Test("every proper prefix of every sample is rejected")
    func truncated() {
        for e in Self.samples {
            let bytes = InputMessage(seq: 9, touchTime: 9, event: e).encoded()
            for n in 0..<bytes.count {
                #expect(throws: WireError.self, "\(e) cut at \(n)") { try InputMessage(decoding: bytes.prefix(n)) }
            }
        }
    }

    @Test("a trailing byte is rejected")
    func trailing() {
        for e in Self.samples {
            var bytes = InputMessage(seq: 1, touchTime: 1, event: e).encoded()
            bytes.append(0)
            #expect(throws: WireError.invalidValue("trailing bytes"), "\(e)") { try InputMessage(decoding: bytes) }
        }
    }

    @Test("unknown subtypes are rejected", arguments: [UInt8(0), 9, 10, 0x7F, 0xFF])
    func unknownSubtype(raw: UInt8) {
        var w = ByteWriter()
        w.u8(raw); w.u32(1); w.u64(1)
        #expect(throws: WireError.unknownSubtype(raw)) { try InputMessage(decoding: w.data) }
    }

    static func header(_ subtype: UInt8) -> ByteWriter {
        var w = ByteWriter()
        w.u8(subtype); w.u32(1); w.u64(2)
        return w
    }

    @Test("non-finite floats are rejected in move, moveTo and scroll", arguments: [Float.nan, .infinity, -.infinity])
    func nonFinite(bad: Float) {
        var move = Self.header(1); move.f32(1); move.f32(bad); move.u8(0)
        #expect(throws: WireError.invalidValue("non-finite float")) { try InputMessage(decoding: move.data) }
        var moveTo = Self.header(2); moveTo.u32(0); moveTo.f32(bad); moveTo.f32(0.5)
        #expect(throws: WireError.invalidValue("non-finite float")) { try InputMessage(decoding: moveTo.data) }
        var scroll = Self.header(4); scroll.f32(bad); scroll.f32(0); scroll.u8(0); scroll.u8(0)
        #expect(throws: WireError.invalidValue("non-finite float")) { try InputMessage(decoding: scroll.data) }
    }

    @Test("absolute positions outside 0...1 are rejected",
          arguments: [(Float(-0.0001), Float(0.5)), (1.0001, 0.5), (0.5, -1), (0.5, 1.5), (-Float.greatestFiniteMagnitude, Float(0))])
    func outOfRange(x: Float, y: Float) {
        let bytes = InputMessage(seq: 1, touchTime: 1, event: .moveTo(display: 0, x: x, y: y)).encoded()
        #expect(throws: WireError.invalidValue("position")) { try InputMessage(decoding: bytes) }
    }

    @Test("text longer than maxTextBytes is rejected by the decoder")
    func oversizedText() {
        var w = Self.header(6)
        w.u32(1); w.u16(0); w.u16(UInt16(InputMessage.maxTextBytes + 1))
        w.bytes(Data(repeating: 0x61, count: InputMessage.maxTextBytes + 1))
        #expect(throws: WireError.invalidValue("text too long")) { try InputMessage(decoding: w.data) }
    }

    @Test("invalid UTF-8 text is rejected")
    func invalidText() {
        var w = Self.header(6)
        w.u32(1); w.u16(0); w.u16(2); w.bytes(Data([0xE2, 0x82]))
        #expect(throws: WireError.invalidUTF8) { try InputMessage(decoding: w.data) }
    }

    @Test("more than 32 held keys are rejected")
    func tooManyKeys() {
        var w = Self.header(7)
        w.u8(33)
        for k in 0..<33 { w.u16(UInt16(k)) }
        w.u8(0)
        #expect(throws: WireError.invalidValue("too many held keys")) { try InputMessage(decoding: w.data) }
    }

    @Test("the encoder sends at most 32 held keys")
    func heartbeatCap() throws {
        let m = InputMessage(seq: 1, touchTime: 1, event: .heartbeat(heldKeys: (0..<40).map { UInt16($0) }, heldButtons: []))
        let back = try InputMessage(decoding: m.encoded())
        #expect(back.event == .heartbeat(heldKeys: (0..<32).map { UInt16($0) }, heldButtons: []))
    }

    @Test("held buttons travel as a mask and come back in button order")
    func buttonMask() throws {
        let m = InputMessage(seq: 1, touchTime: 1, event: .heartbeat(heldKeys: [], heldButtons: [.middle, .left]))
        #expect(m.encoded().last == 0b101)
        #expect(try InputMessage(decoding: m.encoded()).event == .heartbeat(heldKeys: [], heldButtons: [.left, .middle]))
    }

    @Test("unknown button, scroll phase, momentum and gesture values are rejected")
    func badEnums() {
        var button = Self.header(3); button.u8(3); button.u8(1); button.u8(0)
        #expect(throws: WireError.invalidValue("button 3")) { try InputMessage(decoding: button.data) }
        var phase = Self.header(4); phase.f32(0); phase.f32(0); phase.u8(6); phase.u8(0)
        #expect(throws: WireError.invalidValue("scroll phase")) { try InputMessage(decoding: phase.data) }
        var momentum = Self.header(4); momentum.f32(0); momentum.f32(0); momentum.u8(0); momentum.u8(4)
        #expect(throws: WireError.invalidValue("scroll phase")) { try InputMessage(decoding: momentum.data) }
        var gesture = Self.header(8); gesture.u8(7)
        #expect(throws: WireError.invalidValue("gesture 7")) { try InputMessage(decoding: gesture.data) }
    }

    @Test("an over-long insert is cut on a scalar boundary, so the frame still decodes",
          arguments: ["é", "€", "😀", "👍🏽", "🇸🇦", "م"])
    func encoderCutsWholeScalars(tail: String) throws {
        // One byte short of the limit, then a multi-byte character: a byte-level cut would split its UTF-8.
        let text = String(repeating: "a", count: InputMessage.maxTextBytes - 1) + tail + "zz"
        let bytes = InputMessage(seq: 1, touchTime: 1, event: .text(epoch: 1, delete: 0, insert: text)).encoded()
        let back = try InputMessage(decoding: bytes)
        guard case let .text(_, _, insert) = back.event else { Issue.record("not text"); return }
        #expect(insert.utf8.count <= InputMessage.maxTextBytes)
        #expect(insert.utf8.count >= InputMessage.maxTextBytes - 3)
        #expect(text.utf8.starts(with: insert.utf8))
    }

    @Test("decoding then re-encoding is stable on random and mutated input", arguments: Array(UInt64(1)...10))
    func fuzz(seed: UInt64) throws {
        var rng = SeededRandom(seed: seed)
        let valid = Self.samples.map { InputMessage(seq: 5, touchTime: 6, event: $0).encoded() }
        for _ in 0..<2000 {
            var bytes: Data
            if Bool.random(using: &rng) {
                bytes = valid[Int.random(in: 0..<valid.count, using: &rng)]
                for _ in 0..<Int.random(in: 1...3, using: &rng) where !bytes.isEmpty {
                    bytes[Int.random(in: 0..<bytes.count, using: &rng)] ^= UInt8.random(in: 1...255, using: &rng)
                }
            } else {
                bytes = Data((0..<Int.random(in: 0...40, using: &rng)).map { _ in UInt8.random(in: 0...255, using: &rng) })
                if !bytes.isEmpty { bytes[0] = UInt8.random(in: 1...8, using: &rng) }
            }
            do {
                let m = try InputMessage(decoding: bytes)
                #expect(try InputMessage(decoding: m.encoded()) == m)
            } catch {
                #expect(error is WireError)
            }
        }
    }
}
