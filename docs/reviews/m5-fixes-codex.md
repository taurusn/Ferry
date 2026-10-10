Reading additional input from stdin...
OpenAI Codex v0.160.0
--------
workdir: /Users/hatim/Desktop/ferry
model: gpt-5.6-sol
provider: openai
approval: never
sandbox: read-only
reasoning effort: xhigh
reasoning summaries: none
session id: 01a1279d-aca3-7731-b8f4-8c18decb6c29
--------
user
Verify fixes for your review in docs/reviews/m5-codex-final.md. For each of these, one line with OK or NOT OK and why, with file:line: (A1) per-code hold tokens with modifier handover and tapKey on a held key, Ferry/Modes/Layouts/PlayEngine.swift press/release/tapKey; (A2) mouse buttons counted per button, pressButton/releaseButton, click() refusing a held button; (A3) PlaySurface.control(at:) topmost first; (A4) LayoutLibrary.readLayoutFile bounded coordinated read, KeyedDecodingContainer.decodeArray in FerryKit/Sources/FerryKit/Layout/Layout.swift and its use in ControlAction.swift; (B1) FileReceiver abandoned flag and the move under that lock, ControlSession receiver Mutex abandoned synchronously in locked() and end(), closeBulk(); FileSender identity checks against the exact channel so no waiter is installed on a closed channel; (B2) FileReceiver counting every message with overhead and a message cap; (B3) ControlSession oneShotUsed set before routing, plus the 75 s end; (B4) CommandRouter keys by session.sessionToken; (B5) ScreenStreamer: old stream detached and stopped before display metadata swaps, generation Mutex checked in the encoder callback, stream identity check in the output handler, ack timeout calling onEnded which the session uses to stopScreen; (B6) ScreenSession onNeedKeyframe identity-checked. Also report any new bug these changes introduced (deadlocks, races, Swift 6 issues). Real problems only, under 700 words.
warning: Ignoring unknown `features` requirement `ultrafast_mode` from requirements layers: enterprise-managed requirements Fast mode access (rbac-fast-mode), enterprise-managed requirements Ultra Fast mode access (rbac-ultrafast-mode), enterprise-managed requirements Computer History access (rbac-computer-history)
warning: Ignoring unknown `features` requirement `ultrafast_mode` from requirements layers: enterprise-managed requirements Fast mode access (rbac-fast-mode), enterprise-managed requirements Ultra Fast mode access (rbac-ultrafast-mode), enterprise-managed requirements Computer History access (rbac-computer-history)
warning: Under-development features enabled: artifact. Under-development features are incomplete and may behave unpredictably. To suppress this warning, set `suppress_unstable_features_warning = true` in /Users/hatim/.codex/config.toml.
hook: SessionStart
hook: SessionStart Completed
hook: UserPromptSubmit
hook: UserPromptSubmit Completed
codex
I’ll trace each requested invariant through the current code, then cross-check concurrency and Swift 6 behavior for regressions. I’ll report only evidence-backed issues with exact line references.
hook: PreToolUse
hook: PreToolUse Completed
exec
/bin/zsh -lc "sed -n '1,240p' docs/reviews/m5-codex-final.md && rg -n \"hold|tapKey|pressButton|releaseButton|func click|control\\(at:|readLayoutFile|decodeArray|abandoned|FileReceiver|FileSender|oneShotUsed|75|sessionToken|ScreenStreamer|generation|onEnded|onNeedKeyframe|closeBulk|func end\\(\" Ferry FerryKit -g '*.swift'" in /Users/hatim/Desktop/ferry
 succeeded in 0ms:
# M5 code review and fix verification, Codex

## A. M5 Layout findings

1. **Major** — [PlayEngine.swift:16](/Users/hatim/Desktop/ferry/Ferry/Modes/Layouts/PlayEngine.swift:16), [PlayEngine.swift:150](/Users/hatim/Desktop/ferry/Ferry/Modes/Layouts/PlayEngine.swift:150), [PlayEngine.swift:170](/Users/hatim/Desktop/ferry/Ferry/Modes/Layouts/PlayEngine.swift:170): held keys are counted only by key code; the first control’s modifiers remain authoritative. Hold ⌘S, then hold plain S, then release ⌘S: the host continues repeating ⌘S while only plain S remains touched. A non-repeating tap of the same held key can similarly replace the host repeat modifiers. Track all owners and modifier sets per code; when the effective owner changes, send key-up with the old flags followed by key-down with the remaining owner’s flags.

2. **Major** — [PlayEngine.swift:124](/Users/hatim/Desktop/ferry/Ferry/Modes/Layouts/PlayEngine.swift:124), [PlayEngine.swift:378](/Users/hatim/Desktop/ferry/Ferry/Modes/Layouts/PlayEngine.swift:378), [PlayEngine.swift:402](/Users/hatim/Desktop/ferry/Ferry/Modes/Layouts/PlayEngine.swift:402): mouse buttons are not reference-counted. Holding two left-click regions sends two downs—potentially interpreted as a double-click—and lifting either sends the sole up while the other remains held. Count owners per mouse button and emit only the first down and final up.

3. **Major** — [PlaySurface.swift:92](/Users/hatim/Desktop/ferry/Ferry/Modes/Layouts/PlaySurface.swift:92): `control(at:)` skips a touched topmost control and falls through to an overlapping control. Because the editor/import format permits overlaps, a second finger on the visible control can trigger a hidden control, including Sleep or Lock. Resolve the topmost control first, then reject the touch if that control already has an owner.

4. **Major** — [LayoutLibrary.swift:121](/Users/hatim/Desktop/ferry/Ferry/Modes/Layouts/LayoutLibrary.swift:121), [Layout.swift:196](/Users/hatim/Desktop/ferry/FerryKit/Sources/FerryKit/Layout/Layout.swift:196), [ControlAction.swift:134](/Users/hatim/Desktop/ferry/FerryKit/Sources/FerryKit/Layout/ControlAction.swift:134): the size check is advisory; if a file provider omits/lies about `fileSize`, `Data(contentsOf:)` allocates the entire hostile file before `decode` enforces 512 KB. Control and sequence limits are also checked only after their complete arrays are decoded. Read at most `maxFileBytes + 1` through a coordinated `FileHandle`, and manually reject oversized unkeyed containers before decoding their elements.

## B. Previous-fix verification

- **Bulk ready handshake — OK:** [FileSender.swift:55](/Users/hatim/Desktop/ferry/Ferry/Connection/FileSender.swift:55) awaits `.ready`; [ControlSession.swift:374](/Users/hatim/Desktop/ferry/FerryHost/Session/ControlSession.swift:374) installs the receiver before sending it.
- **Bulk closed on lock/revoke — NOT OK (major):** [ControlSession.swift:392](/Users/hatim/Desktop/ferry/FerryHost/Session/ControlSession.swift:392) closes it, but [FileReceiver.swift:117](/Users/hatim/Desktop/ferry/FerryHost/Files/FileReceiver.swift:117) queues abandonment behind accepted chunks/done, so a file can become visible after lock. [FileSender.swift:122](/Users/hatim/Desktop/ferry/Ferry/Connection/FileSender.swift:122) can also install a waiter after closure and hang. Use an immediate atomic cancellation flag and check channel state before waiting.
- **FileReceiver quotas/quarantine — NOT OK (major):** quarantine-before-move is correct at [FileReceiver.swift:93](/Users/hatim/Desktop/ferry/FerryHost/Files/FileReceiver.swift:93), but [FileReceiver.swift:42](/Users/hatim/Desktop/ferry/FerryHost/Files/FileReceiver.swift:42) counts only chunk bytes. Unlimited offers/done/cancel messages can backlog the dispatch queue. Account for every queued message and its payload before enqueueing.
- **One-shot allowlist — NOT OK (major):** the allowlist is correct, but [ControlSession.swift:302](/Users/hatim/Desktop/ferry/FerryHost/Session/ControlSession.swift:302) closes only after an asynchronous reply. A client can pipeline many allowed commands first. Atomically mark the first command consumed before routing it.
- **Secondary token validation/cap — OK:** [HostCore.swift:265](/Users/hatim/Desktop/ferry/FerryHost/Session/HostCore.swift:265) enforces per-session/role and global caps; [HostCore.swift:294](/Users/hatim/Desktop/ferry/FerryHost/Session/HostCore.swift:294) validates all bindings before consumption.
- **Hello deadline — OK:** [ControlSession.swift:16](/Users/hatim/Desktop/ferry/FerryHost/Session/ControlSession.swift:16) uses a mutex without cross-queue synchronization.
- **Monotonic request IDs — OK:** [ControlSession.swift:232](/Users/hatim/Desktop/ferry/FerryHost/Session/ControlSession.swift:232) rejects every state-changing ID at or below the high-water mark, even after reply eviction.
- **Shortcuts keyed by session — NOT OK (major):** [CommandRouter.swift:90](/Users/hatim/Desktop/ferry/FerryHost/Session/CommandRouter.swift:90) uses `ObjectIdentifier.hashValue`, which can collide and can repeat after session deallocation/address reuse while an old Shortcut still runs. Use a stable random session identifier plus request ID.
- **Keep-awake cleared on close — OK:** [ControlSession.swift:438](/Users/hatim/Desktop/ferry/FerryHost/Session/ControlSession.swift:438) removes the session’s reason.
- **ScreenStreamer lifecycle/region/ACK timeout — NOT OK (major):** serialization exists, but [ScreenStreamer.swift:118](/Users/hatim/Desktop/ferry/FerryHost/Screen/ScreenStreamer.swift:118) switches display metadata before the old capture stops, allowing old-display frames to be mislabeled. [ScreenStreamer.swift:207](/Users/hatim/Desktop/ferry/FerryHost/Screen/ScreenStreamer.swift:207) marks `stopped` after timeout without stopping capture or closing video. Generation-check callbacks, swap metadata after stopping, and perform serialized stop/channel close on timeout.
- **VideoSink mutex/exact callbacks — NOT OK (major):** the offset mutex and stats/close identity checks are correct, but [ScreenSession.swift:102](/Users/hatim/Desktop/ferry/Ferry/Connection/ScreenSession.swift:102) still requests a keyframe through `AppModel.shared.connection`; an obsolete sink can command a replacement session. Capture and identity-check the exact connection/channel.
- **Touch drag-to-scroll release — OK:** [Screen.swift:235](/Users/hatim/Desktop/ferry/Ferry/Modes/Screen.swift:235) releases left-button drag before entering scroll.
- **Display picker — OK:** [Screen.swift:29](/Users/hatim/Desktop/ferry/Ferry/Modes/Screen.swift:29) selects a display and restarts with that ID.
- **Paste apps — OK:** settings are synchronized at [AppModel.swift:102](/Users/hatim/Desktop/ferry/Ferry/App/AppModel.swift:102) and consumed at [ControlSession.swift:175](/Users/hatim/Desktop/ferry/FerryHost/Session/ControlSession.swift:175).
- **Ask chip/per-app Off — OK:** [MainShell.swift:37](/Users/hatim/Desktop/ferry/Ferry/Modes/MainShell.swift:37) supplies Ask; [Keyboard.swift:56](/Users/hatim/Desktop/ferry/Ferry/Modes/Keyboard.swift:56) enforces suppression.
- **Intents pinned-only/supportedModes — OK:** [FerryIntents.swift:180](/Users/hatim/Desktop/ferry/Ferry/Intents/FerryIntents.swift:180) filters against pinned IDs, and the intents declare background/foreground modes appropriately.
Ferry/Intents/FerryIntents.swift:7:/// and closes. A one-shot never replaces this phone's session, never takes over and never holds input.
FerryKit/Sources/FerryKit/Session/HeldInput.swift:3:/// Tracks the keys and buttons one session holds down on the Mac, so nothing is ever left stuck (PRD CONN-4).
FerryKit/Sources/FerryKit/Session/HeldInput.swift:15:        case pressButton(MouseButton)
FerryKit/Sources/FerryKit/Session/HeldInput.swift:16:        case releaseButton(MouseButton)
FerryKit/Sources/FerryKit/Session/HeldInput.swift:31:    /// Brings host state in line with the phone's heartbeat: releases what the phone no longer holds and
FerryKit/Sources/FerryKit/Session/HeldInput.swift:32:    /// re-presses what it still holds after a stall.
FerryKit/Sources/FerryKit/Session/HeldInput.swift:37:        for b in buttons.subtracting(wantButtons).sorted(by: { $0.rawValue < $1.rawValue }) { changes.append(.releaseButton(b)) }
FerryKit/Sources/FerryKit/Session/HeldInput.swift:39:        for b in wantButtons.subtracting(buttons).sorted(by: { $0.rawValue < $1.rawValue }) { changes.append(.pressButton(b)) }
FerryKit/Sources/FerryKit/Session/HeldInput.swift:47:        let changes = keys.sorted().map(Change.releaseKey) + buttons.sorted(by: { $0.rawValue < $1.rawValue }).map(Change.releaseButton)
FerryKit/Sources/FerryKit/Session/SecureChannel.swift:284:    private func end(_ error: Error?) {
FerryKit/Sources/FerryKit/Text/TypingShadow.swift:20:/// The phone's hidden text field always holds exactly `text`. Whenever the field changes (and no text is still
FerryKit/Sources/FerryKit/Text/TypingShadow.swift:29:    /// Leading characters of `text` that are no longer where the Mac holds them, because an insert-only edit left
FerryKit/Sources/FerryKit/Text/TypingShadow.swift:75:            // The Mac still holds old[p...] before this insert, so only the inserted characters line up from here.
Ferry/Connection/FileSender.swift:9:final class FileSender {
Ferry/Connection/ScreenSession.swift:30:    private var generation = 0
Ferry/Connection/ScreenSession.swift:48:        generation += 1
Ferry/Connection/ScreenSession.swift:49:        let gen = generation
Ferry/Connection/ScreenSession.swift:53:                guard gen == generation else { return }
Ferry/Connection/ScreenSession.swift:82:                    guard let s = me, s.generation == gen, s.channel === ch else { return }
Ferry/Connection/ScreenSession.swift:91:                    guard let s = me, s.generation == gen, s.channel === ch else { return }
Ferry/Connection/ScreenSession.swift:103:        sink.onNeedKeyframe = { [weak connection] in
Ferry/Connection/ScreenSession.swift:106:                    guard let s = me, s.generation == gen, s.channel === ch, let connection,
Ferry/Connection/ScreenSession.swift:115:        generation += 1
Ferry/Connection/ScreenSession.swift:178:    var onNeedKeyframe: (@Sendable () -> Void)?
Ferry/Connection/ScreenSession.swift:218:        onNeedKeyframe?()
Ferry/Connection/MacConnection.swift:53:    private var generation = 0
Ferry/Connection/MacConnection.swift:55:    /// Keys and buttons this phone holds right now; the heartbeat carries them (PRD CONN-4).
Ferry/Connection/MacConnection.swift:87:        generation += 1
Ferry/Connection/MacConnection.swift:88:        let gen = generation
Ferry/Connection/MacConnection.swift:108:                guard conn.generation == gen, conn.channel === ch else { return }
Ferry/Connection/MacConnection.swift:114:            frames: { [weak self] frame in Self.onMain(self) { conn in if conn.generation == gen, conn.channel === ch { conn.handle(frame) } } },
Ferry/Connection/MacConnection.swift:117:                    guard conn.generation == gen, conn.channel === ch else { return }
Ferry/Connection/MacConnection.swift:170:        let gen = generation
Ferry/Connection/MacConnection.swift:173:                guard let c = self, AppModel.shared.connection === c, c.generation == gen, c.channel == nil, c.wantConnected else { return }
Ferry/Connection/MacConnection.swift:325:        let gen = generation
Ferry/Connection/MacConnection.swift:331:                    guard let c = self, c.generation == gen, let p = c.pending.removeValue(forKey: id) else { return }
FerryKit/Sources/FerryKit/Noise/NoiseHandshake.swift:6:    // Every stored property below is only touched while holding `lock`, which is what makes @unchecked Sendable sound.
FerryKit/Sources/FerryKit/Noise/NoiseHandshake.swift:118:    // Callers hold `lock`.
Ferry/Modes/Keyboard.swift:69:/// A text view that is never seen: it holds exactly what Ferry typed in this epoch.
FerryKit/Sources/FerryKit/Testing/MemoryLink.swift:7:    /// Chance that a chunk starts a stall (the link holds all traffic for `stallDuration`).
FerryKit/Sources/FerryKit/Layout/Layout.swift:184:    func decodeArray<T: Decodable>(_ type: T.Type, forKey key: Key, max: Int, overflow: ArrayOverflow) throws -> [T] {
FerryKit/Sources/FerryKit/Layout/Layout.swift:217:        controls = try c.contains(.controls) && !c.decodeNil(forKey: .controls) ? try c.decodeArray(Control.self, forKey: .controls, max: Layout.maxControls, overflow: .refuse) : []
Ferry/Modes/Layouts/PlayEngine.swift:6:/// Runs a layout while it plays: each control's touch, what it sends, and what it holds.
Ferry/Modes/Layouts/PlayEngine.swift:8:/// Keys and mouse buttons are counted per code, so two controls holding the same key send one key down and
Ferry/Modes/Layouts/PlayEngine.swift:9:/// one key up. A key held under different modifiers goes up and down again when its first holder lets go, so
Ferry/Modes/Layouts/PlayEngine.swift:10:/// the Mac repeats it with the modifiers of whoever still holds it. `releaseAll()` lets go of everything this layout holds; it runs when play ends and when the app leaves
Ferry/Modes/Layouts/PlayEngine.swift:17:    /// Every hold on each key, oldest first; the oldest one's modifiers are what the Mac has down.
Ferry/Modes/Layouts/PlayEngine.swift:44:        /// Keys this control holds, in the order pressed.
Ferry/Modes/Layouts/PlayEngine.swift:119:    /// Lets go of every key and button this layout holds and forgets every touch.
Ferry/Modes/Layouts/PlayEngine.swift:128:            if let b = rt.button { releaseButton(b) }
Ferry/Modes/Layouts/PlayEngine.swift:145:        for (code, holds) in keyHolds {
Ferry/Modes/Layouts/PlayEngine.swift:146:            connection?.send(.key(code: code, down: false, modifiers: holds.first?.modifiers ?? []))
Ferry/Modes/Layouts/PlayEngine.swift:158:    /// Adds a hold on a key; only the first hold sends the key down. Returns the hold's token.
Ferry/Modes/Layouts/PlayEngine.swift:161:        var holds = keyHolds[code] ?? []
Ferry/Modes/Layouts/PlayEngine.swift:162:        holds.append((nextToken, mods))
Ferry/Modes/Layouts/PlayEngine.swift:163:        if holds.count == 1 { connection?.send(.key(code: code, down: true, modifiers: mods)) }
Ferry/Modes/Layouts/PlayEngine.swift:164:        keyHolds[code] = holds
Ferry/Modes/Layouts/PlayEngine.swift:168:    /// Removes one hold. The last one sends the key up; if the oldest goes and the next holds other
Ferry/Modes/Layouts/PlayEngine.swift:171:        guard var holds = keyHolds[code], let i = holds.firstIndex(where: { $0.token == token }) else { return }
Ferry/Modes/Layouts/PlayEngine.swift:172:        let down = holds[0].modifiers
Ferry/Modes/Layouts/PlayEngine.swift:173:        holds.remove(at: i)
Ferry/Modes/Layouts/PlayEngine.swift:174:        guard let next = holds.first else {
Ferry/Modes/Layouts/PlayEngine.swift:179:        keyHolds[code] = holds
Ferry/Modes/Layouts/PlayEngine.swift:186:    /// One press. On a key another control holds, the held key lets go for the press and comes back down,
Ferry/Modes/Layouts/PlayEngine.swift:187:    /// so the Mac keeps repeating it with its holder's modifiers.
Ferry/Modes/Layouts/PlayEngine.swift:188:    private func tapKey(_ code: UInt16, _ mods: ModifierKeys) {
Ferry/Modes/Layouts/PlayEngine.swift:202:    private func hold(_ rt: Runtime, _ code: UInt16, _ mods: ModifierKeys) {
Ferry/Modes/Layouts/PlayEngine.swift:213:    private func pressButton(_ b: MouseButton) {
Ferry/Modes/Layouts/PlayEngine.swift:219:    private func releaseButton(_ b: MouseButton) {
Ferry/Modes/Layouts/PlayEngine.swift:243:            pressButton(b, id: id, rt: rt)
Ferry/Modes/Layouts/PlayEngine.swift:326:    private func pressButton(_ b: ButtonConfig, id: UUID, rt: Runtime) {
Ferry/Modes/Layouts/PlayEngine.swift:330:                hold(rt, k.code, k.modifiers)
Ferry/Modes/Layouts/PlayEngine.swift:332:                tapKey(k.code, k.modifiers)
Ferry/Modes/Layouts/PlayEngine.swift:336:            for code in codes { hold(rt, code, []) }
Ferry/Modes/Layouts/PlayEngine.swift:368:                self.tapKey(step.key.code, step.key.modifiers)
Ferry/Modes/Layouts/PlayEngine.swift:406:        for code in keys.subtracting(before) { hold(rt, code, []) }
Ferry/Modes/Layouts/PlayEngine.swift:413:    private func clickBegan(_ cr: ClickRegionConfig, id: UUID, rt: Runtime) {
Ferry/Modes/Layouts/PlayEngine.swift:419:                pressButton(b)
Ferry/Modes/Layouts/PlayEngine.swift:443:    private func clickEnded(_ cr: ClickRegionConfig, rt: Runtime, cancelled: Bool) {
Ferry/Modes/Layouts/PlayEngine.swift:445:            releaseButton(b)
Ferry/Modes/Layouts/PlayEngine.swift:454:    /// another control holds down is mid-press, so it cannot click until that control lets go.
Ferry/Modes/Layouts/PlayEngine.swift:455:    private func click(_ b: MouseButton, count: Int) {
Ferry/Modes/Layouts/PlayEngine.swift:614:            case .key(let k): tapKey(k.code, k.modifiers)
FerryKit/Sources/FerryKit/Layout/StickMapping.swift:31:    /// Degrees a direction keeps its hold past its sector's edge, so a thumb resting on a boundary does not
FerryKit/Sources/FerryKit/Layout/StickMapping.swift:43:    /// The directions held for this deflection. With 8-way, diagonals hold two. `previous` is what was held a
Ferry/Modes/Layouts/LayoutEditor.swift:115:    func click<T>(_ kp: WritableKeyPath<ClickRegionConfig, T>, key: String?, default d: T) -> Binding<T> { config(\.clickConfig, kp, key: key, default: d) }
Ferry/Modes/Layouts/LayoutEditor.swift:437:            .onEnded { _ in finish() }
Ferry/Modes/Layouts/LayoutEditor.swift:457:                    .onEnded { _ in finish() }
FerryKit/Sources/FerryKit/Layout/Control.swift:396:    /// Tap for the left button's press, hold half a second for a right click.
FerryKit/Sources/FerryKit/Layout/Control.swift:445:        case .combined: "Tap left, hold right"
Ferry/Modes/Layouts/LayoutPickers.swift:134:            Text("Next step holds").font(Tok.sans(13.5)).foregroundStyle(palette.text)
FerryKit/Sources/FerryKit/Layout/ControlAction.swift:139:        case .combo: self = .combo(try c.decodeArray(UInt16.self, forKey: .codes, max: Self.maxComboKeys * 4, overflow: .keepFirst))
FerryKit/Sources/FerryKit/Layout/ControlAction.swift:140:        case .sequence: self = .sequence(try c.decodeArray(SequenceStep.self, forKey: .steps, max: Self.maxSequenceSteps, overflow: .keepFirst))
Ferry/Modes/Layouts/LayoutInspector.swift:218:            InspectorField("Directions", note: s.directions == .eight ? "Diagonals hold two keys." : "One key at a time.") {
FerryKit/Sources/FerryKit/Wire/Input.swift:47:    /// Everything the phone holds right now; the host re-presses or releases to match.
Ferry/Modes/Layouts/LayoutPlayView.swift:143:/// Elapsed time for a talk. Tap to pause or resume; touch and hold to start again from zero.
Ferry/Modes/Layouts/LayoutTheme.swift:200:    private func clickRegion(_ c: ClickRegionConfig) -> some View {
FerryKit/Sources/FerryKit/Wire/KeyCodes.swift:20:    public static let forwardDelete: UInt16 = 0x75, home: UInt16 = 0x73, end: UInt16 = 0x77
FerryKit/Sources/FerryKit/Wire/KeyCodes.swift:33:    /// Modifier key codes and the modifier each one holds.
Ferry/Modes/Layouts/LayoutLibrary.swift:125:            var l = try FerryLayout.decode(try Self.readLayoutFile(url))
Ferry/Modes/Layouts/LayoutLibrary.swift:139:    private static func readLayoutFile(_ url: URL) throws -> Data {
FerryKit/Sources/FerryKit/Wire/Messages.swift:68:    /// session, never takes over from another phone and never holds input (PRD INT-1).
Ferry/Modes/Layouts/PlaySurface.swift:104:            guard let c = control(at: p) else { continue }
Ferry/Modes/Layouts/PlaySurface.swift:136:    /// One element per control, each labelled and open to direct touch, so a VoiceOver user can hold and
Ferry/Modes/MainShell.swift:204:struct ScreenPlaceholder: View {
Ferry/Modes/Pad.swift:132:/// Click and right-click buttons along the bottom edge; hold one to drag (PRD PAD-6).
Ferry/Modes/Pad.swift:160:                .onEnded { _ in
Ferry/Modes/Pad.swift:190:    private enum Phase { case idle, pointer, holdDrag, scroll, threeFinger }
Ferry/Modes/Pad.swift:197:    private var holdTimer: Timer?
Ferry/Modes/Pad.swift:199:    /// Drag lock: the button stays down after a hold-drag until the next tap (PRD PAD-2).
Ferry/Modes/Pad.swift:267:        if touches.count == 2, phase != .holdDrag { phase = .scroll; scrollStarted = false }
Ferry/Modes/Pad.swift:277:            if touches.count == 1, phase == .pointer || phase == .holdDrag, let first = samples.first {
Ferry/Modes/Pad.swift:294:        case .pointer, .holdDrag:
Ferry/Modes/Pad.swift:309:    private func end(_ set: Set<UITouch>, cancelled: Bool, event: UIEvent?) {
Ferry/Modes/Pad.swift:316:        case .holdDrag:
Ferry/Modes/Pad.swift:343:    private func click(_ b: MouseButton) {
Ferry/Modes/Pad.swift:351:    // Press and hold without moving starts a drag (PRD PAD-2).
Ferry/Modes/Pad.swift:354:        holdTimer = Timer.scheduledTimer(withTimeInterval: 0.32, repeats: false) { [weak self] _ in
Ferry/Modes/Pad.swift:357:                self.phase = .holdDrag
Ferry/Modes/Pad.swift:365:        holdTimer?.invalidate()
Ferry/Modes/Pad.swift:366:        holdTimer = nil
Ferry/App/AppModel.swift:93:    let files = FileSender()
Ferry/Design/Components.swift:53:    /// Draw (0 to 38 percent of 2.2 s), hold (to 58), clear the same way (to 96). `once` stops after drawing.
FerryKit/Tests/FerryKitTests/SessionMemoryLinkTests.swift:21:/// Polls `condition` every 2 ms until it holds or `timeout` passes; returns whether it held.
FerryKit/Tests/FerryKitTests/SessionHeldInputTests.swift:26:    @Test("reconcile releases what the phone let go, then presses what it still holds")
FerryKit/Tests/FerryKitTests/SessionHeldInputTests.swift:33:        #expect(changes == [.releaseKey(KeyCode.a), .releaseButton(.left), .pressKey(KeyCode.up), .pressButton(.right)])
FerryKit/Tests/FerryKitTests/SessionHeldInputTests.swift:47:        // The heartbeat after recovery still holds the arrow.
FerryKit/Tests/FerryKitTests/SessionHeldInputTests.swift:56:                                   .releaseButton(.left), .releaseButton(.right), .releaseButton(.middle)])
FerryKit/Tests/FerryKitTests/NoiseVectorTests.swift:138:    @Test("vector file holds NN, XX and IK with transport messages")
FerryKit/Tests/FerryKitTests/WireCommandsTests.swift:336:    @Test("left and right modifier keys hold the same modifier")
FerryKit/Tests/FerryKitTests/PairingWindowTests.swift:65:        // A consumed token presented again always means someone else holds the QR, so the Allow sheet is cancelled.
FerryKit/Tests/FerryKitTests/PairingWindowTests.swift:106:    @Test("the cap holds even after a very long run of failures")
FerryKit/Tests/FerryKitTests/TypingShadowTests.swift:191:    @Test("limitToCurrentWord: after an insert-only edit, later deletes never reach text the Mac holds differently")
FerryKit/Tests/FerryKitTests/TypingShadowTests.swift:330:            // What the shadow still considers deletable is exactly what the Mac holds at the end of its field.
FerryKit/Tests/FerryKitTests/LayoutStickTests.swift:37:        // Just past the 22.5 degree boundary, a stick that was holding right keeps holding right.
FerryKit/Tests/FerryKitTests/SessionClockSyncTests.swift:88:    @Test("round trip excludes the host's hold time; impossible samples are dropped")
FerryKit/Tests/FerryKitTests/SessionClockSyncTests.swift:115:    @Test("link quality thresholds")

hook: PreToolUse
hook: PreToolUse
hook: PreToolUse
hook: PreToolUse
hook: PreToolUse
hook: PreToolUse
hook: PreToolUse Completed
hook: PreToolUse Completed
hook: PreToolUse Completed
hook: PreToolUse Completed
hook: PreToolUse Completed
hook: PreToolUse Completed
exec
/bin/zsh -lc "nl -ba FerryHost/Session/CommandRouter.swift | sed -n '1,180p'; nl -ba FerryHost/Screen/ScreenStreamer.swift | sed -n '1,340p'; nl -ba Ferry/Connection/ScreenSession.swift | sed -n '1,250p'" in /Users/hatim/Desktop/ferry
 succeeded in 0ms:
     1	import AppKit
     2	import IOKit.pwr_mgt
     3	import Synchronization
     4	import FerryKit
     5	
     6	/// Carries out phone commands after `ControlSession` has checked permission, lock state and control.
     7	final class CommandRouter: @unchecked Sendable {
     8	    weak var core: HostCore?
     9	    let keepAwake = KeepAwake()
    10	    private let work = DispatchQueue(label: "ferry.host.commands", attributes: .concurrent)
    11	    /// Running Shortcuts by session and request ID (request IDs are only unique within one session).
    12	    private let running = Mutex<[String: Process]>([:])
    13	
    14	    typealias Done = @Sendable (Result<ReplyValue, CommandFailure>) -> Void
    15	
    16	    func run(_ env: CommandEnvelope, for session: ControlSession, done: @escaping Done) {
    17	        guard let core else { return }
    18	        let injector = core.injector
    19	        switch env.command {
    20	        // Media and sound
    21	        case .media(let a):
    22	            injector.queue.async {
    23	                injector.systemKey(a == .playPause ? .play : a == .next ? .next : .previous)
    24	                done(.success(.done))
    25	            }
    26	        case .getVolume:
    27	            done(.success(.volume(Audio.currentVolume())))
    28	        case .setVolume(let v):
    29	            done(Audio.setVolume(v) ? .success(.volume(Audio.currentVolume())) : .failure(noVolume()))
    30	        case .stepVolume(let up):
    31	            let cur = Audio.currentVolume()
    32	            guard let level = cur.level else { done(.failure(noVolume())); return }
    33	            _ = Audio.setVolume(level + (up ? 0.0625 : -0.0625))
    34	            done(.success(.volume(Audio.currentVolume())))
    35	        case .setMuted(let m):
    36	            done(Audio.setMuted(m) ? .success(.volume(Audio.currentVolume())) : .failure(noVolume()))
    37	        case .listOutputDevices:
    38	            done(.success(.outputDevices(Audio.outputDevices())))
    39	        case .setOutputDevice(let id):
    40	            done(Audio.setDefaultOutput(id) ? .success(.volume(Audio.currentVolume())) : .failure(CommandFailure(.failed, "Could not switch to that output.")))
    41	        case .stepBrightness(let up):
    42	            guard SystemInfo.hasBuiltInDisplay else {
    43	                done(.failure(CommandFailure(.unsupported, "Brightness works on the built-in display only. This Mac's screen is not open.")))
    44	                return
    45	            }
    46	            injector.queue.async { injector.systemKey(up ? .brightnessUp : .brightnessDown); done(.success(.done)) }
    47	        case .nowPlaying:
    48	            DispatchQueue.main.async { done(.success(.nowPlaying(NowPlayingReader.read()))) }
    49	
    50	        // Apps
    51	        case .listRunningApps:
    52	            DispatchQueue.main.async { done(.success(.runningApps(Apps.running()))) }
    53	        case .listInstalledApps:
    54	            work.async { done(.success(.installedApps(Apps.installed()))) }
    55	        case .activateApp(let id):
    56	            DispatchQueue.main.async { done(Apps.activate(id) ? .success(.done) : .failure(CommandFailure(.notFound, "That app is not open."))) }
    57	        case .hideApp(let id):
    58	            DispatchQueue.main.async { done(Apps.hide(id) ? .success(.done) : .failure(CommandFailure(.notFound, "That app is not open."))) }
    59	        case .quitApp(let id):
    60	            DispatchQueue.main.async { done(Apps.quit(id, force: false) ? .success(.done) : .failure(CommandFailure(.notFound, "That app is not open."))) }
    61	        case .forceQuitApp(let id):
    62	            DispatchQueue.main.async { done(Apps.quit(id, force: true) ? .success(.done) : .failure(CommandFailure(.notFound, "That app is not open."))) }
    63	        case .launchApp(let id):
    64	            Apps.launch(id) { ok in done(ok ? .success(.done) : .failure(CommandFailure(.notFound, "That app is not installed."))) }
    65	        case .appIcon(let id, let size):
    66	            DispatchQueue.main.async {
    67	                if let png = Apps.icon(id, size: min(max(size, 16), 256)) { done(.success(.icon(png))) }
    68	                else { done(.failure(CommandFailure(.notFound, "No icon."))) }
    69	            }
    70	        case .openURL(let s):
    71	            guard let url = URL(string: s), let scheme = url.scheme?.lowercased(), ["http", "https"].contains(scheme) else {
    72	                done(.failure(CommandFailure(.notPermitted, "Only web links open from the phone.")))
    73	                return
    74	            }
    75	            DispatchQueue.main.async { NSWorkspace.shared.open(url); done(.success(.done)) }
    76	
    77	        // System
    78	        case .power(let a):
    79	            power(a, done: done)
    80	        case .keepAwake(let on):
    81	            keepAwake.set(on, reason: "phone:\(session.phone.id)")
    82	            done(.success(.systemStatus(status())))
    83	        case .systemStatus:
    84	            done(.success(.systemStatus(status())))
    85	
    86	        // Shortcuts
    87	        case .listShortcuts:
    88	            work.async { [self] in done(listShortcuts()) }
    89	        case .runShortcut(let id, let input):
    90	            // Keyed by the session's random 128-bit ID, which no other session shares or reuses.
    91	            let key = "\(session.sessionToken.base64EncodedString()):\(env.id)"
    92	            work.async { [self] in done(runShortcut(id, input: input, key: key)) }
    93	        case .cancel(let requestID):
    94	            let key = "\(session.sessionToken.base64EncodedString()):\(requestID)"
    95	            running.withLock { $0[key]?.terminate() }
    96	            done(.success(.done))
    97	
    98	        // Clipboard
    99	        case .pasteToMac(let item):
   100	            DispatchQueue.main.async { Clipboard.write(item); done(.success(.done)) }
   101	        case .copyFromMac:
   102	            DispatchQueue.main.async { done(.success(.clipboard(Clipboard.read()))) }
   103	
   104	        case .keyboardClosed, .setPasteApps:
   105	            done(.success(.done))
   106	        case .openBulk:
   107	            done(.failure(CommandFailure(.failed, "Handled by the session.")))
   108	        case .startScreen, .updateScreen, .stopScreen, .requestKeyframe:
   109	            done(.failure(CommandFailure(.unsupported, "Screen arrives in a later build.")))
   110	        case .takeOver:
   111	            done(.success(.done))
   112	        }
   113	    }
   114	
   115	    private func noVolume() -> CommandFailure {
   116	        CommandFailure(.unsupported, "\(Audio.currentVolume().deviceName) has no volume control on the Mac. Use the device's own controls.")
   117	    }
   118	
   119	    func status() -> SystemStatus {
   120	        let b = SystemInfo.battery()
   121	        return SystemStatus(batteryPercent: b?.percent, charging: b?.charging, onPower: SystemInfo.onPower,
   122	                            keepingAwake: keepAwake.isOn, osVersion: SystemInfo.osVersion, model: SystemInfo.model)
   123	    }
   124	
   125	    // MARK: Power (PRD SYS-1 to SYS-3)
   126	
   127	    private func power(_ a: PowerAction, done: @escaping Done) {
   128	        guard let core else { return }
   129	        switch a {
   130	        case .lock:
   131	            core.injector.queue.async { core.injector.lockScreen() }
   132	            // Report success only once the session reads as locked.
   133	            work.asyncAfter(deadline: .now() + 1.5) {
   134	                done(SessionStateMonitor.readLocked() ? .success(.done) : .failure(CommandFailure(.failed, "The Mac did not lock. Its lock shortcut may be changed or turned off.")))
   135	            }
   136	        case .displayOff:
   137	            work.async { done(CommandRouter.exec("/usr/bin/pmset", ["displaysleepnow"]) == 0 ? .success(.done) : .failure(CommandFailure(.failed, "Could not turn the display off."))) }
   138	        case .sleep:
   139	            work.asyncAfter(deadline: .now() + 0.3) {
   140	                let port = IOPMFindPowerManagement(mach_port_t(MACH_PORT_NULL))
   141	                let r = IOPMSleepSystem(port)
   142	                IOServiceClose(port)
   143	                done(r == kIOReturnSuccess ? .success(.done) : .failure(CommandFailure(.failed, "The Mac refused to sleep.")))
   144	            }
   145	        case .restart, .shutDown:
   146	            let verb = a == .restart ? "restart" : "shut down"
   147	            DispatchQueue.main.async {
   148	                let script = NSAppleScript(source: "tell application \"System Events\" to \(verb)")
   149	                var error: NSDictionary?
   150	                script?.executeAndReturnError(&error)
   151	                if let error {
   152	                    done(.failure(CommandFailure(.permissionMissing, "The Mac did not \(verb): \(error[NSAppleScript.errorMessage] ?? "Automation is not allowed"). An open document may also be waiting at the Mac.")))
   153	                } else {
   154	                    done(.success(.done))
   155	                }
   156	            }
   157	        }
   158	    }
   159	
   160	    // MARK: Shortcuts (PRD SC-1)
   161	
   162	    private func listShortcuts() -> Result<ReplyValue, CommandFailure> {
   163	        let (code, out) = CommandRouter.run("/usr/bin/shortcuts", ["list", "--show-identifiers"], timeout: 20)
   164	        guard code == 0 else { return .failure(CommandFailure(.failed, "Could not read the Shortcuts library.")) }
   165	        let list = out.split(separator: "\n").compactMap { line -> ShortcutInfo? in
   166	            let s = String(line)
   167	            guard s.hasSuffix(")"), let open = s.range(of: " (", options: .backwards) else { return nil }
   168	            let id = String(s[open.upperBound..<s.index(before: s.endIndex)])
   169	            return ShortcutInfo(id: id, name: String(s[..<open.lowerBound]))
   170	        }
   171	        return .success(.shortcuts(list))
   172	    }
   173	
   174	    private func runShortcut(_ id: String, input: String?, key: String) -> Result<ReplyValue, CommandFailure> {
   175	        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("ferry-shortcut-\(UUID().uuidString)")
   176	        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
   177	        defer { try? FileManager.default.removeItem(at: dir) }
   178	        var args = ["run", id, "--output-path", dir.appendingPathComponent("out.txt").path, "--output-type", "public.plain-text"]
   179	        if let input {
   180	            let inURL = dir.appendingPathComponent("in.txt")
     1	import AppKit
     2	import CoreMedia
     3	import Synchronization
     4	import ScreenCaptureKit
     5	import VideoToolbox
     6	import FerryKit
     7	
     8	/// Captures a display and encodes it for the phone (PRD 6.5), following the screen spike (docs/spikes/screen.md):
     9	/// HEVC with low-latency rate control on the hardware encoder (H.264 as the fallback), keyframes only at the
    10	/// start, on request and on zoom jumps, parameter sets with every keyframe, and at most two frames in flight,
    11	/// dropping before encoding when the phone falls behind.
    12	final class ScreenStreamer: NSObject, SCStreamOutput, SCStreamDelegate, @unchecked Sendable {
    13	    let queue = DispatchQueue(label: "ferry.host.screen", qos: .userInteractive)
    14	    private var stream: SCStream?
    15	    private var encoder: VTCompressionSession?
    16	    private var codec: VideoFrame.Codec = .hevc
    17	    private var request: ScreenRequest
    18	    private var displayID: CGDirectDisplayID = 0
    19	    private var displayBounds: CGRect = .zero
    20	    private var region = NormalizedRect(x: 0, y: 0, width: 1, height: 1)
    21	    private var outputSize = CGSize(width: 1920, height: 1080)
    22	    private var forceKeyframe = true
    23	    private var inFlight: [UInt32: TimeInterval] = [:]
    24	    private var number: UInt32 = 0
    25	    private var stopped = false
    26	    /// The region of the last frame sent; a frame showing a different region is sent as a keyframe.
    27	    private var lastSentRegion: NormalizedRect?
    28	    /// Lifecycle calls (start, update, stop) run one after another, never interleaved.
    29	    private let chainLock = NSLock()
    30	    private var chain: Task<Void, Never>?
    31	    /// Bumped whenever the capture is replaced or stopped. An encoded frame from an older capture is never
    32	    /// sent, so no frame of one display goes out labelled as another. A mutex: the encoder's callback runs on
    33	    /// its own thread and must not wait on `queue`, which waits on the encoder when it invalidates it.
    34	    private let generation = Mutex<UInt64>(0)
    35	    private let send: @Sendable (VideoFrame) -> Void
    36	    private let onError: @Sendable (String) -> Void
    37	    /// Called when the streamer ends itself (the phone stopped acknowledging), so the session stops it and
    38	    /// closes the video channel through the usual path.
    39	    private let onEnded: @Sendable () -> Void
    40	
    41	    init(request: ScreenRequest, send: @escaping @Sendable (VideoFrame) -> Void, onError: @escaping @Sendable (String) -> Void,
    42	         onEnded: @escaping @Sendable () -> Void = {}) {
    43	        self.request = request
    44	        self.send = send
    45	        self.onError = onError
    46	        self.onEnded = onEnded
    47	    }
    48	
    49	    // MARK: Control
    50	
    51	    /// Runs lifecycle work strictly in call order.
    52	    private func enqueue(_ work: @escaping @Sendable () async -> Void) {
    53	        chainLock.lock()
    54	        let previous = chain
    55	        chain = Task {
    56	            await previous?.value
    57	            await work()
    58	        }
    59	        chainLock.unlock()
    60	    }
    61	
    62	    private var isStopped: Bool { queue.sync { stopped } }
    63	
    64	    func start() async {
    65	        let r = queue.sync { request }
    66	        enqueue { [self] in
    67	            do {
    68	                try await configure(r, restart: true)
    69	            } catch {
    70	                if !isStopped { onError("The screen could not start: \(error.localizedDescription). Check Screen Recording for Ferry Host in System Settings.") }
    71	            }
    72	        }
    73	    }
    74	
    75	    func update(_ r: ScreenRequest) async {
    76	        enqueue { [self] in
    77	            guard !isStopped else { return }
    78	            let old = queue.sync { request }
    79	            let rebuild = r.display != old.display || r.maxWidth != old.maxWidth || r.maxHeight != old.maxHeight || r.quality != old.quality
    80	            do {
    81	                try await configure(r, restart: rebuild)
    82	            } catch {
    83	                if !isStopped { onError("The screen could not change: \(error.localizedDescription)") }
    84	            }
    85	        }
    86	    }
    87	
    88	    func requestKeyframe() { queue.async { self.forceKeyframe = true } }
    89	
    90	    func ack(_ n: UInt32) { queue.async { self.inFlight[n] = nil } }
    91	
    92	    func stop() {
    93	        queue.sync { stopped = true }
    94	        generation.withLock { $0 &+= 1 }
    95	        enqueue { [self] in
    96	            let s: SCStream? = queue.sync {
    97	                let s = stream
    98	                stream = nil
    99	                if let e = encoder { VTCompressionSessionInvalidate(e) }
   100	                encoder = nil
   101	                return s
   102	            }
   103	            try? await s?.stopCapture()
   104	        }
   105	    }
   106	
   107	    // MARK: Setup
   108	
   109	    private func configure(_ r: ScreenRequest, restart: Bool) async throws {
   110	        let content = try await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: true)
   111	        guard let display = content.displays.first(where: { $0.displayID == r.display }) ?? content.displays.first else {
   112	            throw NSError(domain: "Ferry", code: 1, userInfo: [NSLocalizedDescriptionKey: "No display to capture"])
   113	        }
   114	        let bounds = CGDisplayBounds(display.displayID)
   115	        let reg = r.region ?? NormalizedRect(x: 0, y: 0, width: 1, height: 1)
   116	        let source = CGRect(x: reg.x * bounds.width, y: reg.y * bounds.height, width: reg.width * bounds.width, height: reg.height * bounds.height)
   117	        let size = ScreenStreamer.outputSize(region: source.size, request: r)
   118	        let config = SCStreamConfiguration()
   119	        config.width = Int(size.width)
   120	        config.height = Int(size.height)
   121	        config.pixelFormat = kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange
   122	        config.minimumFrameInterval = CMTime(value: 1, timescale: 60)
   123	        config.queueDepth = 3
   124	        config.showsCursor = true
   125	        config.sourceRect = source
   126	        config.colorSpaceName = CGColorSpace.itur_709
   127	
   128	        guard !isStopped else { return }
   129	        let current = queue.sync { stream }
   130	        if restart || current == nil {
   131	            // The old capture is detached and stopped before the display changes, so none of its frames can be
   132	            // labelled with the new display.
   133	            if let old = current {
   134	                queue.sync { stream = nil }
   135	                generation.withLock { $0 &+= 1 }
   136	                try? await old.stopCapture()
   137	            }
   138	            guard !isStopped else { return }
   139	            queue.sync {
   140	                displayID = display.displayID
   141	                displayBounds = bounds
   142	                region = reg
   143	                request = r
   144	            }
   145	            let filter = SCContentFilter(display: display, excludingWindows: [])
   146	            let s = SCStream(filter: filter, configuration: config, delegate: self)
   147	            try s.addStreamOutput(self, type: .screen, sampleHandlerQueue: queue)
   148	            try queue.sync {
   149	                try makeEncoder(size: size, quality: r.quality)
   150	                stream = s
   151	                forceKeyframe = true
   152	                lastSentRegion = nil
   153	            }
   154	            try await s.startCapture()
   155	            // Stopped while starting: do not leave a capture running that nobody tracks.
   156	            if isStopped { try? await s.stopCapture() }
   157	        } else {
   158	            // Same display: the region each frame shows comes from the frame itself.
   159	            queue.sync {
   160	                region = reg
   161	                request = r
   162	            }
   163	            try await current?.updateConfiguration(config)
   164	        }
   165	    }
   166	
   167	    static func outputSize(region: CGSize, request r: ScreenRequest) -> CGSize {
   168	        let cap: CGSize = switch r.quality {
   169	        case .saver: CGSize(width: 1280, height: 720)
   170	        case .sharp: CGSize(width: 2560, height: 1440)
   171	        case .balanced, .automatic: CGSize(width: 1920, height: 1080)
   172	        }
   173	        let maxW = min(CGFloat(max(r.maxWidth, 320)), cap.width), maxH = min(CGFloat(max(r.maxHeight, 240)), cap.height)
   174	        let aspect = region.width / max(region.height, 1)
   175	        var w = maxW, h = maxW / aspect
   176	        if h > maxH { h = maxH; w = maxH * aspect }
   177	        func even(_ v: CGFloat) -> CGFloat { CGFloat(Int(v) & ~1) }
   178	        return CGSize(width: max(even(w), 64), height: max(even(h), 64))
   179	    }
   180	
   181	    private func makeEncoder(size: CGSize, quality: ScreenRequest.Quality) throws {
   182	        if let e = encoder { VTCompressionSessionInvalidate(e) }
   183	        encoder = nil
   184	        outputSize = size
   185	        let spec: [CFString: Any] = [
   186	            kVTVideoEncoderSpecification_EnableLowLatencyRateControl: true,
   187	            kVTVideoEncoderSpecification_RequireHardwareAcceleratedVideoEncoder: true,
   188	        ]
   189	        for (c, type) in [(VideoFrame.Codec.hevc, kCMVideoCodecType_HEVC), (.h264, kCMVideoCodecType_H264)] {
   190	            var session: VTCompressionSession?
   191	            let status = VTCompressionSessionCreate(allocator: nil, width: Int32(size.width), height: Int32(size.height), codecType: type,
   192	                                                    encoderSpecification: spec as CFDictionary, imageBufferAttributes: nil,
   193	                                                    compressedDataAllocator: nil, outputCallback: nil, refcon: nil, compressionSessionOut: &session)
   194	            guard status == noErr, let s = session else { continue }
   195	            let bitrate: Int = switch quality {
   196	            case .saver: 3_000_000
   197	            case .sharp: 12_000_000
   198	            case .balanced, .automatic: 8_000_000
   199	            }
   200	            let props: [CFString: Any] = [
   201	                kVTCompressionPropertyKey_RealTime: true,
   202	                kVTCompressionPropertyKey_AllowFrameReordering: false,
   203	                kVTCompressionPropertyKey_ProfileLevel: c == .hevc ? kVTProfileLevel_HEVC_Main_AutoLevel : kVTProfileLevel_H264_High_AutoLevel,
   204	                kVTCompressionPropertyKey_AverageBitRate: bitrate,
   205	                kVTCompressionPropertyKey_ExpectedFrameRate: 60,
   206	                kVTCompressionPropertyKey_MaxKeyFrameInterval: 100_000,
   207	                kVTCompressionPropertyKey_ColorPrimaries: kCVImageBufferColorPrimaries_ITU_R_709_2,
   208	                kVTCompressionPropertyKey_TransferFunction: kCVImageBufferTransferFunction_ITU_R_709_2,
   209	                kVTCompressionPropertyKey_YCbCrMatrix: kCVImageBufferYCbCrMatrix_ITU_R_709_2,
   210	            ]
   211	            for (k, v) in props { VTSessionSetProperty(s, key: k, value: v as CFTypeRef) }
   212	            VTCompressionSessionPrepareToEncodeFrames(s)
   213	            encoder = s
   214	            codec = c
   215	            return
   216	        }
   217	        throw NSError(domain: "Ferry", code: 2, userInfo: [NSLocalizedDescriptionKey: "No hardware video encoder"])
   218	    }
   219	
   220	    // MARK: Frames
   221	
   222	    func stream(_ stream: SCStream, didOutputSampleBuffer sample: CMSampleBuffer, of type: SCStreamOutputType) {
   223	        guard type == .screen, !stopped, stream === self.stream, let encoder, sample.isValid,
   224	              let attachments = CMSampleBufferGetSampleAttachmentsArray(sample, createIfNecessary: false) as? [[SCStreamFrameInfo: Any]],
   225	              let info = attachments.first,
   226	              let statusRaw = info[.status] as? Int, SCFrameStatus(rawValue: statusRaw) == .complete,
   227	              let pixels = CMSampleBufferGetImageBuffer(sample) else { return }
   228	        // Drop before encoding while the phone has not shown the last two frames. They never age out; a phone
   229	        // that stops acknowledging for 3 s ends the stream instead of letting frames pile up.
   230	        let now = ProcessInfo.processInfo.systemUptime
   231	        if let oldest = inFlight.values.min(), now - oldest > 3 {
   232	            stopped = true
   233	            generation.withLock { $0 &+= 1 }
   234	            onError("The phone stopped showing the screen. Open Screen again.")
   235	            onEnded()
   236	            return
   237	        }
   238	        if inFlight.count >= 2 { return }
   239	
   240	        let pts = CMSampleBufferGetPresentationTimeStamp(sample)
   241	        let captureNs = UInt64(max(0, CMTimeGetSeconds(pts)) * 1e9)
   242	        let cursor = cursorPosition()
   243	        // The region this frame actually shows: ScreenCaptureKit applies a new source rect a few frames late.
   244	        let frameRegion = shownRegion(info) ?? region
   245	        let regionChanged = lastSentRegion.map { ScreenStreamer.differs($0, frameRegion) } ?? true
   246	        let key = forceKeyframe || regionChanged
   247	        forceKeyframe = false
   248	        lastSentRegion = frameRegion
   249	        number &+= 1
   250	        let n = number
   251	        let display = displayID, size = outputSize, c = codec
   252	        let gen = generation.withLock { $0 }
   253	        inFlight[n] = now
   254	        let props: CFDictionary? = key ? [kVTEncodeFrameOptionKey_ForceKeyFrame: true] as CFDictionary : nil
   255	        VTCompressionSessionEncodeFrame(encoder, imageBuffer: pixels, presentationTimeStamp: pts, duration: .invalid,
   256	                                        frameProperties: props, infoFlagsOut: nil) { [weak self] status, _, encoded in
   257	            guard let self, self.generation.withLock({ $0 }) == gen else { return }
   258	            guard status == noErr, let encoded, let frame = ScreenStreamer.frame(
   259	                from: encoded, number: n, codec: c, captureTime: captureNs, display: display, region: frameRegion,
   260	                size: size, cursor: cursor) else {
   261	                self.queue.async { self.inFlight[n] = nil; self.forceKeyframe = true }
   262	                return
   263	            }
   264	            self.send(frame)
   265	        }
   266	    }
   267	
   268	    func stream(_ stream: SCStream, didStopWithError error: Error) {
   269	        // Only the live capture's failure matters; a replaced one stopping is expected.
   270	        queue.async { [self] in
   271	            guard stream === self.stream, !stopped else { return }
   272	            onError("The screen stopped: \(error.localizedDescription)")
   273	        }
   274	    }
   275	
   276	    /// The captured rectangle from the frame's own info, normalised to the display.
   277	    private func shownRegion(_ info: [SCStreamFrameInfo: Any]) -> NormalizedRect? {
   278	        guard let dict = info[.screenRect] as? NSDictionary, let r = CGRect(dictionaryRepresentation: dict as CFDictionary),
   279	              displayBounds.width > 0, displayBounds.height > 0 else { return nil }
   280	        var local = r
   281	        if !displayBounds.contains(CGPoint(x: r.midX, y: r.midY)), r.maxX <= displayBounds.width + 1 { local = r } else {
   282	            local = r.offsetBy(dx: -displayBounds.minX, dy: -displayBounds.minY)
   283	        }
   284	        let x = min(max(local.minX / displayBounds.width, 0), 1), y = min(max(local.minY / displayBounds.height, 0), 1)
   285	        let w = min(max(local.width / displayBounds.width, 0.01), 1 - x), h = min(max(local.height / displayBounds.height, 0.01), 1 - y)
   286	        return NormalizedRect(x: x, y: y, width: w, height: h)
   287	    }
   288	
   289	    private static func differs(_ a: NormalizedRect, _ b: NormalizedRect) -> Bool {
   290	        abs(a.x - b.x) > 0.02 || abs(a.y - b.y) > 0.02 || abs(a.width - b.width) > 0.02 || abs(a.height - b.height) > 0.02
   291	    }
   292	
   293	    private func cursorPosition() -> (Float, Float) {
   294	        let p = CGEvent(source: nil)?.location ?? .zero
   295	        guard displayBounds.contains(p) else { return (-1, -1) }
   296	        return (Float((p.x - displayBounds.minX) / displayBounds.width), Float((p.y - displayBounds.minY) / displayBounds.height))
   297	    }
   298	
   299	    static func frame(from sample: CMSampleBuffer, number: UInt32, codec: VideoFrame.Codec, captureTime: UInt64, display: UInt32,
   300	                      region: NormalizedRect, size: CGSize, cursor: (Float, Float)) -> VideoFrame? {
   301	        guard let block = CMSampleBufferGetDataBuffer(sample) else { return nil }
   302	        var length = 0
   303	        var pointer: UnsafeMutablePointer<CChar>?
   304	        guard CMBlockBufferGetDataPointer(block, atOffset: 0, lengthAtOffsetOut: nil, totalLengthOut: &length, dataPointerOut: &pointer) == noErr,
   305	              let pointer else { return nil }
   306	        let payload = Data(bytes: pointer, count: length)
   307	        let attachments = CMSampleBufferGetSampleAttachmentsArray(sample, createIfNecessary: false) as? [[CFString: Any]]
   308	        let notSync = attachments?.first?[kCMSampleAttachmentKey_NotSync] as? Bool ?? false
   309	        var sets: [Data] = []
   310	        if !notSync, let format = CMSampleBufferGetFormatDescription(sample) {
   311	            sets = parameterSets(format, codec: codec)
   312	        }
   313	        return VideoFrame(number: number, isKeyframe: !notSync, codec: codec, captureTime: captureTime, display: display,
   314	                          region: region, width: UInt16(size.width), height: UInt16(size.height),
   315	                          cursorX: cursor.0, cursorY: cursor.1, parameterSets: sets, payload: payload)
   316	    }
   317	
   318	    private static func parameterSets(_ format: CMFormatDescription, codec: VideoFrame.Codec) -> [Data] {
   319	        var count = 0
   320	        var out: [Data] = []
   321	        let get: (Int, UnsafeMutablePointer<UnsafePointer<UInt8>?>, UnsafeMutablePointer<Int>, UnsafeMutablePointer<Int>?) -> OSStatus = { i, ptr, size, countOut in
   322	            codec == .hevc
   323	                ? CMVideoFormatDescriptionGetHEVCParameterSetAtIndex(format, parameterSetIndex: i, parameterSetPointerOut: ptr, parameterSetSizeOut: size, parameterSetCountOut: countOut, nalUnitHeaderLengthOut: nil)
   324	                : CMVideoFormatDescriptionGetH264ParameterSetAtIndex(format, parameterSetIndex: i, parameterSetPointerOut: ptr, parameterSetSizeOut: size, parameterSetCountOut: countOut, nalUnitHeaderLengthOut: nil)
   325	        }
   326	        var p: UnsafePointer<UInt8>?
   327	        var size = 0
   328	        guard get(0, &p, &size, &count) == noErr else { return [] }
   329	        for i in 0..<count {
   330	            if get(i, &p, &size, nil) == noErr, let p { out.append(Data(bytes: p, count: size)) }
   331	        }
   332	        return out
   333	    }
   334	}
     1	import AVFoundation
     2	import CoreMedia
     3	import Network
     4	import Synchronization
     5	import UIKit
     6	import FerryKit
     7	
     8	/// Receives the Mac's screen on its own encrypted channel and shows it (PRD 6.5).
     9	///
    10	/// Frames are decoded by `AVSampleBufferDisplayLayer` straight from the channel's queue, never through the main
    11	/// thread. P-frames are dropped until a keyframe arrives; every shown frame is acknowledged so at most two are
    12	/// in flight.
    13	@MainActor @Observable
    14	final class ScreenSession {
    15	    enum State: Equatable { case idle, starting, streaming, failed(String) }
    16	
    17	    private(set) var state: State = .idle
    18	    private(set) var fps: Double = 0
    19	    private(set) var latencyMs: Double?
    20	    /// The display region the newest frame shows, for mapping touches (0...1 of the display).
    21	    private(set) var shownRegion = NormalizedRect(x: 0, y: 0, width: 1, height: 1)
    22	    private(set) var cursor: CGPoint?
    23	    private(set) var frameSize = CGSize(width: 16, height: 9)
    24	    private(set) var zoom: Double = 1
    25	    private(set) var request: ScreenRequest?
    26	
    27	    let layer = AVSampleBufferDisplayLayer()
    28	    private var sink: VideoSink?
    29	    private var channel: SecureChannel?
    30	    private var generation = 0
    31	    private var lastRegionSend = Date.distantPast
    32	
    33	    var display: UInt32 { request?.display ?? 0 }
    34	
    35	    func start(connection: MacConnection, maxPixels: CGSize, quality: ScreenRequest.Quality = .automatic, display chosen: UInt32? = nil) {
    36	        guard state == .idle || { if case .failed = state { return true }; return false }() else { return }
    37	        guard let welcome = connection.welcome else { return }
    38	        guard connection.permissions.contains(.screen) else {
    39	            state = .failed(String(localized: "Screen is off for this phone. Turn it on in Ferry Host's settings on the Mac."))
    40	            return
    41	        }
    42	        let displayID = chosen.flatMap { id in welcome.displays.first { $0.id == id }?.id }
    43	            ?? (welcome.displays.first(where: \.isMain) ?? welcome.displays.first)?.id ?? 0
    44	        let req = ScreenRequest(display: displayID, region: nil, maxWidth: Int(maxPixels.width), maxHeight: Int(maxPixels.height), quality: quality)
    45	        request = req
    46	        zoom = 1
    47	        state = .starting
    48	        generation += 1
    49	        let gen = generation
    50	        Task {
    51	            do {
    52	                guard case .screenStarted(let token) = try await connection.run(.startScreen(req)) else { return }
    53	                guard gen == generation else { return }
    54	                openChannel(connection: connection, welcome: welcome, token: token, gen: gen)
    55	            } catch let f as CommandFailure {
    56	                state = .failed(f.message)
    57	            } catch {
    58	                state = .failed(String(localized: "The screen did not start."))
    59	            }
    60	        }
    61	    }
    62	
    63	    private func openChannel(connection: MacConnection, welcome: Welcome, token: Data, gen: Int) {
    64	        guard let endpoint = connection.endpoint else { state = .failed(String(localized: "Lost the Mac.")); return }
    65	        let link = TCPLink(endpoint: endpoint, serviceClass: .interactiveVideo)
    66	        guard let ch = try? SecureChannel(link: link, side: .initiator(role: .video, remoteStatic: connection.mac.publicKey),
    67	                                          localStatic: AppModel.shared.identity, label: "ferry.phone.video") else { return }
    68	        let sink = VideoSink(layer: layer, channel: ch, clockOffset: { connection.clockOffset })
    69	        self.sink = sink
    70	        channel = ch
    71	        layer.videoGravity = .resizeAspect
    72	        layer.flush()
    73	        ch.start(.init(ready: { _ in
    74	            let hello = Hello(role: .video, appVersion: DeviceInfo.appVersion, deviceName: DeviceInfo.name,
    75	                              deviceModel: DeviceInfo.model, sessionID: welcome.sessionID, channelToken: token)
    76	            ch.send(.hello, json: hello)
    77	        }))
    78	        nonisolated(unsafe) weak var me = self
    79	        ch.attach(frames: { frame in sink.handle(frame) }, closed: { _ in
    80	            DispatchQueue.main.async {
    81	                MainActor.assumeIsolated {
    82	                    guard let s = me, s.generation == gen, s.channel === ch else { return }
    83	                    if s.state == .streaming || s.state == .starting { s.state = .failed(String(localized: "The screen stopped. Tap to try again.")) }
    84	                    s.channel = nil
    85	                }
    86	            }
    87	        })
    88	        sink.onStats = { stats in
    89	            DispatchQueue.main.async {
    90	                MainActor.assumeIsolated {
    91	                    guard let s = me, s.generation == gen, s.channel === ch else { return }
    92	                    s.state = .streaming
    93	                    s.fps = stats.fps
    94	                    s.latencyMs = stats.latencyMs
    95	                    s.shownRegion = stats.region
    96	                    s.cursor = stats.cursor
    97	                    s.frameSize = stats.size
    98	                    s.followPointer()
    99	                }
   100	            }
   101	        }
   102	        // Only this screen's own sink can ask its own connection for a keyframe.
   103	        sink.onNeedKeyframe = { [weak connection] in
   104	            DispatchQueue.main.async {
   105	                MainActor.assumeIsolated {
   106	                    guard let s = me, s.generation == gen, s.channel === ch, let connection,
   107	                          AppModel.shared.connection === connection else { return }
   108	                    connection.perform(.requestKeyframe)
   109	                }
   110	            }
   111	        }
   112	    }
   113	
   114	    func stop() {
   115	        generation += 1
   116	        channel?.close()
   117	        channel = nil
   118	        sink = nil
   119	        if state != .idle { AppModel.shared.connection?.perform(.stopScreen) }
   120	        state = .idle
   121	        layer.flush()
   122	    }
   123	
   124	    // MARK: Zoom (PRD SCR-4): the zoomed region follows the pointer and is captured at full resolution.
   125	
   126	    func setZoom(_ z: Double) {
   127	        zoom = min(max(z, 1), 4)
   128	        sendRegion(force: true)
   129	    }
   130	
   131	    private func followPointer() {
   132	        guard zoom > 1.01, let c = cursor, let req = request, let r = req.region else { return }
   133	        // Move the region when the pointer leaves its middle 60 percent.
   134	        let inner = CGRect(x: r.x + r.width * 0.2, y: r.y + r.height * 0.2, width: r.width * 0.6, height: r.height * 0.6)
   135	        if !inner.contains(c) { sendRegion(force: false) }
   136	    }
   137	
   138	    private func sendRegion(force: Bool) {
   139	        guard var req = request else { return }
   140	        guard force || Date().timeIntervalSince(lastRegionSend) > 0.1 else { return }
   141	        lastRegionSend = Date()
   142	        if zoom <= 1.01 {
   143	            req.region = nil
   144	        } else {
   145	            let w = 1 / zoom, h = 1 / zoom
   146	            let c = cursor ?? CGPoint(x: 0.5, y: 0.5)
   147	            let x = min(max(c.x - w / 2, 0), 1 - w), y = min(max(c.y - h / 2, 0), 1 - h)
   148	            req.region = NormalizedRect(x: x, y: y, width: w, height: h)
   149	        }
   150	        request = req
   151	        AppModel.shared.connection?.perform(.updateScreen(req))
   152	    }
   153	
   154	    /// Maps a point in the picture (0...1 of the visible video) to the display (0...1).
   155	    func displayPoint(fromPicture u: CGPoint) -> CGPoint {
   156	        let r = shownRegion
   157	        return CGPoint(x: min(max(r.x + u.x * r.width, 0), 1), y: min(max(r.y + u.y * r.height, 0), 1))
   158	    }
   159	}
   160	
   161	/// Decodes on the channel's queue; reports stats to the main thread a few times a second.
   162	final class VideoSink: @unchecked Sendable {
   163	    struct Stats { var fps: Double; var latencyMs: Double?; var region: NormalizedRect; var cursor: CGPoint?; var size: CGSize }
   164	
   165	    private let layer: AVSampleBufferDisplayLayer
   166	    private weak var channel: SecureChannel?
   167	    private let clockOffset: @MainActor () -> Int64?
   168	    /// Written on the main thread, read on the channel's queue.
   169	    private let offset = Mutex<Int64?>(nil)
   170	    private var format: CMVideoFormatDescription?
   171	    private var waitingForKeyframe = true
   172	    private var lastNumber: UInt32 = 0
   173	    private var frames = 0
   174	    private var windowStart = CACurrentMediaTime()
   175	    private var latencies: [Double] = []
   176	    private var lastKeyframeAsk = 0.0
   177	    var onStats: (@Sendable (Stats) -> Void)?
   178	    var onNeedKeyframe: (@Sendable () -> Void)?
   179	
   180	    init(layer: AVSampleBufferDisplayLayer, channel: SecureChannel, clockOffset: @escaping @MainActor () -> Int64?) {
   181	        self.layer = layer
   182	        self.channel = channel
   183	        self.clockOffset = clockOffset
   184	    }
   185	
   186	    func handle(_ frame: Frame) {
   187	        guard frame.type == .videoFrame, let v = try? VideoFrame(decoding: frame.payload) else { return }
   188	        if v.isKeyframe {
   189	            format = VideoSink.formatDescription(v)
   190	            waitingForKeyframe = format == nil
   191	        } else if v.number != lastNumber &+ 1 {
   192	            // A gap breaks the chain of references until the next keyframe.
   193	            waitingForKeyframe = true
   194	        }
   195	        lastNumber = v.number
   196	        if layer.status == .failed {
   197	            layer.flush()
   198	            waitingForKeyframe = true
   199	        }
   200	        guard !waitingForKeyframe, let format, let sample = VideoSink.sampleBuffer(v.payload, format: format) else {
   201	            askKeyframe()
   202	            ack(v)
   203	            return
   204	        }
   205	        layer.enqueue(sample)
   206	        ack(v)
   207	        stats(v)
   208	    }
   209	
   210	    private func ack(_ v: VideoFrame) {
   211	        channel?.send(Frame(.videoAck, VideoAck(number: v.number, shownAt: monotonicNanos()).encoded()))
   212	    }
   213	
   214	    private func askKeyframe() {
   215	        let now = CACurrentMediaTime()
   216	        guard now - lastKeyframeAsk > 0.5 else { return }
   217	        lastKeyframeAsk = now
   218	        onNeedKeyframe?()
   219	    }
   220	
   221	    private func stats(_ v: VideoFrame) {
   222	        frames += 1
   223	        if let offset = offset.withLock({ $0 }) {
   224	            let ms = Double(Int64(bitPattern: monotonicNanos()) - (Int64(bitPattern: v.captureTime) - offset)) / 1e6
   225	            if ms > -100, ms < 3000 { latencies.append(ms) }
   226	        }
   227	        let now = CACurrentMediaTime()
   228	        guard now - windowStart >= 0.5 else { return }
   229	        let fps = Double(frames) / (now - windowStart)
   230	        frames = 0
   231	        windowStart = now
   232	        let sorted = latencies.sorted()
   233	        latencies.removeAll(keepingCapacity: true)
   234	        let latency = sorted.isEmpty ? nil : sorted[sorted.count / 2]
   235	        let cursor = v.cursorX >= 0 ? CGPoint(x: Double(v.cursorX), y: Double(v.cursorY)) : nil
   236	        onStats?(Stats(fps: fps, latencyMs: latency, region: v.region, cursor: cursor, size: CGSize(width: Int(v.width), height: Int(v.height))))
   237	        let getter = clockOffset
   238	        DispatchQueue.main.async { [weak self] in
   239	            let o = MainActor.assumeIsolated { getter() }
   240	            self?.offset.withLock { $0 = o }
   241	        }
   242	    }
   243	
   244	    static func formatDescription(_ v: VideoFrame) -> CMVideoFormatDescription? {
   245	        guard !v.parameterSets.isEmpty else { return nil }
   246	        let joined = v.parameterSets.reduce(Data(), +)
   247	        var offsets: [Int] = []
   248	        var o = 0
   249	        for p in v.parameterSets { offsets.append(o); o += p.count }
   250	        let sizes = v.parameterSets.map(\.count)

exec
/bin/zsh -lc "nl -ba Ferry/Modes/Layouts/PlayEngine.swift | sed -n '1,480p'; nl -ba Ferry/Modes/Layouts/PlaySurface.swift | sed -n '70,125p'; nl -ba Ferry/Modes/Layouts/LayoutLibrary.swift | sed -n '100,180p'; nl -ba FerryKit/Sources/FerryKit/Layout/Layout.swift | sed -n '160,235p'; nl -ba FerryKit/Sources/FerryKit/Layout/ControlAction.swift | sed -n '110,155p'" in /Users/hatim/Desktop/ferry
 succeeded in 0ms:
     1	import SwiftUI
     2	import UIKit
     3	import CoreMotion
     4	import FerryKit
     5	
     6	/// Runs a layout while it plays: each control's touch, what it sends, and what it holds.
     7	///
     8	/// Keys and mouse buttons are counted per code, so two controls holding the same key send one key down and
     9	/// one key up. A key held under different modifiers goes up and down again when its first holder lets go, so
    10	/// the Mac repeats it with the modifiers of whoever still holds it. `releaseAll()` lets go of everything this layout holds; it runs when play ends and when the app leaves
    11	/// the foreground (PRD CONN-4).
    12	@MainActor
    13	final class PlayEngine {
    14	    let layout: FerryLayout
    15	    let live: [UUID: ControlLive]
    16	    private var runtimes: [UUID: Runtime] = [:]
    17	    /// Every hold on each key, oldest first; the oldest one's modifiers are what the Mac has down.
    18	    private var keyHolds: [UInt16: [(token: Int, modifiers: ModifierKeys)]] = [:]
    19	    private var nextToken = 0
    20	    private var buttonCounts: [MouseButton: Int] = [:]
    21	    private var motion: CMMotionManager?
    22	    private var tiltReference: ScreenGravity?
    23	    private var fetchedVolume: VolumeState?
    24	    private var noteClock: Double = 1
    25	    /// The screen's orientation, which turns device gravity into screen axes for tilt.
    26	    var interfaceOrientation: UIInterfaceOrientation = .portrait
    27	    /// Each control's rectangle on screen, kept current by the touch surface.
    28	    var rects: [UUID: CGRect] = [:]
    29	
    30	    private let light = UIImpactFeedbackGenerator(style: .light)
    31	    private let medium = UIImpactFeedbackGenerator(style: .medium)
    32	    private let tick = UISelectionFeedbackGenerator()
    33	
    34	    static let longPress = ClickRegionConfig.longPressSeconds
    35	    static let tapTime = 0.25
    36	    static let tapTravel: CGFloat = 10
    37	
    38	    private final class Runtime {
    39	        var touching = false
    40	        var start = CGPoint.zero
    41	        var last = CGPoint.zero
    42	        var startTime: TimeInterval = 0
    43	        var travel: CGFloat = 0
    44	        /// Keys this control holds, in the order pressed.
    45	        var held: [(code: UInt16, token: Int)] = []
    46	        var button: MouseButton?
    47	        var directions: Set<StickDirection> = []
    48	        var vector = StickVector.zero
    49	        var pendingMove = CGVector.zero
    50	        var pendingAbsolute: CGPoint?
    51	        var pendingScroll = CGVector.zero
    52	        var scrolling = false
    53	        var fired = false
    54	        var timer: Timer?
    55	        var task: Task<Void, Never>?
    56	        var anchor: Double = 0
    57	        var lastSend: TimeInterval = 0
    58	    }
    59	
    60	    init(layout: FerryLayout) {
    61	        self.layout = layout
    62	        var live: [UUID: ControlLive] = [:]
    63	        for c in layout.controls {
    64	            live[c.id] = ControlLive()
    65	            runtimes[c.id] = Runtime()
    66	        }
    67	        self.live = live
    68	    }
    69	
    70	    private var connection: MacConnection? { AppModel.shared.connection }
    71	    private var haptics: Bool { AppModel.shared.settings.haptics }
    72	    private func control(_ id: UUID) -> Control? { layout.control(id) }
    73	
    74	    var hasTilt: Bool { layout.controls.contains { if case .tiltStick = $0.kind { true } else { false } } }
    75	
    76	    // MARK: Lifecycle
    77	
    78	    func start() {
    79	        light.prepare()
    80	        tick.prepare()
    81	        if hasTilt {
    82	            let m = CMMotionManager()
    83	            if m.isDeviceMotionAvailable {
    84	                m.deviceMotionUpdateInterval = 1.0 / 60
    85	                m.startDeviceMotionUpdates()
    86	                motion = m
    87	            } else {
    88	                for c in layout.controls { if case .tiltStick = c.kind { live[c.id]?.note = "Tilt needs a real iPhone" } }
    89	            }
    90	        }
    91	        if layout.controls.contains(where: { if case .slider(let s) = $0.kind { s.binding == .volume } else { false } }) {
    92	            Task { [weak self] in
    93	                guard let c = AppModel.shared.connection, case .volume(let v)? = try? await c.run(.getVolume) else { return }
    94	                self?.fetchedVolume = v
    95	            }
    96	        }
    97	        refreshNotes()
    98	    }
    99	
   100	    func stop() {
   101	        releaseAll()
   102	        motion?.stopDeviceMotionUpdates()
   103	        motion = nil
   104	    }
   105	
   106	    /// While the app is not active nothing is sent, so a tilted phone does not press keys again.
   107	    private(set) var suspended = false
   108	
   109	    func suspend() {
   110	        suspended = true
   111	        releaseAll()
   112	    }
   113	
   114	    func resume() {
   115	        suspended = false
   116	        tiltReference = nil
   117	    }
   118	
   119	    /// Lets go of every key and button this layout holds and forgets every touch.
   120	    func releaseAll() {
   121	        for (id, rt) in runtimes {
   122	            rt.timer?.invalidate()
   123	            rt.timer = nil
   124	            rt.task?.cancel()
   125	            rt.task = nil
   126	            for k in rt.held.reversed() { release(k.code, k.token) }
   127	            rt.held = []
   128	            if let b = rt.button { releaseButton(b) }
   129	            rt.button = nil
   130	            if rt.scrolling { connection?.send(.scroll(dx: 0, dy: 0, phase: .ended, momentum: .none)) }
   131	            rt.scrolling = false
   132	            rt.touching = false
   133	            rt.directions = []
   134	            rt.vector = .zero
   135	            rt.pendingMove = .zero
   136	            rt.pendingScroll = .zero
   137	            rt.pendingAbsolute = nil
   138	            if let l = live[id] {
   139	                l.pressed = false
   140	                l.knob = .zero
   141	                l.point = nil
   142	            }
   143	        }
   144	        // Anything still counted goes up too.
   145	        for (code, holds) in keyHolds {
   146	            connection?.send(.key(code: code, down: false, modifiers: holds.first?.modifiers ?? []))
   147	        }
   148	        keyHolds = [:]
   149	        for b in buttonCounts.keys { connection?.send(.button(b, down: false, modifiers: [])) }
   150	        buttonCounts = [:]
   151	        tiltReference = nil
   152	    }
   153	
   154	    func isTouched(_ id: UUID) -> Bool { runtimes[id]?.touching ?? false }
   155	
   156	    // MARK: Keys, counted per code
   157	
   158	    /// Adds a hold on a key; only the first hold sends the key down. Returns the hold's token.
   159	    private func press(_ code: UInt16, _ mods: ModifierKeys) -> Int {
   160	        nextToken += 1
   161	        var holds = keyHolds[code] ?? []
   162	        holds.append((nextToken, mods))
   163	        if holds.count == 1 { connection?.send(.key(code: code, down: true, modifiers: mods)) }
   164	        keyHolds[code] = holds
   165	        return nextToken
   166	    }
   167	
   168	    /// Removes one hold. The last one sends the key up; if the oldest goes and the next holds other
   169	    /// modifiers, the key goes up and comes down again under them.
   170	    private func release(_ code: UInt16, _ token: Int) {
   171	        guard var holds = keyHolds[code], let i = holds.firstIndex(where: { $0.token == token }) else { return }
   172	        let down = holds[0].modifiers
   173	        holds.remove(at: i)
   174	        guard let next = holds.first else {
   175	            keyHolds[code] = nil
   176	            connection?.send(.key(code: code, down: false, modifiers: down))
   177	            return
   178	        }
   179	        keyHolds[code] = holds
   180	        if next.modifiers != down {
   181	            connection?.send(.key(code: code, down: false, modifiers: down))
   182	            connection?.send(.key(code: code, down: true, modifiers: next.modifiers))
   183	        }
   184	    }
   185	
   186	    /// One press. On a key another control holds, the held key lets go for the press and comes back down,
   187	    /// so the Mac keeps repeating it with its holder's modifiers.
   188	    private func tapKey(_ code: UInt16, _ mods: ModifierKeys) {
   189	        guard let held = keyHolds[code]?.first?.modifiers else {
   190	            connection?.tap(code, modifiers: mods)
   191	            return
   192	        }
   193	        if held == mods {
   194	            connection?.send(.key(code: code, down: true, modifiers: mods))
   195	        } else {
   196	            connection?.send(.key(code: code, down: false, modifiers: held))
   197	            connection?.tap(code, modifiers: mods)
   198	            connection?.send(.key(code: code, down: true, modifiers: held))
   199	        }
   200	    }
   201	
   202	    private func hold(_ rt: Runtime, _ code: UInt16, _ mods: ModifierKeys) {
   203	        rt.held.append((code, press(code, mods)))
   204	    }
   205	
   206	    private func letGo(_ rt: Runtime) {
   207	        for k in rt.held.reversed() { release(k.code, k.token) }
   208	        rt.held = []
   209	    }
   210	
   211	    // MARK: Mouse buttons, counted per button
   212	
   213	    private func pressButton(_ b: MouseButton) {
   214	        let n = buttonCounts[b, default: 0]
   215	        if n == 0 { connection?.send(.button(b, down: true, modifiers: [])) }
   216	        buttonCounts[b] = n + 1
   217	    }
   218	
   219	    private func releaseButton(_ b: MouseButton) {
   220	        guard let n = buttonCounts[b] else { return }
   221	        if n <= 1 {
   222	            buttonCounts[b] = nil
   223	            connection?.send(.button(b, down: false, modifiers: []))
   224	        } else {
   225	            buttonCounts[b] = n - 1
   226	        }
   227	    }
   228	
   229	    // MARK: Touches
   230	
   231	    func began(_ id: UUID, at p: CGPoint, in rect: CGRect, time: TimeInterval) {
   232	        guard !suspended, let c = control(id), let rt = runtimes[id], let l = live[id], !rt.touching else { return }
   233	        rt.touching = true
   234	        rt.start = p
   235	        rt.last = p
   236	        rt.startTime = time
   237	        rt.travel = 0
   238	        rt.fired = false
   239	        switch c.kind {
   240	        case .button(let b):
   241	            l.pressed = true
   242	            feel(light)
   243	            pressButton(b, id: id, rt: rt)
   244	        case .joystick(let s):
   245	            stick(id, s, vector: stickVector(p, rect))
   246	        case .tiltStick:
   247	            // Touching a tilt stick recentres it on the phone's attitude now.
   248	            tiltReference = nil
   249	            l.pressed = true
   250	            feel(medium)
   251	        case .touchRegion(let t):
   252	            l.point = local(p, rect)
   253	            if t.mode == .absolute { rt.pendingAbsolute = local(p, rect) }
   254	        case .clickRegion(let cr):
   255	            l.pressed = true
   256	            feel(light)
   257	            clickBegan(cr, id: id, rt: rt)
   258	        case .scrollRegion:
   259	            l.point = local(p, rect)
   260	        case .slider(let s):
   261	            l.pressed = true
   262	            sliderMoved(s, id: id, rt: rt, position: position(p, rect), first: true)
   263	        }
   264	    }
   265	
   266	    func moved(_ id: UUID, to p: CGPoint, in rect: CGRect) {
   267	        guard let c = control(id), let rt = runtimes[id], let l = live[id], rt.touching else { return }
   268	        let d = CGVector(dx: p.x - rt.last.x, dy: p.y - rt.last.y)
   269	        rt.last = p
   270	        rt.travel = max(rt.travel, hypot(p.x - rt.start.x, p.y - rt.start.y))
   271	        switch c.kind {
   272	        case .joystick(let s):
   273	            stick(id, s, vector: stickVector(p, rect))
   274	        case .touchRegion(let t):
   275	            l.point = local(p, rect, clamp: true)
   276	            if t.mode == .relative {
   277	                rt.pendingMove.dx += d.dx * t.speed
   278	                rt.pendingMove.dy += d.dy * t.speed
   279	            } else {
   280	                rt.pendingAbsolute = local(p, rect, clamp: true)
   281	            }
   282	        case .scrollRegion(let s):
   283	            l.point = local(p, rect, clamp: true)
   284	            if s.axis == .vertical { rt.pendingScroll.dy += d.dy * s.speed } else { rt.pendingScroll.dx += d.dx * s.speed }
   285	        case .slider(let s):
   286	            sliderMoved(s, id: id, rt: rt, position: position(p, rect), first: false)
   287	        case .button, .tiltStick, .clickRegion:
   288	            break
   289	        }
   290	    }
   291	
   292	    func ended(_ id: UUID, at p: CGPoint, time: TimeInterval, cancelled: Bool) {
   293	        guard let c = control(id), let rt = runtimes[id], let l = live[id], rt.touching else { return }
   294	        let isTap = !cancelled && time - rt.startTime < Self.tapTime && rt.travel < Self.tapTravel
   295	        rt.timer?.invalidate()
   296	        rt.timer = nil
   297	        switch c.kind {
   298	        case .button:
   299	            letGo(rt)
   300	            l.pressed = false
   301	        case .joystick(let s):
   302	            withAnimation(.spring(duration: 0.18)) { stick(id, s, vector: .zero) }
   303	        case .tiltStick:
   304	            l.pressed = false
   305	        case .touchRegion(let t):
   306	            flush(id, rt)
   307	            l.point = nil
   308	            if t.tapClicks, isTap { click(.left, count: 1) }
   309	        case .clickRegion(let cr):
   310	            l.pressed = false
   311	            clickEnded(cr, rt: rt, cancelled: cancelled)
   312	        case .scrollRegion:
   313	            flush(id, rt)
   314	            if rt.scrolling { connection?.send(.scroll(dx: 0, dy: 0, phase: cancelled ? .cancelled : .ended, momentum: .none)) }
   315	            rt.scrolling = false
   316	            l.point = nil
   317	        case .slider(let s):
   318	            l.pressed = false
   319	            sliderEnded(s, id: id, rt: rt)
   320	        }
   321	        rt.touching = false
   322	    }
   323	
   324	    // MARK: Buttons (LAY-4, LAY-14, LAY-15)
   325	
   326	    private func pressButton(_ b: ButtonConfig, id: UUID, rt: Runtime) {
   327	        switch b.action {
   328	        case .key(let k):
   329	            if b.repeatWhileHeld || KeyCode.modifiers[k.code] != nil {
   330	                hold(rt, k.code, k.modifiers)
   331	            } else {
   332	                tapKey(k.code, k.modifiers)
   333	            }
   334	        case .combo(let codes):
   335	            // Held together while touched; with repeat off, pressed together once and released in reverse.
   336	            for code in codes { hold(rt, code, []) }
   337	            if !b.repeatWhileHeld { letGo(rt) }
   338	        case .sequence(let steps):
   339	            runSequence(steps, rt: rt)
   340	        case .ferry(let f):
   341	            fire(f)
   342	            if b.repeatWhileHeld, f.repeats {
   343	                rt.timer = Timer.scheduledTimer(withTimeInterval: 0.4, repeats: false) { [weak self] _ in
   344	                    MainActor.assumeIsolated { self?.startRepeating(f, id: id) }
   345	                }
   346	            }
   347	        }
   348	    }
   349	
   350	    private func startRepeating(_ f: FerryAction, id: UUID) {
   351	        guard let rt = runtimes[id], rt.touching else { return }
   352	        fire(f)
   353	        // Lifting the finger invalidates this timer (ended, releaseAll).
   354	        rt.timer = Timer.scheduledTimer(withTimeInterval: 0.12, repeats: true) { [weak self] _ in
   355	            MainActor.assumeIsolated {
   356	                guard let self, let rt = self.runtimes[id], rt.touching else { return }
   357	                self.fire(f)
   358	            }
   359	        }
   360	    }
   361	
   362	    private func runSequence(_ steps: [SequenceStep], rt: Runtime) {
   363	        rt.task?.cancel()
   364	        rt.task = Task { [weak self] in
   365	            for step in steps {
   366	                if step.delayMs > 0 { try? await Task.sleep(for: .milliseconds(step.delayMs)) }
   367	                guard !Task.isCancelled, let self else { return }
   368	                self.tapKey(step.key.code, step.key.modifiers)
   369	            }
   370	        }
   371	    }
   372	
   373	    private func fire(_ f: FerryAction) {
   374	        guard let c = connection else { return }
   375	        if let e = f.inputEvent {
   376	            c.send(e)
   377	        } else if let cmd = f.command(muted: (c.volume ?? fetchedVolume)?.muted) {
   378	            c.perform(cmd)
   379	        }
   380	    }
   381	
   382	    // MARK: Sticks (LAY-5, LAY-6, LAY-16)
   383	
   384	    /// Deflection of a touch from the stick's centre; full travel puts the knob against the ring.
   385	    private func stickVector(_ p: CGPoint, _ rect: CGRect) -> StickVector {
   386	        let d = min(rect.width, rect.height)
   387	        let travel = max((d - d * 0.39) / 2, 1)
   388	        return StickVector(x: (p.x - rect.midX) / travel, y: -(p.y - rect.midY) / travel).limited
   389	    }
   390	
   391	    private func stick(_ id: UUID, _ s: StickConfig, vector: StickVector) {
   392	        guard let rt = runtimes[id] else { return }
   393	        rt.vector = vector
   394	        if let l = live[id] {
   395	            let k = CGPoint(x: vector.x, y: -vector.y)
   396	            if l.knob != k { l.knob = k }
   397	        }
   398	        guard s.drives == .keys else { return }
   399	        let (dirs, keys) = StickMapper.keys(vector, config: s, previous: rt.directions)
   400	        guard dirs != rt.directions else { return }
   401	        let before = Set(rt.held.map(\.code))
   402	        for code in before.subtracting(keys) {
   403	            for k in rt.held where k.code == code { release(code, k.token) }
   404	            rt.held.removeAll { $0.code == code }
   405	        }
   406	        for code in keys.subtracting(before) { hold(rt, code, []) }
   407	        rt.directions = dirs
   408	        if !dirs.isEmpty, haptics { tick.selectionChanged() }
   409	    }
   410	
   411	    // MARK: Click regions (LAY-2)
   412	
   413	    private func clickBegan(_ cr: ClickRegionConfig, id: UUID, rt: Runtime) {
   414	        switch cr.button {
   415	        case .left, .right:
   416	            let b: MouseButton = cr.button == .left ? .left : .right
   417	            switch cr.press {
   418	            case .single:
   419	                pressButton(b)
   420	                rt.button = b
   421	            case .double, .triple:
   422	                click(b, count: cr.press.count)
   423	            case .long:
   424	                scheduleLongPress(id: id, button: b)
   425	            }
   426	        case .combined:
   427	            scheduleLongPress(id: id, button: .right)
   428	        }
   429	    }
   430	
   431	    /// Clicks once the finger has stayed put for the long-press time.
   432	    private func scheduleLongPress(id: UUID, button b: MouseButton) {
   433	        runtimes[id]?.timer = Timer.scheduledTimer(withTimeInterval: Self.longPress, repeats: false) { [weak self] _ in
   434	            MainActor.assumeIsolated {
   435	                guard let self, let rt = self.runtimes[id], rt.touching, rt.travel < 14 else { return }
   436	                rt.fired = true
   437	                self.feel(self.medium)
   438	                self.click(b, count: 1)
   439	            }
   440	        }
   441	    }
   442	
   443	    private func clickEnded(_ cr: ClickRegionConfig, rt: Runtime, cancelled: Bool) {
   444	        if let b = rt.button {
   445	            releaseButton(b)
   446	            rt.button = nil
   447	        }
   448	        if cr.button == .combined, !rt.fired, !cancelled {
   449	            click(.left, count: cr.press == .long ? 1 : cr.press.count)
   450	        }
   451	    }
   452	
   453	    /// Clicks in quick succession; Ferry Host counts them into double and triple clicks itself. A button
   454	    /// another control holds down is mid-press, so it cannot click until that control lets go.
   455	    private func click(_ b: MouseButton, count: Int) {
   456	        guard let c = connection, buttonCounts[b] == nil else { return }
   457	        let t = monotonicNanos()
   458	        for _ in 0..<max(count, 1) {
   459	            c.send(.button(b, down: true, modifiers: []), touchTime: t)
   460	            c.send(.button(b, down: false, modifiers: []), touchTime: t)
   461	        }
   462	    }
   463	
   464	    // MARK: Sliders (LAY-17)
   465	
   466	    private func sliderMoved(_ s: SliderConfig, id: UUID, rt: Runtime, position v: Double, first: Bool) {
   467	        guard let l = live[id], l.note == nil else { return }
   468	        l.value = v
   469	        switch s.binding {
   470	        case .volume:
   471	            let now = CACurrentMediaTime()
   472	            if first || now - rt.lastSend > 0.08 {
   473	                rt.lastSend = now
   474	                connection?.perform(.setVolume(Float(v)))
   475	            }
   476	        case .brightness:
   477	            if first { rt.anchor = v; return }
   478	            let step = 0.1
   479	            let n = Int((v - rt.anchor) / step)
   480	            guard n != 0 else { return }
    70	        engine.suspend()
    71	    }
    72	
    73	    override func layoutSubviews() {
    74	        super.layoutSubviews()
    75	        var rects: [UUID: CGRect] = [:]
    76	        for c in engine.layout.controls { rects[c.id] = rect(for: c) }
    77	        engine.rects = rects
    78	        rebuildAccessibility()
    79	    }
    80	
    81	    private func rect(for c: Control) -> CGRect {
    82	        CGRect(x: c.frame.x * bounds.width, y: c.frame.y * bounds.height, width: c.frame.width * bounds.width, height: c.frame.height * bounds.height)
    83	    }
    84	
    85	    /// Only points on a control are the surface's; the rest fall through to SwiftUI, so the exit button and
    86	    /// the chips above it get their taps.
    87	    override func point(inside point: CGPoint, with event: UIEvent?) -> Bool {
    88	        guard bounds.contains(point), !reserved.contains(where: { $0.contains(point) }) else { return false }
    89	        return engine.layout.controls.contains { rect(for: $0).contains(point) }
    90	    }
    91	
    92	    /// The topmost control under a point, if it is free to take a finger. A second finger on a control that
    93	    /// is already held does nothing; it never reaches a control hidden underneath.
    94	    private func control(at p: CGPoint) -> Control? {
    95	        guard let top = engine.layout.controls.last(where: { rect(for: $0).contains(p) }), !engine.isTouched(top.id) else { return nil }
    96	        return top
    97	    }
    98	
    99	    // MARK: Touches
   100	
   101	    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
   102	        for t in touches {
   103	            let p = t.location(in: self)
   104	            guard let c = control(at: p) else { continue }
   105	            owners[t] = c.id
   106	            engine.began(c.id, at: p, in: rect(for: c), time: t.timestamp)
   107	        }
   108	    }
   109	
   110	    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
   111	        for t in touches {
   112	            guard let id = owners[t], let c = engine.layout.control(id) else { continue }
   113	            engine.moved(id, to: t.preciseLocation(in: self), in: rect(for: c))
   114	        }
   115	    }
   116	
   117	    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) { finish(touches, cancelled: false) }
   118	    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) { finish(touches, cancelled: true) }
   119	
   120	    private func finish(_ touches: Set<UITouch>, cancelled: Bool) {
   121	        for t in touches {
   122	            guard let id = owners.removeValue(forKey: t) else { continue }
   123	            engine.ended(id, at: t.location(in: self), time: t.timestamp, cancelled: cancelled)
   124	        }
   125	    }
   100	        try? FileManager.default.removeItem(at: url(for: id))
   101	        layouts.removeAll { $0.id == id }
   102	    }
   103	
   104	    @discardableResult
   105	    func duplicate(_ l: FerryLayout) -> FerryLayout {
   106	        let copy = l.duplicated()
   107	        save(copy)
   108	        return copy
   109	    }
   110	
   111	    func layout(_ id: UUID) -> FerryLayout? { layouts.first { $0.id == id } }
   112	
   113	    var missingStarters: [FerryLayout] { FerryLayout.starters.filter { s in !layouts.contains { $0.id == s.id } } }
   114	
   115	    func restoreStarters() {
   116	        for s in missingStarters { save(s) }
   117	    }
   118	
   119	    /// Reads a `.ferrylayout` from Files or another app. A layout whose ID is already here arrives as a new one.
   120	    @discardableResult
   121	    func importFile(at url: URL) -> FerryLayout? {
   122	        let scoped = url.startAccessingSecurityScopedResource()
   123	        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
   124	        do {
   125	            var l = try FerryLayout.decode(try Self.readLayoutFile(url))
   126	            if layouts.contains(where: { $0.id == l.id }) { l.id = UUID() }
   127	            save(l)
   128	            AppModel.shared.notice = "Added \(l.name)."
   129	            return l
   130	        } catch let e as LayoutFileError {
   131	            AppModel.shared.notice = e.message
   132	        } catch {
   133	            AppModel.shared.notice = "Ferry could not read that file."
   134	        }
   135	        return nil
   136	    }
   137	
   138	    /// Reads at most one byte past the layout size limit, whatever size the file provider reports.
   139	    private static func readLayoutFile(_ url: URL) throws -> Data {
   140	        var result: Result<Data, Error> = .failure(LayoutFileError.notALayout)
   141	        var coordinationError: NSError?
   142	        NSFileCoordinator().coordinate(readingItemAt: url, options: [], error: &coordinationError) { readURL in
   143	            result = Result {
   144	                let h = try FileHandle(forReadingFrom: readURL)
   145	                defer { try? h.close() }
   146	                let data = try h.read(upToCount: FerryLayout.maxFileBytes + 1) ?? Data()
   147	                guard data.count <= FerryLayout.maxFileBytes else { throw LayoutFileError.tooLarge }
   148	                return data
   149	            }
   150	        }
   151	        if let coordinationError { throw coordinationError }
   152	        return try result.get()
   153	    }
   154	
   155	    // MARK: App names
   156	
   157	    func appName(_ bundleID: String) -> String {
   158	        appNames[bundleID] ?? Self.knownApps[bundleID] ?? bundleID.components(separatedBy: ".").last ?? bundleID
   159	    }
   160	
   161	    func learn(_ apps: [(String, String)]) {
   162	        var changed = false
   163	        for (id, name) in apps where appNames[id] != name {
   164	            appNames[id] = name
   165	            changed = true
   166	        }
   167	        if changed { UserDefaults.standard.set(appNames, forKey: "layoutAppNames") }
   168	    }
   169	
   170	    // MARK: Play and edit
   171	
   172	    func play(_ l: FerryLayout) {
   173	        LayoutStage.show(.play(l.id), orientation: l.orientation) {
   174	            LayoutPlayView(layout: l).id(l.id)
   175	        }
   176	    }
   177	
   178	    func edit(_ l: FerryLayout) {
   179	        LayoutStage.show(.edit(l.id), orientation: l.orientation) {
   180	            LayoutEditorView(layout: l)
   160	/// Why a layout file could not be opened, in words the phone can show.
   161	public enum LayoutFileError: Error, Sendable, Equatable {
   162	    case notALayout
   163	    case newerVersion(Int)
   164	    case unsupportedVersion(Int)
   165	    case damaged
   166	    case tooLarge
   167	
   168	    public var message: String {
   169	        switch self {
   170	        case .notALayout: "That file is not a Ferry layout."
   171	        case .newerVersion: "This layout was made with a newer Ferry. Update Ferry to open it."
   172	        case .unsupportedVersion: "This layout uses a format Ferry cannot read."
   173	        case .damaged: "This layout file is damaged."
   174	        case .tooLarge: "That file is too large to be a layout."
   175	        }
   176	    }
   177	}
   178	
   179	extension KeyedDecodingContainer {
   180	    enum ArrayOverflow { case refuse, keepFirst }
   181	
   182	    /// Decodes an array of at most `max` elements, checking the count before decoding any. `.keepFirst`
   183	    /// decodes the first `max` and skips the rest without building them.
   184	    func decodeArray<T: Decodable>(_ type: T.Type, forKey key: Key, max: Int, overflow: ArrayOverflow) throws -> [T] {
   185	        var u = try nestedUnkeyedContainer(forKey: key)
   186	        if let n = u.count, n > max, overflow == .refuse { throw LayoutFileError.damaged }
   187	        var out: [T] = []
   188	        while !u.isAtEnd {
   189	            guard out.count < max else {
   190	                if overflow == .refuse { throw LayoutFileError.damaged }
   191	                break
   192	            }
   193	            out.append(try u.decode(T.self))
   194	        }
   195	        return out
   196	    }
   197	}
   198	
   199	extension Layout: Codable {
   200	    enum CodingKeys: String, CodingKey {
   201	        case format, version, id, name, background, orientation, controls, linkedApps, locked, exitButton, showsTimer
   202	    }
   203	
   204	    public init(from decoder: Decoder) throws {
   205	        let c = try decoder.container(keyedBy: CodingKeys.self)
   206	        guard (try? c.decode(String.self, forKey: .format)) == Layout.formatMarker,
   207	              let v = try? c.decode(Int.self, forKey: .version) else { throw LayoutFileError.notALayout }
   208	        guard v >= 1 else { throw LayoutFileError.unsupportedVersion(v) }
   209	        guard v <= Layout.currentVersion else { throw LayoutFileError.newerVersion(v) }
   210	        version = v
   211	        id = (try? c.decode(UUID.self, forKey: .id)) ?? UUID()
   212	        name = (try? c.decode(String.self, forKey: .name)) ?? "Layout"
   213	        // An unknown colour or orientation from a hand-edited file falls back rather than refusing the file.
   214	        background = (try? c.decode(LayoutBackground.self, forKey: .background)) ?? .paper
   215	        orientation = (try? c.decode(LayoutOrientation.self, forKey: .orientation)) ?? .any
   216	        // Counted before any control is decoded, so a hostile file cannot make Ferry build a huge list first.
   217	        controls = try c.contains(.controls) && !c.decodeNil(forKey: .controls) ? try c.decodeArray(Control.self, forKey: .controls, max: Layout.maxControls, overflow: .refuse) : []
   218	        linkedApps = (try? c.decode([String].self, forKey: .linkedApps)) ?? []
   219	        locked = (try? c.decode(Bool.self, forKey: .locked)) ?? false
   220	        exitButton = (try? c.decode(ExitButtonSettings.self, forKey: .exitButton)) ?? ExitButtonSettings()
   221	        showsTimer = (try? c.decode(Bool.self, forKey: .showsTimer)) ?? false
   222	        self = clamped()
   223	        // Two controls with one ID would share touch state; give the later one its own.
   224	        var ids = Set<UUID>()
   225	        for i in controls.indices where !ids.insert(controls[i].id).inserted { controls[i].id = UUID() }
   226	    }
   227	
   228	    public func encode(to encoder: Encoder) throws {
   229	        var c = encoder.container(keyedBy: CodingKeys.self)
   230	        try c.encode(Layout.formatMarker, forKey: .format)
   231	        try c.encode(version, forKey: .version)
   232	        try c.encode(id, forKey: .id)
   233	        try c.encode(name, forKey: .name)
   234	        try c.encode(background, forKey: .background)
   235	        try c.encode(orientation, forKey: .orientation)
   110	        case .sequence(let steps): steps.isEmpty ? "Nothing yet" : steps.map(\.key.display).joined(separator: " then ")
   111	        case .ferry(let f): f.title
   112	        }
   113	    }
   114	
   115	    func clamped() -> ControlAction {
   116	        switch self {
   117	        case .key, .ferry:
   118	            return self
   119	        case .combo(let codes):
   120	            var seen = Set<UInt16>()
   121	            return .combo(Array(codes.filter { seen.insert($0).inserted }.prefix(Self.maxComboKeys)))
   122	        case .sequence(let steps):
   123	            return .sequence(steps.prefix(Self.maxSequenceSteps).map {
   124	                SequenceStep($0.key, delayMs: min(max($0.delayMs, 0), SequenceStep.maxDelayMs))
   125	            })
   126	        }
   127	    }
   128	}
   129	
   130	extension ControlAction: Codable {
   131	    enum CodingKeys: String, CodingKey { case type, key, codes, steps, ferry }
   132	    enum Kind: String, Codable { case key, combo, sequence, ferry }
   133	
   134	    public init(from decoder: Decoder) throws {
   135	        let c = try decoder.container(keyedBy: CodingKeys.self)
   136	        switch try c.decode(Kind.self, forKey: .type) {
   137	        case .key: self = .key(try c.decode(KeyPress.self, forKey: .key))
   138	        // Longer lists are cut to the limit, as clamped() does, without decoding the rest.
   139	        case .combo: self = .combo(try c.decodeArray(UInt16.self, forKey: .codes, max: Self.maxComboKeys * 4, overflow: .keepFirst))
   140	        case .sequence: self = .sequence(try c.decodeArray(SequenceStep.self, forKey: .steps, max: Self.maxSequenceSteps, overflow: .keepFirst))
   141	        case .ferry: self = .ferry(try c.decode(FerryAction.self, forKey: .ferry))
   142	        }
   143	        self = clamped()
   144	    }
   145	
   146	    public func encode(to encoder: Encoder) throws {
   147	        var c = encoder.container(keyedBy: CodingKeys.self)
   148	        switch self {
   149	        case .key(let k): try c.encode(Kind.key, forKey: .type); try c.encode(k, forKey: .key)
   150	        case .combo(let codes): try c.encode(Kind.combo, forKey: .type); try c.encode(codes, forKey: .codes)
   151	        case .sequence(let s): try c.encode(Kind.sequence, forKey: .type); try c.encode(s, forKey: .steps)
   152	        case .ferry(let f): try c.encode(Kind.ferry, forKey: .type); try c.encode(f, forKey: .ferry)
   153	        }
   154	    }
   155	}

exec
/bin/zsh -lc "nl -ba FerryHost/Files/FileReceiver.swift | sed -n '1,260p'; nl -ba Ferry/Connection/FileSender.swift | sed -n '1,240p'; nl -ba FerryHost/Session/ControlSession.swift | sed -n '1,500p'" in /Users/hatim/Desktop/ferry
 succeeded in 0ms:
     1	import CryptoKit
     2	import Foundation
     3	import Synchronization
     4	import FerryKit
     5	
     6	/// Writes files from the phone into ~/Downloads (PRD FILE-1): names sanitised, never overwriting, marked as
     7	/// downloaded from elsewhere, size-capped, and checked against the phone's SHA-256 before they appear.
     8	final class FileReceiver: @unchecked Sendable {
     9	    /// The size cap from Ferry Host's settings (default 2 GB, PRD FILE-1).
    10	    static var maxSize: UInt64 {
    11	        let v = UserDefaults.standard.integer(forKey: "maxFileSizeMB")
    12	        return UInt64(v > 0 ? v : 2048) * 1_048_576
    13	    }
    14	    static let maxConcurrent = 4
    15	    static let maxQueuedBytes = 16 * 1_048_576
    16	    static let maxQueuedMessages = 2048
    17	    /// What a message without file bytes counts for in the queue.
    18	    static let messageOverhead = 512
    19	
    20	    private struct Incoming {
    21	        var name: String
    22	        var size: UInt64
    23	        var received: UInt64 = 0
    24	        var handle: FileHandle
    25	        var temp: URL
    26	        var hash = SHA256()
    27	    }
    28	
    29	    private let queue = DispatchQueue(label: "ferry.host.files")
    30	    private var files: [UInt32: Incoming] = [:]
    31	    /// Messages and bytes handed in but not yet handled; a phone that ignores progress messages, or floods
    32	    /// offers and cancels, hits this and is cut off.
    33	    private let queued = Mutex((bytes: 0, messages: 0))
    34	    /// Set the moment the channel is abandoned (lock, revoke, close), before queued work runs. A file is moved
    35	    /// into Downloads only under this lock while it is still false, so nothing appears after a lock.
    36	    private let abandoned = Mutex(false)
    37	    private let phoneName: String
    38	    private let reply: @Sendable (BulkMessage) -> Void
    39	
    40	    init(phoneName: String, reply: @escaping @Sendable (BulkMessage) -> Void) {
    41	        self.phoneName = phoneName
    42	        self.reply = reply
    43	    }
    44	
    45	    private var downloads: URL { FileManager.default.urls(for: .downloadsDirectory, in: .userDomainMask)[0] }
    46	
    47	    /// Takes one message; returns false when the phone broke the rules and the channel should close.
    48	    func handle(_ m: BulkMessage) -> Bool {
    49	        guard !abandoned.withLock({ $0 }) else { return false }
    50	        var bytes = FileReceiver.messageOverhead
    51	        switch m {
    52	        case let .chunk(_, _, data): bytes += data.count
    53	        case let .offer(_, _, name): bytes += name.utf8.count
    54	        default: break
    55	        }
    56	        let ok = queued.withLock { q -> Bool in
    57	            guard q.bytes + bytes <= FileReceiver.maxQueuedBytes, q.messages < FileReceiver.maxQueuedMessages else { return false }
    58	            q.bytes += bytes
    59	            q.messages += 1
    60	            return true
    61	        }
    62	        guard ok else { return false }
    63	        let counted = bytes
    64	        queue.async { [self] in
    65	            defer { queued.withLock { $0.bytes -= counted; $0.messages -= 1 } }
    66	            guard !abandoned.withLock({ $0 }) else { return }
    67	            switch m {
    68	            case let .offer(id, size, name):
    69	                guard files[id] == nil else { reply(.failed(id: id, message: "That file is already on its way.")); return }
    70	                guard files.count < FileReceiver.maxConcurrent else { reply(.failed(id: id, message: "Too many files at once. Send fewer.")); return }
    71	                guard size <= FileReceiver.maxSize else {
    72	                    reply(.failed(id: id, message: "Files over \(FileReceiver.maxSize / 1_048_576) MB do not go across. Change the limit in Ferry Host's settings."))
    73	                    return
    74	                }
    75	                let values = try? downloads.resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey])
    76	                if let free = values?.volumeAvailableCapacityForImportantUsage, UInt64(free) < size + 100_000_000 {
    77	                    reply(.failed(id: id, message: "The Mac does not have room for this file."))
    78	                    return
    79	                }
    80	                let temp = downloads.appendingPathComponent(".ferry-\(UUID().uuidString).partial")
    81	                guard FileManager.default.createFile(atPath: temp.path, contents: nil),
    82	                      let h = try? FileHandle(forWritingTo: temp) else {
    83	                    reply(.failed(id: id, message: "Could not write to Downloads."))
    84	                    return
    85	                }
    86	                files[id] = Incoming(name: BulkMessage.safeName(name), size: size, handle: h, temp: temp)
    87	            case let .chunk(id, offset, data):
    88	                guard var f = files[id], offset == f.received, f.received + UInt64(data.count) <= f.size else {
    89	                    fail(id, "The file arrived out of order.")
    90	                    return
    91	                }
    92	                f.handle.write(data)
    93	                f.hash.update(data: data)
    94	                let before = f.received
    95	                f.received += UInt64(data.count)
    96	                files[id] = f
    97	                if f.received / 1_048_576 != before / 1_048_576 { reply(.progress(id: id, received: f.received)) }
    98	            case let .done(id, sha):
    99	                guard let f = files.removeValue(forKey: id) else { return }
   100	                try? f.handle.close()
   101	                let digest = Data(f.hash.finalize())
   102	                guard f.received == f.size, digest == sha else {
   103	                    try? FileManager.default.removeItem(at: f.temp)
   104	                    reply(.failed(id: id, message: "The file was damaged on the way. Send it again."))
   105	                    return
   106	                }
   107	                let final = uniqueURL(for: f.name)
   108	                do {
   109	                    // Mark it before it appears under its real name; an unmarked file never shows up.
   110	                    guard FileReceiver.quarantine(f.temp, from: phoneName) else {
   111	                        try? FileManager.default.removeItem(at: f.temp)
   112	                        reply(.failed(id: id, message: "Could not mark the file as downloaded. It was not saved."))
   113	                        return
   114	                    }
   115	                    let moved = try abandoned.withLock { gone -> Bool in
   116	                        guard !gone else { return false }
   117	                        try FileManager.default.moveItem(at: f.temp, to: final)
   118	                        return true
   119	                    }
   120	                    guard moved else {
   121	                        try? FileManager.default.removeItem(at: f.temp)
   122	                        return
   123	                    }
   124	                    reply(.saved(id: id, name: final.lastPathComponent))
   125	                    HostLog.write("file saved \(final.lastPathComponent) (\(f.size) bytes)")
   126	                } catch {
   127	                    try? FileManager.default.removeItem(at: f.temp)
   128	                    reply(.failed(id: id, message: "Could not save the file."))
   129	                }
   130	            case let .cancel(id):
   131	                fail(id, nil)
   132	            case .saved, .failed, .progress, .ready:
   133	                break
   134	            }
   135	        }
   136	        return true
   137	    }
   138	
   139	    /// Stops at once: no queued chunk or done is handled after this, and partial files are removed.
   140	    func abandon() {
   141	        abandoned.withLock { $0 = true }
   142	        queue.async { [self] in
   143	            for (id, _) in files { fail(id, nil) }
   144	        }
   145	    }
   146	
   147	    private func fail(_ id: UInt32, _ message: String?) {
   148	        if let f = files.removeValue(forKey: id) {
   149	            try? f.handle.close()
   150	            try? FileManager.default.removeItem(at: f.temp)
   151	        }
   152	        if let message { reply(.failed(id: id, message: message)) }
   153	    }
   154	
   155	    /// "photo.jpg", then "photo 2.jpg", and so on; never replaces an existing file.
   156	    private func uniqueURL(for name: String) -> URL {
   157	        let base = (name as NSString).deletingPathExtension, ext = (name as NSString).pathExtension
   158	        var candidate = downloads.appendingPathComponent(name)
   159	        var n = 2
   160	        while FileManager.default.fileExists(atPath: candidate.path) {
   161	            candidate = downloads.appendingPathComponent(ext.isEmpty ? "\(base) \(n)" : "\(base) \(n).\(ext)")
   162	            n += 1
   163	        }
   164	        return candidate
   165	    }
   166	
   167	    /// Marks the file as downloaded from another device, as Safari and AirDrop do.
   168	    @discardableResult
   169	    static func quarantine(_ url: URL, from phone: String) -> Bool {
   170	        let value = String(format: "0081;%08x;Ferry;", Int(Date().timeIntervalSince1970))
   171	        let marked = value.withCString { setxattr(url.path, "com.apple.quarantine", $0, strlen($0), 0, 0) } == 0
   172	        if let plist = try? PropertyListSerialization.data(fromPropertyList: ["Ferry", phone], format: .binary, options: 0) {
   173	            _ = plist.withUnsafeBytes { setxattr(url.path, "com.apple.metadata:kMDItemWhereFroms", $0.baseAddress, plist.count, 0, 0) }
   174	        }
   175	        return marked
   176	    }
   177	}
     1	import CryptoKit
     2	import Foundation
     3	import Network
     4	import FerryKit
     5	
     6	/// Sends photos and files to the Mac's Downloads on the bulk channel (PRD FILE-1), keeping at most 4 MB
     7	/// unconfirmed so even large files never pile up in memory.
     8	@MainActor @Observable
     9	final class FileSender {
    10	    struct Item: Identifiable, Equatable {
    11	        enum State: Equatable { case waiting, sending, saved(String), failed(String) }
    12	        var id: UInt32
    13	        var name: String
    14	        var size: UInt64
    15	        var sent: UInt64 = 0
    16	        var state: State = .waiting
    17	        var fraction: Double { size == 0 ? 1 : Double(sent) / Double(size) }
    18	    }
    19	
    20	    enum Source { case data(Data), file(URL) }
    21	
    22	    private(set) var items: [Item] = []
    23	    private var queue: [(UInt32, String, Source)] = []
    24	    private var channel: SecureChannel?
    25	    private var nextID: UInt32 = 1
    26	    private var confirmed: [UInt32: UInt64] = [:]
    27	    private var waiter: CheckedContinuation<Void, Never>?
    28	    private var finished: [UInt32: CheckedContinuation<BulkMessage, Never>] = [:]
    29	    private var busy = false
    30	    private var readyWaiter: CheckedContinuation<Bool, Never>?
    31	    private var isReady = false
    32	
    33	    func add(name: String, source: Source, size: UInt64) {
    34	        let id = nextID
    35	        nextID += 1
    36	        items.append(Item(id: id, name: name, size: size))
    37	        queue.append((id, name, source))
    38	        if !busy { Task { await run() } }
    39	    }
    40	
    41	    private func run() async {
    42	        busy = true
    43	        defer { busy = false }
    44	        guard let c = AppModel.shared.connection, let welcome = c.welcome, let endpoint = c.endpoint else {
    45	            failAll(String(localized: "Not connected to the Mac."))
    46	            return
    47	        }
    48	        do {
    49	            guard case .channelToken(let token) = try await c.run(.openBulk) else { return }
    50	            let link = TCPLink(endpoint: endpoint, serviceClass: .background)
    51	            let ch = try SecureChannel(link: link, side: .initiator(role: .bulk, remoteStatic: c.mac.publicKey),
    52	                                       localStatic: AppModel.shared.identity, label: "ferry.phone.bulk")
    53	            channel = ch
    54	            isReady = false
    55	            ch.start(.init(ready: { _ in
    56	                // The hello goes out only once the handshake is done; offers wait for the Mac's ready below.
    57	                ch.send(.hello, json: Hello(role: .bulk, appVersion: DeviceInfo.appVersion, deviceName: DeviceInfo.name,
    58	                                            deviceModel: DeviceInfo.model, sessionID: welcome.sessionID, channelToken: token))
    59	            }))
    60	            // Messages and the close are matched to this exact channel, so an old one never touches a new send.
    61	            ch.attach(frames: { [weak ch] frame in
    62	                guard let ch, frame.type == .bulk, let m = try? BulkMessage(decoding: frame.payload) else { return }
    63	                DispatchQueue.main.async { MainActor.assumeIsolated { AppModel.shared.files.received(m, on: ch) } }
    64	            }, closed: { [weak ch] _ in
    65	                guard let ch else { return }
    66	                DispatchQueue.main.async { MainActor.assumeIsolated { AppModel.shared.files.channelClosed(ch) } }
    67	            })
    68	            let ready = await withCheckedContinuation { (c: CheckedContinuation<Bool, Never>) in
    69	                if isReady || channel !== ch { c.resume(returning: isReady && channel === ch) } else { readyWaiter = c }
    70	                DispatchQueue.main.asyncAfter(deadline: .now() + 6) { [weak self] in
    71	                    MainActor.assumeIsolated {
    72	                        guard let self, let w = self.readyWaiter else { return }
    73	                        self.readyWaiter = nil
    74	                        w.resume(returning: false)
    75	                    }
    76	                }
    77	            }
    78	            guard ready else {
    79	                ch.close()
    80	                if channel === ch { channel = nil }
    81	                failAll(String(localized: "The Mac did not accept the files."))
    82	                return
    83	            }
    84	            while !queue.isEmpty {
    85	                let (id, name, source) = queue.removeFirst()
    86	                guard channel === ch else {
    87	                    update(id) { $0.state = .failed(String(localized: "The connection closed.")) }
    88	                    continue
    89	                }
    90	                await send(id: id, name: name, source: source, over: ch)
    91	            }
    92	            ch.close()
    93	            if channel === ch { channel = nil }
    94	        } catch let f as CommandFailure {
    95	            failAll(f.message)
    96	        } catch {
    97	            failAll(String(localized: "Could not send to the Mac."))
    98	        }
    99	    }
   100	
   101	    private func send(id: UInt32, name: String, source: Source, over ch: SecureChannel) async {
   102	        update(id) { $0.state = .sending }
   103	        var hash = SHA256()
   104	        var offset: UInt64 = 0
   105	        let size = items.first { $0.id == id }?.size ?? 0
   106	        ch.send(Frame(.bulk, BulkMessage.offer(id: id, size: size, name: name).encoded()))
   107	        let reader: (Int) -> Data?
   108	        switch source {
   109	        case .data(let d):
   110	            var pos = 0
   111	            reader = { n in
   112	                guard pos < d.count else { return nil }
   113	                let end = min(pos + n, d.count)
   114	                defer { pos = end }
   115	                return d.subdata(in: pos..<end)
   116	            }
   117	        case .file(let url):
   118	            let scoped = url.startAccessingSecurityScopedResource()
   119	            defer { if scoped { url.stopAccessingSecurityScopedResource() } }
   120	            guard let h = try? FileHandle(forReadingFrom: url) else { update(id) { $0.state = .failed(String(localized: "Could not read the file.")) }; return }
   121	            reader = { n in
   122	                let d = (try? h.read(upToCount: n)) ?? nil
   123	                return d?.isEmpty == false ? d : nil
   124	            }
   125	        }
   126	        while let chunk = reader(BulkMessage.chunkSize) {
   127	            if case .failed = items.first(where: { $0.id == id })?.state { return }
   128	            while offset - (confirmed[id] ?? 0) > 4 * 1_048_576 {
   129	                // A closed channel never answers, so never wait on one.
   130	                guard channel === ch else { update(id) { $0.state = .failed(String(localized: "The connection closed.")) }; return }
   131	                await withCheckedContinuation { waiter = $0 }
   132	            }
   133	            guard channel === ch else { update(id) { $0.state = .failed(String(localized: "The connection closed.")) }; return }
   134	            hash.update(data: chunk)
   135	            ch.send(Frame(.bulk, BulkMessage.chunk(id: id, offset: offset, data: chunk).encoded()))
   136	            offset += UInt64(chunk.count)
   137	            update(id) { $0.sent = offset }
   138	        }
   139	        ch.send(Frame(.bulk, BulkMessage.done(id: id, sha256: Data(hash.finalize())).encoded()))
   140	        let result = await withCheckedContinuation { c in
   141	            if channel === ch { finished[id] = c } else { c.resume(returning: .failed(id: id, message: String(localized: "The connection closed."))) }
   142	        }
   143	        switch result {
   144	        case .saved(_, let n): update(id) { $0.state = .saved(n); $0.sent = $0.size }
   145	        case .failed(_, let msg): update(id) { $0.state = .failed(msg) }
   146	        default: break
   147	        }
   148	    }
   149	
   150	    func received(_ m: BulkMessage, on ch: SecureChannel) {
   151	        guard channel === ch else { return }
   152	        switch m {
   153	        case .ready:
   154	            isReady = true
   155	            readyWaiter?.resume(returning: true)
   156	            readyWaiter = nil
   157	        case let .progress(id, received):
   158	            confirmed[id] = received
   159	            waiter?.resume()
   160	            waiter = nil
   161	        case let .saved(id, _), let .failed(id, _):
   162	            if case .failed(_, let msg) = m { update(id) { $0.state = .failed(msg) } }
   163	            finished.removeValue(forKey: id)?.resume(returning: m)
   164	            waiter?.resume()
   165	            waiter = nil
   166	        default:
   167	            break
   168	        }
   169	    }
   170	
   171	    private func channelClosed(_ ch: SecureChannel) {
   172	        guard channel === ch else { return }
   173	        channel = nil
   174	        readyWaiter?.resume(returning: false)
   175	        readyWaiter = nil
   176	        waiter?.resume()
   177	        waiter = nil
   178	        for (id, c) in finished { c.resume(returning: .failed(id: id, message: "The connection closed.")) }
   179	        finished = [:]
   180	    }
   181	
   182	    private func failAll(_ message: String) {
   183	        for i in items.indices where items[i].state == .waiting || items[i].state == .sending { items[i].state = .failed(message) }
   184	        queue = []
   185	    }
   186	
   187	    private func update(_ id: UInt32, _ change: (inout Item) -> Void) {
   188	        if let i = items.firstIndex(where: { $0.id == id }) { change(&items[i]) }
   189	    }
   190	
   191	    func clearDone() {
   192	        items.removeAll { if case .saved = $0.state { return true }; return false }
   193	    }
   194	}
     1	import AppKit
     2	import Synchronization
     3	import FerryKit
     4	
     5	/// One phone's control channel: hello and welcome, hot input, commands, events, heartbeats (PRD 6.2, 6.3).
     6	final class ControlSession: @unchecked Sendable {
     7	    enum Ending: Sendable { case goodbye(Goodbye), silent }
     8	
     9	    let phone: PairedPhone
    10	    let address: String
    11	    private unowned let core: HostCore
    12	    private let channel: SecureChannel
    13	    private let queue = DispatchQueue(label: "ferry.host.session")
    14	    private var helloReceived = false
    15	    private(set) var oneShot = false
    16	    /// A one-shot gets exactly one command; set before that command is routed, so pipelined ones never run.
    17	    private var oneShotUsed = false
    18	    /// Read by the core's deadline timer: a mutex, never a sync onto this session's queue (that could deadlock).
    19	    private let helloFlag = Mutex(false)
    20	    var hasHello: Bool { helloFlag.withLock { $0 } }
    21	    /// The highest state-changing request ID run so far; the phone's IDs only grow, so anything at or below it
    22	    /// is a duplicate however long ago it ran (PRD CONN-9).
    23	    private var lastStateID: UInt32 = 0
    24	    private var pasteApps: Set<String> = []
    25	    /// Request IDs this session already ran, with their replies (PRD CONN-9).
    26	    private var completed: [UInt32: Result<ReplyValue, CommandFailure>] = [:]
    27	    private var inFlightIDs: Set<UInt32> = []
    28	    /// Modifiers held with each pressed key and button, so a re-press after a stall keeps them.
    29	    private var heldMods: [String: ModifierKeys] = [:]
    30	    private var permissions: Permissions
    31	    private var active = false
    32	    private var isLockedState = false
    33	    private var held = HeldInput()
    34	    private var watch = HeartbeatWatch(now: ProcessInfo.processInfo.systemUptime)
    35	    private var timer: DispatchSourceTimer?
    36	    private var historyID: UUID?
    37	    private var ended = false
    38	    private var timings: [InputTiming] = []
    39	    private var lastActivityReport: TimeInterval = 0
    40	    private let sessionID = PairingWindow.randomToken()
    41	    var sessionToken: Data { sessionID }
    42	    private var screen: ScreenStreamer?
    43	    private var video: SecureChannel?
    44	    private var pendingScreen: ScreenRequest?
    45	    private var bulk: SecureChannel?
    46	    /// Behind a mutex so lock and revoke stop file saving the moment they are called, not when the queue
    47	    /// gets to them.
    48	    private let receiver = Mutex<FileReceiver?>(nil)
    49	
    50	    init(core: HostCore, channel: SecureChannel, phone: PairedPhone, address: String) {
    51	        self.core = core
    52	        self.channel = channel
    53	        self.phone = phone
    54	        self.address = address
    55	        self.permissions = phone.permissions
    56	    }
    57	
    58	    func start() {
    59	        channel.attach(
    60	            frames: { [weak self] frame in
    61	                guard let self else { return }
    62	                self.queue.async { self.handle(frame) }
    63	            },
    64	            closed: { [weak self] _ in
    65	                guard let self else { return }
    66	                self.queue.async { self.closed() }
    67	            }
    68	        )
    69	        let t = DispatchSource.makeTimerSource(queue: queue)
    70	        t.schedule(deadline: .now() + 0.1, repeating: 0.1, leeway: .milliseconds(10))
    71	        t.setEventHandler { [weak self] in self?.tick() }
    72	        timer = t
    73	        t.resume()
    74	    }
    75	
    76	    // MARK: Frames
    77	
    78	    private func handle(_ frame: Frame) {
    79	        guard !ended else { return }
    80	        if !helloReceived {
    81	            guard frame.type == .hello, let hello = try? WireJSON.decode(Hello.self, from: frame.payload), hello.role == .control else {
    82	                end(.goodbye(Goodbye(.protocolError, "Expected hello.")))
    83	                return
    84	            }
    85	            guard hello.protocolVersion == ferryProtocolVersion else {
    86	                end(.goodbye(Goodbye(.versionMismatch, "This Mac runs Ferry protocol \(ferryProtocolVersion). Update the app.")))
    87	                return
    88	            }
    89	            helloReceived = true
    90	            helloFlag.withLock { $0 = true }
    91	            watch.heard(at: now)
    92	            historyID = core.history.begin(phoneID: phone.id, phoneName: phone.name)
    93	            oneShot = hello.oneShot == true
    94	            let result = core.queue.sync { core.register(self, oneShot: oneShot) }
    95	            active = result.active
    96	            isLockedState = core.isLocked
    97	            sendWelcome(controlledBy: result.controlledBy)
    98	            return
    99	        }
   100	        switch frame.type {
   101	        case .input:
   102	            guard let msg = try? InputMessage(decoding: frame.payload) else {
   103	                end(.goodbye(Goodbye(.protocolError, "Bad input frame.")))
   104	                return
   105	            }
   106	            input(msg)
   107	        case .ping:
   108	            guard let ping = try? Ping(decoding: frame.payload) else { return }
   109	            let received = monotonicNanos()
   110	            let pong = Pong(id: ping.id, phoneSent: ping.phoneSent, hostReceived: received, hostSent: monotonicNanos())
   111	            channel.send(Frame(.pong, pong.encoded()))
   112	            watch.heard(at: now)
   113	        case .command:
   114	            guard let env = try? WireJSON.decode(CommandEnvelope.self, from: frame.payload) else {
   115	                end(.goodbye(Goodbye(.protocolError, "Bad command.")))
   116	                return
   117	            }
   118	            command(env)
   119	        case .goodbye:
   120	            end(.silent)
   121	        default:
   122	            end(.goodbye(Goodbye(.protocolError, "Unexpected frame.")))
   123	        }
   124	    }
   125	
   126	    private var now: TimeInterval { ProcessInfo.processInfo.systemUptime }
   127	
   128	    private func sendWelcome(controlledBy: String?) {
   129	        let welcome = Welcome(
   130	            hostID: core.identity.hostID, hostName: core.hostName, hostModel: SystemInfo.model,
   131	            osVersion: SystemInfo.osVersion, sessionID: sessionID, permissions: permissions,
   132	            capabilities: SystemInfo.capabilities(), locked: isLockedState, paused: core.isPaused,
   133	            displays: SystemInfo.displays(), channelTokens: [:], hostTime: monotonicNanos())
   134	        channel.send(.welcome, json: welcome)
   135	        send(event: .typingEpoch(core.currentEpoch))
   136	        send(event: .controlledBy(controlledBy))
   137	        if let (id, name) = core.lastFrontApp.withLock({ $0 }) {
   138	            send(event: .frontApp(bundleID: id, name: name))
   139	        } else if let front = NSWorkspace.shared.frontmostApplication {
   140	            send(event: .frontApp(bundleID: front.bundleIdentifier ?? "", name: front.localizedName ?? ""))
   141	        }
   142	        send(event: .focus(core.lastFocus.withLock { $0 }))
   143	    }
   144	
   145	    // MARK: Input (PRD 6.3, 6.4)
   146	
   147	    /// May this session's input reach the Mac right now?
   148	    private var inputAllowed: Bool {
   149	        !oneShot && active && permissions.contains(.input) && !isLockedState && !core.isPaused && !core.localInput.isPaused()
   150	    }
   151	
   152	    private func input(_ msg: InputMessage) {
   153	        watch.heard(at: now)
   154	        let injector = core.injector
   155	        if case let .heartbeat(keys, buttons) = msg.event {
   156	            guard inputAllowed else { releaseAll(); return }
   157	            let changes = held.reconcile(heldKeys: keys, heldButtons: buttons)
   158	            let mods = heldMods
   159	            if !changes.isEmpty { injector.queue.async { ControlSession.apply(changes, injector, mods: mods) } }
   160	            return
   161	        }
   162	        guard inputAllowed else {
   163	            releaseAll()
   164	            return
   165	        }
   166	        held.note(msg.event)
   167	        switch msg.event {
   168	        case let .key(code, down, mods): heldMods["k\(code)"] = down ? mods : nil
   169	        case let .button(b, down, mods): heldMods["b\(b.rawValue)"] = down ? mods : nil
   170	        default: break
   171	        }
   172	        let epochEnds: Bool
   173	        switch msg.event {
   174	        case .button(_, true, _), .scroll(_, _, .began, _): epochEnds = true
   175	        case let .key(code, true, _): epochEnds = KeyCode.navigation.contains(code)
   176	        default: epochEnds = false
   177	        }
   178	        let epoch = core.currentEpoch
   179	        let seq = msg.seq, touch = msg.touchTime
   180	        let pasteApp = core.lastFrontApp.withLock { $0.map { pasteApps.contains($0.0) } } ?? false
   181	        injector.queue.async { [weak self] in
   182	            switch msg.event {
   183	            case let .move(dx, dy, raw):
   184	                injector.move(dx: Double(dx), dy: Double(dy), raw: raw, modifiers: [])
   185	            case let .moveTo(display, x, y):
   186	                injector.move(toDisplay: display, x: Double(x), y: Double(y))
   187	            case let .button(b, down, mods):
   188	                injector.button(b, down: down, modifiers: Injector.flags(for: mods))
   189	            case let .scroll(dx, dy, phase, momentum):
   190	                injector.scroll(fingerDX: Double(dx), fingerDY: Double(dy), phase: phase, momentum: momentum)
   191	            case let .key(code, down, mods):
   192	                injector.key(code, down: down, modifiers: Injector.flags(for: mods))
   193	            case let .text(e, delete, insert):
   194	                // Deletes only count inside the current epoch (PRD KEY-1).
   195	                injector.type(insert, deleting: e == epoch ? Int(delete) : 0, pasteApp: pasteApp)
   196	            case let .gesture(g):
   197	                injector.gesture(g)
   198	            case .heartbeat:
   199	                break
   200	            }
   201	            let injected = monotonicNanos()
   202	            guard let self else { return }
   203	            self.queue.async { self.recordTiming(seq: seq, touch: touch, injected: injected) }
   204	        }
   205	        if epochEnds { core.bumpEpoch() }
   206	        if now - lastActivityReport > 0.5 {
   207	            lastActivityReport = now
   208	            core.reportActivity(self, screen: screen != nil)
   209	        }
   210	    }
   211	
   212	    static func apply(_ changes: [HeldInput.Change], _ injector: Injector, mods: [String: ModifierKeys] = [:]) {
   213	        for c in changes {
   214	            switch c {
   215	            case .pressKey(let k): injector.key(k, down: true, modifiers: Injector.flags(for: mods["k\(k)"] ?? []))
   216	            case .releaseKey(let k): injector.key(k, down: false, modifiers: [])
   217	            case .pressButton(let b): injector.button(b, down: true, modifiers: Injector.flags(for: mods["b\(b.rawValue)"] ?? []))
   218	            case .releaseButton(let b): injector.button(b, down: false, modifiers: [])
   219	            }
   220	        }
   221	    }
   222	
   223	    private func releaseAll() {
   224	        let changes = held.releaseAll()
   225	        guard !changes.isEmpty else { return }
   226	        let injector = core.injector
   227	        injector.queue.async { ControlSession.apply(changes, injector) }
   228	    }
   229	
   230	    private func recordTiming(seq: UInt32, touch: UInt64, injected: UInt64) {
   231	        timings.append(InputTiming(seq: seq, touchTime: touch, injected: injected))
   232	        if timings.count > 240 { timings.removeFirst(timings.count - 240) }
   233	    }
   234	
   235	    // MARK: Commands
   236	
   237	    private func command(_ env: CommandEnvelope) {
   238	        if oneShot {
   239	            guard !oneShotUsed else { return }
   240	            oneShotUsed = true
   241	            // Whatever happens to the one command, the connection ends; a Shortcut gets its full 70 s.
   242	            queue.asyncAfter(deadline: .now() + 75) { [weak self] in self?.end(.silent) }
   243	        }
   244	        // Duplicates of a state-changing request never run twice.
   245	        if env.command.changesState {
   246	            if let done = completed[env.id] { channel.send(.reply, json: Reply(id: env.id, result: done)); return }
   247	            if inFlightIDs.contains(env.id) { return }
   248	            if env.id <= lastStateID {
   249	                channel.send(.reply, json: Reply(id: env.id, result: .failure(CommandFailure(.failed, "Already handled."))))
   250	                return
   251	            }
   252	            lastStateID = env.id
   253	        }
   254	        if oneShot, !env.command.allowedForOneShot {
   255	            reply(env.id, .failure(CommandFailure(.notPermitted, "Siri and the Action button cannot do that. Open Ferry.")))
   256	            queue.asyncAfter(deadline: .now() + 0.5) { [weak self] in self?.end(.silent) }
   257	            return
   258	        }
   259	        if case .setPasteApps(let ids) = env.command {
   260	            pasteApps = Set(ids.prefix(200))
   261	            reply(env.id, .success(.done))
   262	            return
   263	        }
   264	        if isLockedState, !env.command.allowedWhileLocked {
   265	            reply(env.id, .failure(CommandFailure(.locked, "The Mac is locked. Unlock it at the Mac to do this.")))
   266	            return
   267	        }
   268	        if case .takeOver = env.command {
   269	            core.takeOver(self)
   270	            reply(env.id, .success(.done))
   271	            return
   272	        }
   273	        let perm = env.command.requiredPermission
   274	        if !perm.isEmpty, !permissions.isSuperset(of: perm) {
   275	            reply(env.id, .failure(CommandFailure(.notPermitted, "This phone is not allowed to do that. Change it in Ferry Host's settings.")))
   276	            return
   277	        }
   278	        if env.command.changesState, !active {
   279	            reply(env.id, .failure(CommandFailure(.busy, "Another phone is in control.")))
   280	            return
   281	        }
   282	        if let id = historyID, !perm.isEmpty { core.history.used(perm, in: id) }
   283	        if env.command.changesState { inFlightIDs.insert(env.id) }
   284	        switch env.command {
   285	        case .startScreen(let r):
   286	            guard SystemInfo.capabilities().canCaptureScreen else {
   287	                reply(env.id, .failure(CommandFailure(.permissionMissing, "Turn on Screen Recording for Ferry Host in System Settings, then try again.")))
   288	                return
   289	            }
   290	            stopScreen()
   291	            pendingScreen = r
   292	            guard let token = core.issueToken(for: self, role: .video, controlHash: channel.info?.handshakeHash ?? Data()) else {
   293	                reply(env.id, .failure(CommandFailure(.busy, "Try again in a moment.")))
   294	                return
   295	            }
   296	            reply(env.id, .success(.screenStarted(channelToken: token)))
   297	        case .updateScreen(let r):
   298	            pendingScreen = r
   299	            if let s = screen { Task { await s.update(r) } }
   300	            reply(env.id, .success(.done))
   301	        case .stopScreen:
   302	            stopScreen()
   303	            reply(env.id, .success(.done))
   304	        case .requestKeyframe:
   305	            screen?.requestKeyframe()
   306	            reply(env.id, .success(.done))
   307	        case .openBulk:
   308	            guard let token = core.issueToken(for: self, role: .bulk, controlHash: channel.info?.handshakeHash ?? Data()) else {
   309	                reply(env.id, .failure(CommandFailure(.busy, "Try again in a moment.")))
   310	                return
   311	            }
   312	            reply(env.id, .success(.channelToken(token)))
   313	        default:
   314	            let closeAfter = oneShot
   315	            core.commands.run(env, for: self) { [weak self] result in
   316	                guard let self else { return }
   317	                self.reply(env.id, result)
   318	                // A one-shot gets one command, then the connection ends (PRD INT-1).
   319	                if closeAfter { self.queue.asyncAfter(deadline: .now() + 0.5) { self.end(.silent) } }
   320	            }
   321	        }
   322	    }
   323	
   324	    private func reply(_ id: UInt32, _ result: Result<ReplyValue, CommandFailure>) {
   325	        queue.async { [self] in
   326	            if inFlightIDs.remove(id) != nil {
   327	                completed[id] = result
   328	                if completed.count > 256, let oldest = completed.keys.min() { completed[oldest] = nil }
   329	            }
   330	            // A reply over the frame limit would make the phone drop the channel; say so instead.
   331	            let encoded = (try? WireJSON.encode(Reply(id: id, result: result))) ?? Data()
   332	            if encoded.count > FrameType.reply.maxPayload {
   333	                channel.send(.reply, json: Reply(id: id, result: .failure(CommandFailure(.failed, "That is too large to send to the phone."))))
   334	            } else {
   335	                channel.send(Frame(.reply, encoded))
   336	            }
   337	        }
   338	    }
   339	
   340	    // MARK: Events and state
   341	
   342	    func send(event: HostEvent) {
   343	        queue.async { [self] in
   344	            guard helloReceived, !ended else { return }
   345	            channel.send(.event, json: event)
   346	        }
   347	    }
   348	
   349	    func setActive(_ value: Bool, controlledBy: String?) {
   350	        queue.async { [self] in
   351	            active = value
   352	            if !value { releaseAll() }
   353	            channel.send(.event, json: HostEvent.controlledBy(controlledBy))
   354	        }
   355	    }
   356	
   357	    /// The video channel arrived with a valid token: start capturing (PRD SCR-1).
   358	    func attachVideo(_ ch: SecureChannel) {
   359	        queue.async { [self] in
   360	            guard !ended, !isLockedState, let request = pendingScreen, permissions.contains(.screen) else { ch.close(); return }
   361	            video?.close()
   362	            video = ch
   363	            let streamer = ScreenStreamer(request: request, send: { frame in
   364	                ch.send(Frame(.videoFrame, frame.encoded()))
   365	            }, onError: { [weak self] message in
   366	                self?.send(event: .screenError(message))
   367	            }, onEnded: { [weak self] in
   368	                guard let self else { return }
   369	                // Stops capture and closes the video channel, unless a newer screen already replaced this one.
   370	                self.queue.async { if self.video === ch { self.stopScreen() } }
   371	            })
   372	            screen = streamer
   373	            ch.attach(frames: { [weak streamer] frame in
   374	                if frame.type == .videoAck, let ack = try? VideoAck(decoding: frame.payload) { streamer?.ack(ack.number) }
   375	            }, closed: { [weak self] _ in
   376	                guard let self else { return }
   377	                self.queue.async { if self.video === ch { self.stopScreen() } }
   378	            })
   379	            core.reportActivity(self, screen: true)
   380	            Task { await streamer.start() }
   381	        }
   382	    }
   383	
   384	    /// The bulk channel arrived with a valid token: receive files into Downloads (PRD FILE-1).
   385	    func attachBulk(_ ch: SecureChannel) {
   386	        queue.async { [self] in
   387	            guard !ended, !isLockedState, permissions.contains(.files) else { ch.close(); return }
   388	            closeBulk()
   389	            bulk = ch
   390	            let receiver = FileReceiver(phoneName: phone.name) { [weak ch] message in ch?.send(Frame(.bulk, message.encoded())) }
   391	            self.receiver.withLock { $0 = receiver }
   392	            ch.attach(frames: { [weak ch] frame in
   393	                guard frame.type == .bulk, let m = try? BulkMessage(decoding: frame.payload) else { return }
   394	                if !receiver.handle(m) { ch?.close() }
   395	            }, closed: { _ in receiver.abandon() })
   396	            // Offers start only after this, so nothing the phone sends can arrive before the receiver exists.
   397	            ch.send(Frame(.bulk, BulkMessage.ready.encoded()))
   398	        }
   399	    }
   400	
   401	    /// Stops file transfer at once: nothing queued is saved after this (lock, revoke, Files turned off).
   402	    private func closeBulk() {
   403	        receiver.withLock { $0?.abandon(); $0 = nil }
   404	        bulk?.close()
   405	        bulk = nil
   406	    }
   407	
   408	    private func stopScreen() {
   409	        screen?.stop()
   410	        screen = nil
   411	        video?.close()
   412	        video = nil
   413	        core.dropTokens(for: self)
   414	    }
   415	
   416	    func locked() {
   417	        receiver.withLock { $0?.abandon() }
   418	        queue.async { [self] in
   419	            isLockedState = true
   420	            stopScreen()
   421	            closeBulk()
   422	            releaseAll()
   423	            channel.send(.event, json: HostEvent.locked(true))
   424	        }
   425	    }
   426	
   427	    func updatePermissions(_ p: Permissions) {
   428	        queue.async { [self] in
   429	            permissions = p
   430	            if !p.contains(.input) { releaseAll() }
   431	            if !p.contains(.screen) { stopScreen() }
   432	            if !p.contains(.files) { closeBulk() }
   433	            if !p.contains(.sleep) { core.commands.keepAwake.set(false, reason: "phone:\(phone.id)") }
   434	            channel.send(.event, json: HostEvent.permissions(p))
   435	        }
   436	    }
   437	
   438	    private func tick() {
   439	        guard helloReceived, !ended else { return }
   440	        if watch.isSilent(at: now) { releaseAll() }
   441	        if !timings.isEmpty, Int(now * 10) % 10 == 0 {
   442	            channel.send(.event, json: HostEvent.inputTimings(timings))
   443	            timings = []
   444	        }
   445	    }
   446	
   447	    func end(_ how: Ending) {
   448	        receiver.withLock { $0?.abandon() }
   449	        queue.async { [self] in
   450	            guard !ended else { return }
   451	            if case .goodbye(let g) = how { channel.send(Frame(.goodbye, (try? WireJSON.encode(g)) ?? Data()), thenClose: true) }
   452	            else { channel.close() }
   453	            closed()
   454	        }
   455	    }
   456	
   457	    private func closed() {
   458	        guard !ended else { return }
   459	        ended = true
   460	        timer?.cancel()
   461	        stopScreen()
   462	        closeBulk()
   463	        if !oneShot { core.commands.keepAwake.set(false, reason: "phone:\(phone.id)") }
   464	        releaseAll()
   465	        if let id = historyID { core.history.end(id) }
   466	        core.unregister(self)
   467	    }
   468	}

exec
/bin/zsh -lc 'git diff -- FerryHost/Files/FileReceiver.swift Ferry/Connection/FileSender.swift FerryHost/Session/ControlSession.swift FerryHost/Session/CommandRouter.swift FerryHost/Screen/ScreenStreamer.swift Ferry/Connection/ScreenSession.swift' in /Users/hatim/Desktop/ferry
exec
/bin/zsh -lc 'find .. -name AGENTS.md -print' in /Users/hatim/Desktop/ferry
exec
/bin/zsh -lc 'git status --short && git diff -- Ferry/Modes/Layouts/PlayEngine.swift Ferry/Modes/Layouts/PlaySurface.swift Ferry/Modes/Layouts/LayoutLibrary.swift FerryKit/Sources/FerryKit/Layout/Layout.swift FerryKit/Sources/FerryKit/Layout/ControlAction.swift' in /Users/hatim/Desktop/ferry
 exited 128 in 2691ms:
git: warning: confstr() failed with code 5: couldn't get path of DARWIN_USER_TEMP_DIR; using /tmp instead
git: error: couldn't create cache file '/tmp/xcrun_db-NuDq64EM' (errno=Operation not permitted)
2026-10-11 00:00:31.164 xcodebuild[45583:682426]  DVTFilePathFSEvents: Failed to start fs event stream.
2026-10-11 00:00:31.377 xcodebuild[45583:682425] [MT] DVTDeveloperPaths: Failed to get length of DARWIN_USER_CACHE_DIR from confstr(3), error = Error Domain=NSPOSIXErrorDomain Code=5 "Input/output error". Using NSCachesDirectory instead.
git: warning: confstr() failed with code 5: couldn't get path of DARWIN_USER_TEMP_DIR; using /tmp instead
git: error: couldn't create cache file '/tmp/xcrun_db-HhgqJGXf' (errno=Operation not permitted)
2026-10-11 00:00:31.897 xcodebuild[45592:682489]  DVTFilePathFSEvents: Failed to start fs event stream.
2026-10-11 00:00:32.247 xcodebuild[45592:682486] [MT] DVTDeveloperPaths: Failed to get length of DARWIN_USER_CACHE_DIR from confstr(3), error = Error Domain=NSPOSIXErrorDomain Code=5 "Input/output error". Using NSCachesDirectory instead.
fatal: not a git repository (or any of the parent directories): .git

 exited 129 in 2713ms:
git: warning: confstr() failed with code 5: couldn't get path of DARWIN_USER_TEMP_DIR; using /tmp instead
git: error: couldn't create cache file '/tmp/xcrun_db-oHQ06YDy' (errno=Operation not permitted)
2026-10-11 00:00:31.164 xcodebuild[45582:682427]  DVTFilePathFSEvents: Failed to start fs event stream.
2026-10-11 00:00:31.378 xcodebuild[45582:682424] [MT] DVTDeveloperPaths: Failed to get length of DARWIN_USER_CACHE_DIR from confstr(3), error = Error Domain=NSPOSIXErrorDomain Code=5 "Input/output error". Using NSCachesDirectory instead.
git: warning: confstr() failed with code 5: couldn't get path of DARWIN_USER_TEMP_DIR; using /tmp instead
git: error: couldn't create cache file '/tmp/xcrun_db-JqvHqmL7' (errno=Operation not permitted)
2026-10-11 00:00:31.883 xcodebuild[45591:682487]  DVTFilePathFSEvents: Failed to start fs event stream.
2026-10-11 00:00:32.266 xcodebuild[45591:682484] [MT] DVTDeveloperPaths: Failed to get length of DARWIN_USER_CACHE_DIR from confstr(3), error = Error Domain=NSPOSIXErrorDomain Code=5 "Input/output error". Using NSCachesDirectory instead.
warning: Not a git repository. Use --no-index to compare two paths outside a working tree
usage: git diff --no-index [<options>] <path> <path>

Diff output format options
    -p, --patch           generate patch
    -s, --no-patch        suppress diff output
    -u                    generate patch
    -U, --unified[=<n>]   generate diffs with <n> lines context
    -W, --[no-]function-context
                          generate diffs with <n> lines context
    --raw                 generate the diff in raw format
    --patch-with-raw      synonym for '-p --raw'
    --patch-with-stat     synonym for '-p --stat'
    --numstat             machine friendly --stat
    --shortstat           output only the last line of --stat
    -X, --dirstat[=<param1>,<param2>...]
                          output the distribution of relative amount of changes for each sub-directory
    --cumulative          synonym for --dirstat=cumulative
    --dirstat-by-file[=<param1>,<param2>...]
                          synonym for --dirstat=files,<param1>,<param2>...
    --check               warn if changes introduce conflict markers or whitespace errors
    --summary             condensed summary such as creations, renames and mode changes
    --name-only           show only names of changed files
    --name-status         show only names and status of changed files
    --stat[=<width>[,<name-width>[,<count>]]]
                          generate diffstat
    --stat-width <width>  generate diffstat with a given width
    --stat-name-width <width>
                          generate diffstat with a given name width
    --stat-graph-width <width>
                          generate diffstat with a given graph width
    --stat-count <count>  generate diffstat with limited lines
    --[no-]compact-summary
                          generate compact summary in diffstat
    --binary              output a binary diff that can be applied
    --[no-]full-index     show full pre- and post-image object names on the "index" lines
    --[no-]color[=<when>] show colored diff
    --ws-error-highlight <kind>
                          highlight whitespace errors in the 'context', 'old' or 'new' lines in the diff
    -z                    do not munge pathnames and use NULs as output field terminators in --raw or --numstat
    --[no-]abbrev[=<n>]   use <n> digits to display object names
    --src-prefix <prefix> show the given source prefix instead of "a/"
    --dst-prefix <prefix> show the given destination prefix instead of "b/"
    --line-prefix <prefix>
                          prepend an additional prefix to every line of output
    --no-prefix           do not show any source or destination prefix
    --default-prefix      use default prefixes a/ and b/
    --inter-hunk-context <n>
                          show context between diff hunks up to the specified number of lines
    --output-indicator-new <char>
                          specify the character to indicate a new line instead of '+'
    --output-indicator-old <char>
                          specify the character to indicate an old line instead of '-'
    --output-indicator-context <char>
                          specify the character to indicate a context instead of ' '

Diff rename options
    -B, --break-rewrites[=<n>[/<m>]]
                          break complete rewrite changes into pairs of delete and create
    -M, --find-renames[=<n>]
                          detect renames
    -D, --irreversible-delete
                          omit the preimage for deletes
    -C, --find-copies[=<n>]
                          detect copies
    --[no-]find-copies-harder
                          use unmodified files as source to find copies
    --no-renames          disable rename detection
    --[no-]rename-empty   use empty blobs as rename source
    --[no-]follow         continue listing the history of a file beyond renames
    -l <n>                prevent rename/copy detection if the number of rename/copy targets exceeds given limit

Diff algorithm options
    --minimal             produce the smallest possible diff
    -w, --ignore-all-space
                          ignore whitespace when comparing lines
    -b, --ignore-space-change
                          ignore changes in amount of whitespace
    --ignore-space-at-eol ignore changes in whitespace at EOL
    --ignore-cr-at-eol    ignore carrier-return at the end of line
    --ignore-blank-lines  ignore changes whose lines are all blank
    -I, --[no-]ignore-matching-lines <regex>
                          ignore changes whose all lines match <regex>
    --[no-]indent-heuristic
                          heuristic to shift diff hunk boundaries for easy reading
    --patience            generate diff using the "patience diff" algorithm
    --histogram           generate diff using the "histogram diff" algorithm
    --diff-algorithm <algorithm>
                          choose a diff algorithm
    --anchored <text>     generate diff using the "anchored diff" algorithm
    --word-diff[=<mode>]  show word diff, using <mode> to delimit changed words
    --word-diff-regex <regex>
                          use <regex> to decide what a word is
    --color-words[=<regex>]
                          equivalent to --word-diff=color --word-diff-regex=<regex>
    --[no-]color-moved[=<mode>]
                          moved lines of code are colored differently
    --[no-]color-moved-ws <mode>
                          how white spaces are ignored in --color-moved

Other diff options
    --[no-]relative[=<prefix>]
                          when run from subdir, exclude changes outside and show relative paths
    -a, --[no-]text       treat all files as text
    -R                    swap two inputs, reverse the diff
    --[no-]exit-code      exit with 1 if there were differences, 0 otherwise
    --[no-]quiet          disable all output of the program
    --[no-]ext-diff       allow an external diff helper to be executed
    --[no-]textconv       run external text conversion filters when comparing binary files
    --ignore-submodules[=<when>]
                          ignore changes to submodules in the diff generation
    --submodule[=<format>]
                          specify how differences in submodules are shown
    --ita-invisible-in-index
                          hide 'git add -N' entries from the index
    --ita-visible-in-index
                          treat 'git add -N' entries as real in the index
    -S <string>           look for differences that change the number of occurrences of the specified string
    -G <regex>            look for differences that change the number of occurrences of the specified regex
    --pickaxe-all         show all changes in the changeset with -S or -G
    --pickaxe-regex       treat <string> in -S as extended POSIX regular expression
    -O <file>             control the order in which files appear in the output
    --rotate-to <path>    show the change in the specified path first
    --skip-to <path>      skip the output to the specified path
    --find-object <object-id>
                          look for differences that change the number of occurrences of the specified object
    --diff-filter [(A|C|D|M|R|T|U|X|B)...[*]]
                          select files by diff type
    --output <file>       output to a specific file


hook: PreToolUse
hook: PreToolUse
hook: PreToolUse
hook: PreToolUse
hook: PreToolUse
hook: PreToolUse
hook: PreToolUse Completed
hook: PreToolUse Completed
hook: PreToolUse Completed
hook: PreToolUse Completed
hook: PreToolUse Completed
hook: PreToolUse Completed
exec
/bin/zsh -lc "nl -ba Ferry/Modes/Layouts/PlayEngine.swift | sed -n '150,230p;300,470p'" in /Users/hatim/Desktop/ferry
exec
/bin/zsh -lc "nl -ba FerryHost/Files/FileReceiver.swift | sed -n '1,240p'" in /Users/hatim/Desktop/ferry
exec
/bin/zsh -lc "nl -ba Ferry/Connection/FileSender.swift | sed -n '1,240p'" in /Users/hatim/Desktop/ferry
 succeeded in 0ms:
     1	import CryptoKit
     2	import Foundation
     3	import Synchronization
     4	import FerryKit
     5	
     6	/// Writes files from the phone into ~/Downloads (PRD FILE-1): names sanitised, never overwriting, marked as
     7	/// downloaded from elsewhere, size-capped, and checked against the phone's SHA-256 before they appear.
     8	final class FileReceiver: @unchecked Sendable {
     9	    /// The size cap from Ferry Host's settings (default 2 GB, PRD FILE-1).
    10	    static var maxSize: UInt64 {
    11	        let v = UserDefaults.standard.integer(forKey: "maxFileSizeMB")
    12	        return UInt64(v > 0 ? v : 2048) * 1_048_576
    13	    }
    14	    static let maxConcurrent = 4
    15	    static let maxQueuedBytes = 16 * 1_048_576
    16	    static let maxQueuedMessages = 2048
    17	    /// What a message without file bytes counts for in the queue.
    18	    static let messageOverhead = 512
    19	
    20	    private struct Incoming {
    21	        var name: String
    22	        var size: UInt64
    23	        var received: UInt64 = 0
    24	        var handle: FileHandle
    25	        var temp: URL
    26	        var hash = SHA256()
    27	    }
    28	
    29	    private let queue = DispatchQueue(label: "ferry.host.files")
    30	    private var files: [UInt32: Incoming] = [:]
    31	    /// Messages and bytes handed in but not yet handled; a phone that ignores progress messages, or floods
    32	    /// offers and cancels, hits this and is cut off.
    33	    private let queued = Mutex((bytes: 0, messages: 0))
    34	    /// Set the moment the channel is abandoned (lock, revoke, close), before queued work runs. A file is moved
    35	    /// into Downloads only under this lock while it is still false, so nothing appears after a lock.
    36	    private let abandoned = Mutex(false)
    37	    private let phoneName: String
    38	    private let reply: @Sendable (BulkMessage) -> Void
    39	
    40	    init(phoneName: String, reply: @escaping @Sendable (BulkMessage) -> Void) {
    41	        self.phoneName = phoneName
    42	        self.reply = reply
    43	    }
    44	
    45	    private var downloads: URL { FileManager.default.urls(for: .downloadsDirectory, in: .userDomainMask)[0] }
    46	
    47	    /// Takes one message; returns false when the phone broke the rules and the channel should close.
    48	    func handle(_ m: BulkMessage) -> Bool {
    49	        guard !abandoned.withLock({ $0 }) else { return false }
    50	        var bytes = FileReceiver.messageOverhead
    51	        switch m {
    52	        case let .chunk(_, _, data): bytes += data.count
    53	        case let .offer(_, _, name): bytes += name.utf8.count
    54	        default: break
    55	        }
    56	        let ok = queued.withLock { q -> Bool in
    57	            guard q.bytes + bytes <= FileReceiver.maxQueuedBytes, q.messages < FileReceiver.maxQueuedMessages else { return false }
    58	            q.bytes += bytes
    59	            q.messages += 1
    60	            return true
    61	        }
    62	        guard ok else { return false }
    63	        let counted = bytes
    64	        queue.async { [self] in
    65	            defer { queued.withLock { $0.bytes -= counted; $0.messages -= 1 } }
    66	            guard !abandoned.withLock({ $0 }) else { return }
    67	            switch m {
    68	            case let .offer(id, size, name):
    69	                guard files[id] == nil else { reply(.failed(id: id, message: "That file is already on its way.")); return }
    70	                guard files.count < FileReceiver.maxConcurrent else { reply(.failed(id: id, message: "Too many files at once. Send fewer.")); return }
    71	                guard size <= FileReceiver.maxSize else {
    72	                    reply(.failed(id: id, message: "Files over \(FileReceiver.maxSize / 1_048_576) MB do not go across. Change the limit in Ferry Host's settings."))
    73	                    return
    74	                }
    75	                let values = try? downloads.resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey])
    76	                if let free = values?.volumeAvailableCapacityForImportantUsage, UInt64(free) < size + 100_000_000 {
    77	                    reply(.failed(id: id, message: "The Mac does not have room for this file."))
    78	                    return
    79	                }
    80	                let temp = downloads.appendingPathComponent(".ferry-\(UUID().uuidString).partial")
    81	                guard FileManager.default.createFile(atPath: temp.path, contents: nil),
    82	                      let h = try? FileHandle(forWritingTo: temp) else {
    83	                    reply(.failed(id: id, message: "Could not write to Downloads."))
    84	                    return
    85	                }
    86	                files[id] = Incoming(name: BulkMessage.safeName(name), size: size, handle: h, temp: temp)
    87	            case let .chunk(id, offset, data):
    88	                guard var f = files[id], offset == f.received, f.received + UInt64(data.count) <= f.size else {
    89	                    fail(id, "The file arrived out of order.")
    90	                    return
    91	                }
    92	                f.handle.write(data)
    93	                f.hash.update(data: data)
    94	                let before = f.received
    95	                f.received += UInt64(data.count)
    96	                files[id] = f
    97	                if f.received / 1_048_576 != before / 1_048_576 { reply(.progress(id: id, received: f.received)) }
    98	            case let .done(id, sha):
    99	                guard let f = files.removeValue(forKey: id) else { return }
   100	                try? f.handle.close()
   101	                let digest = Data(f.hash.finalize())
   102	                guard f.received == f.size, digest == sha else {
   103	                    try? FileManager.default.removeItem(at: f.temp)
   104	                    reply(.failed(id: id, message: "The file was damaged on the way. Send it again."))
   105	                    return
   106	                }
   107	                let final = uniqueURL(for: f.name)
   108	                do {
   109	                    // Mark it before it appears under its real name; an unmarked file never shows up.
   110	                    guard FileReceiver.quarantine(f.temp, from: phoneName) else {
   111	                        try? FileManager.default.removeItem(at: f.temp)
   112	                        reply(.failed(id: id, message: "Could not mark the file as downloaded. It was not saved."))
   113	                        return
   114	                    }
   115	                    let moved = try abandoned.withLock { gone -> Bool in
   116	                        guard !gone else { return false }
   117	                        try FileManager.default.moveItem(at: f.temp, to: final)
   118	                        return true
   119	                    }
   120	                    guard moved else {
   121	                        try? FileManager.default.removeItem(at: f.temp)
   122	                        return
   123	                    }
   124	                    reply(.saved(id: id, name: final.lastPathComponent))
   125	                    HostLog.write("file saved \(final.lastPathComponent) (\(f.size) bytes)")
   126	                } catch {
   127	                    try? FileManager.default.removeItem(at: f.temp)
   128	                    reply(.failed(id: id, message: "Could not save the file."))
   129	                }
   130	            case let .cancel(id):
   131	                fail(id, nil)
   132	            case .saved, .failed, .progress, .ready:
   133	                break
   134	            }
   135	        }
   136	        return true
   137	    }
   138	
   139	    /// Stops at once: no queued chunk or done is handled after this, and partial files are removed.
   140	    func abandon() {
   141	        abandoned.withLock { $0 = true }
   142	        queue.async { [self] in
   143	            for (id, _) in files { fail(id, nil) }
   144	        }
   145	    }
   146	
   147	    private func fail(_ id: UInt32, _ message: String?) {
   148	        if let f = files.removeValue(forKey: id) {
   149	            try? f.handle.close()
   150	            try? FileManager.default.removeItem(at: f.temp)
   151	        }
   152	        if let message { reply(.failed(id: id, message: message)) }
   153	    }
   154	
   155	    /// "photo.jpg", then "photo 2.jpg", and so on; never replaces an existing file.
   156	    private func uniqueURL(for name: String) -> URL {
   157	        let base = (name as NSString).deletingPathExtension, ext = (name as NSString).pathExtension
   158	        var candidate = downloads.appendingPathComponent(name)
   159	        var n = 2
   160	        while FileManager.default.fileExists(atPath: candidate.path) {
   161	            candidate = downloads.appendingPathComponent(ext.isEmpty ? "\(base) \(n)" : "\(base) \(n).\(ext)")
   162	            n += 1
   163	        }
   164	        return candidate
   165	    }
   166	
   167	    /// Marks the file as downloaded from another device, as Safari and AirDrop do.
   168	    @discardableResult
   169	    static func quarantine(_ url: URL, from phone: String) -> Bool {
   170	        let value = String(format: "0081;%08x;Ferry;", Int(Date().timeIntervalSince1970))
   171	        let marked = value.withCString { setxattr(url.path, "com.apple.quarantine", $0, strlen($0), 0, 0) } == 0
   172	        if let plist = try? PropertyListSerialization.data(fromPropertyList: ["Ferry", phone], format: .binary, options: 0) {
   173	            _ = plist.withUnsafeBytes { setxattr(url.path, "com.apple.metadata:kMDItemWhereFroms", $0.baseAddress, plist.count, 0, 0) }
   174	        }
   175	        return marked
   176	    }
   177	}

 succeeded in 0ms:
   150	        buttonCounts = [:]
   151	        tiltReference = nil
   152	    }
   153	
   154	    func isTouched(_ id: UUID) -> Bool { runtimes[id]?.touching ?? false }
   155	
   156	    // MARK: Keys, counted per code
   157	
   158	    /// Adds a hold on a key; only the first hold sends the key down. Returns the hold's token.
   159	    private func press(_ code: UInt16, _ mods: ModifierKeys) -> Int {
   160	        nextToken += 1
   161	        var holds = keyHolds[code] ?? []
   162	        holds.append((nextToken, mods))
   163	        if holds.count == 1 { connection?.send(.key(code: code, down: true, modifiers: mods)) }
   164	        keyHolds[code] = holds
   165	        return nextToken
   166	    }
   167	
   168	    /// Removes one hold. The last one sends the key up; if the oldest goes and the next holds other
   169	    /// modifiers, the key goes up and comes down again under them.
   170	    private func release(_ code: UInt16, _ token: Int) {
   171	        guard var holds = keyHolds[code], let i = holds.firstIndex(where: { $0.token == token }) else { return }
   172	        let down = holds[0].modifiers
   173	        holds.remove(at: i)
   174	        guard let next = holds.first else {
   175	            keyHolds[code] = nil
   176	            connection?.send(.key(code: code, down: false, modifiers: down))
   177	            return
   178	        }
   179	        keyHolds[code] = holds
   180	        if next.modifiers != down {
   181	            connection?.send(.key(code: code, down: false, modifiers: down))
   182	            connection?.send(.key(code: code, down: true, modifiers: next.modifiers))
   183	        }
   184	    }
   185	
   186	    /// One press. On a key another control holds, the held key lets go for the press and comes back down,
   187	    /// so the Mac keeps repeating it with its holder's modifiers.
   188	    private func tapKey(_ code: UInt16, _ mods: ModifierKeys) {
   189	        guard let held = keyHolds[code]?.first?.modifiers else {
   190	            connection?.tap(code, modifiers: mods)
   191	            return
   192	        }
   193	        if held == mods {
   194	            connection?.send(.key(code: code, down: true, modifiers: mods))
   195	        } else {
   196	            connection?.send(.key(code: code, down: false, modifiers: held))
   197	            connection?.tap(code, modifiers: mods)
   198	            connection?.send(.key(code: code, down: true, modifiers: held))
   199	        }
   200	    }
   201	
   202	    private func hold(_ rt: Runtime, _ code: UInt16, _ mods: ModifierKeys) {
   203	        rt.held.append((code, press(code, mods)))
   204	    }
   205	
   206	    private func letGo(_ rt: Runtime) {
   207	        for k in rt.held.reversed() { release(k.code, k.token) }
   208	        rt.held = []
   209	    }
   210	
   211	    // MARK: Mouse buttons, counted per button
   212	
   213	    private func pressButton(_ b: MouseButton) {
   214	        let n = buttonCounts[b, default: 0]
   215	        if n == 0 { connection?.send(.button(b, down: true, modifiers: [])) }
   216	        buttonCounts[b] = n + 1
   217	    }
   218	
   219	    private func releaseButton(_ b: MouseButton) {
   220	        guard let n = buttonCounts[b] else { return }
   221	        if n <= 1 {
   222	            buttonCounts[b] = nil
   223	            connection?.send(.button(b, down: false, modifiers: []))
   224	        } else {
   225	            buttonCounts[b] = n - 1
   226	        }
   227	    }
   228	
   229	    // MARK: Touches
   230	
   300	            l.pressed = false
   301	        case .joystick(let s):
   302	            withAnimation(.spring(duration: 0.18)) { stick(id, s, vector: .zero) }
   303	        case .tiltStick:
   304	            l.pressed = false
   305	        case .touchRegion(let t):
   306	            flush(id, rt)
   307	            l.point = nil
   308	            if t.tapClicks, isTap { click(.left, count: 1) }
   309	        case .clickRegion(let cr):
   310	            l.pressed = false
   311	            clickEnded(cr, rt: rt, cancelled: cancelled)
   312	        case .scrollRegion:
   313	            flush(id, rt)
   314	            if rt.scrolling { connection?.send(.scroll(dx: 0, dy: 0, phase: cancelled ? .cancelled : .ended, momentum: .none)) }
   315	            rt.scrolling = false
   316	            l.point = nil
   317	        case .slider(let s):
   318	            l.pressed = false
   319	            sliderEnded(s, id: id, rt: rt)
   320	        }
   321	        rt.touching = false
   322	    }
   323	
   324	    // MARK: Buttons (LAY-4, LAY-14, LAY-15)
   325	
   326	    private func pressButton(_ b: ButtonConfig, id: UUID, rt: Runtime) {
   327	        switch b.action {
   328	        case .key(let k):
   329	            if b.repeatWhileHeld || KeyCode.modifiers[k.code] != nil {
   330	                hold(rt, k.code, k.modifiers)
   331	            } else {
   332	                tapKey(k.code, k.modifiers)
   333	            }
   334	        case .combo(let codes):
   335	            // Held together while touched; with repeat off, pressed together once and released in reverse.
   336	            for code in codes { hold(rt, code, []) }
   337	            if !b.repeatWhileHeld { letGo(rt) }
   338	        case .sequence(let steps):
   339	            runSequence(steps, rt: rt)
   340	        case .ferry(let f):
   341	            fire(f)
   342	            if b.repeatWhileHeld, f.repeats {
   343	                rt.timer = Timer.scheduledTimer(withTimeInterval: 0.4, repeats: false) { [weak self] _ in
   344	                    MainActor.assumeIsolated { self?.startRepeating(f, id: id) }
   345	                }
   346	            }
   347	        }
   348	    }
   349	
   350	    private func startRepeating(_ f: FerryAction, id: UUID) {
   351	        guard let rt = runtimes[id], rt.touching else { return }
   352	        fire(f)
   353	        // Lifting the finger invalidates this timer (ended, releaseAll).
   354	        rt.timer = Timer.scheduledTimer(withTimeInterval: 0.12, repeats: true) { [weak self] _ in
   355	            MainActor.assumeIsolated {
   356	                guard let self, let rt = self.runtimes[id], rt.touching else { return }
   357	                self.fire(f)
   358	            }
   359	        }
   360	    }
   361	
   362	    private func runSequence(_ steps: [SequenceStep], rt: Runtime) {
   363	        rt.task?.cancel()
   364	        rt.task = Task { [weak self] in
   365	            for step in steps {
   366	                if step.delayMs > 0 { try? await Task.sleep(for: .milliseconds(step.delayMs)) }
   367	                guard !Task.isCancelled, let self else { return }
   368	                self.tapKey(step.key.code, step.key.modifiers)
   369	            }
   370	        }
   371	    }
   372	
   373	    private func fire(_ f: FerryAction) {
   374	        guard let c = connection else { return }
   375	        if let e = f.inputEvent {
   376	            c.send(e)
   377	        } else if let cmd = f.command(muted: (c.volume ?? fetchedVolume)?.muted) {
   378	            c.perform(cmd)
   379	        }
   380	    }
   381	
   382	    // MARK: Sticks (LAY-5, LAY-6, LAY-16)
   383	
   384	    /// Deflection of a touch from the stick's centre; full travel puts the knob against the ring.
   385	    private func stickVector(_ p: CGPoint, _ rect: CGRect) -> StickVector {
   386	        let d = min(rect.width, rect.height)
   387	        let travel = max((d - d * 0.39) / 2, 1)
   388	        return StickVector(x: (p.x - rect.midX) / travel, y: -(p.y - rect.midY) / travel).limited
   389	    }
   390	
   391	    private func stick(_ id: UUID, _ s: StickConfig, vector: StickVector) {
   392	        guard let rt = runtimes[id] else { return }
   393	        rt.vector = vector
   394	        if let l = live[id] {
   395	            let k = CGPoint(x: vector.x, y: -vector.y)
   396	            if l.knob != k { l.knob = k }
   397	        }
   398	        guard s.drives == .keys else { return }
   399	        let (dirs, keys) = StickMapper.keys(vector, config: s, previous: rt.directions)
   400	        guard dirs != rt.directions else { return }
   401	        let before = Set(rt.held.map(\.code))
   402	        for code in before.subtracting(keys) {
   403	            for k in rt.held where k.code == code { release(code, k.token) }
   404	            rt.held.removeAll { $0.code == code }
   405	        }
   406	        for code in keys.subtracting(before) { hold(rt, code, []) }
   407	        rt.directions = dirs
   408	        if !dirs.isEmpty, haptics { tick.selectionChanged() }
   409	    }
   410	
   411	    // MARK: Click regions (LAY-2)
   412	
   413	    private func clickBegan(_ cr: ClickRegionConfig, id: UUID, rt: Runtime) {
   414	        switch cr.button {
   415	        case .left, .right:
   416	            let b: MouseButton = cr.button == .left ? .left : .right
   417	            switch cr.press {
   418	            case .single:
   419	                pressButton(b)
   420	                rt.button = b
   421	            case .double, .triple:
   422	                click(b, count: cr.press.count)
   423	            case .long:
   424	                scheduleLongPress(id: id, button: b)
   425	            }
   426	        case .combined:
   427	            scheduleLongPress(id: id, button: .right)
   428	        }
   429	    }
   430	
   431	    /// Clicks once the finger has stayed put for the long-press time.
   432	    private func scheduleLongPress(id: UUID, button b: MouseButton) {
   433	        runtimes[id]?.timer = Timer.scheduledTimer(withTimeInterval: Self.longPress, repeats: false) { [weak self] _ in
   434	            MainActor.assumeIsolated {
   435	                guard let self, let rt = self.runtimes[id], rt.touching, rt.travel < 14 else { return }
   436	                rt.fired = true
   437	                self.feel(self.medium)
   438	                self.click(b, count: 1)
   439	            }
   440	        }
   441	    }
   442	
   443	    private func clickEnded(_ cr: ClickRegionConfig, rt: Runtime, cancelled: Bool) {
   444	        if let b = rt.button {
   445	            releaseButton(b)
   446	            rt.button = nil
   447	        }
   448	        if cr.button == .combined, !rt.fired, !cancelled {
   449	            click(.left, count: cr.press == .long ? 1 : cr.press.count)
   450	        }
   451	    }
   452	
   453	    /// Clicks in quick succession; Ferry Host counts them into double and triple clicks itself. A button
   454	    /// another control holds down is mid-press, so it cannot click until that control lets go.
   455	    private func click(_ b: MouseButton, count: Int) {
   456	        guard let c = connection, buttonCounts[b] == nil else { return }
   457	        let t = monotonicNanos()
   458	        for _ in 0..<max(count, 1) {
   459	            c.send(.button(b, down: true, modifiers: []), touchTime: t)
   460	            c.send(.button(b, down: false, modifiers: []), touchTime: t)
   461	        }
   462	    }
   463	
   464	    // MARK: Sliders (LAY-17)
   465	
   466	    private func sliderMoved(_ s: SliderConfig, id: UUID, rt: Runtime, position v: Double, first: Bool) {
   467	        guard let l = live[id], l.note == nil else { return }
   468	        l.value = v
   469	        switch s.binding {
   470	        case .volume:

 succeeded in 0ms:
     1	import CryptoKit
     2	import Foundation
     3	import Network
     4	import FerryKit
     5	
     6	/// Sends photos and files to the Mac's Downloads on the bulk channel (PRD FILE-1), keeping at most 4 MB
     7	/// unconfirmed so even large files never pile up in memory.
     8	@MainActor @Observable
     9	final class FileSender {
    10	    struct Item: Identifiable, Equatable {
    11	        enum State: Equatable { case waiting, sending, saved(String), failed(String) }
    12	        var id: UInt32
    13	        var name: String
    14	        var size: UInt64
    15	        var sent: UInt64 = 0
    16	        var state: State = .waiting
    17	        var fraction: Double { size == 0 ? 1 : Double(sent) / Double(size) }
    18	    }
    19	
    20	    enum Source { case data(Data), file(URL) }
    21	
    22	    private(set) var items: [Item] = []
    23	    private var queue: [(UInt32, String, Source)] = []
    24	    private var channel: SecureChannel?
    25	    private var nextID: UInt32 = 1
    26	    private var confirmed: [UInt32: UInt64] = [:]
    27	    private var waiter: CheckedContinuation<Void, Never>?
    28	    private var finished: [UInt32: CheckedContinuation<BulkMessage, Never>] = [:]
    29	    private var busy = false
    30	    private var readyWaiter: CheckedContinuation<Bool, Never>?
    31	    private var isReady = false
    32	
    33	    func add(name: String, source: Source, size: UInt64) {
    34	        let id = nextID
    35	        nextID += 1
    36	        items.append(Item(id: id, name: name, size: size))
    37	        queue.append((id, name, source))
    38	        if !busy { Task { await run() } }
    39	    }
    40	
    41	    private func run() async {
    42	        busy = true
    43	        defer { busy = false }
    44	        guard let c = AppModel.shared.connection, let welcome = c.welcome, let endpoint = c.endpoint else {
    45	            failAll(String(localized: "Not connected to the Mac."))
    46	            return
    47	        }
    48	        do {
    49	            guard case .channelToken(let token) = try await c.run(.openBulk) else { return }
    50	            let link = TCPLink(endpoint: endpoint, serviceClass: .background)
    51	            let ch = try SecureChannel(link: link, side: .initiator(role: .bulk, remoteStatic: c.mac.publicKey),
    52	                                       localStatic: AppModel.shared.identity, label: "ferry.phone.bulk")
    53	            channel = ch
    54	            isReady = false
    55	            ch.start(.init(ready: { _ in
    56	                // The hello goes out only once the handshake is done; offers wait for the Mac's ready below.
    57	                ch.send(.hello, json: Hello(role: .bulk, appVersion: DeviceInfo.appVersion, deviceName: DeviceInfo.name,
    58	                                            deviceModel: DeviceInfo.model, sessionID: welcome.sessionID, channelToken: token))
    59	            }))
    60	            // Messages and the close are matched to this exact channel, so an old one never touches a new send.
    61	            ch.attach(frames: { [weak ch] frame in
    62	                guard let ch, frame.type == .bulk, let m = try? BulkMessage(decoding: frame.payload) else { return }
    63	                DispatchQueue.main.async { MainActor.assumeIsolated { AppModel.shared.files.received(m, on: ch) } }
    64	            }, closed: { [weak ch] _ in
    65	                guard let ch else { return }
    66	                DispatchQueue.main.async { MainActor.assumeIsolated { AppModel.shared.files.channelClosed(ch) } }
    67	            })
    68	            let ready = await withCheckedContinuation { (c: CheckedContinuation<Bool, Never>) in
    69	                if isReady || channel !== ch { c.resume(returning: isReady && channel === ch) } else { readyWaiter = c }
    70	                DispatchQueue.main.asyncAfter(deadline: .now() + 6) { [weak self] in
    71	                    MainActor.assumeIsolated {
    72	                        guard let self, let w = self.readyWaiter else { return }
    73	                        self.readyWaiter = nil
    74	                        w.resume(returning: false)
    75	                    }
    76	                }
    77	            }
    78	            guard ready else {
    79	                ch.close()
    80	                if channel === ch { channel = nil }
    81	                failAll(String(localized: "The Mac did not accept the files."))
    82	                return
    83	            }
    84	            while !queue.isEmpty {
    85	                let (id, name, source) = queue.removeFirst()
    86	                guard channel === ch else {
    87	                    update(id) { $0.state = .failed(String(localized: "The connection closed.")) }
    88	                    continue
    89	                }
    90	                await send(id: id, name: name, source: source, over: ch)
    91	            }
    92	            ch.close()
    93	            if channel === ch { channel = nil }
    94	        } catch let f as CommandFailure {
    95	            failAll(f.message)
    96	        } catch {
    97	            failAll(String(localized: "Could not send to the Mac."))
    98	        }
    99	    }
   100	
   101	    private func send(id: UInt32, name: String, source: Source, over ch: SecureChannel) async {
   102	        update(id) { $0.state = .sending }
   103	        var hash = SHA256()
   104	        var offset: UInt64 = 0
   105	        let size = items.first { $0.id == id }?.size ?? 0
   106	        ch.send(Frame(.bulk, BulkMessage.offer(id: id, size: size, name: name).encoded()))
   107	        let reader: (Int) -> Data?
   108	        switch source {
   109	        case .data(let d):
   110	            var pos = 0
   111	            reader = { n in
   112	                guard pos < d.count else { return nil }
   113	                let end = min(pos + n, d.count)
   114	                defer { pos = end }
   115	                return d.subdata(in: pos..<end)
   116	            }
   117	        case .file(let url):
   118	            let scoped = url.startAccessingSecurityScopedResource()
   119	            defer { if scoped { url.stopAccessingSecurityScopedResource() } }
   120	            guard let h = try? FileHandle(forReadingFrom: url) else { update(id) { $0.state = .failed(String(localized: "Could not read the file.")) }; return }
   121	            reader = { n in
   122	                let d = (try? h.read(upToCount: n)) ?? nil
   123	                return d?.isEmpty == false ? d : nil
   124	            }
   125	        }
   126	        while let chunk = reader(BulkMessage.chunkSize) {
   127	            if case .failed = items.first(where: { $0.id == id })?.state { return }
   128	            while offset - (confirmed[id] ?? 0) > 4 * 1_048_576 {
   129	                // A closed channel never answers, so never wait on one.
   130	                guard channel === ch else { update(id) { $0.state = .failed(String(localized: "The connection closed.")) }; return }
   131	                await withCheckedContinuation { waiter = $0 }
   132	            }
   133	            guard channel === ch else { update(id) { $0.state = .failed(String(localized: "The connection closed.")) }; return }
   134	            hash.update(data: chunk)
   135	            ch.send(Frame(.bulk, BulkMessage.chunk(id: id, offset: offset, data: chunk).encoded()))
   136	            offset += UInt64(chunk.count)
   137	            update(id) { $0.sent = offset }
   138	        }
   139	        ch.send(Frame(.bulk, BulkMessage.done(id: id, sha256: Data(hash.finalize())).encoded()))
   140	        let result = await withCheckedContinuation { c in
   141	            if channel === ch { finished[id] = c } else { c.resume(returning: .failed(id: id, message: String(localized: "The connection closed."))) }
   142	        }
   143	        switch result {
   144	        case .saved(_, let n): update(id) { $0.state = .saved(n); $0.sent = $0.size }
   145	        case .failed(_, let msg): update(id) { $0.state = .failed(msg) }
   146	        default: break
   147	        }
   148	    }
   149	
   150	    func received(_ m: BulkMessage, on ch: SecureChannel) {
   151	        guard channel === ch else { return }
   152	        switch m {
   153	        case .ready:
   154	            isReady = true
   155	            readyWaiter?.resume(returning: true)
   156	            readyWaiter = nil
   157	        case let .progress(id, received):
   158	            confirmed[id] = received
   159	            waiter?.resume()
   160	            waiter = nil
   161	        case let .saved(id, _), let .failed(id, _):
   162	            if case .failed(_, let msg) = m { update(id) { $0.state = .failed(msg) } }
   163	            finished.removeValue(forKey: id)?.resume(returning: m)
   164	            waiter?.resume()
   165	            waiter = nil
   166	        default:
   167	            break
   168	        }
   169	    }
   170	
   171	    private func channelClosed(_ ch: SecureChannel) {
   172	        guard channel === ch else { return }
   173	        channel = nil
   174	        readyWaiter?.resume(returning: false)
   175	        readyWaiter = nil
   176	        waiter?.resume()
   177	        waiter = nil
   178	        for (id, c) in finished { c.resume(returning: .failed(id: id, message: "The connection closed.")) }
   179	        finished = [:]
   180	    }
   181	
   182	    private func failAll(_ message: String) {
   183	        for i in items.indices where items[i].state == .waiting || items[i].state == .sending { items[i].state = .failed(message) }
   184	        queue = []
   185	    }
   186	
   187	    private func update(_ id: UInt32, _ change: (inout Item) -> Void) {
   188	        if let i = items.firstIndex(where: { $0.id == id }) { change(&items[i]) }
   189	    }
   190	
   191	    func clearDone() {
   192	        items.removeAll { if case .saved = $0.state { return true }; return false }
   193	    }
   194	}

exec
/bin/zsh -lc "nl -ba Ferry/Modes/Layouts/PlaySurface.swift | sed -n '70,120p'" in /Users/hatim/Desktop/ferry
exec
/bin/zsh -lc "nl -ba FerryHost/Session/ControlSession.swift | sed -n '1,480p'" in /Users/hatim/Desktop/ferry
exec
/bin/zsh -lc "nl -ba Ferry/Modes/Layouts/LayoutLibrary.swift | sed -n '105,175p'; nl -ba FerryKit/Sources/FerryKit/Layout/Layout.swift | sed -n '165,230p'; nl -ba FerryKit/Sources/FerryKit/Layout/ControlAction.swift | sed -n '110,155p'" in /Users/hatim/Desktop/ferry
 succeeded in 0ms:
    70	        engine.suspend()
    71	    }
    72	
    73	    override func layoutSubviews() {
    74	        super.layoutSubviews()
    75	        var rects: [UUID: CGRect] = [:]
    76	        for c in engine.layout.controls { rects[c.id] = rect(for: c) }
    77	        engine.rects = rects
    78	        rebuildAccessibility()
    79	    }
    80	
    81	    private func rect(for c: Control) -> CGRect {
    82	        CGRect(x: c.frame.x * bounds.width, y: c.frame.y * bounds.height, width: c.frame.width * bounds.width, height: c.frame.height * bounds.height)
    83	    }
    84	
    85	    /// Only points on a control are the surface's; the rest fall through to SwiftUI, so the exit button and
    86	    /// the chips above it get their taps.
    87	    override func point(inside point: CGPoint, with event: UIEvent?) -> Bool {
    88	        guard bounds.contains(point), !reserved.contains(where: { $0.contains(point) }) else { return false }
    89	        return engine.layout.controls.contains { rect(for: $0).contains(point) }
    90	    }
    91	
    92	    /// The topmost control under a point, if it is free to take a finger. A second finger on a control that
    93	    /// is already held does nothing; it never reaches a control hidden underneath.
    94	    private func control(at p: CGPoint) -> Control? {
    95	        guard let top = engine.layout.controls.last(where: { rect(for: $0).contains(p) }), !engine.isTouched(top.id) else { return nil }
    96	        return top
    97	    }
    98	
    99	    // MARK: Touches
   100	
   101	    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
   102	        for t in touches {
   103	            let p = t.location(in: self)
   104	            guard let c = control(at: p) else { continue }
   105	            owners[t] = c.id
   106	            engine.began(c.id, at: p, in: rect(for: c), time: t.timestamp)
   107	        }
   108	    }
   109	
   110	    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
   111	        for t in touches {
   112	            guard let id = owners[t], let c = engine.layout.control(id) else { continue }
   113	            engine.moved(id, to: t.preciseLocation(in: self), in: rect(for: c))
   114	        }
   115	    }
   116	
   117	    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) { finish(touches, cancelled: false) }
   118	    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) { finish(touches, cancelled: true) }
   119	
   120	    private func finish(_ touches: Set<UITouch>, cancelled: Bool) {

 succeeded in 0ms:
     1	import AppKit
     2	import Synchronization
     3	import FerryKit
     4	
     5	/// One phone's control channel: hello and welcome, hot input, commands, events, heartbeats (PRD 6.2, 6.3).
     6	final class ControlSession: @unchecked Sendable {
     7	    enum Ending: Sendable { case goodbye(Goodbye), silent }
     8	
     9	    let phone: PairedPhone
    10	    let address: String
    11	    private unowned let core: HostCore
    12	    private let channel: SecureChannel
    13	    private let queue = DispatchQueue(label: "ferry.host.session")
    14	    private var helloReceived = false
    15	    private(set) var oneShot = false
    16	    /// A one-shot gets exactly one command; set before that command is routed, so pipelined ones never run.
    17	    private var oneShotUsed = false
    18	    /// Read by the core's deadline timer: a mutex, never a sync onto this session's queue (that could deadlock).
    19	    private let helloFlag = Mutex(false)
    20	    var hasHello: Bool { helloFlag.withLock { $0 } }
    21	    /// The highest state-changing request ID run so far; the phone's IDs only grow, so anything at or below it
    22	    /// is a duplicate however long ago it ran (PRD CONN-9).
    23	    private var lastStateID: UInt32 = 0
    24	    private var pasteApps: Set<String> = []
    25	    /// Request IDs this session already ran, with their replies (PRD CONN-9).
    26	    private var completed: [UInt32: Result<ReplyValue, CommandFailure>] = [:]
    27	    private var inFlightIDs: Set<UInt32> = []
    28	    /// Modifiers held with each pressed key and button, so a re-press after a stall keeps them.
    29	    private var heldMods: [String: ModifierKeys] = [:]
    30	    private var permissions: Permissions
    31	    private var active = false
    32	    private var isLockedState = false
    33	    private var held = HeldInput()
    34	    private var watch = HeartbeatWatch(now: ProcessInfo.processInfo.systemUptime)
    35	    private var timer: DispatchSourceTimer?
    36	    private var historyID: UUID?
    37	    private var ended = false
    38	    private var timings: [InputTiming] = []
    39	    private var lastActivityReport: TimeInterval = 0
    40	    private let sessionID = PairingWindow.randomToken()
    41	    var sessionToken: Data { sessionID }
    42	    private var screen: ScreenStreamer?
    43	    private var video: SecureChannel?
    44	    private var pendingScreen: ScreenRequest?
    45	    private var bulk: SecureChannel?
    46	    /// Behind a mutex so lock and revoke stop file saving the moment they are called, not when the queue
    47	    /// gets to them.
    48	    private let receiver = Mutex<FileReceiver?>(nil)
    49	
    50	    init(core: HostCore, channel: SecureChannel, phone: PairedPhone, address: String) {
    51	        self.core = core
    52	        self.channel = channel
    53	        self.phone = phone
    54	        self.address = address
    55	        self.permissions = phone.permissions
    56	    }
    57	
    58	    func start() {
    59	        channel.attach(
    60	            frames: { [weak self] frame in
    61	                guard let self else { return }
    62	                self.queue.async { self.handle(frame) }
    63	            },
    64	            closed: { [weak self] _ in
    65	                guard let self else { return }
    66	                self.queue.async { self.closed() }
    67	            }
    68	        )
    69	        let t = DispatchSource.makeTimerSource(queue: queue)
    70	        t.schedule(deadline: .now() + 0.1, repeating: 0.1, leeway: .milliseconds(10))
    71	        t.setEventHandler { [weak self] in self?.tick() }
    72	        timer = t
    73	        t.resume()
    74	    }
    75	
    76	    // MARK: Frames
    77	
    78	    private func handle(_ frame: Frame) {
    79	        guard !ended else { return }
    80	        if !helloReceived {
    81	            guard frame.type == .hello, let hello = try? WireJSON.decode(Hello.self, from: frame.payload), hello.role == .control else {
    82	                end(.goodbye(Goodbye(.protocolError, "Expected hello.")))
    83	                return
    84	            }
    85	            guard hello.protocolVersion == ferryProtocolVersion else {
    86	                end(.goodbye(Goodbye(.versionMismatch, "This Mac runs Ferry protocol \(ferryProtocolVersion). Update the app.")))
    87	                return
    88	            }
    89	            helloReceived = true
    90	            helloFlag.withLock { $0 = true }
    91	            watch.heard(at: now)
    92	            historyID = core.history.begin(phoneID: phone.id, phoneName: phone.name)
    93	            oneShot = hello.oneShot == true
    94	            let result = core.queue.sync { core.register(self, oneShot: oneShot) }
    95	            active = result.active
    96	            isLockedState = core.isLocked
    97	            sendWelcome(controlledBy: result.controlledBy)
    98	            return
    99	        }
   100	        switch frame.type {
   101	        case .input:
   102	            guard let msg = try? InputMessage(decoding: frame.payload) else {
   103	                end(.goodbye(Goodbye(.protocolError, "Bad input frame.")))
   104	                return
   105	            }
   106	            input(msg)
   107	        case .ping:
   108	            guard let ping = try? Ping(decoding: frame.payload) else { return }
   109	            let received = monotonicNanos()
   110	            let pong = Pong(id: ping.id, phoneSent: ping.phoneSent, hostReceived: received, hostSent: monotonicNanos())
   111	            channel.send(Frame(.pong, pong.encoded()))
   112	            watch.heard(at: now)
   113	        case .command:
   114	            guard let env = try? WireJSON.decode(CommandEnvelope.self, from: frame.payload) else {
   115	                end(.goodbye(Goodbye(.protocolError, "Bad command.")))
   116	                return
   117	            }
   118	            command(env)
   119	        case .goodbye:
   120	            end(.silent)
   121	        default:
   122	            end(.goodbye(Goodbye(.protocolError, "Unexpected frame.")))
   123	        }
   124	    }
   125	
   126	    private var now: TimeInterval { ProcessInfo.processInfo.systemUptime }
   127	
   128	    private func sendWelcome(controlledBy: String?) {
   129	        let welcome = Welcome(
   130	            hostID: core.identity.hostID, hostName: core.hostName, hostModel: SystemInfo.model,
   131	            osVersion: SystemInfo.osVersion, sessionID: sessionID, permissions: permissions,
   132	            capabilities: SystemInfo.capabilities(), locked: isLockedState, paused: core.isPaused,
   133	            displays: SystemInfo.displays(), channelTokens: [:], hostTime: monotonicNanos())
   134	        channel.send(.welcome, json: welcome)
   135	        send(event: .typingEpoch(core.currentEpoch))
   136	        send(event: .controlledBy(controlledBy))
   137	        if let (id, name) = core.lastFrontApp.withLock({ $0 }) {
   138	            send(event: .frontApp(bundleID: id, name: name))
   139	        } else if let front = NSWorkspace.shared.frontmostApplication {
   140	            send(event: .frontApp(bundleID: front.bundleIdentifier ?? "", name: front.localizedName ?? ""))
   141	        }
   142	        send(event: .focus(core.lastFocus.withLock { $0 }))
   143	    }
   144	
   145	    // MARK: Input (PRD 6.3, 6.4)
   146	
   147	    /// May this session's input reach the Mac right now?
   148	    private var inputAllowed: Bool {
   149	        !oneShot && active && permissions.contains(.input) && !isLockedState && !core.isPaused && !core.localInput.isPaused()
   150	    }
   151	
   152	    private func input(_ msg: InputMessage) {
   153	        watch.heard(at: now)
   154	        let injector = core.injector
   155	        if case let .heartbeat(keys, buttons) = msg.event {
   156	            guard inputAllowed else { releaseAll(); return }
   157	            let changes = held.reconcile(heldKeys: keys, heldButtons: buttons)
   158	            let mods = heldMods
   159	            if !changes.isEmpty { injector.queue.async { ControlSession.apply(changes, injector, mods: mods) } }
   160	            return
   161	        }
   162	        guard inputAllowed else {
   163	            releaseAll()
   164	            return
   165	        }
   166	        held.note(msg.event)
   167	        switch msg.event {
   168	        case let .key(code, down, mods): heldMods["k\(code)"] = down ? mods : nil
   169	        case let .button(b, down, mods): heldMods["b\(b.rawValue)"] = down ? mods : nil
   170	        default: break
   171	        }
   172	        let epochEnds: Bool
   173	        switch msg.event {
   174	        case .button(_, true, _), .scroll(_, _, .began, _): epochEnds = true
   175	        case let .key(code, true, _): epochEnds = KeyCode.navigation.contains(code)
   176	        default: epochEnds = false
   177	        }
   178	        let epoch = core.currentEpoch
   179	        let seq = msg.seq, touch = msg.touchTime
   180	        let pasteApp = core.lastFrontApp.withLock { $0.map { pasteApps.contains($0.0) } } ?? false
   181	        injector.queue.async { [weak self] in
   182	            switch msg.event {
   183	            case let .move(dx, dy, raw):
   184	                injector.move(dx: Double(dx), dy: Double(dy), raw: raw, modifiers: [])
   185	            case let .moveTo(display, x, y):
   186	                injector.move(toDisplay: display, x: Double(x), y: Double(y))
   187	            case let .button(b, down, mods):
   188	                injector.button(b, down: down, modifiers: Injector.flags(for: mods))
   189	            case let .scroll(dx, dy, phase, momentum):
   190	                injector.scroll(fingerDX: Double(dx), fingerDY: Double(dy), phase: phase, momentum: momentum)
   191	            case let .key(code, down, mods):
   192	                injector.key(code, down: down, modifiers: Injector.flags(for: mods))
   193	            case let .text(e, delete, insert):
   194	                // Deletes only count inside the current epoch (PRD KEY-1).
   195	                injector.type(insert, deleting: e == epoch ? Int(delete) : 0, pasteApp: pasteApp)
   196	            case let .gesture(g):
   197	                injector.gesture(g)
   198	            case .heartbeat:
   199	                break
   200	            }
   201	            let injected = monotonicNanos()
   202	            guard let self else { return }
   203	            self.queue.async { self.recordTiming(seq: seq, touch: touch, injected: injected) }
   204	        }
   205	        if epochEnds { core.bumpEpoch() }
   206	        if now - lastActivityReport > 0.5 {
   207	            lastActivityReport = now
   208	            core.reportActivity(self, screen: screen != nil)
   209	        }
   210	    }
   211	
   212	    static func apply(_ changes: [HeldInput.Change], _ injector: Injector, mods: [String: ModifierKeys] = [:]) {
   213	        for c in changes {
   214	            switch c {
   215	            case .pressKey(let k): injector.key(k, down: true, modifiers: Injector.flags(for: mods["k\(k)"] ?? []))
   216	            case .releaseKey(let k): injector.key(k, down: false, modifiers: [])
   217	            case .pressButton(let b): injector.button(b, down: true, modifiers: Injector.flags(for: mods["b\(b.rawValue)"] ?? []))
   218	            case .releaseButton(let b): injector.button(b, down: false, modifiers: [])
   219	            }
   220	        }
   221	    }
   222	
   223	    private func releaseAll() {
   224	        let changes = held.releaseAll()
   225	        guard !changes.isEmpty else { return }
   226	        let injector = core.injector
   227	        injector.queue.async { ControlSession.apply(changes, injector) }
   228	    }
   229	
   230	    private func recordTiming(seq: UInt32, touch: UInt64, injected: UInt64) {
   231	        timings.append(InputTiming(seq: seq, touchTime: touch, injected: injected))
   232	        if timings.count > 240 { timings.removeFirst(timings.count - 240) }
   233	    }
   234	
   235	    // MARK: Commands
   236	
   237	    private func command(_ env: CommandEnvelope) {
   238	        if oneShot {
   239	            guard !oneShotUsed else { return }
   240	            oneShotUsed = true
   241	            // Whatever happens to the one command, the connection ends; a Shortcut gets its full 70 s.
   242	            queue.asyncAfter(deadline: .now() + 75) { [weak self] in self?.end(.silent) }
   243	        }
   244	        // Duplicates of a state-changing request never run twice.
   245	        if env.command.changesState {
   246	            if let done = completed[env.id] { channel.send(.reply, json: Reply(id: env.id, result: done)); return }
   247	            if inFlightIDs.contains(env.id) { return }
   248	            if env.id <= lastStateID {
   249	                channel.send(.reply, json: Reply(id: env.id, result: .failure(CommandFailure(.failed, "Already handled."))))
   250	                return
   251	            }
   252	            lastStateID = env.id
   253	        }
   254	        if oneShot, !env.command.allowedForOneShot {
   255	            reply(env.id, .failure(CommandFailure(.notPermitted, "Siri and the Action button cannot do that. Open Ferry.")))
   256	            queue.asyncAfter(deadline: .now() + 0.5) { [weak self] in self?.end(.silent) }
   257	            return
   258	        }
   259	        if case .setPasteApps(let ids) = env.command {
   260	            pasteApps = Set(ids.prefix(200))
   261	            reply(env.id, .success(.done))
   262	            return
   263	        }
   264	        if isLockedState, !env.command.allowedWhileLocked {
   265	            reply(env.id, .failure(CommandFailure(.locked, "The Mac is locked. Unlock it at the Mac to do this.")))
   266	            return
   267	        }
   268	        if case .takeOver = env.command {
   269	            core.takeOver(self)
   270	            reply(env.id, .success(.done))
   271	            return
   272	        }
   273	        let perm = env.command.requiredPermission
   274	        if !perm.isEmpty, !permissions.isSuperset(of: perm) {
   275	            reply(env.id, .failure(CommandFailure(.notPermitted, "This phone is not allowed to do that. Change it in Ferry Host's settings.")))
   276	            return
   277	        }
   278	        if env.command.changesState, !active {
   279	            reply(env.id, .failure(CommandFailure(.busy, "Another phone is in control.")))
   280	            return
   281	        }
   282	        if let id = historyID, !perm.isEmpty { core.history.used(perm, in: id) }
   283	        if env.command.changesState { inFlightIDs.insert(env.id) }
   284	        switch env.command {
   285	        case .startScreen(let r):
   286	            guard SystemInfo.capabilities().canCaptureScreen else {
   287	                reply(env.id, .failure(CommandFailure(.permissionMissing, "Turn on Screen Recording for Ferry Host in System Settings, then try again.")))
   288	                return
   289	            }
   290	            stopScreen()
   291	            pendingScreen = r
   292	            guard let token = core.issueToken(for: self, role: .video, controlHash: channel.info?.handshakeHash ?? Data()) else {
   293	                reply(env.id, .failure(CommandFailure(.busy, "Try again in a moment.")))
   294	                return
   295	            }
   296	            reply(env.id, .success(.screenStarted(channelToken: token)))
   297	        case .updateScreen(let r):
   298	            pendingScreen = r
   299	            if let s = screen { Task { await s.update(r) } }
   300	            reply(env.id, .success(.done))
   301	        case .stopScreen:
   302	            stopScreen()
   303	            reply(env.id, .success(.done))
   304	        case .requestKeyframe:
   305	            screen?.requestKeyframe()
   306	            reply(env.id, .success(.done))
   307	        case .openBulk:
   308	            guard let token = core.issueToken(for: self, role: .bulk, controlHash: channel.info?.handshakeHash ?? Data()) else {
   309	                reply(env.id, .failure(CommandFailure(.busy, "Try again in a moment.")))
   310	                return
   311	            }
   312	            reply(env.id, .success(.channelToken(token)))
   313	        default:
   314	            let closeAfter = oneShot
   315	            core.commands.run(env, for: self) { [weak self] result in
   316	                guard let self else { return }
   317	                self.reply(env.id, result)
   318	                // A one-shot gets one command, then the connection ends (PRD INT-1).
   319	                if closeAfter { self.queue.asyncAfter(deadline: .now() + 0.5) { self.end(.silent) } }
   320	            }
   321	        }
   322	    }
   323	
   324	    private func reply(_ id: UInt32, _ result: Result<ReplyValue, CommandFailure>) {
   325	        queue.async { [self] in
   326	            if inFlightIDs.remove(id) != nil {
   327	                completed[id] = result
   328	                if completed.count > 256, let oldest = completed.keys.min() { completed[oldest] = nil }
   329	            }
   330	            // A reply over the frame limit would make the phone drop the channel; say so instead.
   331	            let encoded = (try? WireJSON.encode(Reply(id: id, result: result))) ?? Data()
   332	            if encoded.count > FrameType.reply.maxPayload {
   333	                channel.send(.reply, json: Reply(id: id, result: .failure(CommandFailure(.failed, "That is too large to send to the phone."))))
   334	            } else {
   335	                channel.send(Frame(.reply, encoded))
   336	            }
   337	        }
   338	    }
   339	
   340	    // MARK: Events and state
   341	
   342	    func send(event: HostEvent) {
   343	        queue.async { [self] in
   344	            guard helloReceived, !ended else { return }
   345	            channel.send(.event, json: event)
   346	        }
   347	    }
   348	
   349	    func setActive(_ value: Bool, controlledBy: String?) {
   350	        queue.async { [self] in
   351	            active = value
   352	            if !value { releaseAll() }
   353	            channel.send(.event, json: HostEvent.controlledBy(controlledBy))
   354	        }
   355	    }
   356	
   357	    /// The video channel arrived with a valid token: start capturing (PRD SCR-1).
   358	    func attachVideo(_ ch: SecureChannel) {
   359	        queue.async { [self] in
   360	            guard !ended, !isLockedState, let request = pendingScreen, permissions.contains(.screen) else { ch.close(); return }
   361	            video?.close()
   362	            video = ch
   363	            let streamer = ScreenStreamer(request: request, send: { frame in
   364	                ch.send(Frame(.videoFrame, frame.encoded()))
   365	            }, onError: { [weak self] message in
   366	                self?.send(event: .screenError(message))
   367	            }, onEnded: { [weak self] in
   368	                guard let self else { return }
   369	                // Stops capture and closes the video channel, unless a newer screen already replaced this one.
   370	                self.queue.async { if self.video === ch { self.stopScreen() } }
   371	            })
   372	            screen = streamer
   373	            ch.attach(frames: { [weak streamer] frame in
   374	                if frame.type == .videoAck, let ack = try? VideoAck(decoding: frame.payload) { streamer?.ack(ack.number) }
   375	            }, closed: { [weak self] _ in
   376	                guard let self else { return }
   377	                self.queue.async { if self.video === ch { self.stopScreen() } }
   378	            })
   379	            core.reportActivity(self, screen: true)
   380	            Task { await streamer.start() }
   381	        }
   382	    }
   383	
   384	    /// The bulk channel arrived with a valid token: receive files into Downloads (PRD FILE-1).
   385	    func attachBulk(_ ch: SecureChannel) {
   386	        queue.async { [self] in
   387	            guard !ended, !isLockedState, permissions.contains(.files) else { ch.close(); return }
   388	            closeBulk()
   389	            bulk = ch
   390	            let receiver = FileReceiver(phoneName: phone.name) { [weak ch] message in ch?.send(Frame(.bulk, message.encoded())) }
   391	            self.receiver.withLock { $0 = receiver }
   392	            ch.attach(frames: { [weak ch] frame in
   393	                guard frame.type == .bulk, let m = try? BulkMessage(decoding: frame.payload) else { return }
   394	                if !receiver.handle(m) { ch?.close() }
   395	            }, closed: { _ in receiver.abandon() })
   396	            // Offers start only after this, so nothing the phone sends can arrive before the receiver exists.
   397	            ch.send(Frame(.bulk, BulkMessage.ready.encoded()))
   398	        }
   399	    }
   400	
   401	    /// Stops file transfer at once: nothing queued is saved after this (lock, revoke, Files turned off).
   402	    private func closeBulk() {
   403	        receiver.withLock { $0?.abandon(); $0 = nil }
   404	        bulk?.close()
   405	        bulk = nil
   406	    }
   407	
   408	    private func stopScreen() {
   409	        screen?.stop()
   410	        screen = nil
   411	        video?.close()
   412	        video = nil
   413	        core.dropTokens(for: self)
   414	    }
   415	
   416	    func locked() {
   417	        receiver.withLock { $0?.abandon() }
   418	        queue.async { [self] in
   419	            isLockedState = true
   420	            stopScreen()
   421	            closeBulk()
   422	            releaseAll()
   423	            channel.send(.event, json: HostEvent.locked(true))
   424	        }
   425	    }
   426	
   427	    func updatePermissions(_ p: Permissions) {
   428	        queue.async { [self] in
   429	            permissions = p
   430	            if !p.contains(.input) { releaseAll() }
   431	            if !p.contains(.screen) { stopScreen() }
   432	            if !p.contains(.files) { closeBulk() }
   433	            if !p.contains(.sleep) { core.commands.keepAwake.set(false, reason: "phone:\(phone.id)") }
   434	            channel.send(.event, json: HostEvent.permissions(p))
   435	        }
   436	    }
   437	
   438	    private func tick() {
   439	        guard helloReceived, !ended else { return }
   440	        if watch.isSilent(at: now) { releaseAll() }
   441	        if !timings.isEmpty, Int(now * 10) % 10 == 0 {
   442	            channel.send(.event, json: HostEvent.inputTimings(timings))
   443	            timings = []
   444	        }
   445	    }
   446	
   447	    func end(_ how: Ending) {
   448	        receiver.withLock { $0?.abandon() }
   449	        queue.async { [self] in
   450	            guard !ended else { return }
   451	            if case .goodbye(let g) = how { channel.send(Frame(.goodbye, (try? WireJSON.encode(g)) ?? Data()), thenClose: true) }
   452	            else { channel.close() }
   453	            closed()
   454	        }
   455	    }
   456	
   457	    private func closed() {
   458	        guard !ended else { return }
   459	        ended = true
   460	        timer?.cancel()
   461	        stopScreen()
   462	        closeBulk()
   463	        if !oneShot { core.commands.keepAwake.set(false, reason: "phone:\(phone.id)") }
   464	        releaseAll()
   465	        if let id = historyID { core.history.end(id) }
   466	        core.unregister(self)
   467	    }
   468	}

 succeeded in 0ms:
   105	    func duplicate(_ l: FerryLayout) -> FerryLayout {
   106	        let copy = l.duplicated()
   107	        save(copy)
   108	        return copy
   109	    }
   110	
   111	    func layout(_ id: UUID) -> FerryLayout? { layouts.first { $0.id == id } }
   112	
   113	    var missingStarters: [FerryLayout] { FerryLayout.starters.filter { s in !layouts.contains { $0.id == s.id } } }
   114	
   115	    func restoreStarters() {
   116	        for s in missingStarters { save(s) }
   117	    }
   118	
   119	    /// Reads a `.ferrylayout` from Files or another app. A layout whose ID is already here arrives as a new one.
   120	    @discardableResult
   121	    func importFile(at url: URL) -> FerryLayout? {
   122	        let scoped = url.startAccessingSecurityScopedResource()
   123	        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
   124	        do {
   125	            var l = try FerryLayout.decode(try Self.readLayoutFile(url))
   126	            if layouts.contains(where: { $0.id == l.id }) { l.id = UUID() }
   127	            save(l)
   128	            AppModel.shared.notice = "Added \(l.name)."
   129	            return l
   130	        } catch let e as LayoutFileError {
   131	            AppModel.shared.notice = e.message
   132	        } catch {
   133	            AppModel.shared.notice = "Ferry could not read that file."
   134	        }
   135	        return nil
   136	    }
   137	
   138	    /// Reads at most one byte past the layout size limit, whatever size the file provider reports.
   139	    private static func readLayoutFile(_ url: URL) throws -> Data {
   140	        var result: Result<Data, Error> = .failure(LayoutFileError.notALayout)
   141	        var coordinationError: NSError?
   142	        NSFileCoordinator().coordinate(readingItemAt: url, options: [], error: &coordinationError) { readURL in
   143	            result = Result {
   144	                let h = try FileHandle(forReadingFrom: readURL)
   145	                defer { try? h.close() }
   146	                let data = try h.read(upToCount: FerryLayout.maxFileBytes + 1) ?? Data()
   147	                guard data.count <= FerryLayout.maxFileBytes else { throw LayoutFileError.tooLarge }
   148	                return data
   149	            }
   150	        }
   151	        if let coordinationError { throw coordinationError }
   152	        return try result.get()
   153	    }
   154	
   155	    // MARK: App names
   156	
   157	    func appName(_ bundleID: String) -> String {
   158	        appNames[bundleID] ?? Self.knownApps[bundleID] ?? bundleID.components(separatedBy: ".").last ?? bundleID
   159	    }
   160	
   161	    func learn(_ apps: [(String, String)]) {
   162	        var changed = false
   163	        for (id, name) in apps where appNames[id] != name {
   164	            appNames[id] = name
   165	            changed = true
   166	        }
   167	        if changed { UserDefaults.standard.set(appNames, forKey: "layoutAppNames") }
   168	    }
   169	
   170	    // MARK: Play and edit
   171	
   172	    func play(_ l: FerryLayout) {
   173	        LayoutStage.show(.play(l.id), orientation: l.orientation) {
   174	            LayoutPlayView(layout: l).id(l.id)
   175	        }
   165	    case damaged
   166	    case tooLarge
   167	
   168	    public var message: String {
   169	        switch self {
   170	        case .notALayout: "That file is not a Ferry layout."
   171	        case .newerVersion: "This layout was made with a newer Ferry. Update Ferry to open it."
   172	        case .unsupportedVersion: "This layout uses a format Ferry cannot read."
   173	        case .damaged: "This layout file is damaged."
   174	        case .tooLarge: "That file is too large to be a layout."
   175	        }
   176	    }
   177	}
   178	
   179	extension KeyedDecodingContainer {
   180	    enum ArrayOverflow { case refuse, keepFirst }
   181	
   182	    /// Decodes an array of at most `max` elements, checking the count before decoding any. `.keepFirst`
   183	    /// decodes the first `max` and skips the rest without building them.
   184	    func decodeArray<T: Decodable>(_ type: T.Type, forKey key: Key, max: Int, overflow: ArrayOverflow) throws -> [T] {
   185	        var u = try nestedUnkeyedContainer(forKey: key)
   186	        if let n = u.count, n > max, overflow == .refuse { throw LayoutFileError.damaged }
   187	        var out: [T] = []
   188	        while !u.isAtEnd {
   189	            guard out.count < max else {
   190	                if overflow == .refuse { throw LayoutFileError.damaged }
   191	                break
   192	            }
   193	            out.append(try u.decode(T.self))
   194	        }
   195	        return out
   196	    }
   197	}
   198	
   199	extension Layout: Codable {
   200	    enum CodingKeys: String, CodingKey {
   201	        case format, version, id, name, background, orientation, controls, linkedApps, locked, exitButton, showsTimer
   202	    }
   203	
   204	    public init(from decoder: Decoder) throws {
   205	        let c = try decoder.container(keyedBy: CodingKeys.self)
   206	        guard (try? c.decode(String.self, forKey: .format)) == Layout.formatMarker,
   207	              let v = try? c.decode(Int.self, forKey: .version) else { throw LayoutFileError.notALayout }
   208	        guard v >= 1 else { throw LayoutFileError.unsupportedVersion(v) }
   209	        guard v <= Layout.currentVersion else { throw LayoutFileError.newerVersion(v) }
   210	        version = v
   211	        id = (try? c.decode(UUID.self, forKey: .id)) ?? UUID()
   212	        name = (try? c.decode(String.self, forKey: .name)) ?? "Layout"
   213	        // An unknown colour or orientation from a hand-edited file falls back rather than refusing the file.
   214	        background = (try? c.decode(LayoutBackground.self, forKey: .background)) ?? .paper
   215	        orientation = (try? c.decode(LayoutOrientation.self, forKey: .orientation)) ?? .any
   216	        // Counted before any control is decoded, so a hostile file cannot make Ferry build a huge list first.
   217	        controls = try c.contains(.controls) && !c.decodeNil(forKey: .controls) ? try c.decodeArray(Control.self, forKey: .controls, max: Layout.maxControls, overflow: .refuse) : []
   218	        linkedApps = (try? c.decode([String].self, forKey: .linkedApps)) ?? []
   219	        locked = (try? c.decode(Bool.self, forKey: .locked)) ?? false
   220	        exitButton = (try? c.decode(ExitButtonSettings.self, forKey: .exitButton)) ?? ExitButtonSettings()
   221	        showsTimer = (try? c.decode(Bool.self, forKey: .showsTimer)) ?? false
   222	        self = clamped()
   223	        // Two controls with one ID would share touch state; give the later one its own.
   224	        var ids = Set<UUID>()
   225	        for i in controls.indices where !ids.insert(controls[i].id).inserted { controls[i].id = UUID() }
   226	    }
   227	
   228	    public func encode(to encoder: Encoder) throws {
   229	        var c = encoder.container(keyedBy: CodingKeys.self)
   230	        try c.encode(Layout.formatMarker, forKey: .format)
   110	        case .sequence(let steps): steps.isEmpty ? "Nothing yet" : steps.map(\.key.display).joined(separator: " then ")
   111	        case .ferry(let f): f.title
   112	        }
   113	    }
   114	
   115	    func clamped() -> ControlAction {
   116	        switch self {
   117	        case .key, .ferry:
   118	            return self
   119	        case .combo(let codes):
   120	            var seen = Set<UInt16>()
   121	            return .combo(Array(codes.filter { seen.insert($0).inserted }.prefix(Self.maxComboKeys)))
   122	        case .sequence(let steps):
   123	            return .sequence(steps.prefix(Self.maxSequenceSteps).map {
   124	                SequenceStep($0.key, delayMs: min(max($0.delayMs, 0), SequenceStep.maxDelayMs))
   125	            })
   126	        }
   127	    }
   128	}
   129	
   130	extension ControlAction: Codable {
   131	    enum CodingKeys: String, CodingKey { case type, key, codes, steps, ferry }
   132	    enum Kind: String, Codable { case key, combo, sequence, ferry }
   133	
   134	    public init(from decoder: Decoder) throws {
   135	        let c = try decoder.container(keyedBy: CodingKeys.self)
   136	        switch try c.decode(Kind.self, forKey: .type) {
   137	        case .key: self = .key(try c.decode(KeyPress.self, forKey: .key))
   138	        // Longer lists are cut to the limit, as clamped() does, without decoding the rest.
   139	        case .combo: self = .combo(try c.decodeArray(UInt16.self, forKey: .codes, max: Self.maxComboKeys * 4, overflow: .keepFirst))
   140	        case .sequence: self = .sequence(try c.decodeArray(SequenceStep.self, forKey: .steps, max: Self.maxSequenceSteps, overflow: .keepFirst))
   141	        case .ferry: self = .ferry(try c.decode(FerryAction.self, forKey: .ferry))
   142	        }
   143	        self = clamped()
   144	    }
   145	
   146	    public func encode(to encoder: Encoder) throws {
   147	        var c = encoder.container(keyedBy: CodingKeys.self)
   148	        switch self {
   149	        case .key(let k): try c.encode(Kind.key, forKey: .type); try c.encode(k, forKey: .key)
   150	        case .combo(let codes): try c.encode(Kind.combo, forKey: .type); try c.encode(codes, forKey: .codes)
   151	        case .sequence(let s): try c.encode(Kind.sequence, forKey: .type); try c.encode(s, forKey: .steps)
   152	        case .ferry(let f): try c.encode(Kind.ferry, forKey: .type); try c.encode(f, forKey: .ferry)
   153	        }
   154	    }
   155	}

codex
The layout-side changes match the intended structure so far. I’m now checking queue/lock ordering and channel identity paths, where a superficially correct fix could still deadlock or act on a replacement session.
hook: PreToolUse
hook: PreToolUse
hook: PreToolUse
hook: PreToolUse
hook: PreToolUse
hook: PreToolUse
hook: PreToolUse Completed
hook: PreToolUse Completed
hook: PreToolUse Completed
hook: PreToolUse Completed
hook: PreToolUse Completed
hook: PreToolUse Completed
exec
/bin/zsh -lc 'nl -ba FerryHost/Files/FileReceiver.swift' in /Users/hatim/Desktop/ferry
exec
/bin/zsh -lc 'nl -ba Ferry/Connection/FileSender.swift' in /Users/hatim/Desktop/ferry
 succeeded in 0ms:
     1	import CryptoKit
     2	import Foundation
     3	import Network
     4	import FerryKit
     5	
     6	/// Sends photos and files to the Mac's Downloads on the bulk channel (PRD FILE-1), keeping at most 4 MB
     7	/// unconfirmed so even large files never pile up in memory.
     8	@MainActor @Observable
     9	final class FileSender {
    10	    struct Item: Identifiable, Equatable {
    11	        enum State: Equatable { case waiting, sending, saved(String), failed(String) }
    12	        var id: UInt32
    13	        var name: String
    14	        var size: UInt64
    15	        var sent: UInt64 = 0
    16	        var state: State = .waiting
    17	        var fraction: Double { size == 0 ? 1 : Double(sent) / Double(size) }
    18	    }
    19	
    20	    enum Source { case data(Data), file(URL) }
    21	
    22	    private(set) var items: [Item] = []
    23	    private var queue: [(UInt32, String, Source)] = []
    24	    private var channel: SecureChannel?
    25	    private var nextID: UInt32 = 1
    26	    private var confirmed: [UInt32: UInt64] = [:]
    27	    private var waiter: CheckedContinuation<Void, Never>?
    28	    private var finished: [UInt32: CheckedContinuation<BulkMessage, Never>] = [:]
    29	    private var busy = false
    30	    private var readyWaiter: CheckedContinuation<Bool, Never>?
    31	    private var isReady = false
    32	
    33	    func add(name: String, source: Source, size: UInt64) {
    34	        let id = nextID
    35	        nextID += 1
    36	        items.append(Item(id: id, name: name, size: size))
    37	        queue.append((id, name, source))
    38	        if !busy { Task { await run() } }
    39	    }
    40	
    41	    private func run() async {
    42	        busy = true
    43	        defer { busy = false }
    44	        guard let c = AppModel.shared.connection, let welcome = c.welcome, let endpoint = c.endpoint else {
    45	            failAll(String(localized: "Not connected to the Mac."))
    46	            return
    47	        }
    48	        do {
    49	            guard case .channelToken(let token) = try await c.run(.openBulk) else { return }
    50	            let link = TCPLink(endpoint: endpoint, serviceClass: .background)
    51	            let ch = try SecureChannel(link: link, side: .initiator(role: .bulk, remoteStatic: c.mac.publicKey),
    52	                                       localStatic: AppModel.shared.identity, label: "ferry.phone.bulk")
    53	            channel = ch
    54	            isReady = false
    55	            ch.start(.init(ready: { _ in
    56	                // The hello goes out only once the handshake is done; offers wait for the Mac's ready below.
    57	                ch.send(.hello, json: Hello(role: .bulk, appVersion: DeviceInfo.appVersion, deviceName: DeviceInfo.name,
    58	                                            deviceModel: DeviceInfo.model, sessionID: welcome.sessionID, channelToken: token))
    59	            }))
    60	            // Messages and the close are matched to this exact channel, so an old one never touches a new send.
    61	            ch.attach(frames: { [weak ch] frame in
    62	                guard let ch, frame.type == .bulk, let m = try? BulkMessage(decoding: frame.payload) else { return }
    63	                DispatchQueue.main.async { MainActor.assumeIsolated { AppModel.shared.files.received(m, on: ch) } }
    64	            }, closed: { [weak ch] _ in
    65	                guard let ch else { return }
    66	                DispatchQueue.main.async { MainActor.assumeIsolated { AppModel.shared.files.channelClosed(ch) } }
    67	            })
    68	            let ready = await withCheckedContinuation { (c: CheckedContinuation<Bool, Never>) in
    69	                if isReady || channel !== ch { c.resume(returning: isReady && channel === ch) } else { readyWaiter = c }
    70	                DispatchQueue.main.asyncAfter(deadline: .now() + 6) { [weak self] in
    71	                    MainActor.assumeIsolated {
    72	                        guard let self, let w = self.readyWaiter else { return }
    73	                        self.readyWaiter = nil
    74	                        w.resume(returning: false)
    75	                    }
    76	                }
    77	            }
    78	            guard ready else {
    79	                ch.close()
    80	                if channel === ch { channel = nil }
    81	                failAll(String(localized: "The Mac did not accept the files."))
    82	                return
    83	            }
    84	            while !queue.isEmpty {
    85	                let (id, name, source) = queue.removeFirst()
    86	                guard channel === ch else {
    87	                    update(id) { $0.state = .failed(String(localized: "The connection closed.")) }
    88	                    continue
    89	                }
    90	                await send(id: id, name: name, source: source, over: ch)
    91	            }
    92	            ch.close()
    93	            if channel === ch { channel = nil }
    94	        } catch let f as CommandFailure {
    95	            failAll(f.message)
    96	        } catch {
    97	            failAll(String(localized: "Could not send to the Mac."))
    98	        }
    99	    }
   100	
   101	    private func send(id: UInt32, name: String, source: Source, over ch: SecureChannel) async {
   102	        update(id) { $0.state = .sending }
   103	        var hash = SHA256()
   104	        var offset: UInt64 = 0
   105	        let size = items.first { $0.id == id }?.size ?? 0
   106	        ch.send(Frame(.bulk, BulkMessage.offer(id: id, size: size, name: name).encoded()))
   107	        let reader: (Int) -> Data?
   108	        switch source {
   109	        case .data(let d):
   110	            var pos = 0
   111	            reader = { n in
   112	                guard pos < d.count else { return nil }
   113	                let end = min(pos + n, d.count)
   114	                defer { pos = end }
   115	                return d.subdata(in: pos..<end)
   116	            }
   117	        case .file(let url):
   118	            let scoped = url.startAccessingSecurityScopedResource()
   119	            defer { if scoped { url.stopAccessingSecurityScopedResource() } }
   120	            guard let h = try? FileHandle(forReadingFrom: url) else { update(id) { $0.state = .failed(String(localized: "Could not read the file.")) }; return }
   121	            reader = { n in
   122	                let d = (try? h.read(upToCount: n)) ?? nil
   123	                return d?.isEmpty == false ? d : nil
   124	            }
   125	        }
   126	        while let chunk = reader(BulkMessage.chunkSize) {
   127	            if case .failed = items.first(where: { $0.id == id })?.state { return }
   128	            while offset - (confirmed[id] ?? 0) > 4 * 1_048_576 {
   129	                // A closed channel never answers, so never wait on one.
   130	                guard channel === ch else { update(id) { $0.state = .failed(String(localized: "The connection closed.")) }; return }
   131	                await withCheckedContinuation { waiter = $0 }
   132	            }
   133	            guard channel === ch else { update(id) { $0.state = .failed(String(localized: "The connection closed.")) }; return }
   134	            hash.update(data: chunk)
   135	            ch.send(Frame(.bulk, BulkMessage.chunk(id: id, offset: offset, data: chunk).encoded()))
   136	            offset += UInt64(chunk.count)
   137	            update(id) { $0.sent = offset }
   138	        }
   139	        ch.send(Frame(.bulk, BulkMessage.done(id: id, sha256: Data(hash.finalize())).encoded()))
   140	        let result = await withCheckedContinuation { c in
   141	            if channel === ch { finished[id] = c } else { c.resume(returning: .failed(id: id, message: String(localized: "The connection closed."))) }
   142	        }
   143	        switch result {
   144	        case .saved(_, let n): update(id) { $0.state = .saved(n); $0.sent = $0.size }
   145	        case .failed(_, let msg): update(id) { $0.state = .failed(msg) }
   146	        default: break
   147	        }
   148	    }
   149	
   150	    func received(_ m: BulkMessage, on ch: SecureChannel) {
   151	        guard channel === ch else { return }
   152	        switch m {
   153	        case .ready:
   154	            isReady = true
   155	            readyWaiter?.resume(returning: true)
   156	            readyWaiter = nil
   157	        case let .progress(id, received):
   158	            confirmed[id] = received
   159	            waiter?.resume()
   160	            waiter = nil
   161	        case let .saved(id, _), let .failed(id, _):
   162	            if case .failed(_, let msg) = m { update(id) { $0.state = .failed(msg) } }
   163	            finished.removeValue(forKey: id)?.resume(returning: m)
   164	            waiter?.resume()
   165	            waiter = nil
   166	        default:
   167	            break
   168	        }
   169	    }
   170	
   171	    private func channelClosed(_ ch: SecureChannel) {
   172	        guard channel === ch else { return }
   173	        channel = nil
   174	        readyWaiter?.resume(returning: false)
   175	        readyWaiter = nil
   176	        waiter?.resume()
   177	        waiter = nil
   178	        for (id, c) in finished { c.resume(returning: .failed(id: id, message: "The connection closed.")) }
   179	        finished = [:]
   180	    }
   181	
   182	    private func failAll(_ message: String) {
   183	        for i in items.indices where items[i].state == .waiting || items[i].state == .sending { items[i].state = .failed(message) }
   184	        queue = []
   185	    }
   186	
   187	    private func update(_ id: UInt32, _ change: (inout Item) -> Void) {
   188	        if let i = items.firstIndex(where: { $0.id == id }) { change(&items[i]) }
   189	    }
   190	
   191	    func clearDone() {
   192	        items.removeAll { if case .saved = $0.state { return true }; return false }
   193	    }
   194	}

 succeeded in 0ms:
     1	import CryptoKit
     2	import Foundation
     3	import Synchronization
     4	import FerryKit
     5	
     6	/// Writes files from the phone into ~/Downloads (PRD FILE-1): names sanitised, never overwriting, marked as
     7	/// downloaded from elsewhere, size-capped, and checked against the phone's SHA-256 before they appear.
     8	final class FileReceiver: @unchecked Sendable {
     9	    /// The size cap from Ferry Host's settings (default 2 GB, PRD FILE-1).
    10	    static var maxSize: UInt64 {
    11	        let v = UserDefaults.standard.integer(forKey: "maxFileSizeMB")
    12	        return UInt64(v > 0 ? v : 2048) * 1_048_576
    13	    }
    14	    static let maxConcurrent = 4
    15	    static let maxQueuedBytes = 16 * 1_048_576
    16	    static let maxQueuedMessages = 2048
    17	    /// What a message without file bytes counts for in the queue.
    18	    static let messageOverhead = 512
    19	
    20	    private struct Incoming {
    21	        var name: String
    22	        var size: UInt64
    23	        var received: UInt64 = 0
    24	        var handle: FileHandle
    25	        var temp: URL
    26	        var hash = SHA256()
    27	    }
    28	
    29	    private let queue = DispatchQueue(label: "ferry.host.files")
    30	    private var files: [UInt32: Incoming] = [:]
    31	    /// Messages and bytes handed in but not yet handled; a phone that ignores progress messages, or floods
    32	    /// offers and cancels, hits this and is cut off.
    33	    private let queued = Mutex((bytes: 0, messages: 0))
    34	    /// Set the moment the channel is abandoned (lock, revoke, close), before queued work runs. A file is moved
    35	    /// into Downloads only under this lock while it is still false, so nothing appears after a lock.
    36	    private let abandoned = Mutex(false)
    37	    private let phoneName: String
    38	    private let reply: @Sendable (BulkMessage) -> Void
    39	
    40	    init(phoneName: String, reply: @escaping @Sendable (BulkMessage) -> Void) {
    41	        self.phoneName = phoneName
    42	        self.reply = reply
    43	    }
    44	
    45	    private var downloads: URL { FileManager.default.urls(for: .downloadsDirectory, in: .userDomainMask)[0] }
    46	
    47	    /// Takes one message; returns false when the phone broke the rules and the channel should close.
    48	    func handle(_ m: BulkMessage) -> Bool {
    49	        guard !abandoned.withLock({ $0 }) else { return false }
    50	        var bytes = FileReceiver.messageOverhead
    51	        switch m {
    52	        case let .chunk(_, _, data): bytes += data.count
    53	        case let .offer(_, _, name): bytes += name.utf8.count
    54	        default: break
    55	        }
    56	        let ok = queued.withLock { q -> Bool in
    57	            guard q.bytes + bytes <= FileReceiver.maxQueuedBytes, q.messages < FileReceiver.maxQueuedMessages else { return false }
    58	            q.bytes += bytes
    59	            q.messages += 1
    60	            return true
    61	        }
    62	        guard ok else { return false }
    63	        let counted = bytes
    64	        queue.async { [self] in
    65	            defer { queued.withLock { $0.bytes -= counted; $0.messages -= 1 } }
    66	            guard !abandoned.withLock({ $0 }) else { return }
    67	            switch m {
    68	            case let .offer(id, size, name):
    69	                guard files[id] == nil else { reply(.failed(id: id, message: "That file is already on its way.")); return }
    70	                guard files.count < FileReceiver.maxConcurrent else { reply(.failed(id: id, message: "Too many files at once. Send fewer.")); return }
    71	                guard size <= FileReceiver.maxSize else {
    72	                    reply(.failed(id: id, message: "Files over \(FileReceiver.maxSize / 1_048_576) MB do not go across. Change the limit in Ferry Host's settings."))
    73	                    return
    74	                }
    75	                let values = try? downloads.resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey])
    76	                if let free = values?.volumeAvailableCapacityForImportantUsage, UInt64(free) < size + 100_000_000 {
    77	                    reply(.failed(id: id, message: "The Mac does not have room for this file."))
    78	                    return
    79	                }
    80	                let temp = downloads.appendingPathComponent(".ferry-\(UUID().uuidString).partial")
    81	                guard FileManager.default.createFile(atPath: temp.path, contents: nil),
    82	                      let h = try? FileHandle(forWritingTo: temp) else {
    83	                    reply(.failed(id: id, message: "Could not write to Downloads."))
    84	                    return
    85	                }
    86	                files[id] = Incoming(name: BulkMessage.safeName(name), size: size, handle: h, temp: temp)
    87	            case let .chunk(id, offset, data):
    88	                guard var f = files[id], offset == f.received, f.received + UInt64(data.count) <= f.size else {
    89	                    fail(id, "The file arrived out of order.")
    90	                    return
    91	                }
    92	                f.handle.write(data)
    93	                f.hash.update(data: data)
    94	                let before = f.received
    95	                f.received += UInt64(data.count)
    96	                files[id] = f
    97	                if f.received / 1_048_576 != before / 1_048_576 { reply(.progress(id: id, received: f.received)) }
    98	            case let .done(id, sha):
    99	                guard let f = files.removeValue(forKey: id) else { return }
   100	                try? f.handle.close()
   101	                let digest = Data(f.hash.finalize())
   102	                guard f.received == f.size, digest == sha else {
   103	                    try? FileManager.default.removeItem(at: f.temp)
   104	                    reply(.failed(id: id, message: "The file was damaged on the way. Send it again."))
   105	                    return
   106	                }
   107	                let final = uniqueURL(for: f.name)
   108	                do {
   109	                    // Mark it before it appears under its real name; an unmarked file never shows up.
   110	                    guard FileReceiver.quarantine(f.temp, from: phoneName) else {
   111	                        try? FileManager.default.removeItem(at: f.temp)
   112	                        reply(.failed(id: id, message: "Could not mark the file as downloaded. It was not saved."))
   113	                        return
   114	                    }
   115	                    let moved = try abandoned.withLock { gone -> Bool in
   116	                        guard !gone else { return false }
   117	                        try FileManager.default.moveItem(at: f.temp, to: final)
   118	                        return true
   119	                    }
   120	                    guard moved else {
   121	                        try? FileManager.default.removeItem(at: f.temp)
   122	                        return
   123	                    }
   124	                    reply(.saved(id: id, name: final.lastPathComponent))
   125	                    HostLog.write("file saved \(final.lastPathComponent) (\(f.size) bytes)")
   126	                } catch {
   127	                    try? FileManager.default.removeItem(at: f.temp)
   128	                    reply(.failed(id: id, message: "Could not save the file."))
   129	                }
   130	            case let .cancel(id):
   131	                fail(id, nil)
   132	            case .saved, .failed, .progress, .ready:
   133	                break
   134	            }
   135	        }
   136	        return true
   137	    }
   138	
   139	    /// Stops at once: no queued chunk or done is handled after this, and partial files are removed.
   140	    func abandon() {
   141	        abandoned.withLock { $0 = true }
   142	        queue.async { [self] in
   143	            for (id, _) in files { fail(id, nil) }
   144	        }
   145	    }
   146	
   147	    private func fail(_ id: UInt32, _ message: String?) {
   148	        if let f = files.removeValue(forKey: id) {
   149	            try? f.handle.close()
   150	            try? FileManager.default.removeItem(at: f.temp)
   151	        }
   152	        if let message { reply(.failed(id: id, message: message)) }
   153	    }
   154	
   155	    /// "photo.jpg", then "photo 2.jpg", and so on; never replaces an existing file.
   156	    private func uniqueURL(for name: String) -> URL {
   157	        let base = (name as NSString).deletingPathExtension, ext = (name as NSString).pathExtension
   158	        var candidate = downloads.appendingPathComponent(name)
   159	        var n = 2
   160	        while FileManager.default.fileExists(atPath: candidate.path) {
   161	            candidate = downloads.appendingPathComponent(ext.isEmpty ? "\(base) \(n)" : "\(base) \(n).\(ext)")
   162	            n += 1
   163	        }
   164	        return candidate
   165	    }
   166	
   167	    /// Marks the file as downloaded from another device, as Safari and AirDrop do.
   168	    @discardableResult
   169	    static func quarantine(_ url: URL, from phone: String) -> Bool {
   170	        let value = String(format: "0081;%08x;Ferry;", Int(Date().timeIntervalSince1970))
   171	        let marked = value.withCString { setxattr(url.path, "com.apple.quarantine", $0, strlen($0), 0, 0) } == 0
   172	        if let plist = try? PropertyListSerialization.data(fromPropertyList: ["Ferry", phone], format: .binary, options: 0) {
   173	            _ = plist.withUnsafeBytes { setxattr(url.path, "com.apple.metadata:kMDItemWhereFroms", $0.baseAddress, plist.count, 0, 0) }
   174	        }
   175	        return marked
   176	    }
   177	}

exec
/bin/zsh -lc "nl -ba FerryHost/Session/ControlSession.swift | sed -n '1,80p;230,340p;350,470p'" in /Users/hatim/Desktop/ferry
 succeeded in 0ms:
     1	import AppKit
     2	import Synchronization
     3	import FerryKit
     4	
     5	/// One phone's control channel: hello and welcome, hot input, commands, events, heartbeats (PRD 6.2, 6.3).
     6	final class ControlSession: @unchecked Sendable {
     7	    enum Ending: Sendable { case goodbye(Goodbye), silent }
     8	
     9	    let phone: PairedPhone
    10	    let address: String
    11	    private unowned let core: HostCore
    12	    private let channel: SecureChannel
    13	    private let queue = DispatchQueue(label: "ferry.host.session")
    14	    private var helloReceived = false
    15	    private(set) var oneShot = false
    16	    /// A one-shot gets exactly one command; set before that command is routed, so pipelined ones never run.
    17	    private var oneShotUsed = false
    18	    /// Read by the core's deadline timer: a mutex, never a sync onto this session's queue (that could deadlock).
    19	    private let helloFlag = Mutex(false)
    20	    var hasHello: Bool { helloFlag.withLock { $0 } }
    21	    /// The highest state-changing request ID run so far; the phone's IDs only grow, so anything at or below it
    22	    /// is a duplicate however long ago it ran (PRD CONN-9).
    23	    private var lastStateID: UInt32 = 0
    24	    private var pasteApps: Set<String> = []
    25	    /// Request IDs this session already ran, with their replies (PRD CONN-9).
    26	    private var completed: [UInt32: Result<ReplyValue, CommandFailure>] = [:]
    27	    private var inFlightIDs: Set<UInt32> = []
    28	    /// Modifiers held with each pressed key and button, so a re-press after a stall keeps them.
    29	    private var heldMods: [String: ModifierKeys] = [:]
    30	    private var permissions: Permissions
    31	    private var active = false
    32	    private var isLockedState = false
    33	    private var held = HeldInput()
    34	    private var watch = HeartbeatWatch(now: ProcessInfo.processInfo.systemUptime)
    35	    private var timer: DispatchSourceTimer?
    36	    private var historyID: UUID?
    37	    private var ended = false
    38	    private var timings: [InputTiming] = []
    39	    private var lastActivityReport: TimeInterval = 0
    40	    private let sessionID = PairingWindow.randomToken()
    41	    var sessionToken: Data { sessionID }
    42	    private var screen: ScreenStreamer?
    43	    private var video: SecureChannel?
    44	    private var pendingScreen: ScreenRequest?
    45	    private var bulk: SecureChannel?
    46	    /// Behind a mutex so lock and revoke stop file saving the moment they are called, not when the queue
    47	    /// gets to them.
    48	    private let receiver = Mutex<FileReceiver?>(nil)
    49	
    50	    init(core: HostCore, channel: SecureChannel, phone: PairedPhone, address: String) {
    51	        self.core = core
    52	        self.channel = channel
    53	        self.phone = phone
    54	        self.address = address
    55	        self.permissions = phone.permissions
    56	    }
    57	
    58	    func start() {
    59	        channel.attach(
    60	            frames: { [weak self] frame in
    61	                guard let self else { return }
    62	                self.queue.async { self.handle(frame) }
    63	            },
    64	            closed: { [weak self] _ in
    65	                guard let self else { return }
    66	                self.queue.async { self.closed() }
    67	            }
    68	        )
    69	        let t = DispatchSource.makeTimerSource(queue: queue)
    70	        t.schedule(deadline: .now() + 0.1, repeating: 0.1, leeway: .milliseconds(10))
    71	        t.setEventHandler { [weak self] in self?.tick() }
    72	        timer = t
    73	        t.resume()
    74	    }
    75	
    76	    // MARK: Frames
    77	
    78	    private func handle(_ frame: Frame) {
    79	        guard !ended else { return }
    80	        if !helloReceived {
   230	    private func recordTiming(seq: UInt32, touch: UInt64, injected: UInt64) {
   231	        timings.append(InputTiming(seq: seq, touchTime: touch, injected: injected))
   232	        if timings.count > 240 { timings.removeFirst(timings.count - 240) }
   233	    }
   234	
   235	    // MARK: Commands
   236	
   237	    private func command(_ env: CommandEnvelope) {
   238	        if oneShot {
   239	            guard !oneShotUsed else { return }
   240	            oneShotUsed = true
   241	            // Whatever happens to the one command, the connection ends; a Shortcut gets its full 70 s.
   242	            queue.asyncAfter(deadline: .now() + 75) { [weak self] in self?.end(.silent) }
   243	        }
   244	        // Duplicates of a state-changing request never run twice.
   245	        if env.command.changesState {
   246	            if let done = completed[env.id] { channel.send(.reply, json: Reply(id: env.id, result: done)); return }
   247	            if inFlightIDs.contains(env.id) { return }
   248	            if env.id <= lastStateID {
   249	                channel.send(.reply, json: Reply(id: env.id, result: .failure(CommandFailure(.failed, "Already handled."))))
   250	                return
   251	            }
   252	            lastStateID = env.id
   253	        }
   254	        if oneShot, !env.command.allowedForOneShot {
   255	            reply(env.id, .failure(CommandFailure(.notPermitted, "Siri and the Action button cannot do that. Open Ferry.")))
   256	            queue.asyncAfter(deadline: .now() + 0.5) { [weak self] in self?.end(.silent) }
   257	            return
   258	        }
   259	        if case .setPasteApps(let ids) = env.command {
   260	            pasteApps = Set(ids.prefix(200))
   261	            reply(env.id, .success(.done))
   262	            return
   263	        }
   264	        if isLockedState, !env.command.allowedWhileLocked {
   265	            reply(env.id, .failure(CommandFailure(.locked, "The Mac is locked. Unlock it at the Mac to do this.")))
   266	            return
   267	        }
   268	        if case .takeOver = env.command {
   269	            core.takeOver(self)
   270	            reply(env.id, .success(.done))
   271	            return
   272	        }
   273	        let perm = env.command.requiredPermission
   274	        if !perm.isEmpty, !permissions.isSuperset(of: perm) {
   275	            reply(env.id, .failure(CommandFailure(.notPermitted, "This phone is not allowed to do that. Change it in Ferry Host's settings.")))
   276	            return
   277	        }
   278	        if env.command.changesState, !active {
   279	            reply(env.id, .failure(CommandFailure(.busy, "Another phone is in control.")))
   280	            return
   281	        }
   282	        if let id = historyID, !perm.isEmpty { core.history.used(perm, in: id) }
   283	        if env.command.changesState { inFlightIDs.insert(env.id) }
   284	        switch env.command {
   285	        case .startScreen(let r):
   286	            guard SystemInfo.capabilities().canCaptureScreen else {
   287	                reply(env.id, .failure(CommandFailure(.permissionMissing, "Turn on Screen Recording for Ferry Host in System Settings, then try again.")))
   288	                return
   289	            }
   290	            stopScreen()
   291	            pendingScreen = r
   292	            guard let token = core.issueToken(for: self, role: .video, controlHash: channel.info?.handshakeHash ?? Data()) else {
   293	                reply(env.id, .failure(CommandFailure(.busy, "Try again in a moment.")))
   294	                return
   295	            }
   296	            reply(env.id, .success(.screenStarted(channelToken: token)))
   297	        case .updateScreen(let r):
   298	            pendingScreen = r
   299	            if let s = screen { Task { await s.update(r) } }
   300	            reply(env.id, .success(.done))
   301	        case .stopScreen:
   302	            stopScreen()
   303	            reply(env.id, .success(.done))
   304	        case .requestKeyframe:
   305	            screen?.requestKeyframe()
   306	            reply(env.id, .success(.done))
   307	        case .openBulk:
   308	            guard let token = core.issueToken(for: self, role: .bulk, controlHash: channel.info?.handshakeHash ?? Data()) else {
   309	                reply(env.id, .failure(CommandFailure(.busy, "Try again in a moment.")))
   310	                return
   311	            }
   312	            reply(env.id, .success(.channelToken(token)))
   313	        default:
   314	            let closeAfter = oneShot
   315	            core.commands.run(env, for: self) { [weak self] result in
   316	                guard let self else { return }
   317	                self.reply(env.id, result)
   318	                // A one-shot gets one command, then the connection ends (PRD INT-1).
   319	                if closeAfter { self.queue.asyncAfter(deadline: .now() + 0.5) { self.end(.silent) } }
   320	            }
   321	        }
   322	    }
   323	
   324	    private func reply(_ id: UInt32, _ result: Result<ReplyValue, CommandFailure>) {
   325	        queue.async { [self] in
   326	            if inFlightIDs.remove(id) != nil {
   327	                completed[id] = result
   328	                if completed.count > 256, let oldest = completed.keys.min() { completed[oldest] = nil }
   329	            }
   330	            // A reply over the frame limit would make the phone drop the channel; say so instead.
   331	            let encoded = (try? WireJSON.encode(Reply(id: id, result: result))) ?? Data()
   332	            if encoded.count > FrameType.reply.maxPayload {
   333	                channel.send(.reply, json: Reply(id: id, result: .failure(CommandFailure(.failed, "That is too large to send to the phone."))))
   334	            } else {
   335	                channel.send(Frame(.reply, encoded))
   336	            }
   337	        }
   338	    }
   339	
   340	    // MARK: Events and state
   350	        queue.async { [self] in
   351	            active = value
   352	            if !value { releaseAll() }
   353	            channel.send(.event, json: HostEvent.controlledBy(controlledBy))
   354	        }
   355	    }
   356	
   357	    /// The video channel arrived with a valid token: start capturing (PRD SCR-1).
   358	    func attachVideo(_ ch: SecureChannel) {
   359	        queue.async { [self] in
   360	            guard !ended, !isLockedState, let request = pendingScreen, permissions.contains(.screen) else { ch.close(); return }
   361	            video?.close()
   362	            video = ch
   363	            let streamer = ScreenStreamer(request: request, send: { frame in
   364	                ch.send(Frame(.videoFrame, frame.encoded()))
   365	            }, onError: { [weak self] message in
   366	                self?.send(event: .screenError(message))
   367	            }, onEnded: { [weak self] in
   368	                guard let self else { return }
   369	                // Stops capture and closes the video channel, unless a newer screen already replaced this one.
   370	                self.queue.async { if self.video === ch { self.stopScreen() } }
   371	            })
   372	            screen = streamer
   373	            ch.attach(frames: { [weak streamer] frame in
   374	                if frame.type == .videoAck, let ack = try? VideoAck(decoding: frame.payload) { streamer?.ack(ack.number) }
   375	            }, closed: { [weak self] _ in
   376	                guard let self else { return }
   377	                self.queue.async { if self.video === ch { self.stopScreen() } }
   378	            })
   379	            core.reportActivity(self, screen: true)
   380	            Task { await streamer.start() }
   381	        }
   382	    }
   383	
   384	    /// The bulk channel arrived with a valid token: receive files into Downloads (PRD FILE-1).
   385	    func attachBulk(_ ch: SecureChannel) {
   386	        queue.async { [self] in
   387	            guard !ended, !isLockedState, permissions.contains(.files) else { ch.close(); return }
   388	            closeBulk()
   389	            bulk = ch
   390	            let receiver = FileReceiver(phoneName: phone.name) { [weak ch] message in ch?.send(Frame(.bulk, message.encoded())) }
   391	            self.receiver.withLock { $0 = receiver }
   392	            ch.attach(frames: { [weak ch] frame in
   393	                guard frame.type == .bulk, let m = try? BulkMessage(decoding: frame.payload) else { return }
   394	                if !receiver.handle(m) { ch?.close() }
   395	            }, closed: { _ in receiver.abandon() })
   396	            // Offers start only after this, so nothing the phone sends can arrive before the receiver exists.
   397	            ch.send(Frame(.bulk, BulkMessage.ready.encoded()))
   398	        }
   399	    }
   400	
   401	    /// Stops file transfer at once: nothing queued is saved after this (lock, revoke, Files turned off).
   402	    private func closeBulk() {
   403	        receiver.withLock { $0?.abandon(); $0 = nil }
   404	        bulk?.close()
   405	        bulk = nil
   406	    }
   407	
   408	    private func stopScreen() {
   409	        screen?.stop()
   410	        screen = nil
   411	        video?.close()
   412	        video = nil
   413	        core.dropTokens(for: self)
   414	    }
   415	
   416	    func locked() {
   417	        receiver.withLock { $0?.abandon() }
   418	        queue.async { [self] in
   419	            isLockedState = true
   420	            stopScreen()
   421	            closeBulk()
   422	            releaseAll()
   423	            channel.send(.event, json: HostEvent.locked(true))
   424	        }
   425	    }
   426	
   427	    func updatePermissions(_ p: Permissions) {
   428	        queue.async { [self] in
   429	            permissions = p
   430	            if !p.contains(.input) { releaseAll() }
   431	            if !p.contains(.screen) { stopScreen() }
   432	            if !p.contains(.files) { closeBulk() }
   433	            if !p.contains(.sleep) { core.commands.keepAwake.set(false, reason: "phone:\(phone.id)") }
   434	            channel.send(.event, json: HostEvent.permissions(p))
   435	        }
   436	    }
   437	
   438	    private func tick() {
   439	        guard helloReceived, !ended else { return }
   440	        if watch.isSilent(at: now) { releaseAll() }
   441	        if !timings.isEmpty, Int(now * 10) % 10 == 0 {
   442	            channel.send(.event, json: HostEvent.inputTimings(timings))
   443	            timings = []
   444	        }
   445	    }
   446	
   447	    func end(_ how: Ending) {
   448	        receiver.withLock { $0?.abandon() }
   449	        queue.async { [self] in
   450	            guard !ended else { return }
   451	            if case .goodbye(let g) = how { channel.send(Frame(.goodbye, (try? WireJSON.encode(g)) ?? Data()), thenClose: true) }
   452	            else { channel.close() }
   453	            closed()
   454	        }
   455	    }
   456	
   457	    private func closed() {
   458	        guard !ended else { return }
   459	        ended = true
   460	        timer?.cancel()
   461	        stopScreen()
   462	        closeBulk()
   463	        if !oneShot { core.commands.keepAwake.set(false, reason: "phone:\(phone.id)") }
   464	        releaseAll()
   465	        if let id = historyID { core.history.end(id) }
   466	        core.unregister(self)
   467	    }
   468	}

exec
/bin/zsh -lc "nl -ba FerryHost/Screen/ScreenStreamer.swift | sed -n '1,290p'" in /Users/hatim/Desktop/ferry
 succeeded in 0ms:
     1	import AppKit
     2	import CoreMedia
     3	import Synchronization
     4	import ScreenCaptureKit
     5	import VideoToolbox
     6	import FerryKit
     7	
     8	/// Captures a display and encodes it for the phone (PRD 6.5), following the screen spike (docs/spikes/screen.md):
     9	/// HEVC with low-latency rate control on the hardware encoder (H.264 as the fallback), keyframes only at the
    10	/// start, on request and on zoom jumps, parameter sets with every keyframe, and at most two frames in flight,
    11	/// dropping before encoding when the phone falls behind.
    12	final class ScreenStreamer: NSObject, SCStreamOutput, SCStreamDelegate, @unchecked Sendable {
    13	    let queue = DispatchQueue(label: "ferry.host.screen", qos: .userInteractive)
    14	    private var stream: SCStream?
    15	    private var encoder: VTCompressionSession?
    16	    private var codec: VideoFrame.Codec = .hevc
    17	    private var request: ScreenRequest
    18	    private var displayID: CGDirectDisplayID = 0
    19	    private var displayBounds: CGRect = .zero
    20	    private var region = NormalizedRect(x: 0, y: 0, width: 1, height: 1)
    21	    private var outputSize = CGSize(width: 1920, height: 1080)
    22	    private var forceKeyframe = true
    23	    private var inFlight: [UInt32: TimeInterval] = [:]
    24	    private var number: UInt32 = 0
    25	    private var stopped = false
    26	    /// The region of the last frame sent; a frame showing a different region is sent as a keyframe.
    27	    private var lastSentRegion: NormalizedRect?
    28	    /// Lifecycle calls (start, update, stop) run one after another, never interleaved.
    29	    private let chainLock = NSLock()
    30	    private var chain: Task<Void, Never>?
    31	    /// Bumped whenever the capture is replaced or stopped. An encoded frame from an older capture is never
    32	    /// sent, so no frame of one display goes out labelled as another. A mutex: the encoder's callback runs on
    33	    /// its own thread and must not wait on `queue`, which waits on the encoder when it invalidates it.
    34	    private let generation = Mutex<UInt64>(0)
    35	    private let send: @Sendable (VideoFrame) -> Void
    36	    private let onError: @Sendable (String) -> Void
    37	    /// Called when the streamer ends itself (the phone stopped acknowledging), so the session stops it and
    38	    /// closes the video channel through the usual path.
    39	    private let onEnded: @Sendable () -> Void
    40	
    41	    init(request: ScreenRequest, send: @escaping @Sendable (VideoFrame) -> Void, onError: @escaping @Sendable (String) -> Void,
    42	         onEnded: @escaping @Sendable () -> Void = {}) {
    43	        self.request = request
    44	        self.send = send
    45	        self.onError = onError
    46	        self.onEnded = onEnded
    47	    }
    48	
    49	    // MARK: Control
    50	
    51	    /// Runs lifecycle work strictly in call order.
    52	    private func enqueue(_ work: @escaping @Sendable () async -> Void) {
    53	        chainLock.lock()
    54	        let previous = chain
    55	        chain = Task {
    56	            await previous?.value
    57	            await work()
    58	        }
    59	        chainLock.unlock()
    60	    }
    61	
    62	    private var isStopped: Bool { queue.sync { stopped } }
    63	
    64	    func start() async {
    65	        let r = queue.sync { request }
    66	        enqueue { [self] in
    67	            do {
    68	                try await configure(r, restart: true)
    69	            } catch {
    70	                if !isStopped { onError("The screen could not start: \(error.localizedDescription). Check Screen Recording for Ferry Host in System Settings.") }
    71	            }
    72	        }
    73	    }
    74	
    75	    func update(_ r: ScreenRequest) async {
    76	        enqueue { [self] in
    77	            guard !isStopped else { return }
    78	            let old = queue.sync { request }
    79	            let rebuild = r.display != old.display || r.maxWidth != old.maxWidth || r.maxHeight != old.maxHeight || r.quality != old.quality
    80	            do {
    81	                try await configure(r, restart: rebuild)
    82	            } catch {
    83	                if !isStopped { onError("The screen could not change: \(error.localizedDescription)") }
    84	            }
    85	        }
    86	    }
    87	
    88	    func requestKeyframe() { queue.async { self.forceKeyframe = true } }
    89	
    90	    func ack(_ n: UInt32) { queue.async { self.inFlight[n] = nil } }
    91	
    92	    func stop() {
    93	        queue.sync { stopped = true }
    94	        generation.withLock { $0 &+= 1 }
    95	        enqueue { [self] in
    96	            let s: SCStream? = queue.sync {
    97	                let s = stream
    98	                stream = nil
    99	                if let e = encoder { VTCompressionSessionInvalidate(e) }
   100	                encoder = nil
   101	                return s
   102	            }
   103	            try? await s?.stopCapture()
   104	        }
   105	    }
   106	
   107	    // MARK: Setup
   108	
   109	    private func configure(_ r: ScreenRequest, restart: Bool) async throws {
   110	        let content = try await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: true)
   111	        guard let display = content.displays.first(where: { $0.displayID == r.display }) ?? content.displays.first else {
   112	            throw NSError(domain: "Ferry", code: 1, userInfo: [NSLocalizedDescriptionKey: "No display to capture"])
   113	        }
   114	        let bounds = CGDisplayBounds(display.displayID)
   115	        let reg = r.region ?? NormalizedRect(x: 0, y: 0, width: 1, height: 1)
   116	        let source = CGRect(x: reg.x * bounds.width, y: reg.y * bounds.height, width: reg.width * bounds.width, height: reg.height * bounds.height)
   117	        let size = ScreenStreamer.outputSize(region: source.size, request: r)
   118	        let config = SCStreamConfiguration()
   119	        config.width = Int(size.width)
   120	        config.height = Int(size.height)
   121	        config.pixelFormat = kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange
   122	        config.minimumFrameInterval = CMTime(value: 1, timescale: 60)
   123	        config.queueDepth = 3
   124	        config.showsCursor = true
   125	        config.sourceRect = source
   126	        config.colorSpaceName = CGColorSpace.itur_709
   127	
   128	        guard !isStopped else { return }
   129	        let current = queue.sync { stream }
   130	        if restart || current == nil {
   131	            // The old capture is detached and stopped before the display changes, so none of its frames can be
   132	            // labelled with the new display.
   133	            if let old = current {
   134	                queue.sync { stream = nil }
   135	                generation.withLock { $0 &+= 1 }
   136	                try? await old.stopCapture()
   137	            }
   138	            guard !isStopped else { return }
   139	            queue.sync {
   140	                displayID = display.displayID
   141	                displayBounds = bounds
   142	                region = reg
   143	                request = r
   144	            }
   145	            let filter = SCContentFilter(display: display, excludingWindows: [])
   146	            let s = SCStream(filter: filter, configuration: config, delegate: self)
   147	            try s.addStreamOutput(self, type: .screen, sampleHandlerQueue: queue)
   148	            try queue.sync {
   149	                try makeEncoder(size: size, quality: r.quality)
   150	                stream = s
   151	                forceKeyframe = true
   152	                lastSentRegion = nil
   153	            }
   154	            try await s.startCapture()
   155	            // Stopped while starting: do not leave a capture running that nobody tracks.
   156	            if isStopped { try? await s.stopCapture() }
   157	        } else {
   158	            // Same display: the region each frame shows comes from the frame itself.
   159	            queue.sync {
   160	                region = reg
   161	                request = r
   162	            }
   163	            try await current?.updateConfiguration(config)
   164	        }
   165	    }
   166	
   167	    static func outputSize(region: CGSize, request r: ScreenRequest) -> CGSize {
   168	        let cap: CGSize = switch r.quality {
   169	        case .saver: CGSize(width: 1280, height: 720)
   170	        case .sharp: CGSize(width: 2560, height: 1440)
   171	        case .balanced, .automatic: CGSize(width: 1920, height: 1080)
   172	        }
   173	        let maxW = min(CGFloat(max(r.maxWidth, 320)), cap.width), maxH = min(CGFloat(max(r.maxHeight, 240)), cap.height)
   174	        let aspect = region.width / max(region.height, 1)
   175	        var w = maxW, h = maxW / aspect
   176	        if h > maxH { h = maxH; w = maxH * aspect }
   177	        func even(_ v: CGFloat) -> CGFloat { CGFloat(Int(v) & ~1) }
   178	        return CGSize(width: max(even(w), 64), height: max(even(h), 64))
   179	    }
   180	
   181	    private func makeEncoder(size: CGSize, quality: ScreenRequest.Quality) throws {
   182	        if let e = encoder { VTCompressionSessionInvalidate(e) }
   183	        encoder = nil
   184	        outputSize = size
   185	        let spec: [CFString: Any] = [
   186	            kVTVideoEncoderSpecification_EnableLowLatencyRateControl: true,
   187	            kVTVideoEncoderSpecification_RequireHardwareAcceleratedVideoEncoder: true,
   188	        ]
   189	        for (c, type) in [(VideoFrame.Codec.hevc, kCMVideoCodecType_HEVC), (.h264, kCMVideoCodecType_H264)] {
   190	            var session: VTCompressionSession?
   191	            let status = VTCompressionSessionCreate(allocator: nil, width: Int32(size.width), height: Int32(size.height), codecType: type,
   192	                                                    encoderSpecification: spec as CFDictionary, imageBufferAttributes: nil,
   193	                                                    compressedDataAllocator: nil, outputCallback: nil, refcon: nil, compressionSessionOut: &session)
   194	            guard status == noErr, let s = session else { continue }
   195	            let bitrate: Int = switch quality {
   196	            case .saver: 3_000_000
   197	            case .sharp: 12_000_000
   198	            case .balanced, .automatic: 8_000_000
   199	            }
   200	            let props: [CFString: Any] = [
   201	                kVTCompressionPropertyKey_RealTime: true,
   202	                kVTCompressionPropertyKey_AllowFrameReordering: false,
   203	                kVTCompressionPropertyKey_ProfileLevel: c == .hevc ? kVTProfileLevel_HEVC_Main_AutoLevel : kVTProfileLevel_H264_High_AutoLevel,
   204	                kVTCompressionPropertyKey_AverageBitRate: bitrate,
   205	                kVTCompressionPropertyKey_ExpectedFrameRate: 60,
   206	                kVTCompressionPropertyKey_MaxKeyFrameInterval: 100_000,
   207	                kVTCompressionPropertyKey_ColorPrimaries: kCVImageBufferColorPrimaries_ITU_R_709_2,
   208	                kVTCompressionPropertyKey_TransferFunction: kCVImageBufferTransferFunction_ITU_R_709_2,
   209	                kVTCompressionPropertyKey_YCbCrMatrix: kCVImageBufferYCbCrMatrix_ITU_R_709_2,
   210	            ]
   211	            for (k, v) in props { VTSessionSetProperty(s, key: k, value: v as CFTypeRef) }
   212	            VTCompressionSessionPrepareToEncodeFrames(s)
   213	            encoder = s
   214	            codec = c
   215	            return
   216	        }
   217	        throw NSError(domain: "Ferry", code: 2, userInfo: [NSLocalizedDescriptionKey: "No hardware video encoder"])
   218	    }
   219	
   220	    // MARK: Frames
   221	
   222	    func stream(_ stream: SCStream, didOutputSampleBuffer sample: CMSampleBuffer, of type: SCStreamOutputType) {
   223	        guard type == .screen, !stopped, stream === self.stream, let encoder, sample.isValid,
   224	              let attachments = CMSampleBufferGetSampleAttachmentsArray(sample, createIfNecessary: false) as? [[SCStreamFrameInfo: Any]],
   225	              let info = attachments.first,
   226	              let statusRaw = info[.status] as? Int, SCFrameStatus(rawValue: statusRaw) == .complete,
   227	              let pixels = CMSampleBufferGetImageBuffer(sample) else { return }
   228	        // Drop before encoding while the phone has not shown the last two frames. They never age out; a phone
   229	        // that stops acknowledging for 3 s ends the stream instead of letting frames pile up.
   230	        let now = ProcessInfo.processInfo.systemUptime
   231	        if let oldest = inFlight.values.min(), now - oldest > 3 {
   232	            stopped = true
   233	            generation.withLock { $0 &+= 1 }
   234	            onError("The phone stopped showing the screen. Open Screen again.")
   235	            onEnded()
   236	            return
   237	        }
   238	        if inFlight.count >= 2 { return }
   239	
   240	        let pts = CMSampleBufferGetPresentationTimeStamp(sample)
   241	        let captureNs = UInt64(max(0, CMTimeGetSeconds(pts)) * 1e9)
   242	        let cursor = cursorPosition()
   243	        // The region this frame actually shows: ScreenCaptureKit applies a new source rect a few frames late.
   244	        let frameRegion = shownRegion(info) ?? region
   245	        let regionChanged = lastSentRegion.map { ScreenStreamer.differs($0, frameRegion) } ?? true
   246	        let key = forceKeyframe || regionChanged
   247	        forceKeyframe = false
   248	        lastSentRegion = frameRegion
   249	        number &+= 1
   250	        let n = number
   251	        let display = displayID, size = outputSize, c = codec
   252	        let gen = generation.withLock { $0 }
   253	        inFlight[n] = now
   254	        let props: CFDictionary? = key ? [kVTEncodeFrameOptionKey_ForceKeyFrame: true] as CFDictionary : nil
   255	        VTCompressionSessionEncodeFrame(encoder, imageBuffer: pixels, presentationTimeStamp: pts, duration: .invalid,
   256	                                        frameProperties: props, infoFlagsOut: nil) { [weak self] status, _, encoded in
   257	            guard let self, self.generation.withLock({ $0 }) == gen else { return }
   258	            guard status == noErr, let encoded, let frame = ScreenStreamer.frame(
   259	                from: encoded, number: n, codec: c, captureTime: captureNs, display: display, region: frameRegion,
   260	                size: size, cursor: cursor) else {
   261	                self.queue.async { self.inFlight[n] = nil; self.forceKeyframe = true }
   262	                return
   263	            }
   264	            self.send(frame)
   265	        }
   266	    }
   267	
   268	    func stream(_ stream: SCStream, didStopWithError error: Error) {
   269	        // Only the live capture's failure matters; a replaced one stopping is expected.
   270	        queue.async { [self] in
   271	            guard stream === self.stream, !stopped else { return }
   272	            onError("The screen stopped: \(error.localizedDescription)")
   273	        }
   274	    }
   275	
   276	    /// The captured rectangle from the frame's own info, normalised to the display.
   277	    private func shownRegion(_ info: [SCStreamFrameInfo: Any]) -> NormalizedRect? {
   278	        guard let dict = info[.screenRect] as? NSDictionary, let r = CGRect(dictionaryRepresentation: dict as CFDictionary),
   279	              displayBounds.width > 0, displayBounds.height > 0 else { return nil }
   280	        var local = r
   281	        if !displayBounds.contains(CGPoint(x: r.midX, y: r.midY)), r.maxX <= displayBounds.width + 1 { local = r } else {
   282	            local = r.offsetBy(dx: -displayBounds.minX, dy: -displayBounds.minY)
   283	        }
   284	        let x = min(max(local.minX / displayBounds.width, 0), 1), y = min(max(local.minY / displayBounds.height, 0), 1)
   285	        let w = min(max(local.width / displayBounds.width, 0.01), 1 - x), h = min(max(local.height / displayBounds.height, 0.01), 1 - y)
   286	        return NormalizedRect(x: x, y: y, width: w, height: h)
   287	    }
   288	
   289	    private static func differs(_ a: NormalizedRect, _ b: NormalizedRect) -> Bool {
   290	        abs(a.x - b.x) > 0.02 || abs(a.y - b.y) > 0.02 || abs(a.width - b.width) > 0.02 || abs(a.height - b.height) > 0.02

exec
/bin/zsh -lc "nl -ba FerryHost/Session/CommandRouter.swift | sed -n '1,180p'" in /Users/hatim/Desktop/ferry
 succeeded in 0ms:
     1	import AppKit
     2	import IOKit.pwr_mgt
     3	import Synchronization
     4	import FerryKit
     5	
     6	/// Carries out phone commands after `ControlSession` has checked permission, lock state and control.
     7	final class CommandRouter: @unchecked Sendable {
     8	    weak var core: HostCore?
     9	    let keepAwake = KeepAwake()
    10	    private let work = DispatchQueue(label: "ferry.host.commands", attributes: .concurrent)
    11	    /// Running Shortcuts by session and request ID (request IDs are only unique within one session).
    12	    private let running = Mutex<[String: Process]>([:])
    13	
    14	    typealias Done = @Sendable (Result<ReplyValue, CommandFailure>) -> Void
    15	
    16	    func run(_ env: CommandEnvelope, for session: ControlSession, done: @escaping Done) {
    17	        guard let core else { return }
    18	        let injector = core.injector
    19	        switch env.command {
    20	        // Media and sound
    21	        case .media(let a):
    22	            injector.queue.async {
    23	                injector.systemKey(a == .playPause ? .play : a == .next ? .next : .previous)
    24	                done(.success(.done))
    25	            }
    26	        case .getVolume:
    27	            done(.success(.volume(Audio.currentVolume())))
    28	        case .setVolume(let v):
    29	            done(Audio.setVolume(v) ? .success(.volume(Audio.currentVolume())) : .failure(noVolume()))
    30	        case .stepVolume(let up):
    31	            let cur = Audio.currentVolume()
    32	            guard let level = cur.level else { done(.failure(noVolume())); return }
    33	            _ = Audio.setVolume(level + (up ? 0.0625 : -0.0625))
    34	            done(.success(.volume(Audio.currentVolume())))
    35	        case .setMuted(let m):
    36	            done(Audio.setMuted(m) ? .success(.volume(Audio.currentVolume())) : .failure(noVolume()))
    37	        case .listOutputDevices:
    38	            done(.success(.outputDevices(Audio.outputDevices())))
    39	        case .setOutputDevice(let id):
    40	            done(Audio.setDefaultOutput(id) ? .success(.volume(Audio.currentVolume())) : .failure(CommandFailure(.failed, "Could not switch to that output.")))
    41	        case .stepBrightness(let up):
    42	            guard SystemInfo.hasBuiltInDisplay else {
    43	                done(.failure(CommandFailure(.unsupported, "Brightness works on the built-in display only. This Mac's screen is not open.")))
    44	                return
    45	            }
    46	            injector.queue.async { injector.systemKey(up ? .brightnessUp : .brightnessDown); done(.success(.done)) }
    47	        case .nowPlaying:
    48	            DispatchQueue.main.async { done(.success(.nowPlaying(NowPlayingReader.read()))) }
    49	
    50	        // Apps
    51	        case .listRunningApps:
    52	            DispatchQueue.main.async { done(.success(.runningApps(Apps.running()))) }
    53	        case .listInstalledApps:
    54	            work.async { done(.success(.installedApps(Apps.installed()))) }
    55	        case .activateApp(let id):
    56	            DispatchQueue.main.async { done(Apps.activate(id) ? .success(.done) : .failure(CommandFailure(.notFound, "That app is not open."))) }
    57	        case .hideApp(let id):
    58	            DispatchQueue.main.async { done(Apps.hide(id) ? .success(.done) : .failure(CommandFailure(.notFound, "That app is not open."))) }
    59	        case .quitApp(let id):
    60	            DispatchQueue.main.async { done(Apps.quit(id, force: false) ? .success(.done) : .failure(CommandFailure(.notFound, "That app is not open."))) }
    61	        case .forceQuitApp(let id):
    62	            DispatchQueue.main.async { done(Apps.quit(id, force: true) ? .success(.done) : .failure(CommandFailure(.notFound, "That app is not open."))) }
    63	        case .launchApp(let id):
    64	            Apps.launch(id) { ok in done(ok ? .success(.done) : .failure(CommandFailure(.notFound, "That app is not installed."))) }
    65	        case .appIcon(let id, let size):
    66	            DispatchQueue.main.async {
    67	                if let png = Apps.icon(id, size: min(max(size, 16), 256)) { done(.success(.icon(png))) }
    68	                else { done(.failure(CommandFailure(.notFound, "No icon."))) }
    69	            }
    70	        case .openURL(let s):
    71	            guard let url = URL(string: s), let scheme = url.scheme?.lowercased(), ["http", "https"].contains(scheme) else {
    72	                done(.failure(CommandFailure(.notPermitted, "Only web links open from the phone.")))
    73	                return
    74	            }
    75	            DispatchQueue.main.async { NSWorkspace.shared.open(url); done(.success(.done)) }
    76	
    77	        // System
    78	        case .power(let a):
    79	            power(a, done: done)
    80	        case .keepAwake(let on):
    81	            keepAwake.set(on, reason: "phone:\(session.phone.id)")
    82	            done(.success(.systemStatus(status())))
    83	        case .systemStatus:
    84	            done(.success(.systemStatus(status())))
    85	
    86	        // Shortcuts
    87	        case .listShortcuts:
    88	            work.async { [self] in done(listShortcuts()) }
    89	        case .runShortcut(let id, let input):
    90	            // Keyed by the session's random 128-bit ID, which no other session shares or reuses.
    91	            let key = "\(session.sessionToken.base64EncodedString()):\(env.id)"
    92	            work.async { [self] in done(runShortcut(id, input: input, key: key)) }
    93	        case .cancel(let requestID):
    94	            let key = "\(session.sessionToken.base64EncodedString()):\(requestID)"
    95	            running.withLock { $0[key]?.terminate() }
    96	            done(.success(.done))
    97	
    98	        // Clipboard
    99	        case .pasteToMac(let item):
   100	            DispatchQueue.main.async { Clipboard.write(item); done(.success(.done)) }
   101	        case .copyFromMac:
   102	            DispatchQueue.main.async { done(.success(.clipboard(Clipboard.read()))) }
   103	
   104	        case .keyboardClosed, .setPasteApps:
   105	            done(.success(.done))
   106	        case .openBulk:
   107	            done(.failure(CommandFailure(.failed, "Handled by the session.")))
   108	        case .startScreen, .updateScreen, .stopScreen, .requestKeyframe:
   109	            done(.failure(CommandFailure(.unsupported, "Screen arrives in a later build.")))
   110	        case .takeOver:
   111	            done(.success(.done))
   112	        }
   113	    }
   114	
   115	    private func noVolume() -> CommandFailure {
   116	        CommandFailure(.unsupported, "\(Audio.currentVolume().deviceName) has no volume control on the Mac. Use the device's own controls.")
   117	    }
   118	
   119	    func status() -> SystemStatus {
   120	        let b = SystemInfo.battery()
   121	        return SystemStatus(batteryPercent: b?.percent, charging: b?.charging, onPower: SystemInfo.onPower,
   122	                            keepingAwake: keepAwake.isOn, osVersion: SystemInfo.osVersion, model: SystemInfo.model)
   123	    }
   124	
   125	    // MARK: Power (PRD SYS-1 to SYS-3)
   126	
   127	    private func power(_ a: PowerAction, done: @escaping Done) {
   128	        guard let core else { return }
   129	        switch a {
   130	        case .lock:
   131	            core.injector.queue.async { core.injector.lockScreen() }
   132	            // Report success only once the session reads as locked.
   133	            work.asyncAfter(deadline: .now() + 1.5) {
   134	                done(SessionStateMonitor.readLocked() ? .success(.done) : .failure(CommandFailure(.failed, "The Mac did not lock. Its lock shortcut may be changed or turned off.")))
   135	            }
   136	        case .displayOff:
   137	            work.async { done(CommandRouter.exec("/usr/bin/pmset", ["displaysleepnow"]) == 0 ? .success(.done) : .failure(CommandFailure(.failed, "Could not turn the display off."))) }
   138	        case .sleep:
   139	            work.asyncAfter(deadline: .now() + 0.3) {
   140	                let port = IOPMFindPowerManagement(mach_port_t(MACH_PORT_NULL))
   141	                let r = IOPMSleepSystem(port)
   142	                IOServiceClose(port)
   143	                done(r == kIOReturnSuccess ? .success(.done) : .failure(CommandFailure(.failed, "The Mac refused to sleep.")))
   144	            }
   145	        case .restart, .shutDown:
   146	            let verb = a == .restart ? "restart" : "shut down"
   147	            DispatchQueue.main.async {
   148	                let script = NSAppleScript(source: "tell application \"System Events\" to \(verb)")
   149	                var error: NSDictionary?
   150	                script?.executeAndReturnError(&error)
   151	                if let error {
   152	                    done(.failure(CommandFailure(.permissionMissing, "The Mac did not \(verb): \(error[NSAppleScript.errorMessage] ?? "Automation is not allowed"). An open document may also be waiting at the Mac.")))
   153	                } else {
   154	                    done(.success(.done))
   155	                }
   156	            }
   157	        }
   158	    }
   159	
   160	    // MARK: Shortcuts (PRD SC-1)
   161	
   162	    private func listShortcuts() -> Result<ReplyValue, CommandFailure> {
   163	        let (code, out) = CommandRouter.run("/usr/bin/shortcuts", ["list", "--show-identifiers"], timeout: 20)
   164	        guard code == 0 else { return .failure(CommandFailure(.failed, "Could not read the Shortcuts library.")) }
   165	        let list = out.split(separator: "\n").compactMap { line -> ShortcutInfo? in
   166	            let s = String(line)
   167	            guard s.hasSuffix(")"), let open = s.range(of: " (", options: .backwards) else { return nil }
   168	            let id = String(s[open.upperBound..<s.index(before: s.endIndex)])
   169	            return ShortcutInfo(id: id, name: String(s[..<open.lowerBound]))
   170	        }
   171	        return .success(.shortcuts(list))
   172	    }
   173	
   174	    private func runShortcut(_ id: String, input: String?, key: String) -> Result<ReplyValue, CommandFailure> {
   175	        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("ferry-shortcut-\(UUID().uuidString)")
   176	        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
   177	        defer { try? FileManager.default.removeItem(at: dir) }
   178	        var args = ["run", id, "--output-path", dir.appendingPathComponent("out.txt").path, "--output-type", "public.plain-text"]
   179	        if let input {
   180	            let inURL = dir.appendingPathComponent("in.txt")

exec
/bin/zsh -lc "nl -ba FerryKit/Sources/FerryKit/Layout/Layout.swift | sed -n '179,230p'; nl -ba FerryKit/Sources/FerryKit/Layout/ControlAction.swift | sed -n '120,150p'" in /Users/hatim/Desktop/ferry
 succeeded in 0ms:
   179	extension KeyedDecodingContainer {
   180	    enum ArrayOverflow { case refuse, keepFirst }
   181	
   182	    /// Decodes an array of at most `max` elements, checking the count before decoding any. `.keepFirst`
   183	    /// decodes the first `max` and skips the rest without building them.
   184	    func decodeArray<T: Decodable>(_ type: T.Type, forKey key: Key, max: Int, overflow: ArrayOverflow) throws -> [T] {
   185	        var u = try nestedUnkeyedContainer(forKey: key)
   186	        if let n = u.count, n > max, overflow == .refuse { throw LayoutFileError.damaged }
   187	        var out: [T] = []
   188	        while !u.isAtEnd {
   189	            guard out.count < max else {
   190	                if overflow == .refuse { throw LayoutFileError.damaged }
   191	                break
   192	            }
   193	            out.append(try u.decode(T.self))
   194	        }
   195	        return out
   196	    }
   197	}
   198	
   199	extension Layout: Codable {
   200	    enum CodingKeys: String, CodingKey {
   201	        case format, version, id, name, background, orientation, controls, linkedApps, locked, exitButton, showsTimer
   202	    }
   203	
   204	    public init(from decoder: Decoder) throws {
   205	        let c = try decoder.container(keyedBy: CodingKeys.self)
   206	        guard (try? c.decode(String.self, forKey: .format)) == Layout.formatMarker,
   207	              let v = try? c.decode(Int.self, forKey: .version) else { throw LayoutFileError.notALayout }
   208	        guard v >= 1 else { throw LayoutFileError.unsupportedVersion(v) }
   209	        guard v <= Layout.currentVersion else { throw LayoutFileError.newerVersion(v) }
   210	        version = v
   211	        id = (try? c.decode(UUID.self, forKey: .id)) ?? UUID()
   212	        name = (try? c.decode(String.self, forKey: .name)) ?? "Layout"
   213	        // An unknown colour or orientation from a hand-edited file falls back rather than refusing the file.
   214	        background = (try? c.decode(LayoutBackground.self, forKey: .background)) ?? .paper
   215	        orientation = (try? c.decode(LayoutOrientation.self, forKey: .orientation)) ?? .any
   216	        // Counted before any control is decoded, so a hostile file cannot make Ferry build a huge list first.
   217	        controls = try c.contains(.controls) && !c.decodeNil(forKey: .controls) ? try c.decodeArray(Control.self, forKey: .controls, max: Layout.maxControls, overflow: .refuse) : []
   218	        linkedApps = (try? c.decode([String].self, forKey: .linkedApps)) ?? []
   219	        locked = (try? c.decode(Bool.self, forKey: .locked)) ?? false
   220	        exitButton = (try? c.decode(ExitButtonSettings.self, forKey: .exitButton)) ?? ExitButtonSettings()
   221	        showsTimer = (try? c.decode(Bool.self, forKey: .showsTimer)) ?? false
   222	        self = clamped()
   223	        // Two controls with one ID would share touch state; give the later one its own.
   224	        var ids = Set<UUID>()
   225	        for i in controls.indices where !ids.insert(controls[i].id).inserted { controls[i].id = UUID() }
   226	    }
   227	
   228	    public func encode(to encoder: Encoder) throws {
   229	        var c = encoder.container(keyedBy: CodingKeys.self)
   230	        try c.encode(Layout.formatMarker, forKey: .format)
   120	            var seen = Set<UInt16>()
   121	            return .combo(Array(codes.filter { seen.insert($0).inserted }.prefix(Self.maxComboKeys)))
   122	        case .sequence(let steps):
   123	            return .sequence(steps.prefix(Self.maxSequenceSteps).map {
   124	                SequenceStep($0.key, delayMs: min(max($0.delayMs, 0), SequenceStep.maxDelayMs))
   125	            })
   126	        }
   127	    }
   128	}
   129	
   130	extension ControlAction: Codable {
   131	    enum CodingKeys: String, CodingKey { case type, key, codes, steps, ferry }
   132	    enum Kind: String, Codable { case key, combo, sequence, ferry }
   133	
   134	    public init(from decoder: Decoder) throws {
   135	        let c = try decoder.container(keyedBy: CodingKeys.self)
   136	        switch try c.decode(Kind.self, forKey: .type) {
   137	        case .key: self = .key(try c.decode(KeyPress.self, forKey: .key))
   138	        // Longer lists are cut to the limit, as clamped() does, without decoding the rest.
   139	        case .combo: self = .combo(try c.decodeArray(UInt16.self, forKey: .codes, max: Self.maxComboKeys * 4, overflow: .keepFirst))
   140	        case .sequence: self = .sequence(try c.decodeArray(SequenceStep.self, forKey: .steps, max: Self.maxSequenceSteps, overflow: .keepFirst))
   141	        case .ferry: self = .ferry(try c.decode(FerryAction.self, forKey: .ferry))
   142	        }
   143	        self = clamped()
   144	    }
   145	
   146	    public func encode(to encoder: Encoder) throws {
   147	        var c = encoder.container(keyedBy: CodingKeys.self)
   148	        switch self {
   149	        case .key(let k): try c.encode(Kind.key, forKey: .type); try c.encode(k, forKey: .key)
   150	        case .combo(let codes): try c.encode(Kind.combo, forKey: .type); try c.encode(codes, forKey: .codes)

 succeeded in 33174ms:
../Humain/Repos/agentic-gitops/AGENTS.md
../Humain/Repos/humain-crew/node_modules/.pnpm/cytoscape@3.34.0/node_modules/cytoscape/AGENTS.md
../Humain/Repos/humain-crew/node_modules/.pnpm/recharts@3.10.0_@types+react@19.2.17_react-dom@19.2.7_react@19.2.7__react-is@17.0.2_react@19.2.7_redux@5.0.1/node_modules/recharts/AGENTS.md
../Humain/Repos/humain-crew/node_modules/.pnpm/recharts@3.9.0_@types+react@19.2.17_react-dom@19.2.7_react@19.2.7__react-is@16.13.1_react@19.2.7_redux@5.0.1/node_modules/recharts/AGENTS.md
../Humain/Repos/forge/node_modules/.bun/cytoscape@3.34.2/node_modules/cytoscape/AGENTS.md
../Humain/Repos/forge/node_modules/.bun/@clickhouse+client@1.23.1/node_modules/@clickhouse/client/skills/clickhouse-js-node-rowbinary/AGENTS.md
../Humain/Repos/forge/node_modules/.bun/@clickhouse+client@1.23.1/node_modules/@clickhouse/client/skills/AGENTS.md
../Humain/Repos/forge/node_modules/.bun/next@16.3.6+d82a1356652d1b7b/node_modules/next/AGENTS.md
../Humain/Repos/forge/node_modules/.bun/recharts@3.10.0+bcc4fb3ff9402a84/node_modules/recharts/AGENTS.md
../Humain/Repos/forge/AGENTS.md
../Humain/Repos/forge/apps/web/AGENTS.md
../Humain/Repos/forge-stg/node_modules/.bun/cytoscape@3.34.2/node_modules/cytoscape/AGENTS.md
../Humain/Repos/forge-stg/node_modules/.bun/@clickhouse+client@1.23.1/node_modules/@clickhouse/client/skills/clickhouse-js-node-rowbinary/AGENTS.md
../Humain/Repos/forge-stg/node_modules/.bun/@clickhouse+client@1.23.1/node_modules/@clickhouse/client/skills/AGENTS.md
../Humain/Repos/forge-stg/node_modules/.bun/next@16.3.6+d82a1356652d1b7b/node_modules/next/AGENTS.md
../Humain/Repos/forge-stg/node_modules/.bun/recharts@3.10.0+bcc4fb3ff9402a84/node_modules/recharts/AGENTS.md
../Humain/Repos/forge-stg/AGENTS.md
../Humain/Repos/forge-stg/apps/web/AGENTS.md
../Humain/Repos/DeployNow/AGENTS.md
../Humain/experiments/autonomy-ab/runs/_template-check/node_modules/cytoscape/AGENTS.md
../Humain/experiments/autonomy-ab/runs/_template-check/node_modules/recharts/AGENTS.md
../Humain/experiments/autonomy-ab/runs/_template-check/node_modules/@humain/ui/node_modules/recharts/AGENTS.md
../Humain/Projects/Aramco/Digital Experts/AGENTS.md
../Humain/Projects/DeployNow/CI Runner/work/merge/platform-sandbox-cp/agent-runtime/forge-probe/templates/fullstack-hono/node_modules/cytoscape/AGENTS.md
../Humain/Projects/DeployNow/CI Runner/work/merge/platform-sandbox-cp/agent-runtime/forge-probe/templates/fullstack-hono/node_modules/recharts/AGENTS.md
../Humain/Projects/DeployNow/CI Runner/work/merge/platform-sandbox-cp/agent-runtime/forge-probe/templates/fullstack-hono/node_modules/@humain/ui/node_modules/recharts/AGENTS.md
../Humain/Projects/DeployNow/CI Runner/work/merge/AGENTS.md
../Humain/Projects/Slite/deploy/deploynow-gvisor-fix/AGENTS.md
../Humain/Projects/Slite/deploy/deploynow-desktop/AGENTS.md
../Humain/Projects/Slite/deploynow/vendor-src/hermes-agent/AGENTS.md
../Humain/Projects/Slite/deploynow/vendor-src/hermes-agent/apps/desktop/AGENTS.md
../wabil/app/AGENTS.md
../SADN/sadn-frontend/AGENTS.md
../wai-product/node_modules/.pnpm/next@16.3.0_@babel+core@7.29.7_@types+node@20.19.43_react-dom@19.2.8_react@19.2.8__react@19.2.8/node_modules/next/AGENTS.md
../wai-product/AGENTS.md
../wai-product/apps/web/node_modules/.pnpm/next@16.3.0_@babel+core@7.29.7_@types+node@20.19.43_react-dom@19.2.8_react@19.2.8__react@19.2.8/node_modules/next/AGENTS.md
../wai-product/apps/web/AGENTS.md
../agentic-phone/app/AGENTS.md
../agentic-phone/server/node_modules/ts-loader/AGENTS.md
../agentic-phone/nol/templates/AGENTS.md
../agentic-phone/AGENTS.md
../nol/nol/templates/AGENTS.md
../watad/web/node_modules/.pnpm/recharts@3.10.1_@types+react@19.2.17_react-dom@19.2.3_react@19.2.3__react-is@19.2.8_react@19.2.3_redux@5.0.1/node_modules/recharts/AGENTS.md
../watad/web/node_modules/.pnpm/ts-loader@9.6.2_loader-utils@2.0.4_typescript@5.9.3_webpack@5.105.2/node_modules/ts-loader/AGENTS.md
../nurliya/google-maps-scraper/AGENTS.md
../Loom/loom-site/web/node_modules/next/AGENTS.md

hook: PreToolUse
hook: PreToolUse
hook: PreToolUse
hook: PreToolUse
hook: PreToolUse
hook: PreToolUse
hook: PreToolUse Completed
hook: PreToolUse Completed
hook: PreToolUse Completed
hook: PreToolUse Completed
hook: PreToolUse Completed
hook: PreToolUse Completed
exec
/bin/zsh -lc "nl -ba FerryHost/Screen/ScreenStreamer.swift | sed -n '180,290p'" in /Users/hatim/Desktop/ferry
exec
/bin/zsh -lc 'nl -ba FerryHost/Session/CommandRouter.swift' in /Users/hatim/Desktop/ferry
 succeeded in 0ms:
     1	import AppKit
     2	import IOKit.pwr_mgt
     3	import Synchronization
     4	import FerryKit
     5	
     6	/// Carries out phone commands after `ControlSession` has checked permission, lock state and control.
     7	final class CommandRouter: @unchecked Sendable {
     8	    weak var core: HostCore?
     9	    let keepAwake = KeepAwake()
    10	    private let work = DispatchQueue(label: "ferry.host.commands", attributes: .concurrent)
    11	    /// Running Shortcuts by session and request ID (request IDs are only unique within one session).
    12	    private let running = Mutex<[String: Process]>([:])
    13	
    14	    typealias Done = @Sendable (Result<ReplyValue, CommandFailure>) -> Void
    15	
    16	    func run(_ env: CommandEnvelope, for session: ControlSession, done: @escaping Done) {
    17	        guard let core else { return }
    18	        let injector = core.injector
    19	        switch env.command {
    20	        // Media and sound
    21	        case .media(let a):
    22	            injector.queue.async {
    23	                injector.systemKey(a == .playPause ? .play : a == .next ? .next : .previous)
    24	                done(.success(.done))
    25	            }
    26	        case .getVolume:
    27	            done(.success(.volume(Audio.currentVolume())))
    28	        case .setVolume(let v):
    29	            done(Audio.setVolume(v) ? .success(.volume(Audio.currentVolume())) : .failure(noVolume()))
    30	        case .stepVolume(let up):
    31	            let cur = Audio.currentVolume()
    32	            guard let level = cur.level else { done(.failure(noVolume())); return }
    33	            _ = Audio.setVolume(level + (up ? 0.0625 : -0.0625))
    34	            done(.success(.volume(Audio.currentVolume())))
    35	        case .setMuted(let m):
    36	            done(Audio.setMuted(m) ? .success(.volume(Audio.currentVolume())) : .failure(noVolume()))
    37	        case .listOutputDevices:
    38	            done(.success(.outputDevices(Audio.outputDevices())))
    39	        case .setOutputDevice(let id):
    40	            done(Audio.setDefaultOutput(id) ? .success(.volume(Audio.currentVolume())) : .failure(CommandFailure(.failed, "Could not switch to that output.")))
    41	        case .stepBrightness(let up):
    42	            guard SystemInfo.hasBuiltInDisplay else {
    43	                done(.failure(CommandFailure(.unsupported, "Brightness works on the built-in display only. This Mac's screen is not open.")))
    44	                return
    45	            }
    46	            injector.queue.async { injector.systemKey(up ? .brightnessUp : .brightnessDown); done(.success(.done)) }
    47	        case .nowPlaying:
    48	            DispatchQueue.main.async { done(.success(.nowPlaying(NowPlayingReader.read()))) }
    49	
    50	        // Apps
    51	        case .listRunningApps:
    52	            DispatchQueue.main.async { done(.success(.runningApps(Apps.running()))) }
    53	        case .listInstalledApps:
    54	            work.async { done(.success(.installedApps(Apps.installed()))) }
    55	        case .activateApp(let id):
    56	            DispatchQueue.main.async { done(Apps.activate(id) ? .success(.done) : .failure(CommandFailure(.notFound, "That app is not open."))) }
    57	        case .hideApp(let id):
    58	            DispatchQueue.main.async { done(Apps.hide(id) ? .success(.done) : .failure(CommandFailure(.notFound, "That app is not open."))) }
    59	        case .quitApp(let id):
    60	            DispatchQueue.main.async { done(Apps.quit(id, force: false) ? .success(.done) : .failure(CommandFailure(.notFound, "That app is not open."))) }
    61	        case .forceQuitApp(let id):
    62	            DispatchQueue.main.async { done(Apps.quit(id, force: true) ? .success(.done) : .failure(CommandFailure(.notFound, "That app is not open."))) }
    63	        case .launchApp(let id):
    64	            Apps.launch(id) { ok in done(ok ? .success(.done) : .failure(CommandFailure(.notFound, "That app is not installed."))) }
    65	        case .appIcon(let id, let size):
    66	            DispatchQueue.main.async {
    67	                if let png = Apps.icon(id, size: min(max(size, 16), 256)) { done(.success(.icon(png))) }
    68	                else { done(.failure(CommandFailure(.notFound, "No icon."))) }
    69	            }
    70	        case .openURL(let s):
    71	            guard let url = URL(string: s), let scheme = url.scheme?.lowercased(), ["http", "https"].contains(scheme) else {
    72	                done(.failure(CommandFailure(.notPermitted, "Only web links open from the phone.")))
    73	                return
    74	            }
    75	            DispatchQueue.main.async { NSWorkspace.shared.open(url); done(.success(.done)) }
    76	
    77	        // System
    78	        case .power(let a):
    79	            power(a, done: done)
    80	        case .keepAwake(let on):
    81	            keepAwake.set(on, reason: "phone:\(session.phone.id)")
    82	            done(.success(.systemStatus(status())))
    83	        case .systemStatus:
    84	            done(.success(.systemStatus(status())))
    85	
    86	        // Shortcuts
    87	        case .listShortcuts:
    88	            work.async { [self] in done(listShortcuts()) }
    89	        case .runShortcut(let id, let input):
    90	            // Keyed by the session's random 128-bit ID, which no other session shares or reuses.
    91	            let key = "\(session.sessionToken.base64EncodedString()):\(env.id)"
    92	            work.async { [self] in done(runShortcut(id, input: input, key: key)) }
    93	        case .cancel(let requestID):
    94	            let key = "\(session.sessionToken.base64EncodedString()):\(requestID)"
    95	            running.withLock { $0[key]?.terminate() }
    96	            done(.success(.done))
    97	
    98	        // Clipboard
    99	        case .pasteToMac(let item):
   100	            DispatchQueue.main.async { Clipboard.write(item); done(.success(.done)) }
   101	        case .copyFromMac:
   102	            DispatchQueue.main.async { done(.success(.clipboard(Clipboard.read()))) }
   103	
   104	        case .keyboardClosed, .setPasteApps:
   105	            done(.success(.done))
   106	        case .openBulk:
   107	            done(.failure(CommandFailure(.failed, "Handled by the session.")))
   108	        case .startScreen, .updateScreen, .stopScreen, .requestKeyframe:
   109	            done(.failure(CommandFailure(.unsupported, "Screen arrives in a later build.")))
   110	        case .takeOver:
   111	            done(.success(.done))
   112	        }
   113	    }
   114	
   115	    private func noVolume() -> CommandFailure {
   116	        CommandFailure(.unsupported, "\(Audio.currentVolume().deviceName) has no volume control on the Mac. Use the device's own controls.")
   117	    }
   118	
   119	    func status() -> SystemStatus {
   120	        let b = SystemInfo.battery()
   121	        return SystemStatus(batteryPercent: b?.percent, charging: b?.charging, onPower: SystemInfo.onPower,
   122	                            keepingAwake: keepAwake.isOn, osVersion: SystemInfo.osVersion, model: SystemInfo.model)
   123	    }
   124	
   125	    // MARK: Power (PRD SYS-1 to SYS-3)
   126	
   127	    private func power(_ a: PowerAction, done: @escaping Done) {
   128	        guard let core else { return }
   129	        switch a {
   130	        case .lock:
   131	            core.injector.queue.async { core.injector.lockScreen() }
   132	            // Report success only once the session reads as locked.
   133	            work.asyncAfter(deadline: .now() + 1.5) {
   134	                done(SessionStateMonitor.readLocked() ? .success(.done) : .failure(CommandFailure(.failed, "The Mac did not lock. Its lock shortcut may be changed or turned off.")))
   135	            }
   136	        case .displayOff:
   137	            work.async { done(CommandRouter.exec("/usr/bin/pmset", ["displaysleepnow"]) == 0 ? .success(.done) : .failure(CommandFailure(.failed, "Could not turn the display off."))) }
   138	        case .sleep:
   139	            work.asyncAfter(deadline: .now() + 0.3) {
   140	                let port = IOPMFindPowerManagement(mach_port_t(MACH_PORT_NULL))
   141	                let r = IOPMSleepSystem(port)
   142	                IOServiceClose(port)
   143	                done(r == kIOReturnSuccess ? .success(.done) : .failure(CommandFailure(.failed, "The Mac refused to sleep.")))
   144	            }
   145	        case .restart, .shutDown:
   146	            let verb = a == .restart ? "restart" : "shut down"
   147	            DispatchQueue.main.async {
   148	                let script = NSAppleScript(source: "tell application \"System Events\" to \(verb)")
   149	                var error: NSDictionary?
   150	                script?.executeAndReturnError(&error)
   151	                if let error {
   152	                    done(.failure(CommandFailure(.permissionMissing, "The Mac did not \(verb): \(error[NSAppleScript.errorMessage] ?? "Automation is not allowed"). An open document may also be waiting at the Mac.")))
   153	                } else {
   154	                    done(.success(.done))
   155	                }
   156	            }
   157	        }
   158	    }
   159	
   160	    // MARK: Shortcuts (PRD SC-1)
   161	
   162	    private func listShortcuts() -> Result<ReplyValue, CommandFailure> {
   163	        let (code, out) = CommandRouter.run("/usr/bin/shortcuts", ["list", "--show-identifiers"], timeout: 20)
   164	        guard code == 0 else { return .failure(CommandFailure(.failed, "Could not read the Shortcuts library.")) }
   165	        let list = out.split(separator: "\n").compactMap { line -> ShortcutInfo? in
   166	            let s = String(line)
   167	            guard s.hasSuffix(")"), let open = s.range(of: " (", options: .backwards) else { return nil }
   168	            let id = String(s[open.upperBound..<s.index(before: s.endIndex)])
   169	            return ShortcutInfo(id: id, name: String(s[..<open.lowerBound]))
   170	        }
   171	        return .success(.shortcuts(list))
   172	    }
   173	
   174	    private func runShortcut(_ id: String, input: String?, key: String) -> Result<ReplyValue, CommandFailure> {
   175	        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("ferry-shortcut-\(UUID().uuidString)")
   176	        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
   177	        defer { try? FileManager.default.removeItem(at: dir) }
   178	        var args = ["run", id, "--output-path", dir.appendingPathComponent("out.txt").path, "--output-type", "public.plain-text"]
   179	        if let input {
   180	            let inURL = dir.appendingPathComponent("in.txt")
   181	            try? Data(String(input.prefix(100_000)).utf8).write(to: inURL)
   182	            args += ["--input-path", inURL.path]
   183	        }
   184	        let (code, _) = CommandRouter.run("/usr/bin/shortcuts", args, timeout: 60, register: { [weak self] p in
   185	            self?.running.withLock { $0[key] = p }
   186	        })
   187	        running.withLock { $0[key] = nil }
   188	        if code == -2 { return .failure(CommandFailure(.timedOut, "The shortcut took longer than 60 seconds. It may be waiting for an answer on the Mac.")) }
   189	        if code == 15 || code == -15 { return .failure(CommandFailure(.cancelled, "Stopped.")) }
   190	        guard code == 0 else { return .failure(CommandFailure(.failed, "The shortcut stopped with an error.")) }
   191	        let out = (try? String(contentsOf: dir.appendingPathComponent("out.txt"), encoding: .utf8)) ?? ""
   192	        return .success(.shortcutOutput(String(out.prefix(20_000))))
   193	    }
   194	
   195	    // MARK: Processes
   196	
   197	    @discardableResult
   198	    static func exec(_ path: String, _ args: [String]) -> Int32 { run(path, args, timeout: 10).0 }
   199	
   200	    /// Runs a tool with an argument array (never a shell string). Returns (-2, "") on timeout.
   201	    static func run(_ path: String, _ args: [String], timeout: TimeInterval,
   202	                    register: ((Process) -> Void)? = nil) -> (Int32, String) {
   203	        let p = Process()
   204	        p.executableURL = URL(fileURLWithPath: path)
   205	        p.arguments = args
   206	        let pipe = Pipe()
   207	        p.standardOutput = pipe
   208	        p.standardError = Pipe()
   209	        do { try p.run() } catch { return (-1, "") }
   210	        register?(p)
   211	        let deadline = Date().addingTimeInterval(timeout)
   212	        var data = Data()
   213	        let reader = DispatchQueue(label: "ferry.proc.read")
   214	        let group = DispatchGroup()
   215	        group.enter()
   216	        let box = DataBox()
   217	        reader.async {
   218	            box.data = pipe.fileHandleForReading.readDataToEndOfFile()
   219	            group.leave()
   220	        }
   221	        while p.isRunning, Date() < deadline { usleep(20_000) }
   222	        if p.isRunning {
   223	            p.terminate()
   224	            _ = group.wait(timeout: .now() + 1)
   225	            return (-2, "")
   226	        }
   227	        _ = group.wait(timeout: .now() + 2)
   228	        data = box.data
   229	        return (p.terminationStatus, String(decoding: data, as: UTF8.self))
   230	    }
   231	}
   232	
   233	private final class DataBox: @unchecked Sendable { var data = Data() }

 succeeded in 0ms:
   180	
   181	    private func makeEncoder(size: CGSize, quality: ScreenRequest.Quality) throws {
   182	        if let e = encoder { VTCompressionSessionInvalidate(e) }
   183	        encoder = nil
   184	        outputSize = size
   185	        let spec: [CFString: Any] = [
   186	            kVTVideoEncoderSpecification_EnableLowLatencyRateControl: true,
   187	            kVTVideoEncoderSpecification_RequireHardwareAcceleratedVideoEncoder: true,
   188	        ]
   189	        for (c, type) in [(VideoFrame.Codec.hevc, kCMVideoCodecType_HEVC), (.h264, kCMVideoCodecType_H264)] {
   190	            var session: VTCompressionSession?
   191	            let status = VTCompressionSessionCreate(allocator: nil, width: Int32(size.width), height: Int32(size.height), codecType: type,
   192	                                                    encoderSpecification: spec as CFDictionary, imageBufferAttributes: nil,
   193	                                                    compressedDataAllocator: nil, outputCallback: nil, refcon: nil, compressionSessionOut: &session)
   194	            guard status == noErr, let s = session else { continue }
   195	            let bitrate: Int = switch quality {
   196	            case .saver: 3_000_000
   197	            case .sharp: 12_000_000
   198	            case .balanced, .automatic: 8_000_000
   199	            }
   200	            let props: [CFString: Any] = [
   201	                kVTCompressionPropertyKey_RealTime: true,
   202	                kVTCompressionPropertyKey_AllowFrameReordering: false,
   203	                kVTCompressionPropertyKey_ProfileLevel: c == .hevc ? kVTProfileLevel_HEVC_Main_AutoLevel : kVTProfileLevel_H264_High_AutoLevel,
   204	                kVTCompressionPropertyKey_AverageBitRate: bitrate,
   205	                kVTCompressionPropertyKey_ExpectedFrameRate: 60,
   206	                kVTCompressionPropertyKey_MaxKeyFrameInterval: 100_000,
   207	                kVTCompressionPropertyKey_ColorPrimaries: kCVImageBufferColorPrimaries_ITU_R_709_2,
   208	                kVTCompressionPropertyKey_TransferFunction: kCVImageBufferTransferFunction_ITU_R_709_2,
   209	                kVTCompressionPropertyKey_YCbCrMatrix: kCVImageBufferYCbCrMatrix_ITU_R_709_2,
   210	            ]
   211	            for (k, v) in props { VTSessionSetProperty(s, key: k, value: v as CFTypeRef) }
   212	            VTCompressionSessionPrepareToEncodeFrames(s)
   213	            encoder = s
   214	            codec = c
   215	            return
   216	        }
   217	        throw NSError(domain: "Ferry", code: 2, userInfo: [NSLocalizedDescriptionKey: "No hardware video encoder"])
   218	    }
   219	
   220	    // MARK: Frames
   221	
   222	    func stream(_ stream: SCStream, didOutputSampleBuffer sample: CMSampleBuffer, of type: SCStreamOutputType) {
   223	        guard type == .screen, !stopped, stream === self.stream, let encoder, sample.isValid,
   224	              let attachments = CMSampleBufferGetSampleAttachmentsArray(sample, createIfNecessary: false) as? [[SCStreamFrameInfo: Any]],
   225	              let info = attachments.first,
   226	              let statusRaw = info[.status] as? Int, SCFrameStatus(rawValue: statusRaw) == .complete,
   227	              let pixels = CMSampleBufferGetImageBuffer(sample) else { return }
   228	        // Drop before encoding while the phone has not shown the last two frames. They never age out; a phone
   229	        // that stops acknowledging for 3 s ends the stream instead of letting frames pile up.
   230	        let now = ProcessInfo.processInfo.systemUptime
   231	        if let oldest = inFlight.values.min(), now - oldest > 3 {
   232	            stopped = true
   233	            generation.withLock { $0 &+= 1 }
   234	            onError("The phone stopped showing the screen. Open Screen again.")
   235	            onEnded()
   236	            return
   237	        }
   238	        if inFlight.count >= 2 { return }
   239	
   240	        let pts = CMSampleBufferGetPresentationTimeStamp(sample)
   241	        let captureNs = UInt64(max(0, CMTimeGetSeconds(pts)) * 1e9)
   242	        let cursor = cursorPosition()
   243	        // The region this frame actually shows: ScreenCaptureKit applies a new source rect a few frames late.
   244	        let frameRegion = shownRegion(info) ?? region
   245	        let regionChanged = lastSentRegion.map { ScreenStreamer.differs($0, frameRegion) } ?? true
   246	        let key = forceKeyframe || regionChanged
   247	        forceKeyframe = false
   248	        lastSentRegion = frameRegion
   249	        number &+= 1
   250	        let n = number
   251	        let display = displayID, size = outputSize, c = codec
   252	        let gen = generation.withLock { $0 }
   253	        inFlight[n] = now
   254	        let props: CFDictionary? = key ? [kVTEncodeFrameOptionKey_ForceKeyFrame: true] as CFDictionary : nil
   255	        VTCompressionSessionEncodeFrame(encoder, imageBuffer: pixels, presentationTimeStamp: pts, duration: .invalid,
   256	                                        frameProperties: props, infoFlagsOut: nil) { [weak self] status, _, encoded in
   257	            guard let self, self.generation.withLock({ $0 }) == gen else { return }
   258	            guard status == noErr, let encoded, let frame = ScreenStreamer.frame(
   259	                from: encoded, number: n, codec: c, captureTime: captureNs, display: display, region: frameRegion,
   260	                size: size, cursor: cursor) else {
   261	                self.queue.async { self.inFlight[n] = nil; self.forceKeyframe = true }
   262	                return
   263	            }
   264	            self.send(frame)
   265	        }
   266	    }
   267	
   268	    func stream(_ stream: SCStream, didStopWithError error: Error) {
   269	        // Only the live capture's failure matters; a replaced one stopping is expected.
   270	        queue.async { [self] in
   271	            guard stream === self.stream, !stopped else { return }
   272	            onError("The screen stopped: \(error.localizedDescription)")
   273	        }
   274	    }
   275	
   276	    /// The captured rectangle from the frame's own info, normalised to the display.
   277	    private func shownRegion(_ info: [SCStreamFrameInfo: Any]) -> NormalizedRect? {
   278	        guard let dict = info[.screenRect] as? NSDictionary, let r = CGRect(dictionaryRepresentation: dict as CFDictionary),
   279	              displayBounds.width > 0, displayBounds.height > 0 else { return nil }
   280	        var local = r
   281	        if !displayBounds.contains(CGPoint(x: r.midX, y: r.midY)), r.maxX <= displayBounds.width + 1 { local = r } else {
   282	            local = r.offsetBy(dx: -displayBounds.minX, dy: -displayBounds.minY)
   283	        }
   284	        let x = min(max(local.minX / displayBounds.width, 0), 1), y = min(max(local.minY / displayBounds.height, 0), 1)
   285	        let w = min(max(local.width / displayBounds.width, 0.01), 1 - x), h = min(max(local.height / displayBounds.height, 0.01), 1 - y)
   286	        return NormalizedRect(x: x, y: y, width: w, height: h)
   287	    }
   288	
   289	    private static func differs(_ a: NormalizedRect, _ b: NormalizedRect) -> Bool {
   290	        abs(a.x - b.x) > 0.02 || abs(a.y - b.y) > 0.02 || abs(a.width - b.width) > 0.02 || abs(a.height - b.height) > 0.02

exec
/bin/zsh -lc "nl -ba FerryHost/Screen/ScreenStreamer.swift | sed -n '1,180p'" in /Users/hatim/Desktop/ferry
exec
/bin/zsh -lc "nl -ba FerryHost/Session/ControlSession.swift | sed -n '1,78p'" in /Users/hatim/Desktop/ferry
 succeeded in 0ms:
     1	import AppKit
     2	import CoreMedia
     3	import Synchronization
     4	import ScreenCaptureKit
     5	import VideoToolbox
     6	import FerryKit
     7	
     8	/// Captures a display and encodes it for the phone (PRD 6.5), following the screen spike (docs/spikes/screen.md):
     9	/// HEVC with low-latency rate control on the hardware encoder (H.264 as the fallback), keyframes only at the
    10	/// start, on request and on zoom jumps, parameter sets with every keyframe, and at most two frames in flight,
    11	/// dropping before encoding when the phone falls behind.
    12	final class ScreenStreamer: NSObject, SCStreamOutput, SCStreamDelegate, @unchecked Sendable {
    13	    let queue = DispatchQueue(label: "ferry.host.screen", qos: .userInteractive)
    14	    private var stream: SCStream?
    15	    private var encoder: VTCompressionSession?
    16	    private var codec: VideoFrame.Codec = .hevc
    17	    private var request: ScreenRequest
    18	    private var displayID: CGDirectDisplayID = 0
    19	    private var displayBounds: CGRect = .zero
    20	    private var region = NormalizedRect(x: 0, y: 0, width: 1, height: 1)
    21	    private var outputSize = CGSize(width: 1920, height: 1080)
    22	    private var forceKeyframe = true
    23	    private var inFlight: [UInt32: TimeInterval] = [:]
    24	    private var number: UInt32 = 0
    25	    private var stopped = false
    26	    /// The region of the last frame sent; a frame showing a different region is sent as a keyframe.
    27	    private var lastSentRegion: NormalizedRect?
    28	    /// Lifecycle calls (start, update, stop) run one after another, never interleaved.
    29	    private let chainLock = NSLock()
    30	    private var chain: Task<Void, Never>?
    31	    /// Bumped whenever the capture is replaced or stopped. An encoded frame from an older capture is never
    32	    /// sent, so no frame of one display goes out labelled as another. A mutex: the encoder's callback runs on
    33	    /// its own thread and must not wait on `queue`, which waits on the encoder when it invalidates it.
    34	    private let generation = Mutex<UInt64>(0)
    35	    private let send: @Sendable (VideoFrame) -> Void
    36	    private let onError: @Sendable (String) -> Void
    37	    /// Called when the streamer ends itself (the phone stopped acknowledging), so the session stops it and
    38	    /// closes the video channel through the usual path.
    39	    private let onEnded: @Sendable () -> Void
    40	
    41	    init(request: ScreenRequest, send: @escaping @Sendable (VideoFrame) -> Void, onError: @escaping @Sendable (String) -> Void,
    42	         onEnded: @escaping @Sendable () -> Void = {}) {
    43	        self.request = request
    44	        self.send = send
    45	        self.onError = onError
    46	        self.onEnded = onEnded
    47	    }
    48	
    49	    // MARK: Control
    50	
    51	    /// Runs lifecycle work strictly in call order.
    52	    private func enqueue(_ work: @escaping @Sendable () async -> Void) {
    53	        chainLock.lock()
    54	        let previous = chain
    55	        chain = Task {
    56	            await previous?.value
    57	            await work()
    58	        }
    59	        chainLock.unlock()
    60	    }
    61	
    62	    private var isStopped: Bool { queue.sync { stopped } }
    63	
    64	    func start() async {
    65	        let r = queue.sync { request }
    66	        enqueue { [self] in
    67	            do {
    68	                try await configure(r, restart: true)
    69	            } catch {
    70	                if !isStopped { onError("The screen could not start: \(error.localizedDescription). Check Screen Recording for Ferry Host in System Settings.") }
    71	            }
    72	        }
    73	    }
    74	
    75	    func update(_ r: ScreenRequest) async {
    76	        enqueue { [self] in
    77	            guard !isStopped else { return }
    78	            let old = queue.sync { request }
    79	            let rebuild = r.display != old.display || r.maxWidth != old.maxWidth || r.maxHeight != old.maxHeight || r.quality != old.quality
    80	            do {
    81	                try await configure(r, restart: rebuild)
    82	            } catch {
    83	                if !isStopped { onError("The screen could not change: \(error.localizedDescription)") }
    84	            }
    85	        }
    86	    }
    87	
    88	    func requestKeyframe() { queue.async { self.forceKeyframe = true } }
    89	
    90	    func ack(_ n: UInt32) { queue.async { self.inFlight[n] = nil } }
    91	
    92	    func stop() {
    93	        queue.sync { stopped = true }
    94	        generation.withLock { $0 &+= 1 }
    95	        enqueue { [self] in
    96	            let s: SCStream? = queue.sync {
    97	                let s = stream
    98	                stream = nil
    99	                if let e = encoder { VTCompressionSessionInvalidate(e) }
   100	                encoder = nil
   101	                return s
   102	            }
   103	            try? await s?.stopCapture()
   104	        }
   105	    }
   106	
   107	    // MARK: Setup
   108	
   109	    private func configure(_ r: ScreenRequest, restart: Bool) async throws {
   110	        let content = try await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: true)
   111	        guard let display = content.displays.first(where: { $0.displayID == r.display }) ?? content.displays.first else {
   112	            throw NSError(domain: "Ferry", code: 1, userInfo: [NSLocalizedDescriptionKey: "No display to capture"])
   113	        }
   114	        let bounds = CGDisplayBounds(display.displayID)
   115	        let reg = r.region ?? NormalizedRect(x: 0, y: 0, width: 1, height: 1)
   116	        let source = CGRect(x: reg.x * bounds.width, y: reg.y * bounds.height, width: reg.width * bounds.width, height: reg.height * bounds.height)
   117	        let size = ScreenStreamer.outputSize(region: source.size, request: r)
   118	        let config = SCStreamConfiguration()
   119	        config.width = Int(size.width)
   120	        config.height = Int(size.height)
   121	        config.pixelFormat = kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange
   122	        config.minimumFrameInterval = CMTime(value: 1, timescale: 60)
   123	        config.queueDepth = 3
   124	        config.showsCursor = true
   125	        config.sourceRect = source
   126	        config.colorSpaceName = CGColorSpace.itur_709
   127	
   128	        guard !isStopped else { return }
   129	        let current = queue.sync { stream }
   130	        if restart || current == nil {
   131	            // The old capture is detached and stopped before the display changes, so none of its frames can be
   132	            // labelled with the new display.
   133	            if let old = current {
   134	                queue.sync { stream = nil }
   135	                generation.withLock { $0 &+= 1 }
   136	                try? await old.stopCapture()
   137	            }
   138	            guard !isStopped else { return }
   139	            queue.sync {
   140	                displayID = display.displayID
   141	                displayBounds = bounds
   142	                region = reg
   143	                request = r
   144	            }
   145	            let filter = SCContentFilter(display: display, excludingWindows: [])
   146	            let s = SCStream(filter: filter, configuration: config, delegate: self)
   147	            try s.addStreamOutput(self, type: .screen, sampleHandlerQueue: queue)
   148	            try queue.sync {
   149	                try makeEncoder(size: size, quality: r.quality)
   150	                stream = s
   151	                forceKeyframe = true
   152	                lastSentRegion = nil
   153	            }
   154	            try await s.startCapture()
   155	            // Stopped while starting: do not leave a capture running that nobody tracks.
   156	            if isStopped { try? await s.stopCapture() }
   157	        } else {
   158	            // Same display: the region each frame shows comes from the frame itself.
   159	            queue.sync {
   160	                region = reg
   161	                request = r
   162	            }
   163	            try await current?.updateConfiguration(config)
   164	        }
   165	    }
   166	
   167	    static func outputSize(region: CGSize, request r: ScreenRequest) -> CGSize {
   168	        let cap: CGSize = switch r.quality {
   169	        case .saver: CGSize(width: 1280, height: 720)
   170	        case .sharp: CGSize(width: 2560, height: 1440)
   171	        case .balanced, .automatic: CGSize(width: 1920, height: 1080)
   172	        }
   173	        let maxW = min(CGFloat(max(r.maxWidth, 320)), cap.width), maxH = min(CGFloat(max(r.maxHeight, 240)), cap.height)
   174	        let aspect = region.width / max(region.height, 1)
   175	        var w = maxW, h = maxW / aspect
   176	        if h > maxH { h = maxH; w = maxH * aspect }
   177	        func even(_ v: CGFloat) -> CGFloat { CGFloat(Int(v) & ~1) }
   178	        return CGSize(width: max(even(w), 64), height: max(even(h), 64))
   179	    }
   180	

 succeeded in 0ms:
     1	import AppKit
     2	import Synchronization
     3	import FerryKit
     4	
     5	/// One phone's control channel: hello and welcome, hot input, commands, events, heartbeats (PRD 6.2, 6.3).
     6	final class ControlSession: @unchecked Sendable {
     7	    enum Ending: Sendable { case goodbye(Goodbye), silent }
     8	
     9	    let phone: PairedPhone
    10	    let address: String
    11	    private unowned let core: HostCore
    12	    private let channel: SecureChannel
    13	    private let queue = DispatchQueue(label: "ferry.host.session")
    14	    private var helloReceived = false
    15	    private(set) var oneShot = false
    16	    /// A one-shot gets exactly one command; set before that command is routed, so pipelined ones never run.
    17	    private var oneShotUsed = false
    18	    /// Read by the core's deadline timer: a mutex, never a sync onto this session's queue (that could deadlock).
    19	    private let helloFlag = Mutex(false)
    20	    var hasHello: Bool { helloFlag.withLock { $0 } }
    21	    /// The highest state-changing request ID run so far; the phone's IDs only grow, so anything at or below it
    22	    /// is a duplicate however long ago it ran (PRD CONN-9).
    23	    private var lastStateID: UInt32 = 0
    24	    private var pasteApps: Set<String> = []
    25	    /// Request IDs this session already ran, with their replies (PRD CONN-9).
    26	    private var completed: [UInt32: Result<ReplyValue, CommandFailure>] = [:]
    27	    private var inFlightIDs: Set<UInt32> = []
    28	    /// Modifiers held with each pressed key and button, so a re-press after a stall keeps them.
    29	    private var heldMods: [String: ModifierKeys] = [:]
    30	    private var permissions: Permissions
    31	    private var active = false
    32	    private var isLockedState = false
    33	    private var held = HeldInput()
    34	    private var watch = HeartbeatWatch(now: ProcessInfo.processInfo.systemUptime)
    35	    private var timer: DispatchSourceTimer?
    36	    private var historyID: UUID?
    37	    private var ended = false
    38	    private var timings: [InputTiming] = []
    39	    private var lastActivityReport: TimeInterval = 0
    40	    private let sessionID = PairingWindow.randomToken()
    41	    var sessionToken: Data { sessionID }
    42	    private var screen: ScreenStreamer?
    43	    private var video: SecureChannel?
    44	    private var pendingScreen: ScreenRequest?
    45	    private var bulk: SecureChannel?
    46	    /// Behind a mutex so lock and revoke stop file saving the moment they are called, not when the queue
    47	    /// gets to them.
    48	    private let receiver = Mutex<FileReceiver?>(nil)
    49	
    50	    init(core: HostCore, channel: SecureChannel, phone: PairedPhone, address: String) {
    51	        self.core = core
    52	        self.channel = channel
    53	        self.phone = phone
    54	        self.address = address
    55	        self.permissions = phone.permissions
    56	    }
    57	
    58	    func start() {
    59	        channel.attach(
    60	            frames: { [weak self] frame in
    61	                guard let self else { return }
    62	                self.queue.async { self.handle(frame) }
    63	            },
    64	            closed: { [weak self] _ in
    65	                guard let self else { return }
    66	                self.queue.async { self.closed() }
    67	            }
    68	        )
    69	        let t = DispatchSource.makeTimerSource(queue: queue)
    70	        t.schedule(deadline: .now() + 0.1, repeating: 0.1, leeway: .milliseconds(10))
    71	        t.setEventHandler { [weak self] in self?.tick() }
    72	        timer = t
    73	        t.resume()
    74	    }
    75	
    76	    // MARK: Frames
    77	
    78	    private func handle(_ frame: Frame) {

exec
/bin/zsh -lc "rg -n \"ControlSession\\(|attach\\(frames|sessionToken|commands.run|CommandRouter\" FerryHost -g '*.swift'" in /Users/hatim/Desktop/ferry
exec
/bin/zsh -lc "rg -n \"final class SecureChannel|func attach|callbacks|callback|frames:\" FerryKit/Sources/FerryKit/Session/SecureChannel.swift && nl -ba FerryKit/Sources/FerryKit/Session/SecureChannel.swift | sed -n '1,350p'" in /Users/hatim/Desktop/ferry
 succeeded in 0ms:
FerryHost/Session/HostCore.swift:43:    let commands: CommandRouter
FerryHost/Session/HostCore.swift:76:        self.commands = CommandRouter()
FerryHost/Session/HostCore.swift:121:                    case .control?: self.startControlSession(channel: channel, info: info, address: address)
FerryHost/Session/HostCore.swift:165:    private func startControlSession(channel: SecureChannel, info: ChannelInfo, address: String) {
FerryHost/Session/HostCore.swift:167:        let session = ControlSession(core: self, channel: channel, phone: phone, address: address)
FerryHost/Session/HostCore.swift:295:        channel.attach(frames: { [weak self] frame in
FerryHost/Session/HostCore.swift:307:                      let session = entry.session, hello.sessionID == session.sessionToken else {
FerryHost/Session/ControlSession.swift:41:    var sessionToken: Data { sessionID }
FerryHost/Session/ControlSession.swift:315:            core.commands.run(env, for: self) { [weak self] result in
FerryHost/Session/ControlSession.swift:373:            ch.attach(frames: { [weak streamer] frame in
FerryHost/Session/ControlSession.swift:392:            ch.attach(frames: { [weak ch] frame in
FerryHost/Session/CommandRouter.swift:7:final class CommandRouter: @unchecked Sendable {
FerryHost/Session/CommandRouter.swift:91:            let key = "\(session.sessionToken.base64EncodedString()):\(env.id)"
FerryHost/Session/CommandRouter.swift:94:            let key = "\(session.sessionToken.base64EncodedString()):\(requestID)"
FerryHost/Session/CommandRouter.swift:137:            work.async { done(CommandRouter.exec("/usr/bin/pmset", ["displaysleepnow"]) == 0 ? .success(.done) : .failure(CommandFailure(.failed, "Could not turn the display off."))) }
FerryHost/Session/CommandRouter.swift:163:        let (code, out) = CommandRouter.run("/usr/bin/shortcuts", ["list", "--show-identifiers"], timeout: 20)
FerryHost/Session/CommandRouter.swift:184:        let (code, _) = CommandRouter.run("/usr/bin/shortcuts", args, timeout: 60, register: { [weak self] p in

 succeeded in 0ms:
24:/// serial queue; callbacks run on that queue, in order.
25:public final class SecureChannel: @unchecked Sendable {
34:        /// Frames before `attach(frames:closed:)`, if the owner wants them here instead.
181:    public func attach(frames: @escaping @Sendable (Frame) -> Void, closed: @escaping @Sendable (Error?) -> Void) {
     1	import Synchronization
     2	import Foundation
     3	
     4	/// Facts about a finished handshake.
     5	public struct ChannelInfo: Sendable, Equatable {
     6	    /// The Noise handshake hash: channel binding and the source of the pairing match code.
     7	    public var handshakeHash: Data
     8	    /// The other device's long-term public key, as proven by the handshake.
     9	    public var remoteStaticKey: Data
    10	}
    11	
    12	public enum ChannelError: Error, Equatable, Sendable {
    13	    case handshakeTimeout
    14	    case handshakeFailed(String)
    15	    case rejectedPeer
    16	    case notReady
    17	    case closed
    18	    case protocolError(String)
    19	}
    20	
    21	/// A Noise IK channel over a byte link: handshake, then encrypted, framed messages.
    22	///
    23	/// The initiator (the phone) knows the responder's (the Mac's) public key in advance. All state lives on one
    24	/// serial queue; callbacks run on that queue, in order.
    25	public final class SecureChannel: @unchecked Sendable {
    26	    /// The initiator knows its role and the responder's key; the responder learns the role from the first
    27	    /// byte (a cleartext role tag that the prologue then binds, so a changed tag breaks the handshake).
    28	    public enum Side: Sendable { case initiator(role: ChannelRole, remoteStatic: Data), responder(allowed: Set<ChannelRole>) }
    29	
    30	    public struct Handlers: Sendable {
    31	        /// Responder only: decide whether a proven peer key may continue in this role (for example, is it paired?).
    32	        public var authorize: @Sendable (ChannelRole, Data) -> Bool
    33	        public var ready: @Sendable (ChannelInfo) -> Void
    34	        /// Frames before `attach(frames:closed:)`, if the owner wants them here instead.
    35	        public var frame: (@Sendable (Frame) -> Void)?
    36	        public var closed: @Sendable (Error?) -> Void
    37	
    38	        public init(authorize: @escaping @Sendable (ChannelRole, Data) -> Bool = { _, _ in true },
    39	                    ready: @escaping @Sendable (ChannelInfo) -> Void = { _ in },
    40	                    frame: (@Sendable (Frame) -> Void)? = nil,
    41	                    closed: @escaping @Sendable (Error?) -> Void = { _ in }) {
    42	            self.authorize = authorize
    43	            self.ready = ready
    44	            self.frame = frame
    45	            self.closed = closed
    46	        }
    47	    }
    48	
    49	    /// Largest plaintext in one Noise message.
    50	    public static let maxNoisePlaintext = 65_519
    51	
    52	    private let roleBox = Mutex<ChannelRole?>(nil)
    53	    /// The channel's role: known up front for the initiator, from the role tag for the responder.
    54	    public var role: ChannelRole? { roleBox.withLock { $0 } }
    55	    private let link: ByteLink
    56	    private let localStatic: NoiseKeyPair
    57	    private let queue: DispatchQueue
    58	    private let side: Side
    59	    private let handshakeTimeout: TimeInterval
    60	
    61	    private var handshake: NoiseHandshake?
    62	    private var transport: NoiseTransport?
    63	    private var streamDecoder = NoiseStreamDecoder()
    64	    private var frameDecoder = FrameDecoder()
    65	    private var handlers = Handlers()
    66	    private var frameSink: (@Sendable (Frame) -> Void)?
    67	    private var buffered: [Frame] = []
    68	    private var bufferedBytes = 0
    69	    /// Most bytes of frames held for an owner that has not attached yet.
    70	    public static let maxBufferedBytes = 1_048_576
    71	    private var finished = false
    72	    private let infoBox = Mutex<ChannelInfo?>(nil)
    73	    /// Facts about the finished handshake, readable from any thread.
    74	    public var info: ChannelInfo? { infoBox.withLock { $0 } }
    75	
    76	    public init(link: ByteLink, side: Side, localStatic: NoiseKeyPair,
    77	                handshakeTimeout: TimeInterval = 5, label: String = "ferry.channel") throws {
    78	        self.link = link
    79	        self.side = side
    80	        self.localStatic = localStatic
    81	        self.handshakeTimeout = handshakeTimeout
    82	        self.queue = DispatchQueue(label: label)
    83	        if case let .initiator(role, remoteStatic) = side {
    84	            roleBox.withLock { $0 = role }
    85	            handshake = try NoiseHandshake(pattern: .IK, role: .initiator, prologue: role.prologue,
    86	                                           localStatic: localStatic, remoteStatic: remoteStatic)
    87	        }
    88	    }
    89	
    90	    /// One-byte cleartext role tags sent before the handshake.
    91	    static let roleTags: [ChannelRole: UInt8] = [.pair: 1, .control: 2, .video: 3, .bulk: 4]
    92	
    93	    public func start(_ handlers: Handlers) {
    94	        queue.async { [self] in
    95	            if finished {
    96	                handlers.closed(ChannelError.closed)
    97	                return
    98	            }
    99	            self.handlers = handlers
   100	            link.start(
   101	                onReceive: { [weak self] data in
   102	                    guard let self else { return }
   103	                    self.queue.async { self.received(data) }
   104	                },
   105	                onClose: { [weak self] error in
   106	                    guard let self else { return }
   107	                    self.queue.async { self.end(error ?? ChannelError.closed) }
   108	                }
   109	            )
   110	            if case let .initiator(role, _) = side {
   111	                do {
   112	                    let msg1 = try handshake!.writeMessage(payload: Data())
   113	                    var out = Data([SecureChannel.roleTags[role]!])
   114	                    out.append(NoiseFramer.frame(msg1))
   115	                    link.send(out)
   116	                } catch {
   117	                    end(ChannelError.handshakeFailed("\(error)"))
   118	                    return
   119	                }
   120	            }
   121	            queue.asyncAfter(deadline: .now() + handshakeTimeout) { [weak self] in
   122	                guard let self, self.transport == nil, !self.finished else { return }
   123	                self.end(ChannelError.handshakeTimeout)
   124	            }
   125	        }
   126	    }
   127	
   128	    /// Sends a frame, splitting it across Noise messages when it is larger than one.
   129	    public func send(_ frame: Frame) {
   130	        queue.async { [self] in
   131	            guard !finished else { return }
   132	            guard transport != nil else { end(ChannelError.notReady); return }
   133	            if let out = sealed(frame) { link.send(out) }
   134	        }
   135	    }
   136	
   137	    public func close() {
   138	        queue.async { [self] in end(nil) }
   139	    }
   140	
   141	    /// Encodes and seals a frame across as many Noise messages as it needs. Runs on `queue`. A frame over its
   142	    /// type's size limit is refused here, before it can make the other side drop the channel.
   143	    private func sealed(_ frame: Frame) -> Data? {
   144	        guard frame.payload.count <= frame.type.maxPayload else { return nil }
   145	        let bytes = frame.encoded()
   146	        var offset = 0
   147	        do {
   148	            var out = Data()
   149	            while offset < bytes.count {
   150	                let stop = min(offset + SecureChannel.maxNoisePlaintext, bytes.count)
   151	                out.append(NoiseFramer.frame(try transport!.seal(bytes.subdata(in: offset..<stop))))
   152	                offset = stop
   153	            }
   154	            return out
   155	        } catch {
   156	            end(ChannelError.protocolError("seal: \(error)"))
   157	            return nil
   158	        }
   159	    }
   160	
   161	    /// Sends a frame, then closes once it is on its way.
   162	    /// Sends a frame, then closes once its bytes have left (or after 2 s at most), so a final result such as a
   163	    /// pairing decision is never cut off by the close.
   164	    public func send(_ frame: Frame, thenClose: Bool) {
   165	        guard thenClose else { send(frame); return }
   166	        queue.async { [self] in
   167	            guard !finished, transport != nil else { end(nil); return }
   168	            guard let out = sealed(frame) else { return }
   169	            let once = Mutex(false)
   170	            let finish: @Sendable () -> Void = { [weak self] in
   171	                guard once.withLock({ done in defer { done = true }; return !done }), let self else { return }
   172	                self.queue.async { self.end(nil) }
   173	            }
   174	            link.send(out, completion: finish)
   175	            queue.asyncAfter(deadline: .now() + 2, execute: finish)
   176	        }
   177	    }
   178	
   179	    /// Routes frames (and the close) to a new owner. Frames that arrived before this call are delivered first,
   180	    /// so a hello sent right after the handshake is never lost.
   181	    public func attach(frames: @escaping @Sendable (Frame) -> Void, closed: @escaping @Sendable (Error?) -> Void) {
   182	        queue.async { [self] in
   183	            handlers.closed = closed
   184	            frameSink = frames
   185	            let early = buffered
   186	            buffered = []
   187	            bufferedBytes = 0
   188	            early.forEach(frames)
   189	            if finished { closed(ChannelError.closed) }
   190	        }
   191	    }
   192	
   193	    private func received(_ data: Data) {
   194	        guard !finished else { return }
   195	        var data = data
   196	        if handshake == nil, transport == nil, case let .responder(allowed) = side {
   197	            // The first byte names the role; build the handshake with that role's prologue.
   198	            guard let tag = data.first,
   199	                  let role = SecureChannel.roleTags.first(where: { $0.value == tag })?.key,
   200	                  allowed.contains(role) else {
   201	                end(ChannelError.rejectedPeer)
   202	                return
   203	            }
   204	            data = data.dropFirst()
   205	            roleBox.withLock { $0 = role }
   206	            do {
   207	                handshake = try NoiseHandshake(pattern: .IK, role: .responder, prologue: role.prologue,
   208	                                               localStatic: localStatic, remoteStatic: nil)
   209	            } catch {
   210	                end(ChannelError.handshakeFailed("\(error)"))
   211	                return
   212	            }
   213	            if data.isEmpty { return }
   214	        }
   215	        let messages: [Data]
   216	        do {
   217	            messages = try streamDecoder.append(Data(data))
   218	        } catch {
   219	            end(ChannelError.protocolError("stream: \(error)"))
   220	            return
   221	        }
   222	        for message in messages {
   223	            guard !finished else { return }
   224	            if transport == nil {
   225	                handshakeMessage(message)
   226	            } else {
   227	                transportMessage(message)
   228	            }
   229	        }
   230	    }
   231	
   232	    private func handshakeMessage(_ message: Data) {
   233	        guard let hs = handshake else { return }
   234	        do {
   235	            _ = try hs.readMessage(message)
   236	            if case .responder = side {
   237	                guard let peer = hs.remoteStaticKey, let role, handlers.authorize(role, peer) else {
   238	                    handshake = hs
   239	                    end(ChannelError.rejectedPeer)
   240	                    return
   241	                }
   242	                let msg2 = try hs.writeMessage(payload: Data())
   243	                link.send(NoiseFramer.frame(msg2))
   244	            }
   245	            guard hs.isComplete, let peer = hs.remoteStaticKey else {
   246	                handshake = hs
   247	                end(ChannelError.handshakeFailed("incomplete"))
   248	                return
   249	            }
   250	            let hash = hs.handshakeHash
   251	            transport = try hs.finish()
   252	            handshake = nil
   253	            let info = ChannelInfo(handshakeHash: hash, remoteStaticKey: peer)
   254	            infoBox.withLock { $0 = info }
   255	            handlers.ready(info)
   256	        } catch {
   257	            end(ChannelError.handshakeFailed("\(error)"))
   258	        }
   259	    }
   260	
   261	    private func transportMessage(_ message: Data) {
   262	        do {
   263	            let plain = try transport!.open(message)
   264	            for frame in try frameDecoder.append(plain) {
   265	                // The attached sink gets every frame; until it exists, frames wait in a buffer capped by bytes.
   266	                // A start handler, when given, also sees each frame as it arrives (the apps pass none).
   267	                if let frameSink {
   268	                    frameSink(frame)
   269	                } else if bufferedBytes + frame.payload.count <= SecureChannel.maxBufferedBytes {
   270	                    buffered.append(frame)
   271	                    bufferedBytes += frame.payload.count
   272	                } else {
   273	                    end(ChannelError.protocolError("too much before attach"))
   274	                    return
   275	                }
   276	                handlers.frame?(frame)
   277	                if finished { return }
   278	            }
   279	        } catch {
   280	            end(ChannelError.protocolError("\(error)"))
   281	        }
   282	    }
   283	
   284	    private func end(_ error: Error?) {
   285	        guard !finished else { return }
   286	        finished = true
   287	        transport = nil
   288	        handshake = nil
   289	        link.close()
   290	        handlers.closed(error)
   291	        handlers = Handlers()
   292	    }
   293	}
   294	
   295	extension SecureChannel {
   296	    /// Encodes a JSON frame and sends it.
   297	    public func send<T: Encodable>(_ type: FrameType, json value: T) {
   298	        do {
   299	            send(Frame(type, try WireJSON.encode(value)))
   300	        } catch {
   301	            close()
   302	        }
   303	    }
   304	}

hook: PreToolUse
hook: PreToolUse
hook: PreToolUse
hook: PreToolUse
hook: PreToolUse
hook: PreToolUse Completed
hook: PreToolUse Completed
hook: PreToolUse Completed
hook: PreToolUse Completed
hook: PreToolUse Completed
exec
/bin/zsh -lc 'rg -n "SWIFT_VERSION|SWIFT_STRICT_CONCURRENCY|MACOSX_DEPLOYMENT_TARGET|IPHONEOS_DEPLOYMENT_TARGET" Ferry.xcodeproj FerryHost.xcodeproj project.yml Package.swift FerryKit/Package.swift 2>/dev/null' in /Users/hatim/Desktop/ferry
 exited 2 in 0ms:
project.yml:11:    SWIFT_VERSION: "6.0"
project.yml:12:    SWIFT_STRICT_CONCURRENCY: complete
Ferry.xcodeproj/project.pbxproj:718:				IPHONEOS_DEPLOYMENT_TARGET = 18.0;
Ferry.xcodeproj/project.pbxproj:720:				MACOSX_DEPLOYMENT_TARGET = 15.0;
Ferry.xcodeproj/project.pbxproj:728:				SWIFT_STRICT_CONCURRENCY = complete;
Ferry.xcodeproj/project.pbxproj:729:				SWIFT_VERSION = 6.0;
Ferry.xcodeproj/project.pbxproj:789:				IPHONEOS_DEPLOYMENT_TARGET = 18.0;
Ferry.xcodeproj/project.pbxproj:791:				MACOSX_DEPLOYMENT_TARGET = 15.0;
Ferry.xcodeproj/project.pbxproj:800:				SWIFT_STRICT_CONCURRENCY = complete;
Ferry.xcodeproj/project.pbxproj:801:				SWIFT_VERSION = 6.0;

exec
/bin/zsh -lc "rg -n \"static let max(FileBytes|Controls)|maxComboKeys|maxSequenceSteps|func decode\\(\" FerryKit/Sources/FerryKit/Layout -g '*.swift'" in /Users/hatim/Desktop/ferry
 succeeded in 0ms:
FerryKit/Sources/FerryKit/Layout/Layout.swift:14:    public static let maxControls = 64
FerryKit/Sources/FerryKit/Layout/Layout.swift:15:    public static let maxFileBytes = 512 * 1024
FerryKit/Sources/FerryKit/Layout/Layout.swift:244:    public static func decode(_ data: Data) throws(LayoutFileError) -> Layout {
FerryKit/Sources/FerryKit/Layout/ControlAction.swift:84:    public static let maxComboKeys = 6
FerryKit/Sources/FerryKit/Layout/ControlAction.swift:85:    public static let maxSequenceSteps = 32
FerryKit/Sources/FerryKit/Layout/ControlAction.swift:121:            return .combo(Array(codes.filter { seen.insert($0).inserted }.prefix(Self.maxComboKeys)))
FerryKit/Sources/FerryKit/Layout/ControlAction.swift:123:            return .sequence(steps.prefix(Self.maxSequenceSteps).map {
FerryKit/Sources/FerryKit/Layout/ControlAction.swift:139:        case .combo: self = .combo(try c.decodeArray(UInt16.self, forKey: .codes, max: Self.maxComboKeys * 4, overflow: .keepFirst))
FerryKit/Sources/FerryKit/Layout/ControlAction.swift:140:        case .sequence: self = .sequence(try c.decodeArray(SequenceStep.self, forKey: .steps, max: Self.maxSequenceSteps, overflow: .keepFirst))

exec
/bin/zsh -lc "find . -maxdepth 3 -type f \\( -name '*.xcodeproj' -o -name Package.swift -o -name project.yml \\) -print" in /Users/hatim/Desktop/ferry
 succeeded in 0ms:
./project.yml
./FerryKit/Package.swift

exec
/bin/zsh -lc "rg -n \"updatePermissions\\(\" FerryHost -g '*.swift' && nl -ba FerryHost/Session/HostCore.swift | sed -n '190,250p'" in /Users/hatim/Desktop/ferry
 succeeded in 0ms:
FerryHost/Session/HostCore.swift:392:            for s in controls.values where s.phone.id == phoneID { s.updatePermissions(phone.permissions) }
FerryHost/Session/ControlSession.swift:427:    func updatePermissions(_ p: Permissions) {
   190	        trust.update(id: session.phone.id) { $0.lastSeen = Date() }
   191	        publishSessions()
   192	        let active = activeID == ObjectIdentifier(session)
   193	        return (active, active ? nil : controls[activeID!]?.phone.name)
   194	    }
   195	
   196	    func takeOver(_ session: ControlSession) {
   197	        queue.async { [self] in
   198	            guard controls[ObjectIdentifier(session)] != nil else { return }
   199	            if let id = activeID, id != ObjectIdentifier(session), let old = controls[id] {
   200	                old.end(.goodbye(Goodbye(.takenOver, "\(session.phone.name) took over.")))
   201	                controls[id] = nil
   202	            }
   203	            activeID = ObjectIdentifier(session)
   204	            publishSessions()
   205	            // The old session's release goes through its queue, then the injector's; activate after both.
   206	            let injector = injector
   207	            DispatchQueue.global().asyncAfter(deadline: .now() + 0.05) {
   208	                injector.queue.async { session.setActive(true, controlledBy: nil) }
   209	            }
   210	        }
   211	    }
   212	
   213	    func isActive(_ session: ControlSession) -> Bool {
   214	        queue.sync { activeID == ObjectIdentifier(session) }
   215	    }
   216	
   217	    func unregister(_ session: ControlSession) {
   218	        queue.async { [self] in
   219	            let id = ObjectIdentifier(session)
   220	            controls[id] = nil
   221	            if activeID == id {
   222	                activeID = nil
   223	                // Hand control to another connected phone, if any, as standby promoted.
   224	                if let (nextID, next) = controls.first {
   225	                    activeID = nextID
   226	                    next.setActive(true, controlledBy: nil)
   227	                }
   228	            }
   229	            publishSessions()
   230	        }
   231	    }
   232	
   233	    /// INT-5: an owner setting keeps the Mac from idling to sleep while a phone is connected and it is on power.
   234	    private func updateStayAwake() {
   235	        let want = UserDefaults.standard.bool(forKey: "stayAwakeWhileConnected") && !controls.isEmpty && SystemInfo.onPower
   236	        commands.keepAwake.set(want, reason: "connected")
   237	    }
   238	
   239	    private func publishSessions() {
   240	        updateStayAwake()
   241	        let list = controls.map { id, s in
   242	            SessionSummary(id: s.phone.id, phoneName: s.phone.name, model: s.phone.model, active: id == activeID, address: s.address)
   243	        }
   244	        ui(.sessions(list.sorted { $0.active && !$1.active }))
   245	    }
   246	
   247	    func reportActivity(_ session: ControlSession, screen: Bool) {
   248	        ui(.activity(phoneName: session.phone.name, screen: screen))
   249	    }
   250	

exec
/bin/zsh -lc "rg -n \"maxQueuedMessages|messageOverhead|FileReceiver|decodeArray|tapKey|buttonCounts|onEnded|generation\" -g '*Tests.swift' ." in /Users/hatim/Desktop/ferry
 exited 1 in 0ms:
hook: PreToolUse
hook: PreToolUse Completed
exec
/bin/zsh -lc "nl -ba FerryHost/Session/HostCore.swift | sed -n '365,400p'; nl -ba FerryHost/App/HostAppModel.swift 2>/dev/null | sed -n '1,220p'; rg -n \"setPermissions|permissions.*update|updatePhone|trust.update\" FerryHost -g '*.swift'" in /Users/hatim/Desktop/ferry
 succeeded in 0ms:
   365	    func revoke(phoneID: String) {
   366	        queue.async { [self] in
   367	            for (id, s) in controls where s.phone.id == phoneID {
   368	                s.end(.goodbye(Goodbye(.revoked, "This phone was removed on the Mac.")))
   369	                controls[id] = nil
   370	                if activeID == id { activeID = nil }
   371	            }
   372	            publishSessions()
   373	        }
   374	    }
   375	
   376	    /// Stop from the pill or menu: ends the session but keeps the phone paired. The phone does not reconnect
   377	    /// by itself after this.
   378	    func revokeSession(phoneID: String) {
   379	        queue.async { [self] in
   380	            for (id, s) in controls where s.phone.id == phoneID {
   381	                s.end(.goodbye(Goodbye(.userStopped, "Stopped at the Mac.")))
   382	                controls[id] = nil
   383	                if activeID == id { activeID = nil }
   384	            }
   385	            publishSessions()
   386	        }
   387	    }
   388	
   389	    func permissionsChanged(phoneID: String) {
   390	        guard let phone = trust.all.first(where: { $0.id == phoneID }) else { return }
   391	        queue.async { [self] in
   392	            for s in controls.values where s.phone.id == phoneID { s.updatePermissions(phone.permissions) }
   393	        }
   394	    }
   395	
   396	    // MARK: Pairing (PRD PAIR-2, PAIR-3)
   397	
   398	    func openPairing() {
   399	        queue.async { [self] in
   400	            let window: PairingWindow
FerryHost/Session/HostCore.swift:190:        trust.update(id: session.phone.id) { $0.lastSeen = Date() }
FerryHost/App/HostController.swift:138:        core?.trust.update(id: phone.id) { $0.blocked = blocked }
FerryHost/App/HostController.swift:144:        core?.trust.update(id: phone.id) { if on { $0.permissions.insert(p) } else { $0.permissions.remove(p) } }

hook: PreToolUse
hook: PreToolUse Completed
exec
/bin/zsh -lc "nl -ba FerryKit/Sources/FerryKit/Layout/Layout.swift | sed -n '235,275p'; nl -ba project.yml | sed -n '1,180p'; nl -ba FerryKit/Package.swift | sed -n '1,160p'; rg -n \"PlayEngine|PlaySurface|FileReceiver|ScreenStreamer|FileSender\" -g '*Test*' ." in /Users/hatim/Desktop/ferry
 succeeded in 0ms:
   235	        try c.encode(orientation, forKey: .orientation)
   236	        try c.encode(controls, forKey: .controls)
   237	        try c.encode(linkedApps, forKey: .linkedApps)
   238	        try c.encode(locked, forKey: .locked)
   239	        try c.encode(exitButton, forKey: .exitButton)
   240	        try c.encode(showsTimer, forKey: .showsTimer)
   241	    }
   242	
   243	    /// Reads a `.ferrylayout` file's bytes. Throws only `LayoutFileError`.
   244	    public static func decode(_ data: Data) throws(LayoutFileError) -> Layout {
   245	        guard data.count <= maxFileBytes else { throw .tooLarge }
   246	        guard (try? JSONSerialization.jsonObject(with: data)) is [String: Any] else { throw .notALayout }
   247	        do {
   248	            return try JSONDecoder().decode(Layout.self, from: data)
   249	        } catch let e as LayoutFileError {
   250	            throw e
   251	        } catch {
   252	            throw .damaged
   253	        }
   254	    }
   255	
   256	    /// The `.ferrylayout` file bytes: pretty-printed JSON with sorted keys, so files diff cleanly.
   257	    public func fileData() throws -> Data {
   258	        let e = JSONEncoder()
   259	        e.outputFormatting = [.prettyPrinted, .sortedKeys]
   260	        return try e.encode(self)
   261	    }
   262	
   263	    /// A file name for sharing, built from the layout's name.
   264	    public var fileName: String {
   265	        let bad = CharacterSet(charactersIn: "/\\:?%*|\"<>").union(.newlines).union(.controlCharacters)
   266	        let base = name.components(separatedBy: bad).joined(separator: " ").trimmingCharacters(in: .whitespaces)
   267	        return "\(base.isEmpty ? "Layout" : base).\(Layout.fileExtension)"
   268	    }
   269	}
   270	
   271	extension Double {
   272	    /// Brings a value into range; NaN and infinities become `default`.
   273	    func clamped(to range: ClosedRange<Double>, default d: Double) -> Double {
   274	        guard isFinite else { return d }
   275	        return Swift.min(Swift.max(self, range.lowerBound), range.upperBound)
     1	name: Ferry
     2	options:
     3	  bundleIdPrefix: com.hatim
     4	  deploymentTarget:
     5	    iOS: "18.0"
     6	    macOS: "15.0"
     7	  createIntermediateGroups: true
     8	  developmentLanguage: en
     9	settings:
    10	  base:
    11	    SWIFT_VERSION: "6.0"
    12	    SWIFT_STRICT_CONCURRENCY: complete
    13	    SWIFT_EMIT_LOC_STRINGS: YES
    14	    LOCALIZATION_PREFERS_STRING_CATALOGS: YES
    15	    DEVELOPMENT_TEAM: 2U8YZJV343
    16	    CODE_SIGN_STYLE: Automatic
    17	    MARKETING_VERSION: "0.1.0"
    18	    CURRENT_PROJECT_VERSION: "1"
    19	    ENABLE_USER_SCRIPT_SANDBOXING: YES
    20	    DEAD_CODE_STRIPPING: YES
    21	packages:
    22	  FerryKit:
    23	    path: FerryKit
    24	targets:
    25	  Ferry:
    26	    type: application
    27	    platform: iOS
    28	    sources:
    29	      - path: Ferry
    30	      - path: Shared/Fonts
    31	        buildPhase: resources
    32	    dependencies:
    33	      - package: FerryKit
    34	    settings:
    35	      base:
    36	        PRODUCT_BUNDLE_IDENTIFIER: com.hatim.ferry
    37	        PRODUCT_NAME: Ferry
    38	        INFOPLIST_FILE: Ferry/Info.plist
    39	        GENERATE_INFOPLIST_FILE: NO
    40	        TARGETED_DEVICE_FAMILY: "1,2"
    41	        ASSETCATALOG_COMPILER_APPICON_NAME: AppIcon
    42	        SUPPORTS_MACCATALYST: NO
    43	  FerryHost:
    44	    type: application
    45	    platform: macOS
    46	    sources:
    47	      - path: FerryHost
    48	      - path: Shared/Fonts
    49	        buildPhase: resources
    50	    dependencies:
    51	      - package: FerryKit
    52	    entitlements:
    53	      path: FerryHost/FerryHost.entitlements
    54	      properties:
    55	        com.apple.security.automation.apple-events: true
    56	    settings:
    57	      base:
    58	        PRODUCT_BUNDLE_IDENTIFIER: com.hatim.ferry.host
    59	        PRODUCT_NAME: Ferry Host
    60	        INFOPLIST_FILE: FerryHost/Info.plist
    61	        GENERATE_INFOPLIST_FILE: NO
    62	        ENABLE_HARDENED_RUNTIME: YES
    63	        CODE_SIGN_IDENTITY: "Apple Development"
    64	        ASSETCATALOG_COMPILER_APPICON_NAME: AppIcon
    65	        COMBINE_HIDPI_IMAGES: YES
     1	// swift-tools-version: 6.0
     2	import PackageDescription
     3	
     4	let package = Package(
     5	    name: "FerryKit",
     6	    platforms: [.iOS(.v18), .macOS(.v15)],
     7	    products: [
     8	        .library(name: "FerryKit", targets: ["FerryKit"]),
     9	    ],
    10	    targets: [
    11	        .target(name: "FerryKit"),
    12	        .testTarget(
    13	            name: "FerryKitTests",
    14	            dependencies: ["FerryKit"],
    15	            resources: [.copy("Resources/noise-vectors.json")]
    16	        ),
    17	    ]
    18	)
./build/DerivedData/Build/Intermediates.noindex/Ferry.build/Debug/FerryHost.build/Objects-normal/arm64/TestHooks.d:1:/Users/hatim/Desktop/ferry/build/DerivedData/Build/Intermediates.noindex/Ferry.build/Debug/FerryHost.build/Objects-normal/arm64/TestHooks.o : /Users/hatim/Desktop/ferry/FerryHost/Session/HostCore.swift /Users/hatim/Desktop/ferry/FerryHost/Session/TrustStore.swift /Users/hatim/Desktop/ferry/FerryHost/Session/ControlSession.swift /Users/hatim/Desktop/ferry/FerryHost/Session/PairSession.swift /Users/hatim/Desktop/ferry/FerryHost/System/SystemInfo.swift /Users/hatim/Desktop/ferry/FerryHost/Media/Audio.swift /Users/hatim/Desktop/ferry/FerryHost/Input/KeyboardLayoutMap.swift /Users/hatim/Desktop/ferry/FerryHost/App/FerryHostApp.swift /Users/hatim/Desktop/ferry/FerryHost/Focus/FocusWatcher.swift /Users/hatim/Desktop/ferry/FerryHost/App/HostController.swift /Users/hatim/Desktop/ferry/FerryHost/Screen/ScreenStreamer.swift /Users/hatim/Desktop/ferry/FerryHost/Session/CommandRouter.swift /Users/hatim/Desktop/ferry/FerryHost/Files/FileReceiver.swift /Users/hatim/Desktop/ferry/FerryHost/Session/HostServer.swift /Users/hatim/Desktop/ferry/FerryHost/Input/Injector.swift /Users/hatim/Desktop/ferry/FerryHost/App/TestHooks.swift /Users/hatim/Desktop/ferry/build/DerivedData/Build/Intermediates.noindex/Ferry.build/Debug/FerryHost.build/DerivedSources/GeneratedAssetSymbols.swift /Users/hatim/Desktop/ferry/FerryHost/UI/Tokens.swift /Users/hatim/Desktop/ferry/FerryHost/Apps/Apps.swift /Users/hatim/Desktop/ferry/FerryHost/System/Monitors.swift /Users/hatim/Desktop/ferry/FerryHost/UI/Views.swift /Users/hatim/Desktop/ferry/FerryHost/UI/Windows.swift /Users/hatim/Desktop/ferry/FerryHost/Session/Identity.swift /Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX26.5.sdk/usr/lib/swift/_DarwinFoundation1.swiftmodule/arm64e-apple-macos.swiftinterface /Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX26.5.sdk/usr/lib/swift/_DarwinFoundation2.swiftmodule/arm64e-apple-macos.swiftinterface /Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX26.5.sdk/usr/lib/swift/_DarwinFoundation3.swiftmodule/arm64e-apple-macos.swiftinterface /Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX26.5.sdk/usr/lib/swift/XPC.swiftmodule/arm64e-apple-macos.swiftinterface /Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX26.5.sdk/usr/lib/swift/ObjectiveC.swiftmodule/arm64e-apple-macos.swiftinterface /Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX26.5.sdk/usr/lib/swift/CoreMIDI.swiftmodule/arm64e-apple-macos.swiftinterface /Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX26.5.sdk/System/Library/Frameworks/SwiftUI.framework/Modules/SwiftUI.swiftmodule/arm64e-apple-macos.swiftinterface /Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX26.5.sdk/usr/lib/swift/CoreMedia.swiftmodule/arm64e-apple-macos.swiftinterface /Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX26.5.sdk/System/Library/Frameworks/CoreData.framework/Modules/CoreData.swiftmodule/arm64e-apple-macos.swiftinterface /Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX26.5.sdk/usr/lib/swift/Distributed.swiftmodule/arm64e-apple-macos.swiftinterface /Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX26.5.sdk/usr/lib/swift/simd.swiftmodule/arm64e-apple-macos.swiftinterface /Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX26.5.sdk/usr/lib/swift/CoreImage.swiftmodule/arm64e-apple-macos.swiftinterface /Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX26.5.sdk/System/Library/Frameworks/CoreTransferable.framework/Modules/CoreTransferable.swiftmodule/arm64e-apple-macos.swiftinterface /Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX26.5.sdk/System/Library/Frameworks/Combine.framework/Modules/Combine.swiftmodule/arm64e-apple-macos.swiftinterface /Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX26.5.sdk/System/Library/Frameworks/SwiftUICore.framework/Modules/SwiftUICore.swiftmodule/arm64e-apple-macos.swiftinterface /Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX26.5.sdk/usr/lib/swift/QuartzCore.swiftmodule/arm64e-apple-macos.swiftinterface /Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX26.5.sdk/usr/lib/swift/_StringProcessing.swiftmodule/arm64e-apple-macos.swiftinterface /Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX26.5.sdk/usr/lib/swift/OSLog.swiftmodule/arm64e-apple-macos.swiftinterface /Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX26.5.sdk/usr/lib/swift/Dispatch.swiftmodule/arm64e-apple-macos.swiftinterface /Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX26.5.sdk/System/Library/Frameworks/Network.framework/Modules/Network.swiftmodule/arm64e-apple-macos.swiftinterface /Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX26.5.sdk/usr/lib/swift/Spatial.swiftmodule/arm64e-apple-macos.swiftinterface /Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX26.5.sdk/usr/lib/swift/Metal.swiftmodule/arm64e-apple-macos.swiftinterface /Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX26.5.sdk/usr/lib/swift/System.swiftmodule/arm64e-apple-macos.swiftinterface /Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX26.5.sdk/usr/lib/swift/Darwin.swiftmodule/arm64e-apple-macos.swiftinterface /Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX26.5.sdk/System/Library/Frameworks/LocalAuthentication.framework/Modules/LocalAuthentication.swiftmodule/arm64e-apple-macos.swiftinterface /Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX26.5.sdk/System/Library/Frameworks/Foundation.framework/Modules/Foundation.swiftmodule/arm64e-apple-macos.swiftinterface /Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX26.5.sdk/usr/lib/swift/AVFoundation.swiftmodule/arm64e-apple-macos.swiftinterface /Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX26.5.sdk/usr/lib/swift/CoreFoundation.swiftmodule/arm64e-apple-macos.swiftinterface /Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX26.5.sdk/usr/lib/swift/Observation.swiftmodule/arm64e-apple-macos.swiftinterface /Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX26.5.sdk/usr/lib/swift/Synchronization.swiftmodule/arm64e-apple-macos.swiftinterface /Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX26.5.sdk/System/Library/Frameworks/DataDetection.framework/Modules/DataDetection.swiftmodule/arm64e-apple-macos.swiftinterface /Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX26.5.sdk/System/Library/Frameworks/CoreVideo.framework/Modules/CoreVideo.swiftmodule/arm64e-apple-macos.swiftinterface /Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX26.5.sdk/System/Library/Frameworks/AVFAudio.framework/Modules/AVFAudio.swiftmodule/arm64e-apple-macos.swiftinterface /Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX26.5.sdk/usr/lib/swift/CoreAudio.swiftmodule/arm64e-apple-macos.swiftinterface /Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX26.5.sdk/System/Library/Frameworks/CoreGraphics.framework/Modules/CoreGraphics.swiftmodule/arm64e-apple-macos.swiftinterface /Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX26.5.sdk/System/Library/Frameworks/Symbols.framework/Modules/Symbols.swiftmodule/arm64e-apple-macos.swiftinterface /Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX26.5.sdk/usr/lib/swift/os.swiftmodule/arm64e-apple-macos.swiftinterface /Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX26.5.sdk/usr/lib/swift/UniformTypeIdentifiers.swiftmodule/arm64e-apple-macos.swiftinterface /Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX26.5.sdk/usr/lib/swift/_Builtin_float.swiftmodule/arm64e-apple-macos.swiftinterface /Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX26.5.sdk/usr/lib/swift/Swift.swiftmodule/arm64e-apple-macos.swiftinterface /Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX26.5.sdk/usr/lib/swift/IOKit.swiftmodule/arm64e-apple-macos.swiftinterface /Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX26.5.sdk/System/Library/Frameworks/ScreenCaptureKit.framework/Modules/ScreenCaptureKit.swiftmodule/arm64e-apple-macos.swiftinterface /Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX26.5.sdk/System/Library/Frameworks/CryptoKit.framework/Modules/CryptoKit.swiftmodule/arm64e-apple-macos.swiftinterface /Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX26.5.sdk/System/Library/Frameworks/AppKit.framework/Modules/AppKit.swiftmodule/arm64e-apple-macos.swiftinterface /Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX26.5.sdk/usr/lib/swift/SwiftOnoneSupport.swiftmodule/arm64e-apple-macos.swiftinterface /Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX26.5.sdk/System/Library/Frameworks/DeveloperToolsSupport.framework/Modules/DeveloperToolsSupport.swiftmodule/arm64e-apple-macos.swiftinterface /Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX26.5.sdk/System/Library/Frameworks/CoreText.framework/Modules/CoreText.swiftmodule/arm64e-apple-macos.swiftinterface /Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX26.5.sdk/usr/lib/swift/VideoToolbox.swiftmodule/arm64e-apple-macos.swiftinterface /Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX26.5.sdk/System/Library/Frameworks/AudioToolbox.framework/Modules/AudioToolbox.swiftmodule/arm64e-apple-macos.swiftinterface /Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX26.5.sdk/usr/lib/swift/_Concurrency.swiftmodule/arm64e-apple-macos.swiftinterface /Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX26.5.sdk/System/Library/Frameworks/Accessibility.framework/Modules/Accessibility.swiftmodule/arm64e-apple-macos.swiftinterface /Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX26.5.sdk/usr/include/DarwinFoundation1.modulemap /Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX26.5.sdk/usr/include/DarwinFoundation2.modulemap /Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX26.5.sdk/usr/include/DarwinFoundation3.modulemap /Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX26.5.sdk/usr/include/netinet6.modulemap /Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX26.5.sdk/usr/include/Darwin_C.modulemap /Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX26.5.sdk/usr/include/ObjectiveC.modulemap /Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX26.5.sdk/usr/include/Darwin_POSIX.modulemap /Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX26.5.sdk/usr/include/DarwinBasic.modulemap /Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX26.5.sdk/usr/include/xpc.modulemap /Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX26.5.sdk/usr/include/uuid.modulemap /Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX26.5.sdk/usr/include/dnssd.modulemap /Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX26.5.sdk/usr/include/device.modulemap /Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX26.5.sdk/usr/include/libDER/module.modulemap /Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX26.5.sdk/usr/include/simd/module.modulemap /Applications/Xcode.app/Contents/Developer/Toolchains/XcodeDefault.xctoolchain/usr/lib/swift/clang/include/module.modulemap /Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX26.5.sdk/System/Library/Frameworks/CoreMIDI.framework/Modules/module.modulemap /Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX26.5.sdk/System/Library/Frameworks/OpenGL.framework/Modules/module.modulemap /Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX26.5.sdk/System/Library/Frameworks/ImageIO.framework/Modules/module.modulemap /Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX26.5.sdk/System/Library/Frameworks/CoreMedia.framework/Modules/module.modulemap /Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX26.5.sdk/System/Library/Frameworks/CoreData.framework/Modules/module.modulemap /Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX26.5.sdk/System/Library/Frameworks/ColorSync.framework/Modules/module.modulemap /Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX26.5.sdk/System/Library/Frameworks/IOSurface.framework/Modules/module.modulemap /Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX26.5.sdk/System/Library/Frameworks/CoreImage.framework/Modules/module.modulemap /Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX26.5.sdk/System/Library/Frameworks/QuartzCore.framework/Modules/module.modulemap /Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX26.5.sdk/System/Library/Frameworks/CFNetwork.framework/Modules/module.modulemap /Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX26.5.sdk/System/Library/Frameworks/Metal.framework/Modules/module.modulemap /Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX26.5.sdk/System/Library/Frameworks/Carbon.framework/Modules/module.modulemap /Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX26.5.sdk/System/Library/Frameworks/Foundation.framework/Modules/module.modulemap /Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX26.5.sdk/System/Library/Frameworks/AVFoundation.framework/Modules/module.modulemap /Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX26.5.sdk/System/Library/Frameworks/CoreFoundation.framework/Modules/module.modulemap /Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX26.5.sdk/System/Library/Frameworks/DiskArbitration.framework/Modules/module.modulemap /Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX26.5.sdk/System/Library/Frameworks/CoreVideo.framework/Modules/module.modulemap /Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX26.5.sdk/System/Library/Frameworks/AVFAudio.framework/Modules/module.modulemap /Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX26.5.sdk/System/Library/Frameworks/CoreAudio.framework/Modules/module.modulemap /Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX26.5.sdk/System/Library/Frameworks/CoreGraphics.framework/Modules/module.modulemap /Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX26.5.sdk/System/Library/Frameworks/CoreServices.framework/Modules/module.modulemap /Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX26.5.sdk/System/Library/Frameworks/ApplicationServices.framework/Modules/module.modulemap /Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX26.5.sdk/System/Library/Frameworks/CoreAudioTypes.framework/Modules/module.modulemap /Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX26.5.sdk/System/Library/Frameworks/Symbols.framework/Modules/module.modulemap /Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX26.5.sdk/System/Library/Frameworks/UniformTypeIdentifiers.framework/Modules/module.modulemap /Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX26.5.sdk/System/Library/Frameworks/IOKit.framework/Modules/module.modulemap /Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX26.5.sdk/System/Library/Frameworks/AppKit.framework/Modules/module.modulemap /Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX26.5.sdk/System/Library/Frameworks/CoreText.framework/Modules/module.modulemap /Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX26.5.sdk/System/Library/Frameworks/MediaToolbox.framework/Modules/module.modulemap /Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX26.5.sdk/System/Library/Frameworks/AudioToolbox.framework/Modules/module.modulemap /Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX26.5.sdk/System/Library/Frameworks/Security.framework/Modules/module.modulemap /Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX26.5.sdk/usr/include/Darwin_Mach_machine.modulemap /Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX26.5.sdk/usr/include/Darwin_machine.modulemap /Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX26.5.sdk/usr/include/mach_debug.modulemap /Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX26.5.sdk/usr/include/Darwin_Mach.modulemap /Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX26.5.sdk/usr/include/launch.modulemap /Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX26.5.sdk/usr/include/dispatch.modulemap /Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX26.5.sdk/usr/include/bank.modulemap /Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX26.5.sdk/usr/include/Darwin.modulemap /Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX26.5.sdk/usr/include/libkern.modulemap /Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX26.5.sdk/usr/include/ncurses.modulemap /Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX26.5.sdk/usr/include/os.modulemap /Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX26.5.sdk/usr/include/cups.modulemap /Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX26.5.sdk/usr/include/Darwin_sys.modulemap /Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX26.5.sdk/usr/include/net.modulemap /Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX26.5.sdk/usr/include/netinet.modulemap /Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/usr/include/_DarwinFoundation2.apinotes /Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/usr/include/XPC.apinotes /Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/usr/include/ObjectiveC.apinotes /Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreMedia.framework/Headers/CoreMedia.apinotes /Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreData.framework/Headers/CoreData.apinotes /Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreImage.framework/Headers/CoreImage.apinotes /Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/QuartzCore.framework/Headers/QuartzCore.apinotes /Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/usr/include/Dispatch.apinotes /Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/Network.framework/Headers/Network.apinotes /Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/Metal.framework/Headers/Metal.apinotes /Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/LocalAuthentication.framework/Headers/LocalAuthentication.apinotes /Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/Foundation.framework/Headers/Foundation.apinotes /Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/AVFoundation.framework/Headers/AVFoundation.apinotes /Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/AVFAudio.framework/Headers/AVFAudio.apinotes /Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreGraphics.framework/Headers/CoreGraphics.apinotes /Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ApplicationServices.framework/Headers/ApplicationServices.apinotes /Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreAudioTypes.framework/Headers/CoreAudioTypes.apinotes /Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/usr/include/os.apinotes /Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/UniformTypeIdentifiers.framework/Headers/UniformTypeIdentifiers.apinotes /Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/AppKit.framework/Headers/AppKit.apinotes /Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreText.framework/Headers/CoreText.apinotes /Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/MediaToolbox.framework/Headers/MediaToolbox.apinotes /Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/VideoToolbox.framework/Headers/VideoToolbox.apinotes /Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/AudioToolbox.framework/Headers/AudioToolbox.apinotes /Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/Security.framework/Headers/Security.apinotes /Users/hatim/Desktop/ferry/build/DerivedData/Build/Products/Debug/FerryKit.swiftmodule/arm64-apple-macos.swiftmodule /Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/usr/lib/swift/host/plugins/libObservationMacros.dylib

hook: PreToolUse
hook: PreToolUse Completed
exec
/bin/zsh -lc "stat -f '%Sm %N' -t '%Y-%m-%d %H:%M:%S' FerryHost/Screen/ScreenStreamer.swift FerryHost/Files/FileReceiver.swift Ferry/Connection/FileSender.swift FerryHost/Session/ControlSession.swift FerryKit/Sources/FerryKit/Layout/Layout.swift build/DerivedData/Build/Intermediates.noindex/Ferry.build/Debug/FerryHost.build/Objects-normal/arm64/ScreenStreamer.o build/DerivedData/Build/Intermediates.noindex/Ferry.build/Debug/FerryHost.build/Objects-normal/arm64/FileReceiver.o build/DerivedData/Build/Intermediates.noindex/Ferry.build/Debug-iphoneos/Ferry.build/Objects-normal/arm64/FileSender.o 2>&1; find build -type f \\( -name '*.xcactivitylog' -o -name '*.dia' \\) -maxdepth 8 -print | head -20" in /Users/hatim/Desktop/ferry
 succeeded in 0ms:
2026-10-10 23:58:35 FerryHost/Screen/ScreenStreamer.swift
2026-10-10 23:56:46 FerryHost/Files/FileReceiver.swift
2026-10-10 23:57:45 Ferry/Connection/FileSender.swift
2026-10-10 23:58:28 FerryHost/Session/ControlSession.swift
2026-10-10 23:56:30 FerryKit/Sources/FerryKit/Layout/Layout.swift
2026-10-10 23:31:17 build/DerivedData/Build/Intermediates.noindex/Ferry.build/Debug/FerryHost.build/Objects-normal/arm64/ScreenStreamer.o
2026-10-10 23:31:17 build/DerivedData/Build/Intermediates.noindex/Ferry.build/Debug/FerryHost.build/Objects-normal/arm64/FileReceiver.o
stat: build/DerivedData/Build/Intermediates.noindex/Ferry.build/Debug-iphoneos/Ferry.build/Objects-normal/arm64/FileSender.o: stat: No such file or directory
build/DerivedData/Logs/Build/01E96AC0-7C57-4D77-BB63-0CBB8A0076D8.xcactivitylog
build/DerivedData/Logs/Build/BF0D2FF2-C807-4166-A5BB-9502AF134759.xcactivitylog
build/DerivedData/Logs/Build/27839BD0-44BC-466D-BF8C-6EB3CB021C54.xcactivitylog
build/DerivedData/Logs/Build/D57A9FC6-AB5D-4035-9C67-1BF8F910B4B5.xcactivitylog
build/DerivedData/Logs/Build/05900E93-EF00-4AD5-98E0-13E3D579C5C2.xcactivitylog
build/DerivedData/Logs/Build/D7EA17E4-CCC2-4092-8E14-74C21FBE718E.xcactivitylog
build/DerivedData/Logs/Build/6A9B72FB-ED9E-4188-ADE0-AAE8E78A8937.xcactivitylog
build/DerivedData/Logs/Build/D1D80306-481E-4FF5-8508-5BAA0309C7D4.xcactivitylog
build/DerivedData/Logs/Build/62DA24EC-3440-4970-B1FD-5EBA3EF6B559.xcactivitylog
build/DerivedData/Logs/Build/6D0B5FEB-3C4C-48BD-840E-D0BD1E0DB317.xcactivitylog
build/DerivedData/Logs/Build/68952FC4-CC50-47CA-BC57-6C529BEBC52D.xcactivitylog
build/DerivedData/Logs/Build/00B8B964-8688-449F-B911-203302BE2063.xcactivitylog
build/DerivedData/Logs/Build/E83F6CF9-5978-494B-8B9B-74337597D049.xcactivitylog
build/DerivedData/Logs/Build/635EC43E-3B39-484D-8E40-BEA3556FE2D8.xcactivitylog
build/DerivedData/Logs/Build/98C72F31-C7A5-467E-B52A-0D0347AAC930.xcactivitylog
build/DerivedData/Logs/Build/93E5ED79-0B12-492F-871E-992472F38785.xcactivitylog
build/DerivedData/Logs/Build/4D1B7B1B-DBAC-4187-A331-0F1B81C70392.xcactivitylog
build/DerivedData/Logs/Build/B7FA3BDB-8236-4E28-B8CE-D14B297C228C.xcactivitylog
build/DerivedData/Logs/Package/85093919-3EFB-422C-8AC7-F5E95A248E74.xcactivitylog
build/DerivedData/Logs/Package/8B4CCEA4-E94E-4831-9144-3B561557DE72.xcactivitylog

hook: PreToolUse
hook: PreToolUse Completed
exec
/bin/zsh -lc "rg -n \"func send\\(_ event|func tap\\(|held|InputMessage\" Ferry/Connection/MacConnection.swift FerryHost/Input/Injector.swift FerryKit/Sources/FerryKit/Session/HeldInput.swift && nl -ba Ferry/Connection/MacConnection.swift | sed -n '250,385p'; nl -ba FerryHost/Input/Injector.swift | sed -n '1,150p'; nl -ba FerryKit/Sources/FerryKit/Session/HeldInput.swift" in /Users/hatim/Desktop/ferry
 succeeded in 0ms:
FerryHost/Input/Injector.swift:143:    /// Presses and releases a key with exactly these modifiers, independent of anything held.
FerryHost/Input/Injector.swift:144:    func tap(_ code: UInt16, flags: CGEventFlags) {
Ferry/Connection/MacConnection.swift:56:    private(set) var heldKeys: Set<UInt16> = []
Ferry/Connection/MacConnection.swift:57:    private(set) var heldButtons: Set<MouseButton> = []
Ferry/Connection/MacConnection.swift:143:            ch.send(Frame(.input, InputMessage(seq: nextSeq(), touchTime: monotonicNanos(), event: .heartbeat(heldKeys: [], heldButtons: [])).encoded()))
Ferry/Connection/MacConnection.swift:149:        heldKeys = []
Ferry/Connection/MacConnection.swift:150:        heldButtons = []
Ferry/Connection/MacConnection.swift:240:            heldKeys = []
Ferry/Connection/MacConnection.swift:241:            heldButtons = []
Ferry/Connection/MacConnection.swift:274:        send(.heartbeat(heldKeys: Array(heldKeys), heldButtons: Array(heldButtons)))
Ferry/Connection/MacConnection.swift:290:    func send(_ event: InputEvent, touchTime: UInt64 = monotonicNanos()) {
Ferry/Connection/MacConnection.swift:293:            if down { heldKeys.insert(code) } else { heldKeys.remove(code) }
Ferry/Connection/MacConnection.swift:295:            if down { heldButtons.insert(b) } else { heldButtons.remove(b) }
Ferry/Connection/MacConnection.swift:299:        channel.send(Frame(.input, InputMessage(seq: nextSeq(), touchTime: touchTime, event: event).encoded()))
Ferry/Connection/MacConnection.swift:303:    func tap(_ code: UInt16, modifiers: ModifierKeys = []) {
Ferry/Connection/MacConnection.swift:310:        for k in heldKeys { send(.key(code: k, down: false, modifiers: [])) }
Ferry/Connection/MacConnection.swift:311:        for b in heldButtons { send(.button(b, down: false, modifiers: [])) }
Ferry/Connection/MacConnection.swift:312:        heldKeys = []
Ferry/Connection/MacConnection.swift:313:        heldButtons = []
Ferry/Connection/MacConnection.swift:314:        send(.heartbeat(heldKeys: [], heldButtons: []))
FerryKit/Sources/FerryKit/Session/HeldInput.swift:33:    public mutating func reconcile(heldKeys: [UInt16], heldButtons: [MouseButton]) -> [Change] {
FerryKit/Sources/FerryKit/Session/HeldInput.swift:34:        let wantKeys = Set(heldKeys), wantButtons = Set(heldButtons)
   250	                if ms > -50, ms < 2000 { latencySamples.append(ms) }
   251	            }
   252	            if latencySamples.count > 600 { latencySamples.removeFirst(latencySamples.count - 600) }
   253	            let s = latencySamples.sorted()
   254	            if !s.isEmpty { inputLatencyMs = (s[s.count / 2], s[min(s.count - 1, Int(Double(s.count) * 0.95))]) }
   255	        }
   256	    }
   257	
   258	    private func startTimers() {
   259	        timers.forEach { $0.invalidate() }
   260	        let hb = Timer(timeInterval: 0.1, repeats: true) { [weak self] _ in
   261	            MainActor.assumeIsolated { self?.heartbeat() }
   262	        }
   263	        let pinger = Timer(timeInterval: 0.5, repeats: true) { [weak self] _ in
   264	            MainActor.assumeIsolated { self?.ping() }
   265	        }
   266	        RunLoop.main.add(hb, forMode: .common)
   267	        RunLoop.main.add(pinger, forMode: .common)
   268	        timers = [hb, pinger]
   269	        ping()
   270	    }
   271	
   272	    private func heartbeat() {
   273	        guard state == .connected else { return }
   274	        send(.heartbeat(heldKeys: Array(heldKeys), heldButtons: Array(heldButtons)))
   275	    }
   276	
   277	    private func ping() {
   278	        pingID &+= 1
   279	        channel?.send(Frame(.ping, Ping(id: pingID, phoneSent: monotonicNanos()).encoded()))
   280	    }
   281	
   282	    // MARK: Input (hot path)
   283	
   284	    private func nextSeq() -> UInt32 {
   285	        seq &+= 1
   286	        return seq
   287	    }
   288	
   289	    /// Sends one input event; `touchTime` is the phone monotonic time of the touch that caused it.
   290	    func send(_ event: InputEvent, touchTime: UInt64 = monotonicNanos()) {
   291	        switch event {
   292	        case let .key(code, down, _):
   293	            if down { heldKeys.insert(code) } else { heldKeys.remove(code) }
   294	        case let .button(b, down, _):
   295	            if down { heldButtons.insert(b) } else { heldButtons.remove(b) }
   296	        default: break
   297	        }
   298	        guard state == .connected, let channel else { return }
   299	        channel.send(Frame(.input, InputMessage(seq: nextSeq(), touchTime: touchTime, event: event).encoded()))
   300	    }
   301	
   302	    /// Presses and releases a key with modifiers.
   303	    func tap(_ code: UInt16, modifiers: ModifierKeys = []) {
   304	        send(.key(code: code, down: true, modifiers: modifiers))
   305	        send(.key(code: code, down: false, modifiers: modifiers))
   306	    }
   307	
   308	    /// Lets go of everything at once: the app is leaving the foreground (PRD CONN-4).
   309	    func releaseAll() {
   310	        for k in heldKeys { send(.key(code: k, down: false, modifiers: [])) }
   311	        for b in heldButtons { send(.button(b, down: false, modifiers: [])) }
   312	        heldKeys = []
   313	        heldButtons = []
   314	        send(.heartbeat(heldKeys: [], heldButtons: []))
   315	    }
   316	
   317	    // MARK: Commands
   318	
   319	    func run(_ command: Command, timeout: TimeInterval = 15) async throws -> ReplyValue {
   320	        guard state == .connected || (state == .locked && command.allowedWhileLocked), let channel else {
   321	            throw CommandFailure(.failed, state == .locked ? "The Mac is locked." : "Not connected to the Mac.")
   322	        }
   323	        commandID &+= 1
   324	        let id = commandID
   325	        let gen = generation
   326	        channel.send(.command, json: CommandEnvelope(id: id, command: command))
   327	        return try await withCheckedThrowingContinuation { cont in
   328	            pending[id] = cont
   329	            DispatchQueue.main.asyncAfter(deadline: .now() + timeout) { [weak self] in
   330	                MainActor.assumeIsolated {
   331	                    guard let c = self, c.generation == gen, let p = c.pending.removeValue(forKey: id) else { return }
   332	                    p.resume(throwing: CommandFailure(.timedOut, "The Mac did not answer."))
   333	                }
   334	            }
   335	        }
   336	    }
   337	
   338	    /// Fire and forget, for buttons; failures surface as a notice.
   339	    func perform(_ command: Command) {
   340	        Task {
   341	            do { _ = try await run(command) } catch let f as CommandFailure {
   342	                AppModel.shared.notice = f.message
   343	            } catch {
   344	                AppModel.shared.notice = error.localizedDescription
   345	            }
   346	        }
   347	    }
   348	
   349	    // MARK: Derived
   350	
   351	    var dotState: StatusDot.State {
   352	        switch state {
   353	        case .connected: quality == .good ? .good : quality == .fair ? .fair : .fair
   354	        case .connecting: .fair
   355	        case .locked, .asleep, .stopped: .idle
   356	        case .lost: .lost
   357	        }
   358	    }
   359	
   360	    var statusWord: String? {
   361	        switch state {
   362	        case .connected:
   363	            if paused { return "Paused" }
   364	            if controlledBy != nil { return "Other phone" }
   365	            return quality == .good ? nil : quality == .fair ? "Fair link" : "Poor link"
   366	        case .connecting: return "Connecting"
   367	        case .locked: return "Locked"
   368	        case .asleep: return "Asleep"
   369	        case .lost: return "Reconnecting"
   370	        case .stopped: return "Stopped"
   371	        }
   372	    }
   373	
   374	    var canSendInput: Bool { state == .connected && !paused && controlledBy == nil && permissions.contains(.input) }
   375	}
     1	import AppKit
     2	import CoreGraphics
     3	import Synchronization
     4	import FerryKit
     5	
     6	/// Turns phone input into CGEvents on this Mac.
     7	///
     8	/// Events are posted at the session tap from a private event source, so they never reset the hardware idle
     9	/// counter that "local input wins" watches (measured on this Mac, PRD section 9). All work runs on one serial
    10	/// queue, in the order the phone sent it.
    11	final class Injector: @unchecked Sendable {
    12	    let queue = DispatchQueue(label: "ferry.host.injector", qos: .userInteractive)
    13	    private let source: CGEventSource?
    14	    let layout = KeyboardLayoutMap()
    15	
    16	    // Pointer state (queue-confined).
    17	    private var position: CGPoint
    18	    private var buttonsDown: Set<MouseButton> = []
    19	    private var lastClick: (button: MouseButton, time: TimeInterval, point: CGPoint, count: Int)?
    20	    // Keyboard state (queue-confined).
    21	    private var modifiersFromKeys: CGEventFlags = []
    22	    private var keysDown: Set<UInt16> = []
    23	    private var repeatTimer: DispatchSourceTimer?
    24	    private var repeatingKey: UInt16?
    25	
    26	    /// Time of the last event posted at the HID tap (media keys), so local-input detection can ignore it.
    27	    let lastHIDPost = Mutex<TimeInterval>(0)
    28	    /// Time of the last event Ferry posted anywhere.
    29	    let lastPost = Mutex<TimeInterval>(0)
    30	    /// Time Ferry last typed text, so its own caret moves do not end a typing epoch.
    31	    let lastText = Mutex<TimeInterval>(0)
    32	
    33	    init() {
    34	        source = CGEventSource(stateID: .privateState)
    35	        position = CGEvent(source: nil)?.location ?? .zero
    36	    }
    37	
    38	    // MARK: Pointer
    39	
    40	    /// Moves the pointer by a delta in points; with `raw`, the deltas also travel unclamped for games.
    41	    func move(dx: Double, dy: Double, raw: Bool, modifiers: CGEventFlags) {
    42	        let bounds = Injector.desktopBounds()
    43	        var p = currentPosition()
    44	        p.x = min(max(p.x + dx, bounds.minX), bounds.maxX - 1)
    45	        p.y = min(max(p.y + dy, bounds.minY), bounds.maxY - 1)
    46	        position = p
    47	        let type: CGEventType
    48	        let button: CGMouseButton
    49	        if buttonsDown.contains(.left) { type = .leftMouseDragged; button = .left }
    50	        else if buttonsDown.contains(.right) { type = .rightMouseDragged; button = .right }
    51	        else if buttonsDown.contains(.middle) { type = .otherMouseDragged; button = .center }
    52	        else { type = .mouseMoved; button = .left }
    53	        guard let e = CGEvent(mouseEventSource: source, mouseType: type, mouseCursorPosition: p, mouseButton: button) else { return }
    54	        e.setIntegerValueField(.mouseEventDeltaX, value: Int64(dx.rounded()))
    55	        e.setIntegerValueField(.mouseEventDeltaY, value: Int64(dy.rounded()))
    56	        e.setDoubleValueField(.mouseEventDeltaX, value: dx)
    57	        e.setDoubleValueField(.mouseEventDeltaY, value: dy)
    58	        e.flags = modifiers.union(modifiersFromKeys)
    59	        post(e)
    60	        // Relative mode for games (PRD PAD-9): keep the cursor off the edges so deltas never stop.
    61	        if raw, buttonsDown.isEmpty, p.x <= bounds.minX + 40 || p.x >= bounds.maxX - 41 || p.y <= bounds.minY + 40 || p.y >= bounds.maxY - 41 {
    62	            let main = CGDisplayBounds(CGMainDisplayID())
    63	            let c = CGPoint(x: main.midX, y: main.midY)
    64	            CGWarpMouseCursorPosition(c)
    65	            CGAssociateMouseAndMouseCursorPosition(1)
    66	            position = c
    67	        }
    68	    }
    69	
    70	    /// Moves the pointer to a normalised position on a display.
    71	    func move(toDisplay id: CGDirectDisplayID, x: Double, y: Double) {
    72	        let b = CGDisplayBounds(id)
    73	        guard !b.isEmpty else { return }
    74	        let target = CGPoint(x: b.minX + x * (b.width - 1), y: b.minY + y * (b.height - 1))
    75	        let cur = currentPosition()
    76	        move(dx: target.x - cur.x, dy: target.y - cur.y, raw: false, modifiers: [])
    77	    }
    78	
    79	    func button(_ b: MouseButton, down: Bool, modifiers: CGEventFlags) {
    80	        let p = currentPosition()
    81	        let now = ProcessInfo.processInfo.systemUptime
    82	        if down {
    83	            var count = 1
    84	            if let last = lastClick, last.button == b, now - last.time <= NSEvent.doubleClickInterval,
    85	               hypot(p.x - last.point.x, p.y - last.point.y) <= 5 {
    86	                count = min(last.count + 1, 3)
    87	            }
    88	            lastClick = (b, now, p, count)
    89	            buttonsDown.insert(b)
    90	        } else {
    91	            buttonsDown.remove(b)
    92	        }
    93	        let (type, cg): (CGEventType, CGMouseButton) = switch (b, down) {
    94	        case (.left, true): (.leftMouseDown, .left)
    95	        case (.left, false): (.leftMouseUp, .left)
    96	        case (.right, true): (.rightMouseDown, .right)
    97	        case (.right, false): (.rightMouseUp, .right)
    98	        case (.middle, true): (.otherMouseDown, .center)
    99	        case (.middle, false): (.otherMouseUp, .center)
   100	        }
   101	        guard let e = CGEvent(mouseEventSource: source, mouseType: type, mouseCursorPosition: p, mouseButton: cg) else { return }
   102	        e.setIntegerValueField(.mouseEventClickState, value: Int64(lastClick?.count ?? 1))
   103	        e.flags = modifiers.union(modifiersFromKeys)
   104	        post(e)
   105	    }
   106	
   107	    /// Scrolls by a finger movement in points; natural scrolling follows the Mac's own setting.
   108	    func scroll(fingerDX: Double, fingerDY: Double, phase: ScrollPhase, momentum: MomentumPhase) {
   109	        let natural = Injector.naturalScrolling()
   110	        let sign: Double = natural ? 1 : -1
   111	        let wheelY = fingerDY * sign, wheelX = fingerDX * sign
   112	        guard let e = CGEvent(scrollWheelEvent2Source: source, units: .pixel, wheelCount: 2,
   113	                              wheel1: Int32(wheelY.rounded()), wheel2: Int32(wheelX.rounded()), wheel3: 0) else { return }
   114	        e.setIntegerValueField(.scrollWheelEventIsContinuous, value: 1)
   115	        e.setDoubleValueField(.scrollWheelEventPointDeltaAxis1, value: wheelY)
   116	        e.setDoubleValueField(.scrollWheelEventPointDeltaAxis2, value: wheelX)
   117	        e.setDoubleValueField(.scrollWheelEventFixedPtDeltaAxis1, value: wheelY)
   118	        e.setDoubleValueField(.scrollWheelEventFixedPtDeltaAxis2, value: wheelX)
   119	        e.setIntegerValueField(.scrollWheelEventScrollPhase, value: Injector.phaseValue(phase))
   120	        e.setIntegerValueField(.scrollWheelEventMomentumPhase, value: Int64(momentum.rawValue))
   121	        e.location = currentPosition()
   122	        e.flags = modifiersFromKeys
   123	        post(e)
   124	    }
   125	
   126	    // MARK: Keys
   127	
   128	    func key(_ code: UInt16, down: Bool, modifiers: CGEventFlags) {
   129	        if let mod = KeyCode.modifiers[code] {
   130	            let flag = Injector.flags(for: mod)
   131	            if down { modifiersFromKeys.insert(flag) } else { modifiersFromKeys.remove(flag) }
   132	            guard let e = CGEvent(keyboardEventSource: source, virtualKey: code, keyDown: down) else { return }
   133	            e.type = .flagsChanged
   134	            e.flags = modifiersFromKeys.union(modifiers)
   135	            post(e)
   136	            return
   137	        }
   138	        if down { keysDown.insert(code) } else { keysDown.remove(code) }
   139	        postKey(code, down: down, flags: modifiers.union(modifiersFromKeys).union(Injector.extraFlags(for: code)))
   140	        if down { startRepeat(code, flags: modifiers) } else if repeatingKey == code { stopRepeat() }
   141	    }
   142	
   143	    /// Presses and releases a key with exactly these modifiers, independent of anything held.
   144	    func tap(_ code: UInt16, flags: CGEventFlags) {
   145	        let f = flags.union(Injector.extraFlags(for: code))
   146	        postKey(code, down: true, flags: f)
   147	        postKey(code, down: false, flags: f)
   148	    }
   149	
   150	    private func postKey(_ code: UInt16, down: Bool, flags: CGEventFlags, autorepeat: Bool = false) {
     1	import Foundation
     2	
     3	/// Tracks the keys and buttons one session holds down on the Mac, so nothing is ever left stuck (PRD CONN-4).
     4	///
     5	/// The host feeds it every input event and heartbeat; it reports what to press or release.
     6	public struct HeldInput: Sendable, Equatable {
     7	    public private(set) var keys: Set<UInt16> = []
     8	    public private(set) var buttons: Set<MouseButton> = []
     9	
    10	    public init() {}
    11	
    12	    public enum Change: Sendable, Equatable {
    13	        case pressKey(UInt16)
    14	        case releaseKey(UInt16)
    15	        case pressButton(MouseButton)
    16	        case releaseButton(MouseButton)
    17	    }
    18	
    19	    /// Records a key or button event the host is about to inject.
    20	    public mutating func note(_ event: InputEvent) {
    21	        switch event {
    22	        case let .key(code, down, _):
    23	            if down { keys.insert(code) } else { keys.remove(code) }
    24	        case let .button(b, down, _):
    25	            if down { buttons.insert(b) } else { buttons.remove(b) }
    26	        default:
    27	            break
    28	        }
    29	    }
    30	
    31	    /// Brings host state in line with the phone's heartbeat: releases what the phone no longer holds and
    32	    /// re-presses what it still holds after a stall.
    33	    public mutating func reconcile(heldKeys: [UInt16], heldButtons: [MouseButton]) -> [Change] {
    34	        let wantKeys = Set(heldKeys), wantButtons = Set(heldButtons)
    35	        var changes: [Change] = []
    36	        for k in keys.subtracting(wantKeys).sorted() { changes.append(.releaseKey(k)) }
    37	        for b in buttons.subtracting(wantButtons).sorted(by: { $0.rawValue < $1.rawValue }) { changes.append(.releaseButton(b)) }
    38	        for k in wantKeys.subtracting(keys).sorted() { changes.append(.pressKey(k)) }
    39	        for b in wantButtons.subtracting(buttons).sorted(by: { $0.rawValue < $1.rawValue }) { changes.append(.pressButton(b)) }
    40	        keys = wantKeys
    41	        buttons = wantButtons
    42	        return changes
    43	    }
    44	
    45	    /// Everything to release now: link lost, app backgrounded, Mac locked or control paused.
    46	    public mutating func releaseAll() -> [Change] {
    47	        let changes = keys.sorted().map(Change.releaseKey) + buttons.sorted(by: { $0.rawValue < $1.rawValue }).map(Change.releaseButton)
    48	        keys = []
    49	        buttons = []
    50	        return changes
    51	    }
    52	
    53	    public var isEmpty: Bool { keys.isEmpty && buttons.isEmpty }
    54	}
    55	
    56	/// Decides when a silent phone must have its input released.
    57	public struct HeartbeatWatch: Sendable {
    58	    public var timeout: TimeInterval
    59	    public private(set) var lastHeard: TimeInterval
    60	
    61	    public init(timeout: TimeInterval = 1.0, now: TimeInterval) {
    62	        self.timeout = timeout
    63	        self.lastHeard = now
    64	    }
    65	
    66	    public mutating func heard(at now: TimeInterval) { lastHeard = now }
    67	
    68	    public func isSilent(at now: TimeInterval) -> Bool { now - lastHeard > timeout }
    69	}

hook: PreToolUse
hook: PreToolUse Completed
exec
/bin/zsh -lc "nl -ba Ferry/Modes/Layouts/PlaySurface.swift | sed -n '1,175p'; rg -n \"ForEach\\(.*controls|layout.controls\" Ferry/Modes/Layouts/LayoutPlayView.swift Ferry/Modes/Layouts/LayoutTheme.swift" in /Users/hatim/Desktop/ferry
 succeeded in 0ms:
     1	import SwiftUI
     2	import UIKit
     3	import FerryKit
     4	
     5	struct PlaySurfaceView: UIViewRepresentable {
     6	    let engine: PlayEngine
     7	    /// Areas where SwiftUI controls float over the surface (the exit button, the chips).
     8	    var reserved: [CGRect] = []
     9	
    10	    func makeUIView(context: Context) -> PlaySurface { PlaySurface(engine: engine) }
    11	    func updateUIView(_ uiView: PlaySurface, context: Context) { uiView.reserved = reserved }
    12	
    13	    static func dismantleUIView(_ uiView: PlaySurface, coordinator: ()) { uiView.shutDown() }
    14	}
    15	
    16	/// The touch surface over a playing layout. Every finger belongs to the control it landed on and stays with
    17	/// it until it lifts, so five or more controls can be held at once (LAY-13).
    18	final class PlaySurface: UIView {
    19	    private let engine: PlayEngine
    20	    private var owners: [UITouch: UUID] = [:]
    21	    private var link: CADisplayLink?
    22	    private var lastFrame: CFTimeInterval = 0
    23	    private var elements: [ControlElement] = []
    24	    private var observers: [NSObjectProtocol] = []
    25	    /// Points here belong to the SwiftUI controls floating above, so the surface lets them through.
    26	    var reserved: [CGRect] = []
    27	
    28	    init(engine: PlayEngine) {
    29	        self.engine = engine
    30	        super.init(frame: .zero)
    31	        isMultipleTouchEnabled = true
    32	        isExclusiveTouch = false
    33	        backgroundColor = .clear
    34	        isAccessibilityElement = false
    35	        let nc = NotificationCenter.default
    36	        observers.append(nc.addObserver(forName: UIApplication.willResignActiveNotification, object: nil, queue: .main) { [weak self] _ in
    37	            MainActor.assumeIsolated { self?.letGoOfEverything() }
    38	        })
    39	        observers.append(nc.addObserver(forName: UIApplication.didBecomeActiveNotification, object: nil, queue: .main) { [weak self] _ in
    40	            MainActor.assumeIsolated { self?.engine.resume() }
    41	        })
    42	    }
    43	
    44	    required init?(coder: NSCoder) { fatalError() }
    45	
    46	    /// System editing gestures (three-finger undo) must not take a chord.
    47	    override var editingInteractionConfiguration: UIEditingInteractionConfiguration { .none }
    48	
    49	    override func didMoveToWindow() {
    50	        super.didMoveToWindow()
    51	        link?.invalidate()
    52	        link = nil
    53	        guard window != nil else { return }
    54	        let l = CADisplayLink(target: self, selector: #selector(step(_:)))
    55	        l.preferredFrameRateRange = CAFrameRateRange(minimum: 60, maximum: 120, preferred: 120)
    56	        l.add(to: .main, forMode: .common)
    57	        link = l
    58	    }
    59	
    60	    func shutDown() {
    61	        link?.invalidate()
    62	        link = nil
    63	        observers.forEach { NotificationCenter.default.removeObserver($0) }
    64	        observers = []
    65	        owners = [:]
    66	    }
    67	
    68	    private func letGoOfEverything() {
    69	        owners = [:]
    70	        engine.suspend()
    71	    }
    72	
    73	    override func layoutSubviews() {
    74	        super.layoutSubviews()
    75	        var rects: [UUID: CGRect] = [:]
    76	        for c in engine.layout.controls { rects[c.id] = rect(for: c) }
    77	        engine.rects = rects
    78	        rebuildAccessibility()
    79	    }
    80	
    81	    private func rect(for c: Control) -> CGRect {
    82	        CGRect(x: c.frame.x * bounds.width, y: c.frame.y * bounds.height, width: c.frame.width * bounds.width, height: c.frame.height * bounds.height)
    83	    }
    84	
    85	    /// Only points on a control are the surface's; the rest fall through to SwiftUI, so the exit button and
    86	    /// the chips above it get their taps.
    87	    override func point(inside point: CGPoint, with event: UIEvent?) -> Bool {
    88	        guard bounds.contains(point), !reserved.contains(where: { $0.contains(point) }) else { return false }
    89	        return engine.layout.controls.contains { rect(for: $0).contains(point) }
    90	    }
    91	
    92	    /// The topmost control under a point, if it is free to take a finger. A second finger on a control that
    93	    /// is already held does nothing; it never reaches a control hidden underneath.
    94	    private func control(at p: CGPoint) -> Control? {
    95	        guard let top = engine.layout.controls.last(where: { rect(for: $0).contains(p) }), !engine.isTouched(top.id) else { return nil }
    96	        return top
    97	    }
    98	
    99	    // MARK: Touches
   100	
   101	    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
   102	        for t in touches {
   103	            let p = t.location(in: self)
   104	            guard let c = control(at: p) else { continue }
   105	            owners[t] = c.id
   106	            engine.began(c.id, at: p, in: rect(for: c), time: t.timestamp)
   107	        }
   108	    }
   109	
   110	    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
   111	        for t in touches {
   112	            guard let id = owners[t], let c = engine.layout.control(id) else { continue }
   113	            engine.moved(id, to: t.preciseLocation(in: self), in: rect(for: c))
   114	        }
   115	    }
   116	
   117	    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) { finish(touches, cancelled: false) }
   118	    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) { finish(touches, cancelled: true) }
   119	
   120	    private func finish(_ touches: Set<UITouch>, cancelled: Bool) {
   121	        for t in touches {
   122	            guard let id = owners.removeValue(forKey: t) else { continue }
   123	            engine.ended(id, at: t.location(in: self), time: t.timestamp, cancelled: cancelled)
   124	        }
   125	    }
   126	
   127	    @objc private func step(_ l: CADisplayLink) {
   128	        let dt = lastFrame == 0 ? l.duration : l.timestamp - lastFrame
   129	        lastFrame = l.timestamp
   130	        if let o = window?.windowScene?.effectiveGeometry.interfaceOrientation { engine.interfaceOrientation = o }
   131	        engine.frame(dt: dt)
   132	    }
   133	
   134	    // MARK: VoiceOver
   135	
   136	    /// One element per control, each labelled and open to direct touch, so a VoiceOver user can hold and
   137	    /// drag controls as anyone else does, or double tap a button for one press.
   138	    private func rebuildAccessibility() {
   139	        elements = engine.layout.controls.map { c in
   140	            let e = ControlElement(accessibilityContainer: self)
   141	            e.accessibilityLabel = c.label
   142	            e.accessibilityFrameInContainerSpace = rect(for: c)
   143	            let id = c.id
   144	            switch c.kind {
   145	            case .button(let b):
   146	                e.accessibilityValue = b.action.summaryForSpeech
   147	                e.accessibilityTraits = [.button, .allowsDirectInteraction]
   148	            case .clickRegion(let cr):
   149	                e.accessibilityValue = cr.summary
   150	                e.accessibilityTraits = [.button, .allowsDirectInteraction]
   151	            case .slider(let s):
   152	                e.accessibilityValue = s.binding.name
   153	                e.accessibilityTraits = [.adjustable, .allowsDirectInteraction]
   154	                e.onAdjust = { [weak self] up in self?.engine.adjust(id, up: up) }
   155	            case .tiltStick:
   156	                e.accessibilityHint = "Tilt the phone to steer. Double tap to recentre."
   157	                e.accessibilityTraits = [.allowsDirectInteraction]
   158	            case .joystick(let s):
   159	                e.accessibilityValue = c.summary
   160	                e.accessibilityHint = s.drives == .keys ? "Drag to press the keys." : "Drag to move the pointer."
   161	                e.accessibilityTraits = [.allowsDirectInteraction]
   162	            case .touchRegion, .scrollRegion:
   163	                e.accessibilityValue = c.summary
   164	                e.accessibilityTraits = [.allowsDirectInteraction]
   165	            }
   166	            e.onActivate = { [weak self] in self?.engine.activate(id) ?? false }
   167	            return e
   168	        }
   169	    }
   170	
   171	    override var accessibilityElements: [Any]? {
   172	        get { elements }
   173	        set {}
   174	    }
   175	}
Ferry/Modes/Layouts/LayoutTheme.swift:268:            for c in layout.controls {
Ferry/Modes/Layouts/LayoutPlayView.swift:34:                ForEach(layout.controls) { c in

hook: PreToolUse
hook: PreToolUse Completed
exec
/bin/zsh -lc "nl -ba Ferry/Modes/Layouts/LayoutPlayView.swift | sed -n '20,50p'; nl -ba Ferry/Modes/Layouts/LayoutTheme.swift | sed -n '250,285p'" in /Users/hatim/Desktop/ferry
 succeeded in 0ms:
    20	    private var theme: LayoutTheme { LayoutTheme(background: layout.background) }
    21	
    22	    /// Where the floating SwiftUI controls sit, with a margin, so the touch surface leaves them alone.
    23	    private var reserved: [CGRect] {
    24	        let s = CGFloat(layout.exitButton.size)
    25	        var r = [CGRect(x: 0, y: 0, width: s + 18, height: s + 14), chipsRect.insetBy(dx: -6, dy: -6)]
    26	        if noteRect != .zero, model.connection?.controlledBy != nil { r.append(noteRect) }
    27	        return r
    28	    }
    29	
    30	    var body: some View {
    31	        GeometryReader { geo in
    32	            let size = geo.size
    33	            ZStack(alignment: .topLeading) {
    34	                ForEach(layout.controls) { c in
    35	                    let r = CGRect(x: c.frame.x * size.width, y: c.frame.y * size.height,
    36	                                   width: c.frame.width * size.width, height: c.frame.height * size.height)
    37	                    ControlFace(control: c, theme: theme, size: r.size, live: engine.live[c.id])
    38	                        .position(x: r.midX, y: r.midY)
    39	                }
    40	                // The surface's own accessibility elements label each control and allow direct touch.
    41	                PlaySurfaceView(engine: engine, reserved: reserved)
    42	                    .frame(width: size.width, height: size.height)
    43	                ExitButton(settings: layout.exitButton, theme: theme) { LayoutStage.dismiss() }
    44	                    .padding(.leading, 6).padding(.top, 4)
    45	                PlayChips(layout: layout, theme: theme)
    46	                    .onGeometryChange(for: CGRect.self) { $0.frame(in: .named("play")) } action: { chipsRect = $0 }
    47	                    .frame(maxWidth: .infinity, alignment: .trailing)
    48	                    .padding(.trailing, 6).padding(.top, 4)
    49	                if let c = model.connection, c.state == .connected, !c.canSendInput {
    50	                    PlayBlockedNote(connection: c, theme: theme)
   250	}
   251	
   252	/// Key glyphs (⌘ ⌥ ⌃ ⇧, arrows) draw in the system font, as on the pad's modifier keys; Thmanyah draws them
   253	/// thin and uneven. Words stay in Thmanyah.
   254	func keyFont(_ text: String, size: CGFloat) -> Font {
   255	    let glyphs: Set<Character> = ["⌘", "⌥", "⌃", "⇧", "⌦", "←", "→", "↑", "↓", "⇪"]
   256	    return text.contains(where: { glyphs.contains($0) }) ? .system(size: size, weight: .medium) : Tok.sans(size, medium: true, fixed: true)
   257	}
   258	
   259	/// A small picture of a layout for the list.
   260	struct LayoutThumbnail: View {
   261	    let layout: FerryLayout
   262	
   263	    var body: some View {
   264	        let theme = LayoutTheme(background: layout.background)
   265	        let landscape = layout.orientation == .landscape
   266	        let box = landscape ? CGSize(width: 60, height: 32) : CGSize(width: 30, height: 54)
   267	        Canvas { ctx, size in
   268	            for c in layout.controls {
   269	                let r = CGRect(x: c.frame.x * size.width, y: c.frame.y * size.height, width: c.frame.width * size.width, height: c.frame.height * size.height)
   270	                let side = min(r.width, r.height)
   271	                let round: Bool = switch c.kind {
   272	                case .joystick, .tiltStick: true
   273	                case .button: ControlFace.isRound(CGSize(width: c.frame.width * (landscape ? 734 : 390), height: c.frame.height * (landscape ? 372 : 760)))
   274	                default: false
   275	                }
   276	                let path = round ? Path(ellipseIn: CGRect(x: r.midX - side / 2, y: r.midY - side / 2, width: side, height: side))
   277	                                 : Path(roundedRect: r, cornerRadius: 1)
   278	                ctx.fill(path, with: .color(theme.capFill))
   279	                ctx.stroke(path, with: .color(theme.capEdge), lineWidth: 0.8)
   280	            }
   281	        }
   282	        .frame(width: box.width, height: box.height)
   283	        .background(theme.ground)
   284	        .clipShape(RoundedRectangle(cornerRadius: Tok.corner))
   285	        .overlay(RoundedRectangle(cornerRadius: Tok.corner).stroke(Tok.ink.opacity(0.2), lineWidth: 1))

hook: PreToolUse
hook: PreToolUse Completed
exec
/bin/zsh -lc "rg -n \"func randomToken|randomToken\\(\" FerryHost/Session/PairSession.swift FerryHost/Session/PairingWindow.swift FerryHost -g '*.swift'; nl -ba FerryHost/Session/PairSession.swift | sed -n '1,100p'; rg -n \"struct PairingWindow|enum PairingWindow|final class PairingWindow\" FerryHost -g '*.swift'" in /Users/hatim/Desktop/ferry
 exited 1 in 0ms:
rg: FerryHost/Session/PairingWindow.swift: No such file or directory (os error 2)
FerryHost/Session/HostCore.swift:274:        let token = PairingWindow.randomToken() + PairingWindow.randomToken()
FerryHost/Session/ControlSession.swift:40:    private let sessionID = PairingWindow.randomToken()
     1	import Foundation
     2	import FerryKit
     3	
     4	/// One pairing attempt: token check in the first transport message, then the Allow sheet (PRD PAIR-3).
     5	final class PairSession: @unchecked Sendable {
     6	    let id = UUID()
     7	    let info: ChannelInfo
     8	    let matchCode: String
     9	    private(set) var phoneName = "A phone"
    10	    private(set) var phoneModel = ""
    11	    private(set) var awaitingAllow = false
    12	    private unowned let core: HostCore
    13	    private let channel: SecureChannel
    14	    private var gotHello = false
    15	    var hasHello: Bool { gotHello }
    16	    private var done = false
    17	
    18	    init(core: HostCore, channel: SecureChannel, info: ChannelInfo) {
    19	        self.core = core
    20	        self.channel = channel
    21	        self.info = info
    22	        self.matchCode = MatchCode.from(handshakeHash: info.handshakeHash)
    23	    }
    24	
    25	    func start() {
    26	        channel.attach(
    27	            frames: { [weak self] frame in
    28	                guard let self else { return }
    29	                self.core.queue.async { self.handle(frame) }
    30	            },
    31	            closed: { [weak self] _ in
    32	                guard let self else { return }
    33	                self.done = true
    34	                self.core.pairSessionEnded(self)
    35	            }
    36	        )
    37	    }
    38	
    39	    /// Runs on the core queue.
    40	    private func handle(_ frame: Frame) {
    41	        guard !gotHello else { return }
    42	        gotHello = true
    43	        guard frame.type == .hello, let hello = try? WireJSON.decode(Hello.self, from: frame.payload),
    44	              hello.role == .pair, let token = hello.pairingToken else {
    45	            channel.send(Frame(.goodbye, (try? WireJSON.encode(Goodbye(.protocolError))) ?? Data()), thenClose: true)
    46	            return
    47	        }
    48	        phoneName = String(hello.deviceName.prefix(60))
    49	        phoneModel = String(hello.deviceModel.prefix(60))
    50	        switch core.checkToken(token, from: self) {
    51	        case .accepted:
    52	            awaitingAllow = true
    53	            channel.send(.event, json: HostEvent.pairing(.waitingForAllow))
    54	            core.requestAllow(self)
    55	        case .reused:
    56	            finish(.tokenReused)
    57	        case .wrong, .expired, .closed:
    58	            channel.send(Frame(.goodbye, (try? WireJSON.encode(Goodbye(.tokenInvalid, "This pairing code is no longer valid. Start pairing again on the Mac."))) ?? Data()), thenClose: true)
    59	        }
    60	    }
    61	
    62	    func finish(_ status: PairingStatus) {
    63	        awaitingAllow = false
    64	        channel.send(Frame(.event, (try? WireJSON.encode(HostEvent.pairing(status))) ?? Data()), thenClose: true)
    65	    }
    66	}

hook: PreToolUse
hook: PreToolUse Completed
exec
/bin/zsh -lc "rg -n \"randomToken\" . --glob '*.swift' --glob '"'!build/**'"'; rg -n \"PairingWindow\" FerryHost -g '*.swift'" in /Users/hatim/Desktop/ferry
 succeeded in 0ms:
./FerryHost/Session/HostCore.swift:274:        let token = PairingWindow.randomToken() + PairingWindow.randomToken()
./FerryHost/Session/ControlSession.swift:40:    private let sessionID = PairingWindow.randomToken()
./FerryKit/Sources/FerryKit/Pairing/PairingWindow.swift:25:        self.token = token ?? PairingWindow.randomToken()
./FerryKit/Sources/FerryKit/Pairing/PairingWindow.swift:30:    public static func randomToken() -> Data {
./FerryKit/Tests/FerryKitTests/PairingWindowTests.swift:16:        let tokens = Set((0..<200).map { _ in PairingWindow.randomToken() })
FerryHost/Session/HostCore.swift:56:    private var pairing: PairingWindow?
FerryHost/Session/HostCore.swift:274:        let token = PairingWindow.randomToken() + PairingWindow.randomToken()
FerryHost/Session/HostCore.swift:400:            let window: PairingWindow
FerryHost/Session/HostCore.swift:401:            if pairing?.isOpen == true, let p = pairing, !p.isExpired(at: now) { window = p } else { window = PairingWindow(now: now) }
FerryHost/Session/HostCore.swift:431:    func checkToken(_ token: Data, from session: PairSession) -> PairingWindow.Check {
FerryHost/Session/HostCore.swift:433:        let tombstoned = consumedTokens.contains { PairingWindow.constantTimeEqual($0.token, token) }
FerryHost/Session/HostCore.swift:434:        var result: PairingWindow.Check
FerryHost/Session/ControlSession.swift:40:    private let sessionID = PairingWindow.randomToken()

hook: PreToolUse
hook: PreToolUse Completed
exec
/bin/zsh -lc "nl -ba FerryKit/Sources/FerryKit/Pairing/PairingWindow.swift | sed -n '20,40p'" in /Users/hatim/Desktop/ferry
 succeeded in 0ms:
    20	    public let lifetime: TimeInterval
    21	    public private(set) var consumed = false
    22	    public private(set) var isOpen = true
    23	
    24	    public init(now: TimeInterval, lifetime: TimeInterval = 120, token: Data? = nil) {
    25	        self.token = token ?? PairingWindow.randomToken()
    26	        self.openedAt = now
    27	        self.lifetime = lifetime
    28	    }
    29	
    30	    public static func randomToken() -> Data {
    31	        Data(SymmetricKey(size: .bits128).withUnsafeBytes { Array($0) })
    32	    }
    33	
    34	    public func isExpired(at now: TimeInterval) -> Bool { now - openedAt > lifetime }
    35	
    36	    /// Checks a token from a phone's first transport message and consumes it if valid.
    37	    public mutating func check(_ presented: Data, at now: TimeInterval) -> Check {
    38	        let matches = PairingWindow.constantTimeEqual(presented, token)
    39	        // Reuse of a consumed token is always reported as reuse, whatever else is true now.
    40	        if matches, consumed { return .reused }

hook: PreToolUse
hook: PreToolUse Completed
exec
/bin/zsh -lc 'find FerryKit -maxdepth 2 -type d -name .build -print; find build -maxdepth 3 -type f -perm -111 -print | head -30; find build/DerivedData/Build/Products -maxdepth 4 -type f -perm -111 -print | head -30' in /Users/hatim/Desktop/ferry
 succeeded in 0ms:
FerryKit/.build
build/idle
build/warp
build/where
build/hostctl
build/DerivedData/Build/Products/Debug-iphonesimulator/Ferry.app/__preview.dylib
build/DerivedData/Build/Products/Debug-iphonesimulator/Ferry.app/Ferry
build/DerivedData/Build/Products/Debug-iphonesimulator/Ferry.app/Ferry.debug.dylib

hook: PreToolUse
hook: PreToolUse Completed
exec
/bin/zsh -lc "nl -ba Ferry/Modes/Layouts/PlayEngine.swift | sed -n '225,325p'" in /Users/hatim/Desktop/ferry
 succeeded in 0ms:
   225	            buttonCounts[b] = n - 1
   226	        }
   227	    }
   228	
   229	    // MARK: Touches
   230	
   231	    func began(_ id: UUID, at p: CGPoint, in rect: CGRect, time: TimeInterval) {
   232	        guard !suspended, let c = control(id), let rt = runtimes[id], let l = live[id], !rt.touching else { return }
   233	        rt.touching = true
   234	        rt.start = p
   235	        rt.last = p
   236	        rt.startTime = time
   237	        rt.travel = 0
   238	        rt.fired = false
   239	        switch c.kind {
   240	        case .button(let b):
   241	            l.pressed = true
   242	            feel(light)
   243	            pressButton(b, id: id, rt: rt)
   244	        case .joystick(let s):
   245	            stick(id, s, vector: stickVector(p, rect))
   246	        case .tiltStick:
   247	            // Touching a tilt stick recentres it on the phone's attitude now.
   248	            tiltReference = nil
   249	            l.pressed = true
   250	            feel(medium)
   251	        case .touchRegion(let t):
   252	            l.point = local(p, rect)
   253	            if t.mode == .absolute { rt.pendingAbsolute = local(p, rect) }
   254	        case .clickRegion(let cr):
   255	            l.pressed = true
   256	            feel(light)
   257	            clickBegan(cr, id: id, rt: rt)
   258	        case .scrollRegion:
   259	            l.point = local(p, rect)
   260	        case .slider(let s):
   261	            l.pressed = true
   262	            sliderMoved(s, id: id, rt: rt, position: position(p, rect), first: true)
   263	        }
   264	    }
   265	
   266	    func moved(_ id: UUID, to p: CGPoint, in rect: CGRect) {
   267	        guard let c = control(id), let rt = runtimes[id], let l = live[id], rt.touching else { return }
   268	        let d = CGVector(dx: p.x - rt.last.x, dy: p.y - rt.last.y)
   269	        rt.last = p
   270	        rt.travel = max(rt.travel, hypot(p.x - rt.start.x, p.y - rt.start.y))
   271	        switch c.kind {
   272	        case .joystick(let s):
   273	            stick(id, s, vector: stickVector(p, rect))
   274	        case .touchRegion(let t):
   275	            l.point = local(p, rect, clamp: true)
   276	            if t.mode == .relative {
   277	                rt.pendingMove.dx += d.dx * t.speed
   278	                rt.pendingMove.dy += d.dy * t.speed
   279	            } else {
   280	                rt.pendingAbsolute = local(p, rect, clamp: true)
   281	            }
   282	        case .scrollRegion(let s):
   283	            l.point = local(p, rect, clamp: true)
   284	            if s.axis == .vertical { rt.pendingScroll.dy += d.dy * s.speed } else { rt.pendingScroll.dx += d.dx * s.speed }
   285	        case .slider(let s):
   286	            sliderMoved(s, id: id, rt: rt, position: position(p, rect), first: false)
   287	        case .button, .tiltStick, .clickRegion:
   288	            break
   289	        }
   290	    }
   291	
   292	    func ended(_ id: UUID, at p: CGPoint, time: TimeInterval, cancelled: Bool) {
   293	        guard let c = control(id), let rt = runtimes[id], let l = live[id], rt.touching else { return }
   294	        let isTap = !cancelled && time - rt.startTime < Self.tapTime && rt.travel < Self.tapTravel
   295	        rt.timer?.invalidate()
   296	        rt.timer = nil
   297	        switch c.kind {
   298	        case .button:
   299	            letGo(rt)
   300	            l.pressed = false
   301	        case .joystick(let s):
   302	            withAnimation(.spring(duration: 0.18)) { stick(id, s, vector: .zero) }
   303	        case .tiltStick:
   304	            l.pressed = false
   305	        case .touchRegion(let t):
   306	            flush(id, rt)
   307	            l.point = nil
   308	            if t.tapClicks, isTap { click(.left, count: 1) }
   309	        case .clickRegion(let cr):
   310	            l.pressed = false
   311	            clickEnded(cr, rt: rt, cancelled: cancelled)
   312	        case .scrollRegion:
   313	            flush(id, rt)
   314	            if rt.scrolling { connection?.send(.scroll(dx: 0, dy: 0, phase: cancelled ? .cancelled : .ended, momentum: .none)) }
   315	            rt.scrolling = false
   316	            l.point = nil
   317	        case .slider(let s):
   318	            l.pressed = false
   319	            sliderEnded(s, id: id, rt: rt)
   320	        }
   321	        rt.touching = false
   322	    }
   323	
   324	    // MARK: Buttons (LAY-4, LAY-14, LAY-15)
   325	

codex
Eight checks pass; B1 and B5 still have races.

- **A1 — OK** — ordered per-code tokens preserve each modifier set, hand over with up/down, and `tapKey` restores held state. [Ferry/Modes/Layouts/PlayEngine.swift:158](/Users/hatim/Desktop/ferry/Ferry/Modes/Layouts/PlayEngine.swift:158), [PlayEngine.swift:170](/Users/hatim/Desktop/ferry/Ferry/Modes/Layouts/PlayEngine.swift:170), [PlayEngine.swift:188](/Users/hatim/Desktop/ferry/Ferry/Modes/Layouts/PlayEngine.swift:188)
- **A2 — OK** — button downs/ups are reference-counted per button, and `click` rejects an already-held button. [Ferry/Modes/Layouts/PlayEngine.swift:213](/Users/hatim/Desktop/ferry/Ferry/Modes/Layouts/PlayEngine.swift:213), [PlayEngine.swift:219](/Users/hatim/Desktop/ferry/Ferry/Modes/Layouts/PlayEngine.swift:219), [PlayEngine.swift:455](/Users/hatim/Desktop/ferry/Ferry/Modes/Layouts/PlayEngine.swift:455)
- **A3 — OK** — hit testing resolves the last-rendered/topmost control first, then rejects it if occupied. [Ferry/Modes/Layouts/PlaySurface.swift:94](/Users/hatim/Desktop/ferry/Ferry/Modes/Layouts/PlaySurface.swift:94)
- **A4 — OK** — coordinated reading is capped at 512 KiB + 1, while controls, combos, and sequences are bounded during unkeyed decoding. [Ferry/Modes/Layouts/LayoutLibrary.swift:139](/Users/hatim/Desktop/ferry/Ferry/Modes/Layouts/LayoutLibrary.swift:139), [FerryKit/Sources/FerryKit/Layout/Layout.swift:184](/Users/hatim/Desktop/ferry/FerryKit/Sources/FerryKit/Layout/Layout.swift:184), [ControlAction.swift:139](/Users/hatim/Desktop/ferry/FerryKit/Sources/FerryKit/Layout/ControlAction.swift:139)
- **B1 — NOT OK** — receiver abandonment/move locking is correct, but an old channel’s six-second timeout can resume a replacement channel’s `readyWaiter` because the timeout lacks `channel === ch`. [FerryHost/Files/FileReceiver.swift:115](/Users/hatim/Desktop/ferry/FerryHost/Files/FileReceiver.swift:115), [FerryHost/Session/ControlSession.swift:402](/Users/hatim/Desktop/ferry/FerryHost/Session/ControlSession.swift:402), [Ferry/Connection/FileSender.swift:68](/Users/hatim/Desktop/ferry/Ferry/Connection/FileSender.swift:68)
- **B2 — OK** — every accepted message consumes overhead and one message slot, with chunk/name payload bytes added and both caps enforced before enqueue. [FerryHost/Files/FileReceiver.swift:48](/Users/hatim/Desktop/ferry/FerryHost/Files/FileReceiver.swift:48)
- **B3 — OK** — `oneShotUsed` is set before validation/routing, and the first command installs the 75-second terminal deadline. [FerryHost/Session/ControlSession.swift:237](/Users/hatim/Desktop/ferry/FerryHost/Session/ControlSession.swift:237)
- **B4 — OK** — Shortcut run/cancel keys use the session’s random 128-bit token plus request ID. [FerryHost/Session/CommandRouter.swift:90](/Users/hatim/Desktop/ferry/FerryHost/Session/CommandRouter.swift:90)
- **B5 — NOT OK** — replacement bumps generation, but a rejected old encoder callback leaves its frame in `inFlight`; restart never clears these unacknowledgeable entries, so the new stream can stall and hit the three-second ACK timeout. [FerryHost/Screen/ScreenStreamer.swift:131](/Users/hatim/Desktop/ferry/FerryHost/Screen/ScreenStreamer.swift:131), [ScreenStreamer.swift:231](/Users/hatim/Desktop/ferry/FerryHost/Screen/ScreenStreamer.swift:231), [ScreenStreamer.swift:253](/Users/hatim/Desktop/ferry/FerryHost/Screen/ScreenStreamer.swift:253)
- **B6 — OK** — keyframe requests require matching generation, channel identity, captured connection, and current app connection. [Ferry/Connection/ScreenSession.swift:102](/Users/hatim/Desktop/ferry/Ferry/Connection/ScreenSession.swift:102)

The concrete new regressions are B1’s stale timeout and B5’s orphaned ACK entries. No deadlock or evident Swift 6 isolation/sendability defect found by static inspection.
hook: Stop
hook: Stop Completed
tokens used
106,120
Eight checks pass; B1 and B5 still have races.

- **A1 — OK** — ordered per-code tokens preserve each modifier set, hand over with up/down, and `tapKey` restores held state. [Ferry/Modes/Layouts/PlayEngine.swift:158](/Users/hatim/Desktop/ferry/Ferry/Modes/Layouts/PlayEngine.swift:158), [PlayEngine.swift:170](/Users/hatim/Desktop/ferry/Ferry/Modes/Layouts/PlayEngine.swift:170), [PlayEngine.swift:188](/Users/hatim/Desktop/ferry/Ferry/Modes/Layouts/PlayEngine.swift:188)
- **A2 — OK** — button downs/ups are reference-counted per button, and `click` rejects an already-held button. [Ferry/Modes/Layouts/PlayEngine.swift:213](/Users/hatim/Desktop/ferry/Ferry/Modes/Layouts/PlayEngine.swift:213), [PlayEngine.swift:219](/Users/hatim/Desktop/ferry/Ferry/Modes/Layouts/PlayEngine.swift:219), [PlayEngine.swift:455](/Users/hatim/Desktop/ferry/Ferry/Modes/Layouts/PlayEngine.swift:455)
- **A3 — OK** — hit testing resolves the last-rendered/topmost control first, then rejects it if occupied. [Ferry/Modes/Layouts/PlaySurface.swift:94](/Users/hatim/Desktop/ferry/Ferry/Modes/Layouts/PlaySurface.swift:94)
- **A4 — OK** — coordinated reading is capped at 512 KiB + 1, while controls, combos, and sequences are bounded during unkeyed decoding. [Ferry/Modes/Layouts/LayoutLibrary.swift:139](/Users/hatim/Desktop/ferry/Ferry/Modes/Layouts/LayoutLibrary.swift:139), [FerryKit/Sources/FerryKit/Layout/Layout.swift:184](/Users/hatim/Desktop/ferry/FerryKit/Sources/FerryKit/Layout/Layout.swift:184), [ControlAction.swift:139](/Users/hatim/Desktop/ferry/FerryKit/Sources/FerryKit/Layout/ControlAction.swift:139)
- **B1 — NOT OK** — receiver abandonment/move locking is correct, but an old channel’s six-second timeout can resume a replacement channel’s `readyWaiter` because the timeout lacks `channel === ch`. [FerryHost/Files/FileReceiver.swift:115](/Users/hatim/Desktop/ferry/FerryHost/Files/FileReceiver.swift:115), [FerryHost/Session/ControlSession.swift:402](/Users/hatim/Desktop/ferry/FerryHost/Session/ControlSession.swift:402), [Ferry/Connection/FileSender.swift:68](/Users/hatim/Desktop/ferry/Ferry/Connection/FileSender.swift:68)
- **B2 — OK** — every accepted message consumes overhead and one message slot, with chunk/name payload bytes added and both caps enforced before enqueue. [FerryHost/Files/FileReceiver.swift:48](/Users/hatim/Desktop/ferry/FerryHost/Files/FileReceiver.swift:48)
- **B3 — OK** — `oneShotUsed` is set before validation/routing, and the first command installs the 75-second terminal deadline. [FerryHost/Session/ControlSession.swift:237](/Users/hatim/Desktop/ferry/FerryHost/Session/ControlSession.swift:237)
- **B4 — OK** — Shortcut run/cancel keys use the session’s random 128-bit token plus request ID. [FerryHost/Session/CommandRouter.swift:90](/Users/hatim/Desktop/ferry/FerryHost/Session/CommandRouter.swift:90)
- **B5 — NOT OK** — replacement bumps generation, but a rejected old encoder callback leaves its frame in `inFlight`; restart never clears these unacknowledgeable entries, so the new stream can stall and hit the three-second ACK timeout. [FerryHost/Screen/ScreenStreamer.swift:131](/Users/hatim/Desktop/ferry/FerryHost/Screen/ScreenStreamer.swift:131), [ScreenStreamer.swift:231](/Users/hatim/Desktop/ferry/FerryHost/Screen/ScreenStreamer.swift:231), [ScreenStreamer.swift:253](/Users/hatim/Desktop/ferry/FerryHost/Screen/ScreenStreamer.swift:253)
- **B6 — OK** — keyframe requests require matching generation, channel identity, captured connection, and current app connection. [Ferry/Connection/ScreenSession.swift:102](/Users/hatim/Desktop/ferry/Ferry/Connection/ScreenSession.swift:102)

The concrete new regressions are B1’s stale timeout and B5’s orphaned ACK entries. No deadlock or evident Swift 6 isolation/sendability defect found by static inspection.
