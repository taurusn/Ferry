import Foundation

/// A controller layout (PRD 6.11): controls placed on a canvas in normalised units, saved as a `.ferrylayout` file.
///
/// Frames are fractions of the play canvas (0...1 on both axes), so one layout fits every iPhone and iPad (LAY-10).
/// Keys are Mac virtual key codes, which name physical key positions, so a layout works under any Mac input
/// source (LAY-11).
public struct Layout: Sendable, Equatable, Identifiable {
    /// The file format version this build writes. Files with a higher version are refused with a clear message.
    public static let currentVersion = 1
    public static let fileExtension = "ferrylayout"
    /// Marks a JSON file as a Ferry layout, so stray JSON is refused before anything else is read.
    public static let formatMarker = "ferry.layout"
    public static let maxControls = 64
    public static let maxFileBytes = 512 * 1024
    public static let maxNameLength = 60
    public static let maxLinkedApps = 16

    public var version: Int
    public var id: UUID
    public var name: String
    public var background: LayoutBackground
    public var orientation: LayoutOrientation
    public var controls: [Control]
    /// Mac app bundle IDs; the layout opens by itself when one of them comes to the front (LAY-18).
    public var linkedApps: [String]
    /// A locked layout cannot be edited until it is unlocked (LAY-15).
    public var locked: Bool
    public var exitButton: ExitButtonSettings
    /// Shows a running timer in the play view (the Presentation starter uses it).
    public var showsTimer: Bool

    public init(id: UUID = UUID(), name: String, background: LayoutBackground = .paper, orientation: LayoutOrientation = .portrait,
                controls: [Control] = [], linkedApps: [String] = [], locked: Bool = false,
                exitButton: ExitButtonSettings = ExitButtonSettings(), showsTimer: Bool = false) {
        self.version = Layout.currentVersion
        self.id = id
        self.name = name
        self.background = background
        self.orientation = orientation
        self.controls = controls
        self.linkedApps = linkedApps
        self.locked = locked
        self.exitButton = exitButton
        self.showsTimer = showsTimer
    }

    /// Every frame and setting brought into range, the name trimmed, linked apps deduplicated.
    public func clamped() -> Layout {
        var l = self
        l.name = Layout.cleanName(name)
        l.controls = Array(controls.prefix(Layout.maxControls)).map { $0.clamped() }
        var seen = Set<String>()
        l.linkedApps = linkedApps.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty && seen.insert($0).inserted }
        l.linkedApps = Array(l.linkedApps.prefix(Layout.maxLinkedApps))
        l.exitButton = exitButton.clamped()
        return l
    }

    static func cleanName(_ s: String) -> String {
        let t = s.trimmingCharacters(in: .whitespacesAndNewlines)
        return t.isEmpty ? "Layout" : String(t.prefix(Layout.maxNameLength))
    }

    /// A copy with a fresh ID and fresh control IDs, unlocked, named as a copy.
    public func duplicated(name newName: String? = nil) -> Layout {
        var l = self
        l.id = UUID()
        l.name = Layout.cleanName(newName ?? "\(name) copy")
        l.locked = false
        l.controls = controls.map { var c = $0; c.id = UUID(); return c }
        return l
    }

    public func control(_ id: UUID) -> Control? { controls.first { $0.id == id } }

    /// Problems that would make the layout misbehave. Empty for a sound layout.
    public func validationIssues() -> [String] {
        var issues: [String] = []
        if version != Layout.currentVersion { issues.append("version \(version)") }
        if name.trimmingCharacters(in: .whitespaces).isEmpty { issues.append("no name") }
        if controls.count > Layout.maxControls { issues.append("too many controls") }
        if Set(controls.map(\.id)).count != controls.count { issues.append("duplicate control IDs") }
        for c in controls {
            if c.frame != c.frame.clamped() { issues.append("\(c.label): frame out of range") }
            if c.label.trimmingCharacters(in: .whitespaces).isEmpty { issues.append("a \(c.kind.type.name) has no label") }
            for code in c.kind.keyCodes where !KeyCode.isKnown(code) { issues.append("\(c.label): unknown key \(code)") }
            if case .button(let b) = c.kind, !b.action.isComplete { issues.append("\(c.label): sends nothing") }
        }
        return issues
    }
}

