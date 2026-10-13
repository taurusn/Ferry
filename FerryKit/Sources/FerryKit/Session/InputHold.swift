import Foundation

/// Input the phone held back while the link was quiet, and what of it to send when the link speaks again
/// (PRD CONN-21). Writing it into a stalled TCP connection would replay seconds of motion in one burst when the link
/// recovers; instead the phone holds it, and on recovery (after a full held-state heartbeat) sends:
/// - relative moves summed into one delta per run of moves, and absolute moves as the latest position of each run;
/// - a click or key tap (a down and its up, both held back) as a pair if it is recent, dropped as a pair if not; a
///   down or up without its partner is dropped, because the heartbeat already sets that button or key right;
/// - scrolls and gestures only if recent;
/// - typed text always, in order.
public enum InputHold {
    public struct Held: Sendable, Equatable {
        public var event: InputEvent
        public var touchTime: UInt64
        /// System uptime when it was held.
        public var at: TimeInterval

        public init(_ event: InputEvent, touchTime: UInt64, at: TimeInterval) {
            self.event = event
            self.touchTime = touchTime
            self.at = at
        }
    }

    /// Older than this, a click, tap, scroll or gesture is no longer what the person means.
    public static let freshFor: TimeInterval = 0.5
    public static let capacity = 4000

    public static func flush(_ held: [Held], now: TimeInterval) -> [(event: InputEvent, touchTime: UInt64)] {
        // Pair each down with the next up of the same button or key.
        var partner: [Int: Int] = [:]
        var open: [String: Int] = [:]
        for (i, h) in held.enumerated() {
            guard let (id, down) = Self.press(h.event) else { continue }
            if down {
                open[id] = i
            } else if let d = open.removeValue(forKey: id) {
                partner[d] = i
                partner[i] = d
            }
        }
        var out: [(event: InputEvent, touchTime: UInt64)] = []
        for (i, h) in held.enumerated() {
            let fresh = now - h.at <= freshFor
            switch h.event {
            case let .move(dx, dy, raw):
                if case let .move(pdx, pdy, praw)? = out.last?.event, praw == raw {
                    out[out.count - 1].event = .move(dx: pdx + dx, dy: pdy + dy, raw: raw)
                    out[out.count - 1].touchTime = h.touchTime
                } else {
                    out.append((h.event, h.touchTime))
                }
            case .moveTo:
                if case .moveTo? = out.last?.event { out[out.count - 1] = (h.event, h.touchTime) } else { out.append((h.event, h.touchTime)) }
            case .button, .key:
                // A pair goes or stays together, judged by when its down happened.
                guard let p = partner[i] else { continue }
                let downIndex = min(i, p)
                if now - held[downIndex].at <= freshFor { out.append((h.event, h.touchTime)) }
            case .scroll, .gesture:
                if fresh { out.append((h.event, h.touchTime)) }
            case .text:
                out.append((h.event, h.touchTime))
            case .heartbeat:
                continue
            }
        }
        return out
    }

    private static func press(_ e: InputEvent) -> (String, Bool)? {
        switch e {
        case let .button(b, down, _): return ("b\(b.rawValue)", down)
        case let .key(code, down, _): return ("k\(code)", down)
        default: return nil
        }
    }
}
