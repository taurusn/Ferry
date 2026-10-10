import Foundation
import Testing
@testable import FerryKit

@Suite("Video frames, bulk messages and one-shot rules")
struct WireVideoBulkTests {
    static let region = NormalizedRect(x: 0.25, y: 0.1, width: 0.5, height: 0.5)

    @Test("a keyframe with parameter sets round-trips")
    func keyframeRoundTrip() throws {
        let f = VideoFrame(number: 7, isKeyframe: true, codec: .hevc, captureTime: 123_456_789, display: 2, region: Self.region,
                           width: 1920, height: 1080, cursorX: 0.4, cursorY: -1, parameterSets: [Data([1, 2]), Data([3]), Data([4, 5, 6])],
                           payload: Data(repeating: 9, count: 5000))
        let back = try VideoFrame(decoding: f.encoded())
        #expect(back == VideoFrame(number: 7, isKeyframe: true, codec: .hevc, captureTime: 123_456_789, display: 2,
                                   region: NormalizedRect(x: Double(Float(0.25)), y: Double(Float(0.1)), width: 0.5, height: 0.5),
                                   width: 1920, height: 1080, cursorX: 0.4, cursorY: -1, parameterSets: [Data([1, 2]), Data([3]), Data([4, 5, 6])],
                                   payload: Data(repeating: 9, count: 5000)))
    }

    @Test("a P-frame carries no parameter sets, even if given some")
    func pFrame() throws {
        let f = VideoFrame(number: 8, isKeyframe: false, codec: .h264, captureTime: 1, display: 1, region: Self.region,
                           width: 64, height: 64, cursorX: 0, cursorY: 0, parameterSets: [Data([1])], payload: Data([7, 7]))
        let back = try VideoFrame(decoding: f.encoded())
        #expect(back.parameterSets.isEmpty)
        #expect(back.payload == Data([7, 7]))
        #expect(!back.isKeyframe)
    }

    @Test("bad regions and codecs are refused")
    func badFrames() throws {
        var good = VideoFrame(number: 1, isKeyframe: false, codec: .hevc, captureTime: 1, display: 1, region: Self.region,
                              width: 64, height: 64, cursorX: 0, cursorY: 0, parameterSets: [], payload: Data()).encoded()
        good[5] = 9 // codec byte
        #expect(throws: (any Error).self) { try VideoFrame(decoding: good) }
        let zero = VideoFrame(number: 1, isKeyframe: false, codec: .hevc, captureTime: 1, display: 1,
                              region: NormalizedRect(x: 0, y: 0, width: 0, height: 0.5),
                              width: 64, height: 64, cursorX: 0, cursorY: 0, parameterSets: [], payload: Data()).encoded()
        #expect(throws: (any Error).self) { try VideoFrame(decoding: zero) }
        #expect(throws: (any Error).self) { try VideoFrame(decoding: Data([1, 2, 3])) }
    }

    @Test("acks round-trip and reject trailing bytes")
    func acks() throws {
        let a = VideoAck(number: 99, shownAt: 42)
        #expect(try VideoAck(decoding: a.encoded()) == a)
        #expect(throws: (any Error).self) { try VideoAck(decoding: a.encoded() + Data([0])) }
    }

    @Test("every bulk message round-trips, including ready and progress")
    func bulkRoundTrips() throws {
        let all: [BulkMessage] = [
            .offer(id: 1, size: 10, name: "صورة.jpg"), .chunk(id: 1, offset: 0, data: Data(repeating: 1, count: 1000)),
            .done(id: 1, sha256: Data(repeating: 2, count: 32)), .cancel(id: 3), .saved(id: 1, name: "photo 2.jpg"),
            .failed(id: 4, message: "No room."), .progress(id: 1, received: 1_048_576), .ready,
        ]
        for m in all { #expect(try BulkMessage(decoding: m.encoded()) == m, "\(m)") }
    }

    @Test("a chunk over the size limit is refused")
    func bigChunk() throws {
        let m = BulkMessage.chunk(id: 1, offset: 0, data: Data(repeating: 0, count: BulkMessage.chunkSize + 1))
        #expect(throws: (any Error).self) { try BulkMessage(decoding: m.encoded()) }
    }

    @Test("file names are made safe for Downloads")
    func safeNames() {
        #expect(BulkMessage.safeName("../../etc/passwd") == "passwd")
        #expect(BulkMessage.safeName(".hidden") == "hidden")
        #expect(BulkMessage.safeName("a:b.txt") == "ab.txt")
        #expect(BulkMessage.safeName("   ") == "From Ferry")
        #expect(BulkMessage.safeName(String(repeating: "x", count: 500)).utf8.count <= 200)
        #expect(BulkMessage.safeName("تقرير.pdf") == "تقرير.pdf")
    }

    @Test("one-shot connections may run only media, volume, lock, display off, shortcuts and status (PRD INT-1)")
    func oneShotAllowlist() {
        let allowed: [Command] = [.media(.playPause), .getVolume, .setVolume(0.5), .stepVolume(up: true), .setMuted(true),
                                  .power(.lock), .power(.displayOff), .listShortcuts, .runShortcut(id: "a", input: nil), .systemStatus]
        for c in allowed { #expect(c.allowedForOneShot, "\(c)") }
        let refused: [Command] = [.power(.sleep), .power(.restart), .power(.shutDown), .takeOver, .openBulk,
                                  .startScreen(ScreenRequest(display: 1, maxWidth: 1, maxHeight: 1)), .keepAwake(true),
                                  .quitApp(bundleID: "a"), .pasteToMac(.text("x")), .copyFromMac, .openURL("https://a")]
        for c in refused { #expect(!c.allowedForOneShot, "\(c)") }
    }
}
