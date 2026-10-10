import Foundation

/// The starter layouts (LAY-19, MED-6). Their IDs are fixed, so the phone can tell whether one is still installed.
extension Layout {
    public static let presentationID = UUID(uuidString: "6F1C2A8E-0001-4F65-9C1E-5A0C7E1A0001")!
    public static let videoID = UUID(uuidString: "6F1C2A8E-0002-4F65-9C1E-5A0C7E1A0002")!
    public static let gameID = UUID(uuidString: "6F1C2A8E-0003-4F65-9C1E-5A0C7E1A0003")!

    public static var starters: [Layout] { [presentation, video, gameWASD] }

    public static func isStarter(_ id: UUID) -> Bool { [presentationID, videoID, gameID].contains(id) }

    /// Keynote, PowerPoint and Google Slides share these keys: arrows to move, B for a black screen.
    /// ⌥⌘P plays from the current slide in Keynote.
    public static var presentation: Layout {
        Layout(
            id: presentationID, name: "Presentation", background: .paper, orientation: .portrait,
            controls: [
                button("6F1C2A8E-1001-4F65-9C1E-5A0C7E1A0001", "Next slide", nil, .key(KeyPress(KeyCode.right)),
                       NormalizedFrame(x: 0.06, y: 0.12, width: 0.88, height: 0.40), repeats: false),
                button("6F1C2A8E-1002-4F65-9C1E-5A0C7E1A0001", "Back", nil, .key(KeyPress(KeyCode.left)),
                       NormalizedFrame(x: 0.06, y: 0.56, width: 0.42, height: 0.14), repeats: false),
                button("6F1C2A8E-1003-4F65-9C1E-5A0C7E1A0001", "Black screen", nil, .key(KeyPress(KeyCode.b)),
                       NormalizedFrame(x: 0.52, y: 0.56, width: 0.42, height: 0.14), repeats: false),
                button("6F1C2A8E-1004-4F65-9C1E-5A0C7E1A0001", "Start from here", nil, .key(KeyPress(KeyCode.p, modifiers: [.option, .command])),
                       NormalizedFrame(x: 0.06, y: 0.74, width: 0.88, height: 0.12), repeats: false),
            ],
            linkedApps: ["com.apple.iWork.Keynote", "com.microsoft.Powerpoint"],
            showsTimer: true
        )
    }

    /// Seek, J K L, play or pause, full screen and mute, for YouTube in a browser and most video players.
    public static var video: Layout {
        let row = 0.76, rowH = 0.17
        return Layout(
            id: videoID, name: "Video", background: .night, orientation: .landscape,
            controls: [
                button("6F1C2A8E-2001-4F65-9C1E-5A0C7E1A0002", "Seek back", "gobackward", .key(KeyPress(KeyCode.left)),
                       NormalizedFrame(x: 0.04, y: 0.16, width: 0.2, height: 0.54), repeats: true),
                button("6F1C2A8E-2002-4F65-9C1E-5A0C7E1A0002", "Play or pause", "playpause", .key(KeyPress(KeyCode.space)),
                       NormalizedFrame(x: 0.28, y: 0.16, width: 0.44, height: 0.54), repeats: false),
                button("6F1C2A8E-2003-4F65-9C1E-5A0C7E1A0002", "Seek forward", "goforward", .key(KeyPress(KeyCode.right)),
                       NormalizedFrame(x: 0.76, y: 0.16, width: 0.2, height: 0.54), repeats: true),
                button("6F1C2A8E-2004-4F65-9C1E-5A0C7E1A0002", "Back 10 s", nil, .key(KeyPress(KeyCode.j)),
                       NormalizedFrame(x: 0.04, y: row, width: 0.164, height: rowH), repeats: false),
                button("6F1C2A8E-2005-4F65-9C1E-5A0C7E1A0002", "Pause", nil, .key(KeyPress(KeyCode.k)),
                       NormalizedFrame(x: 0.228, y: row, width: 0.164, height: rowH), repeats: false),
                button("6F1C2A8E-2006-4F65-9C1E-5A0C7E1A0002", "Ahead 10 s", nil, .key(KeyPress(KeyCode.l)),
                       NormalizedFrame(x: 0.416, y: row, width: 0.164, height: rowH), repeats: false),
                button("6F1C2A8E-2007-4F65-9C1E-5A0C7E1A0002", "Full screen", nil, .key(KeyPress(KeyCode.f)),
                       NormalizedFrame(x: 0.608, y: row, width: 0.164, height: rowH), repeats: false),
                button("6F1C2A8E-2008-4F65-9C1E-5A0C7E1A0002", "Mute", nil, .key(KeyPress(KeyCode.m)),
                       NormalizedFrame(x: 0.796, y: row, width: 0.164, height: rowH), repeats: false),
            ],
            linkedApps: ["com.apple.QuickTimePlayerX", "org.videolan.vlc", "com.colliderli.iina"]
        )
    }

    /// WASD on a joystick, a Look region in relative mode for the camera, and four held buttons.
    public static var gameWASD: Layout {
        // Round controls are square on a 734 × 372 point canvas (iPhone 15 Pro, landscape, inside the safe area).
        let bw = 72.0 / 734, bh = 72.0 / 372
        return Layout(
            id: gameID, name: "Game WASD", background: .night, orientation: .landscape,
            controls: [
                Control(id: UUID(uuidString: "6F1C2A8E-3001-4F65-9C1E-5A0C7E1A0003")!,
                        kind: .joystick(StickConfig(drives: .keys, keys: .wasd, deadZone: 0.18, directions: .eight)),
                        frame: NormalizedFrame(x: 0.055, y: 0.33, width: 176.0 / 734, height: 176.0 / 372), label: "Move"),
                Control(id: UUID(uuidString: "6F1C2A8E-3002-4F65-9C1E-5A0C7E1A0003")!,
                        kind: .touchRegion(TouchRegionConfig(mode: .relative, speed: 1.6, tapClicks: false)),
                        frame: NormalizedFrame(x: 0.3, y: 0.06, width: 0.36, height: 0.6), label: "Look"),
                button("6F1C2A8E-3003-4F65-9C1E-5A0C7E1A0003", "Space", nil, .key(KeyPress(KeyCode.space)),
                       NormalizedFrame(x: 0.83, y: 0.56, width: bw, height: bh), repeats: true),
                button("6F1C2A8E-3004-4F65-9C1E-5A0C7E1A0003", "E", nil, .key(KeyPress(KeyCode.e)),
                       NormalizedFrame(x: 0.72, y: 0.66, width: bw, height: bh), repeats: true),
                button("6F1C2A8E-3005-4F65-9C1E-5A0C7E1A0003", "R", nil, .key(KeyPress(KeyCode.r)),
                       NormalizedFrame(x: 0.78, y: 0.3, width: bw, height: bh), repeats: true),
                button("6F1C2A8E-3006-4F65-9C1E-5A0C7E1A0003", "Run", nil, .key(KeyPress(KeyCode.shift)),
                       NormalizedFrame(x: 0.67, y: 0.4, width: 60.0 / 734, height: 60.0 / 372), repeats: true),
            ]
        )
    }

    private static func button(_ id: String, _ label: String, _ icon: String?, _ action: ControlAction, _ frame: NormalizedFrame,
                               repeats: Bool) -> Control {
        Control(id: UUID(uuidString: id)!, kind: .button(ButtonConfig(action: action, repeatWhileHeld: repeats)),
                frame: frame, label: label, icon: icon)
    }
}
