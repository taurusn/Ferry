import Foundation

public let codexFeature = "codex"
public let codexPhotosFeature = "codexPhotos"

extension CodeSessionRef {
    /// A provider namespace, never a Claude account directory.
    public static let codexAccount = "codex"
    public var isCodex: Bool { account == Self.codexAccount }
}

extension CodeSnapshot {
    /// The service's base snapshot contains Claude only. Add Codex at the individual
    /// control connection, after the lock and permission checks, never before push.
    public func forPhone(claude: Bool, codex: [CodeSessionInfo]?) -> CodeSnapshot {
        var result = claude ? self : CodeSnapshot(status: CodeStatus(hooks: .connected), at: at)
        if let codex {
            result.status.accounts.append(CodeAccount(id: CodeSessionRef.codexAccount, name: "Codex", canStart: false))
            result.sessions += codex
            result.sessions.sort { $0.since > $1.since }
        }
        return result
    }
}

/// Only public, completed conversation events. Raw model inputs can include
/// instructions, tool output and duplicate copies of the same messages.
public struct CodexRollout {
    public private(set) var state: CodeSessionState = .idle
    public private(set) var firstPrompt: String?
    public private(set) var entries: [CodeEntry] = []
    private var ids: Set<String> = []
    private var partial = Data()
    private var skipping = false
    private var lineNumber = 0
    public init() {}

    public mutating func append(_ data: Data) {
        var start = data.startIndex
        while start < data.endIndex {
            let end = data[start...].firstIndex(of: 10) ?? data.endIndex
            if partial.count + end - start > 1024 * 1024 { skipping = true }
            if !skipping { partial.append(data[start..<end]) }
            if end == data.endIndex { break }
            lineNumber += 1
            if !skipping, partial.prefix(160).range(of: Data("\"event_msg\"".utf8)) != nil,
               let obj = try? JSONSerialization.jsonObject(with: partial) as? [String: Any],
               obj["type"] as? String == "event_msg", let body = obj["payload"] as? [String: Any] {
                consume(body, timestamp: obj["timestamp"] as? String)
            }
            partial.removeAll(keepingCapacity: true)
            skipping = false
            start = end + 1
        }
    }

    private mutating func consume(_ body: [String: Any], timestamp: String?) {
        var images = 0
        let kind: CodeEntry.Kind
        let text: String
        var id = "line-\(lineNumber)"
        switch body["type"] as? String {
        case "task_started": state = .working; return
        case "task_complete", "turn_aborted": state = .done; return
        case "turn_failed": state = .failed; return
        case "item_completed":
            guard let item = body["item"] as? [String: Any],
                  let parts = item["content"] as? [[String: Any]] else { return }
            switch item["type"] as? String {
            case "UserMessage": kind = .prompt
            case "AgentMessage": kind = .reply
            default: return
            }
            if let key = item["id"] as? String, !key.isEmpty, key.utf8.count <= 256 { id = key }
            if kind == .prompt {
                images = parts.filter { ["image", "localimage", "local_image"].contains(($0["type"] as? String)?.lowercased() ?? "") }.count
            }
            text = parts.compactMap { part -> String? in
                guard (part["type"] as? String)?.lowercased() == "text" else { return nil }
                return part["text"] as? String
            }.joined(separator: "\n")
        case "user_message", "agent_message":
            guard let message = body["message"] as? String else { return }
            kind = body["type"] as? String == "user_message" ? .prompt : .reply
            if kind == .prompt {
                images = ((body["images"] as? [Any])?.count ?? 0) + ((body["local_images"] as? [Any])?.count ?? 0)
            }
            text = message
        default: return
        }
        guard !text.isEmpty || images > 0, ids.insert(id).inserted else { return }
        if kind == .prompt, !text.isEmpty, firstPrompt == nil { firstPrompt = String(text.prefix(90)) }
        let date = timestamp.flatMap { try? Date.ISO8601FormatStyle(includingFractionalSeconds: true).parse($0) }
            ?? timestamp.flatMap { try? Date.ISO8601FormatStyle().parse($0) } ?? Date(timeIntervalSince1970: 0)
        let bytes = text.utf8.prefix(32 * 1024)
        entries.append(CodeEntry(id: id, kind: kind, text: String(decoding: bytes, as: UTF8.self),
                                 truncated: bytes.count < text.utf8.count, time: date, images: images > 0 ? images : nil))
    }

    public static func status(_ status: [String: Any]) -> CodeSessionState? {
        switch status["type"] as? String {
        case "active":
            let flags = status["activeFlags"] as? [String] ?? []
            return flags.isEmpty ? .working : .needsYou
        case "idle": return .idle
        case "systemError": return .failed
        default: return nil
        }
    }
}
