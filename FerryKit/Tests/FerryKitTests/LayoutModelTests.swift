import Foundation
import Testing
@testable import FerryKit

@Suite("Layout model and file format")
struct LayoutModelTests {
    /// One control of every kind, every action shape and every Ferry action.
    static var kitchenSink: Layout {
        var controls: [Control] = [
            Control(kind: .button(ButtonConfig(action: .key(KeyPress(KeyCode.p, modifiers: [.option, .command])), repeatWhileHeld: false)),
                    frame: NormalizedFrame(x: 0.1, y: 0.1, width: 0.2, height: 0.1), label: "Start", icon: "play"),
            Control(kind: .button(ButtonConfig(action: .combo([KeyCode.shift, KeyCode.w]))),
                    frame: NormalizedFrame(x: 0.3, y: 0.1, width: 0.2, height: 0.1), label: "Sprint"),
            Control(kind: .button(ButtonConfig(action: .sequence([SequenceStep(KeyPress(KeyCode.escape)),
                                                                  SequenceStep(KeyPress(KeyCode.s, modifiers: .command), delayMs: 250)]))),
                    frame: NormalizedFrame(x: 0.5, y: 0.1, width: 0.2, height: 0.1), label: "Save"),
            Control(kind: .joystick(StickConfig(drives: .keys, keys: .arrows, deadZone: 0.3, directions: .four)),
                    frame: NormalizedFrame(x: 0.1, y: 0.3, width: 0.3, height: 0.3), label: "Move"),
            Control(kind: .tiltStick(StickConfig(drives: .pointer, deadZone: 0.1, pointerSpeed: 2, sensitivity: 0.8)),
                    frame: NormalizedFrame(x: 0.5, y: 0.3, width: 0.3, height: 0.3), label: "Steer"),
            Control(kind: .touchRegion(TouchRegionConfig(mode: .absolute, speed: 2, tapClicks: true)),
                    frame: NormalizedFrame(x: 0, y: 0.6, width: 0.5, height: 0.2), label: "Point"),
            Control(kind: .clickRegion(ClickRegionConfig(button: .combined, press: .double)),
                    frame: NormalizedFrame(x: 0.5, y: 0.6, width: 0.2, height: 0.2), label: "Click"),
            Control(kind: .scrollRegion(ScrollRegionConfig(axis: .horizontal, speed: 2.5)),
                    frame: NormalizedFrame(x: 0.7, y: 0.6, width: 0.3, height: 0.1), label: "Scroll"),
            Control(kind: .slider(SliderConfig(binding: .brightness)),
                    frame: NormalizedFrame(x: 0.7, y: 0.7, width: 0.3, height: 0.1), label: "Light"),
        ]
        for (i, f) in (FerryAction.fixed + [.openApp(bundleID: "com.apple.Music", name: "Music"), .shortcut(id: "ABC-1", name: "Lights")]).enumerated() {
            controls.append(Control(kind: .button(ButtonConfig(action: .ferry(f))),
                                    frame: NormalizedFrame(x: Double(i % 10) * 0.1, y: 0.85, width: 0.1, height: 0.1), label: f.title))
        }
        return Layout(name: "Everything", background: .tint2, orientation: .any, controls: controls,
                      linkedApps: ["com.apple.iWork.Keynote"], locked: true,
                      exitButton: ExitButtonSettings(size: 56, fadeDelay: 5, restingOpacity: 0.3), showsTimer: true)
    }

    @Test func roundTripKeepsEverything() throws {
        let original = Self.kitchenSink
        let data = try original.fileData()
        let back = try Layout.decode(data)
        #expect(back == original)
        // And a second trip is byte-identical: sorted keys make files diff cleanly.
        #expect(try back.fileData() == data)
    }

    @Test func fileReadsPlainly() throws {
        let json = String(decoding: try Layout.presentation.fileData(), as: UTF8.self)
        #expect(json.contains("\"format\" : \"ferry.layout\""))
        #expect(json.contains("\"version\" : 1"))
        #expect(json.contains("\"modifiers\" : [\n"))
        #expect(json.contains("\"option\""))
        #expect(json.contains("\"type\" : \"button\""))
    }

