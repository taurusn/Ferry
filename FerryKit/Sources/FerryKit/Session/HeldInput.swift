import Foundation

/// Tracks the keys and buttons one session holds down on the Mac, so nothing is ever left stuck (PRD CONN-4).
///
/// The host feeds it every input event and heartbeat; it reports what to press or release.
public struct HeldInput: Sendable, Equatable {
    public private(set) var keys: Set<UInt16> = []
    public private(set) var buttons: Set<MouseButton> = []

    public init() {}

    public enum Change: Sendable, Equatable {
        case pressKey(UInt16)
        case releaseKey(UInt16)
        case pressButton(MouseButton)
        case releaseButton(MouseButton)
    }

    /// Records a key or button event the host is about to inject.
    public mutating func note(_ event: InputEvent) {
        switch event {
        case let .key(code, down, _):
            if down { keys.insert(code) } else { keys.remove(code) }
        case let .button(b, down, _):
            if down { buttons.insert(b) } else { buttons.remove(b) }
        default:
            break
        }
    }

    /// Brings host state in line with the phone's heartbeat: releases what the phone no longer holds and
    /// re-presses what it still holds after a stall.
    public mutating func reconcile(heldKeys: [UInt16], heldButtons: [MouseButton]) -> [Change] {
        let wantKeys = Set(heldKeys), wantButtons = Set(heldButtons)
        var changes: [Change] = []
        for k in keys.subtracting(wantKeys).sorted() { changes.append(.releaseKey(k)) }
        for b in buttons.subtracting(wantButtons).sorted(by: { $0.rawValue < $1.rawValue }) { changes.append(.releaseButton(b)) }
        for k in wantKeys.subtracting(keys).sorted() { changes.append(.pressKey(k)) }
        for b in wantButtons.subtracting(buttons).sorted(by: { $0.rawValue < $1.rawValue }) { changes.append(.pressButton(b)) }
        keys = wantKeys
        buttons = wantButtons
        return changes
    }

    /// Everything to release now: link lost, app backgrounded, Mac locked or control paused.
    public mutating func releaseAll() -> [Change] {
        let changes = keys.sorted().map(Change.releaseKey) + buttons.sorted(by: { $0.rawValue < $1.rawValue }).map(Change.releaseButton)
        keys = []
        buttons = []
        return changes
    }

    public var isEmpty: Bool { keys.isEmpty && buttons.isEmpty }
}

/// Decides when a silent phone must have its input released.
public struct HeartbeatWatch: Sendable {
    public var timeout: TimeInterval
    public private(set) var lastHeard: TimeInterval

    public init(timeout: TimeInterval = 1.0, now: TimeInterval) {
        self.timeout = timeout
        self.lastHeard = now
    }

    public mutating func heard(at now: TimeInterval) { lastHeard = now }

    public func isSilent(at now: TimeInterval) -> Bool { now - lastHeard > timeout }
}
