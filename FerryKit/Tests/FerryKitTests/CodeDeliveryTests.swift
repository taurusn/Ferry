import Foundation
import Testing
@testable import FerryKit

/// Ferry Host's rules for "did the reply reach the session" (CODE-SAY-1, 6; lane threads review F24). The transcript
/// lines are shaped like the ones spike S14 and the host runs recorded (`spikes/code-photo/out/`).
@Suite struct CodeDeliveryTests {
    let path = "/Users/hatim/Library/Application Support/Ferry Host/photos/3507f165-fa3a-4e42-8eb0-a401221ad80c.jpg"

    private func line(_ json: String) -> [String: Any] {
        (try? JSONSerialization.jsonObject(with: Data(json.utf8)) as? [String: Any]) ?? [:]
    }

    private func prompt(text: String, images: Int) -> [String: Any] {
        var blocks: [[String: Any]] = [["type": "text", "text": text]]
        for _ in 0..<images { blocks.append(["type": "image", "source": ["type": "base64", "media_type": "image/jpeg", "data": "AAAA"]]) }
        return ["type": "user", "message": ["role": "user", "content": blocks]]
    }

    @Test func screenNumbers() {
        let screen = "❯ [Image #1] [Image #2] What words  ⎿ [Image #1]"
        #expect(CodeDelivery.imageNumbers(screen) == [1, 2])
        #expect(CodeDelivery.imageNumbers("Pasting…").isEmpty)
        // A new number after a paste is what the runner waits for.
        #expect(!CodeDelivery.imageNumbers("[Image #3]").subtracting([1, 2]).isEmpty)
    }

    @Test func wordsDropPlaceholdersAndPaths() {
        #expect(CodeDelivery.words("[Image #1] [Image #2]  What   does it say?") == "What does it say?")
        #expect(CodeDelivery.words(path + " What does it say?", paths: [path]) == "What does it say?")
        // Claude Code may keep the path with its spaces escaped (review F11).
        let escaped = path.replacingOccurrences(of: " ", with: "\\ ")
        #expect(CodeDelivery.words(escaped + " What does it say?", paths: [path]) == "What does it say?")
        #expect(CodeDelivery.words("[Image #4]") == "")
    }

    @Test func plainReplyShown() {
        let l = line(#"{"type":"user","message":{"role":"user","content":"Run  the\ntests"}}"#)
        #expect(CodeDelivery.classify(l, text: "Run the tests") == .shown)
        #expect(CodeDelivery.classify(l, text: "Run the build") == nil)
    }

    @Test func metaLinesAreNotPrompts() {
        let l = line(#"{"type":"user","isMeta":true,"message":{"role":"user","content":"[Image: source: /tmp/a.jpg]"}}"#)
        #expect(CodeDelivery.classify(l, text: "", images: 1, paths: ["/tmp/a.jpg"]) == nil)
    }

    @Test func photoAndWordsShown() {
        let l = prompt(text: "[Image #1] What words are written large in this picture?", images: 1)
        #expect(CodeDelivery.classify(l, text: "What words are written large in this picture?", images: 1, paths: [path]) == .shown)
    }

    @Test func photoAloneShown() {
        let l = prompt(text: "[Image #2]", images: 1)
        #expect(CodeDelivery.classify(l, text: "", images: 1, paths: [path]) == .shown)
    }

    @Test func fewerImagesThanSentIsWithoutImages() {
        let l = prompt(text: "[Image #3] [Image #4] In order?", images: 1)
        #expect(CodeDelivery.classify(l, text: "In order?", images: 2, paths: [path, path]) == .withoutImages)
    }

    @Test func pathLeftAsTextIsWithoutImages() {
        // The photo stayed a path (a Read deny rule): the prompt is a plain string with the path in front.
        let l: [String: Any] = ["type": "user", "message": ["role": "user", "content": path + " What does it say?"]]
        #expect(CodeDelivery.classify(l, text: "What does it say?", images: 1, paths: [path]) == .withoutImages)
    }

    @Test func toolResultsWithImagesAreNotPrompts() {
        let l: [String: Any] = ["type": "user", "message": ["role": "user", "content": [
            ["type": "tool_result", "tool_use_id": "t1", "content": "ok"],
            ["type": "image", "source": ["type": "base64", "media_type": "image/png", "data": "AAAA"]]]]]
        #expect(CodeDelivery.classify(l, text: "", images: 1, paths: [path]) == nil)
    }

    @Test func slashCommandShownByItsLine() {
        let l = line(#"{"type":"user","message":{"role":"user","content":"<command-name>/compact</command-name>\n<command-message>compact</command-message>\n<command-args></command-args>"}}"#)
        #expect(CodeDelivery.classify(l, text: "/compact") == .shown)
        #expect(CodeDelivery.classify(l, text: "/clear") == nil)
    }

    @Test func promptTakenMidTurnShown() {
        let l = line(#"{"type":"attachment","attachment":{"type":"queued_command","prompt":"[Image #1] After this: what does it say?"}}"#)
        #expect(CodeDelivery.classify(l, text: "After this: what does it say?", images: 1, paths: [path]) == .shown)
        let plain = line(#"{"type":"attachment","attachment":{"type":"queued_command","prompt":"After this, run the tests"}}"#)
        #expect(CodeDelivery.classify(plain, text: "After this, run the tests") == .shown)
    }

    @Test func claudeCodesOwnQueueIsEnqueued() {
        // Recorded in spike S14 (`out/busy-queued.json`) while Claude was writing a story.
        let l = line(#"{"type":"queue-operation","operation":"enqueue","timestamp":"2026-11-14T16:50:32.385Z","content":"[Image #3] After the story: what words are written large in this picture? Use no tools."}"#)
        let text = "After the story: what words are written large in this picture? Use no tools."
        #expect(CodeDelivery.classify(l, text: text, images: 1, paths: [path]) == .enqueued)
        // With a photo sent, an entry without its placeholder is not this reply.
        let bare = line(#"{"type":"queue-operation","operation":"enqueue","content":"After the story: what words are written large in this picture? Use no tools."}"#)
        #expect(CodeDelivery.classify(bare, text: text, images: 1, paths: [path]) == nil)
        let dequeue = line(#"{"type":"queue-operation","operation":"dequeue"}"#)
        #expect(CodeDelivery.classify(dequeue, text: text, images: 1, paths: [path]) == nil)
    }

    @Test func keepLimits() {
        let id = "3507f165-fa3a-4e42-8eb0-a401221ad80c"
        #expect(CodePhoto.keepLimit(id + ".jpg", pasted: [id]) == 7 * 24 * 3600)
        #expect(CodePhoto.keepLimit(id + ".jpg", pasted: []) == 3600)
        #expect(CodePhoto.keepLimit(".1B2C.partial", pasted: [id]) == 600)
        #expect(CodePhoto.keepLimit("stray.txt", pasted: [id]) == 3600)
    }

    /// Claude Code 2.1.325 keeps a long paste as `<pasted_content id="…">` in the transcript (lane tty, S15-full).
    @Test func longPasteWrapperStillMatches() {
        let sent = String(repeating: "Ferry long reply check. ", count: 210) + "Reply with exactly: LONG OK"
        let line = ["type": "user", "message": ["role": "user", "content": "\n\n<pasted_content id=\"4b33\">\n\(sent)\n</pasted_content id=\"4b33\">\n"]] as [String: Any]
        #expect(CodeDelivery.classify(line, text: sent) == .shown)
        #expect(CodeDelivery.classify(line, text: "something else") == nil)
    }
}
