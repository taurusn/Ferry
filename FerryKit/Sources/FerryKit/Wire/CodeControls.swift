import Foundation

// Ferry Code, lane rest (PRD-code 6.5 CODE-SAY-3, 4 and 6.5a CODE-CMD-1 to 6): Bring here, the slash command palette
// and the quick controls (model, effort, permission mode).

/// The feature a Mac lists in `Welcome.features` when it serves Bring here, the command list and the quick controls.
/// A phone sends none of those commands to a Mac that does not list it (an older Mac closes the channel on them).
public let codeControlsFeature = "codeControls"

/// Where a slash command comes from, for the palette's groups (CODE-CMD-2).
public enum CodeCommandSource: String, Codable, Sendable, CaseIterable {
    /// Claude Code's own command.
    case builtin
    /// The account's skills and custom commands.
    case user
    /// The project's skills and commands.
    case project
    /// A plugin's or an MCP server's.
    case plugin
    /// Only the terminal can run it (missing from the headless list, such as `/resume`): it opens in the Terminal tab.
    case terminal
}

/// One command after the `/`, as Claude Code reports it for that folder and account.
public struct CodeSlashCommand: Codable, Sendable, Equatable, Hashable {
    /// Without the slash: `compact`, `obsidian-world`, `linen:open`.
    public var name: String
    public var aliases: [String]
    /// The argument hint, such as `[instructions]`; nil when it takes none.
    public var hint: String?
    public var description: String
    public var source: CodeCommandSource

    public init(name: String, aliases: [String] = [], hint: String? = nil, description: String, source: CodeCommandSource) {
        self.name = name; self.aliases = aliases; self.hint = hint; self.description = description; self.source = source
    }
}

/// A model the session can switch to, from Claude Code's own list (CODE-CMD-4).
public struct CodeModelOption: Codable, Sendable, Equatable, Hashable {
    /// What `/model` takes: `default`, `opus`, `sonnet`, `haiku`.
    public var value: String
    public var displayName: String
    public var description: String?
    /// Effort levels it supports, empty when it has none.
    public var efforts: [String]

    public init(value: String, displayName: String, description: String? = nil, efforts: [String] = []) {
        self.value = value; self.displayName = displayName; self.description = description; self.efforts = efforts
    }
}

/// Everything after the `/` for one session's folder and account (CODE-CMD-1), cached on the Mac.
public struct CodeCommandList: Codable, Sendable, Equatable {
    public var commands: [CodeSlashCommand]
    public var models: [CodeModelOption]
    /// False when the folder is not trusted by the account, so Claude Code was not started there: the list is the
    /// built-ins only (review r1 F6).
    public var fromSession: Bool
    public var at: Date

    public init(commands: [CodeSlashCommand], models: [CodeModelOption] = [], fromSession: Bool, at: Date) {
        self.commands = commands; self.models = models; self.fromSession = fromSession; self.at = at
    }
}

/// The session-only switch the quick controls make (CODE-SAY-3, CODE-CMD-4). Model and effort go through Claude Code's
/// own `/model` picker with "use this session only", so the account's default never changes (review r1 F15); the
/// mode through Shift+Tab, as the terminal cycles it.
public struct CodeControl: Codable, Sendable, Equatable {
    public var session: CodeSessionRef
    /// A value from `CodeModelOption.value`, or nil to keep the model.
    public var model: String?
    /// An effort level, or nil to keep it.
    public var effort: String?
    /// default, acceptEdits, plan, auto, bypassPermissions; nil to keep it.
    public var mode: String?

    public init(session: CodeSessionRef, model: String? = nil, effort: String? = nil, mode: String? = nil) {
        self.session = session; self.model = model; self.effort = effort; self.mode = mode
    }
}

/// What a quick control did, in Claude Code's own words when it printed some ("Set model to Sonnet 5.5 for this
/// session only").
public struct CodeControlled: Codable, Sendable, Equatable {
    public var said: String?
    public var mode: String?

    public init(said: String? = nil, mode: String? = nil) { self.said = said; self.mode = mode }
}

extension CodeSlashCommand {
    /// Matching like the terminal's menu (CODE-CMD-2): the start of the name or of a word in it, ignoring `:`, `_`
    /// and `-`, or the start of an alias. Empty matches everything. 0 is no match; higher is better.
    public func match(_ typed: String) -> Int {
        let q = typed.lowercased().trimmingCharacters(in: CharacterSet(charactersIn: "/ "))
        if q.isEmpty { return 1 }
        let name = self.name.lowercased()
        if name == q { return 100 }
        if name.hasPrefix(q) { return 80 }
        if aliases.contains(where: { $0.lowercased() == q }) { return 75 }
        if aliases.contains(where: { $0.lowercased().hasPrefix(q) }) { return 60 }
        let flat = { (s: String) in s.filter { !":_-".contains($0) } }
        if flat(name).hasPrefix(flat(q)) { return 50 }
        let words = name.split(whereSeparator: { ":_-".contains($0) }).map(String.init)
        if words.dropFirst().contains(where: { $0.hasPrefix(q) }) { return 40 }
        return 0
    }
}
