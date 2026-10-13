# Display switching fix: design

Owner report (2026-10-11): with a second screen attached (27-V1, extended), he could not switch the phone's Screen view to it.

Found in code:
- The only display picker (PRD SCR-5) sits inside the Menu whose label is the grey status text ("Auto · 30 fps · in step") in Ferry/Modes/Screen.swift:29-35. Nothing marks that text as a control.
- In landscape (vSize compact) that whole bar is hidden, so there is no way to switch at all.
- The display list comes only from Welcome. The host never sends HostEvent.displays, and the phone ignores it (Ferry/Connection/MacConnection.swift:236). A screen plugged in or removed after connecting is invisible until reconnect; a removed screen being streamed leaves a frozen picture.

Planned change:
1. Host: HostController observes NSApplication.didChangeScreenParametersNotification on the main thread, reads SystemInfo.displays(), and when the list differs from the last one sent calls HostCore.displaysChanged(list), which broadcasts .displays(list) to every control session. One log line "displays <n> <names>".
2. Phone: MacConnection gains `private(set) var displays: [DisplayInfo]`, set from Welcome and from the .displays event. ScreenSession.start and the layout engine's absolute moves read connection.displays instead of welcome.displays.
3. FerryKit: a pure helper `DisplayInfo.resolve(_ chosen: UInt32?, in: [DisplayInfo]) -> DisplayInfo?` (chosen if present, else main, else first), unit tested; ScreenSession uses it.
4. UI: a Display button inside the glass pill already floating on the picture (top trailing, next to zoom), so it shows in portrait and landscape alike, only with two or more displays. Icon plus the display's name (one line, truncated), a Menu listing each display with a checkmark on the shown one. The Display picker leaves the status menu (one place per control); Quality stays there.
5. Fallback: ScreenView watches connection.displays. If the display being shown is gone, it clears the choice, restarts on the main display, and shows the notice "<name> was disconnected. Showing <main name>."
6. Host streamer: when the SCStream stops because its display went offline, it does not send the raw "The screen stopped: ..." error, since the phone handles that case.

Testing: FerryKit unit tests for resolve; then the simulator against the real Ferry Host with the 27-V1 attached: picker visible in portrait and landscape, switching both ways changes the picture (frame aspect 1920x1080 vs 1470x956), Touch mode taps land on the chosen display (pointer location read on the Mac). Plug and unplug are simulated with a throwaway virtual display (CGVirtualDisplay) so the owner's real screens are not touched.
