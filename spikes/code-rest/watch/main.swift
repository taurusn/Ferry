// Review check (lane rest, finding R1): a held ask's transcript watch must not take an earlier, already answered
// call with the same tool and input for the held one. Built with FerryHost/Code/Transcript.swift and a stub.
// Run: spikes/code-rest/watch/run.sh  (exit 0 = every case as expected)
import Foundation

func line(_ obj: [String: Any]) -> String {
    String(decoding: try! JSONSerialization.data(withJSONObject: obj, options: [.withoutEscapingSlashes]), as: UTF8.self) + "\n"
}
func toolUse(_ id: String, _ cmd: String) -> String {
    line(["type": "assistant", "message": ["role": "assistant", "content": [["type": "tool_use", "id": id, "name": "Bash", "input": ["command": cmd, "description": "Remove"]]]]])
}
func result(_ id: String, decided: String?, error: Bool) -> String {
    var o: [String: Any] = ["type": "user", "message": ["role": "user", "content": [["type": "tool_result", "tool_use_id": id, "content": error ? "denied" : "ok", "is_error": error]]]]
    if let decided { o["permissionDecision"] = ["decision": decided, "source": "user_temporary"] }
    return line(o)
}
func append(_ url: URL, _ s: String) {
    let h = try! FileHandle(forWritingTo: url); h.seekToEndOfFile(); h.write(Data(s.utf8)); try! h.close()
}

let cmd = "rm -rf build/*"
let digest = Transcript.digest(["command": cmd, "description": "Remove"])
var failures = 0
func expect(_ ok: Bool, _ what: String) { print((ok ? "PASS " : "FAIL ") + what); if !ok { failures += 1 } }

let dir = FileManager.default.temporaryDirectory.appendingPathComponent("ferry-watch-\(getpid())")
try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)

// Case 1: the same command asked, denied, then asked again. The second ask is held: the first's result must not end it.
do {
    let url = dir.appendingPathComponent("repeat.jsonl")
    try! (toolUse("toolu_old", cmd) + result("toolu_old", decided: "reject", error: true) + toolUse("toolu_new", cmd)).write(to: url, atomically: true, encoding: .utf8)
    let w = TranscriptWatch(url: url, tool: "Bash", digest: digest)
    var early: TranscriptWatch.Result?
    for _ in 0..<3 { if let r = w.poll() { early = r; break } }
    Thread.sleep(forTimeInterval: 1.7)
    if early == nil { early = w.poll() }
    expect(early == nil, "repeat: no outcome before the held call has one (got \(String(describing: early)))")
    append(url, result("toolu_new", decided: "accept", error: false))
    let r = w.poll()
    expect(r == .answered(accepted: true, source: "user_temporary", countdown: false, interrupted: false), "repeat: the held call's own result is found (got \(String(describing: r)))")
}

// Case 2: the plain case still works: one call, answered at the Mac.
do {
    let url = dir.appendingPathComponent("plain.jsonl")
    try! toolUse("toolu_a", cmd).write(to: url, atomically: true, encoding: .utf8)
    let w = TranscriptWatch(url: url, tool: "Bash", digest: digest)
    expect(w.poll() == nil, "plain: nothing before the answer")
    append(url, result("toolu_a", decided: "reject", error: true))
    let r = w.poll()
    expect(r == .answered(accepted: false, source: "user_temporary", countdown: false, interrupted: false), "plain: the answer is found (got \(String(describing: r)))")
}

// Case 3: the bare copy first, then the decided copy (C1 finding): the decided one wins.
do {
    let url = dir.appendingPathComponent("twice.jsonl")
    try! toolUse("toolu_b", cmd).write(to: url, atomically: true, encoding: .utf8)
    let w = TranscriptWatch(url: url, tool: "Bash", digest: digest)
    append(url, result("toolu_b", decided: nil, error: false))
    expect(w.poll() == nil, "twice: a bare copy waits")
    append(url, result("toolu_b", decided: "accept", error: false))
    let r = w.poll()
    expect(r == .answered(accepted: true, source: "user_temporary", countdown: false, interrupted: false), "twice: the decided copy counts (got \(String(describing: r)))")
}

// Case 4: an old answered call whose decided copy lands after the watch started still belongs to the old call.
do {
    let url = dir.appendingPathComponent("late.jsonl")
    try! (toolUse("toolu_o", cmd) + result("toolu_o", decided: nil, error: false) + toolUse("toolu_n", cmd)).write(to: url, atomically: true, encoding: .utf8)
    let w = TranscriptWatch(url: url, tool: "Bash", digest: digest)
    append(url, result("toolu_o", decided: "accept", error: false))
    var got: TranscriptWatch.Result?
    for _ in 0..<2 { got = got ?? w.poll() }
    Thread.sleep(forTimeInterval: 1.7)
    got = got ?? w.poll()
    expect(got == nil, "late: an old call's late copy is not the held call's outcome (got \(String(describing: got)))")
}

// Case 5 (R6): a No at the terminal writes only the bare copy. While Ferry holds the ask it counts at once; after a
// phone's answer (confirming whose answer won) it still waits for a decided copy.
do {
    let url = dir.appendingPathComponent("bare.jsonl")
    try! toolUse("toolu_c", cmd).write(to: url, atomically: true, encoding: .utf8)
    let held = TranscriptWatch(url: url, tool: "Bash", digest: digest)
    let confirm = TranscriptWatch(url: url, tool: "Bash", digest: digest)
    _ = held.poll(bareCounts: true); _ = confirm.poll()
    append(url, result("toolu_c", decided: nil, error: true))
    let r = held.poll(bareCounts: true)
    expect(r == .answered(accepted: false, source: "unknown", countdown: false, interrupted: false), "bare: a held ask takes the bare No at once (got \(String(describing: r)))")
    expect(confirm.poll() == nil, "bare: a phone's confirm still waits for the decided copy")
}

try? FileManager.default.removeItem(at: dir)
print(failures == 0 ? "ALL PASS" : "\(failures) FAILED")
exit(failures == 0 ? 0 : 1)
