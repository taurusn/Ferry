// Spike S15-full's tool (lane tty, 2026-11-15). Built from Ferry Host's own channel and FerryKit's typing rules:
//   spikes/code-term/s15full/build.sh (swiftc of FerryHost/Code/ITermChannel.swift, FerryKit Code/TerminalTyping.swift,
//   serve.swift and this file into build/tty/s15tool)
// Every subcommand takes the test window's tty and writes only to the iTerm session with that tty, found by its
// unique id through the channel. The Python drivers open and close the test window.
//
//   gap <tty> <n> <stampfile>      Enter n times; the gap from the check to Enter's arrival in the terminal, read from
//                                  the stamps rawstamp.py wrote in the test window (same clock, CLOCK_UPTIME_RAW)
//   poll <tty> <needle>            prints "<ns> open|closed" each time the needle appears on or leaves the screen
//   serve <sock> <tty>             the race host: Ferry's hook socket (holds every PermissionRequest until told) and
//                                  the guarded and unguarded senders, driven by JSON lines on stdin
import AppKit
import Foundation

func now() -> UInt64 { clock_gettime_nsec_np(CLOCK_UPTIME_RAW) }
func out(_ obj: [String: Any]) {
    let d = try! JSONSerialization.data(withJSONObject: obj, options: [.sortedKeys])
    FileHandle.standardOutput.write(d + Data("\n".utf8))
}
func fail(_ s: String) -> Never { out(["error": s]); exit(1) }

let channel = ITermChannel()
let argv = CommandLine.arguments
guard argv.count >= 3 else { fail("usage: s15tool gap|poll|serve …") }

func place(_ tty: String) -> ITermChannel.Place {
    switch channel.locate(tty: tty) {
    case .success(let p): return p
    case .failure(let f): fail("locate \(tty): \(f)")
    }
}

func pct(_ xs: [Double], _ p: Double) -> Double {
    let s = xs.sorted()
    guard !s.isEmpty else { return .nan }
    return s[min(s.count - 1, Int((Double(s.count - 1) * p).rounded()))]
}

switch argv[1] {
case "gap":
    let tty = argv[2], n = Int(argv[3]) ?? 50, stampFile = argv[4]
    // "one": Enter as one Apple event (pressEnter, lead decision 03:31); otherwise the two-event writeTo.
    let one = argv.count > 5 && argv[5] == "one"
    let t0 = now()
    let p = place(tty)
    let locateMs = Double(now() - t0) / 1e6
    var checks: [UInt64] = [], ends: [UInt64] = []
    var screenMs: [Double] = []
    var isCurrentMs: [Double] = []
    for _ in 0..<n {
        // A screen read and the current-session read first, as the gates do before every write.
        let a = now()
        _ = channel.screen(p)
        let b = now()
        _ = channel.isCurrent(p)
        let c = now()
        screenMs.append(Double(b - a) / 1e6)
        isCurrentMs.append(Double(c - b) / 1e6)
        // The last gate (an in-memory check) and Enter, inside one exclusive slot of the channel.
        let (check, end): (UInt64, UInt64) = channel.exclusive {
            let held = false           // the in-memory hold check of gate 5
            let check = now()
            if !held { _ = one ? channel.enterNow(p) : channel.writeNow(p, "", newline: true) }
            return (check, now())
        }
        checks.append(check)
        ends.append(end)
        usleep(60_000)
    }
    _ = channel.write(p, "q", newline: false)
    usleep(300_000)
    let stamps = (try? String(contentsOfFile: stampFile, encoding: .utf8))?.split(separator: "\n").compactMap { line -> (UInt64, String)? in
        let parts = line.split(separator: " ")
        guard parts.count == 2, let t = UInt64(parts[0]) else { return nil }
        return (t, String(parts[1]))
    } ?? []
    let enters = stamps.filter { $0.1 == "0d" }.map(\.0)
    var gaps: [Double] = [], calls: [Double] = []
    for i in 0..<min(enters.count, checks.count) {
        gaps.append(Double(Int64(enters[i]) - Int64(checks[i])) / 1e6)
        calls.append(Double(ends[i] - checks[i]) / 1e6)
    }
    out(["n": n, "enter_events": one ? 1 : 2, "enters_seen": enters.count, "other_reads": stamps.filter { $0.1 != "0d" }.map(\.1),
         "locate_ms": locateMs, "place": ["window": p.window, "tab": p.tab],
         "check_to_enter_arrival_ms": ["p50": pct(gaps, 0.5), "p95": pct(gaps, 0.95), "max": gaps.max() ?? .nan, "min": gaps.min() ?? .nan],
         "write_call_ms": ["p50": pct(calls, 0.5), "p95": pct(calls, 0.95), "max": calls.max() ?? .nan],
         "screen_read_ms": ["p50": pct(screenMs, 0.5), "p95": pct(screenMs, 0.95), "max": screenMs.max() ?? .nan],
         "is_current_ms": ["p50": pct(isCurrentMs, 0.5), "p95": pct(isCurrentMs, 0.95), "max": isCurrentMs.max() ?? .nan],
         "gaps_ms": gaps])

case "poll":
    let tty = argv[2], needle = argv[3]
    let p = place(tty)
    var open = false
    setvbuf(stdout, nil, _IOLBF, 0)
    while true {
        guard case .success(let s) = channel.screen(p) else { out(["t": now(), "state": "gone"]); exit(0) }
        let t = now()
        let has = s.contains(needle)
        if has != open {
            open = has
            out(["t": t, "state": has ? "open" : "closed"])
        }
        usleep(4_000)
    }

case "serve":
    runServe(sock: argv[2], tty: argv[3])

default:
    fail("unknown subcommand \(argv[1])")
}