    @Test func handWrittenFileDecodes() throws {
        let json = """
        {"format": "ferry.layout", "version": 1, "name": "  Keys  ",
         "controls": [
           {"type": "button", "label": "Undo", "frame": {"x": 0.1, "y": 0.1, "width": 0.3, "height": 0.2},
            "config": {"action": {"type": "key", "key": {"code": 6, "modifiers": ["command"]}}, "repeatWhileHeld": false}},
           {"type": "joystick", "label": "Move", "frame": {"x": 0.5, "y": 0.5, "width": 0.4, "height": 0.4},
            "config": {"drives": "keys"}},
           {"type": "button", "label": "Volume", "frame": {"x": 0, "y": 0, "width": 0.1, "height": 0.1},
            "config": {"action": {"type": "ferry", "ferry": {"do": "volumeUp"}}, "repeatWhileHeld": true}}
         ]}
        """
        let l = try Layout.decode(Data(json.utf8))
        #expect(l.name == "Keys")
        #expect(l.orientation == .any)
        #expect(l.background == .paper)
        #expect(l.controls.count == 3)
        #expect(l.controls[0].kind == .button(ButtonConfig(action: .key(KeyPress(KeyCode.z, modifiers: .command)), repeatWhileHeld: false)))
        #expect(l.controls[1].kind == .joystick(StickConfig()))
        #expect(l.controls[2].summary == "Volume up")
        #expect(l.validationIssues().isEmpty)
    }

    @Test func startersAreValid() throws {
        #expect(Layout.starters.map(\.name) == ["Presentation", "Video", "Game WASD"])
        for l in Layout.starters {
            #expect(l.validationIssues().isEmpty, "\(l.name): \(l.validationIssues())")
            #expect(Layout.isStarter(l.id))
            #expect(try Layout.decode(l.fileData()) == l)
            // No two controls overlap, so every touch has one owner.
            for (i, a) in l.controls.enumerated() {
                for b in l.controls[(i + 1)...] {
                    #expect(!a.frame.intersects(b.frame), "\(l.name): \(a.label) overlaps \(b.label)")
                }
            }
        }
    }

    @Test func startersSendWhatThePRDSays() {
        let p = Layout.presentation
        #expect(p.showsTimer)
        #expect(p.linkedApps.contains("com.apple.iWork.Keynote"))
        #expect(p.controls.map(\.summary) == ["→", "←", "B", "⌥⌘P"])

        let v = Layout.video
        let videoKeys = Set(v.controls.flatMap(\.kind.keyCodes))
        #expect(videoKeys == [KeyCode.left, KeyCode.right, KeyCode.j, KeyCode.k, KeyCode.l, KeyCode.space, KeyCode.f, KeyCode.m])

        let g = Layout.gameWASD
        guard case .joystick(let stick) = g.controls[0].kind else { Issue.record("no joystick"); return }
        #expect(stick.keys == .wasd)
        #expect(stick.directions == .eight)
        guard case .touchRegion(let look) = g.controls[1].kind else { Issue.record("no look region"); return }
        #expect(look.mode == .relative)
        #expect(!look.tapClicks)
        #expect(Set(g.controls.flatMap(\.kind.keyCodes)) == [KeyCode.w, KeyCode.a, KeyCode.s, KeyCode.d, KeyCode.space, KeyCode.e, KeyCode.r, KeyCode.shift])
    }

    @Test func framesClampIntoTheCanvas() {
        #expect(NormalizedFrame(x: -0.2, y: 0.5, width: 0.3, height: 0.2).clamped() == NormalizedFrame(x: 0, y: 0.5, width: 0.3, height: 0.2))
        // Too wide: shrunk to the canvas and moved to its edge.
        #expect(NormalizedFrame(x: 0.4, y: 0, width: 1.5, height: 0.2).clamped() == NormalizedFrame(x: 0, y: 0, width: 1, height: 0.2))
        // Hanging off the far edge: moved back, never shrunk.
        let moved = NormalizedFrame(x: 0.9, y: 0.95, width: 0.3, height: 0.2).clamped()
        #expect(abs(moved.x - 0.7) < 1e-12 && abs(moved.y - 0.8) < 1e-12 && moved.width == 0.3 && moved.height == 0.2)
        // Too small: grown to the minimum side.
        #expect(NormalizedFrame(x: 0.5, y: 0.5, width: 0, height: -1).clamped().width == NormalizedFrame.minSide)
        // Not a number: a small centred frame.
        let nan = NormalizedFrame(x: .nan, y: .infinity, width: .nan, height: 0.2).clamped()
        #expect(nan.width == 0.2 && abs(nan.x - 0.4) < 1e-12 && abs(nan.y - 0.4) < 1e-12)
    }