public enum LayoutBackground: String, Codable, Sendable, CaseIterable {
    case paper, night, tint1, tint2, ink

    public var name: String {
        switch self {
        case .paper: "Paper"
        case .night: "Night"
        case .tint1: "Tint 1"
        case .tint2: "Tint 2"
        case .ink: "Ink"
        }
    }

    /// Dark grounds draw controls in paper; light grounds draw them in ink.
    public var isDark: Bool { self == .night || self == .ink }
}

public enum LayoutOrientation: String, Codable, Sendable, CaseIterable {
    case portrait, landscape, any

    public var name: String {
        switch self {
        case .portrait: "Portrait"
        case .landscape: "Landscape"
        case .any: "Either"
        }
    }
}

/// The floating exit button (LAY-9).
public struct ExitButtonSettings: Codable, Sendable, Equatable {
    public static let sizeRange: ClosedRange<Double> = 32...72
    public static let fadeDelayRange: ClosedRange<Double> = 0...30
    public static let restingOpacityRange: ClosedRange<Double> = 0.15...1

    /// Side of the square button in points.
    public var size: Double
    /// Seconds at full opacity before it fades.
    public var fadeDelay: Double
    /// Opacity once faded.
    public var restingOpacity: Double

    public init(size: Double = 44, fadeDelay: Double = 3, restingOpacity: Double = 0.4) {
        self.size = size
        self.fadeDelay = fadeDelay
        self.restingOpacity = restingOpacity
    }

    public func clamped() -> ExitButtonSettings {
        ExitButtonSettings(size: size.clamped(to: Self.sizeRange, default: 44),
                           fadeDelay: fadeDelay.clamped(to: Self.fadeDelayRange, default: 3),
                           restingOpacity: restingOpacity.clamped(to: Self.restingOpacityRange, default: 0.4))
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.init(size: (try? c.decode(Double.self, forKey: .size)) ?? 44,
                  fadeDelay: (try? c.decode(Double.self, forKey: .fadeDelay)) ?? 3,
                  restingOpacity: (try? c.decode(Double.self, forKey: .restingOpacity)) ?? 0.4)
        self = clamped()
    }
}

// MARK: - File format

/// Why a layout file could not be opened, in words the phone can show.
public enum LayoutFileError: Error, Sendable, Equatable {
    case notALayout
    case newerVersion(Int)
    case unsupportedVersion(Int)
    case damaged
    case tooLarge

    public var message: String {
        switch self {
        case .notALayout: "That file is not a Ferry layout."
        case .newerVersion: "This layout was made with a newer Ferry. Update Ferry to open it."
        case .unsupportedVersion: "This layout uses a format Ferry cannot read."
        case .damaged: "This layout file is damaged."
        case .tooLarge: "That file is too large to be a layout."
        }
    }
}

extension KeyedDecodingContainer {
    enum ArrayOverflow { case refuse, keepFirst }

    /// Decodes an array of at most `max` elements, checking the count before decoding any. `.keepFirst`
    /// decodes the first `max` and skips the rest without building them.
    func decodeArray<T: Decodable>(_ type: T.Type, forKey key: Key, max: Int, overflow: ArrayOverflow) throws -> [T] {
        var u = try nestedUnkeyedContainer(forKey: key)
        if let n = u.count, n > max, overflow == .refuse { throw LayoutFileError.damaged }
        var out: [T] = []
        while !u.isAtEnd {
            guard out.count < max else {
                if overflow == .refuse { throw LayoutFileError.damaged }
                break
            }
            out.append(try u.decode(T.self))
        }
        return out
    }
}

