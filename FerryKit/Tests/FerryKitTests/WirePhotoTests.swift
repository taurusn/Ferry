import Foundation
import Testing
@testable import FerryKit

/// Photos into a Code session (lane threads 2026-11-14, spike S14).
@Suite("Code photos on the wire")
struct WirePhotoTests {
    static let ref = CodeSessionRef(account: "~/.claude-humain", sessionID: "676beb8d-1d7e-4a70-8ad2-95a52f26e5dc")

    @Test("a photo of ordinary bytes at the size cap fits one command frame and round trips")
    func capFitsFrame() throws {
        var g = SystemRandomNumberGenerator()
        let bytes = Data((0..<CodePhoto.maxBytes).map { _ in UInt8.random(in: 0...255, using: &g) })
        let photo = CodePhoto(session: Self.ref, id: UUID().uuidString, jpeg: bytes)
        let json = try WireJSON.encode(CommandEnvelope(id: UInt32.max, command: .codePhoto(photo)))
        #expect(json.count < FrameType.command.maxPayload, "\(json.count) of \(FrameType.command.maxPayload)")
        #expect(photo.fitsOneFrame)
        let back = try JSONDecoder().decode(CommandEnvelope.self, from: json)
        #expect(back.command == .codePhoto(photo))
    }

    @Test("bytes whose base64 is all slashes do not fit at the cap, so the phone must check, not assume")
    func slashesDoNotFit() {
        let photo = CodePhoto(session: Self.ref, id: UUID().uuidString, jpeg: Data(repeating: 0xFF, count: CodePhoto.maxBytes))
        #expect(!photo.fitsOneFrame)
        let over = CodePhoto(session: Self.ref, id: UUID().uuidString, jpeg: Data(count: CodePhoto.maxBytes + 1))
        #expect(!over.fitsOneFrame)
    }

    @Test("a reply without photos carries no photos key, so it reads the same as before")
    func noPhotosKey() throws {
        let plain = try JSONEncoder().encode(CodeSay(session: Self.ref, text: "hi"))
        #expect(!String(decoding: plain, as: UTF8.self).contains("photos"))
        let emptied = CodeSay(session: Self.ref, text: "hi", photos: [])
        #expect(emptied.photos == nil)
        let old = Data(#"{"session":{"account":"a","sessionID":"s"},"text":"hi"}"#.utf8)
        #expect(try JSONDecoder().decode(CodeSay.self, from: old).photos == nil)
    }

    @Test("ids and bytes are checked")
    func checks() {
        #expect(CodePhoto.validID(UUID().uuidString))
        #expect(!CodePhoto.validID("../../etc/passwd"))
        #expect(!CodePhoto.validID(""))
        #expect(CodePhoto.looksLikeJPEG(Data([0xFF, 0xD8, 0xFF, 0xE0, 0x00])))
        #expect(!CodePhoto.looksLikeJPEG(Data([0x89, 0x50, 0x4E, 0x47])))
        #expect(!CodePhoto.looksLikeJPEG(Data()))
    }

    @Test("a prompt's picture count rides on the entry and stays out when there is none")
    func entryImages() throws {
        let e = CodeEntry(id: "u", kind: .prompt, text: "look", time: Date(timeIntervalSince1970: 0), images: 2)
        let back = try JSONDecoder().decode(CodeEntry.self, from: JSONEncoder().encode(e))
        #expect(back.images == 2)
        #expect(CodeEntry(id: "u", kind: .prompt, text: "x", time: Date(), images: 0).images == nil)
    }
}
