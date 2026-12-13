// From the root, run swiftc -swift-version 6 FerryKit/Sources/FerryKit/Code/TerminalTyping.swift
// spikes/code-queue/main.swift -o build/queue-replay && build/queue-replay
// Uses local S15 captures. Never reads a running terminal or prints its contents.
import Foundation

let root = URL(fileURLWithPath: "spikes/code-term/out", isDirectory: true)
let names = [
    "full/screens/screen-empty.txt", "full/screens/screen-draft.txt",
    "full/screens/auto-after-turn.txt", "full/screens/screen-draft-mid-line.txt",
    "bcast-live/screens/memory, two panes-target-before.txt",
    "bcast-live-try1/screens/memory, two panes-target-before.txt",
]
for name in names {
    guard let text = try? String(contentsOf: root.appendingPathComponent(name), encoding: .utf8) else {
        print(name, "capture unavailable")
        continue
    }
    guard case .prompt(let box) = TerminalTyping.read(text) else { print(name, "no prompt"); continue }
    let current = TerminalTyping.look(box, knownDraft: nil, current: true)
    let other = TerminalTyping.look(box, knownDraft: nil, current: false)
    var facts = TerminalTyping.HoldFacts(draft: current == .draft, current: true, keyboardQuiet: 300)
    facts.unclear = current == .unclear
    let initial = TerminalTyping.hold(facts)
    facts.waited = 120
    print(name, "blank", box.isBlank, "hint", box.isSuggestion, "front", current, "other", other,
          "at send", initial, "at 120s", TerminalTyping.hold(facts))
}