extension Layout: Codable {
    enum CodingKeys: String, CodingKey {
        case format, version, id, name, background, orientation, controls, linkedApps, locked, exitButton, showsTimer
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        guard (try? c.decode(String.self, forKey: .format)) == Layout.formatMarker,
              let v = try? c.decode(Int.self, forKey: .version) else { throw LayoutFileError.notALayout }
        guard v >= 1 else { throw LayoutFileError.unsupportedVersion(v) }
        guard v <= Layout.currentVersion else { throw LayoutFileError.newerVersion(v) }
        version = v
        id = (try? c.decode(UUID.self, forKey: .id)) ?? UUID()
        name = (try? c.decode(String.self, forKey: .name)) ?? "Layout"
        // An unknown colour or orientation from a hand-edited file falls back rather than refusing the file.
        background = (try? c.decode(LayoutBackground.self, forKey: .background)) ?? .paper
        orientation = (try? c.decode(LayoutOrientation.self, forKey: .orientation)) ?? .any
        // Counted before any control is decoded, so a hostile file cannot make Ferry build a huge list first.
        controls = try c.contains(.controls) && !c.decodeNil(forKey: .controls) ? try c.decodeArray(Control.self, forKey: .controls, max: Layout.maxControls, overflow: .refuse) : []
        linkedApps = (try? c.decode([String].self, forKey: .linkedApps)) ?? []
        locked = (try? c.decode(Bool.self, forKey: .locked)) ?? false
        exitButton = (try? c.decode(ExitButtonSettings.self, forKey: .exitButton)) ?? ExitButtonSettings()
        showsTimer = (try? c.decode(Bool.self, forKey: .showsTimer)) ?? false
        self = clamped()
        // Two controls with one ID would share touch state; give the later one its own.
        var ids = Set<UUID>()
        for i in controls.indices where !ids.insert(controls[i].id).inserted { controls[i].id = UUID() }
    }

    public func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(Layout.formatMarker, forKey: .format)
        try c.encode(version, forKey: .version)
        try c.encode(id, forKey: .id)
        try c.encode(name, forKey: .name)
        try c.encode(background, forKey: .background)
        try c.encode(orientation, forKey: .orientation)
        try c.encode(controls, forKey: .controls)
        try c.encode(linkedApps, forKey: .linkedApps)
        try c.encode(locked, forKey: .locked)
        try c.encode(exitButton, forKey: .exitButton)
        try c.encode(showsTimer, forKey: .showsTimer)
    }

    /// Reads a `.ferrylayout` file's bytes. Throws only `LayoutFileError`.
    public static func decode(_ data: Data) throws(LayoutFileError) -> Layout {
        guard data.count <= maxFileBytes else { throw .tooLarge }
        guard (try? JSONSerialization.jsonObject(with: data)) is [String: Any] else { throw .notALayout }
        do {
            return try JSONDecoder().decode(Layout.self, from: data)
        } catch let e as LayoutFileError {
            throw e
        } catch {
            throw .damaged
        }
    }

    /// The `.ferrylayout` file bytes: pretty-printed JSON with sorted keys, so files diff cleanly.
    public func fileData() throws -> Data {
        let e = JSONEncoder()
        e.outputFormatting = [.prettyPrinted, .sortedKeys]
        return try e.encode(self)
    }

    /// A file name for sharing, built from the layout's name.
    public var fileName: String {
        let bad = CharacterSet(charactersIn: "/\\:?%*|\"<>").union(.newlines).union(.controlCharacters)
        let base = name.components(separatedBy: bad).joined(separator: " ").trimmingCharacters(in: .whitespaces)
        return "\(base.isEmpty ? "Layout" : base).\(Layout.fileExtension)"
    }
}

extension Double {
    /// Brings a value into range; NaN and infinities become `default`.
    func clamped(to range: ClosedRange<Double>, default d: Double) -> Double {
        guard isFinite else { return d }
        return Swift.min(Swift.max(self, range.lowerBound), range.upperBound)
    }
}
