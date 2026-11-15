// Lane tty-ferry-3 (review F7, Broadcast Input): what reading a window's other sessions costs, timed in process through
// Ferry Host's own channel (FerryHost/Code/ITermChannel.swift, compiled as it is). Reads only; writes nothing.
//   Build: swiftc -O FerryHost/Code/ITermChannel.swift spikes/code-term/bcastcost/main.swift -o build/tty/bcastcost
//   Run:   build/tty/bcastcost <tty of the test session> <n>
import AppKit
import Foundation

func now() -> UInt64 { clock_gettime_nsec_np(CLOCK_UPTIME_RAW) }
func pct(_ xs: [Double], _ p: Double) -> Double {
    let s = xs.sorted()
    return s.isEmpty ? .nan : s[min(s.count - 1, Int((Double(s.count - 1) * p).rounded()))]
}
func emit(_ o: [String: Any]) {
    print(String(data: try! JSONSerialization.data(withJSONObject: o, options: [.sortedKeys]), encoding: .utf8)!)
}

let argv = CommandLine.arguments
let channel = ITermChannel()
guard argv.count >= 3, let n = Int(argv[2]), n > 0 else { emit(["error": "usage: bcastcost <tty> <n>"]); exit(1) }
guard case .success(let p) = channel.locate(tty: argv[1]) else { emit(["error": "no session on \(argv[1])"]); exit(1) }
var count: [Double] = [], read: [Double] = []
var sessions = 0, others = 0, kept = 0, failures = 0
for _ in 0..<n {
    var t = now()
    if case .success(let c) = channel.sessions(window: p.window) { sessions = c } else { failures += 1 }
    count.append(Double(now() - t) / 1e6)
    t = now()
    if case .success(let m) = channel.others(p) { others = m.count; kept = m.values.reduce(0) { $0 + $1.count } } else { failures += 1 }
    read.append(Double(now() - t) / 1e6)
}
emit(["n": n, "sessions": sessions, "others": others, "charsKept": kept, "failures": failures,
      "countMs": ["p50": pct(count, 0.5), "p95": pct(count, 0.95), "max": count.max() ?? 0],
      "othersMs": ["p50": pct(read, 0.5), "p95": pct(read, 0.95), "max": read.max() ?? 0]])
