"""Lane tty: each pure rule's test must fail with its fix removed (method: "a gate must fail when its fix is reverted").
Copies FerryKit (sources, tests, Package.swift) into build/tty/ferrykit-mut, so no other lane's build ever sees a mutant,
applies one mutation at a time to the copy's Code/TerminalTyping.swift, runs `swift test --filter TerminalTypingTests`
there, and records which tests failed.
Usage: python3 -I docs/lanes/tty/mutants.py   Output: docs/lanes/tty/mutants.json"""
import json
import pathlib
import shutil
import subprocess
import sys
import time

ROOT = pathlib.Path("/Users/hatim/Desktop/ferry")
COPY = ROOT / "build/tty/ferrykit-mut"
SRC = COPY / "Sources/FerryKit/Code/TerminalTyping.swift"
MUTANTS = {
    "sanitize keeps ESC": ("if v < 0x20 || v == 0x7F", "if (v < 0x20 && v != 0x1B) || v == 0x7F"),
    "footer words not required": ("(footer.count <= maxFooter && footer.contains(where: { f in footerWords.contains { f.lowercased().contains($0) } }))",
                                  "(footer.count <= maxFooter)"),
    "menu rows read as a draft": ("if numbered.count >= 2 { return .blocked(.menu) }", "if numbered.count >= 99 { return .blocked(.menu) }"),
    "suggestion read as a draft": ("let suggestion = !shell && hinted &&", "let suggestion = false && !shell && hinted &&"),
    # Gate 3 as a probe (lead decision 05:21, lane tty-ferry-2).
    "hint decides only for one line": ("let suggestion = !shell && hinted && out.contains", "let suggestion = out.count == 1 && !shell && hinted && out.contains"),
    "old Try look taken as a suggestion": ("let suggestion = !shell && hinted && out.contains { !$0.trimmingCharacters(in: .whitespaces).isEmpty }",
                                           "let suggestion = !shell && ((out.first?.hasPrefix(\"Try \\\"\") ?? false) || hinted && out.contains { !$0.trimmingCharacters(in: .whitespaces).isEmpty })"),
    "probe: unclear box goes on unprobed": ("        return .probe\n", "        return .empty\n"),
    "probe: a known draft probed again": ("if let knownDraft, knownDraft == box.lines { return .draft }", "_ = knownDraft"),
    "probe: a known suggestion probed again": ("if let knownSuggestion, knownSuggestion == box.lines { return .empty }", "_ = knownSuggestion"),
    # Code review fixes (docs/reviews/tty-code-review.md).
    "F5: a session in front is probed": ("        if current { return .draft }\n", "        _ = current\n"),
    "F5: a slash command is probed": ("if box.selectedCommand != nil || t.hasPrefix(\"/\") || t.hasPrefix(\"!\") ||", "if box.selectedCommand != nil || t.hasPrefix(\"!\") ||"),
    "F3: one clock for every wait": ("if r != reason { reason = r; since = r == nil ? nil : now }", "if since == nil { reason = r; since = now }"),
    "F16: vim config ignored": ("return (o[\"editorMode\"] as? String)?.lowercased() == \"vim\"", "return o.isEmpty && false"),
    "F22: the hint counts as empty after a paste": ("if box.isBlank || (before.map { box.lines == $0.lines } ?? false) { return 0 }", "if box.isEmpty || (before.map { box.lines == $0.lines } ?? false) { return 0 }"),
    "probe: suggestion not recognised": ("if after.lines.count == 1, after.lines[0].trimmingCharacters(in: .whitespaces) == probeKey { return .suggestion }", "_ = 0"),
    "probe: only a key at the end is a draft": ("while p < b.count, a[p] == b[p] { p += 1 }", "p = b.count"),
    "probe: any extra key reads as a draft": ("guard String(a[p]) == probeKey, Array(a[(p + 1)...]) == Array(b[p...]) else { return .other }", "_ = p"),
    "probe: draft undo not checked": ("case .draft: return after.lines == before.lines", "case .draft: return true"),
    "probe: suggestion undo not checked": ("case .suggestion: return after.isEmpty || after.lines == before.lines", "case .suggestion: return true"),
    "continuation indent not required": ("guard l.count >= 2, isGap(l[l.startIndex]), isGap(l[l.index(after: l.startIndex)]) else { return .blocked(obstacle(lines)) }", "_ = 0"),
    "exact match keeps whitespace": ("let have = letters(box.text)", "let have = box.text.replacingOccurrences(of: \"\\n\", with: \" \")"),
    "an old pasted label accepted": ("if !expected.text.isEmpty, newPasted.count == 1, pastedLabels(box.text).count == 1,", "if !expected.text.isEmpty, pastedLabels(box.text).count == 1,"),
    "take back whatever is there": ("guard left.isEmpty || letters(expected.text).hasPrefix(left) else { return nil }", "_ = left"),
    "mode cycle never stops": ("if presses >= 1, let first = seen.first ?? nil, now == first { return .stop(now) }", "_ = presses"),
    "typing gate ignores the current session": ("if f.current, f.keyboardQuiet < quietNeeded {\n", "if f.keyboardQuiet < quietNeeded {\n"),
    "F3: the wait reason ignores the current session": ("if f.current, f.keyboardQuiet < quietNeeded { return .typing }", "if f.keyboardQuiet < quietNeeded { return .typing }"),
    "draft does not wait": ("if f.draft { return f.waited >= queueLimit ? .fail(.draft) : .wait(.draft) }", "_ = 0"),
    "suspended reads as foreground": ("if f.stopped { return .suspended }", "_ = 0"),
    "no-break space not accepted": ("func isGap(_ c: Character) -> Bool { c == \" \" || c == \"\\u{00A0}\" }", "func isGap(_ c: Character) -> Bool { c == \" \" }"),
    "empty-input hint ignored": ("let hinted = footer.contains", "let hinted = false && footer.contains"),
    "history search in the footer ignored": ("if footer.contains(where: { $0.lowercased().contains(\"search prompts\")", "if false, footer.contains(where: { $0.lowercased().contains(\"search prompts\")"),
    "menus named after dialogs": ("        if t.contains(\"select model\") || t.contains(\"\\n  rewind\")", "        if false, t.contains(\"select model\") || t.contains(\"\\n  rewind\")"),
    "gate 0 off (types during a turn)": ("if f.busy { return f.waited >= busyLimit ? .fail(.busy) : .wait(.busy) }", "_ = 0"),
    "command list's selected row not checked": ("guard sel.contains(where: { $0.caseInsensitiveCompare(name) == .orderedSame }) else { return .other }", "_ = sel"),
    "named rule not a rule": ("return t.wholeMatch(of: /─{4,} [^─]+ ─+/) != nil", "return false"),
    "model with an argument allowed": ("if name == \"model\" || name == \"effort\" || name == \"fast\" { return .modelOrEffort }",
                                       "if arg.isEmpty, name == \"model\" || name == \"effort\" { return .modelOrEffort }"),
    # Broadcast Input (review F7, lead decision 06:23, lane tty-ferry-3). Run alone: mutants.py F7
    "F7: plan ignores the session count": ("guard sessions > 1 else { return .none }", "_ = sessions"),
    "F7: Esc and Shift+Tab watched like pastes": ("return paste ? .watch : .none", "return .watch"),
    "F7: keys go after broadcast was seen": ("if seenRecently { return .refuse }", "if seenRecently, paste { return .refuse }"),
    "F7: memory never expires": ("return now.timeIntervalSince(t) < TerminalTyping.broadcastMemory", "return now.timeIntervalSince(t) < .infinity"),
    "F7: memory for every window": ("guard let t = seen[window] else { return false }", "guard let t = seen.values.max() else { return false }"),
    "F7: insertion rule off": ("for i in lo...hi where Array(a[i..<(i + n.count)]) == n {", "for i in lo...hi where false && Array(a[i..<(i + n.count)]) == n {"),
    "F7: short words inserted without a prompt mark": ("if n.count >= echoMinimum || a[..<i].contains(where: { promptMarks.contains($0) }) { return true }",
                                                       "if true || a[..<i].isEmpty { return true }"),
    "F7: replacement after a prompt mark off": ("if m < p, promptMarks.contains(a[m]) { return true }", "if false, m < p, promptMarks.contains(a[m]) { return true }"),
    "F7: replacement after any character": ("if m < p, promptMarks.contains(a[m]) { return true }", "if m < p { return true }"),
    "F7: count rule ignores the replaced lines": ("> occurrences(end, in: letters(removed.joined())) { return true }", "> 0 { return true }"),
    "F7: count rule off": ("if occurrences(end, in: letters(added.joined()))", "if false, occurrences(end, in: letters(added.joined()))"),
    "F7: short words matched by count": ("guard n.count >= echoMinimum else { return false }", "_ = 0"),
    "F7: old labels count as new": ("return !pastedLabels(new).subtracting(pastedLabels(old)).isEmpty || !imageLabels(new).subtracting(imageLabels(old)).isEmpty",
                                    "return !pastedLabels(new).isEmpty || !imageLabels(new).isEmpty"),
    "F7: label rule off": ("return !pastedLabels(new).subtracting(pastedLabels(old)).isEmpty || !imageLabels(new).subtracting(imageLabels(old)).isEmpty",
                           "return false && old.isEmpty && new.isEmpty"),
    "F7: lines that moved count as new": ("if let n = pool[l], n > 0 { pool[l] = n - 1 } else { out.append(l) }", "out.append(l)"),
    "F7: restored ignores lost letters": ("if letters(tail(now).joined()).unicodeScalars.count >= letters(tail(before).joined()).unicodeScalars.count { return true }",
                                          "if true { return true }"),
    "F7: restored does not look for Ferry's text": ("guard !typed.contains(where: { echoed($0, before: before, after: now) }) else { return false }", "_ = typed"),
    "F7: probe broadcast without the Backspace half": ("echoed(probeKey, before: before, after: afterKey) && restored([probeKey], before: before, now: afterBackspace)",
                                                       "echoed(probeKey, before: before, after: afterKey) || afterBackspace.isEmpty"),
    "F7: an emptied Claude box not restored": ("if case .prompt(let x) = read(before), case .prompt(let y) = read(now) { return x.isEmpty && y.isEmpty }", "_ = 0"),
    "F7: sessions missing from a reading judged": ("guard let b = before[id], let a = after[id] else { return false }",
                                                   "let b = before[id] ?? \"\", a = after[id] ?? \"\""),
}


