import Foundation

/// Monotonic nanoseconds on this device (continuous across sleep).
public func monotonicNanos() -> UInt64 {
    clock_gettime_nsec_np(CLOCK_MONOTONIC_RAW)
}

/// A ping from the phone and the host's answer, for round trip and clock offset.
public struct Ping: Sendable, Equatable {
    public var id: UInt32
    public var phoneSent: UInt64

    public init(id: UInt32, phoneSent: UInt64) { self.id = id; self.phoneSent = phoneSent }

    public func encoded() -> Data {
        var w = ByteWriter(); w.u32(id); w.u64(phoneSent); return w.data
    }

    public init(decoding data: Data) throws {
        var r = ByteReader(data)
        id = try r.u32(); phoneSent = try r.u64()
        guard r.isAtEnd else { throw WireError.invalidValue("ping") }
    }
}

public struct Pong: Sendable, Equatable {
    public var id: UInt32
    public var phoneSent: UInt64
    public var hostReceived: UInt64
    public var hostSent: UInt64

    public init(id: UInt32, phoneSent: UInt64, hostReceived: UInt64, hostSent: UInt64) {
        self.id = id; self.phoneSent = phoneSent; self.hostReceived = hostReceived; self.hostSent = hostSent
    }

    public func encoded() -> Data {
        var w = ByteWriter(); w.u32(id); w.u64(phoneSent); w.u64(hostReceived); w.u64(hostSent); return w.data
    }

    public init(decoding data: Data) throws {
        var r = ByteReader(data)
        id = try r.u32(); phoneSent = try r.u64(); hostReceived = try r.u64(); hostSent = try r.u64()
        guard r.isAtEnd else { throw WireError.invalidValue("pong") }
    }
}

/// Estimates round trip and the host-minus-phone clock offset, trusting the lowest round trips most.
public struct ClockSync: Sendable {
    public struct Sample: Sendable, Equatable {
        public var rtt: Int64
        public var offset: Int64
    }

    private var samples: [Sample] = []
    public let window: Int

    public init(window: Int = 32) { self.window = window }

    /// Adds a pong received at `phoneReceived` (phone monotonic ns).
    public mutating func add(_ pong: Pong, phoneReceived: UInt64) {
        let t0 = Int64(bitPattern: pong.phoneSent), t1 = Int64(bitPattern: pong.hostReceived)
        let t2 = Int64(bitPattern: pong.hostSent), t3 = Int64(bitPattern: phoneReceived)
        let rtt = (t3 - t0) - (t2 - t1)
        guard rtt >= 0 else { return }
        let offset = ((t1 - t0) + (t2 - t3)) / 2
        samples.append(Sample(rtt: rtt, offset: offset))
        if samples.count > window { samples.removeFirst(samples.count - window) }
    }

    /// Host clock minus phone clock, from the quarter of samples with the lowest round trip.
    public var offset: Int64? {
        guard !samples.isEmpty else { return nil }
        let best = samples.sorted { $0.rtt < $1.rtt }.prefix(max(1, samples.count / 4))
        return best.map(\.offset).reduce(0, +) / Int64(best.count)
    }

    public var latestRTT: Int64? { samples.last?.rtt }

    /// Round trip percentile in nanoseconds over the window.
    public func rtt(percentile p: Double) -> Int64? {
        guard !samples.isEmpty else { return nil }
        let sorted = samples.map(\.rtt).sorted()
        let i = min(sorted.count - 1, max(0, Int((Double(sorted.count - 1) * p).rounded())))
        return sorted[i]
    }

    public var count: Int { samples.count }
}

/// Link quality as the connection dot shows it (PRD CONN-6).
public enum LinkQuality: String, Sendable, Codable {
    case good, fair, poor

    public static func from(rttP95 nanos: Int64?) -> LinkQuality {
        guard let nanos else { return .good }
        switch nanos {
        case ..<40_000_000: return .good
        case ..<120_000_000: return .fair
        default: return .poor
        }
    }
}