    @Test func decodingClampsWhatAHandEditedFileGetsWrong() throws {
        var l = Layout(name: "Edges", controls: [
            Control(kind: .joystick(StickConfig(deadZone: 3, pointerSpeed: -1)), frame: NormalizedFrame(x: 2, y: -1, width: 0.5, height: 0.5), label: "   "),
        ], exitButton: ExitButtonSettings(size: 400, fadeDelay: -5, restingOpacity: 0))
        l.linkedApps = ["com.apple.Safari", " com.apple.Safari ", ""]
        let back = try Layout.decode(try JSONEncoder().encode(l))
        let c = back.controls[0]
        #expect(c.frame == NormalizedFrame(x: 0.5, y: 0, width: 0.5, height: 0.5))
        #expect(c.label == "Joystick")
        guard case .joystick(let s) = c.kind else { Issue.record("kind changed"); return }
        #expect(s.deadZone == StickConfig.deadZoneRange.upperBound)
        #expect(s.pointerSpeed == StickConfig.speedRange.lowerBound)
        #expect(back.exitButton == ExitButtonSettings(size: 72, fadeDelay: 0, restingOpacity: 0.15))
        #expect(back.linkedApps == ["com.apple.Safari"])
    }

    @Test func snapsToTheGrid() {
        // A 22-point grid on a 440 × 880 canvas: steps of 0.05 and 0.025.
        let f = NormalizedFrame(x: 0.12, y: 0.31, width: 0.33, height: 0.11).snapped(gridX: 0.05, gridY: 0.025)
        #expect(abs(f.x - 0.1) < 1e-9 && abs(f.y - 0.3) < 1e-9 && abs(f.width - 0.35) < 1e-9 && abs(f.height - 0.1) < 1e-9)
        // Past the far edge: the last grid line that fits.
        let edge = NormalizedFrame(x: 0.93, y: 0.99, width: 0.2, height: 0.1).snapped(gridX: 0.05, gridY: 0.025)
        #expect(abs(edge.x - 0.8) < 1e-9 && abs(edge.maxX - 1) < 1e-9 && abs(edge.y - 0.9) < 1e-9)
        // Never smaller than one step.
        #expect(abs(NormalizedFrame(x: 0, y: 0, width: 0.001, height: 0.001).snapped(gridX: 0.05, gridY: 0.05).width - 0.05) < 1e-9)
    }

    @Test func refusesNewerAndUnknownVersions() throws {
        func file(version: Int) throws -> Data {
            var obj = try JSONSerialization.jsonObject(with: Layout.video.fileData()) as! [String: Any]
            obj["version"] = version
            return try JSONSerialization.data(withJSONObject: obj)
        }
        #expect(throws: LayoutFileError.newerVersion(2)) { try Layout.decode(try file(version: 2)) }
        #expect(throws: LayoutFileError.unsupportedVersion(0)) { try Layout.decode(try file(version: 0)) }
        #expect(try Layout.decode(try file(version: 1)) == Layout.video)
        #expect(LayoutFileError.newerVersion(2).message == "This layout was made with a newer Ferry. Update Ferry to open it.")
    }