def run():
    p = subprocess.run(["swift", "test", "--filter", "TerminalTypingTests"], cwd=COPY, capture_output=True, text=True, timeout=900)
    out = p.stdout + p.stderr
    failed = sorted({l.split("Test ")[1].split("(")[0] for l in out.splitlines() if "✘ Test " in l and "recorded an issue" not in l and "(" in l})
    return p.returncode, failed, out


def main():
    COPY.mkdir(parents=True, exist_ok=True)
    for part in ("Sources", "Tests"):
        shutil.rmtree(COPY / part, ignore_errors=True)
        shutil.copytree(ROOT / "FerryKit" / part, COPY / part)
    shutil.copy2(ROOT / "FerryKit/Package.swift", COPY / "Package.swift")
    original = SRC.read_text()
    # One group only (a name prefix, e.g. "F7"): the other records are kept from the last full run.
    only = sys.argv[1] if len(sys.argv) > 1 else None
    out = ROOT / "docs/lanes/tty/mutants.json"
    res = json.loads(out.read_text()) if only and out.exists() else {}
    try:
        code, failed, _ = run()
        res["baseline"] = {"exit": code, "failed": failed}
        for name, (a, b) in MUTANTS.items():
            if only and not name.startswith(only):
                continue
            if a not in original:
                res[name] = {"error": "pattern not found"}
                continue
            SRC.write_text(original.replace(a, b, 1))
            code, failed, out = run()
            res[name] = {"exit": code, "failed": failed, "caught": code != 0}
            if code != 0 and not failed:
                res[name]["note"] = out[-400:]
            print(name, res[name], flush=True)
    finally:
        SRC.write_text(original)
    res["restored"] = SRC.read_text() == original
    (ROOT / "docs/lanes/tty/mutants.json").write_text(json.dumps(res, indent=1))
    print(json.dumps({k: v.get("caught", v) if isinstance(v, dict) else v for k, v in res.items()}, indent=1))


if __name__ == "__main__":
    main()
