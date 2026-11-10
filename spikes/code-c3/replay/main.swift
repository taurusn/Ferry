// Replays a recorded `claude attach` byte stream through FerryKit's TerminalEmulator, chunk by chunk with the
// recorded sizes, and prints the screen at every checkpoint (every 25th chunk and the last), for replay_compare.py.
// Build: swiftc -O -o build/replay ../../FerryKit/Sources/FerryKit/Terminal/TerminalEmulator.swift main.swift
import Foundation

let dir = CommandLine.arguments[1]
let raw = try Data(contentsOf: URL(fileURLWithPath: dir + "/raw.bin"))
let chunks = try JSONSerialization.jsonObject(with: Data(contentsOf: URL(fileURLWithPath: dir + "/chunks.json"))) as! [[String: Any]]
var t: TerminalEmulator?
var off = 0
var out: [String] = []
var answers = 0
for (i, c) in chunks.enumerated() {
    let n = c["n"] as! Int, cols = c["cols"] as! Int, rows = c["rows"] as! Int
    if t == nil { t = TerminalEmulator(cols: cols, rows: rows); t!.respond = { _ in answers += 1 } }
    if t!.cols != cols || t!.rows != rows { t!.resize(cols: cols, rows: rows) }
    t!.feed(raw.subdata(in: off..<(off + n)))
    off += n
    if i % 3 == 2 || i == chunks.count - 1 {
        out.append("===== \(i)\n" + t!.text())
    }
}
out.append("===== answers \(answers) title \(t!.title) kitty \(t!.kittyFlags) alt \(t!.modes.alternateScreen)")
print(out.joined(separator: "\n"))