    @Test func refusesWhatIsNotALayout() {
        #expect(throws: LayoutFileError.notALayout) { try Layout.decode(Data("not json".utf8)) }
        #expect(throws: LayoutFileError.notALayout) { try Layout.decode(Data(#"{"name": "x", "version": 1}"#.utf8)) }
        #expect(throws: LayoutFileError.notALayout) { try Layout.decode(Data("[1, 2]".utf8)) }
        #expect(throws: LayoutFileError.damaged) {
            try Layout.decode(Data(#"{"format": "ferry.layout", "version": 1, "controls": [{"type": "warp", "frame": {"x":0,"y":0,"width":1,"height":1}}]}"#.utf8))
        }
        #expect(throws: LayoutFileError.tooLarge) { try Layout.decode(Data(count: Layout.maxFileBytes + 1)) }
    }

    @Test func listsAreCountedBeforeTheyAreBuilt() throws {
        let one = try JSONSerialization.jsonObject(with: Layout.video.fileData()) as! [String: Any]
        let control = (one["controls"] as! [Any])[0]
        var tooMany = one
        tooMany["controls"] = Array(repeating: control, count: Layout.maxControls + 1)
        #expect(throws: LayoutFileError.damaged) { try Layout.decode(try JSONSerialization.data(withJSONObject: tooMany)) }
        var atLimit = one
        atLimit["controls"] = Array(repeating: control, count: Layout.maxControls)
        #expect(try Layout.decode(try JSONSerialization.data(withJSONObject: atLimit)).controls.count == Layout.maxControls)
        var empty = one
        empty["controls"] = NSNull()
        #expect(try Layout.decode(try JSONSerialization.data(withJSONObject: empty)).controls.isEmpty)

        // Long combos and sequences are cut to the limit, as before, without decoding the rest.
        let combo = try JSONDecoder().decode(ControlAction.self, from: Data(#"{"type": "combo", "codes": [\#((0..<500).map(String.init).joined(separator: ","))]}"#.utf8))
        #expect(combo == .combo(Array(0..<UInt16(ControlAction.maxComboKeys))))
        let step = #"{"key": {"code": 0, "modifiers": []}, "delayMs": 0}"#
        let seq = try JSONDecoder().decode(ControlAction.self, from: Data(#"{"type": "sequence", "steps": [\#(Array(repeating: step, count: 400).joined(separator: ","))]}"#.utf8))
        guard case .sequence(let steps) = seq else { Issue.record("not a sequence"); return }
        #expect(steps.count == ControlAction.maxSequenceSteps)
    }

    @Test func duplicateIDsInAFileAreSeparated() throws {
        let c = Control(kind: .button(ButtonConfig(action: .key(KeyPress(KeyCode.a)))), frame: NormalizedFrame(x: 0, y: 0, width: 0.1, height: 0.1), label: "A")
        let l = Layout(name: "Twins", controls: [c, c])
        let back = try Layout.decode(try l.fileData())
        #expect(back.controls[0].id != back.controls[1].id)
    }

    @Test func duplicateMakesAnUnlockedCopy() {
        var l = Layout.gameWASD
        l.locked = true
        let copy = l.duplicated()
        #expect(copy.id != l.id)
        #expect(copy.name == "Game WASD copy")
        #expect(!copy.locked)
        #expect(Set(copy.controls.map(\.id)).isDisjoint(with: l.controls.map(\.id)))
        #expect(copy.controls.map(\.frame) == l.controls.map(\.frame))
    }

    @Test func fileNameIsSafe() {
        #expect(Layout(name: "Keynote / talks: 2026").fileName == "Keynote   talks  2026.ferrylayout")
        #expect(Layout.presentation.fileName == "Presentation.ferrylayout")
    }

    @Test func ferryActionsMapToCommands() {
        #expect(FerryAction.volume(up: true).command(muted: nil) == .stepVolume(up: true))
        #expect(FerryAction.toggleMute.command(muted: true) == .setMuted(false))
        #expect(FerryAction.toggleMute.command(muted: false) == .setMuted(true))
        #expect(FerryAction.lock.command(muted: nil) == .power(.lock))
        #expect(FerryAction.openApp(bundleID: "com.apple.Music", name: "Music").command(muted: nil) == .launchApp(bundleID: "com.apple.Music"))
        #expect(FerryAction.gesture(.missionControl).command(muted: nil) == nil)
        #expect(FerryAction.gesture(.missionControl).inputEvent == .gesture(.missionControl))
        // Destructive power actions are not on offer.
        #expect(!FerryAction.fixed.contains { a in
            if case .power(let p)? = a.command(muted: nil) { return p == .restart || p == .shutDown }
            return false
        })
    }

    @Test func keyPressReadsTheMacWay() {
        #expect(KeyPress(KeyCode.p, modifiers: [.command, .option]).display == "⌥⌘P")
        #expect(KeyPress(KeyCode.z, modifiers: [.command, .shift, .control]).display == "⌃⇧⌘Z")
        #expect(ModifierKeys(names: ModifierKeys([.shift, .function]).names) == [.shift, .function])
    }

    @Test func comboAndSequenceLimits() throws {
        let many = Array(repeating: SequenceStep(KeyPress(KeyCode.a), delayMs: 99_999), count: 50)
        let c = Control(kind: .button(ButtonConfig(action: .sequence(many))), frame: NormalizedFrame(x: 0, y: 0, width: 0.2, height: 0.2), label: "Spam")
        let back = try Layout.decode(try Layout(name: "S", controls: [c]).fileData())
        guard case .button(let b) = back.controls[0].kind, case .sequence(let steps) = b.action else { Issue.record("lost the sequence"); return }
        #expect(steps.count == ControlAction.maxSequenceSteps)
        #expect(steps.allSatisfy { $0.delayMs == SequenceStep.maxDelayMs })
        #expect(ControlAction.combo([KeyCode.a, KeyCode.a, KeyCode.b]).clamped() == .combo([KeyCode.a, KeyCode.b]))
    }

    @Test func validationFindsProblems() {
        let l = Layout(name: "Bad", controls: [
            Control(kind: .button(ButtonConfig(action: .combo([]))), frame: NormalizedFrame(x: 0.9, y: 0, width: 0.5, height: 0.1), label: "Empty"),
            Control(kind: .button(ButtonConfig(action: .key(KeyPress(0x7F)))), frame: NormalizedFrame(x: 0, y: 0, width: 0.1, height: 0.1), label: "Odd"),
        ])
        let issues = l.validationIssues()
        #expect(issues.contains("Empty: sends nothing"))
        #expect(issues.contains("Empty: frame out of range"))
        #expect(issues.contains("Odd: unknown key 127"))
    }
}
