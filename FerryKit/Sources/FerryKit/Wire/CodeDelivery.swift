import Foundation

/// How Ferry Host tells that a reply reached a Claude Code session (CODE-SAY-1, 6; spike S14): from attach's screen
/// (a pasted photo became `[Image #n]`) and from the session's transcript (the prompt line, a prompt taken mid-turn,
/// Claude Code's own queue). Pure functions over strings and JSON objects, kept here so the rules have tests (lane
/// threads review F24); the runner reads the files and the screen.
public enum CodeDelivery {
    /// What one transcript line says about the reply.
    public enum Seen: Equatable, Sendable {
        /// The prompt is in the conversation, with every picture.
        case shown
        /// Claude Code put it in its own queue; it shows when Claude next pauses.
        case enqueued
        /// The words arrived, the picture did not (it stayed a path, or fewer image blocks than sent).
        case withoutImages
    }

    /// The `[Image #n]` numbers on a screen or in a prompt; a new one means the photo just pasted became an attachment.
    public static func imageNumbers(_ s: String) -> Set<Int> {
        Set(s.matches(of: /\[Image #(\d+)\]/).compactMap { Int($0.output.1) })
    }

    /// Holds a `[Image #n]` placeholder.
    public static func hasImageMark(_ s: String) -> Bool { s.firstMatch(of: /\[Image #\d+\]/) != nil }

    /// Whitespace runs as one space, so Claude Code's own tidying of a pasted reply still matches. Claude Code 2.1.325
    /// stores a long paste wrapped in `<pasted_content id="…">…</pasted_content id="…">` (lane tty, S15-full): the
    /// wrapper goes first.
    public static func squash(_ s: String) -> String {
        unwrapPasted(s).split(whereSeparator: { $0.isWhitespace }).joined(separator: " ")
    }

    /// A prompt without Claude Code's `<pasted_content …>` wrappers.
    public static func unwrapPasted(_ s: String) -> String {
        guard s.contains("pasted_content") else { return s }
        return s.replacing(/<\/?pasted_content(\s+id="[^"]*")?\s*>/, with: " ")
    }

    /// A prompt's words as the owner wrote them: placeholders and the pasted photo paths out (also in the
    /// backslash-escaped form Claude Code may store, review F11), whitespace as one space.
    public static func words(_ s: String, paths: [String] = []) -> String {
        var t = s.replacing(/\[Image #\d+\]/, with: " ")
        for p in paths {
            t = t.replacingOccurrences(of: p, with: " ")
            t = t.replacingOccurrences(of: p.replacingOccurrences(of: " ", with: "\\ "), with: " ")
        }
        return squash(t)
    }

    /// `<name>…</name>` inside a transcript string (a slash command's line).
    public static func tag(_ name: String, in s: String) -> String? {
        guard let a = s.range(of: "<\(name)>"), let b = s.range(of: "</\(name)>", range: a.upperBound..<s.endIndex) else { return nil }
        return String(s[a.upperBound..<b.lowerBound]).trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// One transcript line (a decoded JSON object) against the reply `text` sent with `images` pictures pasted from
    /// `paths`: what it shows, or nil when it is about something else.
    public static func classify(_ obj: [String: Any], text: String, images: Int = 0, paths: [String] = []) -> Seen? {
        let want = squash(text)
        let command = text.hasPrefix("/") ? String(text.dropFirst().prefix { !$0.isWhitespace }) : nil
        switch obj["type"] as? String {
        case "user":
            guard obj["isMeta"] as? Bool != true else { return nil }
            let content = (obj["message"] as? [String: Any])?["content"]
            if let c = content as? String {
                if images == 0, squash(c) == want { return .shown }
                // The photo stayed a path in the words: Claude Code did not attach it.
                if images > 0, words(c, paths: paths) == want { return .withoutImages }
                if images == 0, let command, tag("command-name", in: c) == "/" + command { return .shown }
            } else if let blocks = content as? [[String: Any]] {
                // With pictures the prompt is a list: "[Image #1] words" and one image block each (S14).
                guard !blocks.contains(where: { $0["type"] as? String == "tool_result" }) else { return nil }
                let said = blocks.compactMap { $0["type"] as? String == "text" ? $0["text"] as? String : nil }.joined(separator: " ")
                guard words(said, paths: paths) == want else { return nil }
                // The line is written whole: fewer pictures than sent will not change.
                return blocks.filter({ $0["type"] as? String == "image" }).count >= images ? .shown : .withoutImages
            }
        case "attachment":
            if let a = obj["attachment"] as? [String: Any], a["type"] as? String == "queued_command",
               let p = a["prompt"] as? String, images == 0 ? squash(p) == want : words(p, paths: paths) == want { return .shown }
        case "queue-operation":
            if obj["operation"] as? String == "enqueue", let c = obj["content"] as? String,
               images == 0 ? squash(c) == want : (words(c, paths: paths) == want && hasImageMark(c)) { return .enqueued }
        default:
            break
        }
        return nil
    }
}
