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
session id: 01a12764-849b-7dd2-bdcd-ba5401f48bc4
--------
user
Code review of Ferry milestones M2 to M4 and M3b (read docs/PRD.md sections 6.4 to 6.10, 6.12, 9 for intent; docs/spikes/screen.md for the screen pipeline recipe). Review for correctness bugs, security holes against the PRD (especially the secondary-channel token rules in section 9 and the file rules in FILE-1), Swift 6 data races, deadlocks, leaks, and resource exhaustion: FerryHost/Screen/ScreenStreamer.swift, FerryHost/Files/FileReceiver.swift, FerryHost/Focus/FocusWatcher.swift, FerryHost/Session/HostCore.swift (token issue/claim, startSecondary), FerryHost/Session/ControlSession.swift (attachVideo, attachBulk, command routing), FerryHost/Session/CommandRouter.swift, FerryHost/Apps/Apps.swift, FerryHost/Media/Audio.swift, FerryKit/Sources/FerryKit/Wire/Video.swift, FerryKit/Sources/FerryKit/Wire/Bulk.swift, Ferry/Connection/ScreenSession.swift, Ferry/Connection/FileSender.swift, Ferry/Intents/FerryIntents.swift, Ferry/Modes/Screen.swift, Ferry/Modes/Keyboard.swift. Report only real problems with file:line, severity (blocker/major/minor), a concrete failure scenario, and the fix. Skip style. Under 1200 words.
warning: Ignoring unknown `features` requirement `ultrafast_mode` from requirements layers: enterprise-managed requirements Fast mode access (rbac-fast-mode), enterprise-managed requirements Ultra Fast mode access (rbac-ultrafast-mode), enterprise-managed requirements Computer History access (rbac-computer-history)
warning: Ignoring unknown `features` requirement `ultrafast_mode` from requirements layers: enterprise-managed requirements Fast mode access (rbac-fast-mode), enterprise-managed requirements Ultra Fast mode access (rbac-ultrafast-mode), enterprise-managed requirements Computer History access (rbac-computer-history)
warning: Under-development features enabled: artifact. Under-development features are incomplete and may behave unpredictably. To suppress this warning, set `suppress_unstable_features_warning = true` in /Users/hatim/.codex/config.toml.
hook: SessionStart
hook: SessionStart Completed
hook: UserPromptSubmit
hook: UserPromptSubmit Completed
codex
I’ll read the specified PRD/spike sections first, then trace the listed host/client paths against those requirements. I’ll keep the output strictly to actionable findings with exact locations and concrete fixes.
hook: PreToolUse
hook: PreToolUse
hook: PreToolUse
hook: PreToolUse Completed
hook: PreToolUse Completed
hook: PreToolUse Completed
exec
/bin/zsh -lc "nl -ba docs/spikes/screen.md | sed -n '1,260p'" in /Users/hatim/Desktop/ferry
 succeeded in 0ms:
     1	# Spike (a): Mac screen to iPhone pipeline, measured
     2	
     3	Run 2026-10-10 on the MacBook Air M4 (16 GB), macOS 26.5.1 (25F80), Xcode 26.6, Swift 6.3.3 in Swift 6 language mode. Code: `spikes/screen/Spike.swift`, built by `spikes/screen/build.sh`. Raw logs: `spikes/screen/build/logs/` (gitignored, numbers only). No frame, screenshot or bitstream was written to disk; the pointer, keyboard and settings were not touched.
     4	
     5	## Summary (2 minutes)
     6	
     7	| # | Question | Answer | Key number |
     8	|---|---|---|---|
     9	| 1 | Does ScreenCaptureKit give 1920x1080 420v from the 4K display at up to 60 fps with queueDepth 3? | Yes, capped at 30 fps on this display | The TV runs 3840x2160 at **30 Hz**, so delivery peaks at 30.0 fps (605 frames in 20.2 s). 60 fps capture could not be tested here |
    10	| 2 | On a static screen, how many complete vs idle frames? | Complete frames follow on-screen change; idle frames carry no pixels | 20 s runs: 384 complete + 184 idle (18.4 fps), and 605 complete + 0 idle (30 fps) when an overlay was animating. Only `complete` and `idle` statuses were ever seen |
    11	| 3 | Does H.264 low-latency hardware encode work with High profile? | Yes | Encode p50 **6.4 to 6.8 ms**, p95 7.0 to 9.5 ms on 60 fps synthetic frames. High, Main, Constrained High, Constrained Baseline and Baseline all accepted and emitted |
    12	| 4 | Is the hardware encoder used? | Yes (confirmed indirectly) | `UsingHardwareAcceleratedVideoEncoder` returns -12900 (unsupported) in low-latency mode. `RequireHardwareAcceleratedVideoEncoder` succeeds, and a software-only low-latency session fails with -12902 ("Low latency RC mode requires hardware encoder") |
    13	| 5 | Does HEVC low-latency work, and is it better? | Yes, and yes | Text scroll at 720 px/s: P-frame p95 **12.3 kB vs 15.7 kB** (H.264), max 22 vs 60 kB, 3.85 vs 4.84 Mbps, luma PSNR 54.6 vs 50.5 dB. Same latency (p50 6.9 ms) |
    14	| 6 | Can the Mac decode the stream with VTDecompressionSession from AVCC samples? | Yes, hardware decoder | Decode p50 **0.6 to 1.5 ms**, p95 0.7 to 2.3 ms |
    15	| 7 | Can a receiver start from one keyframe plus parameter sets alone? | Yes | Late join at a keyframe: 60/60 frames decoded, 0 errors. P-frames fed without a keyframe return explicit errors (-12909 H.264, -17694 HEVC) and decoding recovers at the next keyframe |
    16	| 8 | Can the zoom region change live with `updateConfiguration`, without stalls, errors or a new encoder session? | Yes | 196 region changes at 2 Hz: 0 errors, 0 stalls, the same encoder and decoder session throughout. First frame showing the new region arrives p50 **71 to 90 ms**, p95 ≤ 103 ms after the call |
    17	| 9 | Can the region follow the pointer (continuous updates)? | Yes | About **29 updates/s** sustained. New region visible p50 51 ms, p95 68 ms after the call; 5 of 1,153 updates were superseded before they rendered |
    18	| 10 | Should a zoom jump force a keyframe? | Yes | Without one, the first frame after a jump is a P-frame of up to **290 kB** (p50 128 kB). With one, it is a keyframe of at most 63 kB (p50 58 kB) |
    19	| 11 | Pipeline latency on the Mac, capture to encoded and to decoded? | Measured | SCStream callback to encoder output p50 **10.2 ms**, p95 10.6 ms; callback to decoder output p50 **10.9 ms**, p95 11.4 ms (pan run). The frame's own timestamp lies about 26 ms after the callback, so decode finishes about 15 ms before the Mac itself shows that frame |
    20	| 12 | Warnings, deprecations or permission prompts on macOS 26.5? | None from our code | 0 compiler warnings in strict Swift 6, even without `@preconcurrency`. No permission prompt (the terminal's grant covered it). Gotcha: `PrioritizeEncodingSpeedOverQuality` is rejected in low-latency mode |
    21	
    22	**Recommendation in one line:** HEVC Main with low-latency rate control, hardware required, 8 Mbps average, keyframes only on request (stream start, phone request, zoom jump), parameter sets sent with every keyframe, one `SCStream` whose `sourceRect` is updated in place for zoom. H.264 High stays as the fallback on the same code path. Details below.
    23	
    24	## Words used here
    25	
    26	- **Keyframe (IDR):** a frame that decodes on its own. **P-frame:** a frame that only stores changes from earlier frames, so it needs them to decode.
    27	- **Parameter sets (SPS, PPS, and VPS for HEVC):** a few dozen bytes describing the stream (size, profile, colour). A decoder needs them before the first keyframe.
    28	- **AVCC:** each NAL unit (compressed chunk) is prefixed by its 4-byte length. This is what VideoToolbox produces and consumes. The alternative, Annex B, uses start codes; it is not needed here.
    29	- **LLRC:** VideoToolbox low-latency rate control (`kVTVideoEncoderSpecification_EnableLowLatencyRateControl`).
    30	- **PSNR:** how close the decoded luma is to the source, in dB; higher is closer. As a rough rule of thumb, differences above about 45 dB are hard to see.
    31	
    32	## Setup as found
    33	
    34	- One active display: "Beyond TV", display ID 3, 1920x1080 points, 3840x2160 pixels, `CGDisplayMode.refreshRate` = **30.0 Hz**. The built-in panel (ID 1) is online but inactive and mirrors the TV at 60 Hz (lid closed). `SCShareableContent` lists one display.
    35	- The screen was near static. A small animated overlay was present (a Hammerspoon window appeared in the window list during one run), and dirty-rect area per frame varied from 0% to 60% of the screen. So the static numbers describe this screen as it was, with a little motion on it.
    36	- Encoders reported by `VTCopyVideoEncoderList`: `ave.avc` and `ave.hevc` (hardware), plus software `h264` and `hevc.vcp`. Low-latency mode selects separate encoders: `com.apple.videotoolbox.videoencoder.h264.rtvc` and `...hevc.rtvc`.
    37	
    38	## Method
    39	
    40	One Swift command-line program, `screenspike <mode>`, compiled with `swiftc -O -swift-version 6`.
    41	
    42	| Mode | What it does | Length |
    43	|---|---|---|
    44	| `info` | Display modes, SCShareableContent, encoder list, supported properties with and without LLRC, macOS 26 presets | instant |
    45	| `profiles` | Every H.264 profile and HEVC Main under LLRC, plus non-LLRC and hardware-required or software-only variants; reads the profile back from the emitted SPS | 60 frames each |
    46	| `params` | Encodes 120 frames with keyframes at 0 and 60, then decodes three ways: late join at keyframe 60, join at P-frame 30 waiting for a keyframe, and join at P-frame 30 decoding anyway. Repeated with session colour tags | 120 frames x 4 |
    47	| `probe` | Capture only, prints every frame's attachments while `sourceRect` changes | 4.5 s |
    48	| `sharp` | First complete frame for full display and a 960x540 pt region under `captureResolution` automatic, best and nominal; computes a luma gradient sharpness value in memory | 6 short streams |
    49	| `static` | Capture + H.264 encode + decode, then capture + HEVC encode + decode | 20 s each |
    50	| `zoom`, `zoom2` | Capture + encode + decode while `updateConfiguration` changes `sourceRect` every 500 ms through 9 positions of a 960x540 pt region, with full screen every 4th step. H.264 and HEVC, with and without a forced keyframe on region change | 25 s each |
    51	| `pan` | Same, but the region moves on a smooth path and the next update is sent as soon as the previous one completes (about 29/s) | 20 s each |
    52	| `synth` | Synthetic 1920x1080 420v IOSurface frames paced at 60 fps: "gradient" (moving gradients plus a window-sized block sliding across) and "scroll" (a text-like page scrolling at 720 px/s with a static toolbar and sidebar). H.264, HEVC, H.264 without LLRC, and both with `PrioritizeEncodingSpeedOverQuality` | 25 s each (1,500 frames) |
    53	| `cadence` | Synthetic scroll paced at 30 fps with ExpectedFrameRate 60 vs 30 | 15 s each |
    54	| `surface` | Pan capture three ways: encode the SCK buffer directly, lock it first, or copy it into an own buffer first | 15 s each |
    55	
    56	How things were measured:
    57	
    58	- All times come from `mach_absolute_time`. Encode latency runs from just before `VTCompressionSessionEncodeFrame` to the start of its output handler. Decode latency runs from just before `VTDecompressionSessionDecodeFrame` (asynchronous flag) to its output handler.
    59	- The receiver is written the way the phone will work. It copies the encoder's output bytes (AVCC) into a fresh block buffer and takes parameter sets from the encoder's format description on each keyframe only. It builds its own format description from those bytes alone with `CMVideoFormatDescriptionCreateFrom{H264,HEVC}ParameterSets` and decodes on its own serial queue. Every decode in every scenario went through that path.
    60	- Pipeline origin for captured frames is `SCStreamFrameInfo.displayTime`, which turned out to equal the sample PTS. The SCStream callback time is reported alongside it, for the reason in Gotcha 2.
    61	- A region change counts as arrived when a complete frame's `SCStreamFrameInfo.screenRect` equals the requested `sourceRect` (within 1.5 pt).
    62	- PSNR was computed against the regenerated synthetic source on every 15th decoded frame, in memory only.
    63	- Permission prompts were watched for by diffing the on-screen window list (owner, layer and size only) before and after each run, and by reading the process's unified log.
    64	
    65	## Raw numbers
    66	
    67	### 1. Capture (ScreenCaptureKit)
    68	
    69	SCStreamConfiguration: 1920x1080, `minimumFrameInterval` 1/60, `420v`, `queueDepth` 3, cursor shown, colour matrix 709. Frames arrive as IOSurface-backed 1920x1080 `420v` buffers tagged BT.709 (primaries, transfer and matrix), plus the TV's ICC colour space.
    70	
    71	| Run | Wall s | Complete | Idle | Complete fps | Callbacks/s | Interval between complete frames p50 / p95 / max ms |
    72	|---|---|---|---|---|---|---|
    73	| static, H.264 encoding | 20.8 | 384 | 184 | 18.4 | 27.3 | 33.6 / 169.5 / 281.1 |
    74	| static, HEVC encoding | 20.2 | 605 | 0 | 30.0 | 30.0 | 33.3 / 35.2 / 43.5 |
    75	| zoom 2 Hz, H.264 | 25.1 | 548 | 204 | 21.9 | 30.0 | 33.3 / 100.7 / 529.2 |
    76	| pan 29 Hz, H.264 | 20.0 | 584 | about 16 | 29.2 | 30.0 | 33.4 / 35.9 / 70.3 |
    77	| pan 29 Hz, HEVC | 20.0 | 588 | about 13 | 29.4 | 30.0 | 33.4 / 36.1 / 70.1 |
    78	
    79	- `startCapture()` returned in 34 to 64 ms and `stopCapture()` in 2 to 13 ms. No `didStopWithError` in any run.
    80	- Idle frames carry no image buffer and no rect attachments. Statuses `blank`, `suspended`, `started` and `stopped` never appeared.
    81	- `displayTime` equals the sample PTS (difference 0.00 ms in every frame). The callback arrives **p50 26 to 27 ms before** that time (range 13 to 30 ms before).
    82	- Frame attachments: full display gives `contentScale` 0.5 and `scaleFactor` 2.0. A 960x540 pt region gives `contentScale` 1.0, which means the region is captured at native 2x pixels, 1:1 into the 1920x1080 output.
    83	- Sharpness (mean absolute luma gradient, first frame):
    84	
    85	| Source | automatic | best | nominal |
    86	|---|---|---|---|
    87	| Full display 1920x1080 pt into 1920x1080 px | 5.03 | 7.80 | 7.79 |
    88	| Region 960x540 pt into 1920x1080 px | 4.34 | 4.34 | 4.34 |
    89	
    90	For zoom regions the setting does not matter (identical pixels). For full screen, `.best` and `.nominal` keep about 55% more high-frequency detail than the default `.automatic`. Whether that reads as crisper text or as aliasing needs a look on the phone.
    91	
    92	### 2. Encoder setup and profiles (H.264 and HEVC, 1920x1080)
    93	
    94	| Configuration | Encoder ID | Profile emitted (parsed from SPS) | Parameter sets | Per-frame latency p50, one frame at a time |
    95	|---|---|---|---|---|
    96	| H.264 LLRC High_AutoLevel | `h264.rtvc` | High (100), level 4.2 | SPS 21 B, PPS 4 B | 6.6 ms |
    97	| H.264 LLRC Main_AutoLevel | `h264.rtvc` | Main (77), level 4.2 | SPS 20 B, PPS 4 B | 7.8 ms |
    98	| H.264 LLRC ConstrainedHigh_AutoLevel | `h264.rtvc` | Constrained High (100, flags 0x0C) | 21 B, 4 B | 7.8 ms |
    99	| H.264 LLRC ConstrainedBaseline_AutoLevel | `h264.rtvc` | Constrained Baseline (66, flags 0xC0) | 20 B, 4 B | 7.7 ms |
   100	| H.264 LLRC Baseline_AutoLevel | `h264.rtvc` | Baseline (66) | 20 B, 4 B | 7.8 ms |
   101	| H.264 non-LLRC High | `ave.avc` | High (100), level 4.2 | SPS 12 B, PPS 4 B | 5.3 ms |
   102	| HEVC LLRC Main_AutoLevel | `hevc.rtvc` | Main, Main tier, level 4.1, 2 sub-layers | VPS 26 B, SPS 48 B, PPS 7 B | 8.2 ms |
   103	| HEVC non-LLRC Main | `ave.hevc` | Main, level 4.1, 1 sub-layer | VPS 24 B, SPS 37 B, PPS 7 B | 5.4 ms |
   104	| H.264 / HEVC LLRC + RequireHardwareAcceleratedVideoEncoder | `rtvc` | as above | as above | 7.8 / 8.2 ms |
   105	| H.264 / HEVC LLRC + EnableHardwareAcceleratedVideoEncoder=false | none | session create fails -12902 | | |
   106	
   107	All encoder property sets returned ok, except `PrioritizeEncodingSpeedOverQuality`, which returned -12900 under LLRC. Readback on the LLRC sessions: RealTime 1, AllowFrameReordering 0, AverageBitRate 8000000, MaxKeyFrameInterval 36000, BaseLayerFrameRateFraction -1 (temporal layering off), `MaxFrameDelayCount` and `UsingHardwareAcceleratedVideoEncoder` unsupported. macOS 26 `SupportedPresetDictionaries` offers only `VideoConferencing`: AverageBitRate 11118750, RealTime 1, EnableLTR 1 for H.264 and 0 for HEVC.
   108	
   109	(One-at-a-time latency includes a `CompleteFrames` call per frame. Use the streaming numbers below for real latency.)
   110	
   111	### 3. Synthetic motion, 1920x1080 at 60 fps, 1,500 frames per row
   112	
   113	Keyframe forced every 300 frames; no other keyframes occurred.
   114	
   115	| Content, codec | Encode p50 / p95 / max ms | Keyframe kB p50 (max) | P-frame kB p50 / p95 / max | Avg Mbps | Decode p50 / p95 ms | Frame ready to decoded p50 / p95 ms | Luma PSNR p50 (min) dB |
   116	|---|---|---|---|---|---|---|---|
   117	| gradient, H.264 LLRC High | 6.41 / 6.96 / 62.7 | 6.1 (6.5) | 14.8 / 20.5 / 24.6 | 7.14 | 1.54 / 1.89 | 8.07 / 8.96 | 61.9 (54.4) |
   118	| gradient, HEVC LLRC Main | 6.98 / 9.12 / 35.6 | 6.5 (6.6) | 11.9 / 17.6 / 24.1 | 6.20 | 1.14 / 1.54 | 8.31 / 10.42 | 56.2 (52.9) |
   119	| scroll, H.264 LLRC High | 6.80 / 9.50 / 29.4 | 270.8 (280.9) | 9.2 / 15.7 / 60.4 | 4.84 | 1.20 / 1.55 | 8.24 / 11.06 | 50.5 (35.8) |
   120	| scroll, HEVC LLRC Main | 6.87 / 7.76 / 40.1 | 278.7 (289.6) | 7.3 / 12.3 / 22.1 | 3.85 | 1.11 / 1.46 | 8.10 / 9.44 | 54.6 (36.6) |
   121	| scroll, H.264 High without LLRC | 9.56 / 11.07 / 25.0 | 683.6 (740.3) | 11.0 / 17.7 / 45.7 | 6.02 | 1.21 / 1.81 | 10.83 / 12.95 | 55.7 (41.3) |
   122	| scroll, either codec + PrioritizeEncodingSpeedOverQuality | identical to the row without it: the property is rejected and the output is byte-identical | | | | | | |
   123	
   124	Cadence check (scroll, paced at 30 fps, 450 frames): H.264 LLRC encode p50 6.35 ms (ExpectedFrameRate 60) vs 6.73 ms (30). HEVC 7.02 vs 7.31 ms. H.264 without LLRC 10.06 ms. ExpectedFrameRate made no material difference. With ExpectedFrameRate 30, keyframes came out about 30% larger (H.264 363 vs 281 kB, HEVC 377 vs 290 kB), since the per-frame budget doubles.
   125	
   126	Encoder output to decoder output (queue hop, sample-buffer build, decode) was p50 1.2 to 1.6 ms, p95 1.6 to 2.0 ms. Process CPU over these runs was 7 to 10% of one core, including the synthetic fill and PSNR. The encoder itself runs out of process (Gotcha 13).
   127	
   128	### 4. Captured screen through encoder and decoder (the full Mac-side pipeline)
   129	
   130	| Run | Codec | Encode p50 / p95 / max ms | Keyframe kB | P-frame kB p50 / p95 / max | Avg Mbps | Decode p50 / p95 ms | Callback to encoded p50 / p95 ms | Callback to decoded p50 / p95 ms | displayTime to decoded p50 / p95 ms |
   131	|---|---|---|---|---|---|---|---|---|---|
   132	| static | H.264 | 9.96 / 10.93 / 35.6 | 78.9 | 1.6 / 9.1 / 112.9 | 0.50 | 0.82 / 1.42 | 9.99 / 11.04 | 10.96 / 12.56 | -16.5 / -4.5 |
   133	| static | HEVC | 10.35 / 11.33 / 23.2 | 53.8 | 1.7 / 23.5 / 77.1 | 1.45 | 0.74 / 1.38 | 10.39 / 11.43 | 11.17 / 12.97 | -16.1 / -13.7 |
   134	| zoom 2 Hz | H.264 | 7.62 / 10.27 / 32.5 | 59.1 | 2.3 / 82.6 / 289.6 | 2.85 | 0.84 / 2.28 | 7.66 / 10.36 | 8.64 / 12.20 | -19.1 / -11.4 |
   135	| zoom 2 Hz, key on change | H.264 | 9.79 / 11.59 / 37.1 | 50 keys, p50 57.9, max 62.8 | 3.3 / 32.9 / 35.8 | 2.10 | 1.13 / 1.81 | 9.86 / 11.67 | 11.17 / 13.14 | -12.4 / -8.5 |
   136	| zoom 2 Hz | HEVC | 10.12 / 11.94 / 27.3 | 61.4 | 1.0 / 53.2 / 149.1 | 1.68 | 0.79 / 1.43 | 10.18 / 12.00 | 11.17 / 13.20 | -12.0 / -8.0 |
   137	| zoom 2 Hz, key on change | HEVC | 8.20 / 11.07 / 25.8 | 50 keys, p50 51.4, max 64.5 | 1.6 / 27.1 / 36.5 | 1.47 | 0.98 / 1.49 | 8.27 / 11.15 | 9.47 / 12.46 | -18.0 / -12.2 |
   138	| pan 29 Hz | H.264 | 10.19 / 10.63 / 35.0 | 53.7 | 2.3 / 12.8 / 21.5 | 0.95 | 0.68 / 0.80 | 10.21 / 10.65 | 10.94 / 11.37 | -14.9 / -12.5 |
   139	| pan 29 Hz | HEVC | 10.55 / 10.93 / 24.6 | 49.5 | 1.1 / 5.6 / 52.3 | 0.46 | 0.63 / 0.71 | 10.57 / 10.96 | 11.24 / 11.67 | -14.5 / -12.1 |
   140	
   141	- Every run: 0 encode errors, 0 dropped frames, 0 decode errors, 0 unrequested keyframes, 0 parameter-set changes, one decoder session, all output 1920x1080. Process CPU 1.8 to 2.8% of one core.
   142	- Captured frames encode in about 10 ms vs 6.5 ms for synthetic ones. The SCK surface is not finished when the callback fires: locking it waited p50 2.3 ms (max 3.6 ms). With the lock or a copy done first, encode took 7.8 to 8.0 ms, but callback to encoded stayed 10.2 to 10.4 ms in all three variants. About 10 ms from callback to encoded is the floor here, and copying buys nothing.
   143	
   144	### 5. Live region change (zoom)
   145	
   146	| Run | Updates | `updateConfiguration` call to completion p50 / p95 / max ms | Call to first frame with new rect p50 / p95 / max ms | Completion to that frame p50 / p95 ms | Old-rect frames after the call | Errors |
   147	|---|---|---|---|---|---|---|
   148	| zoom 2 Hz H.264 | 49 | 57.8 / 67.4 / 68.9 | 71.4 / 103.3 / 106.4 | 27.1 / 38.2 | 0 to 3 per change | 0 |
   149	| zoom 2 Hz H.264, key on change | 49 | 51.0 / 62.6 / 73.0 | 80.5 / 92.7 / 102.0 | 27.8 / 36.5 | 0 to 3 | 0 |
   150	| zoom 2 Hz HEVC | 49 | 61.6 / 65.0 / 66.1 | 90.5 / 99.0 / 99.9 | 31.3 / 35.5 | 0 to 3 | 0 |
   151	| zoom 2 Hz HEVC, key on change | 49 | 57.8 / 63.0 / 63.3 | 86.8 / 91.7 / 101.0 | 27.5 / 37.7 | 0 to 3 | 0 |
   152	| pan H.264 (28.7 updates/s) | 575 | 30.6 / 38.4 / 56.4 | 50.6 / 67.7 / 82.3 | 19.5 / 31.3 | (overlapping) | 0; 3 never rendered |
   153	| pan HEVC (28.9 updates/s) | 578 | 31.3 / 37.4 / 47.8 | 51.0 / 67.5 / 82.8 | 19.6 / 31.2 | (overlapping) | 0; 2 never rendered |
   154	
   155	- Every region change produced a fresh complete frame, even with nothing moving on screen.
   156	- No stall: the longest gap between complete frames during pan was 70 ms, which is two display frames at 30 Hz.
   157	- The encoder session simply continued. The output size stays 1920x1080, the parameter sets never changed, and the decoder accepted every frame.
   158	- Without a forced keyframe, the first frame of a new region was p50 128 kB, p95 237 kB, max 290 kB for H.264, and p50 70 kB, max 149 kB for HEVC. Those are P-frames larger than a keyframe of the same screen (50 to 92 kB).
   159	
   160	### 6. Parameter sets and late join (synthetic scroll, 120 frames, keyframes at 0 and 60)
   161	
   162	| Receiver | H.264 | HEVC |
   163	|---|---|---|
   164	| Format description built from parameter sets alone | ok (status 0), 1920x1080 | ok, 1920x1080 |
   165	| Starts at keyframe 60 with its parameter sets only | 60 decoded, 0 errors | 60 decoded, 0 errors |
   166	| Starts at P-frame 30, drops frames until a keyframe | skipped 30, then 60 decoded | same |
   167	| Starts at P-frame 30 and decodes anyway | 30 errors -12909 (`kVTVideoDecoderBadDataErr`), recovers at keyframe 60 | 30 errors -17694 (`kVTVideoDecoderReferenceMissingErr`), recovers at 60 |
   168	| NAL units inside samples | keyframe: one IDR slice (type 5); P: type 1. No SPS, PPS or SEI in band | keyframe: IDR_N_LP (type 20); P: TRAIL_R (type 1) |
   169	| Colour in the stream without session colour properties | none (pixel-buffer 709 attachments are not carried) | none |
   170	| Colour with session ColorPrimaries, TransferFunction and YCbCrMatrix set to 709 | ITU_R_709_2 for all three, present in the rebuilt format description | same |
   171	
   172	## Settings that worked
   173	
   174	Capture:
   175	
   176	```swift
   177	let c = SCStreamConfiguration()
   178	c.width = 1920; c.height = 1080                       // fixed for the whole session, zoom included
   179	c.minimumFrameInterval = CMTime(value: 1, timescale: 60)
   180	c.pixelFormat = kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange   // '420v'
   181	c.queueDepth = 3
   182	c.showsCursor = true
   183	c.colorMatrix = kCVImageBufferYCbCrMatrix_ITU_R_709_2
   184	// zoom: c.sourceRect = CGRect(x:, y:, width: 960, height: 540)  (points, display coordinates)
   185	let stream = SCStream(filter: SCContentFilter(display: display, excludingWindows: []), configuration: c, delegate: self)
   186	try stream.addStreamOutput(self, type: .screen, sampleHandlerQueue: queue)
   187	try await stream.startCapture()
   188	try await stream.updateConfiguration(newConfigWithNewSourceRect)   // live zoom, same stream
   189	```
   190	
   191	Encoder (same for both codecs, codec type and profile swapped):
   192	
   193	```swift
   194	let spec: [CFString: Any] = [
   195	    kVTVideoEncoderSpecification_EnableLowLatencyRateControl: true,
   196	    kVTVideoEncoderSpecification_RequireHardwareAcceleratedVideoEncoder: true]   // session creation fails without a hardware encoder
   197	VTCompressionSessionCreate(allocator: nil, width: 1920, height: 1080,
   198	    codecType: kCMVideoCodecType_HEVC,              // or kCMVideoCodecType_H264
   199	    encoderSpecification: spec as CFDictionary,
   200	    imageBufferAttributes: [kCVPixelBufferPixelFormatTypeKey: kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange,
   201	                            kCVPixelBufferWidthKey: 1920, kCVPixelBufferHeightKey: 1080,
   202	                            kCVPixelBufferIOSurfacePropertiesKey: [:]] as CFDictionary,
   203	    compressedDataAllocator: nil, outputCallback: nil, refcon: nil, compressionSessionOut: &session)
   204	VTSessionSetProperty(s, key: kVTCompressionPropertyKey_RealTime, value: kCFBooleanTrue)
   205	VTSessionSetProperty(s, key: kVTCompressionPropertyKey_AllowFrameReordering, value: kCFBooleanFalse)
   206	VTSessionSetProperty(s, key: kVTCompressionPropertyKey_ProfileLevel, value: kVTProfileLevel_HEVC_Main_AutoLevel)
   207	                                                   // H.264: kVTProfileLevel_H264_High_AutoLevel
   208	VTSessionSetProperty(s, key: kVTCompressionPropertyKey_AverageBitRate, value: 8_000_000 as CFNumber)
   209	VTSessionSetProperty(s, key: kVTCompressionPropertyKey_ExpectedFrameRate, value: 60 as CFNumber)
   210	VTSessionSetProperty(s, key: kVTCompressionPropertyKey_MaxKeyFrameInterval, value: 36_000 as CFNumber)
   211	VTSessionSetProperty(s, key: kVTCompressionPropertyKey_MaxKeyFrameIntervalDuration, value: 600 as CFNumber)
   212	VTSessionSetProperty(s, key: kVTCompressionPropertyKey_ColorPrimaries, value: kCVImageBufferColorPrimaries_ITU_R_709_2)
   213	VTSessionSetProperty(s, key: kVTCompressionPropertyKey_TransferFunction, value: kCVImageBufferTransferFunction_ITU_R_709_2)
   214	VTSessionSetProperty(s, key: kVTCompressionPropertyKey_YCbCrMatrix, value: kCVImageBufferYCbCrMatrix_ITU_R_709_2)
   215	VTCompressionSessionPrepareToEncodeFrames(s)
   216	// per frame; keyframe on demand:
   217	let props = forceKey ? [kVTEncodeFrameOptionKey_ForceKeyFrame: true] as CFDictionary : nil
   218	VTCompressionSessionEncodeFrame(s, imageBuffer: sckPixelBuffer, presentationTimeStamp: sample.presentationTimeStamp,
   219	                                duration: .invalid, frameProperties: props, infoFlagsOut: nil) { status, flags, sb in ... }
   220	// keyframe = sample attachment kCMSampleAttachmentKey_NotSync absent;
   221	// parameter sets: CMVideoFormatDescriptionGet{H264,HEVC}ParameterSetAtIndex on CMSampleBufferGetFormatDescription(sb)
   222	```
   223	
   224	Receiver (the phone's path, run here on the Mac):
   225	
   226	```swift
   227	// on a keyframe: build the format description from the raw parameter sets
   228	CMVideoFormatDescriptionCreateFromHEVCParameterSets(allocator: kCFAllocatorDefault, parameterSetCount: 3,
   229	    parameterSetPointers: ptrs, parameterSetSizes: sizes, nalUnitHeaderLength: 4, extensions: nil, formatDescriptionOut: &fd)
   230	// (H.264: CMVideoFormatDescriptionCreateFromH264ParameterSets, count 2, nalUnitHeaderLength 4)
   231	// if the session exists and VTDecompressionSessionCanAcceptFormatDescription(session, formatDescription: fd), keep it
   232	VTDecompressionSessionCreate(allocator: nil, formatDescription: fd,
   233	    decoderSpecification: [kVTVideoDecoderSpecification_EnableHardwareAcceleratedVideoDecoder: true] as CFDictionary,  // macOS only
   234	    imageBufferAttributes: [kCVPixelBufferPixelFormatTypeKey: kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange,
   235	                            kCVPixelBufferIOSurfacePropertiesKey: [:]] as CFDictionary,
   236	    outputCallback: nil, decompressionSessionOut: &session)
   237	VTSessionSetProperty(session, key: kVTDecompressionPropertyKey_RealTime, value: kCFBooleanTrue)
   238	// per frame: CMBlockBuffer holding the received AVCC bytes -> CMSampleBufferCreateReady(... fd, timing with PTS ...)
   239	// set kCMSampleAttachmentKey_NotSync on P-frames; then
   240	VTDecompressionSessionDecodeFrame(session, sampleBuffer: sb, flags: [._EnableAsynchronousDecompression], infoFlagsOut: nil) { status, _, image, _, _ in ... }
   241	```
   242	
   243	## Gotchas
   244	
   245	1. **The display sets the frame rate ceiling.** The TV is in a 3840x2160 at 30 Hz mode, so ScreenCaptureKit never delivered more than 30 fps, whatever `minimumFrameInterval` asked for. The 60 fps path was only verified on the encoder and decoder (synthetic frames).
   246	2. **`displayTime` and PTS are in the future.** Both equal the vsync the frame is scheduled for, about 26 ms after the callback at 30 Hz. "Capture to encoded" measured from them comes out negative (decode finishes about 15 ms before the Mac shows the frame). For end-to-end latency on the phone, send the PTS (host clock) with each frame and compare against the phone's display time through the clock offset. That gives true "Mac glass to phone glass" latency.
   247	3. **`UsingHardwareAcceleratedVideoEncoder` cannot confirm hardware in low-latency mode** (it returns -12900). Use `RequireHardwareAcceleratedVideoEncoder` in the encoder specification: session creation then fails if no hardware encoder is available. Low-latency mode has no software encoder at all: forcing software fails with -12902, and the log says "Low latency RC mode requires hardware encoder".
   248	4. **Low-latency mode is a different encoder (`rtvc`) with a smaller property set.** `PrioritizeEncodingSpeedOverQuality` and `MaxFrameDelayCount` return -12900, even though the SDK header recommends the first for low latency. Setting it changed nothing (byte-identical output). `DataRateLimits`, `MaxAllowedFrameQP`, `ReferenceBufferCount`, `EnableLTR` and `BaseLayerFrameRateFraction` are supported but were not exercised.
   249	5. **The HEVC low-latency encoder advertises H.264 profile strings** in its supported-property dictionary. This looks like an OS metadata bug. Setting `HEVC_Main_AutoLevel` still works and reads back correctly.
   250	6. **No keyframes unless asked.** Across about 17,700 frames from the low-latency encoders there were 0 unrequested keyframes (infinite GOP), and every forced keyframe was honoured. A lost frame therefore never heals by itself: the phone must ask.
   251	7. **Parameter sets never travel in band.** Samples hold only slice NAL units with 4-byte lengths, so the sender must ship SPS/PPS (and VPS) next to every keyframe. They never changed within a session, including across zoom changes.
   252	8. **Colour tags are dropped unless set on the session.** SCK buffers carry BT.709 attachments, but the stream only describes colour when `ColorPrimaries`, `TransferFunction` and `YCbCrMatrix` are set on the compression session. Then a format description rebuilt from parameter sets alone carries them too.
   253	9. **The SCK surface is still being written when the callback runs.** Locking it waits about 2.3 ms, and the encoder waits the same way. This is why captured frames take about 10 ms to encode against 6.5 ms for synthetic ones. Copying does not help.
   254	10. **A zoom jump makes the next P-frame huge** (up to 290 kB, more than a keyframe). Forcing a keyframe at the jump caps it near 60 kB and also lowered the run's average bitrate (2.10 vs 2.85 Mbps for H.264).
   255	11. **`updateConfiguration` takes one to two display frames.** It completes in about 31 ms when frames are flowing and 52 to 62 ms after idle periods. The new region's first frame lands 1 to 3 frames after the call. At about 29 updates/s, roughly 0.4% of updates were superseded before they rendered, which is harmless for pointer following. Each frame's `screenRect` attachment says exactly which region it shows.
   256	12. **Temporal layering is off by default.** The HEVC SPS declares 2 sub-layers, but `BaseLayerFrameRateFraction` reads -1 and every frame is marked as a reference. So there are no droppable frames for congestion unless that property is turned on (not tested).
   257	13. **Process CPU says nothing about hardware.** Encoding runs out of process (`com.apple.coremedia.videoencoder` XPC), so even the software H.264 encoder showed only 0.3 ms per frame of CPU in our process.
   258	14. **Swift 6.** The build has no warnings, and a strict typecheck passes even with every `@preconcurrency` removed. Two things needed care. `VTSessionCopyProperty(..., valueOut: &optionalObject)` warns; wrap it in `withUnsafeMutablePointer`. The VideoToolbox output handlers are `@Sendable`, and `CMSampleBuffer`/`CVPixelBuffer` had to be boxed to cross queues.
   259	15. **Log noise that is not ours.** ScreenCaptureKit loads ReplayKit and camera (CMIO) plug-ins and logs errors plus an `AVCaptureDeviceTypeExternal is deprecated` warning from inside the framework. A command-line binary also logs App Intents registration errors. None of it affected capture. `SCStreamConfiguration.colorMatrix` docs point at CGDisplayStream constants (`CGDisplayStreamCreate` is obsolete since macOS 15); the CoreVideo constant with the same string value works.
   260	16. **Permissions.** No prompt appeared. The shell's Screen Recording grant covered the binary, and the log shows silent `TCCAccessRequest` calls. The only windows that appeared were small system indicators (two 29x28 at the top layer, one 42 to 48 x 30 at the status-bar layer, owned by Control Center at least once, most likely the recording indicator). Ferry Host launched normally (not from a shell) needs its own grant (PRD HOST-2).

exec
/bin/zsh -lc "rg -n '"'^#{1,4} |''^6'"\\.(4|5|6|7|8|9|10|12)\\b|"'^9'"\\b|FILE-1|secondary|token' docs/PRD.md" in /Users/hatim/Desktop/ferry
exec
/bin/zsh -lc "rg --files FerryHost FerryKit Ferry | rg '(ScreenStreamer|FileReceiver|FocusWatcher|HostCore|ControlSession|CommandRouter|Apps|Audio|Video|Bulk|ScreenSession|FileSender|FerryIntents|/Modes/Screen|/Modes/Keyboard)\\.swift"'$'"'" in /Users/hatim/Desktop/ferry
 succeeded in 0ms:
Ferry/Intents/FerryIntents.swift
FerryHost/Session/HostCore.swift
FerryHost/Session/ControlSession.swift
FerryHost/Session/CommandRouter.swift
FerryHost/Media/Audio.swift
FerryHost/Apps/Apps.swift
FerryHost/Files/FileReceiver.swift
FerryHost/Screen/ScreenStreamer.swift
FerryHost/Focus/FocusWatcher.swift
FerryKit/Sources/FerryKit/Wire/Video.swift
FerryKit/Sources/FerryKit/Wire/Bulk.swift
Ferry/Connection/ScreenSession.swift
Ferry/Modes/Screen.swift
Ferry/Connection/FileSender.swift
Ferry/Modes/Keyboard.swift
Ferry/Modes/Apps.swift

 succeeded in 0ms:
1:# Ferry: product requirements
11:## 0. Two-minute read
22:## 1. Summary
30:## 2. Who it is for and the jobs
38:## 3. Competition
64:## 4. Goals, non-goals and measures
94:## 5. Principles
103:## 6. Features
107:### 6.1 Pairing, trust and permissions
112:| PAIR-2 | Pairing starts on the Mac (menu: Pair a phone). The window shows a QR code carrying the Mac's public key, a one-time 128-bit token and its addresses. The token works once and expires after 2 minutes; the window closes after that. | L |
113:| PAIR-3 | The phone scans the QR, completes the handshake and sends the token in its first encrypted message; only when that token checks out does the Mac show the Allow sheet. Both screens show the same **6-digit match code** derived from the handshake hash, so the owner can see that the phone in hand is the one asking (someone who photographed the QR would show a different code). The Allow sheet names the phone, shows the code and the permission switches (PAIR-6), and says plainly that Input lets a phone do anything a person at the keyboard can. Nothing is trusted until the owner clicks Allow. A used token presented again in a later, separately authenticated session means someone else has the QR: it cancels any pending Allow and warns on both screens. The pairing window is excluded from screen capture and screen sharing. | L |
121:### 6.2 Connection and sessions
131:| CONN-7 | **Locked Mac.** When the screen locks, Ferry Host releases input, closes the video and bulk channels, invalidates their tokens, and keeps the control session in a Locked state that allows exactly these, each only if the phone holds the grant: play or pause, next, previous, volume and mute (Media; output and brightness are refused while locked); display off (Lock and display off); sleep (Sleep and keep awake). The phone shows "Mac is locked". On unlock, Ferry Host closes that session and the phone reconnects with a fresh handshake (within 2 s). Logging out or switching user closes every session; each Mac user runs their own Ferry Host. | L |
138:### 6.3 Trackpad
154:### 6.4 Keyboard
168:### 6.5 Screen
182:### 6.6 Media and sound
195:### 6.7 Apps and windows
205:### 6.8 System
217:### 6.9 Mac Shortcuts
224:### 6.10 Clipboard and files
230:| FILE-1 | Send photos and files to the Mac's Downloads folder with progress, on a separate bulk channel; names sanitised, never overwriting, marked as downloaded from elsewhere, size-capped by a setting (default 2 GB). | L |
233:### 6.11 Layouts
265:### 6.12 Siri and the system
275:### 6.13 Ferry Host (Mac)
290:### 6.14 Ferry on the phone: settings
294:## 7. Screens
307:9. Layouts: play (with the floating exit button), list, editor with inspector.
322:## 8. Design: Loom's contract on native
336:- **Night**, built only from tokens: ground `ink-2`, raised surfaces `ink`, text `paper`, quiet text `sage`, lines paper at 14 percent. Failures are paper text on a rust fill (contrast 5.5:1), because rust text on ink-2 is unreadable.
342:## 9. Architecture
365:- **What IK protects, precisely.** The phone's first message is encrypted to the Mac's long-term key only: it can be replayed, and it would be readable by someone who later steals the Mac's private key. So it carries only the protocol version, role, phone name and model. Every token (the pairing token, the secondary-channel tokens) travels in the phone's first transport message instead, and is checked and consumed only there. Everything after the handshake has forward secrecy. Ferry Host acts on nothing in the first message: showing the Allow sheet, replacing an existing session from the same phone, attaching a secondary channel, writing history and sending anything secret all wait for the phone's first transport message, which a replayed first message cannot produce. So a replay costs nothing but a dropped connection.
368:- **Pairing** uses the same handshake with the Mac key from the QR code; while the pairing window is open, Ferry Host accepts a pair-role handshake from a key it does not know yet. The token arrives in the phone's first transport message, is compared in constant time and consumed there; only then does the Allow sheet appear (PAIR-3).
369:- **Channel binding.** Once the control session is live, Ferry Host issues one token per secondary channel (video, bulk): 32 random bytes bound to the phone's long-term key, the control handshake hash, the role and the protocol version, valid for 10 s and consumed atomically on use. The secondary handshake must come from the same phone key, and its first transport message must carry the token and the control session ID; the channel is attached only after that message checks out. Closing the control session, locking the Mac, revoking the phone and a handoff to another phone all invalidate outstanding tokens and close the secondary channels.
370:- **Flooding.** Unauthenticated handshakes are limited to 10 per second overall and 3 per second per source address; failed pairing tokens back off exponentially, and the backoff survives a restart of Ferry Host.
393:## 10. Quality bar
401:## 11. Constraints and risks
415:## 12. Milestones
424:| M0 | Repo, XcodeGen project (Ferry, Ferry Host, Ferry Probe), FerryKit with Noise (vectors and the CryptoKit detail tests), schema, framing, in-memory transport, fault injector; tokens and fonts in both apps; `make build test` | All three build for simulator, device and Mac; FerryKit tests pass, including the Noise vectors, fuzzing and seeded fault runs |
436:## 13. Test plan
439:- **FerryKit unit tests**: framing, every message round trip, Noise against the published vectors, pairing token rules, policy decisions, the text diff engine (autocorrect, marked text, emoji clusters, Arabic), layout encoding; decoder fuzzing; the in-memory transport with the fault injector for loss, reordering, stalls and half-open links.
445:- **Security cases** (automated where the in-memory transport allows, else on the real apps): wrong token, expired token, reused token, replayed first handshake message, replayed transport message, a video token used for bulk, a token presented by a different phone key, a token after its control session closed, a revoked phone mid-session (closed within 1 s), a permission revoked mid-stream (stopped within 1 s), lock then unlock, user switch, handshake flooding beyond the limits, Ferry Host restart with a command in flight (never run twice).
451:## 14. Open questions for Hatim
457:## Appendix A. Review log
459:### Round 1 (2026-10-10): Claude, a fresh-eyes reviewer, Codex
464:- Pairing could be broken offline because a six-digit code became the key (all three reviewers). Now QR pairing with a 128-bit one-time token and the Mac's public key, plus Allow at the Mac; code comparison moved to 1.x.
466:- Control and video connections were not bound to one session (Codex). Session token in every secondary handshake.
501:### Round 2 (2026-10-10): Codex, a second fresh reviewer, Claude
508:- Secondary-channel tokens lacked lifecycle rules (Codex). Per-role, single-use, 10 s tokens bound to the phone key and the control handshake hash, role prologues, invalidation on close, lock, revocation and handoff.
515:- Someone who photographed the QR could race the real phone, and the fingerprint on the Mac had nothing to compare with (fresh 2). A match code from the handshake hash on both screens; a reused token cancels a pending Allow; the pairing window is hidden from capture.
528:### Round 3 (2026-10-10): Codex sign-off, Claude
531:- Tokens were said to travel in the first handshake message while that message must cause nothing. Every token now travels in the first transport message and is consumed only there; a reused token is a signal only from a separately authenticated session.
540:### Build log (changes found while building, 2026-10-10)
546:- **M1 code review (Codex, `docs/reviews/m1-codex-final.md`).** 12 major and 2 minor findings, all fixed: callbacks bound to the object that started them; a 3 s deadline and a cap for channels before their first message; consumed pairing tokens kept as tombstones; quadratic frame parsing removed; trust store writes ordered; pairing backoff on the wall clock; send-then-close waits for the bytes to leave; request IDs de-duplicated; take-over activates the new phone only after the old one's release; the media-key suppression window removed; modifiers kept with held input; relative mode and drag lock implemented; long deletions split; one policy gate for every command including take-over.

hook: PreToolUse
hook: PreToolUse
hook: PreToolUse
hook: PreToolUse Completed
hook: PreToolUse Completed
hook: PreToolUse Completed
exec
/bin/zsh -lc "nl -ba docs/PRD.md | sed -n '154,235p;265,274p;342,391p'" in /Users/hatim/Desktop/ferry
 succeeded in 0ms:
   154	### 6.4 Keyboard
   155	
   156	| ID | Requirement | Tier |
   157	|---|---|---|
   158	| KEY-1 | The iOS keyboard types into the Mac. Ferry keeps a shadow of what it typed and sends only the difference, so an autocorrection becomes backspaces plus the corrected word. Text still being composed (marked text, dictation still revising) is sent only once committed. **Typing epochs** keep corrections from deleting anything else: an epoch ends on a Mac focus or selection change (where Accessibility reports it), any pointer action, navigation key, Tab or Return from the phone, any local input on the Mac, an app switch, a reconnect, and closing the keyboard. A correction may delete back only through text Ferry typed in the current epoch; in fields that do not report their selection, at most through the current word. When an edit would cross the epoch start, Ferry sends the new text without deleting. | L |
   159	| KEY-2 | **Insertion paths.** Text is NFC-normalised and sent one grapheme cluster at a time, each cluster through one path only. (1) *Key codes:* when the Mac's current input source can produce the cluster with one key plus at most Shift and Option and no dead key, Ferry Host sends that key with exactly those modifiers and no others. The map is built from the input source's key layout and rebuilt when the input source changes. (2) *Unicode event* for everything else (Arabic, emoji, accented text that needs dead keys). (3) *Paste* for apps that ignore Unicode events, turned on per app: Ferry Host saves every pasteboard item, writes the text, sends ⌘V, waits a per-app handoff delay (300 ms default), and restores the saved items only if the pasteboard change count shows nobody else wrote to it meanwhile. Per-app order defaults to 1 then 2; the app matrix in section 13 records what each tested app needs. Sticky modifiers on the key row never apply to typed text. | L |
   160	| KEY-3 | Mac key row above the keyboard, in pages: **Keys** (Esc, Tab, ⌘ ⌥ ⌃ ⇧, arrows, forward delete) and **Function** (F1 to F12, Home, End, Page Up, Page Down). Modifiers: tap for one press, double tap to lock. | L |
   161	| KEY-4 | **Follow focus.** When focus moves into a text field on the Mac, the phone opens the keyboard and names the app and field. Rules: only on a focus change, after 250 ms of stable focus, only while the phone shows Pad or Screen, never again for the same field after the user closes it, never for secure fields, and off per app on request. Setting: Automatic (default), Ask (a small Keyboard chip), Off. | L |
   162	| KEY-5 | Shortcut strip: copy, paste, cut, undo, redo, select all, find, Spotlight, new tab, close window, quit app, screenshot. Editable. | L |
   163	| KEY-6 | Autocorrect and auto-capitalisation switch off for code or passwords. | L |
   164	| KEY-7 | Host-generated key repeat for held keys (games, arrows), at the Mac's repeat rate. | L |
   165	| KEY-8 | **Edit on phone**: pull a plain text field's value into a phone editor and send it back, only for plain text fields and approved text areas, with a revision check so a field that changed meanwhile is not overwritten. | 1.x |
   166	| KEY-9 | A full Mac-layout keyboard drawn by Ferry. | 1.x |
   167	
   168	### 6.5 Screen
   169	
   170	| ID | Requirement | Tier |
   171	|---|---|---|
   172	| SCR-1 | Live view of a Mac display: captured with ScreenCaptureKit, hardware encoded (H.264, no B-frames, low-latency rate control; HEVC if measured better), scaled before encoding to the phone's needs. | L |
   173	| SCR-2 | iPhone portrait default: the picture above a trackpad that drives the pointer on it. Landscape and iPad: the picture fills the screen. | L |
   174	| SCR-3 | **Touch mode**: tap clicks at that point, long press right clicks, drag drags, two fingers scroll. Default on iPad. | L |
   175	| SCR-4 | Zoom: pinch to zoom the picture; the zoomed region follows the pointer and is captured at full resolution for that region, so text stays sharp. | L |
   176	| SCR-5 | Display picker for more than one display. Each stream announces the display's global bounds, scale factor and content rectangle, so touches map exactly on mixed and arranged displays. | L |
   177	| SCR-6 | Quality: Automatic, or Saver, Balanced, Sharp. | L |
   178	| SCR-7 | The key row and keyboard work over the screen. | L |
   179	| SCR-8 | Streaming runs only while Screen is open and the app is in front; the phone keeps its display awake while it runs. | L |
   180	| SCR-9 | Single-window streaming; phone as a second display; audio. | Later |
   181	
   182	### 6.6 Media and sound
   183	
   184	| ID | Requirement | Tier |
   185	|---|---|---|
   186	| MED-1 | Play or pause, next, previous through the Mac's media keys. Tested in Music, Spotify and Safari (YouTube); other apps best effort. | L |
   187	| MED-2 | Volume slider and mute on the current output. Ferry Host checks which controls the output exposes (main, per channel, mute) and disables the slider with a reason when there are none (most HDMI TVs). The slider follows changes made on the Mac. | L |
   188	| MED-3 | Brightness up and down for built-in and Apple displays; other displays show "not available". | L |
   189	| MED-4 | Output picker (speakers, AirPods, display). | L |
   190	| MED-5 | Now Playing title, artist and artwork for Music and Spotify, through their scripting support (asks for Automation on first run). | L |
   191	| MED-6 | A Video starter layout: ← and → seek, J K L, Space, F, M. | L |
   192	| MED-7 | Phone volume buttons set the Mac's volume while Ferry is open. | 1.x |
   193	| MED-8 | Seek bar and playback position for Music and Spotify. | 1.x |
   194	
   195	### 6.7 Apps and windows
   196	
   197	| ID | Requirement | Tier |
   198	|---|---|---|
   199	| APP-1 | Running apps with icons, front app first; tap to switch; hide; quit; force quit with confirmation on the phone. | L |
   200	| APP-2 | Launch any installed app, with search and pinned favourites. | L |
   201	| APP-3 | Open a link on the Mac: http and https open directly; other schemes ask on the Mac first. | L |
   202	| APP-4 | Mission Control, App Exposé, Show Desktop and Space switching as buttons. | L |
   203	| APP-5 | Windows of the front app: bring forward, minimise, close, full screen; tile left, right, full. | 1.x |
   204	
   205	### 6.8 System
   206	
   207	| ID | Requirement | Tier |
   208	|---|---|---|
   209	| SYS-1 | Lock the Mac. Success is reported only once the session reads as locked. | L |
   210	| SYS-2 | Turn the display off. Sleep the Mac (power management call, then CONN-8). | L |
   211	| SYS-3 | Restart and shut down, each confirmed on the phone; open documents may still stop it on the Mac, and the phone says so. | L |
   212	| SYS-4 | Keep the Mac awake while a switch is on (power assertion, released when the session ends). | L |
   213	| SYS-5 | Battery level and charging state for laptops. | L |
   214	| SYS-6 | Light and dark appearance switch. | 1.x |
   215	| SYS-7 | Screenshot of the Mac sent to the phone. | 1.x |
   216	
   217	### 6.9 Mac Shortcuts
   218	
   219	| ID | Requirement | Tier |
   220	|---|---|---|
   221	| SC-1 | List the Shortcuts library by stable identifier, run a shortcut with optional text input, show its text output. Shortcuts that wait for Mac-side input time out after 60 s and say so; the phone can cancel. Input and output are size-capped. | L |
   222	| SC-2 | Pin shortcuts; pinned shortcuts can be placed on layouts. | L |
   223	
   224	### 6.10 Clipboard and files
   225	
   226	| ID | Requirement | Tier |
   227	|---|---|---|
   228	| CLIP-1 | Paste to Mac: the phone's clipboard (text, link, image) through the system paste button, so iOS never shows a paste prompt. | L |
   229	| CLIP-2 | Copy from Mac: the Mac's clipboard to the phone. | L |
   230	| FILE-1 | Send photos and files to the Mac's Downloads folder with progress, on a separate bulk channel; names sanitised, never overwriting, marked as downloaded from elsewhere, size-capped by a setting (default 2 GB). | L |
   231	| FILE-2 | Browse Mac folders and fetch a file. | Later |
   232	
   233	### 6.11 Layouts
   234	
   235	iKontroller parity, matched to its 2.3 store description and release notes:
   265	### 6.12 Siri and the system
   266	
   267	| ID | Requirement | Tier |
   268	|---|---|---|
   269	| INT-1 | App Intents for Siri, Shortcuts and the Action button: play or pause, volume up and down, mute, lock the Mac, display off, run a pinned Mac Shortcut, open Ferry on a mode. An intent opens a control channel only, to the cached address first, within a 4 s budget; it never takes over from another phone, never holds input, and closes when done. Authentication per intent: play or pause, volume, mute, lock the Mac and display off run with the phone locked; running a Mac Shortcut requires the phone to be unlocked; opening Ferry on a mode opens the app, so iOS asks for unlock itself. Both the iOS 26 run modes and the iOS 18 equivalent are declared. | L |
   270	| INT-2 | The phone stays awake in Screen and Layouts, and in Media while something plays. | L |
   271	| INT-4 | **Build expiry.** Ferry reads its own provisioning expiry, shows the days left in Settings, and warns 48 hours ahead, so a free-account build never fails silently on day 7. | L |
   272	| INT-5 | **Mac stays reachable.** Optional Ferry Host setting: keep the Mac awake while a phone is connected and the Mac is on power. When the Mac is asleep or locked anyway, the phone says to wake it at the Mac. | L |
   273	| INT-3 | Control Center controls and a Live Activity with media controls. | 1.x (needs an extension; checked against the free account's limits first) |
   274	
   342	## 9. Architecture
   343	
   344	```
   345	iPhone / iPad                                       Mac
   346	┌───────────────────────────┐                       ┌──────────────────────────────┐
   347	│ Ferry (SwiftUI)           │  control: TCP + Noise │ Ferry Host (SwiftUI + AppKit)│
   348	│  Modes, Layouts, Intents  │ ◀───────────────────▶ │  Sessions, Pairing, Policy   │
   349	│  Input engine, text diff  │  video: TCP + Noise   │  Injector (CGEvent)          │
   350	│  Video decoder            │ ◀──────────────────── │  Focus watcher (AX)          │
   351	│                           │  bulk: TCP + Noise    │  Capture + encoder           │
   352	│ FerryKit (shared package) │ ────────────────────▶ │  Media, Apps, System,        │
   353	└───────────────────────────┘                       │  Shortcuts, Clipboard, Files │
   354	                                                    │ FerryKit (shared package)    │
   355	                                                    └──────────────────────────────┘
   356	```
   357	
   358	**FerryKit** is one local Swift package used by both apps: wire schema, framing, the Noise handshake and transport, pairing, the layout model, the text diff engine, and an in-memory transport with a fault injector for tests.
   359	
   360	**Transport.** Network.framework TCP with no delay, Bonjour service `_ferry._tcp`. Three connections per session: **control** (input, commands, events), **video** (screen frames), **bulk** (files, artwork, icons). The control channel is never delayed by the other two.
   361	
   362	**Security.**
   363	- Each device has a long-term Curve25519 key pair (CryptoKit) in the Keychain, this-device-only, non-synchronising.
   364	- Every connection runs a **Noise IK** handshake (`Noise_IK_25519_ChaChaPoly_SHA256`): the phone already knows the Mac's public key; the Mac checks the phone's key against its trusted list. Built from CryptoKit's X25519, ChaChaPoly and SHA-256 (Noise's HMAC-based key derivation written out directly), it must pass the published Noise test vectors before anything uses it. Vectors and fuzzing prove conformance and robust parsing; an independent review of the implementation is a release-phase gate.
   365	- **What IK protects, precisely.** The phone's first message is encrypted to the Mac's long-term key only: it can be replayed, and it would be readable by someone who later steals the Mac's private key. So it carries only the protocol version, role, phone name and model. Every token (the pairing token, the secondary-channel tokens) travels in the phone's first transport message instead, and is checked and consumed only there. Everything after the handshake has forward secrecy. Ferry Host acts on nothing in the first message: showing the Allow sheet, replacing an existing session from the same phone, attaching a secondary channel, writing history and sending anything secret all wait for the phone's first transport message, which a replayed first message cannot produce. So a replay costs nothing but a dropped connection.
   366	- **CryptoKit details**, each covered by a test: the ChaChaPoly nonce is 4 zero bytes then the 64-bit counter little-endian; messages carry ciphertext plus tag (never CryptoKit's combined form, which prepends the nonce); the protocol name is exactly 32 bytes, so the initial hash is the name itself; CryptoKit's HKDF with the chaining key as salt and empty info reproduces Noise's HKDF, including the empty input of Split; a low-order public key makes CryptoKit throw, which ends the handshake (not covered by the published vectors, so tested separately); the first decryption failure closes the connection; each Noise message on TCP has a 2-byte length prefix; no rekey, since every connection starts a new handshake.
   367	- **Prologue.** Every handshake's prologue is `ferry/1` plus the channel role (pair, control, video, bulk), so a handshake for one role can never be accepted as another.
   368	- **Pairing** uses the same handshake with the Mac key from the QR code; while the pairing window is open, Ferry Host accepts a pair-role handshake from a key it does not know yet. The token arrives in the phone's first transport message, is compared in constant time and consumed there; only then does the Allow sheet appear (PAIR-3).
   369	- **Channel binding.** Once the control session is live, Ferry Host issues one token per secondary channel (video, bulk): 32 random bytes bound to the phone's long-term key, the control handshake hash, the role and the protocol version, valid for 10 s and consumed atomically on use. The secondary handshake must come from the same phone key, and its first transport message must carry the token and the control session ID; the channel is attached only after that message checks out. Closing the control session, locking the Mac, revoking the phone and a handoff to another phone all invalidate outstanding tokens and close the secondary channels.
   370	- **Flooding.** Unauthenticated handshakes are limited to 10 per second overall and 3 per second per source address; failed pairing tokens back off exponentially, and the backoff survives a restart of Ferry Host.
   371	- **Limits.** Every frame type has a maximum size checked before allocation; unknown message types are rejected; the decoder is fuzzed.
   372	- **Policy.** Every command is checked against the phone's permissions (PAIR-6) and the Mac's lock state (CONN-7) in one place before it runs, including the commands allowed while locked.
   373	- **Request IDs** are scoped to one control session. A restart of Ferry Host ends every session, and the phone never resends a state-changing command on its own, so an old request cannot run again.
   374	
   375	**Wire schema.** A frame is `u32 length · u8 type · payload`, inside the Noise transport (frames over 65,519 bytes are split across Noise messages). Hot input (pointer, scroll, key, button, heartbeat) is compact binary with a sequence number and touch timestamp. Everything else is versioned JSON through Codable with request IDs. Session states: hello (versions and capabilities), active, paused, locked, closing. Each side sends a capability map (which controls work here) and the phone disables what is missing.
   376	
   377	**Input injection.** CGEvent through a private event source: pointer moves with deltas, buttons with click state, scroll in pixels with phases and momentum, keys by code with host-generated repeat, Unicode text events, media and brightness through system-defined events. Volume and output through Core Audio, after probing what the device exposes.
   378	
   379	**Focus watcher.** One Accessibility observer per front app, recreated on every app switch with an immediate query; debounced; calls time out; roles and subroles classified; secure fields excluded. Chrome and Electron apps may need their accessibility switched on; tested in the matrix.
   380	
   381	**Screen.** ScreenCaptureKit stream of the chosen display (or a region of it while zoomed), at most two frames in flight with the phone acknowledging each, frames dropped before encoding when the phone falls behind, a keyframe on request or after loss, parameter sets sent with every keyframe. The phone decodes into `AVSampleBufferDisplayLayer`.
   382	
   383	**Apps.** `NSWorkspace` for running and installed apps and their icons.
   384	
   385	**System.** Lock by the system lock shortcut, confirmed by reading the session state (`CGSessionCopyCurrentDictionary` carries `CGSSessionScreenIsLocked` only while locked; checked on this Mac 2026-10-10); display off by `pmset displaysleepnow`; sleep by the power management call; restart and shut down through System Events; keep awake by a power assertion; battery from power sources.
   386	
   387	**Shortcuts.** The `shortcuts` command line tool, run with an argument array (never a shell string), input and output through temporary files, a 60 s timeout and cancellation.
   388	
   389	**Local input wins.** Ferry Host watches seconds since the last hardware input event (`CGEventSource.secondsSinceLastEventType` on the HID state, which needs no extra permission; read on this Mac 2026-10-10) and pauses phone input for 2 s after local activity. Measured on this Mac: events posted at the HID tap reset the counters; events posted at the session tap that move the pointer reset the "any event" counter but none of the per-type counters (mouse moved, button down, drag, scroll, key down, modifier change). So Ferry Host posts at the session tap and watches only the per-type counters. (A first measurement with a zero-distance move missed the any-event reset; the M1 run caught it on 2026-10-10 when phone input paused itself.)
   390	
   391	**On the phone.** Paired Macs and keys in the Keychain; layouts as JSON in Documents; settings in `UserDefaults`.

exec
/bin/zsh -lc 'wc -l FerryHost/Screen/ScreenStreamer.swift FerryHost/Files/FileReceiver.swift FerryHost/Focus/FocusWatcher.swift FerryHost/Session/HostCore.swift FerryHost/Session/ControlSession.swift FerryHost/Session/CommandRouter.swift FerryHost/Apps/Apps.swift FerryHost/Media/Audio.swift FerryKit/Sources/FerryKit/Wire/Video.swift FerryKit/Sources/FerryKit/Wire/Bulk.swift Ferry/Connection/ScreenSession.swift Ferry/Connection/FileSender.swift Ferry/Intents/FerryIntents.swift Ferry/Modes/Screen.swift Ferry/Modes/Keyboard.swift' in /Users/hatim/Desktop/ferry
 succeeded in 0ms:
     244 FerryHost/Screen/ScreenStreamer.swift
     120 FerryHost/Files/FileReceiver.swift
     136 FerryHost/Focus/FocusWatcher.swift
     483 FerryHost/Session/HostCore.swift
     402 FerryHost/Session/ControlSession.swift
     229 FerryHost/Session/CommandRouter.swift
     156 FerryHost/Apps/Apps.swift
     112 FerryHost/Media/Audio.swift
      97 FerryKit/Sources/FerryKit/Wire/Video.swift
      70 FerryKit/Sources/FerryKit/Wire/Bulk.swift
     282 Ferry/Connection/ScreenSession.swift
     156 Ferry/Connection/FileSender.swift
     213 Ferry/Intents/FerryIntents.swift
     277 Ferry/Modes/Screen.swift
     232 Ferry/Modes/Keyboard.swift
    3209 total

exec
/bin/zsh -lc "rg -n 'actor |class |struct |func |Task|Dispatch|continuation|token|secondary|attach|startSecondary|File|path|URL|write|remove|move|close|deinit|invalidate|lock|await|Unsafe|nonisolated|@unchecked|Sendable' FerryHost/Screen/ScreenStreamer.swift FerryHost/Files/FileReceiver.swift FerryHost/Focus/FocusWatcher.swift FerryHost/Session/HostCore.swift FerryHost/Session/ControlSession.swift FerryHost/Session/CommandRouter.swift FerryHost/Apps/Apps.swift FerryHost/Media/Audio.swift FerryKit/Sources/FerryKit/Wire/Video.swift FerryKit/Sources/FerryKit/Wire/Bulk.swift Ferry/Connection/ScreenSession.swift Ferry/Connection/FileSender.swift Ferry/Intents/FerryIntents.swift Ferry/Modes/Screen.swift Ferry/Modes/Keyboard.swift" in /Users/hatim/Desktop/ferry
 succeeded in 0ms:
FerryHost/Files/FileReceiver.swift:7:final class FileReceiver: @unchecked Sendable {
FerryHost/Files/FileReceiver.swift:10:    private struct Incoming {
FerryHost/Files/FileReceiver.swift:14:        var handle: FileHandle
FerryHost/Files/FileReceiver.swift:15:        var temp: URL
FerryHost/Files/FileReceiver.swift:19:    private let queue = DispatchQueue(label: "ferry.host.files")
FerryHost/Files/FileReceiver.swift:22:    private let reply: @Sendable (BulkMessage) -> Void
FerryHost/Files/FileReceiver.swift:24:    init(phoneName: String, reply: @escaping @Sendable (BulkMessage) -> Void) {
FerryHost/Files/FileReceiver.swift:29:    private var downloads: URL { FileManager.default.urls(for: .downloadsDirectory, in: .userDomainMask)[0] }
FerryHost/Files/FileReceiver.swift:31:    func handle(_ m: BulkMessage) {
FerryHost/Files/FileReceiver.swift:35:                guard size <= FileReceiver.maxSize else { reply(.failed(id: id, message: "Files over 2 GB do not go across.")); return }
FerryHost/Files/FileReceiver.swift:42:                guard FileManager.default.createFile(atPath: temp.path, contents: nil),
FerryHost/Files/FileReceiver.swift:43:                      let h = try? FileHandle(forWritingTo: temp) else {
FerryHost/Files/FileReceiver.swift:44:                    reply(.failed(id: id, message: "Could not write to Downloads."))
FerryHost/Files/FileReceiver.swift:53:                f.handle.write(data)
FerryHost/Files/FileReceiver.swift:60:                guard let f = files.removeValue(forKey: id) else { return }
FerryHost/Files/FileReceiver.swift:61:                try? f.handle.close()
FerryHost/Files/FileReceiver.swift:64:                    try? FileManager.default.removeItem(at: f.temp)
FerryHost/Files/FileReceiver.swift:68:                let final = uniqueURL(for: f.name)
FerryHost/Files/FileReceiver.swift:70:                    try FileManager.default.moveItem(at: f.temp, to: final)
FerryHost/Files/FileReceiver.swift:71:                    FileReceiver.quarantine(final, from: phoneName)
FerryHost/Files/FileReceiver.swift:73:                    HostLog.write("file saved \(final.lastPathComponent) (\(f.size) bytes)")
FerryHost/Files/FileReceiver.swift:75:                    try? FileManager.default.removeItem(at: f.temp)
FerryHost/Files/FileReceiver.swift:86:    func abandon() {
FerryHost/Files/FileReceiver.swift:92:    private func fail(_ id: UInt32, _ message: String?) {
FerryHost/Files/FileReceiver.swift:93:        if let f = files.removeValue(forKey: id) {
FerryHost/Files/FileReceiver.swift:94:            try? f.handle.close()
FerryHost/Files/FileReceiver.swift:95:            try? FileManager.default.removeItem(at: f.temp)
FerryHost/Files/FileReceiver.swift:101:    private func uniqueURL(for name: String) -> URL {
FerryHost/Files/FileReceiver.swift:102:        let base = (name as NSString).deletingPathExtension, ext = (name as NSString).pathExtension
FerryHost/Files/FileReceiver.swift:105:        while FileManager.default.fileExists(atPath: candidate.path) {
FerryHost/Files/FileReceiver.swift:113:    static func quarantine(_ url: URL, from phone: String) {
FerryHost/Files/FileReceiver.swift:115:        _ = value.withCString { setxattr(url.path, "com.apple.quarantine", $0, strlen($0), 0, 0) }
FerryHost/Files/FileReceiver.swift:117:            _ = plist.withUnsafeBytes { setxattr(url.path, "com.apple.metadata:kMDItemWhereFroms", $0.baseAddress, plist.count, 0, 0) }
FerryHost/Apps/Apps.swift:6:    @MainActor static func running() -> [RunningApp] {
FerryHost/Apps/Apps.swift:20:    private static func windowCounts() -> [pid_t: Int] {
FerryHost/Apps/Apps.swift:29:    static func installed() -> [InstalledApp] {
FerryHost/Apps/Apps.swift:30:        let fm = FileManager.default
FerryHost/Apps/Apps.swift:38:                let path = root + "/" + item
FerryHost/Apps/Apps.swift:39:                guard let bundle = Bundle(path: path), let id = bundle.bundleIdentifier, !seen.contains(id) else { continue }
FerryHost/Apps/Apps.swift:50:    @MainActor private static func app(_ id: String) -> NSRunningApplication? {
FerryHost/Apps/Apps.swift:54:    @MainActor static func activate(_ id: String) -> Bool {
FerryHost/Apps/Apps.swift:60:    @MainActor static func hide(_ id: String) -> Bool { app(id)?.hide() ?? false }
FerryHost/Apps/Apps.swift:62:    @MainActor static func quit(_ id: String, force: Bool) -> Bool {
FerryHost/Apps/Apps.swift:67:    static func launch(_ id: String, done: @escaping @Sendable (Bool) -> Void) {
FerryHost/Apps/Apps.swift:74:    @MainActor static func icon(_ id: String, size: Int) -> Data? {
FerryHost/Apps/Apps.swift:76:        let image = NSWorkspace.shared.icon(forFile: url.path)
FerryHost/Apps/Apps.swift:91:    @MainActor static func write(_ item: ClipboardItem) {
FerryHost/Apps/Apps.swift:97:            pb.setString(s, forType: .URL)
FerryHost/Apps/Apps.swift:106:    @MainActor static func read() -> ClipboardItem? {
FerryHost/Apps/Apps.swift:108:        if let s = pb.string(forType: .URL), s.count < 8192 { return .url(s) }
FerryHost/Apps/Apps.swift:115:    @MainActor static func fit(_ image: NSImage) -> Data? {
FerryHost/Apps/Apps.swift:138:    static func read() -> NowPlaying? {
FerryHost/Screen/ScreenStreamer.swift:11:final class ScreenStreamer: NSObject, SCStreamOutput, SCStreamDelegate, @unchecked Sendable {
FerryHost/Screen/ScreenStreamer.swift:12:    let queue = DispatchQueue(label: "ferry.host.screen", qos: .userInteractive)
FerryHost/Screen/ScreenStreamer.swift:25:    private let send: @Sendable (VideoFrame) -> Void
FerryHost/Screen/ScreenStreamer.swift:26:    private let onError: @Sendable (String) -> Void
FerryHost/Screen/ScreenStreamer.swift:28:    init(request: ScreenRequest, send: @escaping @Sendable (VideoFrame) -> Void, onError: @escaping @Sendable (String) -> Void) {
FerryHost/Screen/ScreenStreamer.swift:36:    func start() async {
FerryHost/Screen/ScreenStreamer.swift:38:            try await configure(request, restart: true)
FerryHost/Screen/ScreenStreamer.swift:44:    func update(_ r: ScreenRequest) async {
FerryHost/Screen/ScreenStreamer.swift:47:            try await configure(r, restart: rebuild)
FerryHost/Screen/ScreenStreamer.swift:53:    func requestKeyframe() { queue.async { self.forceKeyframe = true } }
FerryHost/Screen/ScreenStreamer.swift:55:    func ack(_ n: UInt32) { queue.async { self.inFlight[n] = nil } }
FerryHost/Screen/ScreenStreamer.swift:57:    func stop() {
FerryHost/Screen/ScreenStreamer.swift:64:            Task { try? await s?.stopCapture() }
FerryHost/Screen/ScreenStreamer.swift:70:    private func configure(_ r: ScreenRequest, restart: Bool) async throws {
FerryHost/Screen/ScreenStreamer.swift:71:        let content = try await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: true)
FerryHost/Screen/ScreenStreamer.swift:98:            if let old = stream { try? await old.stopCapture() }
FerryHost/Screen/ScreenStreamer.swift:104:            try await s.startCapture()
FerryHost/Screen/ScreenStreamer.swift:106:            try await stream?.updateConfiguration(config)
FerryHost/Screen/ScreenStreamer.swift:110:    static func outputSize(region: CGSize, request r: ScreenRequest) -> CGSize {
FerryHost/Screen/ScreenStreamer.swift:120:        func even(_ v: CGFloat) -> CGFloat { CGFloat(Int(v) & ~1) }
FerryHost/Screen/ScreenStreamer.swift:124:    private func makeEncoder(size: CGSize, quality: ScreenRequest.Quality) throws {
FerryHost/Screen/ScreenStreamer.swift:165:    func stream(_ stream: SCStream, didOutputSampleBuffer sample: CMSampleBuffer, of type: SCStreamOutputType) {
FerryHost/Screen/ScreenStreamer.swift:167:              let attachments = CMSampleBufferGetSampleAttachmentsArray(sample, createIfNecessary: false) as? [[SCStreamFrameInfo: Any]],
FerryHost/Screen/ScreenStreamer.swift:168:              let info = attachments.first,
FerryHost/Screen/ScreenStreamer.swift:199:    func stream(_ stream: SCStream, didStopWithError error: Error) {
FerryHost/Screen/ScreenStreamer.swift:203:    private func cursorPosition() -> (Float, Float) {
FerryHost/Screen/ScreenStreamer.swift:209:    static func frame(from sample: CMSampleBuffer, number: UInt32, codec: VideoFrame.Codec, captureTime: UInt64, display: UInt32,
FerryHost/Screen/ScreenStreamer.swift:211:        guard let block = CMSampleBufferGetDataBuffer(sample) else { return nil }
FerryHost/Screen/ScreenStreamer.swift:213:        var pointer: UnsafeMutablePointer<CChar>?
FerryHost/Screen/ScreenStreamer.swift:214:        guard CMBlockBufferGetDataPointer(block, atOffset: 0, lengthAtOffsetOut: nil, totalLengthOut: &length, dataPointerOut: &pointer) == noErr,
FerryHost/Screen/ScreenStreamer.swift:217:        let attachments = CMSampleBufferGetSampleAttachmentsArray(sample, createIfNecessary: false) as? [[CFString: Any]]
FerryHost/Screen/ScreenStreamer.swift:218:        let notSync = attachments?.first?[kCMSampleAttachmentKey_NotSync] as? Bool ?? false
FerryHost/Screen/ScreenStreamer.swift:228:    private static func parameterSets(_ format: CMFormatDescription, codec: VideoFrame.Codec) -> [Data] {
FerryHost/Screen/ScreenStreamer.swift:231:        let get: (Int, UnsafeMutablePointer<UnsafePointer<UInt8>?>, UnsafeMutablePointer<Int>, UnsafeMutablePointer<Int>?) -> OSStatus = { i, ptr, size, countOut in
FerryHost/Screen/ScreenStreamer.swift:236:        var p: UnsafePointer<UInt8>?
FerryHost/Session/CommandRouter.swift:6:/// Carries out phone commands after `ControlSession` has checked permission, lock state and control.
FerryHost/Session/CommandRouter.swift:7:final class CommandRouter: @unchecked Sendable {
FerryHost/Session/CommandRouter.swift:10:    private let work = DispatchQueue(label: "ferry.host.commands", attributes: .concurrent)
FerryHost/Session/CommandRouter.swift:13:    typealias Done = @Sendable (Result<ReplyValue, CommandFailure>) -> Void
FerryHost/Session/CommandRouter.swift:15:    func run(_ env: CommandEnvelope, for session: ControlSession, done: @escaping Done) {
FerryHost/Session/CommandRouter.swift:47:            DispatchQueue.main.async { done(.success(.nowPlaying(NowPlayingReader.read()))) }
FerryHost/Session/CommandRouter.swift:51:            DispatchQueue.main.async { done(.success(.runningApps(Apps.running()))) }
FerryHost/Session/CommandRouter.swift:55:            DispatchQueue.main.async { done(Apps.activate(id) ? .success(.done) : .failure(CommandFailure(.notFound, "That app is not open."))) }
FerryHost/Session/CommandRouter.swift:57:            DispatchQueue.main.async { done(Apps.hide(id) ? .success(.done) : .failure(CommandFailure(.notFound, "That app is not open."))) }
FerryHost/Session/CommandRouter.swift:59:            DispatchQueue.main.async { done(Apps.quit(id, force: false) ? .success(.done) : .failure(CommandFailure(.notFound, "That app is not open."))) }
FerryHost/Session/CommandRouter.swift:61:            DispatchQueue.main.async { done(Apps.quit(id, force: true) ? .success(.done) : .failure(CommandFailure(.notFound, "That app is not open."))) }
FerryHost/Session/CommandRouter.swift:65:            DispatchQueue.main.async {
FerryHost/Session/CommandRouter.swift:69:        case .openURL(let s):
FerryHost/Session/CommandRouter.swift:70:            guard let url = URL(string: s), let scheme = url.scheme?.lowercased(), ["http", "https"].contains(scheme) else {
FerryHost/Session/CommandRouter.swift:74:            DispatchQueue.main.async { NSWorkspace.shared.open(url); done(.success(.done)) }
FerryHost/Session/CommandRouter.swift:96:            DispatchQueue.main.async { Clipboard.write(item); done(.success(.done)) }
FerryHost/Session/CommandRouter.swift:98:            DispatchQueue.main.async { done(.success(.clipboard(Clipboard.read()))) }
FerryHost/Session/CommandRouter.swift:111:    private func noVolume() -> CommandFailure {
FerryHost/Session/CommandRouter.swift:115:    func status() -> SystemStatus {
FerryHost/Session/CommandRouter.swift:123:    private func power(_ a: PowerAction, done: @escaping Done) {
FerryHost/Session/CommandRouter.swift:126:        case .lock:
FerryHost/Session/CommandRouter.swift:127:            core.injector.queue.async { core.injector.lockScreen() }
FerryHost/Session/CommandRouter.swift:128:            // Report success only once the session reads as locked.
FerryHost/Session/CommandRouter.swift:130:                done(SessionStateMonitor.readLocked() ? .success(.done) : .failure(CommandFailure(.failed, "The Mac did not lock. Its lock shortcut may be changed or turned off.")))
FerryHost/Session/CommandRouter.swift:143:            DispatchQueue.main.async {
FerryHost/Session/CommandRouter.swift:158:    private func listShortcuts() -> Result<ReplyValue, CommandFailure> {
FerryHost/Session/CommandRouter.swift:170:    private func runShortcut(_ id: String, input: String?, requestID: UInt32) -> Result<ReplyValue, CommandFailure> {
FerryHost/Session/CommandRouter.swift:171:        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("ferry-shortcut-\(UUID().uuidString)")
FerryHost/Session/CommandRouter.swift:172:        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
FerryHost/Session/CommandRouter.swift:173:        defer { try? FileManager.default.removeItem(at: dir) }
FerryHost/Session/CommandRouter.swift:174:        var args = ["run", id, "--output-path", dir.appendingPathComponent("out.txt").path, "--output-type", "public.plain-text"]
FerryHost/Session/CommandRouter.swift:176:            let inURL = dir.appendingPathComponent("in.txt")
FerryHost/Session/CommandRouter.swift:177:            try? Data(String(input.prefix(100_000)).utf8).write(to: inURL)
FerryHost/Session/CommandRouter.swift:178:            args += ["--input-path", inURL.path]
FerryHost/Session/CommandRouter.swift:194:    static func exec(_ path: String, _ args: [String]) -> Int32 { run(path, args, timeout: 10).0 }
FerryHost/Session/CommandRouter.swift:197:    static func run(_ path: String, _ args: [String], timeout: TimeInterval,
FerryHost/Session/CommandRouter.swift:200:        p.executableURL = URL(fileURLWithPath: path)
FerryHost/Session/CommandRouter.swift:209:        let reader = DispatchQueue(label: "ferry.proc.read")
FerryHost/Session/CommandRouter.swift:210:        let group = DispatchGroup()
FerryHost/Session/CommandRouter.swift:214:            box.data = pipe.fileHandleForReading.readDataToEndOfFile()
FerryHost/Session/CommandRouter.swift:229:private final class DataBox: @unchecked Sendable { var data = Data() }
FerryHost/Media/Audio.swift:7:    static func defaultOutput() -> AudioDeviceID? {
FerryHost/Media/Audio.swift:16:    static func name(_ id: AudioDeviceID) -> String {
FerryHost/Media/Audio.swift:26:    private static func volumeElements(_ id: AudioDeviceID) -> [AudioObjectPropertyElement] {
FerryHost/Media/Audio.swift:32:    private static func settable(_ id: AudioDeviceID, _ selector: AudioObjectPropertySelector, _ element: AudioObjectPropertyElement) -> Bool {
FerryHost/Media/Audio.swift:39:    private static func getFloat(_ id: AudioDeviceID, _ selector: AudioObjectPropertySelector, _ element: AudioObjectPropertyElement) -> Float? {
FerryHost/Media/Audio.swift:47:    static func currentVolume() -> VolumeState {
FerryHost/Media/Audio.swift:64:    static func setVolume(_ level: Float) -> Bool {
FerryHost/Media/Audio.swift:77:    static func setMuted(_ muted: Bool) -> Bool {
FerryHost/Media/Audio.swift:85:    static func outputDevices() -> [OutputDevice] {
FerryHost/Media/Audio.swift:98:    private static func hasOutput(_ id: AudioDeviceID) -> Bool {
FerryHost/Media/Audio.swift:105:    static func setDefaultOutput(_ id: AudioDeviceID) -> Bool {
FerryKit/Sources/FerryKit/Wire/Video.swift:9:public struct VideoFrame: Sendable, Equatable {
FerryKit/Sources/FerryKit/Wire/Video.swift:10:    public enum Codec: UInt8, Sendable { case h264 = 1, hevc = 2 }
FerryKit/Sources/FerryKit/Wire/Video.swift:33:    public func encoded() -> Data {
FerryKit/Sources/FerryKit/Wire/Video.swift:81:public struct VideoAck: Sendable, Equatable {
FerryKit/Sources/FerryKit/Wire/Video.swift:88:    public func encoded() -> Data {
FerryKit/Sources/FerryKit/Wire/Bulk.swift:4:public enum BulkMessage: Sendable, Equatable {
FerryKit/Sources/FerryKit/Wire/Bulk.swift:24:    public func encoded() -> Data {
FerryKit/Sources/FerryKit/Wire/Bulk.swift:60:    /// A file name safe to create in Downloads: no paths, no leading dots, no control characters, at most 200 bytes.
FerryKit/Sources/FerryKit/Wire/Bulk.swift:61:    public static func safeName(_ raw: String) -> String {
FerryKit/Sources/FerryKit/Wire/Bulk.swift:64:        while name.hasPrefix(".") { name.removeFirst() }
FerryKit/Sources/FerryKit/Wire/Bulk.swift:67:        while name.utf8.count > 200 { name.removeLast() }
FerryHost/Session/ControlSession.swift:5:final class ControlSession: @unchecked Sendable {
FerryHost/Session/ControlSession.swift:6:    enum Ending: Sendable { case goodbye(Goodbye), silent }
FerryHost/Session/ControlSession.swift:12:    private let queue = DispatchQueue(label: "ferry.host.session")
FerryHost/Session/ControlSession.swift:26:    private var timer: DispatchSourceTimer?
FerryHost/Session/ControlSession.swift:46:    func start() {
FerryHost/Session/ControlSession.swift:47:        channel.attach(
FerryHost/Session/ControlSession.swift:52:            closed: { [weak self] _ in
FerryHost/Session/ControlSession.swift:54:                self.queue.async { self.closed() }
FerryHost/Session/ControlSession.swift:57:        let t = DispatchSource.makeTimerSource(queue: queue)
FerryHost/Session/ControlSession.swift:66:    private func handle(_ frame: Frame) {
FerryHost/Session/ControlSession.swift:115:    private func sendWelcome(controlledBy: String?) {
FerryHost/Session/ControlSession.swift:119:            capabilities: SystemInfo.capabilities(), locked: isLockedState, paused: core.isPaused,
FerryHost/Session/ControlSession.swift:139:    private func input(_ msg: InputMessage) {
FerryHost/Session/ControlSession.swift:170:            case let .move(dx, dy, raw):
FerryHost/Session/ControlSession.swift:171:                injector.move(dx: Double(dx), dy: Double(dy), raw: raw, modifiers: [])
FerryHost/Session/ControlSession.swift:172:            case let .moveTo(display, x, y):
FerryHost/Session/ControlSession.swift:173:                injector.move(toDisplay: display, x: Double(x), y: Double(y))
FerryHost/Session/ControlSession.swift:199:    static func apply(_ changes: [HeldInput.Change], _ injector: Injector, mods: [String: ModifierKeys] = [:]) {
FerryHost/Session/ControlSession.swift:210:    private func releaseAll() {
FerryHost/Session/ControlSession.swift:217:    private func recordTiming(seq: UInt32, touch: UInt64, injected: UInt64) {
FerryHost/Session/ControlSession.swift:219:        if timings.count > 240 { timings.removeFirst(timings.count - 240) }
FerryHost/Session/ControlSession.swift:224:    private func command(_ env: CommandEnvelope) {
FerryHost/Session/ControlSession.swift:231:            reply(env.id, .failure(CommandFailure(.locked, "The Mac is locked. Unlock it at the Mac to do this.")))
FerryHost/Session/ControlSession.swift:258:            let token = core.issueToken(for: self, role: .video, controlHash: channel.info?.handshakeHash ?? Data())
FerryHost/Session/ControlSession.swift:259:            reply(env.id, .success(.screenStarted(channelToken: token)))
FerryHost/Session/ControlSession.swift:262:            if let s = screen { Task { await s.update(r) } }
FerryHost/Session/ControlSession.swift:271:            let token = core.issueToken(for: self, role: .bulk, controlHash: channel.info?.handshakeHash ?? Data())
FerryHost/Session/ControlSession.swift:272:            reply(env.id, .success(.channelToken(token)))
FerryHost/Session/ControlSession.swift:278:    private func reply(_ id: UInt32, _ result: Result<ReplyValue, CommandFailure>) {
FerryHost/Session/ControlSession.swift:280:            if inFlightIDs.remove(id) != nil {
FerryHost/Session/ControlSession.swift:296:    func send(event: HostEvent) {
FerryHost/Session/ControlSession.swift:303:    func setActive(_ value: Bool, controlledBy: String?) {
FerryHost/Session/ControlSession.swift:311:    /// The video channel arrived with a valid token: start capturing (PRD SCR-1).
FerryHost/Session/ControlSession.swift:312:    func attachVideo(_ ch: SecureChannel) {
FerryHost/Session/ControlSession.swift:314:            guard !ended, !isLockedState, let request = pendingScreen, permissions.contains(.screen) else { ch.close(); return }
FerryHost/Session/ControlSession.swift:315:            video?.close()
FerryHost/Session/ControlSession.swift:323:            ch.attach(frames: { [weak streamer] frame in
FerryHost/Session/ControlSession.swift:325:            }, closed: { [weak self] _ in
FerryHost/Session/ControlSession.swift:330:            Task { await streamer.start() }
FerryHost/Session/ControlSession.swift:334:    /// The bulk channel arrived with a valid token: receive files into Downloads (PRD FILE-1).
FerryHost/Session/ControlSession.swift:335:    func attachBulk(_ ch: SecureChannel) {
FerryHost/Session/ControlSession.swift:337:            guard !ended, !isLockedState, permissions.contains(.files) else { ch.close(); return }
FerryHost/Session/ControlSession.swift:338:            bulk?.close()
FerryHost/Session/ControlSession.swift:340:            let receiver = FileReceiver(phoneName: phone.name) { message in ch.send(Frame(.bulk, message.encoded())) }
FerryHost/Session/ControlSession.swift:341:            ch.attach(frames: { frame in
FerryHost/Session/ControlSession.swift:344:            }, closed: { _ in receiver.abandon() })
FerryHost/Session/ControlSession.swift:348:    private func stopScreen() {
FerryHost/Session/ControlSession.swift:351:        video?.close()
FerryHost/Session/ControlSession.swift:356:    func locked() {
FerryHost/Session/ControlSession.swift:361:            channel.send(.event, json: HostEvent.locked(true))
FerryHost/Session/ControlSession.swift:365:    func updatePermissions(_ p: Permissions) {
FerryHost/Session/ControlSession.swift:374:    private func tick() {
FerryHost/Session/ControlSession.swift:383:    func end(_ how: Ending) {
FerryHost/Session/ControlSession.swift:387:            else { channel.close() }
FerryHost/Session/ControlSession.swift:388:            closed()
FerryHost/Session/ControlSession.swift:392:    private func closed() {
FerryHost/Session/ControlSession.swift:397:        bulk?.close()
Ferry/Modes/Keyboard.swift:7:struct KeyboardBridge: UIViewRepresentable {
Ferry/Modes/Keyboard.swift:11:    func makeUIView(context: Context) -> FerryTextView {
Ferry/Modes/Keyboard.swift:14:        DispatchQueue.main.async { _ = v.becomeFirstResponder() }
Ferry/Modes/Keyboard.swift:18:    func updateUIView(_ v: FerryTextView, context: Context) {
Ferry/Modes/Keyboard.swift:26:        if !v.isFirstResponder { DispatchQueue.main.async { _ = v.becomeFirstResponder() } }
Ferry/Modes/Keyboard.swift:29:    static func dismantleUIView(_ v: FerryTextView, coordinator: ()) {
Ferry/Modes/Keyboard.swift:38:    @MainActor static func focusChanged(_ field: FocusedField?) {
Ferry/Modes/Keyboard.swift:43:            // Someone at the Mac moved the focus themselves; the phone stays out of their way.
Ferry/Modes/Keyboard.swift:56:    @MainActor static func userClosed(_ field: FocusedField) {
Ferry/Modes/Keyboard.swift:64:final class FerryTextView: UITextView, UITextViewDelegate {
Ferry/Modes/Keyboard.swift:71:    func configure(settings: InputSettings, palette: Palette) {
Ferry/Modes/Keyboard.swift:94:    func resetShadow(epoch: UInt32) {
Ferry/Modes/Keyboard.swift:99:    /// After a Return or Tab the Mac's caret has moved on; start fresh locally.
Ferry/Modes/Keyboard.swift:100:    private func localReset() {
Ferry/Modes/Keyboard.swift:105:    func textViewDidChange(_ textView: UITextView) {
Ferry/Modes/Keyboard.swift:112:    override func deleteBackward() {
Ferry/Modes/Keyboard.swift:119:        let removed = max(1, before - text.count)
Ferry/Modes/Keyboard.swift:120:        for _ in 0..<removed { connection?.tap(KeyCode.delete) }
Ferry/Modes/Keyboard.swift:126:struct KeyAccessory: View {
Ferry/Modes/Keyboard.swift:208:    private func cap(_ label: String, active: Bool, wide: Bool = false, locked: Bool = false) -> some View {
Ferry/Modes/Keyboard.swift:213:            .overlay(RoundedRectangle(cornerRadius: Tok.corner).stroke(locked ? palette.head : palette.capEdge, lineWidth: locked ? 2 : 1))
Ferry/Modes/Keyboard.swift:216:    private func key(_ label: String, _ code: UInt16) -> some View {
Ferry/Modes/Keyboard.swift:225:    private func modifier(_ glyph: String, _ m: ModifierKeys, _ name: String) -> some View {
Ferry/Modes/Keyboard.swift:227:        return Button { mods.tap(m) } label: { cap(glyph, active: s > 0, locked: s == 2) }
Ferry/Connection/FileSender.swift:9:final class FileSender {
Ferry/Connection/FileSender.swift:10:    struct Item: Identifiable, Equatable {
Ferry/Connection/FileSender.swift:20:    enum Source { case data(Data), file(URL) }
Ferry/Connection/FileSender.swift:31:    func add(name: String, source: Source, size: UInt64) {
Ferry/Connection/FileSender.swift:36:        if !busy { Task { await run() } }
Ferry/Connection/FileSender.swift:39:    private func run() async {
Ferry/Connection/FileSender.swift:47:            guard case .channelToken(let token) = try await c.run(.openBulk) else { return }
Ferry/Connection/FileSender.swift:54:                                            deviceModel: DeviceInfo.model, sessionID: welcome.sessionID, channelToken: token))
Ferry/Connection/FileSender.swift:56:            ch.attach(frames: { frame in
Ferry/Connection/FileSender.swift:58:                DispatchQueue.main.async { MainActor.assumeIsolated { AppModel.shared.files.received(m) } }
Ferry/Connection/FileSender.swift:59:            }, closed: { _ in
Ferry/Connection/FileSender.swift:60:                DispatchQueue.main.async { MainActor.assumeIsolated { AppModel.shared.files.channelClosed() } }
Ferry/Connection/FileSender.swift:63:                let (id, name, source) = queue.removeFirst()
Ferry/Connection/FileSender.swift:64:                await send(id: id, name: name, source: source, over: ch)
Ferry/Connection/FileSender.swift:66:            ch.close()
Ferry/Connection/FileSender.swift:75:    private func send(id: UInt32, name: String, source: Source, over ch: SecureChannel) async {
Ferry/Connection/FileSender.swift:94:            guard let h = try? FileHandle(forReadingFrom: url) else { update(id) { $0.state = .failed("Could not read the file.") }; return }
Ferry/Connection/FileSender.swift:103:                await withCheckedContinuation { waiter = $0 }
Ferry/Connection/FileSender.swift:112:        let result = await withCheckedContinuation { finished[id] = $0 }
Ferry/Connection/FileSender.swift:120:    func received(_ m: BulkMessage) {
Ferry/Connection/FileSender.swift:128:            finished.removeValue(forKey: id)?.resume(returning: m)
Ferry/Connection/FileSender.swift:136:    private func channelClosed() {
Ferry/Connection/FileSender.swift:140:        for (id, c) in finished { c.resume(returning: .failed(id: id, message: "The connection closed.")) }
Ferry/Connection/FileSender.swift:144:    private func failAll(_ message: String) {
Ferry/Connection/FileSender.swift:149:    private func update(_ id: UInt32, _ change: (inout Item) -> Void) {
Ferry/Connection/FileSender.swift:153:    func clearDone() {
Ferry/Connection/FileSender.swift:154:        items.removeAll { if case .saved = $0.state { return true }; return false }
Ferry/Modes/Screen.swift:8:struct ScreenView: View {
Ferry/Modes/Screen.swift:43:                            Text("Glide to move the pointer. The zoomed picture follows it.")
Ferry/Modes/Screen.swift:78:    private func begin() {
Ferry/Modes/Screen.swift:85:    @ViewBuilder private func picture(landscape: Bool) -> some View {
Ferry/Modes/Screen.swift:120:    private func zoomButton(_ icon: String, _ label: String, _ action: @escaping () -> Void) -> some View {
Ferry/Modes/Screen.swift:127:struct VideoLayerView: UIViewRepresentable {
Ferry/Modes/Screen.swift:132:    func makeUIView(context: Context) -> VideoTouchView {
Ferry/Modes/Screen.swift:134:        v.attach(layer)
Ferry/Modes/Screen.swift:139:    func updateUIView(_ v: VideoTouchView, context: Context) {
Ferry/Modes/Screen.swift:145:final class VideoTouchView: UIView {
Ferry/Modes/Screen.swift:158:    func attach(_ l: AVSampleBufferDisplayLayer) {
Ferry/Modes/Screen.swift:167:    override func layoutSubviews() {
Ferry/Modes/Screen.swift:175:    @objc private func pinched(_ g: UIPinchGestureRecognizer) {
Ferry/Modes/Screen.swift:189:    private func displayPoint(_ p: CGPoint) -> CGPoint? {
Ferry/Modes/Screen.swift:197:    private func moveTo(_ p: CGPoint) {
Ferry/Modes/Screen.swift:199:        connection?.send(.moveTo(display: s.display, x: Float(d.x), y: Float(d.y)))
Ferry/Modes/Screen.swift:202:    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
Ferry/Modes/Screen.swift:211:            longTimer?.invalidate()
Ferry/Modes/Screen.swift:216:                    self.moveTo(self.start)
Ferry/Modes/Screen.swift:223:            longTimer?.invalidate()
Ferry/Modes/Screen.swift:228:    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
Ferry/Modes/Screen.swift:242:            longTimer?.invalidate()
Ferry/Modes/Screen.swift:243:            moveTo(start)
Ferry/Modes/Screen.swift:246:        if dragging { moveTo(p) }
Ferry/Modes/Screen.swift:249:    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) { finish(touches, cancelled: false) }
Ferry/Modes/Screen.swift:250:    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) { finish(touches, cancelled: true) }
Ferry/Modes/Screen.swift:252:    private func finish(_ touches: Set<UITouch>, cancelled: Bool) {
Ferry/Modes/Screen.swift:256:        longTimer?.invalidate()
Ferry/Modes/Screen.swift:262:            moveTo(start)
Ferry/Modes/Screen.swift:272:    private func centroid() -> CGPoint {
FerryHost/Focus/FocusWatcher.swift:10:final class FocusWatcher {
FerryHost/Focus/FocusWatcher.swift:13:    /// The caret or selection moved for a reason other than Ferry's own typing: end the typing epoch.
FerryHost/Focus/FocusWatcher.swift:15:    /// When Ferry last typed, so its own caret moves are not mistaken for someone else's.
FerryHost/Focus/FocusWatcher.swift:23:    private var pending: DispatchWorkItem?
FerryHost/Focus/FocusWatcher.swift:24:    private var token: NSObjectProtocol?
FerryHost/Focus/FocusWatcher.swift:28:    func start() {
FerryHost/Focus/FocusWatcher.swift:29:        token = NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main) { note in
FerryHost/Focus/FocusWatcher.swift:36:    private func frontAppChanged(_ running: NSRunningApplication?) {
FerryHost/Focus/FocusWatcher.swift:39:        attach(to: running)
FerryHost/Focus/FocusWatcher.swift:42:    private func attach(to running: NSRunningApplication) {
FerryHost/Focus/FocusWatcher.swift:43:        if let observer { CFRunLoopRemoveSource(CFRunLoopGetMain(), AXObserverGetRunLoopSource(observer), .defaultMode) }
FerryHost/Focus/FocusWatcher.swift:70:    private func notified(_ name: String, _ element: AXUIElement) {
FerryHost/Focus/FocusWatcher.swift:78:    private func queryFocus() {
FerryHost/Focus/FocusWatcher.swift:93:    private func describe(_ e: AXUIElement) -> FocusedField? {
FerryHost/Focus/FocusWatcher.swift:115:    private func string(_ e: AXUIElement, _ attr: String) -> String? {
FerryHost/Focus/FocusWatcher.swift:122:    private func schedule(_ field: FocusedField?) {
FerryHost/Focus/FocusWatcher.swift:124:        let w = DispatchWorkItem { [weak self] in
FerryHost/Focus/FocusWatcher.swift:132:        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25, execute: w)
FerryHost/Session/HostCore.swift:6:enum HostUIEvent: Sendable {
FerryHost/Session/HostCore.swift:9:    case pairingOpened(invite: URL, expiresAt: Date)
FerryHost/Session/HostCore.swift:15:    case locked(Bool)
FerryHost/Session/HostCore.swift:20:struct SessionSummary: Sendable, Equatable, Identifiable {
FerryHost/Session/HostCore.swift:28:struct AllowRequest: Sendable, Equatable, Identifiable {
FerryHost/Session/HostCore.swift:38:final class HostCore: @unchecked Sendable {
FerryHost/Session/HostCore.swift:53:    let queue = DispatchQueue(label: "ferry.host.core")
FerryHost/Session/HostCore.swift:60:    /// Single-use secondary-channel tokens (PRD section 9, channel binding).
FerryHost/Session/HostCore.swift:61:    private struct ChannelToken {
FerryHost/Session/HostCore.swift:69:    private let ui: @Sendable (HostUIEvent) -> Void
FerryHost/Session/HostCore.swift:71:    init(identity: HostIdentity, supportDirectory: URL, ui: @escaping @Sendable (HostUIEvent) -> Void) {
FerryHost/Session/HostCore.swift:85:            onLockChange: { [weak self] locked in self?.lockChanged(locked) },
FerryHost/Session/HostCore.swift:92:    func start() {
FerryHost/Session/HostCore.swift:96:        ui(.locked(isLocked))
FerryHost/Session/HostCore.swift:99:    var isLocked: Bool { sessionState.locked.withLock { $0 } }
FerryHost/Session/HostCore.swift:104:    private func accept(_ link: TCPLink) {
FerryHost/Session/HostCore.swift:110:            link.close()
FerryHost/Session/HostCore.swift:122:                    case .video?, .bulk?: self.startSecondary(channel: channel, info: info)
FerryHost/Session/HostCore.swift:123:                    default: channel.close()
FerryHost/Session/HostCore.swift:131:    private func authorize(role: ChannelRole, key: Data) -> Bool {
FerryHost/Session/HostCore.swift:132:        if trust.isBlocked(key) { return false }
FerryHost/Session/HostCore.swift:135:            return queue.sync { pairing?.isOpen == true && !(pairing?.isExpired(at: now) ?? true) && !backoff.isBlocked(at: wallNow) }
FerryHost/Session/HostCore.swift:142:    /// The pairing backoff is saved across restarts and reboots, so it runs on the wall clock.
FerryHost/Session/HostCore.swift:144:    /// Recently consumed pairing tokens: a match is always reported as reuse, even after the window closed.
FerryHost/Session/HostCore.swift:145:    private var consumedTokens: [(token: Data, until: TimeInterval)] = []
FerryHost/Session/HostCore.swift:154:    func admitPreHello(_ channel: SecureChannel, until hello: @escaping @Sendable () -> Bool) -> Bool {
FerryHost/Session/HostCore.swift:155:        guard preHello < HostCore.maxPreHello else { channel.close(); return false }
FerryHost/Session/HostCore.swift:160:            if !hello() { channel?.close() }
FerryHost/Session/HostCore.swift:165:    private func startControlSession(channel: SecureChannel, info: ChannelInfo, address: String) {
FerryHost/Session/HostCore.swift:166:        guard let phone = trust.phone(forKey: info.remoteStaticKey) else { channel.close(); return }
FerryHost/Session/HostCore.swift:174:    func register(_ session: ControlSession, oneShot: Bool = false) -> (active: Bool, controlledBy: String?) {
FerryHost/Session/HostCore.swift:196:    func takeOver(_ session: ControlSession) {
FerryHost/Session/HostCore.swift:207:            DispatchQueue.global().asyncAfter(deadline: .now() + 0.05) {
FerryHost/Session/HostCore.swift:213:    func isActive(_ session: ControlSession) -> Bool {
FerryHost/Session/HostCore.swift:217:    func unregister(_ session: ControlSession) {
FerryHost/Session/HostCore.swift:233:    private func publishSessions() {
FerryHost/Session/HostCore.swift:240:    func reportActivity(_ session: ControlSession, screen: Bool) {
FerryHost/Session/HostCore.swift:245:    func broadcast(_ e: HostEvent) {
FerryHost/Session/HostCore.swift:249:    func frontAppChanged(bundleID: String, name: String) {
FerryHost/Session/HostCore.swift:255:    func focusChanged(_ field: FocusedField?) {
FerryHost/Session/HostCore.swift:263:    /// A 32-byte token for one secondary channel, bound to this phone key, the control handshake and the role,
FerryHost/Session/HostCore.swift:265:    func issueToken(for session: ControlSession, role: ChannelRole, controlHash: Data) -> Data {
FerryHost/Session/HostCore.swift:266:        let token = PairingWindow.randomToken() + PairingWindow.randomToken()
FerryHost/Session/HostCore.swift:269:            channelTokens[token] = ChannelToken(session: session, role: role, phoneKey: session.phone.publicKey,
FerryHost/Session/HostCore.swift:272:        return token
FerryHost/Session/HostCore.swift:275:    /// Invalidates every token a session holds: control closed, locked, revoked or handed over.
FerryHost/Session/HostCore.swift:276:    func dropTokens(for session: ControlSession) {
FerryHost/Session/HostCore.swift:280:    private func startSecondary(channel: SecureChannel, info: ChannelInfo) {
FerryHost/Session/HostCore.swift:284:        channel.attach(frames: { [weak self] frame in
FerryHost/Session/HostCore.swift:287:                // Nothing happens until the first transport message proves the token (PRD section 9).
FerryHost/Session/HostCore.swift:291:                      hello.role == role, let token = hello.channelToken,
FerryHost/Session/HostCore.swift:292:                      let entry = self.channelTokens.removeValue(forKey: token),
FerryHost/Session/HostCore.swift:295:                    channel.send(Frame(.goodbye, (try? WireJSON.encode(Goodbye(.tokenInvalid))) ?? Data()), thenClose: true)
FerryHost/Session/HostCore.swift:298:                if role == .bulk { session.attachBulk(channel) } else { session.attachVideo(channel) }
FerryHost/Session/HostCore.swift:300:        }, closed: { _ in })
FerryHost/Session/HostCore.swift:307:    /// Ends the typing epoch: the Mac's caret may have moved.
FerryHost/Session/HostCore.swift:308:    func bumpEpoch() {
FerryHost/Session/HostCore.swift:316:    // MARK: Pause, lock, local input, sleep
FerryHost/Session/HostCore.swift:318:    func setPaused(_ value: Bool) {
FerryHost/Session/HostCore.swift:325:    private func localInputStarted() {
FerryHost/Session/HostCore.swift:331:    private func lockChanged(_ locked: Bool) {
FerryHost/Session/HostCore.swift:332:        ui(.locked(locked))
FerryHost/Session/HostCore.swift:334:            if locked {
FerryHost/Session/HostCore.swift:336:                controls.values.forEach { $0.locked() }
FerryHost/Session/HostCore.swift:338:                // A fresh handshake after unlock (PRD CONN-7): the phones reconnect by themselves.
FerryHost/Session/HostCore.swift:339:                controls.values.forEach { $0.end(.goodbye(Goodbye(.locked, "The Mac was unlocked. Reconnecting."))) }
FerryHost/Session/HostCore.swift:340:                controls.removeAll()
FerryHost/Session/HostCore.swift:347:    private func goingToSleep() {
FerryHost/Session/HostCore.swift:351:    func revoke(phoneID: String) {
FerryHost/Session/HostCore.swift:354:                s.end(.goodbye(Goodbye(.revoked, "This phone was removed on the Mac.")))
FerryHost/Session/HostCore.swift:364:    func revokeSession(phoneID: String) {
FerryHost/Session/HostCore.swift:375:    func permissionsChanged(phoneID: String) {
FerryHost/Session/HostCore.swift:384:    func openPairing() {
FerryHost/Session/HostCore.swift:389:            let invite = PairingInvite(hostPublicKey: identity.keyPair.publicKey, token: window.token,
FerryHost/Session/HostCore.swift:395:                guard let self, let p = self.pairing, p.token == window.token else { return }
FerryHost/Session/HostCore.swift:396:                self.closePairing()
FerryHost/Session/HostCore.swift:401:    func closePairing() {
FerryHost/Session/HostCore.swift:403:            pairing?.close()
FerryHost/Session/HostCore.swift:409:    private func startPairSession(channel: SecureChannel, info: ChannelInfo) {
FerryHost/Session/HostCore.swift:416:    /// The token from a pair session's first transport message.
FerryHost/Session/HostCore.swift:417:    func checkToken(_ token: Data, from session: PairSession) -> PairingWindow.Check {
FerryHost/Session/HostCore.swift:418:        consumedTokens.removeAll { $0.until < now }
FerryHost/Session/HostCore.swift:419:        let tombstoned = consumedTokens.contains { PairingWindow.constantTimeEqual($0.token, token) }
FerryHost/Session/HostCore.swift:424:            result = window.check(token, at: now)
FerryHost/Session/HostCore.swift:426:            if result == .accepted { consumedTokens.append((token, now + 600)) }
FerryHost/Session/HostCore.swift:428:            result = .closed
FerryHost/Session/HostCore.swift:436:            for (id, other) in pairSessions where other !== session && other.awaitingAllow {
FerryHost/Session/HostCore.swift:437:                other.finish(.tokenReused)
FerryHost/Session/HostCore.swift:441:            pairing?.close()
FerryHost/Session/HostCore.swift:444:        case .wrong, .expired, .closed:
FerryHost/Session/HostCore.swift:451:    func requestAllow(_ session: PairSession) {
FerryHost/Session/HostCore.swift:457:    func decide(_ id: UUID, allow: Bool, permissions: Permissions) {
FerryHost/Session/HostCore.swift:459:            guard let s = pairSessions.removeValue(forKey: id) else { return }
FerryHost/Session/HostCore.swift:463:                                        pairedAt: Date(), lastSeen: nil, blocked: false)
FerryHost/Session/HostCore.swift:466:                pairing?.close()
FerryHost/Session/HostCore.swift:476:    func pairSessionEnded(_ s: PairSession) {
FerryHost/Session/HostCore.swift:478:            if pairSessions.removeValue(forKey: s.id) != nil, s.awaitingAllow {
Ferry/Connection/ScreenSession.swift:13:final class ScreenSession {
Ferry/Connection/ScreenSession.swift:34:    func start(connection: MacConnection, maxPixels: CGSize, quality: ScreenRequest.Quality = .automatic) {
Ferry/Connection/ScreenSession.swift:48:        Task {
Ferry/Connection/ScreenSession.swift:50:                guard case .screenStarted(let token) = try await connection.run(.startScreen(req)) else { return }
Ferry/Connection/ScreenSession.swift:52:                openChannel(connection: connection, welcome: welcome, token: token, gen: gen)
Ferry/Connection/ScreenSession.swift:61:    private func openChannel(connection: MacConnection, welcome: Welcome, token: Data, gen: Int) {
Ferry/Connection/ScreenSession.swift:66:        let sink = VideoSink(layer: layer, channel: ch, clockOffset: { connection.clockOffset })
Ferry/Connection/ScreenSession.swift:73:                              deviceModel: DeviceInfo.model, sessionID: welcome.sessionID, channelToken: token)
Ferry/Connection/ScreenSession.swift:76:        ch.attach(frames: { frame in sink.handle(frame) }, closed: { _ in
Ferry/Connection/ScreenSession.swift:77:            DispatchQueue.main.async {
Ferry/Connection/ScreenSession.swift:86:            DispatchQueue.main.async {
Ferry/Connection/ScreenSession.swift:100:            DispatchQueue.main.async { MainActor.assumeIsolated { AppModel.shared.connection?.perform(.requestKeyframe) } }
Ferry/Connection/ScreenSession.swift:104:    func stop() {
Ferry/Connection/ScreenSession.swift:106:        channel?.close()
Ferry/Connection/ScreenSession.swift:116:    func setZoom(_ z: Double) {
Ferry/Connection/ScreenSession.swift:121:    private func followPointer() {
Ferry/Connection/ScreenSession.swift:128:    private func sendRegion(force: Bool) {
Ferry/Connection/ScreenSession.swift:145:    func displayPoint(fromPicture u: CGPoint) -> CGPoint {
Ferry/Connection/ScreenSession.swift:152:final class VideoSink: @unchecked Sendable {
Ferry/Connection/ScreenSession.swift:153:    struct Stats { var fps: Double; var latencyMs: Double?; var region: NormalizedRect; var cursor: CGPoint?; var size: CGSize }
Ferry/Connection/ScreenSession.swift:157:    private let clockOffset: @MainActor () -> Int64?
Ferry/Connection/ScreenSession.swift:166:    var onStats: (@Sendable (Stats) -> Void)?
Ferry/Connection/ScreenSession.swift:167:    var onNeedKeyframe: (@Sendable () -> Void)?
Ferry/Connection/ScreenSession.swift:169:    init(layer: AVSampleBufferDisplayLayer, channel: SecureChannel, clockOffset: @escaping @MainActor () -> Int64?) {
Ferry/Connection/ScreenSession.swift:172:        self.clockOffset = clockOffset
Ferry/Connection/ScreenSession.swift:175:    func handle(_ frame: Frame) {
Ferry/Connection/ScreenSession.swift:199:    private func ack(_ v: VideoFrame) {
Ferry/Connection/ScreenSession.swift:203:    private func askKeyframe() {
Ferry/Connection/ScreenSession.swift:210:    private func stats(_ v: VideoFrame) {
Ferry/Connection/ScreenSession.swift:222:        latencies.removeAll(keepingCapacity: true)
Ferry/Connection/ScreenSession.swift:226:        let getter = clockOffset
Ferry/Connection/ScreenSession.swift:227:        DispatchQueue.main.async { [weak self] in
Ferry/Connection/ScreenSession.swift:233:    static func formatDescription(_ v: VideoFrame) -> CMVideoFormatDescription? {
Ferry/Connection/ScreenSession.swift:241:        joined.withUnsafeBytes { raw in
Ferry/Connection/ScreenSession.swift:243:            let pointers = offsets.map { UnsafePointer(base + $0) }
Ferry/Connection/ScreenSession.swift:244:            pointers.withUnsafeBufferPointer { ptrs in
Ferry/Connection/ScreenSession.swift:245:                sizes.withUnsafeBufferPointer { sz in
Ferry/Connection/ScreenSession.swift:261:    static func sampleBuffer(_ payload: Data, format: CMVideoFormatDescription) -> CMSampleBuffer? {
Ferry/Connection/ScreenSession.swift:262:        var block: CMBlockBuffer?
Ferry/Connection/ScreenSession.swift:263:        guard CMBlockBufferCreateWithMemoryBlock(allocator: nil, memoryBlock: nil, blockLength: payload.count, blockAllocator: nil,
Ferry/Connection/ScreenSession.swift:264:                                                 customBlockSource: nil, offsetToData: 0, dataLength: payload.count, flags: 0,
Ferry/Connection/ScreenSession.swift:265:                                                 blockBufferOut: &block) == noErr, let block else { return nil }
Ferry/Connection/ScreenSession.swift:266:        let copied = payload.withUnsafeBytes { raw in
Ferry/Connection/ScreenSession.swift:267:            CMBlockBufferReplaceDataBytes(with: raw.baseAddress!, blockBuffer: block, offsetIntoDestination: 0, dataLength: payload.count)
Ferry/Connection/ScreenSession.swift:272:        guard CMSampleBufferCreateReady(allocator: nil, dataBuffer: block, formatDescription: format, sampleCount: 1,
Ferry/Connection/ScreenSession.swift:275:        if let attachments = CMSampleBufferGetSampleAttachmentsArray(sample, createIfNecessary: true), CFArrayGetCount(attachments) > 0 {
Ferry/Connection/ScreenSession.swift:276:            let dict = unsafeBitCast(CFArrayGetValueAtIndex(attachments, 0), to: CFMutableDictionary.self)
Ferry/Intents/FerryIntents.swift:7:/// and closes. A one-shot never replaces this phone's session, never takes over and never holds input.
Ferry/Intents/FerryIntents.swift:10:    static func run(_ command: Command) async throws -> ReplyValue {
Ferry/Intents/FerryIntents.swift:13:            return try await c.run(command, timeout: 8)
Ferry/Intents/FerryIntents.swift:18:        return try await withThrowingTaskGroup(of: ReplyValue.self) { group in
Ferry/Intents/FerryIntents.swift:19:            group.addTask { try await OneShotClient(mac: mac, identity: model.identity).send(command) }
Ferry/Intents/FerryIntents.swift:20:            group.addTask {
Ferry/Intents/FerryIntents.swift:21:                try await Task.sleep(for: .seconds(command.isLongRunning ? 70 : 4))
Ferry/Intents/FerryIntents.swift:24:            let first = try await group.next()!
Ferry/Intents/FerryIntents.swift:30:    static func say(_ value: ReplyValue) -> String {
Ferry/Intents/FerryIntents.swift:44:final class OneShotClient: @unchecked Sendable {
Ferry/Intents/FerryIntents.swift:53:    func send(_ command: Command) async throws -> ReplyValue {
Ferry/Intents/FerryIntents.swift:60:        return try await withCheckedThrowingContinuation { (cont: CheckedContinuation<ReplyValue, Error>) in
Ferry/Intents/FerryIntents.swift:66:            ch.attach(frames: { frame in
Ferry/Intents/FerryIntents.swift:80:                    state.finish(.failure(CommandFailure(.failed, g?.message.isEmpty == false ? g!.message : "The Mac closed the connection.")))
Ferry/Intents/FerryIntents.swift:84:            }, closed: { _ in
Ferry/Intents/FerryIntents.swift:91:private final class OneShotState: @unchecked Sendable {
Ferry/Intents/FerryIntents.swift:92:    private let lock = NSLock()
Ferry/Intents/FerryIntents.swift:95:    func finish(_ r: Result<ReplyValue, Error>) {
Ferry/Intents/FerryIntents.swift:96:        lock.lock()
Ferry/Intents/FerryIntents.swift:99:        lock.unlock()
Ferry/Intents/FerryIntents.swift:106:struct PlayPauseMacIntent: AppIntent {
Ferry/Intents/FerryIntents.swift:109:    @MainActor func perform() async throws -> some IntentResult & ProvidesDialog {
Ferry/Intents/FerryIntents.swift:110:        _ = try await OneShot.run(.media(.playPause))
Ferry/Intents/FerryIntents.swift:115:struct NextTrackMacIntent: AppIntent {
Ferry/Intents/FerryIntents.swift:117:    @MainActor func perform() async throws -> some IntentResult & ProvidesDialog {
Ferry/Intents/FerryIntents.swift:118:        _ = try await OneShot.run(.media(.next))
Ferry/Intents/FerryIntents.swift:123:struct MacVolumeUpIntent: AppIntent {
Ferry/Intents/FerryIntents.swift:125:    @MainActor func perform() async throws -> some IntentResult & ProvidesDialog {
Ferry/Intents/FerryIntents.swift:126:        let v = try await OneShot.run(.stepVolume(up: true))
Ferry/Intents/FerryIntents.swift:131:struct MacVolumeDownIntent: AppIntent {
Ferry/Intents/FerryIntents.swift:133:    @MainActor func perform() async throws -> some IntentResult & ProvidesDialog {
Ferry/Intents/FerryIntents.swift:134:        let v = try await OneShot.run(.stepVolume(up: false))
Ferry/Intents/FerryIntents.swift:139:struct MuteMacIntent: AppIntent {
Ferry/Intents/FerryIntents.swift:141:    @MainActor func perform() async throws -> some IntentResult & ProvidesDialog {
Ferry/Intents/FerryIntents.swift:142:        guard case .volume(let v) = try await OneShot.run(.getVolume), let muted = v.muted else {
Ferry/Intents/FerryIntents.swift:145:        _ = try await OneShot.run(.setMuted(!muted))
Ferry/Intents/FerryIntents.swift:150:struct LockMacIntent: AppIntent {
Ferry/Intents/FerryIntents.swift:152:    @MainActor func perform() async throws -> some IntentResult & ProvidesDialog {
Ferry/Intents/FerryIntents.swift:153:        _ = try await OneShot.run(.power(.lock))
Ferry/Intents/FerryIntents.swift:154:        return .result(dialog: "The Mac is locked.")
Ferry/Intents/FerryIntents.swift:158:struct MacDisplayOffIntent: AppIntent {
Ferry/Intents/FerryIntents.swift:160:    @MainActor func perform() async throws -> some IntentResult & ProvidesDialog {
Ferry/Intents/FerryIntents.swift:161:        _ = try await OneShot.run(.power(.displayOff))
Ferry/Intents/FerryIntents.swift:166:struct RunMacShortcutIntent: AppIntent {
Ferry/Intents/FerryIntents.swift:173:    @MainActor func perform() async throws -> some IntentResult & ProvidesDialog {
Ferry/Intents/FerryIntents.swift:174:        guard case .shortcuts(let list) = try await OneShot.run(.listShortcuts),
Ferry/Intents/FerryIntents.swift:179:        let out = try await OneShot.run(.runShortcut(id: match.id, input: nil))
Ferry/Intents/FerryIntents.swift:192:struct OpenFerryIntent: AppIntent {
Ferry/Intents/FerryIntents.swift:197:    @MainActor func perform() async throws -> some IntentResult {
Ferry/Intents/FerryIntents.swift:203:struct FerryShortcuts: AppShortcutsProvider {
Ferry/Intents/FerryIntents.swift:209:        AppShortcut(intent: LockMacIntent(), phrases: ["Lock my Mac with \(.applicationName)"], shortTitle: "Lock the Mac", systemImageName: "lock")

codex
I’ve mapped the requirements to the implementation. I’m now concentrating first on the highest-risk boundaries: single-use secondary tokens, attachment lifecycle, and bulk-file path/size handling; then I’ll validate the streaming and UI concurrency paths.
hook: PreToolUse
hook: PreToolUse
hook: PreToolUse
hook: PreToolUse
hook: PreToolUse Completed
hook: PreToolUse Completed
hook: PreToolUse Completed
hook: PreToolUse Completed
exec
/bin/zsh -lc "nl -ba FerryHost/Session/HostCore.swift | sed -n '1,520p'" in /Users/hatim/Desktop/ferry
exec
/bin/zsh -lc "nl -ba FerryHost/Session/ControlSession.swift | sed -n '1,450p'" in /Users/hatim/Desktop/ferry
exec
/bin/zsh -lc "nl -ba FerryHost/Session/CommandRouter.swift | sed -n '1,280p'; nl -ba FerryKit/Sources/FerryKit/Wire/Video.swift | sed -n '1,140p'" in /Users/hatim/Desktop/ferry
 succeeded in 0ms:
     1	import AppKit
     2	import FerryKit
     3	
     4	/// One phone's control channel: hello and welcome, hot input, commands, events, heartbeats (PRD 6.2, 6.3).
     5	final class ControlSession: @unchecked Sendable {
     6	    enum Ending: Sendable { case goodbye(Goodbye), silent }
     7	
     8	    let phone: PairedPhone
     9	    let address: String
    10	    private unowned let core: HostCore
    11	    private let channel: SecureChannel
    12	    private let queue = DispatchQueue(label: "ferry.host.session")
    13	    private var helloReceived = false
    14	    private(set) var oneShot = false
    15	    var hasHello: Bool { queue.sync { helloReceived } }
    16	    /// Request IDs this session already ran, with their replies (PRD CONN-9).
    17	    private var completed: [UInt32: Result<ReplyValue, CommandFailure>] = [:]
    18	    private var inFlightIDs: Set<UInt32> = []
    19	    /// Modifiers held with each pressed key and button, so a re-press after a stall keeps them.
    20	    private var heldMods: [String: ModifierKeys] = [:]
    21	    private var permissions: Permissions
    22	    private var active = false
    23	    private var isLockedState = false
    24	    private var held = HeldInput()
    25	    private var watch = HeartbeatWatch(now: ProcessInfo.processInfo.systemUptime)
    26	    private var timer: DispatchSourceTimer?
    27	    private var historyID: UUID?
    28	    private var ended = false
    29	    private var timings: [InputTiming] = []
    30	    private var lastActivityReport: TimeInterval = 0
    31	    private let sessionID = PairingWindow.randomToken()
    32	    var sessionToken: Data { sessionID }
    33	    private var screen: ScreenStreamer?
    34	    private var video: SecureChannel?
    35	    private var pendingScreen: ScreenRequest?
    36	    private var bulk: SecureChannel?
    37	
    38	    init(core: HostCore, channel: SecureChannel, phone: PairedPhone, address: String) {
    39	        self.core = core
    40	        self.channel = channel
    41	        self.phone = phone
    42	        self.address = address
    43	        self.permissions = phone.permissions
    44	    }
    45	
    46	    func start() {
    47	        channel.attach(
    48	            frames: { [weak self] frame in
    49	                guard let self else { return }
    50	                self.queue.async { self.handle(frame) }
    51	            },
    52	            closed: { [weak self] _ in
    53	                guard let self else { return }
    54	                self.queue.async { self.closed() }
    55	            }
    56	        )
    57	        let t = DispatchSource.makeTimerSource(queue: queue)
    58	        t.schedule(deadline: .now() + 0.1, repeating: 0.1, leeway: .milliseconds(10))
    59	        t.setEventHandler { [weak self] in self?.tick() }
    60	        timer = t
    61	        t.resume()
    62	    }
    63	
    64	    // MARK: Frames
    65	
    66	    private func handle(_ frame: Frame) {
    67	        guard !ended else { return }
    68	        if !helloReceived {
    69	            guard frame.type == .hello, let hello = try? WireJSON.decode(Hello.self, from: frame.payload), hello.role == .control else {
    70	                end(.goodbye(Goodbye(.protocolError, "Expected hello.")))
    71	                return
    72	            }
    73	            guard hello.protocolVersion == ferryProtocolVersion else {
    74	                end(.goodbye(Goodbye(.versionMismatch, "This Mac runs Ferry protocol \(ferryProtocolVersion). Update the app.")))
    75	                return
    76	            }
    77	            helloReceived = true
    78	            watch.heard(at: now)
    79	            historyID = core.history.begin(phoneID: phone.id, phoneName: phone.name)
    80	            oneShot = hello.oneShot == true
    81	            let result = core.queue.sync { core.register(self, oneShot: oneShot) }
    82	            active = result.active
    83	            isLockedState = core.isLocked
    84	            sendWelcome(controlledBy: result.controlledBy)
    85	            return
    86	        }
    87	        switch frame.type {
    88	        case .input:
    89	            guard let msg = try? InputMessage(decoding: frame.payload) else {
    90	                end(.goodbye(Goodbye(.protocolError, "Bad input frame.")))
    91	                return
    92	            }
    93	            input(msg)
    94	        case .ping:
    95	            guard let ping = try? Ping(decoding: frame.payload) else { return }
    96	            let received = monotonicNanos()
    97	            let pong = Pong(id: ping.id, phoneSent: ping.phoneSent, hostReceived: received, hostSent: monotonicNanos())
    98	            channel.send(Frame(.pong, pong.encoded()))
    99	            watch.heard(at: now)
   100	        case .command:
   101	            guard let env = try? WireJSON.decode(CommandEnvelope.self, from: frame.payload) else {
   102	                end(.goodbye(Goodbye(.protocolError, "Bad command.")))
   103	                return
   104	            }
   105	            command(env)
   106	        case .goodbye:
   107	            end(.silent)
   108	        default:
   109	            end(.goodbye(Goodbye(.protocolError, "Unexpected frame.")))
   110	        }
   111	    }
   112	
   113	    private var now: TimeInterval { ProcessInfo.processInfo.systemUptime }
   114	
   115	    private func sendWelcome(controlledBy: String?) {
   116	        let welcome = Welcome(
   117	            hostID: core.identity.hostID, hostName: core.hostName, hostModel: SystemInfo.model,
   118	            osVersion: SystemInfo.osVersion, sessionID: sessionID, permissions: permissions,
   119	            capabilities: SystemInfo.capabilities(), locked: isLockedState, paused: core.isPaused,
   120	            displays: SystemInfo.displays(), channelTokens: [:], hostTime: monotonicNanos())
   121	        channel.send(.welcome, json: welcome)
   122	        send(event: .typingEpoch(core.currentEpoch))
   123	        send(event: .controlledBy(controlledBy))
   124	        if let (id, name) = core.lastFrontApp.withLock({ $0 }) {
   125	            send(event: .frontApp(bundleID: id, name: name))
   126	        } else if let front = NSWorkspace.shared.frontmostApplication {
   127	            send(event: .frontApp(bundleID: front.bundleIdentifier ?? "", name: front.localizedName ?? ""))
   128	        }
   129	        send(event: .focus(core.lastFocus.withLock { $0 }))
   130	    }
   131	
   132	    // MARK: Input (PRD 6.3, 6.4)
   133	
   134	    /// May this session's input reach the Mac right now?
   135	    private var inputAllowed: Bool {
   136	        active && permissions.contains(.input) && !isLockedState && !core.isPaused && !core.localInput.isPaused()
   137	    }
   138	
   139	    private func input(_ msg: InputMessage) {
   140	        watch.heard(at: now)
   141	        let injector = core.injector
   142	        if case let .heartbeat(keys, buttons) = msg.event {
   143	            guard inputAllowed else { releaseAll(); return }
   144	            let changes = held.reconcile(heldKeys: keys, heldButtons: buttons)
   145	            let mods = heldMods
   146	            if !changes.isEmpty { injector.queue.async { ControlSession.apply(changes, injector, mods: mods) } }
   147	            return
   148	        }
   149	        guard inputAllowed else {
   150	            releaseAll()
   151	            return
   152	        }
   153	        held.note(msg.event)
   154	        switch msg.event {
   155	        case let .key(code, down, mods): heldMods["k\(code)"] = down ? mods : nil
   156	        case let .button(b, down, mods): heldMods["b\(b.rawValue)"] = down ? mods : nil
   157	        default: break
   158	        }
   159	        let epochEnds: Bool
   160	        switch msg.event {
   161	        case .button(_, true, _), .scroll(_, _, .began, _): epochEnds = true
   162	        case let .key(code, true, _): epochEnds = KeyCode.navigation.contains(code)
   163	        default: epochEnds = false
   164	        }
   165	        let epoch = core.currentEpoch
   166	        let seq = msg.seq, touch = msg.touchTime
   167	        let pasteApp = false
   168	        injector.queue.async { [weak self] in
   169	            switch msg.event {
   170	            case let .move(dx, dy, raw):
   171	                injector.move(dx: Double(dx), dy: Double(dy), raw: raw, modifiers: [])
   172	            case let .moveTo(display, x, y):
   173	                injector.move(toDisplay: display, x: Double(x), y: Double(y))
   174	            case let .button(b, down, mods):
   175	                injector.button(b, down: down, modifiers: Injector.flags(for: mods))
   176	            case let .scroll(dx, dy, phase, momentum):
   177	                injector.scroll(fingerDX: Double(dx), fingerDY: Double(dy), phase: phase, momentum: momentum)
   178	            case let .key(code, down, mods):
   179	                injector.key(code, down: down, modifiers: Injector.flags(for: mods))
   180	            case let .text(e, delete, insert):
   181	                // Deletes only count inside the current epoch (PRD KEY-1).
   182	                injector.type(insert, deleting: e == epoch ? Int(delete) : 0, pasteApp: pasteApp)
   183	            case let .gesture(g):
   184	                injector.gesture(g)
   185	            case .heartbeat:
   186	                break
   187	            }
   188	            let injected = monotonicNanos()
   189	            guard let self else { return }
   190	            self.queue.async { self.recordTiming(seq: seq, touch: touch, injected: injected) }
   191	        }
   192	        if epochEnds { core.bumpEpoch() }
   193	        if now - lastActivityReport > 0.5 {
   194	            lastActivityReport = now
   195	            core.reportActivity(self, screen: screen != nil)
   196	        }
   197	    }
   198	
   199	    static func apply(_ changes: [HeldInput.Change], _ injector: Injector, mods: [String: ModifierKeys] = [:]) {
   200	        for c in changes {
   201	            switch c {
   202	            case .pressKey(let k): injector.key(k, down: true, modifiers: Injector.flags(for: mods["k\(k)"] ?? []))
   203	            case .releaseKey(let k): injector.key(k, down: false, modifiers: [])
   204	            case .pressButton(let b): injector.button(b, down: true, modifiers: Injector.flags(for: mods["b\(b.rawValue)"] ?? []))
   205	            case .releaseButton(let b): injector.button(b, down: false, modifiers: [])
   206	            }
   207	        }
   208	    }
   209	
   210	    private func releaseAll() {
   211	        let changes = held.releaseAll()
   212	        guard !changes.isEmpty else { return }
   213	        let injector = core.injector
   214	        injector.queue.async { ControlSession.apply(changes, injector) }
   215	    }
   216	
   217	    private func recordTiming(seq: UInt32, touch: UInt64, injected: UInt64) {
   218	        timings.append(InputTiming(seq: seq, touchTime: touch, injected: injected))
   219	        if timings.count > 240 { timings.removeFirst(timings.count - 240) }
   220	    }
   221	
   222	    // MARK: Commands
   223	
   224	    private func command(_ env: CommandEnvelope) {
   225	        // Duplicates of a state-changing request never run twice.
   226	        if env.command.changesState {
   227	            if let done = completed[env.id] { channel.send(.reply, json: Reply(id: env.id, result: done)); return }
   228	            if inFlightIDs.contains(env.id) { return }
   229	        }
   230	        if isLockedState, !env.command.allowedWhileLocked {
   231	            reply(env.id, .failure(CommandFailure(.locked, "The Mac is locked. Unlock it at the Mac to do this.")))
   232	            return
   233	        }
   234	        if case .takeOver = env.command {
   235	            core.takeOver(self)
   236	            reply(env.id, .success(.done))
   237	            return
   238	        }
   239	        let perm = env.command.requiredPermission
   240	        if !perm.isEmpty, !permissions.isSuperset(of: perm) {
   241	            reply(env.id, .failure(CommandFailure(.notPermitted, "This phone is not allowed to do that. Change it in Ferry Host's settings.")))
   242	            return
   243	        }
   244	        if env.command.changesState, !active {
   245	            reply(env.id, .failure(CommandFailure(.busy, "Another phone is in control.")))
   246	            return
   247	        }
   248	        if let id = historyID, !perm.isEmpty { core.history.used(perm, in: id) }
   249	        if env.command.changesState { inFlightIDs.insert(env.id) }
   250	        switch env.command {
   251	        case .startScreen(let r):
   252	            guard SystemInfo.capabilities().canCaptureScreen else {
   253	                reply(env.id, .failure(CommandFailure(.permissionMissing, "Turn on Screen Recording for Ferry Host in System Settings, then try again.")))
   254	                return
   255	            }
   256	            stopScreen()
   257	            pendingScreen = r
   258	            let token = core.issueToken(for: self, role: .video, controlHash: channel.info?.handshakeHash ?? Data())
   259	            reply(env.id, .success(.screenStarted(channelToken: token)))
   260	        case .updateScreen(let r):
   261	            pendingScreen = r
   262	            if let s = screen { Task { await s.update(r) } }
   263	            reply(env.id, .success(.done))
   264	        case .stopScreen:
   265	            stopScreen()
   266	            reply(env.id, .success(.done))
   267	        case .requestKeyframe:
   268	            screen?.requestKeyframe()
   269	            reply(env.id, .success(.done))
   270	        case .openBulk:
   271	            let token = core.issueToken(for: self, role: .bulk, controlHash: channel.info?.handshakeHash ?? Data())
   272	            reply(env.id, .success(.channelToken(token)))
   273	        default:
   274	            core.commands.run(env, for: self) { [weak self] result in self?.reply(env.id, result) }
   275	        }
   276	    }
   277	
   278	    private func reply(_ id: UInt32, _ result: Result<ReplyValue, CommandFailure>) {
   279	        queue.async { [self] in
   280	            if inFlightIDs.remove(id) != nil {
   281	                completed[id] = result
   282	                if completed.count > 256, let oldest = completed.keys.min() { completed[oldest] = nil }
   283	            }
   284	            // A reply over the frame limit would make the phone drop the channel; say so instead.
   285	            let encoded = (try? WireJSON.encode(Reply(id: id, result: result))) ?? Data()
   286	            if encoded.count > FrameType.reply.maxPayload {
   287	                channel.send(.reply, json: Reply(id: id, result: .failure(CommandFailure(.failed, "That is too large to send to the phone."))))
   288	            } else {
   289	                channel.send(Frame(.reply, encoded))
   290	            }
   291	        }
   292	    }
   293	
   294	    // MARK: Events and state
   295	
   296	    func send(event: HostEvent) {
   297	        queue.async { [self] in
   298	            guard helloReceived, !ended else { return }
   299	            channel.send(.event, json: event)
   300	        }
   301	    }
   302	
   303	    func setActive(_ value: Bool, controlledBy: String?) {
   304	        queue.async { [self] in
   305	            active = value
   306	            if !value { releaseAll() }
   307	            channel.send(.event, json: HostEvent.controlledBy(controlledBy))
   308	        }
   309	    }
   310	
   311	    /// The video channel arrived with a valid token: start capturing (PRD SCR-1).
   312	    func attachVideo(_ ch: SecureChannel) {
   313	        queue.async { [self] in
   314	            guard !ended, !isLockedState, let request = pendingScreen, permissions.contains(.screen) else { ch.close(); return }
   315	            video?.close()
   316	            video = ch
   317	            let streamer = ScreenStreamer(request: request, send: { frame in
   318	                ch.send(Frame(.videoFrame, frame.encoded()))
   319	            }, onError: { [weak self] message in
   320	                self?.send(event: .screenError(message))
   321	            })
   322	            screen = streamer
   323	            ch.attach(frames: { [weak streamer] frame in
   324	                if frame.type == .videoAck, let ack = try? VideoAck(decoding: frame.payload) { streamer?.ack(ack.number) }
   325	            }, closed: { [weak self] _ in
   326	                guard let self else { return }
   327	                self.queue.async { if self.video === ch { self.stopScreen() } }
   328	            })
   329	            core.reportActivity(self, screen: true)
   330	            Task { await streamer.start() }
   331	        }
   332	    }
   333	
   334	    /// The bulk channel arrived with a valid token: receive files into Downloads (PRD FILE-1).
   335	    func attachBulk(_ ch: SecureChannel) {
   336	        queue.async { [self] in
   337	            guard !ended, !isLockedState, permissions.contains(.files) else { ch.close(); return }
   338	            bulk?.close()
   339	            bulk = ch
   340	            let receiver = FileReceiver(phoneName: phone.name) { message in ch.send(Frame(.bulk, message.encoded())) }
   341	            ch.attach(frames: { frame in
   342	                guard frame.type == .bulk, let m = try? BulkMessage(decoding: frame.payload) else { return }
   343	                receiver.handle(m)
   344	            }, closed: { _ in receiver.abandon() })
   345	        }
   346	    }
   347	
   348	    private func stopScreen() {
   349	        screen?.stop()
   350	        screen = nil
   351	        video?.close()
   352	        video = nil
   353	        core.dropTokens(for: self)
   354	    }
   355	
   356	    func locked() {
   357	        queue.async { [self] in
   358	            isLockedState = true
   359	            stopScreen()
   360	            releaseAll()
   361	            channel.send(.event, json: HostEvent.locked(true))
   362	        }
   363	    }
   364	
   365	    func updatePermissions(_ p: Permissions) {
   366	        queue.async { [self] in
   367	            permissions = p
   368	            if !p.contains(.input) { releaseAll() }
   369	            if !p.contains(.screen) { stopScreen() }
   370	            channel.send(.event, json: HostEvent.permissions(p))
   371	        }
   372	    }
   373	
   374	    private func tick() {
   375	        guard helloReceived, !ended else { return }
   376	        if watch.isSilent(at: now) { releaseAll() }
   377	        if !timings.isEmpty, Int(now * 10) % 10 == 0 {
   378	            channel.send(.event, json: HostEvent.inputTimings(timings))
   379	            timings = []
   380	        }
   381	    }
   382	
   383	    func end(_ how: Ending) {
   384	        queue.async { [self] in
   385	            guard !ended else { return }
   386	            if case .goodbye(let g) = how { channel.send(Frame(.goodbye, (try? WireJSON.encode(g)) ?? Data()), thenClose: true) }
   387	            else { channel.close() }
   388	            closed()
   389	        }
   390	    }
   391	
   392	    private func closed() {
   393	        guard !ended else { return }
   394	        ended = true
   395	        timer?.cancel()
   396	        stopScreen()
   397	        bulk?.close()
   398	        releaseAll()
   399	        if let id = historyID { core.history.end(id) }
   400	        core.unregister(self)
   401	    }
   402	}

 succeeded in 0ms:
     1	import AppKit
     2	import Synchronization
     3	import FerryKit
     4	
     5	/// What the menu, pill and windows need to know, sent to the main thread in order.
     6	enum HostUIEvent: Sendable {
     7	    case advertising(HostServer.Advertising)
     8	    case sessions([SessionSummary])
     9	    case pairingOpened(invite: URL, expiresAt: Date)
    10	    case pairingClosed
    11	    case allowRequest(AllowRequest)
    12	    case allowCancelled(String)
    13	    case paired(PairedPhone)
    14	    case paused(Bool)
    15	    case locked(Bool)
    16	    case activity(phoneName: String, screen: Bool)
    17	    case phonesChanged
    18	}
    19	
    20	struct SessionSummary: Sendable, Equatable, Identifiable {
    21	    var id: String
    22	    var phoneName: String
    23	    var model: String
    24	    var active: Bool
    25	    var address: String
    26	}
    27	
    28	struct AllowRequest: Sendable, Equatable, Identifiable {
    29	    var id: UUID
    30	    var phoneName: String
    31	    var model: String
    32	    var matchCode: String
    33	    var publicKey: Data
    34	}
    35	
    36	/// Everything Ferry Host does for phones. Sessions, pairing and policy live on `queue`; input runs on the
    37	/// injector's queue in arrival order.
    38	final class HostCore: @unchecked Sendable {
    39	    let identity: HostIdentity
    40	    let trust: TrustStore
    41	    let history: History
    42	    let injector = Injector()
    43	    let commands: CommandRouter
    44	    private(set) var server: HostServer!
    45	    private(set) var localInput: LocalInputMonitor!
    46	    private(set) var sessionState: SessionStateMonitor!
    47	    let paused = Mutex<Bool>(false)
    48	    /// The focused Mac text field and front app right now, for new sessions.
    49	    let lastFocus = Mutex<FocusedField?>(nil)
    50	    let lastFrontApp = Mutex<(String, String)?>(nil)
    51	    let hostName = Host.current().localizedName ?? "Mac"
    52	
    53	    let queue = DispatchQueue(label: "ferry.host.core")
    54	    private var controls: [ObjectIdentifier: ControlSession] = [:]
    55	    private var activeID: ObjectIdentifier?
    56	    private var pairing: PairingWindow?
    57	    private var pairSessions: [UUID: PairSession] = [:]
    58	    private var backoff: PairingBackoff
    59	    private var typingEpoch: UInt32 = 1
    60	    /// Single-use secondary-channel tokens (PRD section 9, channel binding).
    61	    private struct ChannelToken {
    62	        weak var session: ControlSession?
    63	        var role: ChannelRole
    64	        var phoneKey: Data
    65	        var controlHash: Data
    66	        var expires: TimeInterval
    67	    }
    68	    private var channelTokens: [Data: ChannelToken] = [:]
    69	    private let ui: @Sendable (HostUIEvent) -> Void
    70	
    71	    init(identity: HostIdentity, supportDirectory: URL, ui: @escaping @Sendable (HostUIEvent) -> Void) {
    72	        self.identity = identity
    73	        self.trust = TrustStore(directory: supportDirectory)
    74	        self.history = History(directory: supportDirectory)
    75	        self.ui = ui
    76	        self.commands = CommandRouter()
    77	        if let d = UserDefaults.standard.data(forKey: "pairingBackoff"), let b = try? JSONDecoder().decode(PairingBackoff.self, from: d) {
    78	            backoff = b
    79	        } else {
    80	            backoff = PairingBackoff()
    81	        }
    82	        commands.core = self
    83	        localInput = LocalInputMonitor(injector: injector) { [weak self] in self?.localInputStarted() }
    84	        sessionState = SessionStateMonitor(
    85	            onLockChange: { [weak self] locked in self?.lockChanged(locked) },
    86	            onSleep: { [weak self] in self?.goingToSleep() }
    87	        )
    88	        server = HostServer(identity: identity, onConnection: { [weak self] link in self?.accept(link) },
    89	                            onAdvertising: { [weak self] a in self?.ui(.advertising(a)) })
    90	    }
    91	
    92	    func start() {
    93	        server.start()
    94	        localInput.start()
    95	        sessionState.start()
    96	        ui(.locked(isLocked))
    97	    }
    98	
    99	    var isLocked: Bool { sessionState.locked.withLock { $0 } }
   100	    var isPaused: Bool { paused.withLock { $0 } }
   101	
   102	    // MARK: Connections
   103	
   104	    private func accept(_ link: TCPLink) {
   105	        let channel: SecureChannel
   106	        do {
   107	            channel = try SecureChannel(link: link, side: .responder(allowed: [.pair, .control, .video, .bulk]),
   108	                                        localStatic: identity.keyPair, label: "ferry.host.channel")
   109	        } catch {
   110	            link.close()
   111	            return
   112	        }
   113	        let address = link.remoteDescription
   114	        channel.start(.init(
   115	            authorize: { [weak self] role, key in self?.authorize(role: role, key: key) ?? false },
   116	            ready: { [weak self] info in
   117	                guard let self else { return }
   118	                self.queue.async {
   119	                    switch channel.role {
   120	                    case .pair?: self.startPairSession(channel: channel, info: info)
   121	                    case .control?: self.startControlSession(channel: channel, info: info, address: address)
   122	                    case .video?, .bulk?: self.startSecondary(channel: channel, info: info)
   123	                    default: channel.close()
   124	                    }
   125	                }
   126	            }
   127	        ))
   128	    }
   129	
   130	    /// Decides inside the handshake whether a proven key may continue; it changes nothing.
   131	    private func authorize(role: ChannelRole, key: Data) -> Bool {
   132	        if trust.isBlocked(key) { return false }
   133	        switch role {
   134	        case .pair:
   135	            return queue.sync { pairing?.isOpen == true && !(pairing?.isExpired(at: now) ?? true) && !backoff.isBlocked(at: wallNow) }
   136	        case .control, .video, .bulk:
   137	            return trust.isTrusted(key)
   138	        }
   139	    }
   140	
   141	    private var now: TimeInterval { ProcessInfo.processInfo.systemUptime }
   142	    /// The pairing backoff is saved across restarts and reboots, so it runs on the wall clock.
   143	    private var wallNow: TimeInterval { Date().timeIntervalSince1970 }
   144	    /// Recently consumed pairing tokens: a match is always reported as reuse, even after the window closed.
   145	    private var consumedTokens: [(token: Data, until: TimeInterval)] = []
   146	    /// Channels that finished the handshake but have not sent their first transport message yet.
   147	    private var preHello = 0
   148	    static let maxPreHello = 8
   149	
   150	    // MARK: Control sessions
   151	
   152	    /// A channel must send its first transport message within 3 s, and at most a few may wait at once, so a
   153	    /// replayed first handshake message cannot pile up sessions (Codex M1 review).
   154	    func admitPreHello(_ channel: SecureChannel, until hello: @escaping @Sendable () -> Bool) -> Bool {
   155	        guard preHello < HostCore.maxPreHello else { channel.close(); return false }
   156	        preHello += 1
   157	        queue.asyncAfter(deadline: .now() + 3) { [weak self, weak channel] in
   158	            guard let self else { return }
   159	            self.preHello -= 1
   160	            if !hello() { channel?.close() }
   161	        }
   162	        return true
   163	    }
   164	
   165	    private func startControlSession(channel: SecureChannel, info: ChannelInfo, address: String) {
   166	        guard let phone = trust.phone(forKey: info.remoteStaticKey) else { channel.close(); return }
   167	        let session = ControlSession(core: self, channel: channel, phone: phone, address: address)
   168	        guard admitPreHello(channel, until: { [weak session] in session?.hasHello ?? true }) else { return }
   169	        controls[ObjectIdentifier(session)] = session
   170	        session.start()
   171	    }
   172	
   173	    /// Called on `queue` once the session's hello has arrived.
   174	    func register(_ session: ControlSession, oneShot: Bool = false) -> (active: Bool, controlledBy: String?) {
   175	        if oneShot {
   176	            // Siri or the Action button: in control only if nobody else is (PRD INT-1).
   177	            let free = activeID == nil || controls[activeID!] == nil || controls[activeID!]?.phone.id == session.phone.id
   178	            publishSessions()
   179	            return (free, free ? nil : controls[activeID!]?.phone.name)
   180	        }
   181	        // The same phone reconnecting replaces its old session.
   182	        for (id, other) in controls where other !== session && other.phone.id == session.phone.id && !other.oneShot {
   183	            other.end(.goodbye(Goodbye(.takenOver, "Replaced by a new connection from the same phone.")))
   184	            controls[id] = nil
   185	            if activeID == id { activeID = nil }
   186	        }
   187	        if activeID == nil || controls[activeID!] == nil {
   188	            activeID = ObjectIdentifier(session)
   189	        }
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
   233	    private func publishSessions() {
   234	        let list = controls.map { id, s in
   235	            SessionSummary(id: s.phone.id, phoneName: s.phone.name, model: s.phone.model, active: id == activeID, address: s.address)
   236	        }
   237	        ui(.sessions(list.sorted { $0.active && !$1.active }))
   238	    }
   239	
   240	    func reportActivity(_ session: ControlSession, screen: Bool) {
   241	        ui(.activity(phoneName: session.phone.name, screen: screen))
   242	    }
   243	
   244	    /// Sends an event to every connected phone.
   245	    func broadcast(_ e: HostEvent) {
   246	        queue.async { [self] in controls.values.forEach { $0.send(event: e) } }
   247	    }
   248	
   249	    func frontAppChanged(bundleID: String, name: String) {
   250	        lastFrontApp.withLock { $0 = (bundleID, name) }
   251	        broadcast(.frontApp(bundleID: bundleID, name: name))
   252	        bumpEpoch()
   253	    }
   254	
   255	    func focusChanged(_ field: FocusedField?) {
   256	        lastFocus.withLock { $0 = field }
   257	        broadcast(.focus(field))
   258	        bumpEpoch()
   259	    }
   260	
   261	    // MARK: Secondary channels
   262	
   263	    /// A 32-byte token for one secondary channel, bound to this phone key, the control handshake and the role,
   264	    /// valid 10 s and consumed on use.
   265	    func issueToken(for session: ControlSession, role: ChannelRole, controlHash: Data) -> Data {
   266	        let token = PairingWindow.randomToken() + PairingWindow.randomToken()
   267	        queue.sync {
   268	            channelTokens = channelTokens.filter { $0.value.expires > now && $0.value.session != nil }
   269	            channelTokens[token] = ChannelToken(session: session, role: role, phoneKey: session.phone.publicKey,
   270	                                                controlHash: controlHash, expires: now + 10)
   271	        }
   272	        return token
   273	    }
   274	
   275	    /// Invalidates every token a session holds: control closed, locked, revoked or handed over.
   276	    func dropTokens(for session: ControlSession) {
   277	        queue.async { [self] in channelTokens = channelTokens.filter { $0.value.session !== session && $0.value.session != nil } }
   278	    }
   279	
   280	    private func startSecondary(channel: SecureChannel, info: ChannelInfo) {
   281	        let role = channel.role
   282	        let got = Mutex(false)
   283	        guard admitPreHello(channel, until: { got.withLock { $0 } }) else { return }
   284	        channel.attach(frames: { [weak self] frame in
   285	            guard let self else { return }
   286	            self.queue.async {
   287	                // Nothing happens until the first transport message proves the token (PRD section 9).
   288	                let first = got.withLock { done in defer { done = true }; return !done }
   289	                guard first else { return }
   290	                guard frame.type == .hello, let hello = try? WireJSON.decode(Hello.self, from: frame.payload),
   291	                      hello.role == role, let token = hello.channelToken,
   292	                      let entry = self.channelTokens.removeValue(forKey: token),
   293	                      entry.role == role, entry.expires > self.now, entry.phoneKey == info.remoteStaticKey,
   294	                      let session = entry.session, hello.sessionID == session.sessionToken else {
   295	                    channel.send(Frame(.goodbye, (try? WireJSON.encode(Goodbye(.tokenInvalid))) ?? Data()), thenClose: true)
   296	                    return
   297	                }
   298	                if role == .bulk { session.attachBulk(channel) } else { session.attachVideo(channel) }
   299	            }
   300	        }, closed: { _ in })
   301	    }
   302	
   303	    // MARK: Typing epochs (PRD KEY-1)
   304	
   305	    var currentEpoch: UInt32 { queue.sync { typingEpoch } }
   306	
   307	    /// Ends the typing epoch: the Mac's caret may have moved.
   308	    func bumpEpoch() {
   309	        queue.async { [self] in
   310	            typingEpoch &+= 1
   311	            let e = typingEpoch
   312	            for s in controls.values { s.send(event: .typingEpoch(e)) }
   313	        }
   314	    }
   315	
   316	    // MARK: Pause, lock, local input, sleep
   317	
   318	    func setPaused(_ value: Bool) {
   319	        paused.withLock { $0 = value }
   320	        if value { injector.queue.async { [injector] in injector.releaseEverything() } }
   321	        queue.async { [self] in controls.values.forEach { $0.send(event: .paused(value)) } }
   322	        ui(.paused(value))
   323	    }
   324	
   325	    private func localInputStarted() {
   326	        injector.queue.async { [injector] in injector.releaseEverything() }
   327	        bumpEpoch()
   328	        queue.async { [self] in controls.values.forEach { $0.send(event: .localInput) } }
   329	    }
   330	
   331	    private func lockChanged(_ locked: Bool) {
   332	        ui(.locked(locked))
   333	        queue.async { [self] in
   334	            if locked {
   335	                injector.queue.async { [injector] in injector.releaseEverything() }
   336	                controls.values.forEach { $0.locked() }
   337	            } else {
   338	                // A fresh handshake after unlock (PRD CONN-7): the phones reconnect by themselves.
   339	                controls.values.forEach { $0.end(.goodbye(Goodbye(.locked, "The Mac was unlocked. Reconnecting."))) }
   340	                controls.removeAll()
   341	                activeID = nil
   342	                publishSessions()
   343	            }
   344	        }
   345	    }
   346	
   347	    private func goingToSleep() {
   348	        queue.sync { controls.values.forEach { $0.send(event: .goingToSleep) } }
   349	    }
   350	
   351	    func revoke(phoneID: String) {
   352	        queue.async { [self] in
   353	            for (id, s) in controls where s.phone.id == phoneID {
   354	                s.end(.goodbye(Goodbye(.revoked, "This phone was removed on the Mac.")))
   355	                controls[id] = nil
   356	                if activeID == id { activeID = nil }
   357	            }
   358	            publishSessions()
   359	        }
   360	    }
   361	
   362	    /// Stop from the pill or menu: ends the session but keeps the phone paired. The phone does not reconnect
   363	    /// by itself after this.
   364	    func revokeSession(phoneID: String) {
   365	        queue.async { [self] in
   366	            for (id, s) in controls where s.phone.id == phoneID {
   367	                s.end(.goodbye(Goodbye(.userStopped, "Stopped at the Mac.")))
   368	                controls[id] = nil
   369	                if activeID == id { activeID = nil }
   370	            }
   371	            publishSessions()
   372	        }
   373	    }
   374	
   375	    func permissionsChanged(phoneID: String) {
   376	        guard let phone = trust.all.first(where: { $0.id == phoneID }) else { return }
   377	        queue.async { [self] in
   378	            for s in controls.values where s.phone.id == phoneID { s.updatePermissions(phone.permissions) }
   379	        }
   380	    }
   381	
   382	    // MARK: Pairing (PRD PAIR-2, PAIR-3)
   383	
   384	    func openPairing() {
   385	        queue.async { [self] in
   386	            let window: PairingWindow
   387	            if pairing?.isOpen == true, let p = pairing, !p.isExpired(at: now) { window = p } else { window = PairingWindow(now: now) }
   388	            pairing = window
   389	            let invite = PairingInvite(hostPublicKey: identity.keyPair.publicKey, token: window.token,
   390	                                       port: server.port == 0 ? HostServer.defaultPort : server.port,
   391	                                       addresses: HostServer.localAddresses(), hostName: hostName)
   392	            guard let url = try? invite.url() else { return }
   393	            ui(.pairingOpened(invite: url, expiresAt: Date().addingTimeInterval(window.lifetime - (now - window.openedAt))))
   394	            queue.asyncAfter(deadline: .now() + window.lifetime + 0.5) { [weak self] in
   395	                guard let self, let p = self.pairing, p.token == window.token else { return }
   396	                self.closePairing()
   397	            }
   398	        }
   399	    }
   400	
   401	    func closePairing() {
   402	        queue.async { [self] in
   403	            pairing?.close()
   404	            pairing = nil
   405	            ui(.pairingClosed)
   406	        }
   407	    }
   408	
   409	    private func startPairSession(channel: SecureChannel, info: ChannelInfo) {
   410	        let s = PairSession(core: self, channel: channel, info: info)
   411	        guard admitPreHello(channel, until: { [weak s] in s?.hasHello ?? true }) else { return }
   412	        pairSessions[s.id] = s
   413	        s.start()
   414	    }
   415	
   416	    /// The token from a pair session's first transport message.
   417	    func checkToken(_ token: Data, from session: PairSession) -> PairingWindow.Check {
   418	        consumedTokens.removeAll { $0.until < now }
   419	        let tombstoned = consumedTokens.contains { PairingWindow.constantTimeEqual($0.token, token) }
   420	        var result: PairingWindow.Check
   421	        if tombstoned {
   422	            result = .reused
   423	        } else if var window = pairing {
   424	            result = window.check(token, at: now)
   425	            pairing = window
   426	            if result == .accepted { consumedTokens.append((token, now + 600)) }
   427	        } else {
   428	            result = .closed
   429	        }
   430	        switch result {
   431	        case .accepted:
   432	            backoff.succeeded()
   433	            _ = pairing
   434	        case .reused:
   435	            // Someone else holds this QR: cancel whatever is waiting for Allow.
   436	            for (id, other) in pairSessions where other !== session && other.awaitingAllow {
   437	                other.finish(.tokenReused)
   438	                pairSessions[id] = nil
   439	            }
   440	            ui(.allowCancelled("Someone else used this pairing code. Start pairing again."))
   441	            pairing?.close()
   442	            pairing = nil
   443	            ui(.pairingClosed)
   444	        case .wrong, .expired, .closed:
   445	            backoff.failed(at: wallNow)
   446	        }
   447	        if let d = try? JSONEncoder().encode(backoff) { UserDefaults.standard.set(d, forKey: "pairingBackoff") }
   448	        return result
   449	    }
   450	
   451	    func requestAllow(_ session: PairSession) {
   452	        ui(.allowRequest(AllowRequest(id: session.id, phoneName: session.phoneName, model: session.phoneModel,
   453	                                      matchCode: session.matchCode, publicKey: session.info.remoteStaticKey)))
   454	    }
   455	
   456	    /// The owner's decision on the Allow sheet.
   457	    func decide(_ id: UUID, allow: Bool, permissions: Permissions) {
   458	        queue.async { [self] in
   459	            guard let s = pairSessions.removeValue(forKey: id) else { return }
   460	            if allow {
   461	                let phone = PairedPhone(publicKey: s.info.remoteStaticKey, name: s.phoneName, model: s.phoneModel,
   462	                                        permissions: permissions.union(permissions.contains(.input) ? [] : []),
   463	                                        pairedAt: Date(), lastSeen: nil, blocked: false)
   464	                trust.add(phone)
   465	                s.finish(.allowed(hostID: identity.hostID, hostName: hostName, permissions: permissions))
   466	                pairing?.close()
   467	                pairing = nil
   468	                ui(.pairingClosed)
   469	                ui(.paired(phone))
   470	            } else {
   471	                s.finish(.declined)
   472	            }
   473	        }
   474	    }
   475	
   476	    func pairSessionEnded(_ s: PairSession) {
   477	        queue.async { [self] in
   478	            if pairSessions.removeValue(forKey: s.id) != nil, s.awaitingAllow {
   479	                ui(.allowCancelled("\(s.phoneName) stopped pairing."))
   480	            }
   481	        }
   482	    }
   483	}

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
    11	    private let running = Mutex<[UInt32: Process]>([:])
    12	
    13	    typealias Done = @Sendable (Result<ReplyValue, CommandFailure>) -> Void
    14	
    15	    func run(_ env: CommandEnvelope, for session: ControlSession, done: @escaping Done) {
    16	        guard let core else { return }
    17	        let injector = core.injector
    18	        switch env.command {
    19	        // Media and sound
    20	        case .media(let a):
    21	            injector.queue.async {
    22	                injector.systemKey(a == .playPause ? .play : a == .next ? .next : .previous)
    23	                done(.success(.done))
    24	            }
    25	        case .getVolume:
    26	            done(.success(.volume(Audio.currentVolume())))
    27	        case .setVolume(let v):
    28	            done(Audio.setVolume(v) ? .success(.volume(Audio.currentVolume())) : .failure(noVolume()))
    29	        case .stepVolume(let up):
    30	            let cur = Audio.currentVolume()
    31	            guard let level = cur.level else { done(.failure(noVolume())); return }
    32	            _ = Audio.setVolume(level + (up ? 0.0625 : -0.0625))
    33	            done(.success(.volume(Audio.currentVolume())))
    34	        case .setMuted(let m):
    35	            done(Audio.setMuted(m) ? .success(.volume(Audio.currentVolume())) : .failure(noVolume()))
    36	        case .listOutputDevices:
    37	            done(.success(.outputDevices(Audio.outputDevices())))
    38	        case .setOutputDevice(let id):
    39	            done(Audio.setDefaultOutput(id) ? .success(.volume(Audio.currentVolume())) : .failure(CommandFailure(.failed, "Could not switch to that output.")))
    40	        case .stepBrightness(let up):
    41	            guard SystemInfo.hasBuiltInDisplay else {
    42	                done(.failure(CommandFailure(.unsupported, "Brightness works on the built-in display only. This Mac's screen is not open.")))
    43	                return
    44	            }
    45	            injector.queue.async { injector.systemKey(up ? .brightnessUp : .brightnessDown); done(.success(.done)) }
    46	        case .nowPlaying:
    47	            DispatchQueue.main.async { done(.success(.nowPlaying(NowPlayingReader.read()))) }
    48	
    49	        // Apps
    50	        case .listRunningApps:
    51	            DispatchQueue.main.async { done(.success(.runningApps(Apps.running()))) }
    52	        case .listInstalledApps:
    53	            work.async { done(.success(.installedApps(Apps.installed()))) }
    54	        case .activateApp(let id):
    55	            DispatchQueue.main.async { done(Apps.activate(id) ? .success(.done) : .failure(CommandFailure(.notFound, "That app is not open."))) }
    56	        case .hideApp(let id):
    57	            DispatchQueue.main.async { done(Apps.hide(id) ? .success(.done) : .failure(CommandFailure(.notFound, "That app is not open."))) }
    58	        case .quitApp(let id):
    59	            DispatchQueue.main.async { done(Apps.quit(id, force: false) ? .success(.done) : .failure(CommandFailure(.notFound, "That app is not open."))) }
    60	        case .forceQuitApp(let id):
    61	            DispatchQueue.main.async { done(Apps.quit(id, force: true) ? .success(.done) : .failure(CommandFailure(.notFound, "That app is not open."))) }
    62	        case .launchApp(let id):
    63	            Apps.launch(id) { ok in done(ok ? .success(.done) : .failure(CommandFailure(.notFound, "That app is not installed."))) }
    64	        case .appIcon(let id, let size):
    65	            DispatchQueue.main.async {
    66	                if let png = Apps.icon(id, size: min(max(size, 16), 256)) { done(.success(.icon(png))) }
    67	                else { done(.failure(CommandFailure(.notFound, "No icon."))) }
    68	            }
    69	        case .openURL(let s):
    70	            guard let url = URL(string: s), let scheme = url.scheme?.lowercased(), ["http", "https"].contains(scheme) else {
    71	                done(.failure(CommandFailure(.notPermitted, "Only web links open from the phone.")))
    72	                return
    73	            }
    74	            DispatchQueue.main.async { NSWorkspace.shared.open(url); done(.success(.done)) }
    75	
    76	        // System
    77	        case .power(let a):
    78	            power(a, done: done)
    79	        case .keepAwake(let on):
    80	            keepAwake.set(on, reason: "phone:\(session.phone.id)")
    81	            done(.success(.systemStatus(status())))
    82	        case .systemStatus:
    83	            done(.success(.systemStatus(status())))
    84	
    85	        // Shortcuts
    86	        case .listShortcuts:
    87	            work.async { [self] in done(listShortcuts()) }
    88	        case .runShortcut(let id, let input):
    89	            work.async { [self] in done(runShortcut(id, input: input, requestID: env.id)) }
    90	        case .cancel(let requestID):
    91	            running.withLock { $0[requestID]?.terminate() }
    92	            done(.success(.done))
    93	
    94	        // Clipboard
    95	        case .pasteToMac(let item):
    96	            DispatchQueue.main.async { Clipboard.write(item); done(.success(.done)) }
    97	        case .copyFromMac:
    98	            DispatchQueue.main.async { done(.success(.clipboard(Clipboard.read()))) }
    99	
   100	        case .keyboardClosed:
   101	            done(.success(.done))
   102	        case .openBulk:
   103	            done(.failure(CommandFailure(.failed, "Handled by the session.")))
   104	        case .startScreen, .updateScreen, .stopScreen, .requestKeyframe:
   105	            done(.failure(CommandFailure(.unsupported, "Screen arrives in a later build.")))
   106	        case .takeOver:
   107	            done(.success(.done))
   108	        }
   109	    }
   110	
   111	    private func noVolume() -> CommandFailure {
   112	        CommandFailure(.unsupported, "\(Audio.currentVolume().deviceName) has no volume control on the Mac. Use the device's own controls.")
   113	    }
   114	
   115	    func status() -> SystemStatus {
   116	        let b = SystemInfo.battery()
   117	        return SystemStatus(batteryPercent: b?.percent, charging: b?.charging, onPower: SystemInfo.onPower,
   118	                            keepingAwake: keepAwake.isOn, osVersion: SystemInfo.osVersion, model: SystemInfo.model)
   119	    }
   120	
   121	    // MARK: Power (PRD SYS-1 to SYS-3)
   122	
   123	    private func power(_ a: PowerAction, done: @escaping Done) {
   124	        guard let core else { return }
   125	        switch a {
   126	        case .lock:
   127	            core.injector.queue.async { core.injector.lockScreen() }
   128	            // Report success only once the session reads as locked.
   129	            work.asyncAfter(deadline: .now() + 1.5) {
   130	                done(SessionStateMonitor.readLocked() ? .success(.done) : .failure(CommandFailure(.failed, "The Mac did not lock. Its lock shortcut may be changed or turned off.")))
   131	            }
   132	        case .displayOff:
   133	            work.async { done(CommandRouter.exec("/usr/bin/pmset", ["displaysleepnow"]) == 0 ? .success(.done) : .failure(CommandFailure(.failed, "Could not turn the display off."))) }
   134	        case .sleep:
   135	            work.asyncAfter(deadline: .now() + 0.3) {
   136	                let port = IOPMFindPowerManagement(mach_port_t(MACH_PORT_NULL))
   137	                let r = IOPMSleepSystem(port)
   138	                IOServiceClose(port)
   139	                done(r == kIOReturnSuccess ? .success(.done) : .failure(CommandFailure(.failed, "The Mac refused to sleep.")))
   140	            }
   141	        case .restart, .shutDown:
   142	            let verb = a == .restart ? "restart" : "shut down"
   143	            DispatchQueue.main.async {
   144	                let script = NSAppleScript(source: "tell application \"System Events\" to \(verb)")
   145	                var error: NSDictionary?
   146	                script?.executeAndReturnError(&error)
   147	                if let error {
   148	                    done(.failure(CommandFailure(.permissionMissing, "The Mac did not \(verb): \(error[NSAppleScript.errorMessage] ?? "Automation is not allowed"). An open document may also be waiting at the Mac.")))
   149	                } else {
   150	                    done(.success(.done))
   151	                }
   152	            }
   153	        }
   154	    }
   155	
   156	    // MARK: Shortcuts (PRD SC-1)
   157	
   158	    private func listShortcuts() -> Result<ReplyValue, CommandFailure> {
   159	        let (code, out) = CommandRouter.run("/usr/bin/shortcuts", ["list", "--show-identifiers"], timeout: 20)
   160	        guard code == 0 else { return .failure(CommandFailure(.failed, "Could not read the Shortcuts library.")) }
   161	        let list = out.split(separator: "\n").compactMap { line -> ShortcutInfo? in
   162	            let s = String(line)
   163	            guard s.hasSuffix(")"), let open = s.range(of: " (", options: .backwards) else { return nil }
   164	            let id = String(s[open.upperBound..<s.index(before: s.endIndex)])
   165	            return ShortcutInfo(id: id, name: String(s[..<open.lowerBound]))
   166	        }
   167	        return .success(.shortcuts(list))
   168	    }
   169	
   170	    private func runShortcut(_ id: String, input: String?, requestID: UInt32) -> Result<ReplyValue, CommandFailure> {
   171	        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("ferry-shortcut-\(UUID().uuidString)")
   172	        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
   173	        defer { try? FileManager.default.removeItem(at: dir) }
   174	        var args = ["run", id, "--output-path", dir.appendingPathComponent("out.txt").path, "--output-type", "public.plain-text"]
   175	        if let input {
   176	            let inURL = dir.appendingPathComponent("in.txt")
   177	            try? Data(String(input.prefix(100_000)).utf8).write(to: inURL)
   178	            args += ["--input-path", inURL.path]
   179	        }
   180	        let (code, _) = CommandRouter.run("/usr/bin/shortcuts", args, timeout: 60, register: { [weak self] p in
   181	            self?.running.withLock { $0[requestID] = p }
   182	        })
   183	        running.withLock { $0[requestID] = nil }
   184	        if code == -2 { return .failure(CommandFailure(.timedOut, "The shortcut took longer than 60 seconds. It may be waiting for an answer on the Mac.")) }
   185	        if code == 15 || code == -15 { return .failure(CommandFailure(.cancelled, "Stopped.")) }
   186	        guard code == 0 else { return .failure(CommandFailure(.failed, "The shortcut stopped with an error.")) }
   187	        let out = (try? String(contentsOf: dir.appendingPathComponent("out.txt"), encoding: .utf8)) ?? ""
   188	        return .success(.shortcutOutput(String(out.prefix(20_000))))
   189	    }
   190	
   191	    // MARK: Processes
   192	
   193	    @discardableResult
   194	    static func exec(_ path: String, _ args: [String]) -> Int32 { run(path, args, timeout: 10).0 }
   195	
   196	    /// Runs a tool with an argument array (never a shell string). Returns (-2, "") on timeout.
   197	    static func run(_ path: String, _ args: [String], timeout: TimeInterval,
   198	                    register: ((Process) -> Void)? = nil) -> (Int32, String) {
   199	        let p = Process()
   200	        p.executableURL = URL(fileURLWithPath: path)
   201	        p.arguments = args
   202	        let pipe = Pipe()
   203	        p.standardOutput = pipe
   204	        p.standardError = Pipe()
   205	        do { try p.run() } catch { return (-1, "") }
   206	        register?(p)
   207	        let deadline = Date().addingTimeInterval(timeout)
   208	        var data = Data()
   209	        let reader = DispatchQueue(label: "ferry.proc.read")
   210	        let group = DispatchGroup()
   211	        group.enter()
   212	        let box = DataBox()
   213	        reader.async {
   214	            box.data = pipe.fileHandleForReading.readDataToEndOfFile()
   215	            group.leave()
   216	        }
   217	        while p.isRunning, Date() < deadline { usleep(20_000) }
   218	        if p.isRunning {
   219	            p.terminate()
   220	            _ = group.wait(timeout: .now() + 1)
   221	            return (-2, "")
   222	        }
   223	        _ = group.wait(timeout: .now() + 2)
   224	        data = box.data
   225	        return (p.terminationStatus, String(decoding: data, as: UTF8.self))
   226	    }
   227	}
   228	
   229	private final class DataBox: @unchecked Sendable { var data = Data() }
     1	import Foundation
     2	
     3	/// One encoded screen frame on the video channel (PRD SCR-1, section 9 "Screen").
     4	///
     5	/// Layout: u32 number · u8 flags · u8 codec · u64 captureTime (host monotonic ns, the frame's display time) ·
     6	/// u32 display · f32 region x, y, w, h (what part of the display this frame shows, 0...1) · u16 width · u16 height ·
     7	/// f32 cursor x, y (0...1 within the display, negative when off this display) ·
     8	/// [keyframes: u8 count, then per parameter set u16 length + bytes] · the rest: AVCC NAL units (4-byte lengths).
     9	public struct VideoFrame: Sendable, Equatable {
    10	    public enum Codec: UInt8, Sendable { case h264 = 1, hevc = 2 }
    11	
    12	    public var number: UInt32
    13	    public var isKeyframe: Bool
    14	    public var codec: Codec
    15	    public var captureTime: UInt64
    16	    public var display: UInt32
    17	    public var region: NormalizedRect
    18	    public var width: UInt16
    19	    public var height: UInt16
    20	    public var cursorX: Float
    21	    public var cursorY: Float
    22	    /// VPS, SPS, PPS (HEVC) or SPS, PPS (H.264); present on keyframes only.
    23	    public var parameterSets: [Data]
    24	    public var payload: Data
    25	
    26	    public init(number: UInt32, isKeyframe: Bool, codec: Codec, captureTime: UInt64, display: UInt32, region: NormalizedRect,
    27	                width: UInt16, height: UInt16, cursorX: Float, cursorY: Float, parameterSets: [Data], payload: Data) {
    28	        self.number = number; self.isKeyframe = isKeyframe; self.codec = codec; self.captureTime = captureTime
    29	        self.display = display; self.region = region; self.width = width; self.height = height
    30	        self.cursorX = cursorX; self.cursorY = cursorY; self.parameterSets = parameterSets; self.payload = payload
    31	    }
    32	
    33	    public func encoded() -> Data {
    34	        var w = ByteWriter(capacity: 64 + payload.count)
    35	        w.u32(number)
    36	        w.u8(isKeyframe ? 1 : 0)
    37	        w.u8(codec.rawValue)
    38	        w.u64(captureTime)
    39	        w.u32(display)
    40	        w.f32(Float(region.x)); w.f32(Float(region.y)); w.f32(Float(region.width)); w.f32(Float(region.height))
    41	        w.u16(width); w.u16(height)
    42	        w.f32(cursorX); w.f32(cursorY)
    43	        if isKeyframe {
    44	            w.u8(UInt8(min(parameterSets.count, 4)))
    45	            for ps in parameterSets.prefix(4) {
    46	                w.u16(UInt16(clamping: ps.count))
    47	                w.bytes(ps.prefix(Int(UInt16.max)))
    48	            }
    49	        }
    50	        w.bytes(payload)
    51	        return w.data
    52	    }
    53	
    54	    public init(decoding data: Data) throws {
    55	        var r = ByteReader(data)
    56	        number = try r.u32()
    57	        isKeyframe = try r.u8() & 1 == 1
    58	        guard let c = Codec(rawValue: try r.u8()) else { throw WireError.invalidValue("codec") }
    59	        codec = c
    60	        captureTime = try r.u64()
    61	        display = try r.u32()
    62	        let x = try r.f32(), y = try r.f32(), rw = try r.f32(), rh = try r.f32()
    63	        guard (0...1).contains(x), (0...1).contains(y), rw > 0, rh > 0, rw <= 1, rh <= 1 else { throw WireError.invalidValue("region") }
    64	        region = NormalizedRect(x: Double(x), y: Double(y), width: Double(rw), height: Double(rh))
    65	        width = try r.u16()
    66	        height = try r.u16()
    67	        cursorX = try r.f32()
    68	        cursorY = try r.f32()
    69	        var sets: [Data] = []
    70	        if isKeyframe {
    71	            let n = Int(try r.u8())
    72	            guard n <= 4 else { throw WireError.invalidValue("parameter sets") }
    73	            for _ in 0..<n { sets.append(try r.bytes(Int(try r.u16()))) }
    74	        }
    75	        parameterSets = sets
    76	        payload = r.rest()
    77	    }
    78	}
    79	
    80	/// The phone tells the host it has shown a frame, so at most two are ever in flight.
    81	public struct VideoAck: Sendable, Equatable {
    82	    public var number: UInt32
    83	    /// Phone monotonic ns when the frame was handed to the display layer.
    84	    public var shownAt: UInt64
    85	
    86	    public init(number: UInt32, shownAt: UInt64) { self.number = number; self.shownAt = shownAt }
    87	
    88	    public func encoded() -> Data {
    89	        var w = ByteWriter(); w.u32(number); w.u64(shownAt); return w.data
    90	    }
    91	
    92	    public init(decoding data: Data) throws {
    93	        var r = ByteReader(data)
    94	        number = try r.u32(); shownAt = try r.u64()
    95	        guard r.isAtEnd else { throw WireError.invalidValue("ack") }
    96	    }
    97	}

exec
/bin/zsh -lc "nl -ba FerryHost/Files/FileReceiver.swift | sed -n '1,180p'; nl -ba Ferry/Connection/FileSender.swift | sed -n '1,210p'; nl -ba FerryKit/Sources/FerryKit/Wire/Bulk.swift | sed -n '1,120p'" in /Users/hatim/Desktop/ferry
 succeeded in 0ms:
     1	import CryptoKit
     2	import Foundation
     3	import FerryKit
     4	
     5	/// Writes files from the phone into ~/Downloads (PRD FILE-1): names sanitised, never overwriting, marked as
     6	/// downloaded from elsewhere, size-capped, and checked against the phone's SHA-256 before they appear.
     7	final class FileReceiver: @unchecked Sendable {
     8	    static let maxSize: UInt64 = 2 * 1024 * 1024 * 1024
     9	
    10	    private struct Incoming {
    11	        var name: String
    12	        var size: UInt64
    13	        var received: UInt64 = 0
    14	        var handle: FileHandle
    15	        var temp: URL
    16	        var hash = SHA256()
    17	    }
    18	
    19	    private let queue = DispatchQueue(label: "ferry.host.files")
    20	    private var files: [UInt32: Incoming] = [:]
    21	    private let phoneName: String
    22	    private let reply: @Sendable (BulkMessage) -> Void
    23	
    24	    init(phoneName: String, reply: @escaping @Sendable (BulkMessage) -> Void) {
    25	        self.phoneName = phoneName
    26	        self.reply = reply
    27	    }
    28	
    29	    private var downloads: URL { FileManager.default.urls(for: .downloadsDirectory, in: .userDomainMask)[0] }
    30	
    31	    func handle(_ m: BulkMessage) {
    32	        queue.async { [self] in
    33	            switch m {
    34	            case let .offer(id, size, name):
    35	                guard size <= FileReceiver.maxSize else { reply(.failed(id: id, message: "Files over 2 GB do not go across.")); return }
    36	                let values = try? downloads.resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey])
    37	                if let free = values?.volumeAvailableCapacityForImportantUsage, UInt64(free) < size + 100_000_000 {
    38	                    reply(.failed(id: id, message: "The Mac does not have room for this file."))
    39	                    return
    40	                }
    41	                let temp = downloads.appendingPathComponent(".ferry-\(UUID().uuidString).partial")
    42	                guard FileManager.default.createFile(atPath: temp.path, contents: nil),
    43	                      let h = try? FileHandle(forWritingTo: temp) else {
    44	                    reply(.failed(id: id, message: "Could not write to Downloads."))
    45	                    return
    46	                }
    47	                files[id] = Incoming(name: BulkMessage.safeName(name), size: size, handle: h, temp: temp)
    48	            case let .chunk(id, offset, data):
    49	                guard var f = files[id], offset == f.received, f.received + UInt64(data.count) <= f.size else {
    50	                    fail(id, "The file arrived out of order.")
    51	                    return
    52	                }
    53	                f.handle.write(data)
    54	                f.hash.update(data: data)
    55	                let before = f.received
    56	                f.received += UInt64(data.count)
    57	                files[id] = f
    58	                if f.received / 1_048_576 != before / 1_048_576 { reply(.progress(id: id, received: f.received)) }
    59	            case let .done(id, sha):
    60	                guard let f = files.removeValue(forKey: id) else { return }
    61	                try? f.handle.close()
    62	                let digest = Data(f.hash.finalize())
    63	                guard f.received == f.size, digest == sha else {
    64	                    try? FileManager.default.removeItem(at: f.temp)
    65	                    reply(.failed(id: id, message: "The file was damaged on the way. Send it again."))
    66	                    return
    67	                }
    68	                let final = uniqueURL(for: f.name)
    69	                do {
    70	                    try FileManager.default.moveItem(at: f.temp, to: final)
    71	                    FileReceiver.quarantine(final, from: phoneName)
    72	                    reply(.saved(id: id, name: final.lastPathComponent))
    73	                    HostLog.write("file saved \(final.lastPathComponent) (\(f.size) bytes)")
    74	                } catch {
    75	                    try? FileManager.default.removeItem(at: f.temp)
    76	                    reply(.failed(id: id, message: "Could not save the file."))
    77	                }
    78	            case let .cancel(id):
    79	                fail(id, nil)
    80	            case .saved, .failed, .progress:
    81	                break
    82	            }
    83	        }
    84	    }
    85	
    86	    func abandon() {
    87	        queue.async { [self] in
    88	            for (id, _) in files { fail(id, nil) }
    89	        }
    90	    }
    91	
    92	    private func fail(_ id: UInt32, _ message: String?) {
    93	        if let f = files.removeValue(forKey: id) {
    94	            try? f.handle.close()
    95	            try? FileManager.default.removeItem(at: f.temp)
    96	        }
    97	        if let message { reply(.failed(id: id, message: message)) }
    98	    }
    99	
   100	    /// "photo.jpg", then "photo 2.jpg", and so on; never replaces an existing file.
   101	    private func uniqueURL(for name: String) -> URL {
   102	        let base = (name as NSString).deletingPathExtension, ext = (name as NSString).pathExtension
   103	        var candidate = downloads.appendingPathComponent(name)
   104	        var n = 2
   105	        while FileManager.default.fileExists(atPath: candidate.path) {
   106	            candidate = downloads.appendingPathComponent(ext.isEmpty ? "\(base) \(n)" : "\(base) \(n).\(ext)")
   107	            n += 1
   108	        }
   109	        return candidate
   110	    }
   111	
   112	    /// Marks the file as downloaded from another device, as Safari and AirDrop do.
   113	    static func quarantine(_ url: URL, from phone: String) {
   114	        let value = String(format: "0081;%08x;Ferry;", Int(Date().timeIntervalSince1970))
   115	        _ = value.withCString { setxattr(url.path, "com.apple.quarantine", $0, strlen($0), 0, 0) }
   116	        if let plist = try? PropertyListSerialization.data(fromPropertyList: ["Ferry", phone], format: .binary, options: 0) {
   117	            _ = plist.withUnsafeBytes { setxattr(url.path, "com.apple.metadata:kMDItemWhereFroms", $0.baseAddress, plist.count, 0, 0) }
   118	        }
   119	    }
   120	}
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
    30	
    31	    func add(name: String, source: Source, size: UInt64) {
    32	        let id = nextID
    33	        nextID += 1
    34	        items.append(Item(id: id, name: name, size: size))
    35	        queue.append((id, name, source))
    36	        if !busy { Task { await run() } }
    37	    }
    38	
    39	    private func run() async {
    40	        busy = true
    41	        defer { busy = false }
    42	        guard let c = AppModel.shared.connection, let welcome = c.welcome, let endpoint = c.endpoint else {
    43	            failAll("Not connected to the Mac.")
    44	            return
    45	        }
    46	        do {
    47	            guard case .channelToken(let token) = try await c.run(.openBulk) else { return }
    48	            let link = TCPLink(endpoint: endpoint, serviceClass: .background)
    49	            let ch = try SecureChannel(link: link, side: .initiator(role: .bulk, remoteStatic: c.mac.publicKey),
    50	                                       localStatic: AppModel.shared.identity, label: "ferry.phone.bulk")
    51	            channel = ch
    52	            ch.start(.init(ready: { _ in
    53	                ch.send(.hello, json: Hello(role: .bulk, appVersion: DeviceInfo.appVersion, deviceName: DeviceInfo.name,
    54	                                            deviceModel: DeviceInfo.model, sessionID: welcome.sessionID, channelToken: token))
    55	            }))
    56	            ch.attach(frames: { frame in
    57	                guard frame.type == .bulk, let m = try? BulkMessage(decoding: frame.payload) else { return }
    58	                DispatchQueue.main.async { MainActor.assumeIsolated { AppModel.shared.files.received(m) } }
    59	            }, closed: { _ in
    60	                DispatchQueue.main.async { MainActor.assumeIsolated { AppModel.shared.files.channelClosed() } }
    61	            })
    62	            while !queue.isEmpty {
    63	                let (id, name, source) = queue.removeFirst()
    64	                await send(id: id, name: name, source: source, over: ch)
    65	            }
    66	            ch.close()
    67	            channel = nil
    68	        } catch let f as CommandFailure {
    69	            failAll(f.message)
    70	        } catch {
    71	            failAll("Could not send to the Mac.")
    72	        }
    73	    }
    74	
    75	    private func send(id: UInt32, name: String, source: Source, over ch: SecureChannel) async {
    76	        update(id) { $0.state = .sending }
    77	        var hash = SHA256()
    78	        var offset: UInt64 = 0
    79	        let size = items.first { $0.id == id }?.size ?? 0
    80	        ch.send(Frame(.bulk, BulkMessage.offer(id: id, size: size, name: name).encoded()))
    81	        let reader: (Int) -> Data?
    82	        switch source {
    83	        case .data(let d):
    84	            var pos = 0
    85	            reader = { n in
    86	                guard pos < d.count else { return nil }
    87	                let end = min(pos + n, d.count)
    88	                defer { pos = end }
    89	                return d.subdata(in: pos..<end)
    90	            }
    91	        case .file(let url):
    92	            let scoped = url.startAccessingSecurityScopedResource()
    93	            defer { if scoped { url.stopAccessingSecurityScopedResource() } }
    94	            guard let h = try? FileHandle(forReadingFrom: url) else { update(id) { $0.state = .failed("Could not read the file.") }; return }
    95	            reader = { n in
    96	                let d = (try? h.read(upToCount: n)) ?? nil
    97	                return d?.isEmpty == false ? d : nil
    98	            }
    99	        }
   100	        while let chunk = reader(BulkMessage.chunkSize) {
   101	            if case .failed = items.first(where: { $0.id == id })?.state { return }
   102	            while offset - (confirmed[id] ?? 0) > 4 * 1_048_576 {
   103	                await withCheckedContinuation { waiter = $0 }
   104	                if channel == nil { return }
   105	            }
   106	            hash.update(data: chunk)
   107	            ch.send(Frame(.bulk, BulkMessage.chunk(id: id, offset: offset, data: chunk).encoded()))
   108	            offset += UInt64(chunk.count)
   109	            update(id) { $0.sent = offset }
   110	        }
   111	        ch.send(Frame(.bulk, BulkMessage.done(id: id, sha256: Data(hash.finalize())).encoded()))
   112	        let result = await withCheckedContinuation { finished[id] = $0 }
   113	        switch result {
   114	        case .saved(_, let n): update(id) { $0.state = .saved(n); $0.sent = $0.size }
   115	        case .failed(_, let msg): update(id) { $0.state = .failed(msg) }
   116	        default: break
   117	        }
   118	    }
   119	
   120	    func received(_ m: BulkMessage) {
   121	        switch m {
   122	        case let .progress(id, received):
   123	            confirmed[id] = received
   124	            waiter?.resume()
   125	            waiter = nil
   126	        case let .saved(id, _), let .failed(id, _):
   127	            if case .failed(_, let msg) = m { update(id) { $0.state = .failed(msg) } }
   128	            finished.removeValue(forKey: id)?.resume(returning: m)
   129	            waiter?.resume()
   130	            waiter = nil
   131	        default:
   132	            break
   133	        }
   134	    }
   135	
   136	    private func channelClosed() {
   137	        channel = nil
   138	        waiter?.resume()
   139	        waiter = nil
   140	        for (id, c) in finished { c.resume(returning: .failed(id: id, message: "The connection closed.")) }
   141	        finished = [:]
   142	    }
   143	
   144	    private func failAll(_ message: String) {
   145	        for i in items.indices where items[i].state == .waiting || items[i].state == .sending { items[i].state = .failed(message) }
   146	        queue = []
   147	    }
   148	
   149	    private func update(_ id: UInt32, _ change: (inout Item) -> Void) {
   150	        if let i = items.firstIndex(where: { $0.id == id }) { change(&items[i]) }
   151	    }
   152	
   153	    func clearDone() {
   154	        items.removeAll { if case .saved = $0.state { return true }; return false }
   155	    }
   156	}
     1	import Foundation
     2	
     3	/// Messages on the bulk channel: files from the phone to the Mac's Downloads (PRD FILE-1).
     4	public enum BulkMessage: Sendable, Equatable {
     5	    /// Phone to Mac: a file is coming.
     6	    case offer(id: UInt32, size: UInt64, name: String)
     7	    /// Phone to Mac: the next bytes of a file, in order.
     8	    case chunk(id: UInt32, offset: UInt64, data: Data)
     9	    /// Phone to Mac: the whole file has been sent; its SHA-256.
    10	    case done(id: UInt32, sha256: Data)
    11	    case cancel(id: UInt32)
    12	    /// Mac to phone: saved under this name in Downloads.
    13	    case saved(id: UInt32, name: String)
    14	    /// Mac to phone: not saved, and why.
    15	    case failed(id: UInt32, message: String)
    16	    /// Mac to phone: bytes written so far, so the phone keeps only a few megabytes in flight.
    17	    case progress(id: UInt32, received: UInt64)
    18	
    19	    /// Largest chunk the phone sends.
    20	    public static let chunkSize = 256 * 1024
    21	
    22	    private enum Kind: UInt8 { case offer = 1, chunk, done, cancel, saved = 10, failed, progress }
    23	
    24	    public func encoded() -> Data {
    25	        var w = ByteWriter()
    26	        switch self {
    27	        case let .offer(id, size, name): w.u8(Kind.offer.rawValue); w.u32(id); w.u64(size); w.string(name)
    28	        case let .chunk(id, offset, data): w.u8(Kind.chunk.rawValue); w.u32(id); w.u64(offset); w.bytes(data)
    29	        case let .done(id, sha): w.u8(Kind.done.rawValue); w.u32(id); w.bytes(sha.prefix(32))
    30	        case let .cancel(id): w.u8(Kind.cancel.rawValue); w.u32(id)
    31	        case let .saved(id, name): w.u8(Kind.saved.rawValue); w.u32(id); w.string(name)
    32	        case let .failed(id, message): w.u8(Kind.failed.rawValue); w.u32(id); w.string(message)
    33	        case let .progress(id, received): w.u8(Kind.progress.rawValue); w.u32(id); w.u64(received)
    34	        }
    35	        return w.data
    36	    }
    37	
    38	    public init(decoding data: Data) throws {
    39	        var r = ByteReader(data)
    40	        let raw = try r.u8()
    41	        guard let kind = Kind(rawValue: raw) else { throw WireError.unknownSubtype(raw) }
    42	        let id = try r.u32()
    43	        switch kind {
    44	        case .offer: self = .offer(id: id, size: try r.u64(), name: try r.string())
    45	        case .chunk:
    46	            let offset = try r.u64()
    47	            let rest = r.rest()
    48	            guard rest.count <= BulkMessage.chunkSize else { throw WireError.invalidValue("chunk too large") }
    49	            self = .chunk(id: id, offset: offset, data: rest)
    50	        case .done:
    51	            let sha = try r.bytes(32)
    52	            self = .done(id: id, sha256: sha)
    53	        case .cancel: self = .cancel(id: id)
    54	        case .saved: self = .saved(id: id, name: try r.string())
    55	        case .failed: self = .failed(id: id, message: try r.string())
    56	        case .progress: self = .progress(id: id, received: try r.u64())
    57	        }
    58	    }
    59	
    60	    /// A file name safe to create in Downloads: no paths, no leading dots, no control characters, at most 200 bytes.
    61	    public static func safeName(_ raw: String) -> String {
    62	        var name = (raw as NSString).lastPathComponent
    63	        name = String(name.unicodeScalars.filter { !CharacterSet.controlCharacters.contains($0) && $0 != "/" && $0 != ":" })
    64	        while name.hasPrefix(".") { name.removeFirst() }
    65	        name = name.trimmingCharacters(in: .whitespacesAndNewlines)
    66	        if name.isEmpty { name = "From Ferry" }
    67	        while name.utf8.count > 200 { name.removeLast() }
    68	        return name
    69	    }
    70	}

hook: PreToolUse
hook: PreToolUse
hook: PreToolUse
hook: PreToolUse
hook: PreToolUse Completed
hook: PreToolUse Completed
hook: PreToolUse Completed
hook: PreToolUse Completed
exec
/bin/zsh -lc "nl -ba FerryHost/Session/ControlSession.swift | sed -n '1,230p'" in /Users/hatim/Desktop/ferry
exec
/bin/zsh -lc 'nl -ba FerryHost/Files/FileReceiver.swift; nl -ba Ferry/Connection/FileSender.swift; nl -ba FerryKit/Sources/FerryKit/Wire/Bulk.swift' in /Users/hatim/Desktop/ferry
exec
/bin/zsh -lc "nl -ba FerryHost/Session/HostCore.swift | sed -n '250,380p'; nl -ba FerryHost/Session/HostCore.swift | sed -n '400,490p'" in /Users/hatim/Desktop/ferry
exec
/bin/zsh -lc "nl -ba FerryHost/Session/ControlSession.swift | sed -n '231,450p'" in /Users/hatim/Desktop/ferry
 succeeded in 0ms:
     1	import AppKit
     2	import FerryKit
     3	
     4	/// One phone's control channel: hello and welcome, hot input, commands, events, heartbeats (PRD 6.2, 6.3).
     5	final class ControlSession: @unchecked Sendable {
     6	    enum Ending: Sendable { case goodbye(Goodbye), silent }
     7	
     8	    let phone: PairedPhone
     9	    let address: String
    10	    private unowned let core: HostCore
    11	    private let channel: SecureChannel
    12	    private let queue = DispatchQueue(label: "ferry.host.session")
    13	    private var helloReceived = false
    14	    private(set) var oneShot = false
    15	    var hasHello: Bool { queue.sync { helloReceived } }
    16	    /// Request IDs this session already ran, with their replies (PRD CONN-9).
    17	    private var completed: [UInt32: Result<ReplyValue, CommandFailure>] = [:]
    18	    private var inFlightIDs: Set<UInt32> = []
    19	    /// Modifiers held with each pressed key and button, so a re-press after a stall keeps them.
    20	    private var heldMods: [String: ModifierKeys] = [:]
    21	    private var permissions: Permissions
    22	    private var active = false
    23	    private var isLockedState = false
    24	    private var held = HeldInput()
    25	    private var watch = HeartbeatWatch(now: ProcessInfo.processInfo.systemUptime)
    26	    private var timer: DispatchSourceTimer?
    27	    private var historyID: UUID?
    28	    private var ended = false
    29	    private var timings: [InputTiming] = []
    30	    private var lastActivityReport: TimeInterval = 0
    31	    private let sessionID = PairingWindow.randomToken()
    32	    var sessionToken: Data { sessionID }
    33	    private var screen: ScreenStreamer?
    34	    private var video: SecureChannel?
    35	    private var pendingScreen: ScreenRequest?
    36	    private var bulk: SecureChannel?
    37	
    38	    init(core: HostCore, channel: SecureChannel, phone: PairedPhone, address: String) {
    39	        self.core = core
    40	        self.channel = channel
    41	        self.phone = phone
    42	        self.address = address
    43	        self.permissions = phone.permissions
    44	    }
    45	
    46	    func start() {
    47	        channel.attach(
    48	            frames: { [weak self] frame in
    49	                guard let self else { return }
    50	                self.queue.async { self.handle(frame) }
    51	            },
    52	            closed: { [weak self] _ in
    53	                guard let self else { return }
    54	                self.queue.async { self.closed() }
    55	            }
    56	        )
    57	        let t = DispatchSource.makeTimerSource(queue: queue)
    58	        t.schedule(deadline: .now() + 0.1, repeating: 0.1, leeway: .milliseconds(10))
    59	        t.setEventHandler { [weak self] in self?.tick() }
    60	        timer = t
    61	        t.resume()
    62	    }
    63	
    64	    // MARK: Frames
    65	
    66	    private func handle(_ frame: Frame) {
    67	        guard !ended else { return }
    68	        if !helloReceived {
    69	            guard frame.type == .hello, let hello = try? WireJSON.decode(Hello.self, from: frame.payload), hello.role == .control else {
    70	                end(.goodbye(Goodbye(.protocolError, "Expected hello.")))
    71	                return
    72	            }
    73	            guard hello.protocolVersion == ferryProtocolVersion else {
    74	                end(.goodbye(Goodbye(.versionMismatch, "This Mac runs Ferry protocol \(ferryProtocolVersion). Update the app.")))
    75	                return
    76	            }
    77	            helloReceived = true
    78	            watch.heard(at: now)
    79	            historyID = core.history.begin(phoneID: phone.id, phoneName: phone.name)
    80	            oneShot = hello.oneShot == true
    81	            let result = core.queue.sync { core.register(self, oneShot: oneShot) }
    82	            active = result.active
    83	            isLockedState = core.isLocked
    84	            sendWelcome(controlledBy: result.controlledBy)
    85	            return
    86	        }
    87	        switch frame.type {
    88	        case .input:
    89	            guard let msg = try? InputMessage(decoding: frame.payload) else {
    90	                end(.goodbye(Goodbye(.protocolError, "Bad input frame.")))
    91	                return
    92	            }
    93	            input(msg)
    94	        case .ping:
    95	            guard let ping = try? Ping(decoding: frame.payload) else { return }
    96	            let received = monotonicNanos()
    97	            let pong = Pong(id: ping.id, phoneSent: ping.phoneSent, hostReceived: received, hostSent: monotonicNanos())
    98	            channel.send(Frame(.pong, pong.encoded()))
    99	            watch.heard(at: now)
   100	        case .command:
   101	            guard let env = try? WireJSON.decode(CommandEnvelope.self, from: frame.payload) else {
   102	                end(.goodbye(Goodbye(.protocolError, "Bad command.")))
   103	                return
   104	            }
   105	            command(env)
   106	        case .goodbye:
   107	            end(.silent)
   108	        default:
   109	            end(.goodbye(Goodbye(.protocolError, "Unexpected frame.")))
   110	        }
   111	    }
   112	
   113	    private var now: TimeInterval { ProcessInfo.processInfo.systemUptime }
   114	
   115	    private func sendWelcome(controlledBy: String?) {
   116	        let welcome = Welcome(
   117	            hostID: core.identity.hostID, hostName: core.hostName, hostModel: SystemInfo.model,
   118	            osVersion: SystemInfo.osVersion, sessionID: sessionID, permissions: permissions,
   119	            capabilities: SystemInfo.capabilities(), locked: isLockedState, paused: core.isPaused,
   120	            displays: SystemInfo.displays(), channelTokens: [:], hostTime: monotonicNanos())
   121	        channel.send(.welcome, json: welcome)
   122	        send(event: .typingEpoch(core.currentEpoch))
   123	        send(event: .controlledBy(controlledBy))
   124	        if let (id, name) = core.lastFrontApp.withLock({ $0 }) {
   125	            send(event: .frontApp(bundleID: id, name: name))
   126	        } else if let front = NSWorkspace.shared.frontmostApplication {
   127	            send(event: .frontApp(bundleID: front.bundleIdentifier ?? "", name: front.localizedName ?? ""))
   128	        }
   129	        send(event: .focus(core.lastFocus.withLock { $0 }))
   130	    }
   131	
   132	    // MARK: Input (PRD 6.3, 6.4)
   133	
   134	    /// May this session's input reach the Mac right now?
   135	    private var inputAllowed: Bool {
   136	        active && permissions.contains(.input) && !isLockedState && !core.isPaused && !core.localInput.isPaused()
   137	    }
   138	
   139	    private func input(_ msg: InputMessage) {
   140	        watch.heard(at: now)
   141	        let injector = core.injector
   142	        if case let .heartbeat(keys, buttons) = msg.event {
   143	            guard inputAllowed else { releaseAll(); return }
   144	            let changes = held.reconcile(heldKeys: keys, heldButtons: buttons)
   145	            let mods = heldMods
   146	            if !changes.isEmpty { injector.queue.async { ControlSession.apply(changes, injector, mods: mods) } }
   147	            return
   148	        }
   149	        guard inputAllowed else {
   150	            releaseAll()
   151	            return
   152	        }
   153	        held.note(msg.event)
   154	        switch msg.event {
   155	        case let .key(code, down, mods): heldMods["k\(code)"] = down ? mods : nil
   156	        case let .button(b, down, mods): heldMods["b\(b.rawValue)"] = down ? mods : nil
   157	        default: break
   158	        }
   159	        let epochEnds: Bool
   160	        switch msg.event {
   161	        case .button(_, true, _), .scroll(_, _, .began, _): epochEnds = true
   162	        case let .key(code, true, _): epochEnds = KeyCode.navigation.contains(code)
   163	        default: epochEnds = false
   164	        }
   165	        let epoch = core.currentEpoch
   166	        let seq = msg.seq, touch = msg.touchTime
   167	        let pasteApp = false
   168	        injector.queue.async { [weak self] in
   169	            switch msg.event {
   170	            case let .move(dx, dy, raw):
   171	                injector.move(dx: Double(dx), dy: Double(dy), raw: raw, modifiers: [])
   172	            case let .moveTo(display, x, y):
   173	                injector.move(toDisplay: display, x: Double(x), y: Double(y))
   174	            case let .button(b, down, mods):
   175	                injector.button(b, down: down, modifiers: Injector.flags(for: mods))
   176	            case let .scroll(dx, dy, phase, momentum):
   177	                injector.scroll(fingerDX: Double(dx), fingerDY: Double(dy), phase: phase, momentum: momentum)
   178	            case let .key(code, down, mods):
   179	                injector.key(code, down: down, modifiers: Injector.flags(for: mods))
   180	            case let .text(e, delete, insert):
   181	                // Deletes only count inside the current epoch (PRD KEY-1).
   182	                injector.type(insert, deleting: e == epoch ? Int(delete) : 0, pasteApp: pasteApp)
   183	            case let .gesture(g):
   184	                injector.gesture(g)
   185	            case .heartbeat:
   186	                break
   187	            }
   188	            let injected = monotonicNanos()
   189	            guard let self else { return }
   190	            self.queue.async { self.recordTiming(seq: seq, touch: touch, injected: injected) }
   191	        }
   192	        if epochEnds { core.bumpEpoch() }
   193	        if now - lastActivityReport > 0.5 {
   194	            lastActivityReport = now
   195	            core.reportActivity(self, screen: screen != nil)
   196	        }
   197	    }
   198	
   199	    static func apply(_ changes: [HeldInput.Change], _ injector: Injector, mods: [String: ModifierKeys] = [:]) {
   200	        for c in changes {
   201	            switch c {
   202	            case .pressKey(let k): injector.key(k, down: true, modifiers: Injector.flags(for: mods["k\(k)"] ?? []))
   203	            case .releaseKey(let k): injector.key(k, down: false, modifiers: [])
   204	            case .pressButton(let b): injector.button(b, down: true, modifiers: Injector.flags(for: mods["b\(b.rawValue)"] ?? []))
   205	            case .releaseButton(let b): injector.button(b, down: false, modifiers: [])
   206	            }
   207	        }
   208	    }
   209	
   210	    private func releaseAll() {
   211	        let changes = held.releaseAll()
   212	        guard !changes.isEmpty else { return }
   213	        let injector = core.injector
   214	        injector.queue.async { ControlSession.apply(changes, injector) }
   215	    }
   216	
   217	    private func recordTiming(seq: UInt32, touch: UInt64, injected: UInt64) {
   218	        timings.append(InputTiming(seq: seq, touchTime: touch, injected: injected))
   219	        if timings.count > 240 { timings.removeFirst(timings.count - 240) }
   220	    }
   221	
   222	    // MARK: Commands
   223	
   224	    private func command(_ env: CommandEnvelope) {
   225	        // Duplicates of a state-changing request never run twice.
   226	        if env.command.changesState {
   227	            if let done = completed[env.id] { channel.send(.reply, json: Reply(id: env.id, result: done)); return }
   228	            if inFlightIDs.contains(env.id) { return }
   229	        }
   230	        if isLockedState, !env.command.allowedWhileLocked {

 succeeded in 0ms:
     1	import CryptoKit
     2	import Foundation
     3	import FerryKit
     4	
     5	/// Writes files from the phone into ~/Downloads (PRD FILE-1): names sanitised, never overwriting, marked as
     6	/// downloaded from elsewhere, size-capped, and checked against the phone's SHA-256 before they appear.
     7	final class FileReceiver: @unchecked Sendable {
     8	    static let maxSize: UInt64 = 2 * 1024 * 1024 * 1024
     9	
    10	    private struct Incoming {
    11	        var name: String
    12	        var size: UInt64
    13	        var received: UInt64 = 0
    14	        var handle: FileHandle
    15	        var temp: URL
    16	        var hash = SHA256()
    17	    }
    18	
    19	    private let queue = DispatchQueue(label: "ferry.host.files")
    20	    private var files: [UInt32: Incoming] = [:]
    21	    private let phoneName: String
    22	    private let reply: @Sendable (BulkMessage) -> Void
    23	
    24	    init(phoneName: String, reply: @escaping @Sendable (BulkMessage) -> Void) {
    25	        self.phoneName = phoneName
    26	        self.reply = reply
    27	    }
    28	
    29	    private var downloads: URL { FileManager.default.urls(for: .downloadsDirectory, in: .userDomainMask)[0] }
    30	
    31	    func handle(_ m: BulkMessage) {
    32	        queue.async { [self] in
    33	            switch m {
    34	            case let .offer(id, size, name):
    35	                guard size <= FileReceiver.maxSize else { reply(.failed(id: id, message: "Files over 2 GB do not go across.")); return }
    36	                let values = try? downloads.resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey])
    37	                if let free = values?.volumeAvailableCapacityForImportantUsage, UInt64(free) < size + 100_000_000 {
    38	                    reply(.failed(id: id, message: "The Mac does not have room for this file."))
    39	                    return
    40	                }
    41	                let temp = downloads.appendingPathComponent(".ferry-\(UUID().uuidString).partial")
    42	                guard FileManager.default.createFile(atPath: temp.path, contents: nil),
    43	                      let h = try? FileHandle(forWritingTo: temp) else {
    44	                    reply(.failed(id: id, message: "Could not write to Downloads."))
    45	                    return
    46	                }
    47	                files[id] = Incoming(name: BulkMessage.safeName(name), size: size, handle: h, temp: temp)
    48	            case let .chunk(id, offset, data):
    49	                guard var f = files[id], offset == f.received, f.received + UInt64(data.count) <= f.size else {
    50	                    fail(id, "The file arrived out of order.")
    51	                    return
    52	                }
    53	                f.handle.write(data)
    54	                f.hash.update(data: data)
    55	                let before = f.received
    56	                f.received += UInt64(data.count)
    57	                files[id] = f
    58	                if f.received / 1_048_576 != before / 1_048_576 { reply(.progress(id: id, received: f.received)) }
    59	            case let .done(id, sha):
    60	                guard let f = files.removeValue(forKey: id) else { return }
    61	                try? f.handle.close()
    62	                let digest = Data(f.hash.finalize())
    63	                guard f.received == f.size, digest == sha else {
    64	                    try? FileManager.default.removeItem(at: f.temp)
    65	                    reply(.failed(id: id, message: "The file was damaged on the way. Send it again."))
    66	                    return
    67	                }
    68	                let final = uniqueURL(for: f.name)
    69	                do {
    70	                    try FileManager.default.moveItem(at: f.temp, to: final)
    71	                    FileReceiver.quarantine(final, from: phoneName)
    72	                    reply(.saved(id: id, name: final.lastPathComponent))
    73	                    HostLog.write("file saved \(final.lastPathComponent) (\(f.size) bytes)")
    74	                } catch {
    75	                    try? FileManager.default.removeItem(at: f.temp)
    76	                    reply(.failed(id: id, message: "Could not save the file."))
    77	                }
    78	            case let .cancel(id):
    79	                fail(id, nil)
    80	            case .saved, .failed, .progress:
    81	                break
    82	            }
    83	        }
    84	    }
    85	
    86	    func abandon() {
    87	        queue.async { [self] in
    88	            for (id, _) in files { fail(id, nil) }
    89	        }
    90	    }
    91	
    92	    private func fail(_ id: UInt32, _ message: String?) {
    93	        if let f = files.removeValue(forKey: id) {
    94	            try? f.handle.close()
    95	            try? FileManager.default.removeItem(at: f.temp)
    96	        }
    97	        if let message { reply(.failed(id: id, message: message)) }
    98	    }
    99	
   100	    /// "photo.jpg", then "photo 2.jpg", and so on; never replaces an existing file.
   101	    private func uniqueURL(for name: String) -> URL {
   102	        let base = (name as NSString).deletingPathExtension, ext = (name as NSString).pathExtension
   103	        var candidate = downloads.appendingPathComponent(name)
   104	        var n = 2
   105	        while FileManager.default.fileExists(atPath: candidate.path) {
   106	            candidate = downloads.appendingPathComponent(ext.isEmpty ? "\(base) \(n)" : "\(base) \(n).\(ext)")
   107	            n += 1
   108	        }
   109	        return candidate
   110	    }
   111	
   112	    /// Marks the file as downloaded from another device, as Safari and AirDrop do.
   113	    static func quarantine(_ url: URL, from phone: String) {
   114	        let value = String(format: "0081;%08x;Ferry;", Int(Date().timeIntervalSince1970))
   115	        _ = value.withCString { setxattr(url.path, "com.apple.quarantine", $0, strlen($0), 0, 0) }
   116	        if let plist = try? PropertyListSerialization.data(fromPropertyList: ["Ferry", phone], format: .binary, options: 0) {
   117	            _ = plist.withUnsafeBytes { setxattr(url.path, "com.apple.metadata:kMDItemWhereFroms", $0.baseAddress, plist.count, 0, 0) }
   118	        }
   119	    }
   120	}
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
    30	
    31	    func add(name: String, source: Source, size: UInt64) {
    32	        let id = nextID
    33	        nextID += 1
    34	        items.append(Item(id: id, name: name, size: size))
    35	        queue.append((id, name, source))
    36	        if !busy { Task { await run() } }
    37	    }
    38	
    39	    private func run() async {
    40	        busy = true
    41	        defer { busy = false }
    42	        guard let c = AppModel.shared.connection, let welcome = c.welcome, let endpoint = c.endpoint else {
    43	            failAll("Not connected to the Mac.")
    44	            return
    45	        }
    46	        do {
    47	            guard case .channelToken(let token) = try await c.run(.openBulk) else { return }
    48	            let link = TCPLink(endpoint: endpoint, serviceClass: .background)
    49	            let ch = try SecureChannel(link: link, side: .initiator(role: .bulk, remoteStatic: c.mac.publicKey),
    50	                                       localStatic: AppModel.shared.identity, label: "ferry.phone.bulk")
    51	            channel = ch
    52	            ch.start(.init(ready: { _ in
    53	                ch.send(.hello, json: Hello(role: .bulk, appVersion: DeviceInfo.appVersion, deviceName: DeviceInfo.name,
    54	                                            deviceModel: DeviceInfo.model, sessionID: welcome.sessionID, channelToken: token))
    55	            }))
    56	            ch.attach(frames: { frame in
    57	                guard frame.type == .bulk, let m = try? BulkMessage(decoding: frame.payload) else { return }
    58	                DispatchQueue.main.async { MainActor.assumeIsolated { AppModel.shared.files.received(m) } }
    59	            }, closed: { _ in
    60	                DispatchQueue.main.async { MainActor.assumeIsolated { AppModel.shared.files.channelClosed() } }
    61	            })
    62	            while !queue.isEmpty {
    63	                let (id, name, source) = queue.removeFirst()
    64	                await send(id: id, name: name, source: source, over: ch)
    65	            }
    66	            ch.close()
    67	            channel = nil
    68	        } catch let f as CommandFailure {
    69	            failAll(f.message)
    70	        } catch {
    71	            failAll("Could not send to the Mac.")
    72	        }
    73	    }
    74	
    75	    private func send(id: UInt32, name: String, source: Source, over ch: SecureChannel) async {
    76	        update(id) { $0.state = .sending }
    77	        var hash = SHA256()
    78	        var offset: UInt64 = 0
    79	        let size = items.first { $0.id == id }?.size ?? 0
    80	        ch.send(Frame(.bulk, BulkMessage.offer(id: id, size: size, name: name).encoded()))
    81	        let reader: (Int) -> Data?
    82	        switch source {
    83	        case .data(let d):
    84	            var pos = 0
    85	            reader = { n in
    86	                guard pos < d.count else { return nil }
    87	                let end = min(pos + n, d.count)
    88	                defer { pos = end }
    89	                return d.subdata(in: pos..<end)
    90	            }
    91	        case .file(let url):
    92	            let scoped = url.startAccessingSecurityScopedResource()
    93	            defer { if scoped { url.stopAccessingSecurityScopedResource() } }
    94	            guard let h = try? FileHandle(forReadingFrom: url) else { update(id) { $0.state = .failed("Could not read the file.") }; return }
    95	            reader = { n in
    96	                let d = (try? h.read(upToCount: n)) ?? nil
    97	                return d?.isEmpty == false ? d : nil
    98	            }
    99	        }
   100	        while let chunk = reader(BulkMessage.chunkSize) {
   101	            if case .failed = items.first(where: { $0.id == id })?.state { return }
   102	            while offset - (confirmed[id] ?? 0) > 4 * 1_048_576 {
   103	                await withCheckedContinuation { waiter = $0 }
   104	                if channel == nil { return }
   105	            }
   106	            hash.update(data: chunk)
   107	            ch.send(Frame(.bulk, BulkMessage.chunk(id: id, offset: offset, data: chunk).encoded()))
   108	            offset += UInt64(chunk.count)
   109	            update(id) { $0.sent = offset }
   110	        }
   111	        ch.send(Frame(.bulk, BulkMessage.done(id: id, sha256: Data(hash.finalize())).encoded()))
   112	        let result = await withCheckedContinuation { finished[id] = $0 }
   113	        switch result {
   114	        case .saved(_, let n): update(id) { $0.state = .saved(n); $0.sent = $0.size }
   115	        case .failed(_, let msg): update(id) { $0.state = .failed(msg) }
   116	        default: break
   117	        }
   118	    }
   119	
   120	    func received(_ m: BulkMessage) {
   121	        switch m {
   122	        case let .progress(id, received):
   123	            confirmed[id] = received
   124	            waiter?.resume()
   125	            waiter = nil
   126	        case let .saved(id, _), let .failed(id, _):
   127	            if case .failed(_, let msg) = m { update(id) { $0.state = .failed(msg) } }
   128	            finished.removeValue(forKey: id)?.resume(returning: m)
   129	            waiter?.resume()
   130	            waiter = nil
   131	        default:
   132	            break
   133	        }
   134	    }
   135	
   136	    private func channelClosed() {
   137	        channel = nil
   138	        waiter?.resume()
   139	        waiter = nil
   140	        for (id, c) in finished { c.resume(returning: .failed(id: id, message: "The connection closed.")) }
   141	        finished = [:]
   142	    }
   143	
   144	    private func failAll(_ message: String) {
   145	        for i in items.indices where items[i].state == .waiting || items[i].state == .sending { items[i].state = .failed(message) }
   146	        queue = []
   147	    }
   148	
   149	    private func update(_ id: UInt32, _ change: (inout Item) -> Void) {
   150	        if let i = items.firstIndex(where: { $0.id == id }) { change(&items[i]) }
   151	    }
   152	
   153	    func clearDone() {
   154	        items.removeAll { if case .saved = $0.state { return true }; return false }
   155	    }
   156	}
     1	import Foundation
     2	
     3	/// Messages on the bulk channel: files from the phone to the Mac's Downloads (PRD FILE-1).
     4	public enum BulkMessage: Sendable, Equatable {
     5	    /// Phone to Mac: a file is coming.
     6	    case offer(id: UInt32, size: UInt64, name: String)
     7	    /// Phone to Mac: the next bytes of a file, in order.
     8	    case chunk(id: UInt32, offset: UInt64, data: Data)
     9	    /// Phone to Mac: the whole file has been sent; its SHA-256.
    10	    case done(id: UInt32, sha256: Data)
    11	    case cancel(id: UInt32)
    12	    /// Mac to phone: saved under this name in Downloads.
    13	    case saved(id: UInt32, name: String)
    14	    /// Mac to phone: not saved, and why.
    15	    case failed(id: UInt32, message: String)
    16	    /// Mac to phone: bytes written so far, so the phone keeps only a few megabytes in flight.
    17	    case progress(id: UInt32, received: UInt64)
    18	
    19	    /// Largest chunk the phone sends.
    20	    public static let chunkSize = 256 * 1024
    21	
    22	    private enum Kind: UInt8 { case offer = 1, chunk, done, cancel, saved = 10, failed, progress }
    23	
    24	    public func encoded() -> Data {
    25	        var w = ByteWriter()
    26	        switch self {
    27	        case let .offer(id, size, name): w.u8(Kind.offer.rawValue); w.u32(id); w.u64(size); w.string(name)
    28	        case let .chunk(id, offset, data): w.u8(Kind.chunk.rawValue); w.u32(id); w.u64(offset); w.bytes(data)
    29	        case let .done(id, sha): w.u8(Kind.done.rawValue); w.u32(id); w.bytes(sha.prefix(32))
    30	        case let .cancel(id): w.u8(Kind.cancel.rawValue); w.u32(id)
    31	        case let .saved(id, name): w.u8(Kind.saved.rawValue); w.u32(id); w.string(name)
    32	        case let .failed(id, message): w.u8(Kind.failed.rawValue); w.u32(id); w.string(message)
    33	        case let .progress(id, received): w.u8(Kind.progress.rawValue); w.u32(id); w.u64(received)
    34	        }
    35	        return w.data
    36	    }
    37	
    38	    public init(decoding data: Data) throws {
    39	        var r = ByteReader(data)
    40	        let raw = try r.u8()
    41	        guard let kind = Kind(rawValue: raw) else { throw WireError.unknownSubtype(raw) }
    42	        let id = try r.u32()
    43	        switch kind {
    44	        case .offer: self = .offer(id: id, size: try r.u64(), name: try r.string())
    45	        case .chunk:
    46	            let offset = try r.u64()
    47	            let rest = r.rest()
    48	            guard rest.count <= BulkMessage.chunkSize else { throw WireError.invalidValue("chunk too large") }
    49	            self = .chunk(id: id, offset: offset, data: rest)
    50	        case .done:
    51	            let sha = try r.bytes(32)
    52	            self = .done(id: id, sha256: sha)
    53	        case .cancel: self = .cancel(id: id)
    54	        case .saved: self = .saved(id: id, name: try r.string())
    55	        case .failed: self = .failed(id: id, message: try r.string())
    56	        case .progress: self = .progress(id: id, received: try r.u64())
    57	        }
    58	    }
    59	
    60	    /// A file name safe to create in Downloads: no paths, no leading dots, no control characters, at most 200 bytes.
    61	    public static func safeName(_ raw: String) -> String {
    62	        var name = (raw as NSString).lastPathComponent
    63	        name = String(name.unicodeScalars.filter { !CharacterSet.controlCharacters.contains($0) && $0 != "/" && $0 != ":" })
    64	        while name.hasPrefix(".") { name.removeFirst() }
    65	        name = name.trimmingCharacters(in: .whitespacesAndNewlines)
    66	        if name.isEmpty { name = "From Ferry" }
    67	        while name.utf8.count > 200 { name.removeLast() }
    68	        return name
    69	    }
    70	}

 succeeded in 0ms:
   250	        lastFrontApp.withLock { $0 = (bundleID, name) }
   251	        broadcast(.frontApp(bundleID: bundleID, name: name))
   252	        bumpEpoch()
   253	    }
   254	
   255	    func focusChanged(_ field: FocusedField?) {
   256	        lastFocus.withLock { $0 = field }
   257	        broadcast(.focus(field))
   258	        bumpEpoch()
   259	    }
   260	
   261	    // MARK: Secondary channels
   262	
   263	    /// A 32-byte token for one secondary channel, bound to this phone key, the control handshake and the role,
   264	    /// valid 10 s and consumed on use.
   265	    func issueToken(for session: ControlSession, role: ChannelRole, controlHash: Data) -> Data {
   266	        let token = PairingWindow.randomToken() + PairingWindow.randomToken()
   267	        queue.sync {
   268	            channelTokens = channelTokens.filter { $0.value.expires > now && $0.value.session != nil }
   269	            channelTokens[token] = ChannelToken(session: session, role: role, phoneKey: session.phone.publicKey,
   270	                                                controlHash: controlHash, expires: now + 10)
   271	        }
   272	        return token
   273	    }
   274	
   275	    /// Invalidates every token a session holds: control closed, locked, revoked or handed over.
   276	    func dropTokens(for session: ControlSession) {
   277	        queue.async { [self] in channelTokens = channelTokens.filter { $0.value.session !== session && $0.value.session != nil } }
   278	    }
   279	
   280	    private func startSecondary(channel: SecureChannel, info: ChannelInfo) {
   281	        let role = channel.role
   282	        let got = Mutex(false)
   283	        guard admitPreHello(channel, until: { got.withLock { $0 } }) else { return }
   284	        channel.attach(frames: { [weak self] frame in
   285	            guard let self else { return }
   286	            self.queue.async {
   287	                // Nothing happens until the first transport message proves the token (PRD section 9).
   288	                let first = got.withLock { done in defer { done = true }; return !done }
   289	                guard first else { return }
   290	                guard frame.type == .hello, let hello = try? WireJSON.decode(Hello.self, from: frame.payload),
   291	                      hello.role == role, let token = hello.channelToken,
   292	                      let entry = self.channelTokens.removeValue(forKey: token),
   293	                      entry.role == role, entry.expires > self.now, entry.phoneKey == info.remoteStaticKey,
   294	                      let session = entry.session, hello.sessionID == session.sessionToken else {
   295	                    channel.send(Frame(.goodbye, (try? WireJSON.encode(Goodbye(.tokenInvalid))) ?? Data()), thenClose: true)
   296	                    return
   297	                }
   298	                if role == .bulk { session.attachBulk(channel) } else { session.attachVideo(channel) }
   299	            }
   300	        }, closed: { _ in })
   301	    }
   302	
   303	    // MARK: Typing epochs (PRD KEY-1)
   304	
   305	    var currentEpoch: UInt32 { queue.sync { typingEpoch } }
   306	
   307	    /// Ends the typing epoch: the Mac's caret may have moved.
   308	    func bumpEpoch() {
   309	        queue.async { [self] in
   310	            typingEpoch &+= 1
   311	            let e = typingEpoch
   312	            for s in controls.values { s.send(event: .typingEpoch(e)) }
   313	        }
   314	    }
   315	
   316	    // MARK: Pause, lock, local input, sleep
   317	
   318	    func setPaused(_ value: Bool) {
   319	        paused.withLock { $0 = value }
   320	        if value { injector.queue.async { [injector] in injector.releaseEverything() } }
   321	        queue.async { [self] in controls.values.forEach { $0.send(event: .paused(value)) } }
   322	        ui(.paused(value))
   323	    }
   324	
   325	    private func localInputStarted() {
   326	        injector.queue.async { [injector] in injector.releaseEverything() }
   327	        bumpEpoch()
   328	        queue.async { [self] in controls.values.forEach { $0.send(event: .localInput) } }
   329	    }
   330	
   331	    private func lockChanged(_ locked: Bool) {
   332	        ui(.locked(locked))
   333	        queue.async { [self] in
   334	            if locked {
   335	                injector.queue.async { [injector] in injector.releaseEverything() }
   336	                controls.values.forEach { $0.locked() }
   337	            } else {
   338	                // A fresh handshake after unlock (PRD CONN-7): the phones reconnect by themselves.
   339	                controls.values.forEach { $0.end(.goodbye(Goodbye(.locked, "The Mac was unlocked. Reconnecting."))) }
   340	                controls.removeAll()
   341	                activeID = nil
   342	                publishSessions()
   343	            }
   344	        }
   345	    }
   346	
   347	    private func goingToSleep() {
   348	        queue.sync { controls.values.forEach { $0.send(event: .goingToSleep) } }
   349	    }
   350	
   351	    func revoke(phoneID: String) {
   352	        queue.async { [self] in
   353	            for (id, s) in controls where s.phone.id == phoneID {
   354	                s.end(.goodbye(Goodbye(.revoked, "This phone was removed on the Mac.")))
   355	                controls[id] = nil
   356	                if activeID == id { activeID = nil }
   357	            }
   358	            publishSessions()
   359	        }
   360	    }
   361	
   362	    /// Stop from the pill or menu: ends the session but keeps the phone paired. The phone does not reconnect
   363	    /// by itself after this.
   364	    func revokeSession(phoneID: String) {
   365	        queue.async { [self] in
   366	            for (id, s) in controls where s.phone.id == phoneID {
   367	                s.end(.goodbye(Goodbye(.userStopped, "Stopped at the Mac.")))
   368	                controls[id] = nil
   369	                if activeID == id { activeID = nil }
   370	            }
   371	            publishSessions()
   372	        }
   373	    }
   374	
   375	    func permissionsChanged(phoneID: String) {
   376	        guard let phone = trust.all.first(where: { $0.id == phoneID }) else { return }
   377	        queue.async { [self] in
   378	            for s in controls.values where s.phone.id == phoneID { s.updatePermissions(phone.permissions) }
   379	        }
   380	    }
   400	
   401	    func closePairing() {
   402	        queue.async { [self] in
   403	            pairing?.close()
   404	            pairing = nil
   405	            ui(.pairingClosed)
   406	        }
   407	    }
   408	
   409	    private func startPairSession(channel: SecureChannel, info: ChannelInfo) {
   410	        let s = PairSession(core: self, channel: channel, info: info)
   411	        guard admitPreHello(channel, until: { [weak s] in s?.hasHello ?? true }) else { return }
   412	        pairSessions[s.id] = s
   413	        s.start()
   414	    }
   415	
   416	    /// The token from a pair session's first transport message.
   417	    func checkToken(_ token: Data, from session: PairSession) -> PairingWindow.Check {
   418	        consumedTokens.removeAll { $0.until < now }
   419	        let tombstoned = consumedTokens.contains { PairingWindow.constantTimeEqual($0.token, token) }
   420	        var result: PairingWindow.Check
   421	        if tombstoned {
   422	            result = .reused
   423	        } else if var window = pairing {
   424	            result = window.check(token, at: now)
   425	            pairing = window
   426	            if result == .accepted { consumedTokens.append((token, now + 600)) }
   427	        } else {
   428	            result = .closed
   429	        }
   430	        switch result {
   431	        case .accepted:
   432	            backoff.succeeded()
   433	            _ = pairing
   434	        case .reused:
   435	            // Someone else holds this QR: cancel whatever is waiting for Allow.
   436	            for (id, other) in pairSessions where other !== session && other.awaitingAllow {
   437	                other.finish(.tokenReused)
   438	                pairSessions[id] = nil
   439	            }
   440	            ui(.allowCancelled("Someone else used this pairing code. Start pairing again."))
   441	            pairing?.close()
   442	            pairing = nil
   443	            ui(.pairingClosed)
   444	        case .wrong, .expired, .closed:
   445	            backoff.failed(at: wallNow)
   446	        }
   447	        if let d = try? JSONEncoder().encode(backoff) { UserDefaults.standard.set(d, forKey: "pairingBackoff") }
   448	        return result
   449	    }
   450	
   451	    func requestAllow(_ session: PairSession) {
   452	        ui(.allowRequest(AllowRequest(id: session.id, phoneName: session.phoneName, model: session.phoneModel,
   453	                                      matchCode: session.matchCode, publicKey: session.info.remoteStaticKey)))
   454	    }
   455	
   456	    /// The owner's decision on the Allow sheet.
   457	    func decide(_ id: UUID, allow: Bool, permissions: Permissions) {
   458	        queue.async { [self] in
   459	            guard let s = pairSessions.removeValue(forKey: id) else { return }
   460	            if allow {
   461	                let phone = PairedPhone(publicKey: s.info.remoteStaticKey, name: s.phoneName, model: s.phoneModel,
   462	                                        permissions: permissions.union(permissions.contains(.input) ? [] : []),
   463	                                        pairedAt: Date(), lastSeen: nil, blocked: false)
   464	                trust.add(phone)
   465	                s.finish(.allowed(hostID: identity.hostID, hostName: hostName, permissions: permissions))
   466	                pairing?.close()
   467	                pairing = nil
   468	                ui(.pairingClosed)
   469	                ui(.paired(phone))
   470	            } else {
   471	                s.finish(.declined)
   472	            }
   473	        }
   474	    }
   475	
   476	    func pairSessionEnded(_ s: PairSession) {
   477	        queue.async { [self] in
   478	            if pairSessions.removeValue(forKey: s.id) != nil, s.awaitingAllow {
   479	                ui(.allowCancelled("\(s.phoneName) stopped pairing."))
   480	            }
   481	        }
   482	    }
   483	}

 succeeded in 0ms:
   231	            reply(env.id, .failure(CommandFailure(.locked, "The Mac is locked. Unlock it at the Mac to do this.")))
   232	            return
   233	        }
   234	        if case .takeOver = env.command {
   235	            core.takeOver(self)
   236	            reply(env.id, .success(.done))
   237	            return
   238	        }
   239	        let perm = env.command.requiredPermission
   240	        if !perm.isEmpty, !permissions.isSuperset(of: perm) {
   241	            reply(env.id, .failure(CommandFailure(.notPermitted, "This phone is not allowed to do that. Change it in Ferry Host's settings.")))
   242	            return
   243	        }
   244	        if env.command.changesState, !active {
   245	            reply(env.id, .failure(CommandFailure(.busy, "Another phone is in control.")))
   246	            return
   247	        }
   248	        if let id = historyID, !perm.isEmpty { core.history.used(perm, in: id) }
   249	        if env.command.changesState { inFlightIDs.insert(env.id) }
   250	        switch env.command {
   251	        case .startScreen(let r):
   252	            guard SystemInfo.capabilities().canCaptureScreen else {
   253	                reply(env.id, .failure(CommandFailure(.permissionMissing, "Turn on Screen Recording for Ferry Host in System Settings, then try again.")))
   254	                return
   255	            }
   256	            stopScreen()
   257	            pendingScreen = r
   258	            let token = core.issueToken(for: self, role: .video, controlHash: channel.info?.handshakeHash ?? Data())
   259	            reply(env.id, .success(.screenStarted(channelToken: token)))
   260	        case .updateScreen(let r):
   261	            pendingScreen = r
   262	            if let s = screen { Task { await s.update(r) } }
   263	            reply(env.id, .success(.done))
   264	        case .stopScreen:
   265	            stopScreen()
   266	            reply(env.id, .success(.done))
   267	        case .requestKeyframe:
   268	            screen?.requestKeyframe()
   269	            reply(env.id, .success(.done))
   270	        case .openBulk:
   271	            let token = core.issueToken(for: self, role: .bulk, controlHash: channel.info?.handshakeHash ?? Data())
   272	            reply(env.id, .success(.channelToken(token)))
   273	        default:
   274	            core.commands.run(env, for: self) { [weak self] result in self?.reply(env.id, result) }
   275	        }
   276	    }
   277	
   278	    private func reply(_ id: UInt32, _ result: Result<ReplyValue, CommandFailure>) {
   279	        queue.async { [self] in
   280	            if inFlightIDs.remove(id) != nil {
   281	                completed[id] = result
   282	                if completed.count > 256, let oldest = completed.keys.min() { completed[oldest] = nil }
   283	            }
   284	            // A reply over the frame limit would make the phone drop the channel; say so instead.
   285	            let encoded = (try? WireJSON.encode(Reply(id: id, result: result))) ?? Data()
   286	            if encoded.count > FrameType.reply.maxPayload {
   287	                channel.send(.reply, json: Reply(id: id, result: .failure(CommandFailure(.failed, "That is too large to send to the phone."))))
   288	            } else {
   289	                channel.send(Frame(.reply, encoded))
   290	            }
   291	        }
   292	    }
   293	
   294	    // MARK: Events and state
   295	
   296	    func send(event: HostEvent) {
   297	        queue.async { [self] in
   298	            guard helloReceived, !ended else { return }
   299	            channel.send(.event, json: event)
   300	        }
   301	    }
   302	
   303	    func setActive(_ value: Bool, controlledBy: String?) {
   304	        queue.async { [self] in
   305	            active = value
   306	            if !value { releaseAll() }
   307	            channel.send(.event, json: HostEvent.controlledBy(controlledBy))
   308	        }
   309	    }
   310	
   311	    /// The video channel arrived with a valid token: start capturing (PRD SCR-1).
   312	    func attachVideo(_ ch: SecureChannel) {
   313	        queue.async { [self] in
   314	            guard !ended, !isLockedState, let request = pendingScreen, permissions.contains(.screen) else { ch.close(); return }
   315	            video?.close()
   316	            video = ch
   317	            let streamer = ScreenStreamer(request: request, send: { frame in
   318	                ch.send(Frame(.videoFrame, frame.encoded()))
   319	            }, onError: { [weak self] message in
   320	                self?.send(event: .screenError(message))
   321	            })
   322	            screen = streamer
   323	            ch.attach(frames: { [weak streamer] frame in
   324	                if frame.type == .videoAck, let ack = try? VideoAck(decoding: frame.payload) { streamer?.ack(ack.number) }
   325	            }, closed: { [weak self] _ in
   326	                guard let self else { return }
   327	                self.queue.async { if self.video === ch { self.stopScreen() } }
   328	            })
   329	            core.reportActivity(self, screen: true)
   330	            Task { await streamer.start() }
   331	        }
   332	    }
   333	
   334	    /// The bulk channel arrived with a valid token: receive files into Downloads (PRD FILE-1).
   335	    func attachBulk(_ ch: SecureChannel) {
   336	        queue.async { [self] in
   337	            guard !ended, !isLockedState, permissions.contains(.files) else { ch.close(); return }
   338	            bulk?.close()
   339	            bulk = ch
   340	            let receiver = FileReceiver(phoneName: phone.name) { message in ch.send(Frame(.bulk, message.encoded())) }
   341	            ch.attach(frames: { frame in
   342	                guard frame.type == .bulk, let m = try? BulkMessage(decoding: frame.payload) else { return }
   343	                receiver.handle(m)
   344	            }, closed: { _ in receiver.abandon() })
   345	        }
   346	    }
   347	
   348	    private func stopScreen() {
   349	        screen?.stop()
   350	        screen = nil
   351	        video?.close()
   352	        video = nil
   353	        core.dropTokens(for: self)
   354	    }
   355	
   356	    func locked() {
   357	        queue.async { [self] in
   358	            isLockedState = true
   359	            stopScreen()
   360	            releaseAll()
   361	            channel.send(.event, json: HostEvent.locked(true))
   362	        }
   363	    }
   364	
   365	    func updatePermissions(_ p: Permissions) {
   366	        queue.async { [self] in
   367	            permissions = p
   368	            if !p.contains(.input) { releaseAll() }
   369	            if !p.contains(.screen) { stopScreen() }
   370	            channel.send(.event, json: HostEvent.permissions(p))
   371	        }
   372	    }
   373	
   374	    private func tick() {
   375	        guard helloReceived, !ended else { return }
   376	        if watch.isSilent(at: now) { releaseAll() }
   377	        if !timings.isEmpty, Int(now * 10) % 10 == 0 {
   378	            channel.send(.event, json: HostEvent.inputTimings(timings))
   379	            timings = []
   380	        }
   381	    }
   382	
   383	    func end(_ how: Ending) {
   384	        queue.async { [self] in
   385	            guard !ended else { return }
   386	            if case .goodbye(let g) = how { channel.send(Frame(.goodbye, (try? WireJSON.encode(g)) ?? Data()), thenClose: true) }
   387	            else { channel.close() }
   388	            closed()
   389	        }
   390	    }
   391	
   392	    private func closed() {
   393	        guard !ended else { return }
   394	        ended = true
   395	        timer?.cancel()
   396	        stopScreen()
   397	        bulk?.close()
   398	        releaseAll()
   399	        if let id = historyID { core.history.end(id) }
   400	        core.unregister(self)
   401	    }
   402	}

hook: PreToolUse
hook: PreToolUse
hook: PreToolUse
hook: PreToolUse
hook: PreToolUse Completed
hook: PreToolUse Completed
hook: PreToolUse Completed
hook: PreToolUse Completed
exec
/bin/zsh -lc 'nl -ba Ferry/Connection/ScreenSession.swift' in /Users/hatim/Desktop/ferry
exec
/bin/zsh -lc 'nl -ba FerryHost/Screen/ScreenStreamer.swift' in /Users/hatim/Desktop/ferry
exec
/bin/zsh -lc 'nl -ba FerryHost/Files/FileReceiver.swift' in /Users/hatim/Desktop/ferry
exec
/bin/zsh -lc "nl -ba Ferry/Connection/FileSender.swift | sed -n '1,180p'" in /Users/hatim/Desktop/ferry
 succeeded in 0ms:
     1	import AVFoundation
     2	import CoreMedia
     3	import Network
     4	import UIKit
     5	import FerryKit
     6	
     7	/// Receives the Mac's screen on its own encrypted channel and shows it (PRD 6.5).
     8	///
     9	/// Frames are decoded by `AVSampleBufferDisplayLayer` straight from the channel's queue, never through the main
    10	/// thread. P-frames are dropped until a keyframe arrives; every shown frame is acknowledged so at most two are
    11	/// in flight.
    12	@MainActor @Observable
    13	final class ScreenSession {
    14	    enum State: Equatable { case idle, starting, streaming, failed(String) }
    15	
    16	    private(set) var state: State = .idle
    17	    private(set) var fps: Double = 0
    18	    private(set) var latencyMs: Double?
    19	    /// The display region the newest frame shows, for mapping touches (0...1 of the display).
    20	    private(set) var shownRegion = NormalizedRect(x: 0, y: 0, width: 1, height: 1)
    21	    private(set) var cursor: CGPoint?
    22	    private(set) var frameSize = CGSize(width: 16, height: 9)
    23	    private(set) var zoom: Double = 1
    24	    private(set) var request: ScreenRequest?
    25	
    26	    let layer = AVSampleBufferDisplayLayer()
    27	    private var sink: VideoSink?
    28	    private var channel: SecureChannel?
    29	    private var generation = 0
    30	    private var lastRegionSend = Date.distantPast
    31	
    32	    var display: UInt32 { request?.display ?? 0 }
    33	
    34	    func start(connection: MacConnection, maxPixels: CGSize, quality: ScreenRequest.Quality = .automatic) {
    35	        guard state == .idle || { if case .failed = state { return true }; return false }() else { return }
    36	        guard let welcome = connection.welcome else { return }
    37	        guard connection.permissions.contains(.screen) else {
    38	            state = .failed("Screen is off for this phone. Turn it on in Ferry Host's settings on the Mac.")
    39	            return
    40	        }
    41	        let displayID = (welcome.displays.first(where: \.isMain) ?? welcome.displays.first)?.id ?? 0
    42	        let req = ScreenRequest(display: displayID, region: nil, maxWidth: Int(maxPixels.width), maxHeight: Int(maxPixels.height), quality: quality)
    43	        request = req
    44	        zoom = 1
    45	        state = .starting
    46	        generation += 1
    47	        let gen = generation
    48	        Task {
    49	            do {
    50	                guard case .screenStarted(let token) = try await connection.run(.startScreen(req)) else { return }
    51	                guard gen == generation else { return }
    52	                openChannel(connection: connection, welcome: welcome, token: token, gen: gen)
    53	            } catch let f as CommandFailure {
    54	                state = .failed(f.message)
    55	            } catch {
    56	                state = .failed("The screen did not start.")
    57	            }
    58	        }
    59	    }
    60	
    61	    private func openChannel(connection: MacConnection, welcome: Welcome, token: Data, gen: Int) {
    62	        guard let endpoint = connection.endpoint else { state = .failed("Lost the Mac."); return }
    63	        let link = TCPLink(endpoint: endpoint, serviceClass: .interactiveVideo)
    64	        guard let ch = try? SecureChannel(link: link, side: .initiator(role: .video, remoteStatic: connection.mac.publicKey),
    65	                                          localStatic: AppModel.shared.identity, label: "ferry.phone.video") else { return }
    66	        let sink = VideoSink(layer: layer, channel: ch, clockOffset: { connection.clockOffset })
    67	        self.sink = sink
    68	        channel = ch
    69	        layer.videoGravity = .resizeAspect
    70	        layer.flush()
    71	        ch.start(.init(ready: { _ in
    72	            let hello = Hello(role: .video, appVersion: DeviceInfo.appVersion, deviceName: DeviceInfo.name,
    73	                              deviceModel: DeviceInfo.model, sessionID: welcome.sessionID, channelToken: token)
    74	            ch.send(.hello, json: hello)
    75	        }))
    76	        ch.attach(frames: { frame in sink.handle(frame) }, closed: { _ in
    77	            DispatchQueue.main.async {
    78	                MainActor.assumeIsolated {
    79	                    guard let s = AppModel.shared.screen, s.generation == gen else { return }
    80	                    if s.state == .streaming || s.state == .starting { s.state = .failed("The screen stopped. Tap to try again.") }
    81	                    s.channel = nil
    82	                }
    83	            }
    84	        })
    85	        sink.onStats = { stats in
    86	            DispatchQueue.main.async {
    87	                MainActor.assumeIsolated {
    88	                    guard let s = AppModel.shared.screen, s.generation == gen else { return }
    89	                    s.state = .streaming
    90	                    s.fps = stats.fps
    91	                    s.latencyMs = stats.latencyMs
    92	                    s.shownRegion = stats.region
    93	                    s.cursor = stats.cursor
    94	                    s.frameSize = stats.size
    95	                    s.followPointer()
    96	                }
    97	            }
    98	        }
    99	        sink.onNeedKeyframe = {
   100	            DispatchQueue.main.async { MainActor.assumeIsolated { AppModel.shared.connection?.perform(.requestKeyframe) } }
   101	        }
   102	    }
   103	
   104	    func stop() {
   105	        generation += 1
   106	        channel?.close()
   107	        channel = nil
   108	        sink = nil
   109	        if state != .idle { AppModel.shared.connection?.perform(.stopScreen) }
   110	        state = .idle
   111	        layer.flush()
   112	    }
   113	
   114	    // MARK: Zoom (PRD SCR-4): the zoomed region follows the pointer and is captured at full resolution.
   115	
   116	    func setZoom(_ z: Double) {
   117	        zoom = min(max(z, 1), 4)
   118	        sendRegion(force: true)
   119	    }
   120	
   121	    private func followPointer() {
   122	        guard zoom > 1.01, let c = cursor, let req = request, let r = req.region else { return }
   123	        // Move the region when the pointer leaves its middle 60 percent.
   124	        let inner = CGRect(x: r.x + r.width * 0.2, y: r.y + r.height * 0.2, width: r.width * 0.6, height: r.height * 0.6)
   125	        if !inner.contains(c) { sendRegion(force: false) }
   126	    }
   127	
   128	    private func sendRegion(force: Bool) {
   129	        guard var req = request else { return }
   130	        guard force || Date().timeIntervalSince(lastRegionSend) > 0.1 else { return }
   131	        lastRegionSend = Date()
   132	        if zoom <= 1.01 {
   133	            req.region = nil
   134	        } else {
   135	            let w = 1 / zoom, h = 1 / zoom
   136	            let c = cursor ?? CGPoint(x: 0.5, y: 0.5)
   137	            let x = min(max(c.x - w / 2, 0), 1 - w), y = min(max(c.y - h / 2, 0), 1 - h)
   138	            req.region = NormalizedRect(x: x, y: y, width: w, height: h)
   139	        }
   140	        request = req
   141	        AppModel.shared.connection?.perform(.updateScreen(req))
   142	    }
   143	
   144	    /// Maps a point in the picture (0...1 of the visible video) to the display (0...1).
   145	    func displayPoint(fromPicture u: CGPoint) -> CGPoint {
   146	        let r = shownRegion
   147	        return CGPoint(x: min(max(r.x + u.x * r.width, 0), 1), y: min(max(r.y + u.y * r.height, 0), 1))
   148	    }
   149	}
   150	
   151	/// Decodes on the channel's queue; reports stats to the main thread a few times a second.
   152	final class VideoSink: @unchecked Sendable {
   153	    struct Stats { var fps: Double; var latencyMs: Double?; var region: NormalizedRect; var cursor: CGPoint?; var size: CGSize }
   154	
   155	    private let layer: AVSampleBufferDisplayLayer
   156	    private weak var channel: SecureChannel?
   157	    private let clockOffset: @MainActor () -> Int64?
   158	    private var offset: Int64?
   159	    private var format: CMVideoFormatDescription?
   160	    private var waitingForKeyframe = true
   161	    private var lastNumber: UInt32 = 0
   162	    private var frames = 0
   163	    private var windowStart = CACurrentMediaTime()
   164	    private var latencies: [Double] = []
   165	    private var lastKeyframeAsk = 0.0
   166	    var onStats: (@Sendable (Stats) -> Void)?
   167	    var onNeedKeyframe: (@Sendable () -> Void)?
   168	
   169	    init(layer: AVSampleBufferDisplayLayer, channel: SecureChannel, clockOffset: @escaping @MainActor () -> Int64?) {
   170	        self.layer = layer
   171	        self.channel = channel
   172	        self.clockOffset = clockOffset
   173	    }
   174	
   175	    func handle(_ frame: Frame) {
   176	        guard frame.type == .videoFrame, let v = try? VideoFrame(decoding: frame.payload) else { return }
   177	        if v.isKeyframe {
   178	            format = VideoSink.formatDescription(v)
   179	            waitingForKeyframe = format == nil
   180	        } else if v.number != lastNumber &+ 1 {
   181	            // A gap breaks the chain of references until the next keyframe.
   182	            waitingForKeyframe = true
   183	        }
   184	        lastNumber = v.number
   185	        if layer.status == .failed {
   186	            layer.flush()
   187	            waitingForKeyframe = true
   188	        }
   189	        guard !waitingForKeyframe, let format, let sample = VideoSink.sampleBuffer(v.payload, format: format) else {
   190	            askKeyframe()
   191	            ack(v)
   192	            return
   193	        }
   194	        layer.enqueue(sample)
   195	        ack(v)
   196	        stats(v)
   197	    }
   198	
   199	    private func ack(_ v: VideoFrame) {
   200	        channel?.send(Frame(.videoAck, VideoAck(number: v.number, shownAt: monotonicNanos()).encoded()))
   201	    }
   202	
   203	    private func askKeyframe() {
   204	        let now = CACurrentMediaTime()
   205	        guard now - lastKeyframeAsk > 0.5 else { return }
   206	        lastKeyframeAsk = now
   207	        onNeedKeyframe?()
   208	    }
   209	
   210	    private func stats(_ v: VideoFrame) {
   211	        frames += 1
   212	        if let offset {
   213	            let ms = Double(Int64(bitPattern: monotonicNanos()) - (Int64(bitPattern: v.captureTime) - offset)) / 1e6
   214	            if ms > -100, ms < 3000 { latencies.append(ms) }
   215	        }
   216	        let now = CACurrentMediaTime()
   217	        guard now - windowStart >= 0.5 else { return }
   218	        let fps = Double(frames) / (now - windowStart)
   219	        frames = 0
   220	        windowStart = now
   221	        let sorted = latencies.sorted()
   222	        latencies.removeAll(keepingCapacity: true)
   223	        let latency = sorted.isEmpty ? nil : sorted[sorted.count / 2]
   224	        let cursor = v.cursorX >= 0 ? CGPoint(x: Double(v.cursorX), y: Double(v.cursorY)) : nil
   225	        onStats?(Stats(fps: fps, latencyMs: latency, region: v.region, cursor: cursor, size: CGSize(width: Int(v.width), height: Int(v.height))))
   226	        let getter = clockOffset
   227	        DispatchQueue.main.async { [weak self] in
   228	            let o = MainActor.assumeIsolated { getter() }
   229	            self?.offset = o
   230	        }
   231	    }
   232	
   233	    static func formatDescription(_ v: VideoFrame) -> CMVideoFormatDescription? {
   234	        guard !v.parameterSets.isEmpty else { return nil }
   235	        let joined = v.parameterSets.reduce(Data(), +)
   236	        var offsets: [Int] = []
   237	        var o = 0
   238	        for p in v.parameterSets { offsets.append(o); o += p.count }
   239	        let sizes = v.parameterSets.map(\.count)
   240	        var out: CMVideoFormatDescription?
   241	        joined.withUnsafeBytes { raw in
   242	            guard let base = raw.bindMemory(to: UInt8.self).baseAddress else { return }
   243	            let pointers = offsets.map { UnsafePointer(base + $0) }
   244	            pointers.withUnsafeBufferPointer { ptrs in
   245	                sizes.withUnsafeBufferPointer { sz in
   246	                    if v.codec == .hevc {
   247	                        CMVideoFormatDescriptionCreateFromHEVCParameterSets(allocator: nil, parameterSetCount: pointers.count,
   248	                                                                            parameterSetPointers: ptrs.baseAddress!, parameterSetSizes: sz.baseAddress!,
   249	                                                                            nalUnitHeaderLength: 4, extensions: nil, formatDescriptionOut: &out)
   250	                    } else {
   251	                        CMVideoFormatDescriptionCreateFromH264ParameterSets(allocator: nil, parameterSetCount: pointers.count,
   252	                                                                            parameterSetPointers: ptrs.baseAddress!, parameterSetSizes: sz.baseAddress!,
   253	                                                                            nalUnitHeaderLength: 4, formatDescriptionOut: &out)
   254	                    }
   255	                }
   256	            }
   257	        }
   258	        return out
   259	    }
   260	
   261	    static func sampleBuffer(_ payload: Data, format: CMVideoFormatDescription) -> CMSampleBuffer? {
   262	        var block: CMBlockBuffer?
   263	        guard CMBlockBufferCreateWithMemoryBlock(allocator: nil, memoryBlock: nil, blockLength: payload.count, blockAllocator: nil,
   264	                                                 customBlockSource: nil, offsetToData: 0, dataLength: payload.count, flags: 0,
   265	                                                 blockBufferOut: &block) == noErr, let block else { return nil }
   266	        let copied = payload.withUnsafeBytes { raw in
   267	            CMBlockBufferReplaceDataBytes(with: raw.baseAddress!, blockBuffer: block, offsetIntoDestination: 0, dataLength: payload.count)
   268	        }
   269	        guard copied == noErr else { return nil }
   270	        var sample: CMSampleBuffer?
   271	        var size = payload.count
   272	        guard CMSampleBufferCreateReady(allocator: nil, dataBuffer: block, formatDescription: format, sampleCount: 1,
   273	                                        sampleTimingEntryCount: 0, sampleTimingArray: nil, sampleSizeEntryCount: 1,
   274	                                        sampleSizeArray: &size, sampleBufferOut: &sample) == noErr, let sample else { return nil }
   275	        if let attachments = CMSampleBufferGetSampleAttachmentsArray(sample, createIfNecessary: true), CFArrayGetCount(attachments) > 0 {
   276	            let dict = unsafeBitCast(CFArrayGetValueAtIndex(attachments, 0), to: CFMutableDictionary.self)
   277	            CFDictionarySetValue(dict, Unmanaged.passUnretained(kCMSampleAttachmentKey_DisplayImmediately).toOpaque(),
   278	                                 Unmanaged.passUnretained(kCFBooleanTrue).toOpaque())
   279	        }
   280	        return sample
   281	    }
   282	}

 succeeded in 0ms:
     1	import AppKit
     2	import CoreMedia
     3	import ScreenCaptureKit
     4	import VideoToolbox
     5	import FerryKit
     6	
     7	/// Captures a display and encodes it for the phone (PRD 6.5), following the screen spike (docs/spikes/screen.md):
     8	/// HEVC with low-latency rate control on the hardware encoder (H.264 as the fallback), keyframes only at the
     9	/// start, on request and on zoom jumps, parameter sets with every keyframe, and at most two frames in flight,
    10	/// dropping before encoding when the phone falls behind.
    11	final class ScreenStreamer: NSObject, SCStreamOutput, SCStreamDelegate, @unchecked Sendable {
    12	    let queue = DispatchQueue(label: "ferry.host.screen", qos: .userInteractive)
    13	    private var stream: SCStream?
    14	    private var encoder: VTCompressionSession?
    15	    private var codec: VideoFrame.Codec = .hevc
    16	    private var request: ScreenRequest
    17	    private var displayID: CGDirectDisplayID = 0
    18	    private var displayBounds: CGRect = .zero
    19	    private var region = NormalizedRect(x: 0, y: 0, width: 1, height: 1)
    20	    private var outputSize = CGSize(width: 1920, height: 1080)
    21	    private var forceKeyframe = true
    22	    private var inFlight: [UInt32: TimeInterval] = [:]
    23	    private var number: UInt32 = 0
    24	    private var stopped = false
    25	    private let send: @Sendable (VideoFrame) -> Void
    26	    private let onError: @Sendable (String) -> Void
    27	
    28	    init(request: ScreenRequest, send: @escaping @Sendable (VideoFrame) -> Void, onError: @escaping @Sendable (String) -> Void) {
    29	        self.request = request
    30	        self.send = send
    31	        self.onError = onError
    32	    }
    33	
    34	    // MARK: Control
    35	
    36	    func start() async {
    37	        do {
    38	            try await configure(request, restart: true)
    39	        } catch {
    40	            onError("The screen could not start: \(error.localizedDescription). Check Screen Recording for Ferry Host in System Settings.")
    41	        }
    42	    }
    43	
    44	    func update(_ r: ScreenRequest) async {
    45	        let rebuild = r.display != request.display || r.maxWidth != request.maxWidth || r.maxHeight != request.maxHeight || r.quality != request.quality
    46	        do {
    47	            try await configure(r, restart: rebuild)
    48	        } catch {
    49	            onError("The screen could not change: \(error.localizedDescription)")
    50	        }
    51	    }
    52	
    53	    func requestKeyframe() { queue.async { self.forceKeyframe = true } }
    54	
    55	    func ack(_ n: UInt32) { queue.async { self.inFlight[n] = nil } }
    56	
    57	    func stop() {
    58	        queue.async { [self] in
    59	            stopped = true
    60	            let s = stream
    61	            stream = nil
    62	            if let e = encoder { VTCompressionSessionInvalidate(e) }
    63	            encoder = nil
    64	            Task { try? await s?.stopCapture() }
    65	        }
    66	    }
    67	
    68	    // MARK: Setup
    69	
    70	    private func configure(_ r: ScreenRequest, restart: Bool) async throws {
    71	        let content = try await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: true)
    72	        guard let display = content.displays.first(where: { $0.displayID == r.display }) ?? content.displays.first else {
    73	            throw NSError(domain: "Ferry", code: 1, userInfo: [NSLocalizedDescriptionKey: "No display to capture"])
    74	        }
    75	        let bounds = CGDisplayBounds(display.displayID)
    76	        let reg = r.region ?? NormalizedRect(x: 0, y: 0, width: 1, height: 1)
    77	        let source = CGRect(x: reg.x * bounds.width, y: reg.y * bounds.height, width: reg.width * bounds.width, height: reg.height * bounds.height)
    78	        let size = ScreenStreamer.outputSize(region: source.size, request: r)
    79	        let config = SCStreamConfiguration()
    80	        config.width = Int(size.width)
    81	        config.height = Int(size.height)
    82	        config.pixelFormat = kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange
    83	        config.minimumFrameInterval = CMTime(value: 1, timescale: 60)
    84	        config.queueDepth = 3
    85	        config.showsCursor = true
    86	        config.sourceRect = source
    87	        config.colorSpaceName = CGColorSpace.itur_709
    88	
    89	        queue.sync {
    90	            displayID = display.displayID
    91	            displayBounds = bounds
    92	            region = reg
    93	            request = r
    94	            forceKeyframe = true
    95	        }
    96	
    97	        if restart || stream == nil {
    98	            if let old = stream { try? await old.stopCapture() }
    99	            let filter = SCContentFilter(display: display, excludingWindows: [])
   100	            let s = SCStream(filter: filter, configuration: config, delegate: self)
   101	            try s.addStreamOutput(self, type: .screen, sampleHandlerQueue: queue)
   102	            try queue.sync { try makeEncoder(size: size, quality: r.quality) }
   103	            stream = s
   104	            try await s.startCapture()
   105	        } else {
   106	            try await stream?.updateConfiguration(config)
   107	        }
   108	    }
   109	
   110	    static func outputSize(region: CGSize, request r: ScreenRequest) -> CGSize {
   111	        let cap: CGSize = switch r.quality {
   112	        case .saver: CGSize(width: 1280, height: 720)
   113	        case .sharp: CGSize(width: 2560, height: 1440)
   114	        case .balanced, .automatic: CGSize(width: 1920, height: 1080)
   115	        }
   116	        let maxW = min(CGFloat(max(r.maxWidth, 320)), cap.width), maxH = min(CGFloat(max(r.maxHeight, 240)), cap.height)
   117	        let aspect = region.width / max(region.height, 1)
   118	        var w = maxW, h = maxW / aspect
   119	        if h > maxH { h = maxH; w = maxH * aspect }
   120	        func even(_ v: CGFloat) -> CGFloat { CGFloat(Int(v) & ~1) }
   121	        return CGSize(width: max(even(w), 64), height: max(even(h), 64))
   122	    }
   123	
   124	    private func makeEncoder(size: CGSize, quality: ScreenRequest.Quality) throws {
   125	        if let e = encoder { VTCompressionSessionInvalidate(e) }
   126	        encoder = nil
   127	        outputSize = size
   128	        let spec: [CFString: Any] = [
   129	            kVTVideoEncoderSpecification_EnableLowLatencyRateControl: true,
   130	            kVTVideoEncoderSpecification_RequireHardwareAcceleratedVideoEncoder: true,
   131	        ]
   132	        for (c, type) in [(VideoFrame.Codec.hevc, kCMVideoCodecType_HEVC), (.h264, kCMVideoCodecType_H264)] {
   133	            var session: VTCompressionSession?
   134	            let status = VTCompressionSessionCreate(allocator: nil, width: Int32(size.width), height: Int32(size.height), codecType: type,
   135	                                                    encoderSpecification: spec as CFDictionary, imageBufferAttributes: nil,
   136	                                                    compressedDataAllocator: nil, outputCallback: nil, refcon: nil, compressionSessionOut: &session)
   137	            guard status == noErr, let s = session else { continue }
   138	            let bitrate: Int = switch quality {
   139	            case .saver: 3_000_000
   140	            case .sharp: 12_000_000
   141	            case .balanced, .automatic: 8_000_000
   142	            }
   143	            let props: [CFString: Any] = [
   144	                kVTCompressionPropertyKey_RealTime: true,
   145	                kVTCompressionPropertyKey_AllowFrameReordering: false,
   146	                kVTCompressionPropertyKey_ProfileLevel: c == .hevc ? kVTProfileLevel_HEVC_Main_AutoLevel : kVTProfileLevel_H264_High_AutoLevel,
   147	                kVTCompressionPropertyKey_AverageBitRate: bitrate,
   148	                kVTCompressionPropertyKey_ExpectedFrameRate: 60,
   149	                kVTCompressionPropertyKey_MaxKeyFrameInterval: 100_000,
   150	                kVTCompressionPropertyKey_ColorPrimaries: kCVImageBufferColorPrimaries_ITU_R_709_2,
   151	                kVTCompressionPropertyKey_TransferFunction: kCVImageBufferTransferFunction_ITU_R_709_2,
   152	                kVTCompressionPropertyKey_YCbCrMatrix: kCVImageBufferYCbCrMatrix_ITU_R_709_2,
   153	            ]
   154	            for (k, v) in props { VTSessionSetProperty(s, key: k, value: v as CFTypeRef) }
   155	            VTCompressionSessionPrepareToEncodeFrames(s)
   156	            encoder = s
   157	            codec = c
   158	            return
   159	        }
   160	        throw NSError(domain: "Ferry", code: 2, userInfo: [NSLocalizedDescriptionKey: "No hardware video encoder"])
   161	    }
   162	
   163	    // MARK: Frames
   164	
   165	    func stream(_ stream: SCStream, didOutputSampleBuffer sample: CMSampleBuffer, of type: SCStreamOutputType) {
   166	        guard type == .screen, !stopped, let encoder, sample.isValid,
   167	              let attachments = CMSampleBufferGetSampleAttachmentsArray(sample, createIfNecessary: false) as? [[SCStreamFrameInfo: Any]],
   168	              let info = attachments.first,
   169	              let statusRaw = info[.status] as? Int, SCFrameStatus(rawValue: statusRaw) == .complete,
   170	              let pixels = CMSampleBufferGetImageBuffer(sample) else { return }
   171	        // Drop before encoding when the phone has not shown the last two frames (stale ones expire after 1 s).
   172	        let now = ProcessInfo.processInfo.systemUptime
   173	        inFlight = inFlight.filter { now - $0.value < 1 }
   174	        if inFlight.count >= 2 { return }
   175	
   176	        let pts = CMSampleBufferGetPresentationTimeStamp(sample)
   177	        let captureNs = UInt64(max(0, CMTimeGetSeconds(pts)) * 1e9)
   178	        let cursor = cursorPosition()
   179	        let key = forceKeyframe
   180	        forceKeyframe = false
   181	        number &+= 1
   182	        let n = number
   183	        let frameRegion = region, display = displayID, size = outputSize, c = codec
   184	        inFlight[n] = now
   185	        let props: CFDictionary? = key ? [kVTEncodeFrameOptionKey_ForceKeyFrame: true] as CFDictionary : nil
   186	        VTCompressionSessionEncodeFrame(encoder, imageBuffer: pixels, presentationTimeStamp: pts, duration: .invalid,
   187	                                        frameProperties: props, infoFlagsOut: nil) { [weak self] status, _, encoded in
   188	            guard let self else { return }
   189	            guard status == noErr, let encoded, let frame = ScreenStreamer.frame(
   190	                from: encoded, number: n, codec: c, captureTime: captureNs, display: display, region: frameRegion,
   191	                size: size, cursor: cursor) else {
   192	                self.queue.async { self.inFlight[n] = nil; self.forceKeyframe = true }
   193	                return
   194	            }
   195	            self.send(frame)
   196	        }
   197	    }
   198	
   199	    func stream(_ stream: SCStream, didStopWithError error: Error) {
   200	        onError("The screen stopped: \(error.localizedDescription)")
   201	    }
   202	
   203	    private func cursorPosition() -> (Float, Float) {
   204	        let p = CGEvent(source: nil)?.location ?? .zero
   205	        guard displayBounds.contains(p) else { return (-1, -1) }
   206	        return (Float((p.x - displayBounds.minX) / displayBounds.width), Float((p.y - displayBounds.minY) / displayBounds.height))
   207	    }
   208	
   209	    static func frame(from sample: CMSampleBuffer, number: UInt32, codec: VideoFrame.Codec, captureTime: UInt64, display: UInt32,
   210	                      region: NormalizedRect, size: CGSize, cursor: (Float, Float)) -> VideoFrame? {
   211	        guard let block = CMSampleBufferGetDataBuffer(sample) else { return nil }
   212	        var length = 0
   213	        var pointer: UnsafeMutablePointer<CChar>?
   214	        guard CMBlockBufferGetDataPointer(block, atOffset: 0, lengthAtOffsetOut: nil, totalLengthOut: &length, dataPointerOut: &pointer) == noErr,
   215	              let pointer else { return nil }
   216	        let payload = Data(bytes: pointer, count: length)
   217	        let attachments = CMSampleBufferGetSampleAttachmentsArray(sample, createIfNecessary: false) as? [[CFString: Any]]
   218	        let notSync = attachments?.first?[kCMSampleAttachmentKey_NotSync] as? Bool ?? false
   219	        var sets: [Data] = []
   220	        if !notSync, let format = CMSampleBufferGetFormatDescription(sample) {
   221	            sets = parameterSets(format, codec: codec)
   222	        }
   223	        return VideoFrame(number: number, isKeyframe: !notSync, codec: codec, captureTime: captureTime, display: display,
   224	                          region: region, width: UInt16(size.width), height: UInt16(size.height),
   225	                          cursorX: cursor.0, cursorY: cursor.1, parameterSets: sets, payload: payload)
   226	    }
   227	
   228	    private static func parameterSets(_ format: CMFormatDescription, codec: VideoFrame.Codec) -> [Data] {
   229	        var count = 0
   230	        var out: [Data] = []
   231	        let get: (Int, UnsafeMutablePointer<UnsafePointer<UInt8>?>, UnsafeMutablePointer<Int>, UnsafeMutablePointer<Int>?) -> OSStatus = { i, ptr, size, countOut in
   232	            codec == .hevc
   233	                ? CMVideoFormatDescriptionGetHEVCParameterSetAtIndex(format, parameterSetIndex: i, parameterSetPointerOut: ptr, parameterSetSizeOut: size, parameterSetCountOut: countOut, nalUnitHeaderLengthOut: nil)
   234	                : CMVideoFormatDescriptionGetH264ParameterSetAtIndex(format, parameterSetIndex: i, parameterSetPointerOut: ptr, parameterSetSizeOut: size, parameterSetCountOut: countOut, nalUnitHeaderLengthOut: nil)
   235	        }
   236	        var p: UnsafePointer<UInt8>?
   237	        var size = 0
   238	        guard get(0, &p, &size, &count) == noErr else { return [] }
   239	        for i in 0..<count {
   240	            if get(i, &p, &size, nil) == noErr, let p { out.append(Data(bytes: p, count: size)) }
   241	        }
   242	        return out
   243	    }
   244	}

 succeeded in 0ms:
     1	import CryptoKit
     2	import Foundation
     3	import FerryKit
     4	
     5	/// Writes files from the phone into ~/Downloads (PRD FILE-1): names sanitised, never overwriting, marked as
     6	/// downloaded from elsewhere, size-capped, and checked against the phone's SHA-256 before they appear.
     7	final class FileReceiver: @unchecked Sendable {
     8	    static let maxSize: UInt64 = 2 * 1024 * 1024 * 1024
     9	
    10	    private struct Incoming {
    11	        var name: String
    12	        var size: UInt64
    13	        var received: UInt64 = 0
    14	        var handle: FileHandle
    15	        var temp: URL
    16	        var hash = SHA256()
    17	    }
    18	
    19	    private let queue = DispatchQueue(label: "ferry.host.files")
    20	    private var files: [UInt32: Incoming] = [:]
    21	    private let phoneName: String
    22	    private let reply: @Sendable (BulkMessage) -> Void
    23	
    24	    init(phoneName: String, reply: @escaping @Sendable (BulkMessage) -> Void) {
    25	        self.phoneName = phoneName
    26	        self.reply = reply
    27	    }
    28	
    29	    private var downloads: URL { FileManager.default.urls(for: .downloadsDirectory, in: .userDomainMask)[0] }
    30	
    31	    func handle(_ m: BulkMessage) {
    32	        queue.async { [self] in
    33	            switch m {
    34	            case let .offer(id, size, name):
    35	                guard size <= FileReceiver.maxSize else { reply(.failed(id: id, message: "Files over 2 GB do not go across.")); return }
    36	                let values = try? downloads.resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey])
    37	                if let free = values?.volumeAvailableCapacityForImportantUsage, UInt64(free) < size + 100_000_000 {
    38	                    reply(.failed(id: id, message: "The Mac does not have room for this file."))
    39	                    return
    40	                }
    41	                let temp = downloads.appendingPathComponent(".ferry-\(UUID().uuidString).partial")
    42	                guard FileManager.default.createFile(atPath: temp.path, contents: nil),
    43	                      let h = try? FileHandle(forWritingTo: temp) else {
    44	                    reply(.failed(id: id, message: "Could not write to Downloads."))
    45	                    return
    46	                }
    47	                files[id] = Incoming(name: BulkMessage.safeName(name), size: size, handle: h, temp: temp)
    48	            case let .chunk(id, offset, data):
    49	                guard var f = files[id], offset == f.received, f.received + UInt64(data.count) <= f.size else {
    50	                    fail(id, "The file arrived out of order.")
    51	                    return
    52	                }
    53	                f.handle.write(data)
    54	                f.hash.update(data: data)
    55	                let before = f.received
    56	                f.received += UInt64(data.count)
    57	                files[id] = f
    58	                if f.received / 1_048_576 != before / 1_048_576 { reply(.progress(id: id, received: f.received)) }
    59	            case let .done(id, sha):
    60	                guard let f = files.removeValue(forKey: id) else { return }
    61	                try? f.handle.close()
    62	                let digest = Data(f.hash.finalize())
    63	                guard f.received == f.size, digest == sha else {
    64	                    try? FileManager.default.removeItem(at: f.temp)
    65	                    reply(.failed(id: id, message: "The file was damaged on the way. Send it again."))
    66	                    return
    67	                }
    68	                let final = uniqueURL(for: f.name)
    69	                do {
    70	                    try FileManager.default.moveItem(at: f.temp, to: final)
    71	                    FileReceiver.quarantine(final, from: phoneName)
    72	                    reply(.saved(id: id, name: final.lastPathComponent))
    73	                    HostLog.write("file saved \(final.lastPathComponent) (\(f.size) bytes)")
    74	                } catch {
    75	                    try? FileManager.default.removeItem(at: f.temp)
    76	                    reply(.failed(id: id, message: "Could not save the file."))
    77	                }
    78	            case let .cancel(id):
    79	                fail(id, nil)
    80	            case .saved, .failed, .progress:
    81	                break
    82	            }
    83	        }
    84	    }
    85	
    86	    func abandon() {
    87	        queue.async { [self] in
    88	            for (id, _) in files { fail(id, nil) }
    89	        }
    90	    }
    91	
    92	    private func fail(_ id: UInt32, _ message: String?) {
    93	        if let f = files.removeValue(forKey: id) {
    94	            try? f.handle.close()
    95	            try? FileManager.default.removeItem(at: f.temp)
    96	        }
    97	        if let message { reply(.failed(id: id, message: message)) }
    98	    }
    99	
   100	    /// "photo.jpg", then "photo 2.jpg", and so on; never replaces an existing file.
   101	    private func uniqueURL(for name: String) -> URL {
   102	        let base = (name as NSString).deletingPathExtension, ext = (name as NSString).pathExtension
   103	        var candidate = downloads.appendingPathComponent(name)
   104	        var n = 2
   105	        while FileManager.default.fileExists(atPath: candidate.path) {
   106	            candidate = downloads.appendingPathComponent(ext.isEmpty ? "\(base) \(n)" : "\(base) \(n).\(ext)")
   107	            n += 1
   108	        }
   109	        return candidate
   110	    }
   111	
   112	    /// Marks the file as downloaded from another device, as Safari and AirDrop do.
   113	    static func quarantine(_ url: URL, from phone: String) {
   114	        let value = String(format: "0081;%08x;Ferry;", Int(Date().timeIntervalSince1970))
   115	        _ = value.withCString { setxattr(url.path, "com.apple.quarantine", $0, strlen($0), 0, 0) }
   116	        if let plist = try? PropertyListSerialization.data(fromPropertyList: ["Ferry", phone], format: .binary, options: 0) {
   117	            _ = plist.withUnsafeBytes { setxattr(url.path, "com.apple.metadata:kMDItemWhereFroms", $0.baseAddress, plist.count, 0, 0) }
   118	        }
   119	    }
   120	}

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
    30	
    31	    func add(name: String, source: Source, size: UInt64) {
    32	        let id = nextID
    33	        nextID += 1
    34	        items.append(Item(id: id, name: name, size: size))
    35	        queue.append((id, name, source))
    36	        if !busy { Task { await run() } }
    37	    }
    38	
    39	    private func run() async {
    40	        busy = true
    41	        defer { busy = false }
    42	        guard let c = AppModel.shared.connection, let welcome = c.welcome, let endpoint = c.endpoint else {
    43	            failAll("Not connected to the Mac.")
    44	            return
    45	        }
    46	        do {
    47	            guard case .channelToken(let token) = try await c.run(.openBulk) else { return }
    48	            let link = TCPLink(endpoint: endpoint, serviceClass: .background)
    49	            let ch = try SecureChannel(link: link, side: .initiator(role: .bulk, remoteStatic: c.mac.publicKey),
    50	                                       localStatic: AppModel.shared.identity, label: "ferry.phone.bulk")
    51	            channel = ch
    52	            ch.start(.init(ready: { _ in
    53	                ch.send(.hello, json: Hello(role: .bulk, appVersion: DeviceInfo.appVersion, deviceName: DeviceInfo.name,
    54	                                            deviceModel: DeviceInfo.model, sessionID: welcome.sessionID, channelToken: token))
    55	            }))
    56	            ch.attach(frames: { frame in
    57	                guard frame.type == .bulk, let m = try? BulkMessage(decoding: frame.payload) else { return }
    58	                DispatchQueue.main.async { MainActor.assumeIsolated { AppModel.shared.files.received(m) } }
    59	            }, closed: { _ in
    60	                DispatchQueue.main.async { MainActor.assumeIsolated { AppModel.shared.files.channelClosed() } }
    61	            })
    62	            while !queue.isEmpty {
    63	                let (id, name, source) = queue.removeFirst()
    64	                await send(id: id, name: name, source: source, over: ch)
    65	            }
    66	            ch.close()
    67	            channel = nil
    68	        } catch let f as CommandFailure {
    69	            failAll(f.message)
    70	        } catch {
    71	            failAll("Could not send to the Mac.")
    72	        }
    73	    }
    74	
    75	    private func send(id: UInt32, name: String, source: Source, over ch: SecureChannel) async {
    76	        update(id) { $0.state = .sending }
    77	        var hash = SHA256()
    78	        var offset: UInt64 = 0
    79	        let size = items.first { $0.id == id }?.size ?? 0
    80	        ch.send(Frame(.bulk, BulkMessage.offer(id: id, size: size, name: name).encoded()))
    81	        let reader: (Int) -> Data?
    82	        switch source {
    83	        case .data(let d):
    84	            var pos = 0
    85	            reader = { n in
    86	                guard pos < d.count else { return nil }
    87	                let end = min(pos + n, d.count)
    88	                defer { pos = end }
    89	                return d.subdata(in: pos..<end)
    90	            }
    91	        case .file(let url):
    92	            let scoped = url.startAccessingSecurityScopedResource()
    93	            defer { if scoped { url.stopAccessingSecurityScopedResource() } }
    94	            guard let h = try? FileHandle(forReadingFrom: url) else { update(id) { $0.state = .failed("Could not read the file.") }; return }
    95	            reader = { n in
    96	                let d = (try? h.read(upToCount: n)) ?? nil
    97	                return d?.isEmpty == false ? d : nil
    98	            }
    99	        }
   100	        while let chunk = reader(BulkMessage.chunkSize) {
   101	            if case .failed = items.first(where: { $0.id == id })?.state { return }
   102	            while offset - (confirmed[id] ?? 0) > 4 * 1_048_576 {
   103	                await withCheckedContinuation { waiter = $0 }
   104	                if channel == nil { return }
   105	            }
   106	            hash.update(data: chunk)
   107	            ch.send(Frame(.bulk, BulkMessage.chunk(id: id, offset: offset, data: chunk).encoded()))
   108	            offset += UInt64(chunk.count)
   109	            update(id) { $0.sent = offset }
   110	        }
   111	        ch.send(Frame(.bulk, BulkMessage.done(id: id, sha256: Data(hash.finalize())).encoded()))
   112	        let result = await withCheckedContinuation { finished[id] = $0 }
   113	        switch result {
   114	        case .saved(_, let n): update(id) { $0.state = .saved(n); $0.sent = $0.size }
   115	        case .failed(_, let msg): update(id) { $0.state = .failed(msg) }
   116	        default: break
   117	        }
   118	    }
   119	
   120	    func received(_ m: BulkMessage) {
   121	        switch m {
   122	        case let .progress(id, received):
   123	            confirmed[id] = received
   124	            waiter?.resume()
   125	            waiter = nil
   126	        case let .saved(id, _), let .failed(id, _):
   127	            if case .failed(_, let msg) = m { update(id) { $0.state = .failed(msg) } }
   128	            finished.removeValue(forKey: id)?.resume(returning: m)
   129	            waiter?.resume()
   130	            waiter = nil
   131	        default:
   132	            break
   133	        }
   134	    }
   135	
   136	    private func channelClosed() {
   137	        channel = nil
   138	        waiter?.resume()
   139	        waiter = nil
   140	        for (id, c) in finished { c.resume(returning: .failed(id: id, message: "The connection closed.")) }
   141	        finished = [:]
   142	    }
   143	
   144	    private func failAll(_ message: String) {
   145	        for i in items.indices where items[i].state == .waiting || items[i].state == .sending { items[i].state = .failed(message) }
   146	        queue = []
   147	    }
   148	
   149	    private func update(_ id: UInt32, _ change: (inout Item) -> Void) {
   150	        if let i = items.firstIndex(where: { $0.id == id }) { change(&items[i]) }
   151	    }
   152	
   153	    func clearDone() {
   154	        items.removeAll { if case .saved = $0.state { return true }; return false }
   155	    }
   156	}

hook: PreToolUse
hook: PreToolUse
hook: PreToolUse
hook: PreToolUse
hook: PreToolUse Completed
hook: PreToolUse Completed
hook: PreToolUse Completed
hook: PreToolUse Completed
exec
/bin/zsh -lc 'nl -ba Ferry/Modes/Keyboard.swift' in /Users/hatim/Desktop/ferry
exec
/bin/zsh -lc 'nl -ba Ferry/Intents/FerryIntents.swift; nl -ba Ferry/Modes/Screen.swift' in /Users/hatim/Desktop/ferry
exec
/bin/zsh -lc "nl -ba FerryHost/Screen/ScreenStreamer.swift | sed -n '100,205p'" in /Users/hatim/Desktop/ferry
 succeeded in 0ms:
     1	import SwiftUI
     2	import UIKit
     3	import FerryKit
     4	
     5	/// The keyboard (PRD 6.4): the iOS keyboard typing into the Mac through the typing shadow, with Mac keys and
     6	/// shortcuts riding above it.
     7	struct KeyboardBridge: UIViewRepresentable {
     8	    @Environment(AppModel.self) private var model
     9	    @Environment(\.palette) private var palette
    10	
    11	    func makeUIView(context: Context) -> FerryTextView {
    12	        let v = FerryTextView()
    13	        v.configure(settings: model.settings, palette: palette)
    14	        DispatchQueue.main.async { _ = v.becomeFirstResponder() }
    15	        return v
    16	    }
    17	
    18	    func updateUIView(_ v: FerryTextView, context: Context) {
    19	        let resets = model.connection?.epochResets ?? 0
    20	        let epoch = model.connection?.typingEpoch ?? 0
    21	        if resets != v.seenResets {
    22	            v.seenResets = resets
    23	            v.resetShadow(epoch: epoch)
    24	        }
    25	        v.limitToWord = model.connection?.focus == nil
    26	        if !v.isFirstResponder { DispatchQueue.main.async { _ = v.becomeFirstResponder() } }
    27	    }
    28	
    29	    static func dismantleUIView(_ v: FerryTextView, coordinator: ()) {
    30	        v.resignFirstResponder()
    31	    }
    32	
    33	    // MARK: Follow focus (PRD KEY-4)
    34	
    35	    @MainActor private static var suppressedField: String?
    36	    @MainActor private static var autoOpened = false
    37	
    38	    @MainActor static func focusChanged(_ field: FocusedField?) {
    39	        let m = AppModel.shared
    40	        guard m.settings.followFocus == .automatic else { return }
    41	        if let f = field {
    42	            guard f.id != suppressedField else { return }
    43	            // Someone at the Mac moved the focus themselves; the phone stays out of their way.
    44	            if let c = m.connection, Date().timeIntervalSince(c.lastLocalInput) < 3 { return }
    45	            suppressedField = nil
    46	            guard m.mode == .pad || m.mode == .screen, !m.keyboardOpen else { return }
    47	            m.keyboardOpen = true
    48	            autoOpened = true
    49	        } else {
    50	            suppressedField = nil
    51	            if autoOpened { m.keyboardOpen = false }
    52	            autoOpened = false
    53	        }
    54	    }
    55	
    56	    @MainActor static func userClosed(_ field: FocusedField) {
    57	        suppressedField = field.id
    58	        autoOpened = false
    59	        AppModel.shared.connection?.perform(.keyboardClosed(fieldID: field.id))
    60	    }
    61	}
    62	
    63	/// A text view that is never seen: it holds exactly what Ferry typed in this epoch.
    64	final class FerryTextView: UITextView, UITextViewDelegate {
    65	    private var shadow = TypingShadow()
    66	    var seenResets = -1
    67	    var limitToWord = false { didSet { shadow.limitToCurrentWord = limitToWord } }
    68	    private var inDelete = false
    69	    private var accessory: UIHostingController<AnyView>?
    70	
    71	    func configure(settings: InputSettings, palette: Palette) {
    72	        delegate = self
    73	        autocorrectionType = settings.autocorrect ? .yes : .no
    74	        autocapitalizationType = settings.autocorrect ? .sentences : .none
    75	        spellCheckingType = settings.autocorrect ? .yes : .no
    76	        smartQuotesType = .no
    77	        smartDashesType = .no
    78	        smartInsertDeleteType = .no
    79	        keyboardAppearance = palette.isNight ? .dark : .light
    80	        backgroundColor = .clear
    81	        textColor = .clear
    82	        tintColor = .clear
    83	        let host = UIHostingController(rootView: AnyView(KeyAccessory().environment(AppModel.shared).environment(\.palette, palette)))
    84	        host.view.backgroundColor = .clear
    85	        host.sizingOptions = .intrinsicContentSize
    86	        host.view.frame = CGRect(x: 0, y: 0, width: 400, height: 116)
    87	        host.view.autoresizingMask = [.flexibleWidth]
    88	        accessory = host
    89	        inputAccessoryView = host.view
    90	    }
    91	
    92	    private var connection: MacConnection? { AppModel.shared.connection }
    93	
    94	    func resetShadow(epoch: UInt32) {
    95	        shadow.reset(epoch: epoch)
    96	        if !text.isEmpty, markedTextRange == nil { text = "" }
    97	    }
    98	
    99	    /// After a Return or Tab the Mac's caret has moved on; start fresh locally.
   100	    private func localReset() {
   101	        shadow.reset(epoch: shadow.epoch)
   102	        text = ""
   103	    }
   104	
   105	    func textViewDidChange(_ textView: UITextView) {
   106	        guard !inDelete, markedTextRange == nil else { return }
   107	        let edits = shadow.update(to: text)
   108	        for e in edits { connection?.send(e.inputEvent) }
   109	        if let last = text.last, last == "\n" || last == "\t" { localReset() }
   110	    }
   111	
   112	    override func deleteBackward() {
   113	        // An explicit backspace always goes through as the Delete key, even with nothing typed here.
   114	        let before = text.count
   115	        inDelete = true
   116	        super.deleteBackward()
   117	        inDelete = false
   118	        if markedTextRange != nil { return }
   119	        let removed = max(1, before - text.count)
   120	        for _ in 0..<removed { connection?.tap(KeyCode.delete) }
   121	        shadow.adopt(text)
   122	    }
   123	}
   124	
   125	/// Mac keys in pages, and the shortcut strip, above the iOS keyboard (PRD KEY-3, KEY-5).
   126	struct KeyAccessory: View {
   127	    @Environment(AppModel.self) private var model
   128	    @Environment(\.palette) private var palette
   129	    @State private var mods = StickyModifiers.shared
   130	    @State private var page = 0
   131	
   132	    private let keysPage: [(String, UInt16)] = [
   133	        ("esc", KeyCode.escape), ("tab", KeyCode.tab), ("←", KeyCode.left), ("↑", KeyCode.up), ("↓", KeyCode.down),
   134	        ("→", KeyCode.right), ("⌦", KeyCode.forwardDelete), ("return", KeyCode.returnKey),
   135	    ]
   136	    private var functionPage: [(String, UInt16)] {
   137	        KeyCode.functionKeys.enumerated().map { ("F\($0.offset + 1)", $0.element) } +
   138	            [("home", KeyCode.home), ("end", KeyCode.end), ("pg up", KeyCode.pageUp), ("pg dn", KeyCode.pageDown)]
   139	    }
   140	    private let shortcuts: [(String, String, UInt16, ModifierKeys)] = [
   141	        ("Copy", "⌘C", KeyCode.c, .command), ("Paste", "⌘V", KeyCode.v, .command), ("Cut", "⌘X", KeyCode.x, .command),
   142	        ("Undo", "⌘Z", KeyCode.z, .command), ("Redo", "⇧⌘Z", KeyCode.z, [.command, .shift]),
   143	        ("Select all", "⌘A", KeyCode.a, .command), ("Find", "⌘F", KeyCode.f, .command),
   144	        ("Spotlight", "⌘ space", KeyCode.space, .command), ("New tab", "⌘T", KeyCode.t, .command),
   145	        ("Close", "⌘W", KeyCode.w, .command), ("Quit app", "⌘Q", KeyCode.q, .command),
   146	        ("Screenshot", "⇧⌘5", KeyCode.five, [.command, .shift]),
   147	    ]
   148	
   149	    var body: some View {
   150	        VStack(spacing: 6) {
   151	            HStack(spacing: 8) {
   152	                if let f = model.connection?.focus {
   153	                    Text("Typing into ").font(Tok.sans(12.5, fixed: true)).foregroundStyle(palette.text)
   154	                        + Text(f.appName).font(Tok.sans(12.5, medium: true, fixed: true)).foregroundStyle(palette.head)
   155	                        + Text(f.label.isEmpty ? "" : " · \(f.label)").font(Tok.sans(12.5, fixed: true)).foregroundStyle(palette.text)
   156	                } else if let app = model.connection?.frontApp {
   157	                    Text("Typing into \(app.name)").font(Tok.sans(12.5, fixed: true)).foregroundStyle(palette.text)
   158	                }
   159	                Spacer()
   160	                Button {
   161	                    if let f = model.connection?.focus { KeyboardBridge.userClosed(f) }
   162	                    model.keyboardOpen = false
   163	                } label: {
   164	                    Text("Done").font(Tok.sans(13, medium: true, fixed: true)).foregroundStyle(palette.head)
   165	                }
   166	                .accessibilityLabel("Close the keyboard")
   167	            }
   168	            .padding(.horizontal, 12)
   169	            ScrollView(.horizontal, showsIndicators: false) {
   170	                HStack(spacing: 6) {
   171	                    Button { page = 1 - page } label: {
   172	                        cap(page == 0 ? "fn" : "keys", active: false, wide: true)
   173	                    }.buttonStyle(.plain).accessibilityLabel(page == 0 ? "Function keys" : "Keys")
   174	                    if page == 0 {
   175	                        modifier("⌘", .command, "Command"); modifier("⌥", .option, "Option")
   176	                        modifier("⌃", .control, "Control"); modifier("⇧", .shift, "Shift")
   177	                        ForEach(keysPage, id: \.1) { label, code in key(label, code) }
   178	                    } else {
   179	                        ForEach(functionPage, id: \.1) { label, code in key(label, code) }
   180	                    }
   181	                }
   182	                .padding(.horizontal, 12)
   183	            }
   184	            ScrollView(.horizontal, showsIndicators: false) {
   185	                HStack(spacing: 6) {
   186	                    ForEach(shortcuts, id: \.0) { name, hint, code, m in
   187	                        Button {
   188	                            model.connection?.tap(code, modifiers: m.union(mods.consume()))
   189	                            UIImpactFeedbackGenerator(style: .light).impactOccurred()
   190	                        } label: {
   191	                            HStack(spacing: 6) {
   192	                                Text(name).font(Tok.sans(12.5, medium: true, fixed: true)).foregroundStyle(palette.head)
   193	                                Text(hint).font(Tok.sans(11, medium: true, fixed: true)).foregroundStyle(palette.quiet)
   194	                            }
   195	                            .padding(.horizontal, 11).frame(height: 32).glass()
   196	                        }
   197	                        .buttonStyle(.plain)
   198	                        .accessibilityLabel(name)
   199	                    }
   200	                }
   201	                .padding(.horizontal, 12)
   202	            }
   203	        }
   204	        .padding(.vertical, 6)
   205	        .frame(height: 116)
   206	    }
   207	
   208	    private func cap(_ label: String, active: Bool, wide: Bool = false, locked: Bool = false) -> some View {
   209	        Text(label).font(Tok.sans(14, medium: true, fixed: true))
   210	            .frame(minWidth: wide ? 52 : 38).frame(height: 34).padding(.horizontal, 4)
   211	            .foregroundStyle(active ? palette.onAccent : palette.head)
   212	            .background(RoundedRectangle(cornerRadius: Tok.corner).fill(active ? palette.accent : palette.cap))
   213	            .overlay(RoundedRectangle(cornerRadius: Tok.corner).stroke(locked ? palette.head : palette.capEdge, lineWidth: locked ? 2 : 1))
   214	    }
   215	
   216	    private func key(_ label: String, _ code: UInt16) -> some View {
   217	        Button {
   218	            model.connection?.tap(code, modifiers: mods.consume())
   219	            UIImpactFeedbackGenerator(style: .light).impactOccurred()
   220	        } label: { cap(label, active: false, wide: label.count > 2) }
   221	        .buttonStyle(.plain)
   222	        .accessibilityLabel(KeyCode.label(for: code))
   223	    }
   224	
   225	    private func modifier(_ glyph: String, _ m: ModifierKeys, _ name: String) -> some View {
   226	        let s = mods.state(m)
   227	        return Button { mods.tap(m) } label: { cap(glyph, active: s > 0, locked: s == 2) }
   228	            .buttonStyle(.plain)
   229	            .accessibilityLabel(name)
   230	            .accessibilityValue(s == 2 ? "Locked" : s == 1 ? "Next key" : "Off")
   231	    }
   232	}

 succeeded in 0ms:
   100	            let s = SCStream(filter: filter, configuration: config, delegate: self)
   101	            try s.addStreamOutput(self, type: .screen, sampleHandlerQueue: queue)
   102	            try queue.sync { try makeEncoder(size: size, quality: r.quality) }
   103	            stream = s
   104	            try await s.startCapture()
   105	        } else {
   106	            try await stream?.updateConfiguration(config)
   107	        }
   108	    }
   109	
   110	    static func outputSize(region: CGSize, request r: ScreenRequest) -> CGSize {
   111	        let cap: CGSize = switch r.quality {
   112	        case .saver: CGSize(width: 1280, height: 720)
   113	        case .sharp: CGSize(width: 2560, height: 1440)
   114	        case .balanced, .automatic: CGSize(width: 1920, height: 1080)
   115	        }
   116	        let maxW = min(CGFloat(max(r.maxWidth, 320)), cap.width), maxH = min(CGFloat(max(r.maxHeight, 240)), cap.height)
   117	        let aspect = region.width / max(region.height, 1)
   118	        var w = maxW, h = maxW / aspect
   119	        if h > maxH { h = maxH; w = maxH * aspect }
   120	        func even(_ v: CGFloat) -> CGFloat { CGFloat(Int(v) & ~1) }
   121	        return CGSize(width: max(even(w), 64), height: max(even(h), 64))
   122	    }
   123	
   124	    private func makeEncoder(size: CGSize, quality: ScreenRequest.Quality) throws {
   125	        if let e = encoder { VTCompressionSessionInvalidate(e) }
   126	        encoder = nil
   127	        outputSize = size
   128	        let spec: [CFString: Any] = [
   129	            kVTVideoEncoderSpecification_EnableLowLatencyRateControl: true,
   130	            kVTVideoEncoderSpecification_RequireHardwareAcceleratedVideoEncoder: true,
   131	        ]
   132	        for (c, type) in [(VideoFrame.Codec.hevc, kCMVideoCodecType_HEVC), (.h264, kCMVideoCodecType_H264)] {
   133	            var session: VTCompressionSession?
   134	            let status = VTCompressionSessionCreate(allocator: nil, width: Int32(size.width), height: Int32(size.height), codecType: type,
   135	                                                    encoderSpecification: spec as CFDictionary, imageBufferAttributes: nil,
   136	                                                    compressedDataAllocator: nil, outputCallback: nil, refcon: nil, compressionSessionOut: &session)
   137	            guard status == noErr, let s = session else { continue }
   138	            let bitrate: Int = switch quality {
   139	            case .saver: 3_000_000
   140	            case .sharp: 12_000_000
   141	            case .balanced, .automatic: 8_000_000
   142	            }
   143	            let props: [CFString: Any] = [
   144	                kVTCompressionPropertyKey_RealTime: true,
   145	                kVTCompressionPropertyKey_AllowFrameReordering: false,
   146	                kVTCompressionPropertyKey_ProfileLevel: c == .hevc ? kVTProfileLevel_HEVC_Main_AutoLevel : kVTProfileLevel_H264_High_AutoLevel,
   147	                kVTCompressionPropertyKey_AverageBitRate: bitrate,
   148	                kVTCompressionPropertyKey_ExpectedFrameRate: 60,
   149	                kVTCompressionPropertyKey_MaxKeyFrameInterval: 100_000,
   150	                kVTCompressionPropertyKey_ColorPrimaries: kCVImageBufferColorPrimaries_ITU_R_709_2,
   151	                kVTCompressionPropertyKey_TransferFunction: kCVImageBufferTransferFunction_ITU_R_709_2,
   152	                kVTCompressionPropertyKey_YCbCrMatrix: kCVImageBufferYCbCrMatrix_ITU_R_709_2,
   153	            ]
   154	            for (k, v) in props { VTSessionSetProperty(s, key: k, value: v as CFTypeRef) }
   155	            VTCompressionSessionPrepareToEncodeFrames(s)
   156	            encoder = s
   157	            codec = c
   158	            return
   159	        }
   160	        throw NSError(domain: "Ferry", code: 2, userInfo: [NSLocalizedDescriptionKey: "No hardware video encoder"])
   161	    }
   162	
   163	    // MARK: Frames
   164	
   165	    func stream(_ stream: SCStream, didOutputSampleBuffer sample: CMSampleBuffer, of type: SCStreamOutputType) {
   166	        guard type == .screen, !stopped, let encoder, sample.isValid,
   167	              let attachments = CMSampleBufferGetSampleAttachmentsArray(sample, createIfNecessary: false) as? [[SCStreamFrameInfo: Any]],
   168	              let info = attachments.first,
   169	              let statusRaw = info[.status] as? Int, SCFrameStatus(rawValue: statusRaw) == .complete,
   170	              let pixels = CMSampleBufferGetImageBuffer(sample) else { return }
   171	        // Drop before encoding when the phone has not shown the last two frames (stale ones expire after 1 s).
   172	        let now = ProcessInfo.processInfo.systemUptime
   173	        inFlight = inFlight.filter { now - $0.value < 1 }
   174	        if inFlight.count >= 2 { return }
   175	
   176	        let pts = CMSampleBufferGetPresentationTimeStamp(sample)
   177	        let captureNs = UInt64(max(0, CMTimeGetSeconds(pts)) * 1e9)
   178	        let cursor = cursorPosition()
   179	        let key = forceKeyframe
   180	        forceKeyframe = false
   181	        number &+= 1
   182	        let n = number
   183	        let frameRegion = region, display = displayID, size = outputSize, c = codec
   184	        inFlight[n] = now
   185	        let props: CFDictionary? = key ? [kVTEncodeFrameOptionKey_ForceKeyFrame: true] as CFDictionary : nil
   186	        VTCompressionSessionEncodeFrame(encoder, imageBuffer: pixels, presentationTimeStamp: pts, duration: .invalid,
   187	                                        frameProperties: props, infoFlagsOut: nil) { [weak self] status, _, encoded in
   188	            guard let self else { return }
   189	            guard status == noErr, let encoded, let frame = ScreenStreamer.frame(
   190	                from: encoded, number: n, codec: c, captureTime: captureNs, display: display, region: frameRegion,
   191	                size: size, cursor: cursor) else {
   192	                self.queue.async { self.inFlight[n] = nil; self.forceKeyframe = true }
   193	                return
   194	            }
   195	            self.send(frame)
   196	        }
   197	    }
   198	
   199	    func stream(_ stream: SCStream, didStopWithError error: Error) {
   200	        onError("The screen stopped: \(error.localizedDescription)")
   201	    }
   202	
   203	    private func cursorPosition() -> (Float, Float) {
   204	        let p = CGEvent(source: nil)?.location ?? .zero
   205	        guard displayBounds.contains(p) else { return (-1, -1) }

 succeeded in 0ms:
     1	import AppIntents
     2	import Network
     3	import FerryKit
     4	
     5	/// Siri, Shortcuts and the Action button (PRD INT-1). Each intent uses the app's live connection when there is
     6	/// one; otherwise it opens a one-shot control channel to the Mac's saved addresses within 4 s, sends one command,
     7	/// and closes. A one-shot never replaces this phone's session, never takes over and never holds input.
     8	enum OneShot {
     9	    @MainActor
    10	    static func run(_ command: Command) async throws -> ReplyValue {
    11	        let model = AppModel.shared
    12	        if let c = model.connection, c.state == .connected {
    13	            return try await c.run(command, timeout: 8)
    14	        }
    15	        guard let mac = model.connection?.mac ?? model.macs.first else {
    16	            throw CommandFailure(.failed, "Pair Ferry with a Mac first.")
    17	        }
    18	        return try await withThrowingTaskGroup(of: ReplyValue.self) { group in
    19	            group.addTask { try await OneShotClient(mac: mac, identity: model.identity).send(command) }
    20	            group.addTask {
    21	                try await Task.sleep(for: .seconds(command.isLongRunning ? 70 : 4))
    22	                throw CommandFailure(.timedOut, "The Mac did not answer. Is it awake and on this network?")
    23	            }
    24	            let first = try await group.next()!
    25	            group.cancelAll()
    26	            return first
    27	        }
    28	    }
    29	
    30	    static func say(_ value: ReplyValue) -> String {
    31	        switch value {
    32	        case .volume(let v): v.level.map { "Volume \(Int(($0 * 100).rounded()))." } ?? "This output has no volume control."
    33	        case .shortcutOutput(let s): s.isEmpty ? "Done." : String(s.prefix(300))
    34	        default: "Done."
    35	        }
    36	    }
    37	}
    38	
    39	extension Command {
    40	    var isLongRunning: Bool { if case .runShortcut = self { return true } else { return false } }
    41	}
    42	
    43	/// A single-command control connection.
    44	final class OneShotClient: @unchecked Sendable {
    45	    private let mac: PairedMac
    46	    private let identity: NoiseKeyPair
    47	
    48	    init(mac: PairedMac, identity: NoiseKeyPair) {
    49	        self.mac = mac
    50	        self.identity = identity
    51	    }
    52	
    53	    func send(_ command: Command) async throws -> ReplyValue {
    54	        guard let port = NWEndpoint.Port(rawValue: mac.port), let host = mac.addresses.first else {
    55	            throw CommandFailure(.failed, "No address for this Mac.")
    56	        }
    57	        let link = TCPLink(endpoint: .hostPort(host: NWEndpoint.Host(host), port: port))
    58	        let ch = try SecureChannel(link: link, side: .initiator(role: .control, remoteStatic: mac.publicKey),
    59	                                   localStatic: identity, handshakeTimeout: 3, label: "ferry.oneshot")
    60	        return try await withCheckedThrowingContinuation { (cont: CheckedContinuation<ReplyValue, Error>) in
    61	            let state = OneShotState(cont)
    62	            ch.start(.init(ready: { _ in
    63	                ch.send(.hello, json: Hello(role: .control, appVersion: DeviceInfo.appVersion, deviceName: DeviceInfo.name,
    64	                                            deviceModel: DeviceInfo.model, oneShot: true))
    65	            }))
    66	            ch.attach(frames: { frame in
    67	                switch frame.type {
    68	                case .welcome:
    69	                    ch.send(.command, json: CommandEnvelope(id: 1, command: command))
    70	                case .reply:
    71	                    if let r = try? WireJSON.decode(Reply.self, from: frame.payload) {
    72	                        switch r.result {
    73	                        case .success(let v): state.finish(.success(v))
    74	                        case .failure(let f): state.finish(.failure(f))
    75	                        }
    76	                        ch.send(Frame(.goodbye, (try? WireJSON.encode(Goodbye(.userStopped))) ?? Data()), thenClose: true)
    77	                    }
    78	                case .goodbye:
    79	                    let g = try? WireJSON.decode(Goodbye.self, from: frame.payload)
    80	                    state.finish(.failure(CommandFailure(.failed, g?.message.isEmpty == false ? g!.message : "The Mac closed the connection.")))
    81	                default:
    82	                    break
    83	                }
    84	            }, closed: { _ in
    85	                state.finish(.failure(CommandFailure(.failed, "Could not reach the Mac.")))
    86	            })
    87	        }
    88	    }
    89	}
    90	
    91	private final class OneShotState: @unchecked Sendable {
    92	    private let lock = NSLock()
    93	    private var cont: CheckedContinuation<ReplyValue, Error>?
    94	    init(_ c: CheckedContinuation<ReplyValue, Error>) { cont = c }
    95	    func finish(_ r: Result<ReplyValue, Error>) {
    96	        lock.lock()
    97	        let c = cont
    98	        cont = nil
    99	        lock.unlock()
   100	        c?.resume(with: r)
   101	    }
   102	}
   103	
   104	// MARK: Intents
   105	
   106	struct PlayPauseMacIntent: AppIntent {
   107	    static let title: LocalizedStringResource = "Play or pause on the Mac"
   108	    static let description = IntentDescription("Plays or pauses whatever is playing on your Mac.")
   109	    @MainActor func perform() async throws -> some IntentResult & ProvidesDialog {
   110	        _ = try await OneShot.run(.media(.playPause))
   111	        return .result(dialog: "Done.")
   112	    }
   113	}
   114	
   115	struct NextTrackMacIntent: AppIntent {
   116	    static let title: LocalizedStringResource = "Next track on the Mac"
   117	    @MainActor func perform() async throws -> some IntentResult & ProvidesDialog {
   118	        _ = try await OneShot.run(.media(.next))
   119	        return .result(dialog: "Done.")
   120	    }
   121	}
   122	
   123	struct MacVolumeUpIntent: AppIntent {
   124	    static let title: LocalizedStringResource = "Turn the Mac's volume up"
   125	    @MainActor func perform() async throws -> some IntentResult & ProvidesDialog {
   126	        let v = try await OneShot.run(.stepVolume(up: true))
   127	        return .result(dialog: "\(OneShot.say(v))")
   128	    }
   129	}
   130	
   131	struct MacVolumeDownIntent: AppIntent {
   132	    static let title: LocalizedStringResource = "Turn the Mac's volume down"
   133	    @MainActor func perform() async throws -> some IntentResult & ProvidesDialog {
   134	        let v = try await OneShot.run(.stepVolume(up: false))
   135	        return .result(dialog: "\(OneShot.say(v))")
   136	    }
   137	}
   138	
   139	struct MuteMacIntent: AppIntent {
   140	    static let title: LocalizedStringResource = "Mute or unmute the Mac"
   141	    @MainActor func perform() async throws -> some IntentResult & ProvidesDialog {
   142	        guard case .volume(let v) = try await OneShot.run(.getVolume), let muted = v.muted else {
   143	            return .result(dialog: "This output cannot be muted from the Mac.")
   144	        }
   145	        _ = try await OneShot.run(.setMuted(!muted))
   146	        return .result(dialog: muted ? "Unmuted." : "Muted.")
   147	    }
   148	}
   149	
   150	struct LockMacIntent: AppIntent {
   151	    static let title: LocalizedStringResource = "Lock the Mac"
   152	    @MainActor func perform() async throws -> some IntentResult & ProvidesDialog {
   153	        _ = try await OneShot.run(.power(.lock))
   154	        return .result(dialog: "The Mac is locked.")
   155	    }
   156	}
   157	
   158	struct MacDisplayOffIntent: AppIntent {
   159	    static let title: LocalizedStringResource = "Turn the Mac's display off"
   160	    @MainActor func perform() async throws -> some IntentResult & ProvidesDialog {
   161	        _ = try await OneShot.run(.power(.displayOff))
   162	        return .result(dialog: "The display is off.")
   163	    }
   164	}
   165	
   166	struct RunMacShortcutIntent: AppIntent {
   167	    static let title: LocalizedStringResource = "Run a shortcut on the Mac"
   168	    static let description = IntentDescription("Runs one of your Mac's shortcuts by name.")
   169	    static let authenticationPolicy: IntentAuthenticationPolicy = .requiresAuthentication
   170	
   171	    @Parameter(title: "Shortcut name") var name: String
   172	
   173	    @MainActor func perform() async throws -> some IntentResult & ProvidesDialog {
   174	        guard case .shortcuts(let list) = try await OneShot.run(.listShortcuts),
   175	              let match = list.first(where: { $0.name.localizedCaseInsensitiveCompare(name) == .orderedSame })
   176	                ?? list.first(where: { $0.name.localizedCaseInsensitiveContains(name) }) else {
   177	            return .result(dialog: "No shortcut called \(name) on the Mac.")
   178	        }
   179	        let out = try await OneShot.run(.runShortcut(id: match.id, input: nil))
   180	        return .result(dialog: "\(OneShot.say(out))")
   181	    }
   182	}
   183	
   184	enum FerryModeChoice: String, AppEnum {
   185	    case pad, screen, media, apps, layouts
   186	    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Ferry mode"
   187	    static let caseDisplayRepresentations: [FerryModeChoice: DisplayRepresentation] = [
   188	        .pad: "Pad", .screen: "Screen", .media: "Media", .apps: "Apps", .layouts: "Layouts",
   189	    ]
   190	}
   191	
   192	struct OpenFerryIntent: AppIntent {
   193	    static let title: LocalizedStringResource = "Open Ferry"
   194	    static let openAppWhenRun = true
   195	    @Parameter(title: "Mode", default: .pad) var mode: FerryModeChoice
   196	
   197	    @MainActor func perform() async throws -> some IntentResult {
   198	        AppModel.shared.mode = Mode(rawValue: mode.rawValue) ?? .pad
   199	        return .result()
   200	    }
   201	}
   202	
   203	struct FerryShortcuts: AppShortcutsProvider {
   204	    static var appShortcuts: [AppShortcut] {
   205	        AppShortcut(intent: PlayPauseMacIntent(), phrases: ["Play or pause my Mac with \(.applicationName)", "Pause my Mac with \(.applicationName)"],
   206	                    shortTitle: "Play or pause", systemImageName: "playpause")
   207	        AppShortcut(intent: MacVolumeUpIntent(), phrases: ["Turn my Mac up with \(.applicationName)"], shortTitle: "Volume up", systemImageName: "speaker.plus")
   208	        AppShortcut(intent: MacVolumeDownIntent(), phrases: ["Turn my Mac down with \(.applicationName)"], shortTitle: "Volume down", systemImageName: "speaker.minus")
   209	        AppShortcut(intent: LockMacIntent(), phrases: ["Lock my Mac with \(.applicationName)"], shortTitle: "Lock the Mac", systemImageName: "lock")
   210	        AppShortcut(intent: MacDisplayOffIntent(), phrases: ["Turn off my Mac's screen with \(.applicationName)"], shortTitle: "Display off", systemImageName: "display")
   211	        AppShortcut(intent: OpenFerryIntent(), phrases: ["Open \(.applicationName)"], shortTitle: "Open Ferry", systemImageName: "rectangle.and.hand.point.up.left")
   212	    }
   213	}
     1	import AVFoundation
     2	import SwiftUI
     3	import UIKit
     4	import FerryKit
     5	
     6	/// The Mac's screen (PRD 6.5): picture above a trackpad on iPhone portrait, full screen sideways,
     7	/// Touch mode to tap exactly where you point.
     8	struct ScreenView: View {
     9	    @Environment(AppModel.self) private var model
    10	    @Environment(\.palette) private var palette
    11	    @Environment(\.verticalSizeClass) private var vSize
    12	    @State private var session = ScreenSession()
    13	    @State private var touchMode = UIDevice.current.userInterfaceIdiom == .pad
    14	    @State private var quality: ScreenRequest.Quality = .automatic
    15	
    16	    var body: some View {
    17	        let landscape = vSize == .compact
    18	        VStack(spacing: 8) {
    19	            picture(landscape: landscape)
    20	            if !landscape {
    21	                HStack(spacing: 8) {
    22	                    Picker("Mode", selection: $touchMode) {
    23	                        Text("Trackpad").tag(false)
    24	                        Text("Touch").tag(true)
    25	                    }
    26	                    .pickerStyle(.segmented).frame(width: 190)
    27	                    Spacer()
    28	                    Menu {
    29	                        Picker("Quality", selection: $quality) {
    30	                            Text("Automatic").tag(ScreenRequest.Quality.automatic)
    31	                            Text("Saver").tag(ScreenRequest.Quality.saver)
    32	                            Text("Balanced").tag(ScreenRequest.Quality.balanced)
    33	                            Text("Sharp").tag(ScreenRequest.Quality.sharp)
    34	                        }
    35	                    } label: {
    36	                        Text(statusText).font(Tok.sans(12.5)).foregroundStyle(palette.text)
    37	                    }
    38	                }
    39	                if !touchMode {
    40	                    ZStack {
    41	                        TrackpadRepresentable(onFirstUse: {})
    42	                        if session.zoom > 1.01 {
    43	                            Text("Glide to move the pointer. The zoomed picture follows it.")
    44	                                .font(Tok.sans(12.5)).foregroundStyle(palette.text.opacity(0.7)).allowsHitTesting(false)
    45	                        }
    46	                    }
    47	                    if model.settings.clickButtons { ClickButtons().frame(height: 58) }
    48	                } else {
    49	                    Text("Tap to click. Hold to right click. Drag to drag. Two fingers scroll. Pinch the picture to zoom.")
    50	                        .font(Tok.sans(13)).foregroundStyle(palette.text).frame(maxWidth: .infinity, alignment: .leading)
    51	                    Spacer()
    52	                }
    53	            }
    54	        }
    55	        .onAppear { model.screen = session; begin() }
    56	        .onDisappear {
    57	            session.stop()
    58	            if model.screen === session { model.screen = nil }
    59	            UIApplication.shared.isIdleTimerDisabled = false
    60	        }
    61	        .onChange(of: quality) { _, _ in session.stop(); begin() }
    62	        .onChange(of: model.connection?.state) { _, s in if s == .connected, session.state == .idle { begin() } }
    63	    }
    64	
    65	    private var statusText: String {
    66	        switch session.state {
    67	        case .streaming:
    68	            let q = quality == .automatic ? "Auto" : quality.rawValue.capitalized
    69	            // Latency against the moment the Mac itself shows the frame: at or below zero the phone keeps up with it.
    70	            let lag = session.latencyMs.map { $0 <= 2 ? " · in step" : " · \(Int($0)) ms behind" } ?? ""
    71	            return "\(q) · \(Int(session.fps.rounded())) fps" + lag
    72	        case .starting: return "Starting"
    73	        case .failed: return "Stopped"
    74	        case .idle: return ""
    75	        }
    76	    }
    77	
    78	    private func begin() {
    79	        guard let c = model.connection, c.state == .connected else { return }
    80	        let px = UIScreen.main.nativeBounds.size
    81	        UIApplication.shared.isIdleTimerDisabled = true
    82	        session.start(connection: c, maxPixels: CGSize(width: max(px.width, px.height), height: min(px.width, px.height)), quality: quality)
    83	    }
    84	
    85	    @ViewBuilder private func picture(landscape: Bool) -> some View {
    86	        ZStack(alignment: .topTrailing) {
    87	            Rectangle().fill(Tok.ink2)
    88	            VideoLayerView(layer: session.layer, session: session, touchMode: touchMode || landscape)
    89	            if landscape && !touchMode {
    90	                TrackpadRepresentable(onFirstUse: {})
    91	            }
    92	            switch session.state {
    93	            case .starting:
    94	                WeaveIndicator(color: Tok.paper, lineWidth: 2).frame(width: 64).frame(maxWidth: .infinity, maxHeight: .infinity)
    95	            case .failed(let why):
    96	                VStack(spacing: 12) {
    97	                    Text(why).font(Tok.sans(14)).foregroundStyle(Tok.paper).multilineTextAlignment(.center)
    98	                    Button("Try again") { begin() }.buttonStyle(LoomButtonStyle(kind: .line, height: 40)).environment(\.palette, .night).frame(width: 160)
    99	                }
   100	                .padding(20).frame(maxWidth: .infinity, maxHeight: .infinity)
   101	            default:
   102	                EmptyView()
   103	            }
   104	            HStack(spacing: 0) {
   105	                zoomButton("minus.magnifyingglass", "Zoom out") { session.setZoom(session.zoom / 1.5) }
   106	                if session.zoom > 1.01 {
   107	                    Text(String(format: "%.1f×", session.zoom)).font(Tok.sans(12.5, medium: true, fixed: true)).foregroundStyle(palette.head).padding(.horizontal, 6)
   108	                }
   109	                zoomButton("plus.magnifyingglass", "Zoom in") { session.setZoom(session.zoom * 1.5) }
   110	            }
   111	            .glass().padding(8)
   112	        }
   113	        .aspectRatio(landscape ? nil : session.frameSize.width / max(session.frameSize.height, 1), contentMode: .fit)
   114	        .clipShape(RoundedRectangle(cornerRadius: Tok.corner))
   115	        .overlay(RoundedRectangle(cornerRadius: Tok.corner).stroke(palette.line))
   116	        .accessibilityElement(children: .contain)
   117	        .accessibilityLabel("The Mac's screen")
   118	    }
   119	
   120	    private func zoomButton(_ icon: String, _ label: String, _ action: @escaping () -> Void) -> some View {
   121	        Button(action: action) { Icon(name: icon, size: 16).foregroundStyle(palette.head).frame(width: 34, height: 32) }
   122	            .buttonStyle(.plain).accessibilityLabel(label)
   123	    }
   124	}
   125	
   126	/// Hosts the display layer and, in Touch mode, turns touches into absolute pointer input.
   127	struct VideoLayerView: UIViewRepresentable {
   128	    let layer: AVSampleBufferDisplayLayer
   129	    let session: ScreenSession
   130	    let touchMode: Bool
   131	
   132	    func makeUIView(context: Context) -> VideoTouchView {
   133	        let v = VideoTouchView()
   134	        v.attach(layer)
   135	        v.session = session
   136	        return v
   137	    }
   138	
   139	    func updateUIView(_ v: VideoTouchView, context: Context) {
   140	        v.touchMode = touchMode
   141	        v.isUserInteractionEnabled = true
   142	    }
   143	}
   144	
   145	final class VideoTouchView: UIView {
   146	    weak var session: ScreenSession?
   147	    var touchMode = false
   148	    private weak var videoLayer: AVSampleBufferDisplayLayer?
   149	    private var active: [UITouch: CGPoint] = [:]
   150	    private var start: CGPoint = .zero
   151	    private var startTime: TimeInterval = 0
   152	    private var dragging = false
   153	    private var scrolling = false
   154	    private var longTimer: Timer?
   155	    private var longFired = false
   156	    private var pinchBase: Double = 1
   157	
   158	    func attach(_ l: AVSampleBufferDisplayLayer) {
   159	        layer.addSublayer(l)
   160	        videoLayer = l
   161	        isMultipleTouchEnabled = true
   162	        let pinch = UIPinchGestureRecognizer(target: self, action: #selector(pinched(_:)))
   163	        pinch.cancelsTouchesInView = false
   164	        addGestureRecognizer(pinch)
   165	    }
   166	
   167	    override func layoutSubviews() {
   168	        super.layoutSubviews()
   169	        CATransaction.begin()
   170	        CATransaction.setDisableActions(true)
   171	        videoLayer?.frame = bounds
   172	        CATransaction.commit()
   173	    }
   174	
   175	    @objc private func pinched(_ g: UIPinchGestureRecognizer) {
   176	        guard let s = session else { return }
   177	        if g.state == .began { pinchBase = s.zoom }
   178	        if g.state == .changed || g.state == .ended { s.setZoom(pinchBase * Double(g.scale)) }
   179	    }
   180	
   181	    private var connection: MacConnection? { AppModel.shared.connection }
   182	
   183	    /// The rectangle the video occupies inside the view (aspect fit).
   184	    private var videoRect: CGRect {
   185	        guard let s = session else { return bounds }
   186	        return AVMakeRect(aspectRatio: s.frameSize, insideRect: bounds)
   187	    }
   188	
   189	    private func displayPoint(_ p: CGPoint) -> CGPoint? {
   190	        guard let s = session else { return nil }
   191	        let r = videoRect
   192	        guard r.width > 0, r.height > 0 else { return nil }
   193	        let u = CGPoint(x: min(max((p.x - r.minX) / r.width, 0), 1), y: min(max((p.y - r.minY) / r.height, 0), 1))
   194	        return s.displayPoint(fromPicture: u)
   195	    }
   196	
   197	    private func moveTo(_ p: CGPoint) {
   198	        guard let s = session, let d = displayPoint(p) else { return }
   199	        connection?.send(.moveTo(display: s.display, x: Float(d.x), y: Float(d.y)))
   200	    }
   201	
   202	    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
   203	        guard touchMode else { return }
   204	        for t in touches { active[t] = t.location(in: self) }
   205	        if active.count == 1, let p = active.values.first {
   206	            start = p
   207	            startTime = event?.timestamp ?? CACurrentMediaTime()
   208	            dragging = false
   209	            scrolling = false
   210	            longFired = false
   211	            longTimer?.invalidate()
   212	            longTimer = Timer.scheduledTimer(withTimeInterval: 0.45, repeats: false) { [weak self] _ in
   213	                MainActor.assumeIsolated {
   214	                    guard let self, !self.dragging, !self.scrolling, self.active.count == 1 else { return }
   215	                    self.longFired = true
   216	                    self.moveTo(self.start)
   217	                    self.connection?.send(.button(.right, down: true, modifiers: []))
   218	                    self.connection?.send(.button(.right, down: false, modifiers: []))
   219	                    UIImpactFeedbackGenerator(style: .medium).impactOccurred()
   220	                }
   221	            }
   222	        } else if active.count == 2 {
   223	            longTimer?.invalidate()
   224	            scrolling = true
   225	        }
   226	    }
   227	
   228	    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
   229	        guard touchMode else { return }
   230	        let before = centroid()
   231	        for t in touches { active[t] = t.location(in: self) }
   232	        let after = centroid()
   233	        if scrolling, active.count == 2 {
   234	            connection?.send(.scroll(dx: Float(after.x - before.x) * 1.5, dy: Float(after.y - before.y) * 1.5,
   235	                                     phase: dragging ? .changed : .began, momentum: .none))
   236	            dragging = true
   237	            return
   238	        }
   239	        guard active.count == 1, let p = touches.first?.location(in: self) else { return }
   240	        if !dragging, hypot(p.x - start.x, p.y - start.y) > 8, !longFired {
   241	            dragging = true
   242	            longTimer?.invalidate()
   243	            moveTo(start)
   244	            connection?.send(.button(.left, down: true, modifiers: StickyModifiers.shared.consume()))
   245	        }
   246	        if dragging { moveTo(p) }
   247	    }
   248	
   249	    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) { finish(touches, cancelled: false) }
   250	    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) { finish(touches, cancelled: true) }
   251	
   252	    private func finish(_ touches: Set<UITouch>, cancelled: Bool) {
   253	        guard touchMode else { return }
   254	        for t in touches { active[t] = nil }
   255	        guard active.isEmpty else { return }
   256	        longTimer?.invalidate()
   257	        if scrolling {
   258	            if dragging { connection?.send(.scroll(dx: 0, dy: 0, phase: .ended, momentum: .none)) }
   259	        } else if dragging {
   260	            connection?.send(.button(.left, down: false, modifiers: []))
   261	        } else if !longFired, !cancelled {
   262	            moveTo(start)
   263	            let m = StickyModifiers.shared.consume()
   264	            connection?.send(.button(.left, down: true, modifiers: m))
   265	            connection?.send(.button(.left, down: false, modifiers: m))
   266	            UIImpactFeedbackGenerator(style: .light).impactOccurred()
   267	        }
   268	        dragging = false
   269	        scrolling = false
   270	    }
   271	
   272	    private func centroid() -> CGPoint {
   273	        guard !active.isEmpty else { return .zero }
   274	        let s = active.values.reduce(CGPoint.zero) { CGPoint(x: $0.x + $1.x, y: $0.y + $1.y) }
   275	        return CGPoint(x: s.x / CGFloat(active.count), y: s.y / CGFloat(active.count))
   276	    }
   277	}

exec
/bin/zsh -lc 'nl -ba FerryHost/Focus/FocusWatcher.swift; nl -ba FerryHost/Apps/Apps.swift; nl -ba FerryHost/Media/Audio.swift' in /Users/hatim/Desktop/ferry
 succeeded in 0ms:
     1	import AppKit
     2	import ApplicationServices
     3	import FerryKit
     4	
     5	/// Watches which app is in front and which text field has focus, through Accessibility (PRD KEY-4, HOST-8).
     6	///
     7	/// One observer per front app, recreated on every switch with an immediate query; focus must be stable for
     8	/// 250 ms before the phone hears about it; calls time out; secure fields are never reported.
     9	@MainActor
    10	final class FocusWatcher {
    11	    var onFrontApp: ((String, String) -> Void)?
    12	    var onFocus: ((FocusedField?) -> Void)?
    13	    /// The caret or selection moved for a reason other than Ferry's own typing: end the typing epoch.
    14	    var onSelectionMoved: (() -> Void)?
    15	    /// When Ferry last typed, so its own caret moves are not mistaken for someone else's.
    16	    var lastTyping: () -> TimeInterval = { 0 }
    17	
    18	    private var observer: AXObserver?
    19	    private var app: AXUIElement?
    20	    private var pid: pid_t = 0
    21	    private var focused: AXUIElement?
    22	    private var reported: String?
    23	    private var pending: DispatchWorkItem?
    24	    private var token: NSObjectProtocol?
    25	
    26	    static let textRoles: Set<String> = ["AXTextField", "AXTextArea", "AXComboBox", "AXSearchField"]
    27	
    28	    func start() {
    29	        token = NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main) { note in
    30	            let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
    31	            MainActor.assumeIsolated { self.frontAppChanged(app) }
    32	        }
    33	        frontAppChanged(NSWorkspace.shared.frontmostApplication)
    34	    }
    35	
    36	    private func frontAppChanged(_ running: NSRunningApplication?) {
    37	        guard let running, running.processIdentifier != ProcessInfo.processInfo.processIdentifier else { return }
    38	        onFrontApp?(running.bundleIdentifier ?? "", running.localizedName ?? "")
    39	        attach(to: running)
    40	    }
    41	
    42	    private func attach(to running: NSRunningApplication) {
    43	        if let observer { CFRunLoopRemoveSource(CFRunLoopGetMain(), AXObserverGetRunLoopSource(observer), .defaultMode) }
    44	        observer = nil
    45	        focused = nil
    46	        pid = running.processIdentifier
    47	        let appElement = AXUIElementCreateApplication(pid)
    48	        AXUIElementSetMessagingTimeout(appElement, 0.25)
    49	        // Chromium and Electron build their accessibility tree only when asked.
    50	        AXUIElementSetAttributeValue(appElement, "AXManualAccessibility" as CFString, kCFBooleanTrue)
    51	        app = appElement
    52	        var obs: AXObserver?
    53	        let refcon = Unmanaged.passUnretained(self).toOpaque()
    54	        guard AXObserverCreate(pid, { _, element, notification, refcon in
    55	            guard let refcon else { return }
    56	            let watcher = Unmanaged<FocusWatcher>.fromOpaque(refcon).takeUnretainedValue()
    57	            let name = notification as String
    58	            MainActor.assumeIsolated { watcher.notified(name, element) }
    59	        }, &obs) == .success, let obs else {
    60	            schedule(nil)
    61	            return
    62	        }
    63	        observer = obs
    64	        AXObserverAddNotification(obs, appElement, kAXFocusedUIElementChangedNotification as CFString, refcon)
    65	        AXObserverAddNotification(obs, appElement, kAXSelectedTextChangedNotification as CFString, refcon)
    66	        CFRunLoopAddSource(CFRunLoopGetMain(), AXObserverGetRunLoopSource(obs), .defaultMode)
    67	        queryFocus()
    68	    }
    69	
    70	    private func notified(_ name: String, _ element: AXUIElement) {
    71	        if name == kAXFocusedUIElementChangedNotification as String {
    72	            queryFocus()
    73	        } else if name == kAXSelectedTextChangedNotification as String {
    74	            if ProcessInfo.processInfo.systemUptime - lastTyping() > 0.35 { onSelectionMoved?() }
    75	        }
    76	    }
    77	
    78	    private func queryFocus() {
    79	        guard let app else { return }
    80	        var value: CFTypeRef?
    81	        let err = AXUIElementCopyAttributeValue(app, kAXFocusedUIElementAttribute as CFString, &value)
    82	        guard err == .success, let v = value, CFGetTypeID(v) == AXUIElementGetTypeID() else {
    83	            focused = nil
    84	            schedule(nil)
    85	            return
    86	        }
    87	        let element = v as! AXUIElement
    88	        focused = element
    89	        schedule(describe(element))
    90	    }
    91	
    92	    /// A text-capable, non-secure element, or nil.
    93	    private func describe(_ e: AXUIElement) -> FocusedField? {
    94	        let role = string(e, kAXRoleAttribute) ?? ""
    95	        let subrole = string(e, kAXSubroleAttribute) ?? ""
    96	        if subrole == "AXSecureTextField" || role == "AXSecureTextField" { return nil }
    97	        var isText = FocusWatcher.textRoles.contains(role) || FocusWatcher.textRoles.contains(subrole)
    98	        if !isText {
    99	            // Editable web content and custom editors: a settable value with a selection.
   100	            var settable: DarwinBoolean = false
   101	            var range: CFTypeRef?
   102	            if AXUIElementIsAttributeSettable(e, kAXValueAttribute as CFString, &settable) == .success, settable.boolValue,
   103	               AXUIElementCopyAttributeValue(e, kAXSelectedTextRangeAttribute as CFString, &range) == .success {
   104	                isText = true
   105	            }
   106	        }
   107	        guard isText else { return nil }
   108	        let label = string(e, kAXPlaceholderValueAttribute) ?? string(e, kAXDescriptionAttribute)
   109	            ?? string(e, kAXTitleAttribute) ?? string(e, kAXRoleDescriptionAttribute) ?? "text field"
   110	        let running = NSRunningApplication(processIdentifier: pid)
   111	        return FocusedField(id: "\(pid):\(CFHash(e)):\(role)", appName: running?.localizedName ?? "",
   112	                            appBundleID: running?.bundleIdentifier ?? "", label: String(label.prefix(40)))
   113	    }
   114	
   115	    private func string(_ e: AXUIElement, _ attr: String) -> String? {
   116	        var v: CFTypeRef?
   117	        guard AXUIElementCopyAttributeValue(e, attr as CFString, &v) == .success, let s = v as? String, !s.isEmpty else { return nil }
   118	        return s
   119	    }
   120	
   121	    /// Reports only after focus has held still for 250 ms.
   122	    private func schedule(_ field: FocusedField?) {
   123	        pending?.cancel()
   124	        let w = DispatchWorkItem { [weak self] in
   125	            MainActor.assumeIsolated {
   126	                guard let self, field?.id != self.reported else { return }
   127	                self.reported = field?.id
   128	                self.onFocus?(field)
   129	            }
   130	        }
   131	        pending = w
   132	        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25, execute: w)
   133	    }
   134	
   135	    var current: FocusedField? { focused.flatMap(describe) }
   136	}
     1	import AppKit
     2	import FerryKit
     3	
     4	/// Running and installed apps (PRD APP-1, APP-2). Call from the main thread.
     5	enum Apps {
     6	    @MainActor static func running() -> [RunningApp] {
     7	        let front = NSWorkspace.shared.frontmostApplication?.bundleIdentifier
     8	        let windows = windowCounts()
     9	        return NSWorkspace.shared.runningApplications
    10	            .filter { $0.activationPolicy == .regular && $0.bundleIdentifier != nil }
    11	            .map { app in
    12	                RunningApp(bundleID: app.bundleIdentifier!, name: app.localizedName ?? app.bundleIdentifier!,
    13	                           isFrontmost: app.bundleIdentifier == front, isHidden: app.isHidden,
    14	                           windowCount: windows[app.processIdentifier] ?? 0)
    15	            }
    16	            .sorted { ($0.isFrontmost ? 0 : 1, $0.name) < ($1.isFrontmost ? 0 : 1, $1.name) }
    17	    }
    18	
    19	    /// On-screen window counts per process, from the window list (no Screen Recording needed for counts).
    20	    private static func windowCounts() -> [pid_t: Int] {
    21	        guard let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] else { return [:] }
    22	        var out: [pid_t: Int] = [:]
    23	        for w in list where (w[kCGWindowLayer as String] as? Int) == 0 {
    24	            if let pid = w[kCGWindowOwnerPID as String] as? pid_t { out[pid, default: 0] += 1 }
    25	        }
    26	        return out
    27	    }
    28	
    29	    static func installed() -> [InstalledApp] {
    30	        let fm = FileManager.default
    31	        let roots = ["/Applications", "/System/Applications", "/System/Applications/Utilities",
    32	                     NSHomeDirectory() + "/Applications", "/Applications/Utilities"]
    33	        var seen = Set<String>()
    34	        var out: [InstalledApp] = []
    35	        for root in roots {
    36	            guard let items = try? fm.contentsOfDirectory(atPath: root) else { continue }
    37	            for item in items where item.hasSuffix(".app") {
    38	                let path = root + "/" + item
    39	                guard let bundle = Bundle(path: path), let id = bundle.bundleIdentifier, !seen.contains(id) else { continue }
    40	                seen.insert(id)
    41	                let name = (bundle.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String)
    42	                    ?? (bundle.object(forInfoDictionaryKey: "CFBundleName") as? String)
    43	                    ?? String(item.dropLast(4))
    44	                out.append(InstalledApp(bundleID: id, name: name))
    45	            }
    46	        }
    47	        return out.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    48	    }
    49	
    50	    @MainActor private static func app(_ id: String) -> NSRunningApplication? {
    51	        NSRunningApplication.runningApplications(withBundleIdentifier: id).first
    52	    }
    53	
    54	    @MainActor static func activate(_ id: String) -> Bool {
    55	        guard let a = app(id) else { return false }
    56	        a.unhide()
    57	        return a.activate()
    58	    }
    59	
    60	    @MainActor static func hide(_ id: String) -> Bool { app(id)?.hide() ?? false }
    61	
    62	    @MainActor static func quit(_ id: String, force: Bool) -> Bool {
    63	        guard let a = app(id) else { return false }
    64	        return force ? a.forceTerminate() : a.terminate()
    65	    }
    66	
    67	    static func launch(_ id: String, done: @escaping @Sendable (Bool) -> Void) {
    68	        guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: id) else { done(false); return }
    69	        let config = NSWorkspace.OpenConfiguration()
    70	        config.activates = true
    71	        NSWorkspace.shared.openApplication(at: url, configuration: config) { app, error in done(app != nil && error == nil) }
    72	    }
    73	
    74	    @MainActor static func icon(_ id: String, size: Int) -> Data? {
    75	        guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: id) else { return nil }
    76	        let image = NSWorkspace.shared.icon(forFile: url.path)
    77	        let px = size * 2
    78	        guard let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: px, pixelsHigh: px, bitsPerSample: 8,
    79	                                         samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
    80	                                         bytesPerRow: 0, bitsPerPixel: 0) else { return nil }
    81	        NSGraphicsContext.saveGraphicsState()
    82	        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    83	        image.draw(in: NSRect(x: 0, y: 0, width: px, height: px))
    84	        NSGraphicsContext.restoreGraphicsState()
    85	        return rep.representation(using: .png, properties: [:])
    86	    }
    87	}
    88	
    89	/// The phone's clipboard to the Mac and back (PRD CLIP-1, CLIP-2). Call from the main thread.
    90	enum Clipboard {
    91	    @MainActor static func write(_ item: ClipboardItem) {
    92	        let pb = NSPasteboard.general
    93	        pb.clearContents()
    94	        switch item {
    95	        case .text(let s): pb.setString(s, forType: .string)
    96	        case .url(let s):
    97	            pb.setString(s, forType: .URL)
    98	            pb.setString(s, forType: .string)
    99	        case .png(let d): pb.setData(d, forType: .png)
   100	        }
   101	    }
   102	
   103	    /// Everything here fits one control reply (256 KB as JSON): text is capped and images are scaled down.
   104	    static let maxImageBytes = 170_000
   105	
   106	    @MainActor static func read() -> ClipboardItem? {
   107	        let pb = NSPasteboard.general
   108	        if let s = pb.string(forType: .URL), s.count < 8192 { return .url(s) }
   109	        if let s = pb.string(forType: .string) { return .text(String(s.prefix(60_000))) }
   110	        if let image = NSImage(pasteboard: pb), let fitted = fit(image) { return .png(fitted) }
   111	        return nil
   112	    }
   113	
   114	    /// PNG if it is small enough, else a JPEG scaled down until it fits.
   115	    @MainActor static func fit(_ image: NSImage) -> Data? {
   116	        guard let cg = image.cgImage(forProposedRect: nil, context: nil, hints: nil) else { return nil }
   117	        var rep = NSBitmapImageRep(cgImage: cg)
   118	        if let png = rep.representation(using: .png, properties: [:]), png.count <= maxImageBytes { return png }
   119	        var side = CGFloat(max(cg.width, cg.height))
   120	        while side > 64 {
   121	            side = min(side * 0.75, 1600)
   122	            let scale = side / CGFloat(max(cg.width, cg.height))
   123	            let w = max(1, Int(CGFloat(cg.width) * scale)), h = max(1, Int(CGFloat(cg.height) * scale))
   124	            guard let ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0,
   125	                                      space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
   126	            ctx.interpolationQuality = .high
   127	            ctx.draw(cg, in: CGRect(x: 0, y: 0, width: w, height: h))
   128	            guard let small = ctx.makeImage() else { return nil }
   129	            rep = NSBitmapImageRep(cgImage: small)
   130	            if let jpg = rep.representation(using: .jpeg, properties: [.compressionFactor: 0.8]), jpg.count <= maxImageBytes { return jpg }
   131	        }
   132	        return nil
   133	    }
   134	}
   135	
   136	/// Now Playing for Music and Spotify through their scripting support (PRD MED-5).
   137	enum NowPlayingReader {
   138	    static func read() -> NowPlaying? {
   139	        for (bundle, name) in [("com.spotify.client", "Spotify"), ("com.apple.Music", "Music")] {
   140	            guard !NSRunningApplication.runningApplications(withBundleIdentifier: bundle).isEmpty else { continue }
   141	            let src = """
   142	            tell application "\(name)"
   143	              if player state is playing or player state is paused then
   144	                return (name of current track) & "\\n" & (artist of current track) & "\\n" & (player state as string)
   145	              end if
   146	            end tell
   147	            """
   148	            var error: NSDictionary?
   149	            guard let out = NSAppleScript(source: src)?.executeAndReturnError(&error).stringValue, error == nil else { continue }
   150	            let parts = out.components(separatedBy: "\n")
   151	            guard parts.count >= 3 else { continue }
   152	            return NowPlaying(app: name, title: parts[0], artist: parts[1], isPlaying: parts[2] == "playing", artwork: nil)
   153	        }
   154	        return nil
   155	    }
   156	}
     1	import CoreAudio
     2	import Foundation
     3	import FerryKit
     4	
     5	/// Output volume and devices through Core Audio, after checking what each device exposes (PRD MED-2, MED-4).
     6	enum Audio {
     7	    static func defaultOutput() -> AudioDeviceID? {
     8	        var id = AudioDeviceID(0)
     9	        var size = UInt32(MemoryLayout<AudioDeviceID>.size)
    10	        var addr = AudioObjectPropertyAddress(mSelector: kAudioHardwarePropertyDefaultOutputDevice,
    11	                                              mScope: kAudioObjectPropertyScopeGlobal, mElement: kAudioObjectPropertyElementMain)
    12	        guard AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject), &addr, 0, nil, &size, &id) == noErr, id != 0 else { return nil }
    13	        return id
    14	    }
    15	
    16	    static func name(_ id: AudioDeviceID) -> String {
    17	        var name: Unmanaged<CFString>?
    18	        var size = UInt32(MemoryLayout<Unmanaged<CFString>?>.size)
    19	        var addr = AudioObjectPropertyAddress(mSelector: kAudioObjectPropertyName, mScope: kAudioObjectPropertyScopeGlobal,
    20	                                              mElement: kAudioObjectPropertyElementMain)
    21	        guard AudioObjectGetPropertyData(id, &addr, 0, nil, &size, &name) == noErr, let n = name else { return "Output" }
    22	        return n.takeRetainedValue() as String
    23	    }
    24	
    25	    /// The elements that carry volume on this device: the main element, else channels 1 and 2.
    26	    private static func volumeElements(_ id: AudioDeviceID) -> [AudioObjectPropertyElement] {
    27	        if settable(id, kAudioDevicePropertyVolumeScalar, kAudioObjectPropertyElementMain) { return [kAudioObjectPropertyElementMain] }
    28	        let channels = [AudioObjectPropertyElement(1), AudioObjectPropertyElement(2)].filter { settable(id, kAudioDevicePropertyVolumeScalar, $0) }
    29	        return channels
    30	    }
    31	
    32	    private static func settable(_ id: AudioDeviceID, _ selector: AudioObjectPropertySelector, _ element: AudioObjectPropertyElement) -> Bool {
    33	        var addr = AudioObjectPropertyAddress(mSelector: selector, mScope: kAudioDevicePropertyScopeOutput, mElement: element)
    34	        guard AudioObjectHasProperty(id, &addr) else { return false }
    35	        var s: DarwinBoolean = false
    36	        return AudioObjectIsPropertySettable(id, &addr, &s) == noErr && s.boolValue
    37	    }
    38	
    39	    private static func getFloat(_ id: AudioDeviceID, _ selector: AudioObjectPropertySelector, _ element: AudioObjectPropertyElement) -> Float? {
    40	        var v = Float32(0)
    41	        var size = UInt32(MemoryLayout<Float32>.size)
    42	        var addr = AudioObjectPropertyAddress(mSelector: selector, mScope: kAudioDevicePropertyScopeOutput, mElement: element)
    43	        guard AudioObjectGetPropertyData(id, &addr, 0, nil, &size, &v) == noErr else { return nil }
    44	        return v
    45	    }
    46	
    47	    static func currentVolume() -> VolumeState {
    48	        guard let id = defaultOutput() else { return VolumeState(level: nil, muted: nil, deviceName: "No output") }
    49	        let elements = volumeElements(id)
    50	        let levels = elements.compactMap { getFloat(id, kAudioDevicePropertyVolumeScalar, $0) }
    51	        let level = levels.isEmpty ? nil : levels.reduce(0, +) / Float(levels.count)
    52	        var muted: Bool?
    53	        if settable(id, kAudioDevicePropertyMute, kAudioObjectPropertyElementMain) {
    54	            var m = UInt32(0)
    55	            var size = UInt32(MemoryLayout<UInt32>.size)
    56	            var addr = AudioObjectPropertyAddress(mSelector: kAudioDevicePropertyMute, mScope: kAudioDevicePropertyScopeOutput,
    57	                                                  mElement: kAudioObjectPropertyElementMain)
    58	            if AudioObjectGetPropertyData(id, &addr, 0, nil, &size, &m) == noErr { muted = m != 0 }
    59	        }
    60	        return VolumeState(level: level, muted: muted, deviceName: name(id))
    61	    }
    62	
    63	    /// Sets the output level 0...1 on every volume element; fails when the device has none.
    64	    static func setVolume(_ level: Float) -> Bool {
    65	        guard let id = defaultOutput() else { return false }
    66	        let elements = volumeElements(id)
    67	        guard !elements.isEmpty else { return false }
    68	        var v = Float32(min(max(level, 0), 1))
    69	        for e in elements {
    70	            var addr = AudioObjectPropertyAddress(mSelector: kAudioDevicePropertyVolumeScalar, mScope: kAudioDevicePropertyScopeOutput, mElement: e)
    71	            AudioObjectSetPropertyData(id, &addr, 0, nil, UInt32(MemoryLayout<Float32>.size), &v)
    72	        }
    73	        if v > 0, currentVolume().muted == true { _ = setMuted(false) }
    74	        return true
    75	    }
    76	
    77	    static func setMuted(_ muted: Bool) -> Bool {
    78	        guard let id = defaultOutput(), settable(id, kAudioDevicePropertyMute, kAudioObjectPropertyElementMain) else { return false }
    79	        var m = UInt32(muted ? 1 : 0)
    80	        var addr = AudioObjectPropertyAddress(mSelector: kAudioDevicePropertyMute, mScope: kAudioDevicePropertyScopeOutput,
    81	                                              mElement: kAudioObjectPropertyElementMain)
    82	        return AudioObjectSetPropertyData(id, &addr, 0, nil, UInt32(MemoryLayout<UInt32>.size), &m) == noErr
    83	    }
    84	
    85	    static func outputDevices() -> [OutputDevice] {
    86	        var size = UInt32(0)
    87	        var addr = AudioObjectPropertyAddress(mSelector: kAudioHardwarePropertyDevices, mScope: kAudioObjectPropertyScopeGlobal,
    88	                                              mElement: kAudioObjectPropertyElementMain)
    89	        guard AudioObjectGetPropertyDataSize(AudioObjectID(kAudioObjectSystemObject), &addr, 0, nil, &size) == noErr else { return [] }
    90	        var ids = [AudioDeviceID](repeating: 0, count: Int(size) / MemoryLayout<AudioDeviceID>.size)
    91	        guard AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject), &addr, 0, nil, &size, &ids) == noErr else { return [] }
    92	        let current = defaultOutput()
    93	        return ids.filter(hasOutput).map { id in
    94	            OutputDevice(id: id, name: name(id), isDefault: id == current, hasVolume: !volumeElements(id).isEmpty)
    95	        }
    96	    }
    97	
    98	    private static func hasOutput(_ id: AudioDeviceID) -> Bool {
    99	        var size = UInt32(0)
   100	        var addr = AudioObjectPropertyAddress(mSelector: kAudioDevicePropertyStreams, mScope: kAudioDevicePropertyScopeOutput,
   101	                                              mElement: kAudioObjectPropertyElementMain)
   102	        return AudioObjectGetPropertyDataSize(id, &addr, 0, nil, &size) == noErr && size > 0
   103	    }
   104	
   105	    static func setDefaultOutput(_ id: AudioDeviceID) -> Bool {
   106	        var dev = id
   107	        var addr = AudioObjectPropertyAddress(mSelector: kAudioHardwarePropertyDefaultOutputDevice, mScope: kAudioObjectPropertyScopeGlobal,
   108	                                              mElement: kAudioObjectPropertyElementMain)
   109	        return AudioObjectSetPropertyData(AudioObjectID(kAudioObjectSystemObject), &addr, 0, nil,
   110	                                          UInt32(MemoryLayout<AudioDeviceID>.size), &dev) == noErr
   111	    }
   112	}

hook: PreToolUse
hook: PreToolUse
hook: PreToolUse
hook: PreToolUse
hook: PreToolUse Completed
hook: PreToolUse Completed
hook: PreToolUse Completed
hook: PreToolUse Completed
exec
/bin/zsh -lc 'nl -ba Ferry/Intents/FerryIntents.swift' in /Users/hatim/Desktop/ferry
 succeeded in 0ms:
     1	import AppIntents
     2	import Network
     3	import FerryKit
     4	
     5	/// Siri, Shortcuts and the Action button (PRD INT-1). Each intent uses the app's live connection when there is
     6	/// one; otherwise it opens a one-shot control channel to the Mac's saved addresses within 4 s, sends one command,
     7	/// and closes. A one-shot never replaces this phone's session, never takes over and never holds input.
     8	enum OneShot {
     9	    @MainActor
    10	    static func run(_ command: Command) async throws -> ReplyValue {
    11	        let model = AppModel.shared
    12	        if let c = model.connection, c.state == .connected {
    13	            return try await c.run(command, timeout: 8)
    14	        }
    15	        guard let mac = model.connection?.mac ?? model.macs.first else {
    16	            throw CommandFailure(.failed, "Pair Ferry with a Mac first.")
    17	        }
    18	        return try await withThrowingTaskGroup(of: ReplyValue.self) { group in
    19	            group.addTask { try await OneShotClient(mac: mac, identity: model.identity).send(command) }
    20	            group.addTask {
    21	                try await Task.sleep(for: .seconds(command.isLongRunning ? 70 : 4))
    22	                throw CommandFailure(.timedOut, "The Mac did not answer. Is it awake and on this network?")
    23	            }
    24	            let first = try await group.next()!
    25	            group.cancelAll()
    26	            return first
    27	        }
    28	    }
    29	
    30	    static func say(_ value: ReplyValue) -> String {
    31	        switch value {
    32	        case .volume(let v): v.level.map { "Volume \(Int(($0 * 100).rounded()))." } ?? "This output has no volume control."
    33	        case .shortcutOutput(let s): s.isEmpty ? "Done." : String(s.prefix(300))
    34	        default: "Done."
    35	        }
    36	    }
    37	}
    38	
    39	extension Command {
    40	    var isLongRunning: Bool { if case .runShortcut = self { return true } else { return false } }
    41	}
    42	
    43	/// A single-command control connection.
    44	final class OneShotClient: @unchecked Sendable {
    45	    private let mac: PairedMac
    46	    private let identity: NoiseKeyPair
    47	
    48	    init(mac: PairedMac, identity: NoiseKeyPair) {
    49	        self.mac = mac
    50	        self.identity = identity
    51	    }
    52	
    53	    func send(_ command: Command) async throws -> ReplyValue {
    54	        guard let port = NWEndpoint.Port(rawValue: mac.port), let host = mac.addresses.first else {
    55	            throw CommandFailure(.failed, "No address for this Mac.")
    56	        }
    57	        let link = TCPLink(endpoint: .hostPort(host: NWEndpoint.Host(host), port: port))
    58	        let ch = try SecureChannel(link: link, side: .initiator(role: .control, remoteStatic: mac.publicKey),
    59	                                   localStatic: identity, handshakeTimeout: 3, label: "ferry.oneshot")
    60	        return try await withCheckedThrowingContinuation { (cont: CheckedContinuation<ReplyValue, Error>) in
    61	            let state = OneShotState(cont)
    62	            ch.start(.init(ready: { _ in
    63	                ch.send(.hello, json: Hello(role: .control, appVersion: DeviceInfo.appVersion, deviceName: DeviceInfo.name,
    64	                                            deviceModel: DeviceInfo.model, oneShot: true))
    65	            }))
    66	            ch.attach(frames: { frame in
    67	                switch frame.type {
    68	                case .welcome:
    69	                    ch.send(.command, json: CommandEnvelope(id: 1, command: command))
    70	                case .reply:
    71	                    if let r = try? WireJSON.decode(Reply.self, from: frame.payload) {
    72	                        switch r.result {
    73	                        case .success(let v): state.finish(.success(v))
    74	                        case .failure(let f): state.finish(.failure(f))
    75	                        }
    76	                        ch.send(Frame(.goodbye, (try? WireJSON.encode(Goodbye(.userStopped))) ?? Data()), thenClose: true)
    77	                    }
    78	                case .goodbye:
    79	                    let g = try? WireJSON.decode(Goodbye.self, from: frame.payload)
    80	                    state.finish(.failure(CommandFailure(.failed, g?.message.isEmpty == false ? g!.message : "The Mac closed the connection.")))
    81	                default:
    82	                    break
    83	                }
    84	            }, closed: { _ in
    85	                state.finish(.failure(CommandFailure(.failed, "Could not reach the Mac.")))
    86	            })
    87	        }
    88	    }
    89	}
    90	
    91	private final class OneShotState: @unchecked Sendable {
    92	    private let lock = NSLock()
    93	    private var cont: CheckedContinuation<ReplyValue, Error>?
    94	    init(_ c: CheckedContinuation<ReplyValue, Error>) { cont = c }
    95	    func finish(_ r: Result<ReplyValue, Error>) {
    96	        lock.lock()
    97	        let c = cont
    98	        cont = nil
    99	        lock.unlock()
   100	        c?.resume(with: r)
   101	    }
   102	}
   103	
   104	// MARK: Intents
   105	
   106	struct PlayPauseMacIntent: AppIntent {
   107	    static let title: LocalizedStringResource = "Play or pause on the Mac"
   108	    static let description = IntentDescription("Plays or pauses whatever is playing on your Mac.")
   109	    @MainActor func perform() async throws -> some IntentResult & ProvidesDialog {
   110	        _ = try await OneShot.run(.media(.playPause))
   111	        return .result(dialog: "Done.")
   112	    }
   113	}
   114	
   115	struct NextTrackMacIntent: AppIntent {
   116	    static let title: LocalizedStringResource = "Next track on the Mac"
   117	    @MainActor func perform() async throws -> some IntentResult & ProvidesDialog {
   118	        _ = try await OneShot.run(.media(.next))
   119	        return .result(dialog: "Done.")
   120	    }
   121	}
   122	
   123	struct MacVolumeUpIntent: AppIntent {
   124	    static let title: LocalizedStringResource = "Turn the Mac's volume up"
   125	    @MainActor func perform() async throws -> some IntentResult & ProvidesDialog {
   126	        let v = try await OneShot.run(.stepVolume(up: true))
   127	        return .result(dialog: "\(OneShot.say(v))")
   128	    }
   129	}
   130	
   131	struct MacVolumeDownIntent: AppIntent {
   132	    static let title: LocalizedStringResource = "Turn the Mac's volume down"
   133	    @MainActor func perform() async throws -> some IntentResult & ProvidesDialog {
   134	        let v = try await OneShot.run(.stepVolume(up: false))
   135	        return .result(dialog: "\(OneShot.say(v))")
   136	    }
   137	}
   138	
   139	struct MuteMacIntent: AppIntent {
   140	    static let title: LocalizedStringResource = "Mute or unmute the Mac"
   141	    @MainActor func perform() async throws -> some IntentResult & ProvidesDialog {
   142	        guard case .volume(let v) = try await OneShot.run(.getVolume), let muted = v.muted else {
   143	            return .result(dialog: "This output cannot be muted from the Mac.")
   144	        }
   145	        _ = try await OneShot.run(.setMuted(!muted))
   146	        return .result(dialog: muted ? "Unmuted." : "Muted.")
   147	    }
   148	}
   149	
   150	struct LockMacIntent: AppIntent {
   151	    static let title: LocalizedStringResource = "Lock the Mac"
   152	    @MainActor func perform() async throws -> some IntentResult & ProvidesDialog {
   153	        _ = try await OneShot.run(.power(.lock))
   154	        return .result(dialog: "The Mac is locked.")
   155	    }
   156	}
   157	
   158	struct MacDisplayOffIntent: AppIntent {
   159	    static let title: LocalizedStringResource = "Turn the Mac's display off"
   160	    @MainActor func perform() async throws -> some IntentResult & ProvidesDialog {
   161	        _ = try await OneShot.run(.power(.displayOff))
   162	        return .result(dialog: "The display is off.")
   163	    }
   164	}
   165	
   166	struct RunMacShortcutIntent: AppIntent {
   167	    static let title: LocalizedStringResource = "Run a shortcut on the Mac"
   168	    static let description = IntentDescription("Runs one of your Mac's shortcuts by name.")
   169	    static let authenticationPolicy: IntentAuthenticationPolicy = .requiresAuthentication
   170	
   171	    @Parameter(title: "Shortcut name") var name: String
   172	
   173	    @MainActor func perform() async throws -> some IntentResult & ProvidesDialog {
   174	        guard case .shortcuts(let list) = try await OneShot.run(.listShortcuts),
   175	              let match = list.first(where: { $0.name.localizedCaseInsensitiveCompare(name) == .orderedSame })
   176	                ?? list.first(where: { $0.name.localizedCaseInsensitiveContains(name) }) else {
   177	            return .result(dialog: "No shortcut called \(name) on the Mac.")
   178	        }
   179	        let out = try await OneShot.run(.runShortcut(id: match.id, input: nil))
   180	        return .result(dialog: "\(OneShot.say(out))")
   181	    }
   182	}
   183	
   184	enum FerryModeChoice: String, AppEnum {
   185	    case pad, screen, media, apps, layouts
   186	    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Ferry mode"
   187	    static let caseDisplayRepresentations: [FerryModeChoice: DisplayRepresentation] = [
   188	        .pad: "Pad", .screen: "Screen", .media: "Media", .apps: "Apps", .layouts: "Layouts",
   189	    ]
   190	}
   191	
   192	struct OpenFerryIntent: AppIntent {
   193	    static let title: LocalizedStringResource = "Open Ferry"
   194	    static let openAppWhenRun = true
   195	    @Parameter(title: "Mode", default: .pad) var mode: FerryModeChoice
   196	
   197	    @MainActor func perform() async throws -> some IntentResult {
   198	        AppModel.shared.mode = Mode(rawValue: mode.rawValue) ?? .pad
   199	        return .result()
   200	    }
   201	}
   202	
   203	struct FerryShortcuts: AppShortcutsProvider {
   204	    static var appShortcuts: [AppShortcut] {
   205	        AppShortcut(intent: PlayPauseMacIntent(), phrases: ["Play or pause my Mac with \(.applicationName)", "Pause my Mac with \(.applicationName)"],
   206	                    shortTitle: "Play or pause", systemImageName: "playpause")
   207	        AppShortcut(intent: MacVolumeUpIntent(), phrases: ["Turn my Mac up with \(.applicationName)"], shortTitle: "Volume up", systemImageName: "speaker.plus")
   208	        AppShortcut(intent: MacVolumeDownIntent(), phrases: ["Turn my Mac down with \(.applicationName)"], shortTitle: "Volume down", systemImageName: "speaker.minus")
   209	        AppShortcut(intent: LockMacIntent(), phrases: ["Lock my Mac with \(.applicationName)"], shortTitle: "Lock the Mac", systemImageName: "lock")
   210	        AppShortcut(intent: MacDisplayOffIntent(), phrases: ["Turn off my Mac's screen with \(.applicationName)"], shortTitle: "Display off", systemImageName: "display")
   211	        AppShortcut(intent: OpenFerryIntent(), phrases: ["Open \(.applicationName)"], shortTitle: "Open Ferry", systemImageName: "rectangle.and.hand.point.up.left")
   212	    }
   213	}

exec
/bin/zsh -lc "nl -ba FerryHost/Media/Audio.swift; nl -ba FerryHost/Apps/Apps.swift | sed -n '85,180p'" in /Users/hatim/Desktop/ferry
exec
/bin/zsh -lc "nl -ba Ferry/Modes/Screen.swift | sed -n '1,130p'; nl -ba Ferry/Modes/Screen.swift | sed -n '126,290p'" in /Users/hatim/Desktop/ferry
 succeeded in 0ms:
     1	import CoreAudio
     2	import Foundation
     3	import FerryKit
     4	
     5	/// Output volume and devices through Core Audio, after checking what each device exposes (PRD MED-2, MED-4).
     6	enum Audio {
     7	    static func defaultOutput() -> AudioDeviceID? {
     8	        var id = AudioDeviceID(0)
     9	        var size = UInt32(MemoryLayout<AudioDeviceID>.size)
    10	        var addr = AudioObjectPropertyAddress(mSelector: kAudioHardwarePropertyDefaultOutputDevice,
    11	                                              mScope: kAudioObjectPropertyScopeGlobal, mElement: kAudioObjectPropertyElementMain)
    12	        guard AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject), &addr, 0, nil, &size, &id) == noErr, id != 0 else { return nil }
    13	        return id
    14	    }
    15	
    16	    static func name(_ id: AudioDeviceID) -> String {
    17	        var name: Unmanaged<CFString>?
    18	        var size = UInt32(MemoryLayout<Unmanaged<CFString>?>.size)
    19	        var addr = AudioObjectPropertyAddress(mSelector: kAudioObjectPropertyName, mScope: kAudioObjectPropertyScopeGlobal,
    20	                                              mElement: kAudioObjectPropertyElementMain)
    21	        guard AudioObjectGetPropertyData(id, &addr, 0, nil, &size, &name) == noErr, let n = name else { return "Output" }
    22	        return n.takeRetainedValue() as String
    23	    }
    24	
    25	    /// The elements that carry volume on this device: the main element, else channels 1 and 2.
    26	    private static func volumeElements(_ id: AudioDeviceID) -> [AudioObjectPropertyElement] {
    27	        if settable(id, kAudioDevicePropertyVolumeScalar, kAudioObjectPropertyElementMain) { return [kAudioObjectPropertyElementMain] }
    28	        let channels = [AudioObjectPropertyElement(1), AudioObjectPropertyElement(2)].filter { settable(id, kAudioDevicePropertyVolumeScalar, $0) }
    29	        return channels
    30	    }
    31	
    32	    private static func settable(_ id: AudioDeviceID, _ selector: AudioObjectPropertySelector, _ element: AudioObjectPropertyElement) -> Bool {
    33	        var addr = AudioObjectPropertyAddress(mSelector: selector, mScope: kAudioDevicePropertyScopeOutput, mElement: element)
    34	        guard AudioObjectHasProperty(id, &addr) else { return false }
    35	        var s: DarwinBoolean = false
    36	        return AudioObjectIsPropertySettable(id, &addr, &s) == noErr && s.boolValue
    37	    }
    38	
    39	    private static func getFloat(_ id: AudioDeviceID, _ selector: AudioObjectPropertySelector, _ element: AudioObjectPropertyElement) -> Float? {
    40	        var v = Float32(0)
    41	        var size = UInt32(MemoryLayout<Float32>.size)
    42	        var addr = AudioObjectPropertyAddress(mSelector: selector, mScope: kAudioDevicePropertyScopeOutput, mElement: element)
    43	        guard AudioObjectGetPropertyData(id, &addr, 0, nil, &size, &v) == noErr else { return nil }
    44	        return v
    45	    }
    46	
    47	    static func currentVolume() -> VolumeState {
    48	        guard let id = defaultOutput() else { return VolumeState(level: nil, muted: nil, deviceName: "No output") }
    49	        let elements = volumeElements(id)
    50	        let levels = elements.compactMap { getFloat(id, kAudioDevicePropertyVolumeScalar, $0) }
    51	        let level = levels.isEmpty ? nil : levels.reduce(0, +) / Float(levels.count)
    52	        var muted: Bool?
    53	        if settable(id, kAudioDevicePropertyMute, kAudioObjectPropertyElementMain) {
    54	            var m = UInt32(0)
    55	            var size = UInt32(MemoryLayout<UInt32>.size)
    56	            var addr = AudioObjectPropertyAddress(mSelector: kAudioDevicePropertyMute, mScope: kAudioDevicePropertyScopeOutput,
    57	                                                  mElement: kAudioObjectPropertyElementMain)
    58	            if AudioObjectGetPropertyData(id, &addr, 0, nil, &size, &m) == noErr { muted = m != 0 }
    59	        }
    60	        return VolumeState(level: level, muted: muted, deviceName: name(id))
    61	    }
    62	
    63	    /// Sets the output level 0...1 on every volume element; fails when the device has none.
    64	    static func setVolume(_ level: Float) -> Bool {
    65	        guard let id = defaultOutput() else { return false }
    66	        let elements = volumeElements(id)
    67	        guard !elements.isEmpty else { return false }
    68	        var v = Float32(min(max(level, 0), 1))
    69	        for e in elements {
    70	            var addr = AudioObjectPropertyAddress(mSelector: kAudioDevicePropertyVolumeScalar, mScope: kAudioDevicePropertyScopeOutput, mElement: e)
    71	            AudioObjectSetPropertyData(id, &addr, 0, nil, UInt32(MemoryLayout<Float32>.size), &v)
    72	        }
    73	        if v > 0, currentVolume().muted == true { _ = setMuted(false) }
    74	        return true
    75	    }
    76	
    77	    static func setMuted(_ muted: Bool) -> Bool {
    78	        guard let id = defaultOutput(), settable(id, kAudioDevicePropertyMute, kAudioObjectPropertyElementMain) else { return false }
    79	        var m = UInt32(muted ? 1 : 0)
    80	        var addr = AudioObjectPropertyAddress(mSelector: kAudioDevicePropertyMute, mScope: kAudioDevicePropertyScopeOutput,
    81	                                              mElement: kAudioObjectPropertyElementMain)
    82	        return AudioObjectSetPropertyData(id, &addr, 0, nil, UInt32(MemoryLayout<UInt32>.size), &m) == noErr
    83	    }
    84	
    85	    static func outputDevices() -> [OutputDevice] {
    86	        var size = UInt32(0)
    87	        var addr = AudioObjectPropertyAddress(mSelector: kAudioHardwarePropertyDevices, mScope: kAudioObjectPropertyScopeGlobal,
    88	                                              mElement: kAudioObjectPropertyElementMain)
    89	        guard AudioObjectGetPropertyDataSize(AudioObjectID(kAudioObjectSystemObject), &addr, 0, nil, &size) == noErr else { return [] }
    90	        var ids = [AudioDeviceID](repeating: 0, count: Int(size) / MemoryLayout<AudioDeviceID>.size)
    91	        guard AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject), &addr, 0, nil, &size, &ids) == noErr else { return [] }
    92	        let current = defaultOutput()
    93	        return ids.filter(hasOutput).map { id in
    94	            OutputDevice(id: id, name: name(id), isDefault: id == current, hasVolume: !volumeElements(id).isEmpty)
    95	        }
    96	    }
    97	
    98	    private static func hasOutput(_ id: AudioDeviceID) -> Bool {
    99	        var size = UInt32(0)
   100	        var addr = AudioObjectPropertyAddress(mSelector: kAudioDevicePropertyStreams, mScope: kAudioDevicePropertyScopeOutput,
   101	                                              mElement: kAudioObjectPropertyElementMain)
   102	        return AudioObjectGetPropertyDataSize(id, &addr, 0, nil, &size) == noErr && size > 0
   103	    }
   104	
   105	    static func setDefaultOutput(_ id: AudioDeviceID) -> Bool {
   106	        var dev = id
   107	        var addr = AudioObjectPropertyAddress(mSelector: kAudioHardwarePropertyDefaultOutputDevice, mScope: kAudioObjectPropertyScopeGlobal,
   108	                                              mElement: kAudioObjectPropertyElementMain)
   109	        return AudioObjectSetPropertyData(AudioObjectID(kAudioObjectSystemObject), &addr, 0, nil,
   110	                                          UInt32(MemoryLayout<AudioDeviceID>.size), &dev) == noErr
   111	    }
   112	}
    85	        return rep.representation(using: .png, properties: [:])
    86	    }
    87	}
    88	
    89	/// The phone's clipboard to the Mac and back (PRD CLIP-1, CLIP-2). Call from the main thread.
    90	enum Clipboard {
    91	    @MainActor static func write(_ item: ClipboardItem) {
    92	        let pb = NSPasteboard.general
    93	        pb.clearContents()
    94	        switch item {
    95	        case .text(let s): pb.setString(s, forType: .string)
    96	        case .url(let s):
    97	            pb.setString(s, forType: .URL)
    98	            pb.setString(s, forType: .string)
    99	        case .png(let d): pb.setData(d, forType: .png)
   100	        }
   101	    }
   102	
   103	    /// Everything here fits one control reply (256 KB as JSON): text is capped and images are scaled down.
   104	    static let maxImageBytes = 170_000
   105	
   106	    @MainActor static func read() -> ClipboardItem? {
   107	        let pb = NSPasteboard.general
   108	        if let s = pb.string(forType: .URL), s.count < 8192 { return .url(s) }
   109	        if let s = pb.string(forType: .string) { return .text(String(s.prefix(60_000))) }
   110	        if let image = NSImage(pasteboard: pb), let fitted = fit(image) { return .png(fitted) }
   111	        return nil
   112	    }
   113	
   114	    /// PNG if it is small enough, else a JPEG scaled down until it fits.
   115	    @MainActor static func fit(_ image: NSImage) -> Data? {
   116	        guard let cg = image.cgImage(forProposedRect: nil, context: nil, hints: nil) else { return nil }
   117	        var rep = NSBitmapImageRep(cgImage: cg)
   118	        if let png = rep.representation(using: .png, properties: [:]), png.count <= maxImageBytes { return png }
   119	        var side = CGFloat(max(cg.width, cg.height))
   120	        while side > 64 {
   121	            side = min(side * 0.75, 1600)
   122	            let scale = side / CGFloat(max(cg.width, cg.height))
   123	            let w = max(1, Int(CGFloat(cg.width) * scale)), h = max(1, Int(CGFloat(cg.height) * scale))
   124	            guard let ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0,
   125	                                      space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
   126	            ctx.interpolationQuality = .high
   127	            ctx.draw(cg, in: CGRect(x: 0, y: 0, width: w, height: h))
   128	            guard let small = ctx.makeImage() else { return nil }
   129	            rep = NSBitmapImageRep(cgImage: small)
   130	            if let jpg = rep.representation(using: .jpeg, properties: [.compressionFactor: 0.8]), jpg.count <= maxImageBytes { return jpg }
   131	        }
   132	        return nil
   133	    }
   134	}
   135	
   136	/// Now Playing for Music and Spotify through their scripting support (PRD MED-5).
   137	enum NowPlayingReader {
   138	    static func read() -> NowPlaying? {
   139	        for (bundle, name) in [("com.spotify.client", "Spotify"), ("com.apple.Music", "Music")] {
   140	            guard !NSRunningApplication.runningApplications(withBundleIdentifier: bundle).isEmpty else { continue }
   141	            let src = """
   142	            tell application "\(name)"
   143	              if player state is playing or player state is paused then
   144	                return (name of current track) & "\\n" & (artist of current track) & "\\n" & (player state as string)
   145	              end if
   146	            end tell
   147	            """
   148	            var error: NSDictionary?
   149	            guard let out = NSAppleScript(source: src)?.executeAndReturnError(&error).stringValue, error == nil else { continue }
   150	            let parts = out.components(separatedBy: "\n")
   151	            guard parts.count >= 3 else { continue }
   152	            return NowPlaying(app: name, title: parts[0], artist: parts[1], isPlaying: parts[2] == "playing", artwork: nil)
   153	        }
   154	        return nil
   155	    }
   156	}

 succeeded in 0ms:
     1	import AVFoundation
     2	import SwiftUI
     3	import UIKit
     4	import FerryKit
     5	
     6	/// The Mac's screen (PRD 6.5): picture above a trackpad on iPhone portrait, full screen sideways,
     7	/// Touch mode to tap exactly where you point.
     8	struct ScreenView: View {
     9	    @Environment(AppModel.self) private var model
    10	    @Environment(\.palette) private var palette
    11	    @Environment(\.verticalSizeClass) private var vSize
    12	    @State private var session = ScreenSession()
    13	    @State private var touchMode = UIDevice.current.userInterfaceIdiom == .pad
    14	    @State private var quality: ScreenRequest.Quality = .automatic
    15	
    16	    var body: some View {
    17	        let landscape = vSize == .compact
    18	        VStack(spacing: 8) {
    19	            picture(landscape: landscape)
    20	            if !landscape {
    21	                HStack(spacing: 8) {
    22	                    Picker("Mode", selection: $touchMode) {
    23	                        Text("Trackpad").tag(false)
    24	                        Text("Touch").tag(true)
    25	                    }
    26	                    .pickerStyle(.segmented).frame(width: 190)
    27	                    Spacer()
    28	                    Menu {
    29	                        Picker("Quality", selection: $quality) {
    30	                            Text("Automatic").tag(ScreenRequest.Quality.automatic)
    31	                            Text("Saver").tag(ScreenRequest.Quality.saver)
    32	                            Text("Balanced").tag(ScreenRequest.Quality.balanced)
    33	                            Text("Sharp").tag(ScreenRequest.Quality.sharp)
    34	                        }
    35	                    } label: {
    36	                        Text(statusText).font(Tok.sans(12.5)).foregroundStyle(palette.text)
    37	                    }
    38	                }
    39	                if !touchMode {
    40	                    ZStack {
    41	                        TrackpadRepresentable(onFirstUse: {})
    42	                        if session.zoom > 1.01 {
    43	                            Text("Glide to move the pointer. The zoomed picture follows it.")
    44	                                .font(Tok.sans(12.5)).foregroundStyle(palette.text.opacity(0.7)).allowsHitTesting(false)
    45	                        }
    46	                    }
    47	                    if model.settings.clickButtons { ClickButtons().frame(height: 58) }
    48	                } else {
    49	                    Text("Tap to click. Hold to right click. Drag to drag. Two fingers scroll. Pinch the picture to zoom.")
    50	                        .font(Tok.sans(13)).foregroundStyle(palette.text).frame(maxWidth: .infinity, alignment: .leading)
    51	                    Spacer()
    52	                }
    53	            }
    54	        }
    55	        .onAppear { model.screen = session; begin() }
    56	        .onDisappear {
    57	            session.stop()
    58	            if model.screen === session { model.screen = nil }
    59	            UIApplication.shared.isIdleTimerDisabled = false
    60	        }
    61	        .onChange(of: quality) { _, _ in session.stop(); begin() }
    62	        .onChange(of: model.connection?.state) { _, s in if s == .connected, session.state == .idle { begin() } }
    63	    }
    64	
    65	    private var statusText: String {
    66	        switch session.state {
    67	        case .streaming:
    68	            let q = quality == .automatic ? "Auto" : quality.rawValue.capitalized
    69	            // Latency against the moment the Mac itself shows the frame: at or below zero the phone keeps up with it.
    70	            let lag = session.latencyMs.map { $0 <= 2 ? " · in step" : " · \(Int($0)) ms behind" } ?? ""
    71	            return "\(q) · \(Int(session.fps.rounded())) fps" + lag
    72	        case .starting: return "Starting"
    73	        case .failed: return "Stopped"
    74	        case .idle: return ""
    75	        }
    76	    }
    77	
    78	    private func begin() {
    79	        guard let c = model.connection, c.state == .connected else { return }
    80	        let px = UIScreen.main.nativeBounds.size
    81	        UIApplication.shared.isIdleTimerDisabled = true
    82	        session.start(connection: c, maxPixels: CGSize(width: max(px.width, px.height), height: min(px.width, px.height)), quality: quality)
    83	    }
    84	
    85	    @ViewBuilder private func picture(landscape: Bool) -> some View {
    86	        ZStack(alignment: .topTrailing) {
    87	            Rectangle().fill(Tok.ink2)
    88	            VideoLayerView(layer: session.layer, session: session, touchMode: touchMode || landscape)
    89	            if landscape && !touchMode {
    90	                TrackpadRepresentable(onFirstUse: {})
    91	            }
    92	            switch session.state {
    93	            case .starting:
    94	                WeaveIndicator(color: Tok.paper, lineWidth: 2).frame(width: 64).frame(maxWidth: .infinity, maxHeight: .infinity)
    95	            case .failed(let why):
    96	                VStack(spacing: 12) {
    97	                    Text(why).font(Tok.sans(14)).foregroundStyle(Tok.paper).multilineTextAlignment(.center)
    98	                    Button("Try again") { begin() }.buttonStyle(LoomButtonStyle(kind: .line, height: 40)).environment(\.palette, .night).frame(width: 160)
    99	                }
   100	                .padding(20).frame(maxWidth: .infinity, maxHeight: .infinity)
   101	            default:
   102	                EmptyView()
   103	            }
   104	            HStack(spacing: 0) {
   105	                zoomButton("minus.magnifyingglass", "Zoom out") { session.setZoom(session.zoom / 1.5) }
   106	                if session.zoom > 1.01 {
   107	                    Text(String(format: "%.1f×", session.zoom)).font(Tok.sans(12.5, medium: true, fixed: true)).foregroundStyle(palette.head).padding(.horizontal, 6)
   108	                }
   109	                zoomButton("plus.magnifyingglass", "Zoom in") { session.setZoom(session.zoom * 1.5) }
   110	            }
   111	            .glass().padding(8)
   112	        }
   113	        .aspectRatio(landscape ? nil : session.frameSize.width / max(session.frameSize.height, 1), contentMode: .fit)
   114	        .clipShape(RoundedRectangle(cornerRadius: Tok.corner))
   115	        .overlay(RoundedRectangle(cornerRadius: Tok.corner).stroke(palette.line))
   116	        .accessibilityElement(children: .contain)
   117	        .accessibilityLabel("The Mac's screen")
   118	    }
   119	
   120	    private func zoomButton(_ icon: String, _ label: String, _ action: @escaping () -> Void) -> some View {
   121	        Button(action: action) { Icon(name: icon, size: 16).foregroundStyle(palette.head).frame(width: 34, height: 32) }
   122	            .buttonStyle(.plain).accessibilityLabel(label)
   123	    }
   124	}
   125	
   126	/// Hosts the display layer and, in Touch mode, turns touches into absolute pointer input.
   127	struct VideoLayerView: UIViewRepresentable {
   128	    let layer: AVSampleBufferDisplayLayer
   129	    let session: ScreenSession
   130	    let touchMode: Bool
   126	/// Hosts the display layer and, in Touch mode, turns touches into absolute pointer input.
   127	struct VideoLayerView: UIViewRepresentable {
   128	    let layer: AVSampleBufferDisplayLayer
   129	    let session: ScreenSession
   130	    let touchMode: Bool
   131	
   132	    func makeUIView(context: Context) -> VideoTouchView {
   133	        let v = VideoTouchView()
   134	        v.attach(layer)
   135	        v.session = session
   136	        return v
   137	    }
   138	
   139	    func updateUIView(_ v: VideoTouchView, context: Context) {
   140	        v.touchMode = touchMode
   141	        v.isUserInteractionEnabled = true
   142	    }
   143	}
   144	
   145	final class VideoTouchView: UIView {
   146	    weak var session: ScreenSession?
   147	    var touchMode = false
   148	    private weak var videoLayer: AVSampleBufferDisplayLayer?
   149	    private var active: [UITouch: CGPoint] = [:]
   150	    private var start: CGPoint = .zero
   151	    private var startTime: TimeInterval = 0
   152	    private var dragging = false
   153	    private var scrolling = false
   154	    private var longTimer: Timer?
   155	    private var longFired = false
   156	    private var pinchBase: Double = 1
   157	
   158	    func attach(_ l: AVSampleBufferDisplayLayer) {
   159	        layer.addSublayer(l)
   160	        videoLayer = l
   161	        isMultipleTouchEnabled = true
   162	        let pinch = UIPinchGestureRecognizer(target: self, action: #selector(pinched(_:)))
   163	        pinch.cancelsTouchesInView = false
   164	        addGestureRecognizer(pinch)
   165	    }
   166	
   167	    override func layoutSubviews() {
   168	        super.layoutSubviews()
   169	        CATransaction.begin()
   170	        CATransaction.setDisableActions(true)
   171	        videoLayer?.frame = bounds
   172	        CATransaction.commit()
   173	    }
   174	
   175	    @objc private func pinched(_ g: UIPinchGestureRecognizer) {
   176	        guard let s = session else { return }
   177	        if g.state == .began { pinchBase = s.zoom }
   178	        if g.state == .changed || g.state == .ended { s.setZoom(pinchBase * Double(g.scale)) }
   179	    }
   180	
   181	    private var connection: MacConnection? { AppModel.shared.connection }
   182	
   183	    /// The rectangle the video occupies inside the view (aspect fit).
   184	    private var videoRect: CGRect {
   185	        guard let s = session else { return bounds }
   186	        return AVMakeRect(aspectRatio: s.frameSize, insideRect: bounds)
   187	    }
   188	
   189	    private func displayPoint(_ p: CGPoint) -> CGPoint? {
   190	        guard let s = session else { return nil }
   191	        let r = videoRect
   192	        guard r.width > 0, r.height > 0 else { return nil }
   193	        let u = CGPoint(x: min(max((p.x - r.minX) / r.width, 0), 1), y: min(max((p.y - r.minY) / r.height, 0), 1))
   194	        return s.displayPoint(fromPicture: u)
   195	    }
   196	
   197	    private func moveTo(_ p: CGPoint) {
   198	        guard let s = session, let d = displayPoint(p) else { return }
   199	        connection?.send(.moveTo(display: s.display, x: Float(d.x), y: Float(d.y)))
   200	    }
   201	
   202	    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
   203	        guard touchMode else { return }
   204	        for t in touches { active[t] = t.location(in: self) }
   205	        if active.count == 1, let p = active.values.first {
   206	            start = p
   207	            startTime = event?.timestamp ?? CACurrentMediaTime()
   208	            dragging = false
   209	            scrolling = false
   210	            longFired = false
   211	            longTimer?.invalidate()
   212	            longTimer = Timer.scheduledTimer(withTimeInterval: 0.45, repeats: false) { [weak self] _ in
   213	                MainActor.assumeIsolated {
   214	                    guard let self, !self.dragging, !self.scrolling, self.active.count == 1 else { return }
   215	                    self.longFired = true
   216	                    self.moveTo(self.start)
   217	                    self.connection?.send(.button(.right, down: true, modifiers: []))
   218	                    self.connection?.send(.button(.right, down: false, modifiers: []))
   219	                    UIImpactFeedbackGenerator(style: .medium).impactOccurred()
   220	                }
   221	            }
   222	        } else if active.count == 2 {
   223	            longTimer?.invalidate()
   224	            scrolling = true
   225	        }
   226	    }
   227	
   228	    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
   229	        guard touchMode else { return }
   230	        let before = centroid()
   231	        for t in touches { active[t] = t.location(in: self) }
   232	        let after = centroid()
   233	        if scrolling, active.count == 2 {
   234	            connection?.send(.scroll(dx: Float(after.x - before.x) * 1.5, dy: Float(after.y - before.y) * 1.5,
   235	                                     phase: dragging ? .changed : .began, momentum: .none))
   236	            dragging = true
   237	            return
   238	        }
   239	        guard active.count == 1, let p = touches.first?.location(in: self) else { return }
   240	        if !dragging, hypot(p.x - start.x, p.y - start.y) > 8, !longFired {
   241	            dragging = true
   242	            longTimer?.invalidate()
   243	            moveTo(start)
   244	            connection?.send(.button(.left, down: true, modifiers: StickyModifiers.shared.consume()))
   245	        }
   246	        if dragging { moveTo(p) }
   247	    }
   248	
   249	    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) { finish(touches, cancelled: false) }
   250	    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) { finish(touches, cancelled: true) }
   251	
   252	    private func finish(_ touches: Set<UITouch>, cancelled: Bool) {
   253	        guard touchMode else { return }
   254	        for t in touches { active[t] = nil }
   255	        guard active.isEmpty else { return }
   256	        longTimer?.invalidate()
   257	        if scrolling {
   258	            if dragging { connection?.send(.scroll(dx: 0, dy: 0, phase: .ended, momentum: .none)) }
   259	        } else if dragging {
   260	            connection?.send(.button(.left, down: false, modifiers: []))
   261	        } else if !longFired, !cancelled {
   262	            moveTo(start)
   263	            let m = StickyModifiers.shared.consume()
   264	            connection?.send(.button(.left, down: true, modifiers: m))
   265	            connection?.send(.button(.left, down: false, modifiers: m))
   266	            UIImpactFeedbackGenerator(style: .light).impactOccurred()
   267	        }
   268	        dragging = false
   269	        scrolling = false
   270	    }
   271	
   272	    private func centroid() -> CGPoint {
   273	        guard !active.isEmpty else { return .zero }
   274	        let s = active.values.reduce(CGPoint.zero) { CGPoint(x: $0.x + $1.x, y: $0.y + $1.y) }
   275	        return CGPoint(x: s.x / CGFloat(active.count), y: s.y / CGFloat(active.count))
   276	    }
   277	}

exec
/bin/zsh -lc "rg -n 'struct Hello|struct ChannelInfo|handshakeHash|protocolVersion|channelToken|enum FrameType|maxPayload' FerryKit/Sources/FerryKit -g '*.swift'" in /Users/hatim/Desktop/ferry
 succeeded in 0ms:
FerryKit/Sources/FerryKit/Session/SecureChannel.swift:5:public struct ChannelInfo: Sendable, Equatable {
FerryKit/Sources/FerryKit/Session/SecureChannel.swift:7:    public var handshakeHash: Data
FerryKit/Sources/FerryKit/Session/SecureChannel.swift:144:        guard frame.payload.count <= frame.type.maxPayload else { return nil }
FerryKit/Sources/FerryKit/Session/SecureChannel.swift:250:            let hash = hs.handshakeHash
FerryKit/Sources/FerryKit/Session/SecureChannel.swift:253:            let info = ChannelInfo(handshakeHash: hash, remoteStaticKey: peer)
FerryKit/Sources/FerryKit/Noise/NoiseHandshake.swift:36:        lastHash = state.handshakeHash
FerryKit/Sources/FerryKit/Noise/NoiseHandshake.swift:97:    public var handshakeHash: Data { lock.withLock { lastHash } }
FerryKit/Sources/FerryKit/Noise/NoiseHandshake.swift:112:                handshakeHash: state.handshakeHash,
FerryKit/Sources/FerryKit/Noise/NoiseHandshake.swift:129:        lastHash = state.handshakeHash
FerryKit/Sources/FerryKit/Noise/NoiseHandshakeState.swift:65:    var handshakeHash: Data { symmetric.handshakeHash }
FerryKit/Sources/FerryKit/Noise/NoiseTransport.swift:13:    public let handshakeHash: Data
FerryKit/Sources/FerryKit/Noise/NoiseTransport.swift:25:    init(send: NoiseCipherState, receive: NoiseCipherState, handshakeHash: Data, remoteStaticKey: Data?) {
FerryKit/Sources/FerryKit/Noise/NoiseTransport.swift:27:        self.handshakeHash = handshakeHash
FerryKit/Sources/FerryKit/Noise/NoiseSymmetricState.swift:31:    private(set) var handshakeHash: Data
FerryKit/Sources/FerryKit/Noise/NoiseSymmetricState.swift:42:        handshakeHash = h
FerryKit/Sources/FerryKit/Noise/NoiseSymmetricState.swift:56:        hasher.update(data: handshakeHash)
FerryKit/Sources/FerryKit/Noise/NoiseSymmetricState.swift:58:        handshakeHash = Data(hasher.finalize())
FerryKit/Sources/FerryKit/Noise/NoiseSymmetricState.swift:62:        let ciphertext = try cipher.encrypt(ad: handshakeHash, plaintext: plaintext)
FerryKit/Sources/FerryKit/Noise/NoiseSymmetricState.swift:68:        let plaintext = try cipher.decrypt(ad: handshakeHash, ciphertext: ciphertext)
FerryKit/Sources/FerryKit/Wire/Messages.swift:56:public struct Hello: Codable, Sendable, Equatable {
FerryKit/Sources/FerryKit/Wire/Messages.swift:57:    public var protocolVersion: Int
FerryKit/Sources/FerryKit/Wire/Messages.swift:66:    public var channelToken: Data?
FerryKit/Sources/FerryKit/Wire/Messages.swift:72:                pairingToken: Data? = nil, sessionID: Data? = nil, channelToken: Data? = nil, oneShot: Bool? = nil) {
FerryKit/Sources/FerryKit/Wire/Messages.swift:73:        self.protocolVersion = ferryProtocolVersion
FerryKit/Sources/FerryKit/Wire/Messages.swift:80:        self.channelToken = channelToken
FerryKit/Sources/FerryKit/Wire/Messages.swift:124:    public var protocolVersion: Int
FerryKit/Sources/FerryKit/Wire/Messages.swift:136:    public var channelTokens: [String: Data]
FerryKit/Sources/FerryKit/Wire/Messages.swift:142:                displays: [DisplayInfo], channelTokens: [String: Data], hostTime: UInt64) {
FerryKit/Sources/FerryKit/Wire/Messages.swift:143:        self.protocolVersion = ferryProtocolVersion
FerryKit/Sources/FerryKit/Wire/Messages.swift:147:        self.channelTokens = channelTokens; self.hostTime = hostTime
FerryKit/Sources/FerryKit/Wire/Messages.swift:179:    public static func from(handshakeHash: Data) -> String {
FerryKit/Sources/FerryKit/Wire/Messages.swift:180:        let prefix = handshakeHash.prefix(8)
FerryKit/Sources/FerryKit/Wire/Commands.swift:227:    case screenStarted(channelToken: Data)
FerryKit/Sources/FerryKit/Wire/Commands.swift:228:    case channelToken(Data)
FerryKit/Sources/FerryKit/Wire/Frame.swift:4:public enum FrameType: UInt8, Sendable, CaseIterable {
FerryKit/Sources/FerryKit/Wire/Frame.swift:30:    public var maxPayload: Int {
FerryKit/Sources/FerryKit/Wire/Frame.swift:84:            guard length <= type.maxPayload else { throw WireError.frameTooLarge(type: rawType, length: length) }

hook: PreToolUse
hook: PreToolUse
hook: PreToolUse
hook: PreToolUse
hook: PreToolUse Completed
hook: PreToolUse Completed
hook: PreToolUse Completed
hook: PreToolUse Completed
exec
/bin/zsh -lc "nl -ba FerryKit/Sources/FerryKit/Session/SecureChannel.swift | sed -n '1,330p'" in /Users/hatim/Desktop/ferry
 succeeded in 0ms:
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

exec
/bin/zsh -lc "nl -ba FerryKit/Sources/FerryKit/Wire/Frame.swift | sed -n '1,115p'; nl -ba FerryKit/Sources/FerryKit/Wire/Messages.swift | sed -n '45,100p'" in /Users/hatim/Desktop/ferry
 succeeded in 0ms:
     1	import Foundation
     2	
     3	/// The kinds of frame carried inside an encrypted channel.
     4	public enum FrameType: UInt8, Sendable, CaseIterable {
     5	    /// First transport message from the phone: versions, names, tokens (JSON).
     6	    case hello = 0x01
     7	    /// The host's answer to hello: session, permissions, capabilities (JSON).
     8	    case welcome = 0x02
     9	    /// Hot input from the phone: pointer, buttons, scroll, keys, text, heartbeat (binary).
    10	    case input = 0x10
    11	    /// A request from the phone (JSON).
    12	    case command = 0x20
    13	    /// The host's reply to a command (JSON).
    14	    case reply = 0x21
    15	    /// Something changed on the host (JSON).
    16	    case event = 0x30
    17	    /// Clock sync and round-trip measurement (binary).
    18	    case ping = 0x40
    19	    case pong = 0x41
    20	    /// Screen stream configuration (JSON), frames (binary) and acknowledgements (binary).
    21	    case videoConfig = 0x50
    22	    case videoFrame = 0x51
    23	    case videoAck = 0x52
    24	    /// Bulk transfers: file offers, chunks, completion (binary header + data).
    25	    case bulk = 0x60
    26	    /// Orderly close with a reason (JSON).
    27	    case goodbye = 0x7F
    28	
    29	    /// The largest payload this frame type may carry; checked before any allocation.
    30	    public var maxPayload: Int {
    31	        switch self {
    32	        case .hello, .welcome, .goodbye: 16 * 1024
    33	        case .input: 8 * 1024
    34	        case .command, .reply: 256 * 1024
    35	        case .event: 512 * 1024
    36	        case .ping, .pong, .videoAck: 64
    37	        case .videoConfig: 4 * 1024
    38	        case .videoFrame: 8 * 1024 * 1024
    39	        case .bulk: 1024 * 1024
    40	        }
    41	    }
    42	}
    43	
    44	/// One decoded frame.
    45	public struct Frame: Sendable, Equatable {
    46	    public var type: FrameType
    47	    public var payload: Data
    48	
    49	    public init(_ type: FrameType, _ payload: Data) {
    50	        self.type = type
    51	        self.payload = payload
    52	    }
    53	
    54	    /// Header layout: u32 little-endian payload length, then u8 type.
    55	    public static let headerSize = 5
    56	
    57	    public func encoded() -> Data {
    58	        var w = ByteWriter(capacity: Frame.headerSize + payload.count)
    59	        w.u32(UInt32(payload.count))
    60	        w.u8(type.rawValue)
    61	        w.bytes(payload)
    62	        return w.data
    63	    }
    64	}
    65	
    66	/// Reassembles frames from the decrypted byte stream, rejecting oversized or unknown frames.
    67	public struct FrameDecoder: Sendable {
    68	    private var buffer = Data()
    69	    /// Most frames one call may return; more in one chunk is treated as an attack.
    70	    public static let maxFramesPerAppend = 4096
    71	
    72	    public init() {}
    73	
    74	    /// Parses with a moving offset and compacts the buffer once per call, so many small frames cost linear time.
    75	    public mutating func append(_ bytes: Data) throws -> [Frame] {
    76	        buffer.append(bytes)
    77	        var frames: [Frame] = []
    78	        var offset = buffer.startIndex
    79	        while buffer.endIndex - offset >= Frame.headerSize {
    80	            var r = ByteReader(buffer[offset..<(offset + Frame.headerSize)])
    81	            let length = Int(try r.u32())
    82	            let rawType = try r.u8()
    83	            guard let type = FrameType(rawValue: rawType) else { throw WireError.unknownFrameType(rawType) }
    84	            guard length <= type.maxPayload else { throw WireError.frameTooLarge(type: rawType, length: length) }
    85	            let start = offset + Frame.headerSize
    86	            guard buffer.endIndex - start >= length else { break }
    87	            frames.append(Frame(type, Data(buffer[start..<(start + length)])))
    88	            offset = start + length
    89	            if frames.count > FrameDecoder.maxFramesPerAppend { throw WireError.invalidValue("too many frames") }
    90	        }
    91	        buffer = offset == buffer.endIndex ? Data() : Data(buffer[offset...])
    92	        return frames
    93	    }
    94	}
    45	        for (flag, name) in Permissions.names where list.contains(name) { p.insert(flag) }
    46	        self = p
    47	    }
    48	
    49	    public func encode(to encoder: Encoder) throws {
    50	        var c = encoder.singleValueContainer()
    51	        try c.encode(Permissions.names.filter { contains($0.0) }.map(\.1))
    52	    }
    53	}
    54	
    55	/// First transport message from the phone on every channel.
    56	public struct Hello: Codable, Sendable, Equatable {
    57	    public var protocolVersion: Int
    58	    public var role: ChannelRole
    59	    public var appVersion: String
    60	    public var deviceName: String
    61	    public var deviceModel: String
    62	    /// Pairing only: the one-time token from the QR code.
    63	    public var pairingToken: Data?
    64	    /// Video and bulk only: the control session this channel belongs to, and its single-use channel token.
    65	    public var sessionID: Data?
    66	    public var channelToken: Data?
    67	    /// Control only: a one-shot connection for Siri or the Action button. It never replaces the phone's own
    68	    /// session, never takes over from another phone and never holds input (PRD INT-1).
    69	    public var oneShot: Bool?
    70	
    71	    public init(role: ChannelRole, appVersion: String, deviceName: String, deviceModel: String,
    72	                pairingToken: Data? = nil, sessionID: Data? = nil, channelToken: Data? = nil, oneShot: Bool? = nil) {
    73	        self.protocolVersion = ferryProtocolVersion
    74	        self.role = role
    75	        self.appVersion = appVersion
    76	        self.deviceName = deviceName
    77	        self.deviceModel = deviceModel
    78	        self.pairingToken = pairingToken
    79	        self.sessionID = sessionID
    80	        self.channelToken = channelToken
    81	        self.oneShot = oneShot
    82	    }
    83	}
    84	
    85	/// A Mac display as the phone needs to know it. Bounds are in global points, top-left origin.
    86	public struct DisplayInfo: Codable, Sendable, Equatable, Identifiable {
    87	    public var id: UInt32
    88	    public var name: String
    89	    public var x: Double
    90	    public var y: Double
    91	    public var width: Double
    92	    public var height: Double
    93	    public var scale: Double
    94	    public var isMain: Bool
    95	
    96	    public init(id: UInt32, name: String, x: Double, y: Double, width: Double, height: Double, scale: Double, isMain: Bool) {
    97	        self.id = id; self.name = name; self.x = x; self.y = y
    98	        self.width = width; self.height = height; self.scale = scale; self.isMain = isMain
    99	    }
   100	}

exec
/bin/zsh -lc "rg -n 'FileReceiver|BulkMessage|ScreenStreamer|startSecondary|issueToken|attachBulk|locked\\(|permissionsChanged|VideoSink|FocusWatcher|OneShot' Tests FerryKit/Tests FerryHostTests FerryTests 2>/dev/null" in /Users/hatim/Desktop/ferry
 exited 2 in 0ms:
FerryKit/Tests/FerryKitTests/PairingWindowTests.swift:91:        #expect(!b.isBlocked(at: 0))
FerryKit/Tests/FerryKitTests/PairingWindowTests.swift:97:            #expect(b.isBlocked(at: t))
FerryKit/Tests/FerryKitTests/PairingWindowTests.swift:98:            #expect(b.isBlocked(at: b.blockedUntil - 0.001))
FerryKit/Tests/FerryKitTests/PairingWindowTests.swift:99:            #expect(!b.isBlocked(at: b.blockedUntil))
FerryKit/Tests/FerryKitTests/PairingWindowTests.swift:119:        #expect(!b.isBlocked(at: 50))
FerryKit/Tests/FerryKitTests/PairingWindowTests.swift:130:        #expect(back.isBlocked(at: 17.9))
FerryKit/Tests/FerryKitTests/PairingWindowTests.swift:138:        #expect(b.isBlocked(at: 864_000 + 299))
FerryKit/Tests/FerryKitTests/PairingWindowTests.swift:141:        #expect(!persisted.isBlocked(at: 120))
FerryKit/Tests/FerryKitTests/PairingWindowTests.swift:145:        #expect(next.isBlocked(at: 120 + 299))
FerryKit/Tests/FerryKitTests/PairingWindowTests.swift:146:        #expect(!next.isBlocked(at: 120 + 300))
FerryKit/Tests/FerryKitTests/WireCommandsTests.swift:234:        .locked(true), .locked(false), .paused(true),

exec
/bin/zsh -lc "rg -n 'SWIFT_STRICT_CONCURRENCY|SWIFT_VERSION|ENABLE_ACTOR_DATA_RACE_CHECKS' project.yml FerryKit/Package.swift Makefile; git status --short" in /Users/hatim/Desktop/ferry
 exited 128 in 1570ms:
rg: Makefile: No such file or directory (os error 2)
project.yml:10:    SWIFT_VERSION: "6.0"
project.yml:11:    SWIFT_STRICT_CONCURRENCY: complete
git: warning: confstr() failed with code 5: couldn't get path of DARWIN_USER_TEMP_DIR; using /tmp instead
git: error: couldn't create cache file '/tmp/xcrun_db-n7LABLLV' (errno=Operation not permitted)
2026-10-10 22:59:37.721 xcodebuild[15259:538027]  DVTFilePathFSEvents: Failed to start fs event stream.
2026-10-10 22:59:37.916 xcodebuild[15259:538025] [MT] DVTDeveloperPaths: Failed to get length of DARWIN_USER_CACHE_DIR from confstr(3), error = Error Domain=NSPOSIXErrorDomain Code=5 "Input/output error". Using NSCachesDirectory instead.
git: warning: confstr() failed with code 5: couldn't get path of DARWIN_USER_TEMP_DIR; using /tmp instead
git: error: couldn't create cache file '/tmp/xcrun_db-Dd5QkENB' (errno=Operation not permitted)
2026-10-10 22:59:38.301 xcodebuild[15262:538038]  DVTFilePathFSEvents: Failed to start fs event stream.
2026-10-10 22:59:38.410 xcodebuild[15262:538037] [MT] DVTDeveloperPaths: Failed to get length of DARWIN_USER_CACHE_DIR from confstr(3), error = Error Domain=NSPOSIXErrorDomain Code=5 "Input/output error". Using NSCachesDirectory instead.
fatal: not a git repository (or any of the parent directories): .git

hook: PreToolUse
hook: PreToolUse
hook: PreToolUse
hook: PreToolUse
hook: PreToolUse Completed
hook: PreToolUse Completed
hook: PreToolUse Completed
hook: PreToolUse Completed
exec
/bin/zsh -lc "nl -ba FerryKit/Sources/FerryKit/Wire/Commands.swift | sed -n '1,260p'" in /Users/hatim/Desktop/ferry
 succeeded in 0ms:
     1	import Foundation
     2	
     3	public enum MediaAction: String, Codable, Sendable, CaseIterable {
     4	    case playPause, next, previous
     5	}
     6	
     7	public enum PowerAction: String, Codable, Sendable {
     8	    case lock, displayOff, sleep, restart, shutDown
     9	}
    10	
    11	/// A request from the phone. Every command that changes state carries a request ID (PRD CONN-9).
    12	public enum Command: Codable, Sendable, Equatable {
    13	    // Media and sound
    14	    case media(MediaAction)
    15	    case getVolume
    16	    case setVolume(Float)
    17	    case stepVolume(up: Bool)
    18	    case setMuted(Bool)
    19	    case setOutputDevice(id: UInt32)
    20	    case listOutputDevices
    21	    case stepBrightness(up: Bool)
    22	    case nowPlaying
    23	    // Apps
    24	    case listRunningApps
    25	    case listInstalledApps
    26	    case activateApp(bundleID: String)
    27	    case hideApp(bundleID: String)
    28	    case quitApp(bundleID: String)
    29	    case forceQuitApp(bundleID: String)
    30	    case launchApp(bundleID: String)
    31	    case appIcon(bundleID: String, size: Int)
    32	    case openURL(String)
    33	    // System
    34	    case power(PowerAction)
    35	    case keepAwake(Bool)
    36	    case systemStatus
    37	    // Shortcuts
    38	    case listShortcuts
    39	    case runShortcut(id: String, input: String?)
    40	    case cancel(requestID: UInt32)
    41	    // Clipboard
    42	    case pasteToMac(ClipboardItem)
    43	    case copyFromMac
    44	    // Files
    45	    case openBulk
    46	    // Keyboard
    47	    case keyboardClosed(fieldID: String)
    48	    // Screen
    49	    case startScreen(ScreenRequest)
    50	    case updateScreen(ScreenRequest)
    51	    case stopScreen
    52	    case requestKeyframe
    53	    // Session
    54	    case takeOver
    55	
    56	    /// Commands that change something on the Mac; the phone never resends these after a reconnect.
    57	    public var changesState: Bool {
    58	        switch self {
    59	        case .getVolume, .listOutputDevices, .nowPlaying, .listRunningApps, .listInstalledApps, .appIcon, .systemStatus,
    60	             .listShortcuts, .copyFromMac, .requestKeyframe:
    61	            false
    62	        default:
    63	            true
    64	        }
    65	    }
    66	
    67	    /// The permission this command needs (PRD PAIR-6).
    68	    public var requiredPermission: Permissions {
    69	        switch self {
    70	        case .media, .getVolume, .setVolume, .stepVolume, .setMuted, .setOutputDevice, .listOutputDevices, .stepBrightness, .nowPlaying:
    71	            .media
    72	        case .listRunningApps, .listInstalledApps, .activateApp, .hideApp, .quitApp, .forceQuitApp, .launchApp, .appIcon, .openURL:
    73	            .apps
    74	        case .power(let a):
    75	            switch a {
    76	            case .lock, .displayOff: .lockAndDisplay
    77	            case .sleep: .sleep
    78	            case .restart, .shutDown: .restart
    79	            }
    80	        case .keepAwake: .sleep
    81	        case .systemStatus, .cancel, .takeOver, .keyboardClosed: []
    82	        case .listShortcuts, .runShortcut: .shortcuts
    83	        case .pasteToMac, .copyFromMac: .clipboard
    84	        case .openBulk: .files
    85	        case .startScreen, .updateScreen, .stopScreen, .requestKeyframe: .screen
    86	        }
    87	    }
    88	
    89	    /// Allowed while the Mac is locked (PRD CONN-7), still subject to `requiredPermission`.
    90	    public var allowedWhileLocked: Bool {
    91	        switch self {
    92	        case .media, .getVolume, .setVolume, .stepVolume, .setMuted:
    93	            true
    94	        case .power(let a):
    95	            a == .displayOff || a == .sleep
    96	        default:
    97	            false
    98	        }
    99	    }
   100	}
   101	
   102	public struct CommandEnvelope: Codable, Sendable, Equatable {
   103	    public var id: UInt32
   104	    public var command: Command
   105	    public init(id: UInt32, command: Command) { self.id = id; self.command = command }
   106	}
   107	
   108	public enum ClipboardItem: Codable, Sendable, Equatable {
   109	    case text(String)
   110	    case url(String)
   111	    case png(Data)
   112	}
   113	
   114	/// What the phone wants from the screen stream.
   115	public struct ScreenRequest: Codable, Sendable, Equatable {
   116	    public var display: UInt32
   117	    /// Region of the display to capture, normalised 0...1 (full screen when nil). Used for zoom.
   118	    public var region: NormalizedRect?
   119	    public var maxWidth: Int
   120	    public var maxHeight: Int
   121	    public var quality: Quality
   122	    public enum Quality: String, Codable, Sendable { case automatic, saver, balanced, sharp }
   123	
   124	    public init(display: UInt32, region: NormalizedRect? = nil, maxWidth: Int, maxHeight: Int, quality: Quality = .automatic) {
   125	        self.display = display; self.region = region; self.maxWidth = maxWidth; self.maxHeight = maxHeight; self.quality = quality
   126	    }
   127	}
   128	
   129	public struct NormalizedRect: Codable, Sendable, Equatable {
   130	    public var x: Double, y: Double, width: Double, height: Double
   131	    public init(x: Double, y: Double, width: Double, height: Double) {
   132	        self.x = x; self.y = y; self.width = width; self.height = height
   133	    }
   134	}
   135	
   136	// MARK: - Replies
   137	
   138	public struct RunningApp: Codable, Sendable, Equatable, Identifiable {
   139	    public var bundleID: String
   140	    public var name: String
   141	    public var isFrontmost: Bool
   142	    public var isHidden: Bool
   143	    public var windowCount: Int
   144	    public var id: String { bundleID }
   145	    public init(bundleID: String, name: String, isFrontmost: Bool, isHidden: Bool, windowCount: Int) {
   146	        self.bundleID = bundleID; self.name = name; self.isFrontmost = isFrontmost; self.isHidden = isHidden; self.windowCount = windowCount
   147	    }
   148	}
   149	
   150	public struct InstalledApp: Codable, Sendable, Equatable, Identifiable {
   151	    public var bundleID: String
   152	    public var name: String
   153	    public var id: String { bundleID }
   154	    public init(bundleID: String, name: String) { self.bundleID = bundleID; self.name = name }
   155	}
   156	
   157	public struct OutputDevice: Codable, Sendable, Equatable, Identifiable {
   158	    public var id: UInt32
   159	    public var name: String
   160	    public var isDefault: Bool
   161	    public var hasVolume: Bool
   162	    public init(id: UInt32, name: String, isDefault: Bool, hasVolume: Bool) {
   163	        self.id = id; self.name = name; self.isDefault = isDefault; self.hasVolume = hasVolume
   164	    }
   165	}
   166	
   167	public struct ShortcutInfo: Codable, Sendable, Equatable, Identifiable {
   168	    public var id: String
   169	    public var name: String
   170	    public init(id: String, name: String) { self.id = id; self.name = name }
   171	}
   172	
   173	public struct SystemStatus: Codable, Sendable, Equatable {
   174	    public var batteryPercent: Int?
   175	    public var charging: Bool?
   176	    public var onPower: Bool
   177	    public var keepingAwake: Bool
   178	    public var osVersion: String
   179	    public var model: String
   180	    public init(batteryPercent: Int?, charging: Bool?, onPower: Bool, keepingAwake: Bool, osVersion: String, model: String) {
   181	        self.batteryPercent = batteryPercent; self.charging = charging; self.onPower = onPower
   182	        self.keepingAwake = keepingAwake; self.osVersion = osVersion; self.model = model
   183	    }
   184	}
   185	
   186	public struct NowPlaying: Codable, Sendable, Equatable {
   187	    public var app: String
   188	    public var title: String
   189	    public var artist: String
   190	    public var isPlaying: Bool
   191	    public var artwork: Data?
   192	    public init(app: String, title: String, artist: String, isPlaying: Bool, artwork: Data?) {
   193	        self.app = app; self.title = title; self.artist = artist; self.isPlaying = isPlaying; self.artwork = artwork
   194	    }
   195	}
   196	
   197	public struct VolumeState: Codable, Sendable, Equatable {
   198	    /// 0...1, nil when this output has no software volume.
   199	    public var level: Float?
   200	    public var muted: Bool?
   201	    public var deviceName: String
   202	    public init(level: Float?, muted: Bool?, deviceName: String) { self.level = level; self.muted = muted; self.deviceName = deviceName }
   203	}
   204	
   205	/// Why a command did not happen, in words the phone can show.
   206	public struct CommandFailure: Codable, Sendable, Equatable, Error {
   207	    public enum Kind: String, Codable, Sendable {
   208	        case notPermitted, locked, unsupported, permissionMissing, notFound, timedOut, cancelled, failed, busy
   209	    }
   210	    public var kind: Kind
   211	    public var message: String
   212	    public init(_ kind: Kind, _ message: String) { self.kind = kind; self.message = message }
   213	}
   214	
   215	public enum ReplyValue: Codable, Sendable, Equatable {
   216	    case done
   217	    case runningApps([RunningApp])
   218	    case installedApps([InstalledApp])
   219	    case outputDevices([OutputDevice])
   220	    case icon(Data)
   221	    case shortcuts([ShortcutInfo])
   222	    case shortcutOutput(String)
   223	    case clipboard(ClipboardItem?)
   224	    case systemStatus(SystemStatus)
   225	    case nowPlaying(NowPlaying?)
   226	    case volume(VolumeState)
   227	    case screenStarted(channelToken: Data)
   228	    case channelToken(Data)
   229	}
   230	
   231	public struct Reply: Codable, Sendable, Equatable {
   232	    public var id: UInt32
   233	    public var result: Result<ReplyValue, CommandFailure>
   234	
   235	    public init(id: UInt32, result: Result<ReplyValue, CommandFailure>) { self.id = id; self.result = result }
   236	
   237	    private enum CodingKeys: String, CodingKey { case id, value, failure }
   238	
   239	    public init(from decoder: Decoder) throws {
   240	        let c = try decoder.container(keyedBy: CodingKeys.self)
   241	        id = try c.decode(UInt32.self, forKey: .id)
   242	        if let f = try c.decodeIfPresent(CommandFailure.self, forKey: .failure) {
   243	            result = .failure(f)
   244	        } else {
   245	            result = .success(try c.decode(ReplyValue.self, forKey: .value))
   246	        }
   247	    }
   248	
   249	    public func encode(to encoder: Encoder) throws {
   250	        var c = encoder.container(keyedBy: CodingKeys.self)
   251	        try c.encode(id, forKey: .id)
   252	        switch result {
   253	        case .success(let v): try c.encode(v, forKey: .value)
   254	        case .failure(let f): try c.encode(f, forKey: .failure)
   255	        }
   256	    }
   257	}
   258	
   259	// MARK: - Events
   260	

exec
/bin/zsh -lc "rg -n 'FocusWatcher\\(|onSelectionMoved|lastTyping|onFocus|start\\(\\)' FerryHost -g '*.swift'" in /Users/hatim/Desktop/ferry
 succeeded in 0ms:
FerryHost/Session/PairSession.swift:25:    func start() {
FerryHost/Session/HostCore.swift:92:    func start() {
FerryHost/Session/HostCore.swift:93:        server.start()
FerryHost/Session/HostCore.swift:94:        localInput.start()
FerryHost/Session/HostCore.swift:95:        sessionState.start()
FerryHost/Session/HostCore.swift:170:        session.start()
FerryHost/Session/HostCore.swift:413:        s.start()
FerryHost/Session/HostServer.swift:31:    func start() {
FerryHost/Session/HostServer.swift:75:            start()
FerryHost/Focus/FocusWatcher.swift:12:    var onFocus: ((FocusedField?) -> Void)?
FerryHost/Focus/FocusWatcher.swift:14:    var onSelectionMoved: (() -> Void)?
FerryHost/Focus/FocusWatcher.swift:16:    var lastTyping: () -> TimeInterval = { 0 }
FerryHost/Focus/FocusWatcher.swift:28:    func start() {
FerryHost/Focus/FocusWatcher.swift:74:            if ProcessInfo.processInfo.systemUptime - lastTyping() > 0.35 { onSelectionMoved?() }
FerryHost/Focus/FocusWatcher.swift:128:                self.onFocus?(field)
FerryHost/App/HostController.swift:27:    private let focus = FocusWatcher()
FerryHost/App/HostController.swift:40:            core.start()
FerryHost/App/HostController.swift:48:            focus.onFocus = { field in
FerryHost/App/HostController.swift:52:            focus.onSelectionMoved = { core.bumpEpoch() }
FerryHost/App/HostController.swift:53:            focus.lastTyping = { core.injector.lastText.withLock { $0 } }
FerryHost/App/HostController.swift:54:            focus.start()
FerryHost/System/Monitors.swift:22:    func start() {
FerryHost/System/Monitors.swift:63:    func start() {
FerryHost/Screen/ScreenStreamer.swift:36:    func start() async {
FerryHost/Session/ControlSession.swift:46:    func start() {
FerryHost/Session/ControlSession.swift:330:            Task { await streamer.start() }

exec
/bin/zsh -lc "rg -n 'class SessionStateMonitor|struct SessionStateMonitor|locked =|onLockChange' FerryHost -g '*.swift' && nl -ba FerryHost/System/SessionStateMonitor.swift 2>/dev/null || true" in /Users/hatim/Desktop/ferry
 succeeded in 0ms:
FerryHost/Session/HostCore.swift:85:            onLockChange: { [weak self] locked in self?.lockChanged(locked) },
FerryHost/App/HostController.swift:19:    var locked = false
FerryHost/App/HostController.swift:101:            locked = l
FerryHost/App/HostController.swift:138:        core?.trust.update(id: phone.id) { $0.blocked = blocked }
FerryHost/System/Monitors.swift:52:final class SessionStateMonitor: @unchecked Sendable {
FerryHost/System/Monitors.swift:53:    let locked = Mutex<Bool>(SessionStateMonitor.readLocked())
FerryHost/System/Monitors.swift:54:    private let onLockChange: @Sendable (Bool) -> Void
FerryHost/System/Monitors.swift:58:    init(onLockChange: @escaping @Sendable (Bool) -> Void, onSleep: @escaping @Sendable () -> Void) {
FerryHost/System/Monitors.swift:59:        self.onLockChange = onLockChange
FerryHost/System/Monitors.swift:88:        if changed { onLockChange(value) }

exec
/bin/zsh -lc "rg -n 'protocolVersion|channelTokens|issueToken|openBulk|oneShot' docs FerryHost Ferry FerryKit/Tests -g '*.swift' -g '*.md'" in /Users/hatim/Desktop/ferry
 succeeded in 0ms:
FerryKit/Tests/FerryKitTests/WireMessagesTests.swift:59:        #expect(plain.protocolVersion == ferryProtocolVersion)
FerryKit/Tests/FerryKitTests/WireMessagesTests.swift:77:                        channelTokens: ["video": Data(repeating: 4, count: 32), "bulk": Data(repeating: 5, count: 32)],
Ferry/Intents/FerryIntents.swift:64:                                            deviceModel: DeviceInfo.model, oneShot: true))
FerryHost/Session/HostCore.swift:68:    private var channelTokens: [Data: ChannelToken] = [:]
FerryHost/Session/HostCore.swift:174:    func register(_ session: ControlSession, oneShot: Bool = false) -> (active: Bool, controlledBy: String?) {
FerryHost/Session/HostCore.swift:175:        if oneShot {
FerryHost/Session/HostCore.swift:182:        for (id, other) in controls where other !== session && other.phone.id == session.phone.id && !other.oneShot {
FerryHost/Session/HostCore.swift:265:    func issueToken(for session: ControlSession, role: ChannelRole, controlHash: Data) -> Data {
FerryHost/Session/HostCore.swift:268:            channelTokens = channelTokens.filter { $0.value.expires > now && $0.value.session != nil }
FerryHost/Session/HostCore.swift:269:            channelTokens[token] = ChannelToken(session: session, role: role, phoneKey: session.phone.publicKey,
FerryHost/Session/HostCore.swift:277:        queue.async { [self] in channelTokens = channelTokens.filter { $0.value.session !== session && $0.value.session != nil } }
FerryHost/Session/HostCore.swift:292:                      let entry = self.channelTokens.removeValue(forKey: token),
FerryKit/Tests/FerryKitTests/WireCommandsTests.swift:33:        .openBulk,
FerryKit/Tests/FerryKitTests/WireCommandsTests.swift:68:        case .openBulk: "openBulk"
FerryKit/Tests/FerryKitTests/WireCommandsTests.swift:118:            (.pasteToMac(.text("t")), .clipboard), (.copyFromMac, .clipboard), (.openBulk, .files),
FerryKit/Tests/FerryKitTests/WireCommandsTests.swift:138:                                  .startScreen(Self.screen), .requestKeyframe, .keyboardClosed(fieldID: "f"), .takeOver, .openBulk]
FerryHost/Session/ControlSession.swift:14:    private(set) var oneShot = false
FerryHost/Session/ControlSession.swift:73:            guard hello.protocolVersion == ferryProtocolVersion else {
FerryHost/Session/ControlSession.swift:80:            oneShot = hello.oneShot == true
FerryHost/Session/ControlSession.swift:81:            let result = core.queue.sync { core.register(self, oneShot: oneShot) }
FerryHost/Session/ControlSession.swift:120:            displays: SystemInfo.displays(), channelTokens: [:], hostTime: monotonicNanos())
FerryHost/Session/ControlSession.swift:258:            let token = core.issueToken(for: self, role: .video, controlHash: channel.info?.handshakeHash ?? Data())
FerryHost/Session/ControlSession.swift:270:        case .openBulk:
FerryHost/Session/ControlSession.swift:271:            let token = core.issueToken(for: self, role: .bulk, controlHash: channel.info?.handshakeHash ?? Data())
FerryHost/Session/CommandRouter.swift:102:        case .openBulk:
Ferry/Connection/FileSender.swift:47:            guard case .channelToken(let token) = try await c.run(.openBulk) else { return }
docs/reviews/m2-m4-codex.md:720:FerryHost/Session/ControlSession.swift:258:            let token = core.issueToken(for: self, role: .video, controlHash: channel.info?.handshakeHash ?? Data())
docs/reviews/m2-m4-codex.md:723:FerryHost/Session/ControlSession.swift:271:            let token = core.issueToken(for: self, role: .bulk, controlHash: channel.info?.handshakeHash ?? Data())
docs/reviews/m2-m4-codex.md:784:Ferry/Connection/FileSender.swift:47:            guard case .channelToken(let token) = try await c.run(.openBulk) else { return }
docs/reviews/m2-m4-codex.md:883:FerryHost/Session/HostCore.swift:174:    func register(_ session: ControlSession, oneShot: Bool = false) -> (active: Bool, controlledBy: String?) {
docs/reviews/m2-m4-codex.md:894:FerryHost/Session/HostCore.swift:265:    func issueToken(for session: ControlSession, role: ChannelRole, controlHash: Data) -> Data {
docs/reviews/m2-m4-codex.md:896:FerryHost/Session/HostCore.swift:269:            channelTokens[token] = ChannelToken(session: session, role: role, phoneKey: session.phone.publicKey,
docs/reviews/m2-m4-codex.md:904:FerryHost/Session/HostCore.swift:292:                      let entry = self.channelTokens.removeValue(forKey: token),
docs/reviews/m2-m4-codex.md:1079:    14	    private(set) var oneShot = false
docs/reviews/m2-m4-codex.md:1138:    73	            guard hello.protocolVersion == ferryProtocolVersion else {
docs/reviews/m2-m4-codex.md:1145:    80	            oneShot = hello.oneShot == true
docs/reviews/m2-m4-codex.md:1146:    81	            let result = core.queue.sync { core.register(self, oneShot: oneShot) }
docs/reviews/m2-m4-codex.md:1185:   120	            displays: SystemInfo.displays(), channelTokens: [:], hostTime: monotonicNanos())
docs/reviews/m2-m4-codex.md:1323:   258	            let token = core.issueToken(for: self, role: .video, controlHash: channel.info?.handshakeHash ?? Data())
docs/reviews/m2-m4-codex.md:1335:   270	        case .openBulk:
docs/reviews/m2-m4-codex.md:1336:   271	            let token = core.issueToken(for: self, role: .bulk, controlHash: channel.info?.handshakeHash ?? Data())
docs/reviews/m2-m4-codex.md:1537:    68	    private var channelTokens: [Data: ChannelToken] = [:]
docs/reviews/m2-m4-codex.md:1643:   174	    func register(_ session: ControlSession, oneShot: Bool = false) -> (active: Bool, controlledBy: String?) {
docs/reviews/m2-m4-codex.md:1644:   175	        if oneShot {
docs/reviews/m2-m4-codex.md:1651:   182	        for (id, other) in controls where other !== session && other.phone.id == session.phone.id && !other.oneShot {
docs/reviews/m2-m4-codex.md:1734:   265	    func issueToken(for session: ControlSession, role: ChannelRole, controlHash: Data) -> Data {
docs/reviews/m2-m4-codex.md:1737:   268	            channelTokens = channelTokens.filter { $0.value.expires > now && $0.value.session != nil }
docs/reviews/m2-m4-codex.md:1738:   269	            channelTokens[token] = ChannelToken(session: session, role: role, phoneKey: session.phone.publicKey,
docs/reviews/m2-m4-codex.md:1746:   277	        queue.async { [self] in channelTokens = channelTokens.filter { $0.value.session !== session && $0.value.session != nil } }
docs/reviews/m2-m4-codex.md:1761:   292	                      let entry = self.channelTokens.removeValue(forKey: token),
docs/reviews/m2-m4-codex.md:2056:   102	        case .openBulk:
docs/reviews/m2-m4-codex.md:2451:    47	            guard case .channelToken(let token) = try await c.run(.openBulk) else { return }
docs/reviews/m2-m4-codex.md:2662:    14	    private(set) var oneShot = false
docs/reviews/m2-m4-codex.md:2721:    73	            guard hello.protocolVersion == ferryProtocolVersion else {
docs/reviews/m2-m4-codex.md:2728:    80	            oneShot = hello.oneShot == true
docs/reviews/m2-m4-codex.md:2729:    81	            let result = core.queue.sync { core.register(self, oneShot: oneShot) }
docs/reviews/m2-m4-codex.md:2768:   120	            displays: SystemInfo.displays(), channelTokens: [:], hostTime: monotonicNanos())
docs/reviews/m2-m4-codex.md:3047:    47	            guard case .channelToken(let token) = try await c.run(.openBulk) else { return }
docs/reviews/m2-m4-codex.md:3244:   265	    func issueToken(for session: ControlSession, role: ChannelRole, controlHash: Data) -> Data {
docs/reviews/m2-m4-codex.md:3247:   268	            channelTokens = channelTokens.filter { $0.value.expires > now && $0.value.session != nil }
docs/reviews/m2-m4-codex.md:3248:   269	            channelTokens[token] = ChannelToken(session: session, role: role, phoneKey: session.phone.publicKey,
docs/reviews/m2-m4-codex.md:3256:   277	        queue.async { [self] in channelTokens = channelTokens.filter { $0.value.session !== session && $0.value.session != nil } }
docs/reviews/m2-m4-codex.md:3271:   292	                      let entry = self.channelTokens.removeValue(forKey: token),
docs/reviews/m2-m4-codex.md:3473:   258	            let token = core.issueToken(for: self, role: .video, controlHash: channel.info?.handshakeHash ?? Data())
docs/reviews/m2-m4-codex.md:3485:   270	        case .openBulk:
docs/reviews/m2-m4-codex.md:3486:   271	            let token = core.issueToken(for: self, role: .bulk, controlHash: channel.info?.handshakeHash ?? Data())
docs/reviews/m2-m4-codex.md:4334:    47	            guard case .channelToken(let token) = try await c.run(.openBulk) else { return }
docs/reviews/m2-m4-codex.md:4865:    64	                                            deviceModel: DeviceInfo.model, oneShot: true))
docs/reviews/m2-m4-codex.md:5775:    64	                                            deviceModel: DeviceInfo.model, oneShot: true))
docs/reviews/m2-m4-codex.md:6401:/bin/zsh -lc "rg -n 'struct Hello|struct ChannelInfo|handshakeHash|protocolVersion|channelToken|enum FrameType|maxPayload' FerryKit/Sources/FerryKit -g '*.swift'" in /Users/hatim/Desktop/ferry
docs/reviews/m2-m4-codex.md:6423:FerryKit/Sources/FerryKit/Wire/Messages.swift:57:    public var protocolVersion: Int
docs/reviews/m2-m4-codex.md:6425:FerryKit/Sources/FerryKit/Wire/Messages.swift:72:                pairingToken: Data? = nil, sessionID: Data? = nil, channelToken: Data? = nil, oneShot: Bool? = nil) {
docs/reviews/m2-m4-codex.md:6426:FerryKit/Sources/FerryKit/Wire/Messages.swift:73:        self.protocolVersion = ferryProtocolVersion
docs/reviews/m2-m4-codex.md:6428:FerryKit/Sources/FerryKit/Wire/Messages.swift:124:    public var protocolVersion: Int
docs/reviews/m2-m4-codex.md:6429:FerryKit/Sources/FerryKit/Wire/Messages.swift:136:    public var channelTokens: [String: Data]
docs/reviews/m2-m4-codex.md:6430:FerryKit/Sources/FerryKit/Wire/Messages.swift:142:                displays: [DisplayInfo], channelTokens: [String: Data], hostTime: UInt64) {
docs/reviews/m2-m4-codex.md:6431:FerryKit/Sources/FerryKit/Wire/Messages.swift:143:        self.protocolVersion = ferryProtocolVersion
docs/reviews/m2-m4-codex.md:6432:FerryKit/Sources/FerryKit/Wire/Messages.swift:147:        self.channelTokens = channelTokens; self.hostTime = hostTime
docs/reviews/m2-m4-codex.md:6866:    57	    public var protocolVersion: Int
docs/reviews/m2-m4-codex.md:6878:    69	    public var oneShot: Bool?
docs/reviews/m2-m4-codex.md:6881:    72	                pairingToken: Data? = nil, sessionID: Data? = nil, channelToken: Data? = nil, oneShot: Bool? = nil) {
docs/reviews/m2-m4-codex.md:6882:    73	        self.protocolVersion = ferryProtocolVersion
docs/reviews/m2-m4-codex.md:6890:    81	        self.oneShot = oneShot
docs/reviews/m2-m4-codex.md:6912:/bin/zsh -lc "rg -n 'FileReceiver|BulkMessage|ScreenStreamer|startSecondary|issueToken|attachBulk|locked\\(|permissionsChanged|VideoSink|FocusWatcher|OneShot' Tests FerryKit/Tests FerryHostTests FerryTests 2>/dev/null" in /Users/hatim/Desktop/ferry
docs/reviews/m1-codex.md:2332:    57	    public var protocolVersion: Int
docs/reviews/m1-codex.md:2345:    70	        self.protocolVersion = ferryProtocolVersion
docs/reviews/m1-codex.md:2395:   120	    public var protocolVersion: Int
docs/reviews/m1-codex.md:2407:   132	    public var channelTokens: [String: Data]
docs/reviews/m1-codex.md:2413:   138	                displays: [DisplayInfo], channelTokens: [String: Data], hostTime: UInt64) {
docs/reviews/m1-codex.md:2414:   139	        self.protocolVersion = ferryProtocolVersion
docs/reviews/m1-codex.md:2418:   143	        self.channelTokens = channelTokens; self.hostTime = hostTime
docs/reviews/m1-codex.md:3174:    61	            guard hello.protocolVersion == ferryProtocolVersion else {
docs/reviews/m1-codex.md:3220:   107	            displays: SystemInfo.displays(), channelTokens: [:], hostTime: monotonicNanos())

hook: PreToolUse
hook: PreToolUse
hook: PreToolUse
hook: PreToolUse
hook: PreToolUse Completed
hook: PreToolUse Completed
hook: PreToolUse Completed
hook: PreToolUse Completed
exec
/bin/zsh -lc "nl -ba Ferry/Intents/FerryIntents.swift | sed -n '43,120p'" in /Users/hatim/Desktop/ferry
exec
/bin/zsh -lc "nl -ba FerryHost/System/Monitors.swift | sed -n '45,110p'; nl -ba FerryHost/App/HostController.swift | sed -n '35,60p'" in /Users/hatim/Desktop/ferry
 succeeded in 0ms:
    43	/// A single-command control connection.
    44	final class OneShotClient: @unchecked Sendable {
    45	    private let mac: PairedMac
    46	    private let identity: NoiseKeyPair
    47	
    48	    init(mac: PairedMac, identity: NoiseKeyPair) {
    49	        self.mac = mac
    50	        self.identity = identity
    51	    }
    52	
    53	    func send(_ command: Command) async throws -> ReplyValue {
    54	        guard let port = NWEndpoint.Port(rawValue: mac.port), let host = mac.addresses.first else {
    55	            throw CommandFailure(.failed, "No address for this Mac.")
    56	        }
    57	        let link = TCPLink(endpoint: .hostPort(host: NWEndpoint.Host(host), port: port))
    58	        let ch = try SecureChannel(link: link, side: .initiator(role: .control, remoteStatic: mac.publicKey),
    59	                                   localStatic: identity, handshakeTimeout: 3, label: "ferry.oneshot")
    60	        return try await withCheckedThrowingContinuation { (cont: CheckedContinuation<ReplyValue, Error>) in
    61	            let state = OneShotState(cont)
    62	            ch.start(.init(ready: { _ in
    63	                ch.send(.hello, json: Hello(role: .control, appVersion: DeviceInfo.appVersion, deviceName: DeviceInfo.name,
    64	                                            deviceModel: DeviceInfo.model, oneShot: true))
    65	            }))
    66	            ch.attach(frames: { frame in
    67	                switch frame.type {
    68	                case .welcome:
    69	                    ch.send(.command, json: CommandEnvelope(id: 1, command: command))
    70	                case .reply:
    71	                    if let r = try? WireJSON.decode(Reply.self, from: frame.payload) {
    72	                        switch r.result {
    73	                        case .success(let v): state.finish(.success(v))
    74	                        case .failure(let f): state.finish(.failure(f))
    75	                        }
    76	                        ch.send(Frame(.goodbye, (try? WireJSON.encode(Goodbye(.userStopped))) ?? Data()), thenClose: true)
    77	                    }
    78	                case .goodbye:
    79	                    let g = try? WireJSON.decode(Goodbye.self, from: frame.payload)
    80	                    state.finish(.failure(CommandFailure(.failed, g?.message.isEmpty == false ? g!.message : "The Mac closed the connection.")))
    81	                default:
    82	                    break
    83	                }
    84	            }, closed: { _ in
    85	                state.finish(.failure(CommandFailure(.failed, "Could not reach the Mac.")))
    86	            })
    87	        }
    88	    }
    89	}
    90	
    91	private final class OneShotState: @unchecked Sendable {
    92	    private let lock = NSLock()
    93	    private var cont: CheckedContinuation<ReplyValue, Error>?
    94	    init(_ c: CheckedContinuation<ReplyValue, Error>) { cont = c }
    95	    func finish(_ r: Result<ReplyValue, Error>) {
    96	        lock.lock()
    97	        let c = cont
    98	        cont = nil
    99	        lock.unlock()
   100	        c?.resume(with: r)
   101	    }
   102	}
   103	
   104	// MARK: Intents
   105	
   106	struct PlayPauseMacIntent: AppIntent {
   107	    static let title: LocalizedStringResource = "Play or pause on the Mac"
   108	    static let description = IntentDescription("Plays or pauses whatever is playing on your Mac.")
   109	    @MainActor func perform() async throws -> some IntentResult & ProvidesDialog {
   110	        _ = try await OneShot.run(.media(.playPause))
   111	        return .result(dialog: "Done.")
   112	    }
   113	}
   114	
   115	struct NextTrackMacIntent: AppIntent {
   116	    static let title: LocalizedStringResource = "Next track on the Mac"
   117	    @MainActor func perform() async throws -> some IntentResult & ProvidesDialog {
   118	        _ = try await OneShot.run(.media(.next))
   119	        return .result(dialog: "Done.")
   120	    }

 succeeded in 0ms:
    45	
    46	    func isPaused(at now: TimeInterval = ProcessInfo.processInfo.systemUptime) -> Bool {
    47	        pausedUntil.withLock { now < $0 }
    48	    }
    49	}
    50	
    51	/// Screen lock and sleep (PRD CONN-7, CONN-8).
    52	final class SessionStateMonitor: @unchecked Sendable {
    53	    let locked = Mutex<Bool>(SessionStateMonitor.readLocked())
    54	    private let onLockChange: @Sendable (Bool) -> Void
    55	    private let onSleep: @Sendable () -> Void
    56	    private var tokens: [NSObjectProtocol] = []
    57	
    58	    init(onLockChange: @escaping @Sendable (Bool) -> Void, onSleep: @escaping @Sendable () -> Void) {
    59	        self.onLockChange = onLockChange
    60	        self.onSleep = onSleep
    61	    }
    62	
    63	    func start() {
    64	        let dnc = DistributedNotificationCenter.default()
    65	        tokens.append(dnc.addObserver(forName: .init("com.apple.screenIsLocked"), object: nil, queue: nil) { [weak self] _ in
    66	            self?.set(true)
    67	        })
    68	        tokens.append(dnc.addObserver(forName: .init("com.apple.screenIsUnlocked"), object: nil, queue: nil) { [weak self] _ in
    69	            self?.set(false)
    70	        })
    71	        let wc = NSWorkspace.shared.notificationCenter
    72	        tokens.append(wc.addObserver(forName: NSWorkspace.willSleepNotification, object: nil, queue: nil) { [weak self] _ in
    73	            self?.onSleep()
    74	        })
    75	        tokens.append(wc.addObserver(forName: NSWorkspace.sessionDidResignActiveNotification, object: nil, queue: nil) { [weak self] _ in
    76	            self?.set(true)
    77	        })
    78	        tokens.append(wc.addObserver(forName: NSWorkspace.sessionDidBecomeActiveNotification, object: nil, queue: nil) { [weak self] _ in
    79	            self?.set(SessionStateMonitor.readLocked())
    80	        })
    81	    }
    82	
    83	    private func set(_ value: Bool) {
    84	        let changed = locked.withLock { old -> Bool in
    85	            defer { old = value }
    86	            return old != value
    87	        }
    88	        if changed { onLockChange(value) }
    89	    }
    90	
    91	    /// Undocumented: the session dictionary carries this key only while the screen is locked (PRD HOST-10).
    92	    static func readLocked() -> Bool {
    93	        guard let d = CGSessionCopyCurrentDictionary() as? [String: Any] else { return false }
    94	        if let v = d["CGSSessionScreenIsLocked"] as? Bool { return v }
    95	        if let v = d["CGSSessionScreenIsLocked"] as? Int { return v != 0 }
    96	        return false
    97	    }
    98	}
    35	            let core = HostCore(identity: identity, supportDirectory: support) { event in
    36	                DispatchQueue.main.async { MainActor.assumeIsolated { HostController.shared.apply(event) } }
    37	            }
    38	            self.core = core
    39	            phones = core.trust.all
    40	            core.start()
    41	            HostLog.write("start host=\(identity.hostID.prefix(8)) keychain=\(identity.keychain) service=\(core.server.serviceName)")
    42	        } catch {
    43	            startupError = error.localizedDescription
    44	        }
    45	        hotkey = Hotkey { [weak self] in self?.togglePause() }
    46	        if let core {
    47	            focus.onFrontApp = { id, name in core.frontAppChanged(bundleID: id, name: name) }
    48	            focus.onFocus = { field in
    49	                core.focusChanged(field)
    50	                HostLog.write("focus \(field.map { "\($0.appName) \($0.label)" } ?? "none")")
    51	            }
    52	            focus.onSelectionMoved = { core.bumpEpoch() }
    53	            focus.lastTyping = { core.injector.lastText.withLock { $0 } }
    54	            focus.start()
    55	        }
    56	        TestHooks.install()
    57	        permissionTimer = Timer.scheduledTimer(withTimeInterval: 1.5, repeats: true) { _ in
    58	            MainActor.assumeIsolated { HostController.shared.permissions = PermissionStatus.read() }
    59	        }
    60	        if !permissions.allRequired { DispatchQueue.main.async { self.windows.showFirstRun() } }

exec
/bin/zsh -lc "rg -n 'isIdleTimerDisabled|scenePhase|willResign|didEnterBackground|screen.stop|model.screen' Ferry -g '*.swift'" in /Users/hatim/Desktop/ferry
 succeeded in 0ms:
Ferry/Connection/ScreenSession.swift:80:                    if s.state == .streaming || s.state == .starting { s.state = .failed("The screen stopped. Tap to try again.") }
Ferry/Modes/Media.swift:88:        .onAppear { UIApplication.shared.isIdleTimerDisabled = playing?.isPlaying ?? false }
Ferry/Modes/Media.swift:89:        .onDisappear { UIApplication.shared.isIdleTimerDisabled = false }
Ferry/Modes/Media.swift:137:        UIApplication.shared.isIdleTimerDisabled = playing?.isPlaying ?? false
Ferry/Modes/Screen.swift:55:        .onAppear { model.screen = session; begin() }
Ferry/Modes/Screen.swift:58:            if model.screen === session { model.screen = nil }
Ferry/Modes/Screen.swift:59:            UIApplication.shared.isIdleTimerDisabled = false
Ferry/Modes/Screen.swift:81:        UIApplication.shared.isIdleTimerDisabled = true
Ferry/Modes/Layouts/LayoutPlayView.swift:11:    @Environment(\.scenePhase) private var phase
Ferry/Modes/Layouts/LayoutPlayView.swift:51:            UIApplication.shared.isIdleTimerDisabled = true
Ferry/Modes/Layouts/LayoutPlayView.swift:56:            UIApplication.shared.isIdleTimerDisabled = false
Ferry/Modes/Layouts/PlaySurface.swift:32:        observers.append(nc.addObserver(forName: UIApplication.willResignActiveNotification, object: nil, queue: .main) { [weak self] _ in
Ferry/App/FerryApp.swift:7:    @Environment(\.scenePhase) private var scenePhase
Ferry/App/FerryApp.swift:14:                .onChange(of: scenePhase) { _, phase in model.scenePhase(phase) }
Ferry/App/AppModel.swift:146:    func scenePhase(_ phase: ScenePhase) {

exec
/bin/zsh -lc "rg -n 'FollowFocus|followFocus|suppressedField|keyboardOpen|focusChanged' Ferry -g '*.swift'" in /Users/hatim/Desktop/ferry
 succeeded in 0ms:
Ferry/Modes/Keyboard.swift:35:    @MainActor private static var suppressedField: String?
Ferry/Modes/Keyboard.swift:38:    @MainActor static func focusChanged(_ field: FocusedField?) {
Ferry/Modes/Keyboard.swift:40:        guard m.settings.followFocus == .automatic else { return }
Ferry/Modes/Keyboard.swift:42:            guard f.id != suppressedField else { return }
Ferry/Modes/Keyboard.swift:45:            suppressedField = nil
Ferry/Modes/Keyboard.swift:46:            guard m.mode == .pad || m.mode == .screen, !m.keyboardOpen else { return }
Ferry/Modes/Keyboard.swift:47:            m.keyboardOpen = true
Ferry/Modes/Keyboard.swift:50:            suppressedField = nil
Ferry/Modes/Keyboard.swift:51:            if autoOpened { m.keyboardOpen = false }
Ferry/Modes/Keyboard.swift:57:        suppressedField = field.id
Ferry/Modes/Keyboard.swift:162:                    model.keyboardOpen = false
Ferry/Modes/MainShell.swift:26:                    if !model.keyboardOpen { ModeBar(vertical: false) }
Ferry/Modes/MainShell.swift:34:            if model.keyboardOpen { KeyboardBridge().frame(width: 1, height: 1).opacity(0.01) }
Ferry/Modes/MainShell.swift:36:        .onChange(of: model.connection?.focus) { _, field in KeyboardBridge.focusChanged(field) }
Ferry/Modes/MainShell.swift:120:            item(icon: "keyboard", label: "Keys", on: model.keyboardOpen) {
Ferry/Modes/MainShell.swift:121:                model.keyboardOpen.toggle()
Ferry/Modes/MainShell.swift:122:                if !model.keyboardOpen, let f = model.connection?.focus { KeyboardBridge.userClosed(f) }
Ferry/App/AppModel.swift:40:    var followFocus: FollowFocus = .automatic
Ferry/App/AppModel.swift:44:    enum FollowFocus: String, Codable, CaseIterable { case automatic, ask, off }
Ferry/App/AppModel.swift:70:    var keyboardOpen = false
Ferry/App/AppModel.swift:155:            keyboardOpen = false
Ferry/Modes/More.swift:276:                    Picker("Open the keyboard on Mac text fields", selection: $model.settings.followFocus) {
Ferry/Modes/More.swift:277:                        Text("Automatically").tag(InputSettings.FollowFocus.automatic)
Ferry/Modes/More.swift:278:                        Text("Ask").tag(InputSettings.FollowFocus.ask)
Ferry/Modes/More.swift:279:                        Text("Never").tag(InputSettings.FollowFocus.off)

hook: PreToolUse
hook: PreToolUse
hook: PreToolUse
hook: PreToolUse
hook: PreToolUse Completed
hook: PreToolUse Completed
hook: PreToolUse Completed
hook: PreToolUse Completed
exec
/bin/zsh -lc "nl -ba Ferry/App/AppModel.swift | sed -n '130,170p'; nl -ba Ferry/App/FerryApp.swift" in /Users/hatim/Desktop/ferry
 succeeded in 0ms:
   130	            connection = macs.first.map { MacConnection(mac: $0) }
   131	            connection?.connect()
   132	        }
   133	    }
   134	
   135	    func macConnected(_ c: MacConnection, welcome: Welcome) {
   136	        // Keep the Mac's name and permissions fresh.
   137	        if let i = macs.firstIndex(where: { $0.hostID == c.mac.hostID }) {
   138	            macs[i].name = welcome.hostName
   139	            macs[i].permissions = welcome.permissions
   140	            store.save(macs)
   141	        }
   142	    }
   143	
   144	    // MARK: App lifecycle (PRD CONN-3, CONN-4)
   145	
   146	    func scenePhase(_ phase: ScenePhase) {
   147	        switch phase {
   148	        case .active:
   149	            discovery.start()
   150	            connection?.connect()
   151	        case .background:
   152	            screen?.stop()
   153	            connection?.releaseAll()
   154	            connection?.disconnect()
   155	            keyboardOpen = false
   156	        case .inactive:
   157	            connection?.releaseAll()
   158	        @unknown default:
   159	            break
   160	        }
   161	    }
   162	}
     1	import SwiftUI
     2	import FerryKit
     3	
     4	@main
     5	struct FerryApp: App {
     6	    @State private var model = AppModel.shared
     7	    @Environment(\.scenePhase) private var scenePhase
     8	
     9	    var body: some Scene {
    10	        WindowGroup {
    11	            RootView()
    12	                .environment(model)
    13	                .onOpenURL { model.open(url: $0) }
    14	                .onChange(of: scenePhase) { _, phase in model.scenePhase(phase) }
    15	        }
    16	    }
    17	}
    18	
    19	struct RootView: View {
    20	    @Environment(AppModel.self) private var model
    21	    @Environment(\.colorScheme) private var scheme
    22	
    23	    var body: some View {
    24	        let palette = model.settings.appearance.palette(for: scheme)
    25	        ZStack {
    26	            WeaveBackground().ignoresSafeArea()
    27	            if let flow = model.pairing {
    28	                PairingView(flow: flow)
    29	            } else if model.hasMac {
    30	                MainShell()
    31	            } else {
    32	                OnboardingView()
    33	            }
    34	        }
    35	        .environment(\.palette, palette)
    36	        .preferredColorScheme(palette.isNight ? .dark : .light)
    37	        .tint(palette.head)
    38	        .animation(Tok.brandCurve, value: model.pairing == nil)
    39	        .animation(Tok.brandCurve, value: model.hasMac)
    40	    }
    41	}

exec
/bin/zsh -lc "rg -n 'screen|bulk|file|oneShot|secondary|lock' docs/reviews -g '*final*.md' -g '*.md' | head -n 200" in /Users/hatim/Desktop/ferry
 succeeded in 0ms:
docs/reviews/round2-codex.md:14:Round 2 review. You reviewed v0.1 of docs/PRD.md before and rejected it (your review is in docs/reviews/round1-codex.md, see the final '# PRD review' section near the end). The PRD is now v0.2. Read docs/PRD.md fully, including Appendix A which records how each round-1 finding was handled and where the author disagreed with you and why. Context: this is first built as a personal prototype for one owner (free Apple developer account, his own MacBook Air M4 on macOS 26.5 and iPhone 15 Pro on iOS 26.5); a public release phase is explicitly separate. Tasks: (1) For each of your round-1 blockers, say resolved / partly / not resolved and why. (2) Judge each recorded disagreement: accept the author's reasoning, or explain concretely why it is still wrong. (3) Scrutinise the new security design in section 9 (Noise_IK_25519_ChaChaPoly_SHA256 via CryptoKit, QR pairing with a 128-bit one-time token and Mac public key plus Allow at the Mac, session token channel binding for video and bulk channels, per-phone permissions, lock behaviour) for real holes, and the new text input design (KEY-1, KEY-2, KEY-4). (4) List any NEW problems introduced in v0.2, and anything still untestable. Number findings with severity (blocker/major/minor) and a concrete fix. Keep it under 1200 words. End with a verdict: approve, approve after listed changes, or reject.
docs/reviews/round2-codex.md:46:docs/PRD.md:159:| KEY-3 | Mac key row above the keyboard, in pages: **Keys** (Esc, Tab, ⌘ ⌥ ⌃ ⇧, arrows, forward delete) and **Function** (F1 to F12, Home, End, Page Up, Page Down). Modifiers: tap for one press, double tap to lock. | L |
docs/reviews/round2-codex.md:48:docs/PRD.md:161:| KEY-5 | Shortcut strip: copy, paste, cut, undo, redo, select all, find, Spotlight, new tab, close window, quit app, screenshot. Editable. | L |
docs/reviews/round2-codex.md:58:docs/PRD.md:223:### 6.10 Clipboard and files
docs/reviews/round2-codex.md:69:docs/PRD.md:347:│                           │  bulk: TCP + Noise    │  Capture + encoder           │
docs/reviews/round2-codex.md:72:docs/PRD.md:366:**Wire schema.** A frame is `u32 length · u8 type · payload`, inside the Noise transport (frames over 65,519 bytes are split across Noise messages). Hot input (pointer, scroll, key, button, heartbeat) is compact binary with a sequence number and touch timestamp. Everything else is versioned JSON through Codable with request IDs. Session states: hello (versions and capabilities), active, paused, locked, closing. Each side sends a capability map (which controls work here) and the phone disables what is missing.
docs/reviews/round2-codex.md:99:docs/reviews/round1-codex.md:174:| KEY-2 | A Mac key row above the keyboard: Esc, Tab, ⌘ ⌥ ⌃ ⇧ (tap for one press, double tap to lock), arrows, forward delete, Home, End, Page Up, Page Down, and an F1 to F12 strip. | P0 |
docs/reviews/round2-codex.md:102:docs/reviews/round1-codex.md:177:| KEY-5 | Shortcut strip: copy, paste, cut, undo, redo, select all, find, Spotlight, new tab, close window, quit app, screenshot. Editable. | P0 |
docs/reviews/round2-codex.md:110:docs/reviews/round1-codex.md:237:### 6.10 Clipboard and files
docs/reviews/round2-codex.md:127:docs/reviews/round1-codex.md:2399:   134	| KEY-2 | A Mac key row above the keyboard: Esc, Tab, ⌘ ⌥ ⌃ ⇧ (tap for one press, double tap to lock), arrows, forward delete, Home, End, Page Up, Page Down, and an F1 to F12 strip. | P0 |
docs/reviews/round2-codex.md:130:docs/reviews/round1-codex.md:2402:   137	| KEY-5 | Shortcut strip: copy, paste, cut, undo, redo, select all, find, Spotlight, new tab, close window, quit app, screenshot. Editable. | P0 |
docs/reviews/round2-codex.md:168:| Design source | Loom's UI contract (`~/Desktop/Loom/loom-site/docs/DESIGN.md`), applied to native iOS and macOS. Sketch: `docs/design/ferry-screens.html` |
docs/reviews/round2-codex.md:175:| What is it | Your iPhone becomes the trackpad, keyboard, screen, remote and game controller for your Mac. Ferry Host sits in the Mac's menu bar and carries out what the phone asks. |
docs/reviews/round2-codex.md:176:| Why it beats iKontroller | iKontroller is a layout builder for gaming-style control. Ferry matches every iKontroller control, then adds a keyboard with Mac keys that opens by itself when you click into a text field on the Mac (iKontroller's top review asks for exactly this), a live screen, media and volume, app switching, lock and sleep, Mac Shortcuts, clipboard, Siri, and layouts that switch with the app in front. |
docs/reviews/round2-codex.md:179:| What the build covers | The Launch scope in section 6: pairing, trackpad, keyboard, screen, media, apps, system, Shortcuts, clipboard, layouts, Siri, Ferry Host. |
docs/reviews/round2-codex.md:184:Ferry gives an iPhone or iPad everyday control of a Mac on the same network: trackpad, keyboard, live screen, media and sound, apps, system actions, Mac Shortcuts, clipboard and files, and custom controller layouts for games and presentations. Ferry Host, a menu bar app on the Mac, pairs once by QR code and then does what the phone asks, within the permissions the Mac's owner grants to that phone.
docs/reviews/round2-codex.md:186:The look is Loom's: paper and deep green, Thmanyah type, the weave as texture and as the only working indicator, calm screens with one place per signal.
docs/reviews/round2-codex.md:188:**What Ferry does not promise.** It cannot unlock the login screen or FileVault, type into admin password sheets, capture protected video, control apps that hide from Accessibility, or drive games that read raw hardware input. Brightness works on built-in and Apple displays only, and volume works on outputs that expose a software volume. Each of these shows as a clear "not available here" state.
docs/reviews/round2-codex.md:193:2. **The presenter.** Next slide, previous slide, black screen, see the screen, without touching the laptop.
docs/reviews/round2-codex.md:196:5. **The helper.** From another room: lock the Mac, put it to sleep, see what is on the screen, send it a photo, run a Shortcut. Siri and the Action button do the common ones without opening the app.
docs/reviews/round2-codex.md:205:| Controller layouts | Buttons, joystick, gyrostick, grid editor, layout store | Customisable gamepad, physical controllers | Custom panels | Buttons, joystick, tilt stick, regions, sliders, grid editor, starter layouts, file sharing |
docs/reviews/round2-codex.md:208:| Live screen | No | 1080p60 HEVC, single window, second display, PiP | Live screen view | Screen with zoom that follows the pointer, multi-display |
docs/reviews/round2-codex.md:212:| Clipboard and files | No | Clipboard sync | Not listed | Clipboard both ways, send files to Mac |
docs/reviews/round2-codex.md:216:| Mac-side safety | Pairing code, block list | QR or PIN, red banner, history | Not listed | QR plus Mac approval, per-phone permissions, control pill, kill hotkey, history |
docs/reviews/round2-codex.md:228:2. Cover the everyday Mac beyond iKontroller: keyboard, screen, media, apps, system, Shortcuts, clipboard, Siri.
docs/reviews/round2-codex.md:237:- Unlocking the login screen; typing into secure system sheets.
docs/reviews/round2-codex.md:246:| Input latency: touch timestamp on the phone to injection on the Mac | p50 ≤ 12 ms, p95 ≤ 30 ms | Phone and Mac clocks synchronised over the control channel (offset from round trips); each input carries its touch timestamp; Ferry Host logs injection time. Spot-checked once with a 240 fps video of the phone and the Mac screen. |
docs/reviews/round2-codex.md:248:| Screen pipeline: capture on the Mac to display on the phone | p50 ≤ 80 ms, p95 ≤ 150 ms at 30 fps | Capture timestamps travel with frames; the phone records display time on the synchronised clock |
docs/reviews/round2-codex.md:250:| Reconnect | ≤ 2 s after: phone unlock, app back to foreground, Wi-Fi off and on, Mac IP change, Mac wake | Timed in the device pass, 10 trials each |
docs/reviews/round2-codex.md:259:4. **Honest states.** When something cannot work here (no software volume on this output, a field that hides from Accessibility, Mac locked), Ferry says so and disables the control.
docs/reviews/round2-codex.md:265:Tiers: **L** is Launch, built in this build and blocks Ferry's first version. **1.x** follows Launch. **Later** is planned beyond that.
docs/reviews/round2-codex.md:275:| PAIR-5 | Forgetting a phone deletes its key on the Mac. Blocking keeps its key on a block list so that key is refused at once. (A reset phone has a new key, so blocking cannot follow it; it can still only pair through a new QR at the Mac.) | L |
docs/reviews/round2-codex.md:276:| PAIR-6 | Per-phone permissions, set at Allow time and changed in Settings: Pointer and keyboard (always on), Screen, Clipboard, Files, Shortcuts, Power (lock, sleep, restart, shut down), Apps (launch and quit). | L |
docs/reviews/round2-codex.md:279:| PAIR-9 | Pairing by comparing a six-digit code shown on both screens, for when the camera cannot be used. | 1.x |
docs/reviews/round2-codex.md:286:| CONN-2 | Manual address (IP or hostname plus port) for networks that block discovery and for Tailscale. Unknown keys are refused there exactly as on Bonjour. | L |
docs/reviews/round2-codex.md:291:| CONN-7 | When the Mac locks, logs out or switches user: Ferry Host releases input, stops the screen stream and refuses everything except media keys, volume, display sleep and sleep. The phone shows "Mac is locked". | L |
docs/reviews/round2-codex.md:293:| CONN-9 | Commands that change things (quit, force quit, Shortcuts, power, file send) carry a request ID; Ferry Host never runs one ID twice, and the phone never resends them after a reconnect. | L |
docs/reviews/round2-codex.md:302:| PAD-2 | Tap to click; two-finger tap to right click; tap then hold and move to drag; drag lock option. Ferry Host sets click counts itself so double and triple clicks select words and lines. | L |
docs/reviews/round2-codex.md:310:| PAD-10 | Landscape: the pad fills the screen and the mode bar becomes a rail on the trailing edge. | L |
docs/reviews/round2-codex.md:311:| PAD-11 | The bottom screen edge defers system gestures, and three-finger iOS editing gestures are disabled on the pad, so iOS never steals a swipe. | L |
docs/reviews/round2-codex.md:319:| KEY-3 | Mac key row above the keyboard, in pages: **Keys** (Esc, Tab, ⌘ ⌥ ⌃ ⇧, arrows, forward delete) and **Function** (F1 to F12, Home, End, Page Up, Page Down). Modifiers: tap for one press, double tap to lock. | L |
docs/reviews/round2-codex.md:321:| KEY-5 | Shortcut strip: copy, paste, cut, undo, redo, select all, find, Spotlight, new tab, close window, quit app, screenshot. Editable. | L |
docs/reviews/round2-codex.md:332:| SCR-2 | iPhone portrait default: the picture above a trackpad that drives the pointer on it. Landscape and iPad: the picture fills the screen. | L |
docs/reviews/round2-codex.md:337:| SCR-7 | The key row and keyboard work over the screen. | L |
docs/reviews/round2-codex.md:362:| APP-5 | Windows of the front app: bring forward, minimise, close, full screen; tile left, right, full. | 1.x |
docs/reviews/round2-codex.md:368:| SYS-1 | Lock the Mac. Success is reported only once the session reads as locked. | L |
docs/reviews/round2-codex.md:383:### 6.10 Clipboard and files
docs/reviews/round2-codex.md:389:| FILE-1 | Send photos and files to the Mac's Downloads folder with progress, on a separate bulk channel; names sanitised, never overwriting, marked as downloaded from elsewhere, size-capped by a setting (default 2 GB). | L |
docs/reviews/round2-codex.md:390:| FILE-2 | Browse Mac folders and fetch a file. | Later |
docs/reviews/round2-codex.md:409:| LAY-12 | Share and import layouts as `.ferrylayout` files. | Layout store (2.0) | L |
docs/reviews/round2-codex.md:416:| LAY-14 | A button can send a combination, a sequence (with delays), or a Ferry action: media, volume, app, Shortcut, lock, sleep. | L |
docs/reviews/round2-codex.md:417:| LAY-15 | Key repeat per button; labels and icons per control; lock a layout against edits; undo, redo and duplicate in the editor; orientation per layout. | L |
docs/reviews/round2-codex.md:421:| LAY-19 | Starter layouts: Presentation (Keynote, PowerPoint, Google Slides: next, back, black screen, start from here, a timer), Video (MED-6), Game (WASD). | L |
docs/reviews/round2-codex.md:428:| INT-1 | App Intents for Siri, Shortcuts and the Action button: play or pause, volume up and down, mute, lock the Mac, display off, run a pinned Mac Shortcut, open Ferry on a mode. | L |
docs/reviews/round2-codex.md:438:| HOST-3 | **Control pill**, always on while a phone is in control: floats at the top centre over every Space and full-screen app, names the phone and what it is using (pointer, screen), with Stop. | L |
docs/reviews/round2-codex.md:442:| HOST-7 | Settings: phones (permissions, forget, block), history, start at login, pointer speed. | L |
docs/reviews/round2-codex.md:448:Pointer speed, scroll speed, tap to click, drag lock, haptics, gesture shortcuts on or off, Follow focus mode and per-app list, autocorrect, paste path per app, screen quality, appearance (Paper, Night, follow system), paired Macs (rename, forget), Diagnostics (round trip, loss, input latency, frame rate, log export), About. Tier L.
docs/reviews/round2-codex.md:452:Sketched in `docs/design/ferry-screens.html`.
docs/reviews/round2-codex.md:460:6. Screen: picture above a trackpad in portrait; full screen in landscape; Touch or Trackpad switch; zoom; display and quality.
docs/reviews/round2-codex.md:464:10. More (sheet from the top band): system tiles, Shortcuts, clipboard and files, Settings.
docs/reviews/round2-codex.md:482:- **Type.** Thmanyah Serif Display Light for titles; Thmanyah Sans 400 and 500 for everything else; SF Mono only for addresses and Diagnostics. Loom's size table, in points, scaled with Dynamic Type on list and text screens.
docs/reviews/round2-codex.md:507:│                           │  bulk: TCP + Noise    │  Capture + encoder           │
docs/reviews/round2-codex.md:516:**Transport.** Network.framework TCP with no delay, Bonjour service `_ferry._tcp`. Three connections per session: **control** (input, commands, events), **video** (screen frames), **bulk** (files, artwork, icons). The control channel is never delayed by the other two.
docs/reviews/round2-codex.md:522:- **Channel binding.** After the control handshake, Ferry Host issues a random 32-byte session token over the encrypted channel. The video and bulk handshakes carry it in their first payload, with their role, so they are bound to that session.
docs/reviews/round2-codex.md:524:- **Policy.** Every command is checked against the phone's permissions (PAIR-6) and the Mac's lock state (CONN-7) in one place before it runs.
docs/reviews/round2-codex.md:526:**Wire schema.** A frame is `u32 length · u8 type · payload`, inside the Noise transport (frames over 65,519 bytes are split across Noise messages). Hot input (pointer, scroll, key, button, heartbeat) is compact binary with a sequence number and touch timestamp. Everything else is versioned JSON through Codable with request IDs. Session states: hello (versions and capabilities), active, paused, locked, closing. Each side sends a capability map (which controls work here) and the phone disables what is missing.
docs/reviews/round2-codex.md:536:**System.** Lock by the system lock shortcut, confirmed by reading the session state; display off by `pmset displaysleepnow`; sleep by the power management call; restart and shut down through System Events; keep awake by a power assertion; battery from power sources.
docs/reviews/round2-codex.md:538:**Shortcuts.** The `shortcuts` command line tool, run with an argument array (never a shell string), input and output through temporary files, a 60 s timeout and cancellation.
docs/reviews/round2-codex.md:548:- **Accessibility.** VoiceOver labels on every control, Dynamic Type on list and text screens, Reduce Motion honoured.
docs/reviews/round2-codex.md:558:| Screen Recording reminders | macOS asks users to reconfirm screen recording periodically for apps that capture without the system picker | Explain it in first run; Screen shows a clear message when the grant is missing. The persistent-capture entitlement for remote-control apps is requested at the release phase. |
docs/reviews/round2-codex.md:575:| M3 | Media, apps, system, Shortcuts, clipboard, files, App Intents | Each action checked by an independent read: volume through AppleScript, front app through `NSWorkspace`, lock through the session state, a test Shortcut's output, the pasteboard, the received file's bytes |
docs/reviews/round2-codex.md:578:| M6 | Night, Arabic, iPad layout, settings, Diagnostics, first run polish | Screenshots of every screen in Paper and Night, English and Arabic; the section 4 measures recorded on the iPhone |
docs/reviews/round2-codex.md:580:| Experiment | USB transport through the system's device multiplexer | Pass only if it survives lock, reconnect and a phone without Xcode attached |
docs/reviews/round2-codex.md:587:- **Release cases** for held input: app killed, phone locked, Wi-Fi off, router unplugged (half-open link), app sent to the background, Mac locked. The probe must see key-up and button-up within the section 4 targets.
docs/reviews/round2-codex.md:606:- Control and video connections were not bound to one session (Codex). Session token in every secondary handshake.
docs/reviews/round2-codex.md:607:- No Mac-side approval, no per-phone permissions, sessions survived lock, destructive commands could replay, concurrent phones undefined (Codex). PAIR-3, PAIR-6, CONN-5, CONN-7, CONN-9.
docs/reviews/round2-codex.md:616:- Portrait screen too small to tap (fresh). Picture above a trackpad by default on iPhone.
docs/reviews/round2-codex.md:625:- Measures were proxies (fresh, Codex). Clock-synchronised input latency, capture-to-display pipeline latency, longest stall, named reconnect triggers, idle cost split by state.
docs/reviews/round2-codex.md:628:- Layout parity was a list of nouns (Codex). Chording, dead zones, diagonals, repeat, undo, duplicate, locking, starter layouts, per-app switching all at Launch.
docs/reviews/round2-codex.md:634:- *Codex: use a PAKE for code pairing.* CryptoKit has none, and adding one means third-party crypto. QR pairing carries a high-entropy secret and needs no PAKE; code comparison at 1.x uses a commit-then-reveal exchange and asks the user to compare on both screens.
docs/reviews/round2-codex.md:637:- *Codex: require Mac-side confirmation at first use of screen, clipboard, files, Shortcuts and power.* With per-phone permission switches granted at Allow time and the control pill naming what is in use, a second confirmation per feature adds friction for the owner without adding much safety. Kept as a possible setting.
docs/reviews/round2-codex.md:651:2. **blocker — HKDF does not turn a six-digit code into a secure TLS key.** The PIN has at most one million possibilities. A captured TLS-PSK handshake permits offline guessing; adding the Mac’s public identity to HKDF adds no entropy. Low-entropy PSKs require a PAKE. [RFC 9257](https://www.rfc-editor.org/rfc/rfc9257.html).  
docs/reviews/round2-codex.md:660:5. **major — PAD-8 is not “raw motion.”** Mouse deltas inside a `CGEvent` are still WindowServer synthetic events. Games reading IOHID/raw-device input can ignore them, and camera movement can hit screen edges. A real virtual HID requires Apple’s managed virtual-HID entitlement. [Virtual HID entitlement](https://developer.apple.com/documentation/bundleresources/entitlements/com.apple.developer.driverkit.family.hid.virtual.device?language=objc).  
docs/reviews/round2-codex.md:667:   **Fix:** Decide whether Ferry is strictly user-initiated, on-demand screen capture or needs the VNC entitlement. Prototype both on macOS 26 before committing. Include grant, denial, revocation, app-restart and protected-content behavior in the PRD.
docs/reviews/round2-codex.md:669:8. **blocker — dropping arbitrary encoded H.264 frames corrupts the dependency chain.** “Keep only the newest frame when the socket backs up” works before encoding, not after arbitrary P-frames have entered the stream. The decoder cannot use a P-frame whose reference was discarded.  
docs/reviews/round2-codex.md:678:11. **blocker — `usbmuxd` is not a supported third-party transport contract.** It is an undocumented daemon/protocol used by Apple development and device-management tooling. The plan assumes arbitrary app-port forwarding, device trust, foreground lifetime and compatibility across iOS releases without proving any of them.  
docs/reviews/round2-codex.md:679:    **Fix:** Remove USB from v1. Treat it as an experimental spike after LAN works. Prefer Network.framework peer-to-peer Wi‑Fi; only advertise USB if a real-device prototype survives lock, reconnect and App Store review constraints.
docs/reviews/round2-codex.md:693:16. **major — the lock/sleep implementation chooses weaker mechanisms than available APIs.** `pmset` is an external CLI. macOS exposes `IOPMSleepSystem` for the console user and IOPM assertions for keep-awake. A lock shortcut is synthetic and needs verification; restart/shutdown through System Events adds Automation permission and can encounter unsaved-document UI. [IOPMSleepSystem](https://developer.apple.com/documentation/iokit/1557121-iopmsleepsystem).  
docs/reviews/round2-codex.md:694:    **Fix:** Use `IOPMSleepSystem` for system sleep and IOPM assertions for awake state. Keep display sleep and lock behind tested adapters. Define success only after observing the resulting workspace/session state.
docs/reviews/round2-codex.md:696:17. **major — the Shortcuts CLI exists, but SC-1 overpromises it.** Input is file-based, output may be text or another type, and a shortcut that asks for input pauses waiting for Mac UI. Apple recommends command-line shortcuts that do not show alerts or ask for input. [Apple Shortcuts CLI guide](https://support.apple.com/en-au/guide/shortcuts-mac/apd455c82f02/mac).  
docs/reviews/round2-codex.md:697:    **Fix:** List with stable identifiers, not names; support only noninteractive shortcuts; run with a timeout and cancellation; cap input/output; return typed file output or a structured error.
docs/reviews/round2-codex.md:699:18. **blocker — the free-signing analysis is incomplete.** A Personal Team is limited to ten App IDs, three devices, three apps per device and seven-day profiles. It cannot distribute through the App Store or notarize a Mac product. Managed VNC/virtual-HID capabilities are also not a free-account plan. [Apple account limits](https://developer.apple.com/help/account/basics/about-your-developer-account).  
docs/reviews/round2-codex.md:707:20. **blocker — pairing has no explicit Mac-side approval.** A phone asks, the Mac displays a code, and possession of the code completes pairing. That does not prove the owner approved that specific phone; the phone name is attacker-controlled.  
docs/reviews/round2-codex.md:713:22. **major — the blocked-list promise is impossible as written.** After a phone’s secret is deleted, Ferry has no reliable identity with which to recognize a reinstalled or reset phone. Names and device IDs supplied before authentication are spoofable.  
docs/reviews/round2-codex.md:714:    **Fix:** Define “blocked” as revocation of a known public key. A device with a new key may pair only during a new locally initiated pairing window. Do not promise permanent hardware blocking.
docs/reviews/round2-codex.md:719:24. **blocker — the control and video connections are not cryptographically bound to one session.** Reusing the same device PSK does not establish that two independently accepted sockets belong to the same connection or even have the intended roles.  
docs/reviews/round2-codex.md:722:25. **major — reconnect semantics can replay destructive commands.** TLS protects a connection, but the application protocol says nothing about duplicate requests across reconnects. A retry could run a Shortcut, paste a file, force-quit or shut down twice.  
docs/reviews/round2-codex.md:728:27. **blocker — sessions do not terminate on lock or user switching.** Locking the Mac while Ferry retains screen, clipboard, Shortcut and input authority is a serious security failure.  
docs/reviews/round2-codex.md:729:    **Fix:** On screen lock, logout, fast-user switch or screen-saver lock: release all input, stop capture, invalidate session tokens and stop sensitive commands. Require a newly unlocked console session before reconnecting.
docs/reviews/round2-codex.md:731:28. **blocker — a paired phone receives undifferentiated total authority.** Screen capture, clipboard exfiltration, file writes, force quit, custom URL schemes, shutdown and “run any Shortcut” are not equivalent permissions. A Shortcut may send messages, delete files or execute scripts.  
docs/reviews/round2-codex.md:732:    **Fix:** Add per-phone capability grants controlled on the Mac. Require local confirmation for first screen access, clipboard pull, file receipt, Shortcuts and power actions. Allow “trackpad and keyboard only.”
docs/reviews/round2-codex.md:734:29. **major — file, clipboard and URL inputs lack defensive limits.** No maximum frame/file/image size, filename sanitisation, collision policy, disk-space check, decompression limit or URL-scheme policy exists.  
docs/reviews/round2-codex.md:735:    **Fix:** Bound every length before allocation; stream files into an isolated temporary directory; sanitize names; use exclusive creation; quarantine received files; allow `http`/`https` by default; require confirmation for other schemes.
docs/reviews/round2-codex.md:737:30. **major — the control indicator contradicts the safety goal.** The PRD says the Mac “always shows” control, but makes the only prominent pill optional. The menu bar can be hidden in full screen.  
docs/reviews/round2-codex.md:751:34. **major — the game-controller model is not good enough to claim iKontroller parity.** Missing requirements include simultaneous multitouch/chording, key-down duration, repeat, per-control dead zones, diagonal policy, joystick cancellation, orientation locking, haptic state, editor undo/redo, duplication, labels/icons and control locking.  
docs/reviews/round2-codex.md:755:    **Fix:** Ship polished Presentation, Media and WASD layouts; import/export; duplicate/edit; and per-app activation as release blockers. The blank editor is not a competitive product.
docs/reviews/round2-codex.md:760:37. **major — the presenter job is shallow.** Next, previous and black-screen shortcuts are not specified, nor are timer, notes, laser pointer/highlight, accidental-tap protection or presentation-app compatibility.  
docs/reviews/round2-codex.md:761:    **Fix:** Define a Presentation mode for Keynote, PowerPoint and browser slides with explicit bindings, timer, black screen, pointer and presenter lock.
docs/reviews/round2-codex.md:763:38. **major — the screen remote is missing expected fundamentals.** Multi-display selection is not optional for a direct-touch remote. It also lacks cursor shape/state, scaling mode, display rotation handling, protected-content messaging and clipboard-assisted drag/drop.  
docs/reviews/round2-codex.md:774:41. **blocker — P0/P1 has no usable meaning.** P0 and P1 both “ship in v1,” so every P1 is also a v1 release dependency.  
docs/reviews/round2-codex.md:777:42. **major — the launch scope needs a hard cut.** Apps, all installed-app discovery, URL launching, whole-library Shortcuts, clipboard pull, Tailscale entry, keep-awake and “any Ferry action” layouts are less important than making input, screen and controllers excellent.  
docs/reviews/round2-codex.md:778:    **Fix:** Move CONN-2, CONN-6, APP-1/2/3/6, SC-1/2, CLIP-2, SYS-4 and broad LAY-13 actions out of launch. Keep secure LAN pairing, trackpad, keyboard, screen, media and controller layouts.
docs/reviews/round2-codex.md:780:43. **blocker — several P1 security items must be P0.** QR pairing, connection history and the kill hotkey are currently secondary.  
docs/reviews/round2-codex.md:781:    **Fix:** Replace QR with high-entropy secure QR pairing and promote it, immutable recent-session history, the kill hotkey and mandatory indicator to launch blockers.
docs/reviews/round2-codex.md:794:47. **major — the glass-to-glass method is invalid.** A phone screenshot of a clock inside the stream does not independently capture when the Mac displayed that frame.  
docs/reviews/round2-codex.md:797:48. **major — reliability criteria use absolutes or omit conditions.** “Zero stuck keys,” “reconnect ≤2 s” and “screen recovers from loss” do not define trials, loss patterns, lock/sleep exceptions or failure outcome.  
docs/reviews/round2-codex.md:819:    **Fix:** Keep end-to-end tests, but add an in-memory transport, virtual clock, fault injector, parser fuzzing and property tests. Use XCUITest for supported UI automation and real devices from M1 onward.
docs/reviews/round2-codex.md:823:56. **blocker — decide distribution before implementation.** A Mac App Store build conflicts with AX control, app termination, broad file access and arbitrary Apple events; a directly distributed build requires Developer ID and notarization.  
docs/reviews/round2-codex.md:826:57. **blocker — replace PSK transport with identity-based TLS 1.3.**  
docs/reviews/round2-codex.md:829:58. **major — split the network attack surface from privileged control.** Today one process parses hostile network input and has screen, AX, clipboard, file and Automation authority.  
docs/reviews/round2-codex.md:841:62. **major — isolate long-running and bulk operations.** Shortcuts, file transfer and screenshots cannot share the latency-sensitive control stream without backpressure and cancellation problems.  
docs/reviews/round2-codex.md:842:    **Fix:** Use bounded task runners with deadlines and cancellation, temporary files and argument arrays—never a shell string. Put file and screenshot payloads on a separately flow-controlled bulk channel.
docs/reviews/round2-codex.md:859:- defining lock/concurrency/capability security;
docs/reviews/round2-codex.md:871:| PAD-10 | Landscape: the pad fills the screen and the mode bar becomes a rail on the trailing edge. | L |
docs/reviews/round2-codex.md:872:| PAD-11 | The bottom screen edge defers system gestures, and three-finger iOS editing gestures are disabled on the pad, so iOS never steals a swipe. | L |
docs/reviews/round2-codex.md:880:| KEY-3 | Mac key row above the keyboard, in pages: **Keys** (Esc, Tab, ⌘ ⌥ ⌃ ⇧, arrows, forward delete) and **Function** (F1 to F12, Home, End, Page Up, Page Down). Modifiers: tap for one press, double tap to lock. | L |
docs/reviews/round2-codex.md:882:| KEY-5 | Shortcut strip: copy, paste, cut, undo, redo, select all, find, Spotlight, new tab, close window, quit app, screenshot. Editable. | L |
docs/reviews/round2-codex.md:893:| SCR-2 | iPhone portrait default: the picture above a trackpad that drives the pointer on it. Landscape and iPad: the picture fills the screen. | L |
docs/reviews/round2-codex.md:898:| SCR-7 | The key row and keyboard work over the screen. | L |
docs/reviews/round2-codex.md:923:| APP-5 | Windows of the front app: bring forward, minimise, close, full screen; tile left, right, full. | 1.x |
docs/reviews/round2-codex.md:929:| SYS-1 | Lock the Mac. Success is reported only once the session reads as locked. | L |
docs/reviews/round2-codex.md:944:### 6.10 Clipboard and files
docs/reviews/round2-codex.md:950:| FILE-1 | Send photos and files to the Mac's Downloads folder with progress, on a separate bulk channel; names sanitised, never overwriting, marked as downloaded from elsewhere, size-capped by a setting (default 2 GB). | L |
docs/reviews/round2-codex.md:951:| FILE-2 | Browse Mac folders and fetch a file. | Later |
docs/reviews/round2-codex.md:970:| LAY-12 | Share and import layouts as `.ferrylayout` files. | Layout store (2.0) | L |
docs/reviews/round2-codex.md:977:| LAY-14 | A button can send a combination, a sequence (with delays), or a Ferry action: media, volume, app, Shortcut, lock, sleep. | L |
docs/reviews/round2-codex.md:978:| LAY-15 | Key repeat per button; labels and icons per control; lock a layout against edits; undo, redo and duplicate in the editor; orientation per layout. | L |
docs/reviews/round2-codex.md:982:| LAY-19 | Starter layouts: Presentation (Keynote, PowerPoint, Google Slides: next, back, black screen, start from here, a timer), Video (MED-6), Game (WASD). | L |
docs/reviews/round2-codex.md:989:| INT-1 | App Intents for Siri, Shortcuts and the Action button: play or pause, volume up and down, mute, lock the Mac, display off, run a pinned Mac Shortcut, open Ferry on a mode. | L |
docs/reviews/round2-codex.md:999:| HOST-3 | **Control pill**, always on while a phone is in control: floats at the top centre over every Space and full-screen app, names the phone and what it is using (pointer, screen), with Stop. | L |
docs/reviews/round2-codex.md:1003:| HOST-7 | Settings: phones (permissions, forget, block), history, start at login, pointer speed. | L |
docs/reviews/round2-codex.md:1009:Pointer speed, scroll speed, tap to click, drag lock, haptics, gesture shortcuts on or off, Follow focus mode and per-app list, autocorrect, paste path per app, screen quality, appearance (Paper, Night, follow system), paired Macs (rename, forget), Diagnostics (round trip, loss, input latency, frame rate, log export), About. Tier L.
docs/reviews/round2-codex.md:1013:Sketched in `docs/design/ferry-screens.html`.
docs/reviews/round2-codex.md:1021:6. Screen: picture above a trackpad in portrait; full screen in landscape; Touch or Trackpad switch; zoom; display and quality.
docs/reviews/round2-codex.md:1025:10. More (sheet from the top band): system tiles, Shortcuts, clipboard and files, Settings.
docs/reviews/round2-codex.md:1043:- **Type.** Thmanyah Serif Display Light for titles; Thmanyah Sans 400 and 500 for everything else; SF Mono only for addresses and Diagnostics. Loom's size table, in points, scaled with Dynamic Type on list and text screens.
docs/reviews/round2-codex.md:1068:│                           │  bulk: TCP + Noise    │  Capture + encoder           │
docs/reviews/round2-codex.md:1077:**Transport.** Network.framework TCP with no delay, Bonjour service `_ferry._tcp`. Three connections per session: **control** (input, commands, events), **video** (screen frames), **bulk** (files, artwork, icons). The control channel is never delayed by the other two.
docs/reviews/round2-codex.md:1083:- **Channel binding.** After the control handshake, Ferry Host issues a random 32-byte session token over the encrypted channel. The video and bulk handshakes carry it in their first payload, with their role, so they are bound to that session.
docs/reviews/round2-codex.md:1085:- **Policy.** Every command is checked against the phone's permissions (PAIR-6) and the Mac's lock state (CONN-7) in one place before it runs.
docs/reviews/round2-codex.md:1087:**Wire schema.** A frame is `u32 length · u8 type · payload`, inside the Noise transport (frames over 65,519 bytes are split across Noise messages). Hot input (pointer, scroll, key, button, heartbeat) is compact binary with a sequence number and touch timestamp. Everything else is versioned JSON through Codable with request IDs. Session states: hello (versions and capabilities), active, paused, locked, closing. Each side sends a capability map (which controls work here) and the phone disables what is missing.
docs/reviews/round2-codex.md:1097:**System.** Lock by the system lock shortcut, confirmed by reading the session state; display off by `pmset displaysleepnow`; sleep by the power management call; restart and shut down through System Events; keep awake by a power assertion; battery from power sources.
docs/reviews/round2-codex.md:1099:**Shortcuts.** The `shortcuts` command line tool, run with an argument array (never a shell string), input and output through temporary files, a 60 s timeout and cancellation.
docs/reviews/round2-codex.md:1117:- **Accessibility.** VoiceOver labels on every control, Dynamic Type on list and text screens, Reduce Motion honoured.
docs/reviews/round2-codex.md:1127:| Screen Recording reminders | macOS asks users to reconfirm screen recording periodically for apps that capture without the system picker | Explain it in first run; Screen shows a clear message when the grant is missing. The persistent-capture entitlement for remote-control apps is requested at the release phase. |
docs/reviews/round2-codex.md:1144:| M3 | Media, apps, system, Shortcuts, clipboard, files, App Intents | Each action checked by an independent read: volume through AppleScript, front app through `NSWorkspace`, lock through the session state, a test Shortcut's output, the pasteboard, the received file's bytes |
docs/reviews/round2-codex.md:1147:| M6 | Night, Arabic, iPad layout, settings, Diagnostics, first run polish | Screenshots of every screen in Paper and Night, English and Arabic; the section 4 measures recorded on the iPhone |
docs/reviews/round2-codex.md:1149:| Experiment | USB transport through the system's device multiplexer | Pass only if it survives lock, reconnect and a phone without Xcode attached |
docs/reviews/round2-codex.md:1156:- **Release cases** for held input: app killed, phone locked, Wi-Fi off, router unplugged (half-open link), app sent to the background, Mac locked. The probe must see key-up and button-up within the section 4 targets.
docs/reviews/round2-codex.md:1175:- Control and video connections were not bound to one session (Codex). Session token in every secondary handshake.
docs/reviews/round2-codex.md:1176:- No Mac-side approval, no per-phone permissions, sessions survived lock, destructive commands could replay, concurrent phones undefined (Codex). PAIR-3, PAIR-6, CONN-5, CONN-7, CONN-9.
docs/reviews/round2-codex.md:1185:- Portrait screen too small to tap (fresh). Picture above a trackpad by default on iPhone.
docs/reviews/round2-codex.md:1194:- Measures were proxies (fresh, Codex). Clock-synchronised input latency, capture-to-display pipeline latency, longest stall, named reconnect triggers, idle cost split by state.
docs/reviews/round2-codex.md:1197:- Layout parity was a list of nouns (Codex). Chording, dead zones, diagonals, repeat, undo, duplicate, locking, starter layouts, per-app switching all at Launch.
docs/reviews/round2-codex.md:1203:- *Codex: use a PAKE for code pairing.* CryptoKit has none, and adding one means third-party crypto. QR pairing carries a high-entropy secret and needs no PAKE; code comparison at 1.x uses a commit-then-reveal exchange and asks the user to compare on both screens.
docs/reviews/round2-codex.md:1206:- *Codex: require Mac-side confirmation at first use of screen, clipboard, files, Shortcuts and power.* With per-phone permission switches granted at Allow time and the control pill naming what is in use, a second confirmation per feature adds friction for the owner without adding much safety. Kept as a possible setting.
docs/reviews/round2-codex.md:1220:2. **blocker — HKDF does not turn a six-digit code into a secure TLS key.** The PIN has at most one million possibilities. A captured TLS-PSK handshake permits offline guessing; adding the Mac’s public identity to HKDF adds no entropy. Low-entropy PSKs require a PAKE. [RFC 9257](https://www.rfc-editor.org/rfc/rfc9257.html).  
docs/reviews/round2-codex.md:1229:5. **major — PAD-8 is not “raw motion.”** Mouse deltas inside a `CGEvent` are still WindowServer synthetic events. Games reading IOHID/raw-device input can ignore them, and camera movement can hit screen edges. A real virtual HID requires Apple’s managed virtual-HID entitlement. [Virtual HID entitlement](https://developer.apple.com/documentation/bundleresources/entitlements/com.apple.developer.driverkit.family.hid.virtual.device?language=objc).  
docs/reviews/round2-codex.md:1236:   **Fix:** Decide whether Ferry is strictly user-initiated, on-demand screen capture or needs the VNC entitlement. Prototype both on macOS 26 before committing. Include grant, denial, revocation, app-restart and protected-content behavior in the PRD.
docs/reviews/round2-codex.md:1238:8. **blocker — dropping arbitrary encoded H.264 frames corrupts the dependency chain.** “Keep only the newest frame when the socket backs up” works before encoding, not after arbitrary P-frames have entered the stream. The decoder cannot use a P-frame whose reference was discarded.  
docs/reviews/round2-codex.md:1247:11. **blocker — `usbmuxd` is not a supported third-party transport contract.** It is an undocumented daemon/protocol used by Apple development and device-management tooling. The plan assumes arbitrary app-port forwarding, device trust, foreground lifetime and compatibility across iOS releases without proving any of them.  
docs/reviews/round2-codex.md:1248:    **Fix:** Remove USB from v1. Treat it as an experimental spike after LAN works. Prefer Network.framework peer-to-peer Wi‑Fi; only advertise USB if a real-device prototype survives lock, reconnect and App Store review constraints.
docs/reviews/round2-codex.md:1262:16. **major — the lock/sleep implementation chooses weaker mechanisms than available APIs.** `pmset` is an external CLI. macOS exposes `IOPMSleepSystem` for the console user and IOPM assertions for keep-awake. A lock shortcut is synthetic and needs verification; restart/shutdown through System Events adds Automation permission and can encounter unsaved-document UI. [IOPMSleepSystem](https://developer.apple.com/documentation/iokit/1557121-iopmsleepsystem).  
docs/reviews/round2-codex.md:1263:    **Fix:** Use `IOPMSleepSystem` for system sleep and IOPM assertions for awake state. Keep display sleep and lock behind tested adapters. Define success only after observing the resulting workspace/session state.
docs/reviews/round2-codex.md:1265:17. **major — the Shortcuts CLI exists, but SC-1 overpromises it.** Input is file-based, output may be text or another type, and a shortcut that asks for input pauses waiting for Mac UI. Apple recommends command-line shortcuts that do not show alerts or ask for input. [Apple Shortcuts CLI guide](https://support.apple.com/en-au/guide/shortcuts-mac/apd455c82f02/mac).  
docs/reviews/round2-codex.md:1266:    **Fix:** List with stable identifiers, not names; support only noninteractive shortcuts; run with a timeout and cancellation; cap input/output; return typed file output or a structured error.
docs/reviews/round2-codex.md:1268:18. **blocker — the free-signing analysis is incomplete.** A Personal Team is limited to ten App IDs, three devices, three apps per device and seven-day profiles. It cannot distribute through the App Store or notarize a Mac product. Managed VNC/virtual-HID capabilities are also not a free-account plan. [Apple account limits](https://developer.apple.com/help/account/basics/about-your-developer-account).  
docs/reviews/round2-codex.md:1276:20. **blocker — pairing has no explicit Mac-side approval.** A phone asks, the Mac displays a code, and possession of the code completes pairing. That does not prove the owner approved that specific phone; the phone name is attacker-controlled.  
docs/reviews/round2-codex.md:1283:I’ve finished the document crosswalk. The biggest remaining risks are not the choice of Noise itself; they’re lifecycle details around secondary-channel tokens/lock transitions and a data-loss edge in the new shadow-buffer typing model. I’m validating those against the protocol and platform contracts now.
docs/reviews/round2-codex.md:1301:   105	Tiers: **L** is Launch, built in this build and blocks Ferry's first version. **1.x** follows Launch. **Later** is planned beyond that.
docs/reviews/round2-codex.md:1311:   115	| PAIR-5 | Forgetting a phone deletes its key on the Mac. Blocking keeps its key on a block list so that key is refused at once. (A reset phone has a new key, so blocking cannot follow it; it can still only pair through a new QR at the Mac.) | L |
docs/reviews/round2-codex.md:1312:   116	| PAIR-6 | Per-phone permissions, set at Allow time and changed in Settings: Pointer and keyboard (always on), Screen, Clipboard, Files, Shortcuts, Power (lock, sleep, restart, shut down), Apps (launch and quit). | L |
docs/reviews/round2-codex.md:1315:   119	| PAIR-9 | Pairing by comparing a six-digit code shown on both screens, for when the camera cannot be used. | 1.x |
docs/reviews/round2-codex.md:1322:   126	| CONN-2 | Manual address (IP or hostname plus port) for networks that block discovery and for Tailscale. Unknown keys are refused there exactly as on Bonjour. | L |
docs/reviews/round2-codex.md:1327:   131	| CONN-7 | When the Mac locks, logs out or switches user: Ferry Host releases input, stops the screen stream and refuses everything except media keys, volume, display sleep and sleep. The phone shows "Mac is locked". | L |
docs/reviews/round2-codex.md:1329:   133	| CONN-9 | Commands that change things (quit, force quit, Shortcuts, power, file send) carry a request ID; Ferry Host never runs one ID twice, and the phone never resends them after a reconnect. | L |
docs/reviews/round2-codex.md:1338:   142	| PAD-2 | Tap to click; two-finger tap to right click; tap then hold and move to drag; drag lock option. Ferry Host sets click counts itself so double and triple clicks select words and lines. | L |
docs/reviews/round2-codex.md:1346:   150	| PAD-10 | Landscape: the pad fills the screen and the mode bar becomes a rail on the trailing edge. | L |
docs/reviews/round2-codex.md:1347:   151	| PAD-11 | The bottom screen edge defers system gestures, and three-finger iOS editing gestures are disabled on the pad, so iOS never steals a swipe. | L |
docs/reviews/round2-codex.md:1355:   159	| KEY-3 | Mac key row above the keyboard, in pages: **Keys** (Esc, Tab, ⌘ ⌥ ⌃ ⇧, arrows, forward delete) and **Function** (F1 to F12, Home, End, Page Up, Page Down). Modifiers: tap for one press, double tap to lock. | L |
docs/reviews/round2-codex.md:1357:   161	| KEY-5 | Shortcut strip: copy, paste, cut, undo, redo, select all, find, Spotlight, new tab, close window, quit app, screenshot. Editable. | L |
docs/reviews/round2-codex.md:1368:   172	| SCR-2 | iPhone portrait default: the picture above a trackpad that drives the pointer on it. Landscape and iPad: the picture fills the screen. | L |
docs/reviews/round2-codex.md:1381:   347	│                           │  bulk: TCP + Noise    │  Capture + encoder           │
docs/reviews/round2-codex.md:1390:   356	**Transport.** Network.framework TCP with no delay, Bonjour service `_ferry._tcp`. Three connections per session: **control** (input, commands, events), **video** (screen frames), **bulk** (files, artwork, icons). The control channel is never delayed by the other two.
docs/reviews/round2-codex.md:1396:   362	- **Channel binding.** After the control handshake, Ferry Host issues a random 32-byte session token over the encrypted channel. The video and bulk handshakes carry it in their first payload, with their role, so they are bound to that session.
docs/reviews/round2-codex.md:1398:   364	- **Policy.** Every command is checked against the phone's permissions (PAIR-6) and the Mac's lock state (CONN-7) in one place before it runs.
docs/reviews/round2-codex.md:1400:   366	**Wire schema.** A frame is `u32 length · u8 type · payload`, inside the Noise transport (frames over 65,519 bytes are split across Noise messages). Hot input (pointer, scroll, key, button, heartbeat) is compact binary with a sequence number and touch timestamp. Everything else is versioned JSON through Codable with request IDs. Session states: hello (versions and capabilities), active, paused, locked, closing. Each side sends a capability map (which controls work here) and the phone disables what is missing.
docs/reviews/round2-codex.md:1410:   376	**System.** Lock by the system lock shortcut, confirmed by reading the session state; display off by `pmset displaysleepnow`; sleep by the power management call; restart and shut down through System Events; keep awake by a power assertion; battery from power sources.
docs/reviews/round2-codex.md:1412:   378	**Shortcuts.** The `shortcuts` command line tool, run with an argument array (never a shell string), input and output through temporary files, a 60 s timeout and cancellation.
docs/reviews/round2-codex.md:1419:   398	| Screen Recording reminders | macOS asks users to reconfirm screen recording periodically for apps that capture without the system picker | Explain it in first run; Screen shows a clear message when the grant is missing. The persistent-capture entitlement for remote-control apps is requested at the release phase. |

exec
/bin/zsh -lc "rg -n 'KeyboardBridge|marked|TypingShadow|keyboardClosed|typingEpoch|epochResets' Ferry FerryKit FerryHost -g '*.swift'" in /Users/hatim/Desktop/ferry
exec
/bin/zsh -lc "find . -maxdepth 3 -type d -name '*Tests*' -print" in /Users/hatim/Desktop/ferry
 succeeded in 0ms:
./FerryKit/Tests
./FerryKit/Tests/FerryKitTests

 succeeded in 0ms:
FerryHost/Session/HostCore.swift:59:    private var typingEpoch: UInt32 = 1
FerryHost/Session/HostCore.swift:305:    var currentEpoch: UInt32 { queue.sync { typingEpoch } }
FerryHost/Session/HostCore.swift:310:            typingEpoch &+= 1
FerryHost/Session/HostCore.swift:311:            let e = typingEpoch
FerryHost/Session/HostCore.swift:312:            for s in controls.values { s.send(event: .typingEpoch(e)) }
FerryHost/Session/ControlSession.swift:122:        send(event: .typingEpoch(core.currentEpoch))
FerryHost/Session/CommandRouter.swift:100:        case .keyboardClosed:
Ferry/Connection/MacConnection.swift:32:    private(set) var typingEpoch: UInt32 = 0
Ferry/Connection/MacConnection.swift:34:    private(set) var epochResets = 0
Ferry/Connection/MacConnection.swift:227:        case .typingEpoch(let n):
Ferry/Connection/MacConnection.swift:228:            typingEpoch = n
Ferry/Connection/MacConnection.swift:229:            epochResets += 1
Ferry/Connection/MacConnection.swift:239:            epochResets += 1
Ferry/Modes/Keyboard.swift:7:struct KeyboardBridge: UIViewRepresentable {
Ferry/Modes/Keyboard.swift:19:        let resets = model.connection?.epochResets ?? 0
Ferry/Modes/Keyboard.swift:20:        let epoch = model.connection?.typingEpoch ?? 0
Ferry/Modes/Keyboard.swift:59:        AppModel.shared.connection?.perform(.keyboardClosed(fieldID: field.id))
Ferry/Modes/Keyboard.swift:65:    private var shadow = TypingShadow()
Ferry/Modes/Keyboard.swift:96:        if !text.isEmpty, markedTextRange == nil { text = "" }
Ferry/Modes/Keyboard.swift:106:        guard !inDelete, markedTextRange == nil else { return }
Ferry/Modes/Keyboard.swift:118:        if markedTextRange != nil { return }
Ferry/Modes/Keyboard.swift:161:                    if let f = model.connection?.focus { KeyboardBridge.userClosed(f) }
FerryHost/Files/FileReceiver.swift:5:/// Writes files from the phone into ~/Downloads (PRD FILE-1): names sanitised, never overwriting, marked as
Ferry/Modes/More.swift:111:                        Text("Files go to the Downloads folder on the Mac, marked as coming from this phone.")
Ferry/Modes/MainShell.swift:34:            if model.keyboardOpen { KeyboardBridge().frame(width: 1, height: 1).opacity(0.01) }
Ferry/Modes/MainShell.swift:36:        .onChange(of: model.connection?.focus) { _, field in KeyboardBridge.focusChanged(field) }
Ferry/Modes/MainShell.swift:122:                if !model.keyboardOpen, let f = model.connection?.focus { KeyboardBridge.userClosed(f) }
FerryKit/Sources/FerryKit/Text/TypingShadow.swift:24:public struct TypingShadow: Sendable, Equatable {
FerryKit/Sources/FerryKit/Text/TypingShadow.swift:79:        return TypingShadow.split(epoch: epoch, delete: delete, insert: insert)
FerryKit/Sources/FerryKit/Wire/Commands.swift:47:    case keyboardClosed(fieldID: String)
FerryKit/Sources/FerryKit/Wire/Commands.swift:81:        case .systemStatus, .cancel, .takeOver, .keyboardClosed: []
FerryKit/Sources/FerryKit/Wire/Commands.swift:279:    case typingEpoch(UInt32)
FerryKit/Tests/FerryKitTests/TypingShadowTests.swift:51:struct TypingShadowTests {
FerryKit/Tests/FerryKitTests/TypingShadowTests.swift:58:        var s = TypingShadow()
FerryKit/Tests/FerryKitTests/TypingShadowTests.swift:68:        var s = TypingShadow()
FerryKit/Tests/FerryKitTests/TypingShadowTests.swift:78:        var s = TypingShadow(epoch: 4)
FerryKit/Tests/FerryKitTests/TypingShadowTests.swift:88:        var t = TypingShadow()
FerryKit/Tests/FerryKitTests/TypingShadowTests.swift:97:        var s = TypingShadow()
FerryKit/Tests/FerryKitTests/TypingShadowTests.swift:106:        var s = TypingShadow()
FerryKit/Tests/FerryKitTests/TypingShadowTests.swift:124:        var s = TypingShadow()
FerryKit/Tests/FerryKitTests/TypingShadowTests.swift:135:        var s = TypingShadow(epoch: 1)
FerryKit/Tests/FerryKitTests/TypingShadowTests.swift:149:        var s = TypingShadow()
FerryKit/Tests/FerryKitTests/TypingShadowTests.swift:158:        var s = TypingShadow(limitToCurrentWord: true)
FerryKit/Tests/FerryKitTests/TypingShadowTests.swift:167:        var s = TypingShadow(limitToCurrentWord: true)
FerryKit/Tests/FerryKitTests/TypingShadowTests.swift:176:        var s = TypingShadow(limitToCurrentWord: true)
FerryKit/Tests/FerryKitTests/TypingShadowTests.swift:186:        var t = TypingShadow(limitToCurrentWord: true)
FerryKit/Tests/FerryKitTests/TypingShadowTests.swift:193:        var s = TypingShadow(limitToCurrentWord: true)
FerryKit/Tests/FerryKitTests/TypingShadowTests.swift:216:        var s = TypingShadow(epoch: 3)
FerryKit/Tests/FerryKitTests/TypingShadowTests.swift:241:        var s = TypingShadow()
FerryKit/Tests/FerryKitTests/TypingShadowTests.swift:243:        var t = TypingShadow()
FerryKit/Tests/FerryKitTests/TypingShadowTests.swift:250:        var s = TypingShadow()
FerryKit/Tests/FerryKitTests/TypingShadowTests.swift:295:        var s = TypingShadow(epoch: 0)
FerryKit/Tests/FerryKitTests/TypingShadowTests.swift:317:        var s = TypingShadow(epoch: 0, limitToCurrentWord: true)
FerryKit/Tests/FerryKitTests/WireCommandsTests.swift:32:        .keyboardClosed(fieldID: "pid:123/AXTextField/7"),
FerryKit/Tests/FerryKitTests/WireCommandsTests.swift:67:        case .keyboardClosed: "keyboardClosed"
FerryKit/Tests/FerryKitTests/WireCommandsTests.swift:120:            (.systemStatus, []), (.cancel(requestID: 1), []), (.takeOver, []), (.keyboardClosed(fieldID: "f"), []),
FerryKit/Tests/FerryKitTests/WireCommandsTests.swift:138:                                  .startScreen(Self.screen), .requestKeyframe, .keyboardClosed(fieldID: "f"), .takeOver, .openBulk]
FerryKit/Tests/FerryKitTests/WireCommandsTests.swift:231:        .typingEpoch(0), .typingEpoch(.max),
FerryKit/Tests/FerryKitTests/WireCommandsTests.swift:250:        case .typingEpoch: "typingEpoch"

hook: PreToolUse
hook: PreToolUse
hook: PreToolUse
hook: PreToolUse
hook: PreToolUse Completed
hook: PreToolUse Completed
hook: PreToolUse Completed
hook: PreToolUse Completed
exec
/bin/zsh -lc "rg -n 'maxSize|2 GB|file.*size|size cap|UserDefaults.*file|download' FerryHost Ferry -g '*.swift'" in /Users/hatim/Desktop/ferry
exec
/bin/zsh -lc "nl -ba FerryKit/Sources/FerryKit/Text/TypingShadow.swift | sed -n '1,120p'; rg -n 'struct KeyCode|enum KeyCode|static let tab|returnKey|navigation' FerryKit/Sources/FerryKit -g '*.swift'" in /Users/hatim/Desktop/ferry
exec
/bin/zsh -lc "rg -n 'pairing|Pairing|window' FerryHost/App FerryHost/Pairing FerryHost -g '*.swift' | head -n 120" in /Users/hatim/Desktop/ferry
 succeeded in 0ms:
Ferry/Modes/More.swift:135:                    model.files.add(name: "Photo \(stamp) \(i + 1).\(ext)", source: .data(data), size: UInt64(data.count))
Ferry/Modes/More.swift:145:                model.files.add(name: url.lastPathComponent, source: .file(url), size: size)
FerryHost/Files/FileReceiver.swift:6:/// downloaded from elsewhere, size-capped, and checked against the phone's SHA-256 before they appear.
FerryHost/Files/FileReceiver.swift:8:    static let maxSize: UInt64 = 2 * 1024 * 1024 * 1024
FerryHost/Files/FileReceiver.swift:29:    private var downloads: URL { FileManager.default.urls(for: .downloadsDirectory, in: .userDomainMask)[0] }
FerryHost/Files/FileReceiver.swift:35:                guard size <= FileReceiver.maxSize else { reply(.failed(id: id, message: "Files over 2 GB do not go across.")); return }
FerryHost/Files/FileReceiver.swift:36:                let values = try? downloads.resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey])
FerryHost/Files/FileReceiver.swift:41:                let temp = downloads.appendingPathComponent(".ferry-\(UUID().uuidString).partial")
FerryHost/Files/FileReceiver.swift:47:                files[id] = Incoming(name: BulkMessage.safeName(name), size: size, handle: h, temp: temp)
FerryHost/Files/FileReceiver.swift:49:                guard var f = files[id], offset == f.received, f.received + UInt64(data.count) <= f.size else {
FerryHost/Files/FileReceiver.swift:73:                    HostLog.write("file saved \(final.lastPathComponent) (\(f.size) bytes)")
FerryHost/Files/FileReceiver.swift:103:        var candidate = downloads.appendingPathComponent(name)
FerryHost/Files/FileReceiver.swift:106:            candidate = downloads.appendingPathComponent(ext.isEmpty ? "\(base) \(n)" : "\(base) \(n).\(ext)")
FerryHost/Files/FileReceiver.swift:112:    /// Marks the file as downloaded from another device, as Safari and AirDrop do.
Ferry/Modes/Layouts/LayoutLibrary.swift:125:            if let size = try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize, size > Layout.maxFileBytes {

 succeeded in 0ms:
     1	import Foundation
     2	
     3	/// One typing edit for the Mac: delete characters Ferry typed earlier in this epoch, then insert text.
     4	public struct TextEdit: Sendable, Equatable {
     5	    public var epoch: UInt32
     6	    public var delete: Int
     7	    public var insert: String
     8	
     9	    public init(epoch: UInt32, delete: Int, insert: String) {
    10	        self.epoch = epoch
    11	        self.delete = delete
    12	        self.insert = insert
    13	    }
    14	
    15	    public var inputEvent: InputEvent { .text(epoch: epoch, delete: UInt16(clamping: delete), insert: insert) }
    16	}
    17	
    18	/// The phone's record of what Ferry typed in the current typing epoch (PRD KEY-1).
    19	///
    20	/// The phone's hidden text field always holds exactly `text`. Whenever the field changes (and no text is still
    21	/// being composed), `update(to:)` turns the change into edits: backspaces for what changed at the end, then the
    22	/// new characters. Deletes never reach past the start of the epoch, and in fields that do not report their
    23	/// selection, never past the start of the current word.
    24	public struct TypingShadow: Sendable, Equatable {
    25	    public private(set) var epoch: UInt32
    26	    public private(set) var text: String = ""
    27	    /// Set when the focused Mac field does not report its selection.
    28	    public var limitToCurrentWord: Bool
    29	    /// Leading characters of `text` that are no longer where the Mac holds them, because an insert-only edit left
    30	    /// the old characters in place there; nothing up to here may be deleted.
    31	    private var protectedCount = 0
    32	
    33	    public init(epoch: UInt32 = 0, limitToCurrentWord: Bool = false) {
    34	        self.epoch = epoch
    35	        self.limitToCurrentWord = limitToCurrentWord
    36	    }
    37	
    38	    /// Starts a new epoch: the Mac's caret may have moved, so nothing typed before may be deleted.
    39	    public mutating func reset(epoch: UInt32) {
    40	        self.epoch = epoch
    41	        text = ""
    42	        protectedCount = 0
    43	    }
    44	
    45	    /// Records a change the phone already sent another way (an explicit backspace key), without emitting edits.
    46	    public mutating func adopt(_ newText: String) {
    47	        text = newText
    48	        protectedCount = min(protectedCount, newText.count)
    49	    }
    50	
    51	    /// How many characters at the end of `text` may still be deleted.
    52	    public var deletableCount: Int {
    53	        let unprotected = text.count - protectedCount
    54	        guard limitToCurrentWord else { return unprotected }
    55	        var n = 0
    56	        for ch in text.reversed() {
    57	            if n == unprotected || ch.isWhitespace || ch.isNewline { break }
    58	            n += 1
    59	        }
    60	        return n
    61	    }
    62	
    63	    /// The field now reads `newText`. Returns the edits to send, in order (long inserts are split).
    64	    public mutating func update(to newText: String) -> [TextEdit] {
    65	        guard newText != text else { return [] }
    66	        let old = Array(text), new = Array(newText)
    67	        var p = 0
    68	        while p < old.count, p < new.count, old[p] == new[p] { p += 1 }
    69	        var delete = old.count - p
    70	        var insert = String(new[p...])
    71	        if delete > deletableCount {
    72	            // Would delete text that may not be Ferry's: send the new characters without deleting.
    73	            delete = 0
    74	            insert = String(new[p...])
    75	            // The Mac still holds old[p...] before this insert, so only the inserted characters line up from here.
    76	            protectedCount = p
    77	        }
    78	        text = newText
    79	        return TypingShadow.split(epoch: epoch, delete: delete, insert: insert)
    80	    }
    81	
    82	    /// Splits an insert into pieces that fit one input frame, on character boundaries.
    83	    static func split(epoch: UInt32, delete: Int, insert: String) -> [TextEdit] {
    84	        var edits: [TextEdit] = []
    85	        // An edit on the wire deletes at most UInt16.max characters; send any excess as delete-only edits first.
    86	        var delete = delete
    87	        while delete > Int(UInt16.max) {
    88	            edits.append(TextEdit(epoch: epoch, delete: Int(UInt16.max), insert: ""))
    89	            delete -= Int(UInt16.max)
    90	        }
    91	        var current = ""
    92	        var bytes = 0
    93	        var first = true
    94	        for ch in insert {
    95	            let n = String(ch).utf8.count
    96	            if bytes + n > InputMessage.maxTextBytes, !current.isEmpty {
    97	                edits.append(TextEdit(epoch: epoch, delete: first ? delete : 0, insert: current))
    98	                first = false
    99	                current = ""
   100	                bytes = 0
   101	            }
   102	            current.append(ch)
   103	            bytes += n
   104	        }
   105	        if !current.isEmpty || first {
   106	            edits.append(TextEdit(epoch: epoch, delete: first ? delete : 0, insert: current))
   107	        }
   108	        return edits.filter { $0.delete > 0 || !$0.insert.isEmpty }
   109	    }
   110	}
FerryKit/Sources/FerryKit/Wire/KeyCodes.swift:4:public enum KeyCode {
FerryKit/Sources/FerryKit/Wire/KeyCodes.swift:16:    public static let returnKey: UInt16 = 0x24, tab: UInt16 = 0x30, space: UInt16 = 0x31, delete: UInt16 = 0x33
FerryKit/Sources/FerryKit/Wire/KeyCodes.swift:31:    public static let navigation: Set<UInt16> = [returnKey, tab, escape, left, right, up, down, home, end, pageUp, pageDown]
FerryKit/Sources/FerryKit/Wire/KeyCodes.swift:47:            returnKey: "return", tab: "tab", space: "space", delete: "delete", escape: "esc",
FerryKit/Sources/FerryKit/Layout/StickMapping.swift:119:        ("Keys", [space, returnKey, tab, escape, delete, forwardDelete, capsLock]),
FerryKit/Sources/FerryKit/Layout/StickMapping.swift:139:        case returnKey: "Return"

 succeeded in 0ms:
rg: FerryHost/Pairing: No such file or directory (os error 2)
FerryHost/Session/PairSession.swift:4:/// One pairing attempt: token check in the first transport message, then the Allow sheet (PRD PAIR-3).
FerryHost/Session/PairSession.swift:44:              hello.role == .pair, let token = hello.pairingToken else {
FerryHost/Session/PairSession.swift:53:            channel.send(.event, json: HostEvent.pairing(.waitingForAllow))
FerryHost/Session/PairSession.swift:58:            channel.send(Frame(.goodbye, (try? WireJSON.encode(Goodbye(.tokenInvalid, "This pairing code is no longer valid. Start pairing again on the Mac."))) ?? Data()), thenClose: true)
FerryHost/Session/PairSession.swift:62:    func finish(_ status: PairingStatus) {
FerryHost/Session/PairSession.swift:64:        channel.send(Frame(.event, (try? WireJSON.encode(HostEvent.pairing(status))) ?? Data()), thenClose: true)
FerryHost/App/HostController.swift:14:    var pairingURL: URL?
FerryHost/App/HostController.swift:15:    var pairingExpires: Date?
FerryHost/App/HostController.swift:25:    let windows = WindowManager()
FerryHost/App/HostController.swift:60:        if !permissions.allRequired { DispatchQueue.main.async { self.windows.showFirstRun() } }
FerryHost/App/HostController.swift:72:            if s.isEmpty { windows.hidePill() } else { windows.showPill() }
FerryHost/App/HostController.swift:73:        case .pairingOpened(let url, let expires):
FerryHost/App/HostController.swift:74:            pairingURL = url
FerryHost/App/HostController.swift:75:            pairingExpires = expires
FerryHost/App/HostController.swift:76:            windows.showPair()
FerryHost/App/HostController.swift:77:            HostLog.write("pairing opened")
FerryHost/App/HostController.swift:79:        case .pairingClosed:
FerryHost/App/HostController.swift:80:            pairingURL = nil
FerryHost/App/HostController.swift:81:            pairingExpires = nil
FerryHost/App/HostController.swift:82:            if allow == nil { windows.closePair() }
FerryHost/App/HostController.swift:85:            windows.showAllow()
FerryHost/App/HostController.swift:90:            windows.closeAllow()
FerryHost/App/HostController.swift:95:            windows.closeAllow()
FerryHost/App/HostController.swift:96:            windows.closePair()
FerryHost/App/HostController.swift:104:            windows.pillActivity()
FerryHost/App/HostController.swift:112:    func openPairing() { core?.openPairing() }
FerryHost/App/HostController.swift:113:    func cancelPairing() { core?.closePairing(); windows.closePair() }
FerryHost/App/HostController.swift:118:        if !ok { allow = nil; windows.closeAllow() }
FerryHost/Session/HostServer.swift:89:    /// The Mac's addresses on active interfaces, for the pairing QR code.
FerryHost/App/TestHooks.swift:4:/// Debug-only automation for test runs: opens pairing and answers the Allow sheet without clicks.
FerryHost/App/TestHooks.swift:17:                    host.openPairing()
FerryHost/App/TestHooks.swift:36:    /// Debug builds log the pairing link so the simulator (which has no camera) can open it.
FerryHost/App/FerryHostApp.swift:16:        .menuBarExtraStyle(.window)
FerryHost/App/HostController.swift:14:    var pairingURL: URL?
FerryHost/App/HostController.swift:15:    var pairingExpires: Date?
FerryHost/App/HostController.swift:25:    let windows = WindowManager()
FerryHost/App/HostController.swift:60:        if !permissions.allRequired { DispatchQueue.main.async { self.windows.showFirstRun() } }
FerryHost/App/HostController.swift:72:            if s.isEmpty { windows.hidePill() } else { windows.showPill() }
FerryHost/App/HostController.swift:73:        case .pairingOpened(let url, let expires):
FerryHost/App/HostController.swift:74:            pairingURL = url
FerryHost/App/HostController.swift:75:            pairingExpires = expires
FerryHost/App/HostController.swift:76:            windows.showPair()
FerryHost/App/HostController.swift:77:            HostLog.write("pairing opened")
FerryHost/App/HostController.swift:79:        case .pairingClosed:
FerryHost/App/HostController.swift:80:            pairingURL = nil
FerryHost/App/HostController.swift:81:            pairingExpires = nil
FerryHost/App/HostController.swift:82:            if allow == nil { windows.closePair() }
FerryHost/App/HostController.swift:85:            windows.showAllow()
FerryHost/App/HostController.swift:90:            windows.closeAllow()
FerryHost/App/HostController.swift:95:            windows.closeAllow()
FerryHost/App/HostController.swift:96:            windows.closePair()
FerryHost/App/HostController.swift:104:            windows.pillActivity()
FerryHost/App/HostController.swift:112:    func openPairing() { core?.openPairing() }
FerryHost/App/HostController.swift:113:    func cancelPairing() { core?.closePairing(); windows.closePair() }
FerryHost/App/HostController.swift:118:        if !ok { allow = nil; windows.closeAllow() }
FerryHost/App/TestHooks.swift:4:/// Debug-only automation for test runs: opens pairing and answers the Allow sheet without clicks.
FerryHost/App/TestHooks.swift:17:                    host.openPairing()
FerryHost/App/TestHooks.swift:36:    /// Debug builds log the pairing link so the simulator (which has no camera) can open it.
FerryHost/Session/HostCore.swift:5:/// What the menu, pill and windows need to know, sent to the main thread in order.
FerryHost/Session/HostCore.swift:9:    case pairingOpened(invite: URL, expiresAt: Date)
FerryHost/Session/HostCore.swift:10:    case pairingClosed
FerryHost/Session/HostCore.swift:36:/// Everything Ferry Host does for phones. Sessions, pairing and policy live on `queue`; input runs on the
FerryHost/Session/HostCore.swift:56:    private var pairing: PairingWindow?
FerryHost/Session/HostCore.swift:58:    private var backoff: PairingBackoff
FerryHost/Session/HostCore.swift:77:        if let d = UserDefaults.standard.data(forKey: "pairingBackoff"), let b = try? JSONDecoder().decode(PairingBackoff.self, from: d) {
FerryHost/Session/HostCore.swift:80:            backoff = PairingBackoff()
FerryHost/Session/HostCore.swift:135:            return queue.sync { pairing?.isOpen == true && !(pairing?.isExpired(at: now) ?? true) && !backoff.isBlocked(at: wallNow) }
FerryHost/Session/HostCore.swift:142:    /// The pairing backoff is saved across restarts and reboots, so it runs on the wall clock.
FerryHost/Session/HostCore.swift:144:    /// Recently consumed pairing tokens: a match is always reported as reuse, even after the window closed.
FerryHost/Session/HostCore.swift:266:        let token = PairingWindow.randomToken() + PairingWindow.randomToken()
FerryHost/Session/HostCore.swift:382:    // MARK: Pairing (PRD PAIR-2, PAIR-3)
FerryHost/Session/HostCore.swift:384:    func openPairing() {
FerryHost/Session/HostCore.swift:386:            let window: PairingWindow
FerryHost/Session/HostCore.swift:387:            if pairing?.isOpen == true, let p = pairing, !p.isExpired(at: now) { window = p } else { window = PairingWindow(now: now) }
FerryHost/Session/HostCore.swift:388:            pairing = window
FerryHost/Session/HostCore.swift:389:            let invite = PairingInvite(hostPublicKey: identity.keyPair.publicKey, token: window.token,
FerryHost/Session/HostCore.swift:393:            ui(.pairingOpened(invite: url, expiresAt: Date().addingTimeInterval(window.lifetime - (now - window.openedAt))))
FerryHost/Session/HostCore.swift:394:            queue.asyncAfter(deadline: .now() + window.lifetime + 0.5) { [weak self] in
FerryHost/Session/HostCore.swift:395:                guard let self, let p = self.pairing, p.token == window.token else { return }
FerryHost/Session/HostCore.swift:396:                self.closePairing()
FerryHost/Session/HostCore.swift:401:    func closePairing() {
FerryHost/Session/HostCore.swift:403:            pairing?.close()
FerryHost/Session/HostCore.swift:404:            pairing = nil
FerryHost/Session/HostCore.swift:405:            ui(.pairingClosed)
FerryHost/Session/HostCore.swift:417:    func checkToken(_ token: Data, from session: PairSession) -> PairingWindow.Check {
FerryHost/Session/HostCore.swift:419:        let tombstoned = consumedTokens.contains { PairingWindow.constantTimeEqual($0.token, token) }
FerryHost/Session/HostCore.swift:420:        var result: PairingWindow.Check
FerryHost/Session/HostCore.swift:423:        } else if var window = pairing {
FerryHost/Session/HostCore.swift:424:            result = window.check(token, at: now)
FerryHost/Session/HostCore.swift:425:            pairing = window
FerryHost/Session/HostCore.swift:433:            _ = pairing
FerryHost/Session/HostCore.swift:440:            ui(.allowCancelled("Someone else used this pairing code. Start pairing again."))
FerryHost/Session/HostCore.swift:441:            pairing?.close()
FerryHost/Session/HostCore.swift:442:            pairing = nil
FerryHost/Session/HostCore.swift:443:            ui(.pairingClosed)
FerryHost/Session/HostCore.swift:447:        if let d = try? JSONEncoder().encode(backoff) { UserDefaults.standard.set(d, forKey: "pairingBackoff") }
FerryHost/Session/HostCore.swift:466:                pairing?.close()
FerryHost/Session/HostCore.swift:467:                pairing = nil
FerryHost/Session/HostCore.swift:468:                ui(.pairingClosed)
FerryHost/Session/HostCore.swift:479:                ui(.allowCancelled("\(s.phoneName) stopped pairing."))
FerryHost/App/FerryHostApp.swift:16:        .menuBarExtraStyle(.window)
FerryHost/Session/ControlSession.swift:31:    private let sessionID = PairingWindow.randomToken()
FerryHost/Apps/Apps.swift:8:        let windows = windowCounts()
FerryHost/Apps/Apps.swift:14:                           windowCount: windows[app.processIdentifier] ?? 0)
FerryHost/Apps/Apps.swift:19:    /// On-screen window counts per process, from the window list (no Screen Recording needed for counts).
FerryHost/Apps/Apps.swift:20:    private static func windowCounts() -> [pid_t: Int] {
FerryHost/UI/Windows.swift:4:/// Owns Ferry Host's windows. AppKit windows (not SwiftUI scenes) so an accessory app can raise them any time.
FerryHost/UI/Windows.swift:13:    private func window<V: View>(_ title: String, _ view: V, size: NSSize, hiddenFromCapture: Bool = false) -> NSWindow {
FerryHost/UI/Windows.swift:34:        if pair == nil { pair = window("Pair a phone", PairView(), size: NSSize(width: 640, height: 340), hiddenFromCapture: true) }
FerryHost/UI/Windows.swift:40:        if allow == nil { allow = window("Allow", AllowView(), size: NSSize(width: 640, height: 500), hiddenFromCapture: true) }
FerryHost/UI/Windows.swift:47:        if settings == nil { settings = window("Ferry Host Settings", SettingsView(), size: NSSize(width: 680, height: 560)) }
FerryHost/UI/Windows.swift:52:        if firstRun == nil { firstRun = window("Set up Ferry Host", FirstRunView(), size: NSSize(width: 640, height: 560)) }
FerryHost/Input/Injector.swift:263:                                              timestamp: 0, windowNumber: 0, context: nil, subtype: 8,
FerryHost/UI/Views.swift:28:            MenuRow(icon: "plus", title: "Pair a phone…") { host.openPairing() }
FerryHost/UI/Views.swift:56:            MenuRow(title: "Set up…") { host.windows.showFirstRun() }
FerryHost/UI/Views.swift:57:            MenuRow(title: "Settings…", hint: "⌘,") { host.windows.showSettings() }
FerryHost/UI/Views.swift:148:                if let url = host.pairingURL, let qr = QRCode.image(url.absoluteString) {
FerryHost/UI/Views.swift:157:                    Text("It works once and ends in 2 minutes. This window never shows up in screen sharing or recordings.")
FerryHost/UI/Views.swift:159:                    if let exp = host.pairingExpires {
FerryHost/UI/Views.swift:162:                    Button("Cancel") { host.cancelPairing() }.buttonStyle(LoomButtonStyle(kind: .line, small: true)).padding(.top, 22)

exec
/bin/zsh -lc "rg -n 'static let navigation|navigation' FerryKit/Sources FerryHost Ferry -g '*.swift'; rg -n 'case \\.keyboardClosed|keyboardClosed' FerryHost -g '*.swift'" in /Users/hatim/Desktop/ferry
 succeeded in 0ms:
Ferry/Modes/More.swift:122:            .navigationDestination(isPresented: $showAllShortcuts) { AllShortcuts(shortcuts: shortcuts, pinned: $pinned, run: run) }
Ferry/Modes/More.swift:123:            .navigationDestination(isPresented: $showSettings) { SettingsView() }
Ferry/Modes/More.swift:124:            .toolbar(.hidden, for: .navigationBar)
Ferry/Modes/More.swift:251:        .navigationTitle("Shortcuts")
Ferry/Modes/More.swift:298:        .navigationTitle("Settings")
FerryHost/Session/ControlSession.swift:162:        case let .key(code, true, _): epochEnds = KeyCode.navigation.contains(code)
FerryKit/Sources/FerryKit/Wire/KeyCodes.swift:31:    public static let navigation: Set<UInt16> = [returnKey, tab, escape, left, right, up, down, home, end, pageUp, pageDown]
FerryHost/Session/CommandRouter.swift:100:        case .keyboardClosed:

hook: PreToolUse
hook: PreToolUse
hook: PreToolUse
hook: PreToolUse
hook: PreToolUse Completed
hook: PreToolUse Completed
hook: PreToolUse Completed
hook: PreToolUse Completed
exec
/bin/zsh -lc "rg -n 'func releaseEverything|heldButtons|button\\(' FerryHost/Input/Injector.swift | head -n 80" in /Users/hatim/Desktop/ferry
 succeeded in 0ms:
79:    func button(_ b: MouseButton, down: Bool, modifiers: CGEventFlags) {
178:    func releaseEverything() {
190:        for b in buttonsDown { button(b, down: false, modifiers: []) }

exec
/bin/zsh -lc "rg -n 'class MacConnection|func send\\(|func tap\\(|held|heartbeat|releaseAll' Ferry/Connection/MacConnection.swift && nl -ba Ferry/Connection/MacConnection.swift | sed -n '1,130p;280,390p'" in /Users/hatim/Desktop/ferry
exec
/bin/zsh -lc "nl -ba FerryHost/UI/Windows.swift | sed -n '1,65p'; rg -n 'sharingType|windowSharingType|contentProtection' FerryHost -g '*.swift'" in /Users/hatim/Desktop/ferry
exec
/bin/zsh -lc "nl -ba FerryHost/Session/PairSession.swift | sed -n '1,110p'; rg -n 'isActive\\(' FerryHost -g '*.swift'" in /Users/hatim/Desktop/ferry
 succeeded in 0ms:
     1	import AppKit
     2	import SwiftUI
     3	
     4	/// Owns Ferry Host's windows. AppKit windows (not SwiftUI scenes) so an accessory app can raise them any time.
     5	@MainActor
     6	final class WindowManager {
     7	    private var pair: NSWindow?
     8	    private var allow: NSWindow?
     9	    private var settings: NSWindow?
    10	    private var firstRun: NSWindow?
    11	    private var pill: PillPanel?
    12	
    13	    private func window<V: View>(_ title: String, _ view: V, size: NSSize, hiddenFromCapture: Bool = false) -> NSWindow {
    14	        let w = NSWindow(contentRect: NSRect(origin: .zero, size: size), styleMask: [.titled, .closable, .fullSizeContentView],
    15	                         backing: .buffered, defer: false)
    16	        w.title = title
    17	        w.titlebarAppearsTransparent = true
    18	        w.titleVisibility = .hidden
    19	        w.isReleasedWhenClosed = false
    20	        w.backgroundColor = NSColor(Tok.paper)
    21	        w.contentView = NSHostingView(rootView: view.environment(HostController.shared))
    22	        w.center()
    23	        if hiddenFromCapture { w.sharingType = .none }
    24	        return w
    25	    }
    26	
    27	    private func present(_ w: NSWindow) {
    28	        NSApp.activate(ignoringOtherApps: true)
    29	        w.makeKeyAndOrderFront(nil)
    30	        w.orderFrontRegardless()
    31	    }
    32	
    33	    func showPair() {
    34	        if pair == nil { pair = window("Pair a phone", PairView(), size: NSSize(width: 640, height: 340), hiddenFromCapture: true) }
    35	        present(pair!)
    36	    }
    37	    func closePair() { pair?.close() }
    38	
    39	    func showAllow() {
    40	        if allow == nil { allow = window("Allow", AllowView(), size: NSSize(width: 640, height: 500), hiddenFromCapture: true) }
    41	        allow?.level = .floating
    42	        present(allow!)
    43	    }
    44	    func closeAllow() { allow?.close(); allow = nil }
    45	
    46	    func showSettings() {
    47	        if settings == nil { settings = window("Ferry Host Settings", SettingsView(), size: NSSize(width: 680, height: 560)) }
    48	        present(settings!)
    49	    }
    50	
    51	    func showFirstRun() {
    52	        if firstRun == nil { firstRun = window("Set up Ferry Host", FirstRunView(), size: NSSize(width: 640, height: 560)) }
    53	        present(firstRun!)
    54	    }
    55	    func closeFirstRun() { firstRun?.close() }
    56	
    57	    // MARK: Control pill (PRD HOST-3)
    58	
    59	    func showPill() {
    60	        if pill == nil { pill = PillPanel() }
    61	        pill?.show()
    62	    }
    63	    func hidePill() { pill?.orderOut(nil) }
    64	    func pillActivity() { pill?.activity() }
    65	}
FerryHost/UI/Windows.swift:23:        if hiddenFromCapture { w.sharingType = .none }

 succeeded in 0ms:
8:final class MacConnection {
55:    /// Keys and buttons this phone holds right now; the heartbeat carries them (PRD CONN-4).
56:    private(set) var heldKeys: Set<UInt16> = []
57:    private(set) var heldButtons: Set<MouseButton> = []
143:            ch.send(Frame(.input, InputMessage(seq: nextSeq(), touchTime: monotonicNanos(), event: .heartbeat(heldKeys: [], heldButtons: [])).encoded()))
149:        heldKeys = []
150:        heldButtons = []
240:            heldKeys = []
241:            heldButtons = []
261:            MainActor.assumeIsolated { self?.heartbeat() }
272:    private func heartbeat() {
274:        send(.heartbeat(heldKeys: Array(heldKeys), heldButtons: Array(heldButtons)))
290:    func send(_ event: InputEvent, touchTime: UInt64 = monotonicNanos()) {
293:            if down { heldKeys.insert(code) } else { heldKeys.remove(code) }
295:            if down { heldButtons.insert(b) } else { heldButtons.remove(b) }
303:    func tap(_ code: UInt16, modifiers: ModifierKeys = []) {
309:    func releaseAll() {
310:        for k in heldKeys { send(.key(code: k, down: false, modifiers: [])) }
311:        for b in heldButtons { send(.button(b, down: false, modifiers: [])) }
312:        heldKeys = []
313:        heldButtons = []
314:        send(.heartbeat(heldKeys: [], heldButtons: []))
     1	import Foundation
     2	import Network
     3	import UIKit
     4	import FerryKit
     5	
     6	/// One control session with a paired Mac (PRD 6.2), with automatic reconnect.
     7	@MainActor @Observable
     8	final class MacConnection {
     9	    enum State: Equatable {
    10	        case connecting
    11	        case connected
    12	        case locked
    13	        case asleep
    14	        case lost(String)
    15	        /// Ended on purpose: by Stop at the Mac, revocation, or a version mismatch. No automatic reconnect.
    16	        case stopped(String)
    17	    }
    18	
    19	    let mac: PairedMac
    20	    private(set) var state: State = .connecting
    21	    private(set) var welcome: Welcome?
    22	    private(set) var quality: LinkQuality = .good
    23	    private(set) var rttMs: Double?
    24	    private(set) var inputLatencyMs: (p50: Double, p95: Double)?
    25	    private(set) var permissions: Permissions
    26	    private(set) var paused = false
    27	    private(set) var controlledBy: String?
    28	    private(set) var frontApp: (bundleID: String, name: String)?
    29	    private(set) var focus: FocusedField?
    30	    private(set) var volume: VolumeState?
    31	    private(set) var nowPlaying: NowPlaying?
    32	    private(set) var typingEpoch: UInt32 = 0
    33	    /// Bumped whenever the Mac ends a typing epoch or local input happens, for the keyboard to reset.
    34	    private(set) var epochResets = 0
    35	    /// When the person at the Mac last used its own keyboard or mouse.
    36	    private(set) var lastLocalInput = Date.distantPast
    37	
    38	    private var channel: SecureChannel?
    39	    /// Where the control channel reached the Mac; the video channel goes to the same place.
    40	    private(set) var endpoint: NWEndpoint?
    41	    /// Mac clock minus phone clock, in nanoseconds.
    42	    var clockOffset: Int64? { clock.offset }
    43	    private(set) var screenError: String?
    44	    private var seq: UInt32 = 0
    45	    private var commandID: UInt32 = 0
    46	    private var pending: [UInt32: CheckedContinuation<ReplyValue, Error>] = [:]
    47	    private var clock = ClockSync()
    48	    private var pingID: UInt32 = 0
    49	    private var timers: [Timer] = []
    50	    private var attempt = 0
    51	    private var latencySamples: [Double] = []
    52	    private var wantConnected = false
    53	    private var generation = 0
    54	
    55	    /// Keys and buttons this phone holds right now; the heartbeat carries them (PRD CONN-4).
    56	    private(set) var heldKeys: Set<UInt16> = []
    57	    private(set) var heldButtons: Set<MouseButton> = []
    58	
    59	    init(mac: PairedMac) {
    60	        self.mac = mac
    61	        self.permissions = mac.permissions
    62	    }
    63	
    64	    // MARK: Lifecycle
    65	
    66	    func connect() {
    67	        wantConnected = true
    68	        if case .stopped = state { return }
    69	        guard channel == nil else { return }
    70	        open()
    71	    }
    72	
    73	    /// Connect again after Stop at the Mac; only on the person's request.
    74	    func reconnectNow() {
    75	        state = .connecting
    76	        attempt = 0
    77	        wantConnected = true
    78	        open()
    79	    }
    80	
    81	    func disconnect(reason: String = "") {
    82	        wantConnected = false
    83	        teardown(sendGoodbye: true)
    84	    }
    85	
    86	    private func open() {
    87	        generation += 1
    88	        let gen = generation
    89	        state = .connecting
    90	        let endpoint: NWEndpoint
    91	        if let e = AppModel.shared.discovery.endpoint(for: mac) {
    92	            endpoint = e
    93	        } else if let addr = mac.addresses.isEmpty ? nil : mac.addresses[attempt % mac.addresses.count],
    94	                  let port = NWEndpoint.Port(rawValue: mac.port) {
    95	            endpoint = .hostPort(host: NWEndpoint.Host(addr), port: port)
    96	        } else {
    97	            state = .lost("No address for this Mac.")
    98	            scheduleReconnect()
    99	            return
   100	        }
   101	        self.endpoint = endpoint
   102	        let link = TCPLink(endpoint: endpoint)
   103	        guard let ch = try? SecureChannel(link: link, side: .initiator(role: .control, remoteStatic: mac.publicKey),
   104	                                          localStatic: AppModel.shared.identity, label: "ferry.phone.control") else { return }
   105	        channel = ch
   106	        ch.start(.init(ready: { [weak self] _ in
   107	            Self.onMain(self) { conn in
   108	                guard conn.generation == gen, conn.channel === ch else { return }
   109	                conn.sendHello()
   110	            }
   111	        }))
   112	        // attach() owns the close handler, so it is the one that reports drops.
   113	        ch.attach(
   114	            frames: { [weak self] frame in Self.onMain(self) { conn in if conn.generation == gen, conn.channel === ch { conn.handle(frame) } } },
   115	            closed: { [weak self] error in
   116	                Self.onMain(self) { conn in
   117	                    guard conn.generation == gen, conn.channel === ch else { return }
   118	                    conn.closed(error)
   119	                }
   120	            }
   121	        )
   122	    }
   123	
   124	    /// Runs on the main thread in order, on the connection the callback came from (never a newer one).
   125	    private nonisolated static func onMain(_ conn: MacConnection?, _ body: @escaping @MainActor (MacConnection) -> Void) {
   126	        nonisolated(unsafe) let c = conn
   127	        DispatchQueue.main.async {
   128	            MainActor.assumeIsolated {
   129	                if let c { body(c) }
   130	            }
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

 succeeded in 0ms:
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
FerryHost/Session/HostCore.swift:213:    func isActive(_ session: ControlSession) -> Bool {

hook: PreToolUse
hook: PreToolUse
hook: PreToolUse
hook: PreToolUse
hook: PreToolUse Completed
hook: PreToolUse Completed
hook: PreToolUse Completed
hook: PreToolUse Completed
exec
/bin/zsh -lc "rg -n 'protocol AppIntent|IntentAuthenticationPolicy|supportedModes' /Applications/Xcode.app/Contents/Developer/Platforms/iPhoneOS.platform/Developer/SDKs/iPhoneOS.sdk/System/Library/Frameworks/AppIntents.framework/Modules/AppIntents.swiftmodule/*.swiftinterface 2>/dev/null | head -n 100" in /Users/hatim/Desktop/ferry
exec
/bin/zsh -lc "rg -n 'IPHONEOS_DEPLOYMENT_TARGET|deploymentTarget|iOS:' project.yml FerryKit/Package.swift" in /Users/hatim/Desktop/ferry
 succeeded in 0ms:
project.yml:4:  deploymentTarget:
project.yml:5:    iOS: "18.0"

 succeeded in 0ms:
552:@_alwaysEmitConformanceMetadata public protocol AppIntent : AppIntents.PersistentlyIdentifiable, AppIntents._SupportsAppDependencies, Swift.Sendable {
555:  @available(macOS, deprecated: 26.0, message: "Please provide 'supportedModes' instead")
556:  @available(iOS, deprecated: 26.0, message: "Please provide 'supportedModes' instead")
557:  @available(watchOS, deprecated: 26.0, message: "Please provide 'supportedModes' instead")
558:  @available(tvOS, deprecated: 26.0, message: "Please provide 'supportedModes' instead")
559:  @available(visionOS, deprecated: 26.0, message: "Please provide 'supportedModes' instead")
562:  static var supportedModes: AppIntents.IntentModes { get }
563:  static var authenticationPolicy: AppIntents.IntentAuthenticationPolicy { get }
586:  public static var authenticationPolicy: AppIntents.IntentAuthenticationPolicy {
614:public enum IntentAuthenticationPolicy : Swift.Sendable {
618:  public static func == (a: AppIntents.IntentAuthenticationPolicy, b: AppIntents.IntentAuthenticationPolicy) -> Swift.Bool
1283:public protocol AppIntentsExtension : ExtensionFoundation.AppExtension {
1291:@available(macOS, introduced: 13.3, deprecated: 26.0, message: "Please include '.foreground(.dynamic)' in the 'supportedModes' of your app intent instead")
1292:@available(iOS, introduced: 16.4, deprecated: 26.0, message: "Please include '.foreground(.dynamic)' in the 'supportedModes' of your app intent instead")
1293:@available(watchOS, introduced: 9.4, deprecated: 26.0, message: "Please include '.foreground(.dynamic)' in the 'supportedModes' of your app intent instead")
1294:@available(tvOS, introduced: 16.4, deprecated: 26.0, message: "Please include '.foreground(.dynamic)' in the 'supportedModes' of your app intent instead")
1302:@available(macOS, introduced: 13.3, deprecated: 26.0, message: "Please include '.foreground(.dynamic)' in the 'supportedModes' of your app intent instead")
1303:@available(iOS, introduced: 16.4, deprecated: 26.0, message: "Please include '.foreground(.dynamic)' in the 'supportedModes' of your app intent instead")
1304:@available(watchOS, introduced: 9.4, deprecated: 26.0, message: "Please include '.foreground(.dynamic)' in the 'supportedModes' of your app intent instead")
1305:@available(tvOS, introduced: 16.4, deprecated: 26.0, message: "Please include '.foreground(.dynamic)' in the 'supportedModes' of your app intent instead")
4246:  public static var supportedModes: AppIntents.IntentModes {
4801:@_alwaysEmitConformanceMetadata public protocol AppIntentsPackage {
11650:extension AppIntents.IntentAuthenticationPolicy : Swift.Equatable {}
11652:extension AppIntents.IntentAuthenticationPolicy : Swift.Hashable {}

exec
/bin/zsh -lc "rg -n 'supportedModes|authenticationPolicy|openAppWhenRun' Ferry -g '*.swift'; rg -n 'iOS 26|supportedModes|ForegroundContinuableIntent|openAppWhenRun' docs -g '*.md' | head -n 80" in /Users/hatim/Desktop/ferry
 succeeded in 0ms:
Ferry/Intents/FerryIntents.swift:169:    static let authenticationPolicy: IntentAuthenticationPolicy = .requiresAuthentication
Ferry/Intents/FerryIntents.swift:194:    static let openAppWhenRun = true
docs/reviews/round2-codex.md:14:Round 2 review. You reviewed v0.1 of docs/PRD.md before and rejected it (your review is in docs/reviews/round1-codex.md, see the final '# PRD review' section near the end). The PRD is now v0.2. Read docs/PRD.md fully, including Appendix A which records how each round-1 finding was handled and where the author disagreed with you and why. Context: this is first built as a personal prototype for one owner (free Apple developer account, his own MacBook Air M4 on macOS 26.5 and iPhone 15 Pro on iOS 26.5); a public release phase is explicitly separate. Tasks: (1) For each of your round-1 blockers, say resolved / partly / not resolved and why. (2) Judge each recorded disagreement: accept the author's reasoning, or explain concretely why it is still wrong. (3) Scrutinise the new security design in section 9 (Noise_IK_25519_ChaChaPoly_SHA256 via CryptoKit, QR pairing with a 128-bit one-time token and Mac public key plus Allow at the Mac, session token channel binding for video and bulk channels, per-phone permissions, lock behaviour) for real holes, and the new text input design (KEY-1, KEY-2, KEY-4). (4) List any NEW problems introduced in v0.2, and anything still untestable. Number findings with severity (blocker/major/minor) and a concrete fix. Keep it under 1200 words. End with a verdict: approve, approve after listed changes, or reject.
docs/reviews/round2-codex.md:177:| Who first | Hatim, on his MacBook Air (macOS 26.5) and iPhone 15 Pro "Eight" (iOS 26.5), signed with his free Apple developer account. A public release is a later phase that needs the paid account. |
docs/reviews/round2-codex.md:550:- **Devices and versions.** Deployment targets iOS 18 and macOS 15. Tested on iOS 26.5 (iPhone 15 Pro) and macOS 26.5 (MacBook Air M4); iPad is checked in the simulator only. Older versions and Intel Macs are untested until someone has the hardware.
docs/reviews/round2-codex.md:1119:- **Devices and versions.** Deployment targets iOS 18 and macOS 15. Tested on iOS 26.5 (iPhone 15 Pro) and macOS 26.5 (MacBook Air M4); iPad is checked in the simulator only. Older versions and Intel Macs are untested until someone has the hardware.
docs/reviews/round2-fresh.md:9:5. Major, PAIR-4 and INT-1. Intents run while the phone is locked: use after-first-unlock keychain access. On macOS `kSecAttrAccessible` applies only with the data-protection keychain, which needs an application-identifier entitlement and so a provisioning profile; check the personal team can issue one. Define the intent session (control only, cached address, no takeover, no held input, time budget, authentication policy per intent). iOS 26 deprecates `openAppWhenRun` for `supportedModes`; iOS 18 needs both.
docs/reviews/round2-fresh.md:18:Verified here: CryptoKit nonce size, combined layout, HKDF equivalence, low-order rejection (Swift runs); HID idle reset by posting; listen-only tap sees pid and user data; CGSession.h keys and the live session dictionary; SCStream.h `sourceRect` and `updateConfiguration`; IOPMLib.h console-user sleep; SecItem.h data-protection rule; AppIntents 26.5 `authenticationPolicy` and `supportedModes` deprecation; NSWindow.h `sharingType`; TN3179 text. Not verified (would disturb the Mac): synthetic lock, Spaces, built-in brightness keys on M4, `pmset displaysleepnow`, a personal-team Mac profile, low-order behaviour on iOS 18, `sharingType` against ScreenCaptureKit.
docs/reviews/round1-fresh.md:18:14. Major, contrast. Rust on ink-2 2.20:1, rust on ink 1.68:1, ink on ink-2 1.31:1, tint-1 caps on paper 1.13:1. Paper on rust (5.52:1); inked cap edges; shaped dot states; custom mode bar; iOS 26 glass noted.
docs/reviews/round1-fresh.md:26:Verified by the reviewer: macOS 26.5 SDK headers (PSK API, ciphersuites, CGEvent scroll phases, autorepeat, click state, IOHIDUserDevice entitlement, VideoToolbox low latency, QUIC and service class, ev_keymap, Core Audio), iOS 26.5 SDK (gesture deferral, editing interactions, ControlWidget, glassEffect), the iKontroller bundle via codesign and strings, the `shortcuts` CLI, the usbmuxd socket, devicectl. Not verified: synthetic ⌃⌘Q lock, `pmset sleepnow` without root, synthetic ⌃←/⌃→ Space switching.
docs/PRD.md:17:| Who first | Hatim, on his MacBook Air (macOS 26.5) and iPhone 15 Pro "Eight" (iOS 26.5), signed with his free Apple developer account. A public release is a later phase that needs the paid account. |
docs/PRD.md:269:| INT-1 | App Intents for Siri, Shortcuts and the Action button: play or pause, volume up and down, mute, lock the Mac, display off, run a pinned Mac Shortcut, open Ferry on a mode. An intent opens a control channel only, to the cached address first, within a 4 s budget; it never takes over from another phone, never holds input, and closes when done. Authentication per intent: play or pause, volume, mute, lock the Mac and display off run with the phone locked; running a Mac Shortcut requires the phone to be unlocked; opening Ferry on a mode opens the app, so iOS asks for unlock itself. Both the iOS 26 run modes and the iOS 18 equivalent are declared. | L |
docs/PRD.md:399:- **Devices and versions.** Deployment targets iOS 18 and macOS 15. Tested on iOS 26.5 (iPhone 15 Pro) and macOS 26.5 (MacBook Air M4); iPad is checked in the simulator only. Older versions and Intel Macs are untested until someone has the hardware.
docs/reviews/round3-codex.md:96:5. Major, PAIR-4 and INT-1. Intents run while the phone is locked: use after-first-unlock keychain access. On macOS `kSecAttrAccessible` applies only with the data-protection keychain, which needs an application-identifier entitlement and so a provisioning profile; check the personal team can issue one. Define the intent session (control only, cached address, no takeover, no held input, time budget, authentication policy per intent). iOS 26 deprecates `openAppWhenRun` for `supportedModes`; iOS 18 needs both.
docs/reviews/round3-codex.md:105:Verified here: CryptoKit nonce size, combined layout, HKDF equivalence, low-order rejection (Swift runs); HID idle reset by posting; listen-only tap sees pid and user data; CGSession.h keys and the live session dictionary; SCStream.h `sourceRect` and `updateConfiguration`; IOPMLib.h console-user sleep; SecItem.h data-protection rule; AppIntents 26.5 `authenticationPolicy` and `supportedModes` deprecation; NSWindow.h `sharingType`; TN3179 text. Not verified (would disturb the Mac): synthetic lock, Spaces, built-in brightness keys on M4, `pmset displaysleepnow`, a personal-team Mac profile, low-order behaviour on iOS 18, `sharingType` against ScreenCaptureKit.
docs/reviews/round3-codex.md:128:| Who first | Hatim, on his MacBook Air (macOS 26.5) and iPhone 15 Pro "Eight" (iOS 26.5), signed with his free Apple developer account. A public release is a later phase that needs the paid account. |
docs/reviews/round3-codex.md:380:| INT-1 | App Intents for Siri, Shortcuts and the Action button: play or pause, volume up and down, mute, lock the Mac, display off, run a pinned Mac Shortcut, open Ferry on a mode. An intent opens a control channel only, to the cached address first, within a 4 s budget; it never takes over from another phone, never holds input, and closes when done. Running a Mac Shortcut requires the phone to be unlocked; media and lock do not. Both the iOS 26 run modes and the iOS 18 equivalent are declared. | L |
docs/reviews/round3-codex.md:510:- **Devices and versions.** Deployment targets iOS 18 and macOS 15. Tested on iOS 26.5 (iPhone 15 Pro) and macOS 26.5 (MacBook Air M4); iPad is checked in the simulator only. Older versions and Intel Macs are untested until someone has the hardware.
docs/reviews/round3-codex.md:708:269:| INT-1 | App Intents for Siri, Shortcuts and the Action button: play or pause, volume up and down, mute, lock the Mac, display off, run a pinned Mac Shortcut, open Ferry on a mode. An intent opens a control channel only, to the cached address first, within a 4 s budget; it never takes over from another phone, never holds input, and closes when done. Running a Mac Shortcut requires the phone to be unlocked; media and lock do not. Both the iOS 26 run modes and the iOS 18 equivalent are declared. | L |
docs/reviews/round3-codex.md:919:| INT-1 | App Intents for Siri, Shortcuts and the Action button: play or pause, volume up and down, mute, lock the Mac, display off, run a pinned Mac Shortcut, open Ferry on a mode. An intent opens a control channel only, to the cached address first, within a 4 s budget; it never takes over from another phone, never holds input, and closes when done. Running a Mac Shortcut requires the phone to be unlocked; media and lock do not. Both the iOS 26 run modes and the iOS 18 equivalent are declared. | L |
docs/reviews/round3-codex.md:1048:- **Devices and versions.** Deployment targets iOS 18 and macOS 15. Tested on iOS 26.5 (iPhone 15 Pro) and macOS 26.5 (MacBook Air M4); iPad is checked in the simulator only. Older versions and Intel Macs are untested until someone has the hardware.
docs/reviews/round3-codex.md:1717:17:| Who first | Hatim, on his MacBook Air (macOS 26.5) and iPhone 15 Pro "Eight" (iOS 26.5), signed with his free Apple developer account. A public release is a later phase that needs the paid account. |
docs/reviews/round3-codex.md:1759:269:| INT-1 | App Intents for Siri, Shortcuts and the Action button: play or pause, volume up and down, mute, lock the Mac, display off, run a pinned Mac Shortcut, open Ferry on a mode. An intent opens a control channel only, to the cached address first, within a 4 s budget; it never takes over from another phone, never holds input, and closes when done. Running a Mac Shortcut requires the phone to be unlocked; media and lock do not. Both the iOS 26 run modes and the iOS 18 equivalent are declared. | L |
docs/reviews/round3-codex.md:1767:399:- **Devices and versions.** Deployment targets iOS 18 and macOS 15. Tested on iOS 26.5 (iPhone 15 Pro) and macOS 26.5 (MacBook Air M4); iPad is checked in the simulator only. Older versions and Intel Macs are untested until someone has the hardware.
docs/reviews/round3-codex.md:1955:   269	| INT-1 | App Intents for Siri, Shortcuts and the Action button: play or pause, volume up and down, mute, lock the Mac, display off, run a pinned Mac Shortcut, open Ferry on a mode. An intent opens a control channel only, to the cached address first, within a 4 s budget; it never takes over from another phone, never holds input, and closes when done. Running a Mac Shortcut requires the phone to be unlocked; media and lock do not. Both the iOS 26 run modes and the iOS 18 equivalent are declared. | L |
docs/reviews/round1-codex.md:14:You are a senior iOS and macOS engineer and a demanding product lead. Review the PRD at docs/PRD.md for a product called Ferry (iPhone app that controls a Mac, plus a Mac host app). Also look at docs/research/*.html only if you need competitor facts. Be blunt and specific. Report: (1) technical claims that are wrong or risky on macOS 26 / iOS 26 (input injection, ScreenCaptureKit, TLS-PSK in Network.framework, usbmuxd tunnel, Accessibility focus observation, media keys, Core Audio volume, lock/sleep methods, shortcuts CLI, free Apple ID signing limits); (2) security holes in pairing and sessions; (3) missing features a user would expect from 'control everything on my Mac from my phone' and anything needed to clearly beat iKontroller; (4) priority mistakes (P0 items that should move, P1 that must be P0); (5) acceptance criteria that are vague or untestable; (6) architecture decisions you would change and why. Number every finding, give severity (blocker/major/minor), and a concrete fix. End with a verdict: approve, or approve after listed changes, or reject.
docs/reviews/m1-codex.md:82:    17	| Who first | Hatim, on his MacBook Air (macOS 26.5) and iPhone 15 Pro "Eight" (iOS 26.5), signed with his free Apple developer account. A public release is a later phase that needs the paid account. |
docs/reviews/m1-codex.md:334:   269	| INT-1 | App Intents for Siri, Shortcuts and the Action button: play or pause, volume up and down, mute, lock the Mac, display off, run a pinned Mac Shortcut, open Ferry on a mode. An intent opens a control channel only, to the cached address first, within a 4 s budget; it never takes over from another phone, never holds input, and closes when done. Authentication per intent: play or pause, volume, mute, lock the Mac and display off run with the phone locked; running a Mac Shortcut requires the phone to be unlocked; opening Ferry on a mode opens the app, so iOS asks for unlock itself. Both the iOS 26 run modes and the iOS 18 equivalent are declared. | L |
docs/reviews/m1-codex.md:488:   399	- **Devices and versions.** Deployment targets iOS 18 and macOS 15. Tested on iOS 26.5 (iPhone 15 Pro) and macOS 26.5 (MacBook Air M4); iPad is checked in the simulator only. Older versions and Intel Macs are untested until someone has the hardware.
docs/reviews/m2-m4-codex.md:467:   269	| INT-1 | App Intents for Siri, Shortcuts and the Action button: play or pause, volume up and down, mute, lock the Mac, display off, run a pinned Mac Shortcut, open Ferry on a mode. An intent opens a control channel only, to the cached address first, within a 4 s budget; it never takes over from another phone, never holds input, and closes when done. Authentication per intent: play or pause, volume, mute, lock the Mac and display off run with the phone locked; running a Mac Shortcut requires the phone to be unlocked; opening Ferry on a mode opens the app, so iOS asks for unlock itself. Both the iOS 26 run modes and the iOS 18 equivalent are declared. | L |
docs/reviews/m2-m4-codex.md:4995:   194	    static let openAppWhenRun = true
docs/reviews/m2-m4-codex.md:5905:   194	    static let openAppWhenRun = true
docs/reviews/m2-m4-codex.md:7666:docs/reviews/round2-codex.md:14:Round 2 review. You reviewed v0.1 of docs/PRD.md before and rejected it (your review is in docs/reviews/round1-codex.md, see the final '# PRD review' section near the end). The PRD is now v0.2. Read docs/PRD.md fully, including Appendix A which records how each round-1 finding was handled and where the author disagreed with you and why. Context: this is first built as a personal prototype for one owner (free Apple developer account, his own MacBook Air M4 on macOS 26.5 and iPhone 15 Pro on iOS 26.5); a public release phase is explicitly separate. Tasks: (1) For each of your round-1 blockers, say resolved / partly / not resolved and why. (2) Judge each recorded disagreement: accept the author's reasoning, or explain concretely why it is still wrong. (3) Scrutinise the new security design in section 9 (Noise_IK_25519_ChaChaPoly_SHA256 via CryptoKit, QR pairing with a 128-bit one-time token and Mac public key plus Allow at the Mac, session token channel binding for video and bulk channels, per-phone permissions, lock behaviour) for real holes, and the new text input design (KEY-1, KEY-2, KEY-4). (4) List any NEW problems introduced in v0.2, and anything still untestable. Number findings with severity (blocker/major/minor) and a concrete fix. Keep it under 1200 words. End with a verdict: approve, approve after listed changes, or reject.

exec
/bin/zsh -lc 'xcrun --show-sdk-path --sdk iphoneos 2>/dev/null || true' in /Users/hatim/Desktop/ferry
 succeeded in 1861ms:
/Applications/Xcode.app/Contents/Developer/Platforms/iPhoneOS.platform/Developer/SDKs/iPhoneOS26.5.sdk

hook: PreToolUse
hook: PreToolUse
hook: PreToolUse
hook: PreToolUse
hook: PreToolUse Completed
hook: PreToolUse Completed
hook: PreToolUse Completed
hook: PreToolUse Completed
exec
/bin/zsh -lc "sed -n '545,625p' /Applications/Xcode.app/Contents/Developer/Platforms/iPhoneOS.platform/Developer/SDKs/iPhoneOS26.5.sdk/System/Library/Frameworks/AppIntents.framework/Modules/AppIntents.swiftmodule/arm64e-apple-ios.swiftinterface" in /Users/hatim/Desktop/ferry
exec
/bin/zsh -lc "rg -n 'warning:|error:' docs/reviews/m2-m4-codex.md | tail -n 40" in /Users/hatim/Desktop/ferry
exec
/bin/zsh -lc "rg -n 'struct IntentModes|enum IntentModes|static.*background|static.*foreground' /Applications/Xcode.app/Contents/Developer/Platforms/iPhoneOS.platform/Developer/SDKs/iPhoneOS26.5.sdk/System/Library/Frameworks/AppIntents.framework/Modules/AppIntents.swiftmodule/arm64e-apple-ios.swiftinterface | head -n 100" in /Users/hatim/Desktop/ferry
 succeeded in 0ms:
15:warning: Ignoring unknown `features` requirement `ultrafast_mode` from requirements layers: enterprise-managed requirements Fast mode access (rbac-fast-mode), enterprise-managed requirements Ultra Fast mode access (rbac-ultrafast-mode), enterprise-managed requirements Computer History access (rbac-computer-history)
16:warning: Ignoring unknown `features` requirement `ultrafast_mode` from requirements layers: enterprise-managed requirements Fast mode access (rbac-fast-mode), enterprise-managed requirements Ultra Fast mode access (rbac-ultrafast-mode), enterprise-managed requirements Computer History access (rbac-computer-history)
17:warning: Under-development features enabled: artifact. Under-development features are incomplete and may behave unpredictably. To suppress this warning, set `suppress_unstable_features_warning = true` in /Users/hatim/.codex/config.toml.
623:FerryHost/Screen/ScreenStreamer.swift:199:    func stream(_ stream: SCStream, didStopWithError error: Error) {
2099:   145	                var error: NSDictionary?
4118:   199	    func stream(_ stream: SCStream, didStopWithError error: Error) {
4793:   199	    func stream(_ stream: SCStream, didStopWithError error: Error) {
5579:   148	            var error: NSDictionary?
6106:   148	            var error: NSDictionary?
6735:   284	    private func end(_ error: Error?) {
6932:git: warning: confstr() failed with code 5: couldn't get path of DARWIN_USER_TEMP_DIR; using /tmp instead
6933:git: error: couldn't create cache file '/tmp/xcrun_db-n7LABLLV' (errno=Operation not permitted)
6936:git: warning: confstr() failed with code 5: couldn't get path of DARWIN_USER_TEMP_DIR; using /tmp instead
6937:git: error: couldn't create cache file '/tmp/xcrun_db-Dd5QkENB' (errno=Operation not permitted)

 succeeded in 0ms:
@available(macOS 13.0, iOS 16.0, watchOS 9.0, tvOS 16.0, *)
public struct _SnippetViewContainer {
}
@available(macOS 26.0, iOS 26.0, watchOS 26.0, tvOS 26.0, visionOS 26.0, *)
public struct _SnippetIntentContainer {
}
@available(macOS 13.0, iOS 16.0, watchOS 9.0, tvOS 16.0, *)
@_alwaysEmitConformanceMetadata public protocol AppIntent : AppIntents.PersistentlyIdentifiable, AppIntents._SupportsAppDependencies, Swift.Sendable {
  associatedtype PerformResult : AppIntents.IntentResult
  static var title: Foundation.LocalizedStringResource { get }
  @available(macOS, deprecated: 26.0, message: "Please provide 'supportedModes' instead")
  @available(iOS, deprecated: 26.0, message: "Please provide 'supportedModes' instead")
  @available(watchOS, deprecated: 26.0, message: "Please provide 'supportedModes' instead")
  @available(tvOS, deprecated: 26.0, message: "Please provide 'supportedModes' instead")
  @available(visionOS, deprecated: 26.0, message: "Please provide 'supportedModes' instead")
  static var openAppWhenRun: Swift.Bool { get }
  @available(macOS 26.0, iOS 26.0, watchOS 26.0, tvOS 26.0, visionOS 26.0, *)
  static var supportedModes: AppIntents.IntentModes { get }
  static var authenticationPolicy: AppIntents.IntentAuthenticationPolicy { get }
  @available(macOS 14.0, iOS 17.0, watchOS 10.0, tvOS 17.0, *)
  static var isDiscoverable: Swift.Bool { get }
  associatedtype SummaryContent : AppIntents.ParameterSummary
  static var parameterSummary: Self.SummaryContent { get }
  static var description: AppIntents.IntentDescription? { get }
  func perform() async throws -> Self.PerformResult
  init()
}
@available(macOS 13.0, iOS 16.0, watchOS 9.0, tvOS 16.0, *)
extension AppIntents.AppIntent {
  public typealias Parameter = AppIntents.IntentParameter
  public typealias When = AppIntents.ParameterSummaryWhenCondition
  public typealias Switch<Value, CaseCondition> = AppIntents.ParameterSummarySwitchCondition<Self, Value, CaseCondition> where Value : AppIntents._IntentValue, CaseCondition : AppIntents._ParameterSummarySwitchCase
  public typealias Case = AppIntents.ParameterSummaryCaseCondition
  public typealias DefaultCase = AppIntents.ParameterSummaryDefaultCaseCondition
  public typealias Summary = AppIntents.IntentParameterSummary<Self>
}
@available(macOS 13.0, iOS 16.0, watchOS 9.0, tvOS 16.0, *)
extension AppIntents.AppIntent {
  public static var openAppWhenRun: Swift.Bool {
    get
  }
  public static var authenticationPolicy: AppIntents.IntentAuthenticationPolicy {
    get
  }
  public static var description: AppIntents.IntentDescription? {
    get
  }
  public static var persistentIdentifier: Swift.String {
    get
  }
  public static var parameterSummary: some AppIntents.ParameterSummary {
    get
  }
  @available(macOS 14.0, iOS 17.0, watchOS 10.0, tvOS 17.0, *)
  public static var isDiscoverable: Swift.Bool {
    get
  }
  @discardableResult
  public func donate() async throws -> AppIntents.IntentDonationIdentifier
  @discardableResult
  public func donate() -> AppIntents.IntentDonationIdentifier
  @discardableResult
  public func donate(result: some IntentResult) async throws -> AppIntents.IntentDonationIdentifier
  @discardableResult
  public func donate(result: some IntentResult) -> AppIntents.IntentDonationIdentifier
  public func callAsFunction(donate donateOnCompletion: Swift.Bool = true) async throws -> Self.PerformResult.Value where Self.PerformResult : AppIntents.ReturnsValue
  public func callAsFunction(donate donateOnCompletion: Swift.Bool = true) async throws where Self.PerformResult.Value == Swift.Never
}
@available(macOS 13.0, iOS 16.0, watchOS 9.0, tvOS 16.0, *)
public enum IntentAuthenticationPolicy : Swift.Sendable {
  case alwaysAllowed
  case requiresAuthentication
  case requiresLocalDeviceAuthentication
  public static func == (a: AppIntents.IntentAuthenticationPolicy, b: AppIntents.IntentAuthenticationPolicy) -> Swift.Bool
  public func hash(into hasher: inout Swift.Hasher)
  public var hashValue: Swift.Int {
    get
  }
}
@available(macOS 26.0, iOS 26.0, watchOS 26.0, tvOS 26.0, visionOS 26.0, *)
@_alwaysEmitConformanceMetadata public protocol IntentValueQuery : AppIntents.PersistentlyIdentifiable, AppIntents._SupportsAppDependencies, Swift.Sendable {

 succeeded in 0ms:
4257:public struct IntentModes : Swift.OptionSet, Swift.Hashable, Swift.Equatable, Swift.Sendable {
4260:  public static func foreground(_ foregroundMode: AppIntents.IntentModes.ForegroundMode) -> AppIntents.IntentModes
4261:  public static var background: AppIntents.IntentModes {
4264:  public static var foreground: AppIntents.IntentModes {
4293:    public static var background: AppIntents.IntentModes.Current {
4296:    public static var foreground: AppIntents.IntentModes.Current {

exec
/bin/zsh -lc "rg -n 'M2|M3b|M3|M4' docs/PRD.md | tail -n 20; nl -ba docs/PRD.md | sed -n '415,435p'" in /Users/hatim/Desktop/ferry
 succeeded in 0ms:
82:**Measures.** Measured on the iPhone 15 Pro and the MacBook Air M4 on the home 5 GHz Wi-Fi, 3 m from the router, 10-minute runs.
399:- **Devices and versions.** Deployment targets iOS 18 and macOS 15. Tested on iOS 26.5 (iPhone 15 Pro) and macOS 26.5 (MacBook Air M4); iPad is checked in the simulator only. Older versions and Intel Macs are untested until someone has the hardware.
426:| M2 | Keyboard (KEY L rows), Follow focus | Typed English, Arabic, emoji and a dictated sentence arrive intact at the probe's text view and web page; typing safety cases pass; the app matrix is filled in; the Follow focus gate is measured |
427:| M3a | Media, apps, system (MED, APP, SYS L rows), keep-awake while connected (INT-5) | Each action checked by an independent read: volume through AppleScript, front app through `NSWorkspace`, lock through the session state; honest states on the TV (no software volume, no brightness) |
428:| M3b | Shortcuts, clipboard, files, App Intents, build expiry warning (INT-4) | A test Shortcut's output, the pasteboard after paste and copy, the received file's bytes; every intent run once with the phone locked and once unlocked, each behaving as its INT-1 authentication rule says; the expiry warning shown for a profile set to expire within 48 hours |
429:| Daily driver | Hatim uses Ferry for a few days on the couch and at the desk | His notes become the next fixes before M4 |
430:| M4 | Screen (SCR L rows) | The phone shows the Mac display; touches hit known targets in the probe on each display arrangement available; frame rate and pipeline latency recorded |
520:- The riskiest work came last; M3 overloaded; no checkpoint (fresh 2). Spikes first, M3 split, a daily-driver checkpoint, and a named list of what may slip.
534:- The provisioning check sat in both M0 and the spike; INT-5 had no milestone; intents lacked lock tests. Check moved to spike S, INT-5 to M3a, INT-4 and per-intent lock tests to M3b, with each intent's authentication rule in INT-1.
   415	## 12. Milestones
   416	
   417	Every milestone ends with a run on the real apps, the iPhone included from M1, my review and a Codex review of the code.
   418	
   419	**What may slip from Launch to 1.x if time runs short**, in this order: SCR-4 region zoom (fallback: zoom the full-resolution stream), SCR-5 mixed-display mapping beyond one display, LAY-12 layout files, LAY-15 editor extras, the iPad layout. Everything else holds.
   420	
   421	| # | Scope | Exit test |
   422	|---|---|---|
   423	| S | **Spikes first, on the real devices**, each a throwaway that answers one question: (a) ScreenCaptureKit to VideoToolbox to the phone's decoder, latency measured, with the capture region changed live as zoom follows the pointer; (b) lock by shortcut, Space switching by shortcut, brightness keys on the built-in display, display off, system sleep; (c) an Action button intent from a locked iPhone; (d) Accessibility focus in Chrome, VS Code and Slack; (e) a Mac provisioning profile for Ferry Host from the personal team | Each question answered yes or no with evidence in `docs/spikes/`; the PRD updated where an answer is no |
   424	| M0 | Repo, XcodeGen project (Ferry, Ferry Host, Ferry Probe), FerryKit with Noise (vectors and the CryptoKit detail tests), schema, framing, in-memory transport, fault injector; tokens and fonts in both apps; `make build test` | All three build for simulator, device and Mac; FerryKit tests pass, including the Noise vectors, fuzzing and seeded fault runs |
   425	| M1 | Bonjour, QR pairing with match code and Allow, sessions with heartbeat and release, reconnect, policy and permissions; the Pad (PAD rows); Ferry Host menu, pill, pause hotkey, local input wins | Simulator and iPhone each pair with the real Ferry Host; swipes move the real pointer by the expected amount; clicks, double clicks and scrolls arrive at the probe; every release case and the pairing security cases in section 13 pass |
   426	| M2 | Keyboard (KEY L rows), Follow focus | Typed English, Arabic, emoji and a dictated sentence arrive intact at the probe's text view and web page; typing safety cases pass; the app matrix is filled in; the Follow focus gate is measured |
   427	| M3a | Media, apps, system (MED, APP, SYS L rows), keep-awake while connected (INT-5) | Each action checked by an independent read: volume through AppleScript, front app through `NSWorkspace`, lock through the session state; honest states on the TV (no software volume, no brightness) |
   428	| M3b | Shortcuts, clipboard, files, App Intents, build expiry warning (INT-4) | A test Shortcut's output, the pasteboard after paste and copy, the received file's bytes; every intent run once with the phone locked and once unlocked, each behaving as its INT-1 authentication rule says; the expiry warning shown for a profile set to expire within 48 hours |
   429	| Daily driver | Hatim uses Ferry for a few days on the couch and at the desk | His notes become the next fixes before M4 |
   430	| M4 | Screen (SCR L rows) | The phone shows the Mac display; touches hit known targets in the probe on each display arrangement available; frame rate and pipeline latency recorded |
   431	| M5 | Layouts (LAY L rows), starter layouts, import and export | Five held controls at once arrive as five held keys in the probe; joystick diagonals, tilt, repeat and per-app switching verified |
   432	| M6 | Night, Arabic, iPad layout, settings, Diagnostics, first run polish, final app icons and mark | Screenshots of every screen in Paper and Night, English and Arabic; the section 4 measures recorded on the iPhone |
   433	| Release phase | Paid account, Developer ID signing and notarisation, host updates, TestFlight, persistent-capture entitlement request, pricing. Security gates: an independent review of the Noise and pairing code, and Ferry Host split into a sandboxed network process and a control process over XPC | Decided with Hatim |
   434	| Experiment | USB transport through the system's device multiplexer | Pass only if it survives lock, reconnect and a phone without Xcode attached |
   435	

hook: PreToolUse
hook: PreToolUse
hook: PreToolUse
hook: PreToolUse
hook: PreToolUse Completed
hook: PreToolUse Completed
hook: PreToolUse Completed
hook: PreToolUse Completed
exec
/bin/zsh -lc "nl -ba FerryHost/Input/Injector.swift | sed -n '90,180p'; rg -n 'class Text|struct Text|InputSource' FerryHost/Input -g '*.swift'" in /Users/hatim/Desktop/ferry
 succeeded in 0ms:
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
   151	        guard let e = CGEvent(keyboardEventSource: source, virtualKey: code, keyDown: down) else { return }
   152	        e.flags = flags
   153	        if autorepeat { e.setIntegerValueField(.keyboardEventAutorepeat, value: 1) }
   154	        post(e)
   155	    }
   156	
   157	    private func startRepeat(_ code: UInt16, flags: CGEventFlags) {
   158	        stopRepeat()
   159	        repeatingKey = code
   160	        let t = DispatchSource.makeTimerSource(queue: queue)
   161	        let delay = max(0.15, NSEvent.keyRepeatDelay), interval = max(0.015, NSEvent.keyRepeatInterval)
   162	        t.schedule(deadline: .now() + delay, repeating: interval)
   163	        t.setEventHandler { [weak self] in
   164	            guard let self, self.keysDown.contains(code) else { self?.stopRepeat(); return }
   165	            self.postKey(code, down: true, flags: flags.union(self.modifiersFromKeys).union(Injector.extraFlags(for: code)), autorepeat: true)
   166	        }
   167	        repeatTimer = t
   168	        t.resume()
   169	    }
   170	
   171	    private func stopRepeat() {
   172	        repeatTimer?.cancel()
   173	        repeatTimer = nil
   174	        repeatingKey = nil
   175	    }
   176	
   177	    /// Releases every key, modifier and button this injector holds.
   178	    func releaseEverything() {
   179	        stopRepeat()
   180	        for code in keysDown { postKey(code, down: false, flags: []) }
FerryHost/Input/KeyboardLayoutMap.swift:15:            forName: NSNotification.Name(kTISNotifySelectedKeyboardInputSourceChanged as String),
FerryHost/Input/KeyboardLayoutMap.swift:30:        guard let current = TISCopyCurrentKeyboardInputSource()?.takeRetainedValue() else { return }
FerryHost/Input/KeyboardLayoutMap.swift:33:        if let type = KeyboardLayoutMap.string(current, kTISPropertyInputSourceType),
FerryHost/Input/KeyboardLayoutMap.swift:37:        guard let layoutSource = TISCopyCurrentKeyboardLayoutInputSource()?.takeRetainedValue(),
FerryHost/Input/KeyboardLayoutMap.swift:38:              let raw = TISGetInputSourceProperty(layoutSource, kTISPropertyUnicodeKeyLayoutData) else { return }
FerryHost/Input/KeyboardLayoutMap.swift:68:    private static func string(_ source: TISInputSource, _ key: CFString) -> String? {
FerryHost/Input/KeyboardLayoutMap.swift:69:        guard let p = TISGetInputSourceProperty(source, key) else { return nil }

exec
/bin/zsh -lc 'nl -ba FerryHost/Input/TextInjector.swift 2>/dev/null || true; rg --files FerryHost/Input' in /Users/hatim/Desktop/ferry
 succeeded in 0ms:
FerryHost/Input/KeyboardLayoutMap.swift
FerryHost/Input/Injector.swift

exec
/bin/zsh -lc "rg -n 'func type\\(|pasteApp|InputSource|Unicode|keyboard layout|UCKeyTranslate|paste' FerryHost/Input FerryHost -g '*.swift'" in /Users/hatim/Desktop/ferry
exec
/bin/zsh -lc "rg -n 'paste|autocorrect|followFocus|per-app|code|password' Ferry/App Ferry/Modes FerryHost -g '*.swift'" in /Users/hatim/Desktop/ferry
 succeeded in 0ms:
FerryHost/Input/KeyboardLayoutMap.swift:5:/// Which characters the Mac's current keyboard layout can type with one key plus at most Shift and Option,
FerryHost/Input/KeyboardLayoutMap.swift:15:            forName: NSNotification.Name(kTISNotifySelectedKeyboardInputSourceChanged as String),
FerryHost/Input/KeyboardLayoutMap.swift:30:        guard let current = TISCopyCurrentKeyboardInputSource()?.takeRetainedValue() else { return }
FerryHost/Input/KeyboardLayoutMap.swift:33:        if let type = KeyboardLayoutMap.string(current, kTISPropertyInputSourceType),
FerryHost/Input/KeyboardLayoutMap.swift:37:        guard let layoutSource = TISCopyCurrentKeyboardLayoutInputSource()?.takeRetainedValue(),
FerryHost/Input/KeyboardLayoutMap.swift:38:              let raw = TISGetInputSourceProperty(layoutSource, kTISPropertyUnicodeKeyLayoutData) else { return }
FerryHost/Input/KeyboardLayoutMap.swift:54:                    let status = UCKeyTranslate(base, code, UInt16(kUCKeyActionDown), modState, kbType,
FerryHost/Input/KeyboardLayoutMap.swift:68:    private static func string(_ source: TISInputSource, _ key: CFString) -> String? {
FerryHost/Input/KeyboardLayoutMap.swift:69:        guard let p = TISGetInputSourceProperty(source, key) else { return nil }
FerryHost/Input/KeyboardLayoutMap.swift:74:/// The paste path for apps that ignore Unicode events (PRD KEY-2): save every item, write the text, press ⌘V,
FerryHost/Input/KeyboardLayoutMap.swift:75:/// and restore the saved items only if nobody else wrote to the pasteboard in the meantime.
FerryHost/Input/KeyboardLayoutMap.swift:79:    static func paste(_ text: String, pressPaste: @escaping @Sendable () -> Void) {
FerryHost/Input/KeyboardLayoutMap.swift:82:            let saved: [NSPasteboardItem] = (pb.pasteboardItems ?? []).map { item in
FerryHost/Input/Injector.swift:196:    enum TextPath: String, Sendable { case keys, unicode, paste }
FerryHost/Input/Injector.swift:199:    func type(_ text: String, deleting: Int, pasteApp: Bool) {
FerryHost/Input/Injector.swift:204:        if pasteApp, text.contains(where: { layout.lookup($0) == nil && !$0.isNewline }) {
FerryHost/Input/Injector.swift:205:            Paster.paste(text) { [weak self] in self?.tap(KeyCode.v, flags: .maskCommand) }
FerryHost/Input/Injector.swift:214:                typeUnicode(String(ch))
FerryHost/Input/Injector.swift:219:    private func typeUnicode(_ s: String) {
FerryHost/Input/Injector.swift:225:                e.keyboardSetUnicodeString(stringLength: chunk.count, unicodeString: chunk)
FerryHost/Input/KeyboardLayoutMap.swift:5:/// Which characters the Mac's current keyboard layout can type with one key plus at most Shift and Option,
FerryHost/Input/KeyboardLayoutMap.swift:15:            forName: NSNotification.Name(kTISNotifySelectedKeyboardInputSourceChanged as String),
FerryHost/Input/KeyboardLayoutMap.swift:30:        guard let current = TISCopyCurrentKeyboardInputSource()?.takeRetainedValue() else { return }
FerryHost/Input/KeyboardLayoutMap.swift:33:        if let type = KeyboardLayoutMap.string(current, kTISPropertyInputSourceType),
FerryHost/Input/KeyboardLayoutMap.swift:37:        guard let layoutSource = TISCopyCurrentKeyboardLayoutInputSource()?.takeRetainedValue(),
FerryHost/Input/KeyboardLayoutMap.swift:38:              let raw = TISGetInputSourceProperty(layoutSource, kTISPropertyUnicodeKeyLayoutData) else { return }
FerryHost/Input/KeyboardLayoutMap.swift:54:                    let status = UCKeyTranslate(base, code, UInt16(kUCKeyActionDown), modState, kbType,
FerryHost/Input/KeyboardLayoutMap.swift:68:    private static func string(_ source: TISInputSource, _ key: CFString) -> String? {
FerryHost/Input/KeyboardLayoutMap.swift:69:        guard let p = TISGetInputSourceProperty(source, key) else { return nil }
FerryHost/Input/KeyboardLayoutMap.swift:74:/// The paste path for apps that ignore Unicode events (PRD KEY-2): save every item, write the text, press ⌘V,
FerryHost/Input/KeyboardLayoutMap.swift:75:/// and restore the saved items only if nobody else wrote to the pasteboard in the meantime.
FerryHost/Input/KeyboardLayoutMap.swift:79:    static func paste(_ text: String, pressPaste: @escaping @Sendable () -> Void) {
FerryHost/Input/KeyboardLayoutMap.swift:82:            let saved: [NSPasteboardItem] = (pb.pasteboardItems ?? []).map { item in
FerryHost/Input/Injector.swift:196:    enum TextPath: String, Sendable { case keys, unicode, paste }
FerryHost/Input/Injector.swift:199:    func type(_ text: String, deleting: Int, pasteApp: Bool) {
FerryHost/Input/Injector.swift:204:        if pasteApp, text.contains(where: { layout.lookup($0) == nil && !$0.isNewline }) {
FerryHost/Input/Injector.swift:205:            Paster.paste(text) { [weak self] in self?.tap(KeyCode.v, flags: .maskCommand) }
FerryHost/Input/Injector.swift:214:                typeUnicode(String(ch))
FerryHost/Input/Injector.swift:219:    private func typeUnicode(_ s: String) {
FerryHost/Input/Injector.swift:225:                e.keyboardSetUnicodeString(stringLength: chunk.count, unicodeString: chunk)
FerryHost/Session/ControlSession.swift:167:        let pasteApp = false
FerryHost/Session/ControlSession.swift:182:                injector.type(insert, deleting: e == epoch ? Int(delete) : 0, pasteApp: pasteApp)
FerryHost/Session/CommandRouter.swift:95:        case .pasteToMac(let item):
FerryHost/Apps/Apps.swift:110:        if let image = NSImage(pasteboard: pb), let fitted = fit(image) { return .png(fitted) }

 succeeded in 0ms:
Ferry/Modes/Keyboard.swift:40:        guard m.settings.followFocus == .automatic else { return }
Ferry/Modes/Keyboard.swift:73:        autocorrectionType = settings.autocorrect ? .yes : .no
Ferry/Modes/Keyboard.swift:74:        autocapitalizationType = settings.autocorrect ? .sentences : .none
Ferry/Modes/Keyboard.swift:75:        spellCheckingType = settings.autocorrect ? .yes : .no
Ferry/Modes/Keyboard.swift:177:                        ForEach(keysPage, id: \.1) { label, code in key(label, code) }
Ferry/Modes/Keyboard.swift:179:                        ForEach(functionPage, id: \.1) { label, code in key(label, code) }
Ferry/Modes/Keyboard.swift:186:                    ForEach(shortcuts, id: \.0) { name, hint, code, m in
Ferry/Modes/Keyboard.swift:188:                            model.connection?.tap(code, modifiers: m.union(mods.consume()))
Ferry/Modes/Keyboard.swift:216:    private func key(_ label: String, _ code: UInt16) -> some View {
Ferry/Modes/Keyboard.swift:218:            model.connection?.tap(code, modifiers: mods.consume())
Ferry/Modes/Keyboard.swift:222:        .accessibilityLabel(KeyCode.label(for: code))
Ferry/Modes/Apps.swift:23:                        .textInputAutocapitalization(.never).autocorrectionDisabled()
Ferry/Modes/Apps.swift:74:                        TextField("Paste a link", text: $link).font(Tok.sans(15)).textInputAutocapitalization(.never).autocorrectionDisabled()
FerryHost/Session/PairSession.swift:43:        guard frame.type == .hello, let hello = try? WireJSON.decode(Hello.self, from: frame.payload),
FerryHost/Session/PairSession.swift:45:            channel.send(Frame(.goodbye, (try? WireJSON.encode(Goodbye(.protocolError))) ?? Data()), thenClose: true)
FerryHost/Session/PairSession.swift:58:            channel.send(Frame(.goodbye, (try? WireJSON.encode(Goodbye(.tokenInvalid, "This pairing code is no longer valid. Start pairing again on the Mac."))) ?? Data()), thenClose: true)
FerryHost/Session/PairSession.swift:64:        channel.send(Frame(.event, (try? WireJSON.encode(HostEvent.pairing(status))) ?? Data()), thenClose: true)
Ferry/App/AppModel.swift:40:    var followFocus: FollowFocus = .automatic
Ferry/App/AppModel.swift:41:    var autocorrect = true
Ferry/App/AppModel.swift:47:        guard let d = UserDefaults.standard.data(forKey: "inputSettings"), let s = try? JSONDecoder().decode(InputSettings.self, from: d) else { return InputSettings() }
Ferry/App/AppModel.swift:52:        if let d = try? JSONEncoder().encode(self) { UserDefaults.standard.set(d, forKey: "inputSettings") }
Ferry/App/AppModel.swift:94:            notice = "That is not a Ferry pairing code."
FerryHost/Session/HostServer.swift:89:    /// The Mac's addresses on active interfaces, for the pairing QR code.
FerryHost/Session/TrustStore.swift:33:        if let data = try? Data(contentsOf: url), let list = try? JSONDecoder().decode([PairedPhone].self, from: data) {
FerryHost/Session/TrustStore.swift:76:                guard let data = try? JSONEncoder().encode(snapshot) else { return }
FerryHost/Session/TrustStore.swift:101:        let loaded = (try? JSONDecoder().decode([Entry].self, from: Data(contentsOf: url))) ?? []
FerryHost/Session/TrustStore.swift:134:                guard let data = try? JSONEncoder().encode(snapshot) else { return }
Ferry/Modes/Layouts/PlayEngine.swift:8:/// Keys are counted per code, so two controls holding the same key send one key down and one key up.
Ferry/Modes/Layouts/PlayEngine.swift:41:        var held: [(code: UInt16, modifiers: ModifierKeys)] = []
Ferry/Modes/Layouts/PlayEngine.swift:109:            for k in rt.held.reversed() { release(k.code, k.modifiers) }
Ferry/Modes/Layouts/PlayEngine.swift:128:        for (code, entry) in keyCounts { connection?.send(.key(code: code, down: false, modifiers: entry.modifiers)) }
Ferry/Modes/Layouts/PlayEngine.swift:135:    // MARK: Keys, counted per code
Ferry/Modes/Layouts/PlayEngine.swift:137:    private func press(_ code: UInt16, _ mods: ModifierKeys) {
Ferry/Modes/Layouts/PlayEngine.swift:138:        if let e = keyCounts[code] {
Ferry/Modes/Layouts/PlayEngine.swift:139:            keyCounts[code] = (e.count + 1, e.modifiers)
Ferry/Modes/Layouts/PlayEngine.swift:141:            keyCounts[code] = (1, mods)
Ferry/Modes/Layouts/PlayEngine.swift:142:            connection?.send(.key(code: code, down: true, modifiers: mods))
Ferry/Modes/Layouts/PlayEngine.swift:146:    private func release(_ code: UInt16, _ mods: ModifierKeys) {
Ferry/Modes/Layouts/PlayEngine.swift:147:        guard let e = keyCounts[code] else { return }
Ferry/Modes/Layouts/PlayEngine.swift:149:            keyCounts[code] = nil
Ferry/Modes/Layouts/PlayEngine.swift:150:            connection?.send(.key(code: code, down: false, modifiers: e.modifiers))
Ferry/Modes/Layouts/PlayEngine.swift:152:            keyCounts[code] = (e.count - 1, e.modifiers)
Ferry/Modes/Layouts/PlayEngine.swift:157:    private func tapKey(_ code: UInt16, _ mods: ModifierKeys) {
Ferry/Modes/Layouts/PlayEngine.swift:158:        if keyCounts[code] != nil {
Ferry/Modes/Layouts/PlayEngine.swift:159:            connection?.send(.key(code: code, down: true, modifiers: mods))
Ferry/Modes/Layouts/PlayEngine.swift:161:            connection?.tap(code, modifiers: mods)
Ferry/Modes/Layouts/PlayEngine.swift:165:    private func hold(_ rt: Runtime, _ code: UInt16, _ mods: ModifierKeys) {
Ferry/Modes/Layouts/PlayEngine.swift:166:        press(code, mods)
Ferry/Modes/Layouts/PlayEngine.swift:167:        rt.held.append((code, mods))
Ferry/Modes/Layouts/PlayEngine.swift:171:        for k in rt.held.reversed() { release(k.code, k.modifiers) }
Ferry/Modes/Layouts/PlayEngine.swift:276:            if b.repeatWhileHeld || KeyCode.modifiers[k.code] != nil {
Ferry/Modes/Layouts/PlayEngine.swift:277:                hold(rt, k.code, k.modifiers)
Ferry/Modes/Layouts/PlayEngine.swift:279:                tapKey(k.code, k.modifiers)
Ferry/Modes/Layouts/PlayEngine.swift:281:        case .combo(let codes):
Ferry/Modes/Layouts/PlayEngine.swift:283:            for code in codes { hold(rt, code, []) }
Ferry/Modes/Layouts/PlayEngine.swift:314:                self.tapKey(step.key.code, step.key.modifiers)
Ferry/Modes/Layouts/PlayEngine.swift:347:        let before = Set(rt.held.map(\.code))
Ferry/Modes/Layouts/PlayEngine.swift:348:        for code in before.subtracting(keys) {
Ferry/Modes/Layouts/PlayEngine.swift:349:            release(code, [])
Ferry/Modes/Layouts/PlayEngine.swift:350:            rt.held.removeAll { $0.code == code }
Ferry/Modes/Layouts/PlayEngine.swift:352:        for code in keys.subtracting(before) { hold(rt, code, []) }
Ferry/Modes/Layouts/PlayEngine.swift:558:            case .key(let k): tapKey(k.code, k.modifiers)
Ferry/Modes/Layouts/PlayEngine.swift:559:            case .combo(let codes):
Ferry/Modes/Layouts/PlayEngine.swift:560:                for code in codes { press(code, []) }
Ferry/Modes/Layouts/PlayEngine.swift:561:                for code in codes.reversed() { release(code, []) }
FerryHost/Screen/ScreenStreamer.swift:7:/// Captures a display and encodes it for the phone (PRD 6.5), following the screen spike (docs/spikes/screen.md):
FerryHost/Screen/ScreenStreamer.swift:8:/// HEVC with low-latency rate control on the hardware encoder (H.264 as the fallback), keyframes only at the
FerryHost/Screen/ScreenStreamer.swift:14:    private var encoder: VTCompressionSession?
FerryHost/Screen/ScreenStreamer.swift:15:    private var codec: VideoFrame.Codec = .hevc
FerryHost/Screen/ScreenStreamer.swift:62:            if let e = encoder { VTCompressionSessionInvalidate(e) }
FerryHost/Screen/ScreenStreamer.swift:63:            encoder = nil
FerryHost/Screen/ScreenStreamer.swift:73:            throw NSError(domain: "Ferry", code: 1, userInfo: [NSLocalizedDescriptionKey: "No display to capture"])
FerryHost/Screen/ScreenStreamer.swift:102:            try queue.sync { try makeEncoder(size: size, quality: r.quality) }
FerryHost/Screen/ScreenStreamer.swift:124:    private func makeEncoder(size: CGSize, quality: ScreenRequest.Quality) throws {
FerryHost/Screen/ScreenStreamer.swift:125:        if let e = encoder { VTCompressionSessionInvalidate(e) }
FerryHost/Screen/ScreenStreamer.swift:126:        encoder = nil
FerryHost/Screen/ScreenStreamer.swift:129:            kVTVideoEncoderSpecification_EnableLowLatencyRateControl: true,
FerryHost/Screen/ScreenStreamer.swift:130:            kVTVideoEncoderSpecification_RequireHardwareAcceleratedVideoEncoder: true,
FerryHost/Screen/ScreenStreamer.swift:134:            let status = VTCompressionSessionCreate(allocator: nil, width: Int32(size.width), height: Int32(size.height), codecType: type,
FerryHost/Screen/ScreenStreamer.swift:135:                                                    encoderSpecification: spec as CFDictionary, imageBufferAttributes: nil,
FerryHost/Screen/ScreenStreamer.swift:155:            VTCompressionSessionPrepareToEncodeFrames(s)
FerryHost/Screen/ScreenStreamer.swift:156:            encoder = s
FerryHost/Screen/ScreenStreamer.swift:157:            codec = c
FerryHost/Screen/ScreenStreamer.swift:160:        throw NSError(domain: "Ferry", code: 2, userInfo: [NSLocalizedDescriptionKey: "No hardware video encoder"])
FerryHost/Screen/ScreenStreamer.swift:166:        guard type == .screen, !stopped, let encoder, sample.isValid,
FerryHost/Screen/ScreenStreamer.swift:183:        let frameRegion = region, display = displayID, size = outputSize, c = codec
FerryHost/Screen/ScreenStreamer.swift:185:        let props: CFDictionary? = key ? [kVTEncodeFrameOptionKey_ForceKeyFrame: true] as CFDictionary : nil
FerryHost/Screen/ScreenStreamer.swift:186:        VTCompressionSessionEncodeFrame(encoder, imageBuffer: pixels, presentationTimeStamp: pts, duration: .invalid,
FerryHost/Screen/ScreenStreamer.swift:187:                                        frameProperties: props, infoFlagsOut: nil) { [weak self] status, _, encoded in
FerryHost/Screen/ScreenStreamer.swift:189:            guard status == noErr, let encoded, let frame = ScreenStreamer.frame(
FerryHost/Screen/ScreenStreamer.swift:190:                from: encoded, number: n, codec: c, captureTime: captureNs, display: display, region: frameRegion,
FerryHost/Screen/ScreenStreamer.swift:209:    static func frame(from sample: CMSampleBuffer, number: UInt32, codec: VideoFrame.Codec, captureTime: UInt64, display: UInt32,
FerryHost/Screen/ScreenStreamer.swift:221:            sets = parameterSets(format, codec: codec)
FerryHost/Screen/ScreenStreamer.swift:223:        return VideoFrame(number: number, isKeyframe: !notSync, codec: codec, captureTime: captureTime, display: display,
FerryHost/Screen/ScreenStreamer.swift:228:    private static func parameterSets(_ format: CMFormatDescription, codec: VideoFrame.Codec) -> [Data] {
FerryHost/Screen/ScreenStreamer.swift:232:            codec == .hevc
Ferry/Modes/Layouts/PlaySurface.swift:37:    required init?(coder: NSCoder) { fatalError() }
Ferry/Modes/Layouts/PlaySurface.swift:179:            parts.append(KeyCode.spokenName(for: k.code))
Ferry/Modes/Layouts/PlaySurface.swift:184:        case .combo(let codes): return codes.map { KeyCode.spokenName(for: $0) }.joined(separator: " plus ")
FerryHost/Apps/Apps.swift:110:        if let image = NSImage(pasteboard: pb), let fitted = fit(image) { return .png(fitted) }
FerryHost/Session/HostCore.swift:77:        if let d = UserDefaults.standard.data(forKey: "pairingBackoff"), let b = try? JSONDecoder().decode(PairingBackoff.self, from: d) {
FerryHost/Session/HostCore.swift:290:                guard frame.type == .hello, let hello = try? WireJSON.decode(Hello.self, from: frame.payload),
FerryHost/Session/HostCore.swift:295:                    channel.send(Frame(.goodbye, (try? WireJSON.encode(Goodbye(.tokenInvalid))) ?? Data()), thenClose: true)
FerryHost/Session/HostCore.swift:440:            ui(.allowCancelled("Someone else used this pairing code. Start pairing again."))
FerryHost/Session/HostCore.swift:447:        if let d = try? JSONEncoder().encode(backoff) { UserDefaults.standard.set(d, forKey: "pairingBackoff") }
FerryHost/Session/CommandRouter.swift:95:        case .pasteToMac(let item):
FerryHost/Session/CommandRouter.swift:159:        let (code, out) = CommandRouter.run("/usr/bin/shortcuts", ["list", "--show-identifiers"], timeout: 20)
FerryHost/Session/CommandRouter.swift:160:        guard code == 0 else { return .failure(CommandFailure(.failed, "Could not read the Shortcuts library.")) }
FerryHost/Session/CommandRouter.swift:180:        let (code, _) = CommandRouter.run("/usr/bin/shortcuts", args, timeout: 60, register: { [weak self] p in
FerryHost/Session/CommandRouter.swift:184:        if code == -2 { return .failure(CommandFailure(.timedOut, "The shortcut took longer than 60 seconds. It may be waiting for an answer on the Mac.")) }
FerryHost/Session/CommandRouter.swift:185:        if code == 15 || code == -15 { return .failure(CommandFailure(.cancelled, "Stopped.")) }
FerryHost/Session/CommandRouter.swift:186:        guard code == 0 else { return .failure(CommandFailure(.failed, "The shortcut stopped with an error.")) }
FerryHost/Session/ControlSession.swift:69:            guard frame.type == .hello, let hello = try? WireJSON.decode(Hello.self, from: frame.payload), hello.role == .control else {
FerryHost/Session/ControlSession.swift:98:            channel.send(Frame(.pong, pong.encoded()))
FerryHost/Session/ControlSession.swift:101:            guard let env = try? WireJSON.decode(CommandEnvelope.self, from: frame.payload) else {
FerryHost/Session/ControlSession.swift:155:        case let .key(code, down, mods): heldMods["k\(code)"] = down ? mods : nil
FerryHost/Session/ControlSession.swift:162:        case let .key(code, true, _): epochEnds = KeyCode.navigation.contains(code)
FerryHost/Session/ControlSession.swift:167:        let pasteApp = false
FerryHost/Session/ControlSession.swift:178:            case let .key(code, down, mods):
FerryHost/Session/ControlSession.swift:179:                injector.key(code, down: down, modifiers: Injector.flags(for: mods))
FerryHost/Session/ControlSession.swift:182:                injector.type(insert, deleting: e == epoch ? Int(delete) : 0, pasteApp: pasteApp)
FerryHost/Session/ControlSession.swift:285:            let encoded = (try? WireJSON.encode(Reply(id: id, result: result))) ?? Data()
FerryHost/Session/ControlSession.swift:286:            if encoded.count > FrameType.reply.maxPayload {
FerryHost/Session/ControlSession.swift:289:                channel.send(Frame(.reply, encoded))
FerryHost/Session/ControlSession.swift:318:                ch.send(Frame(.videoFrame, frame.encoded()))
FerryHost/Session/ControlSession.swift:340:            let receiver = FileReceiver(phoneName: phone.name) { message in ch.send(Frame(.bulk, message.encoded())) }
FerryHost/Session/ControlSession.swift:386:            if case .goodbye(let g) = how { channel.send(Frame(.goodbye, (try? WireJSON.encode(g)) ?? Data()), thenClose: true) }
Ferry/Modes/Onboarding.swift:48:                Text("Macs running Ferry Host on this Wi-Fi. A new Mac pairs by scanning its code.")
Ferry/Modes/Onboarding.swift:67:                            subtitle: known != nil ? "Paired · this Wi-Fi" : "Not paired · scan its code") {
Ferry/Modes/Onboarding.swift:75:                    Row(icon: "qrcode.viewfinder", title: "Scan the code on the Mac", subtitle: "Pairs with no typing") { model.onboarding = .scan }
Ferry/Modes/Onboarding.swift:134:                QRScanner { code in
Ferry/Modes/Onboarding.swift:135:                    if let url = URL(string: code), url.scheme == "ferry" { model.open(url: url) }
Ferry/Modes/Onboarding.swift:139:                    Text("Point at the code on your Mac").font(Tok.serif(30)).foregroundStyle(Tok.paper).multilineTextAlignment(.center)
Ferry/Modes/Onboarding.swift:231:            let codes = objects.compactMap { ($0 as? AVMetadataMachineReadableCodeObject)?.stringValue }
Ferry/Modes/Onboarding.swift:233:                guard !done, let code = codes.first(where: { $0.hasPrefix("ferry://") }) else { return }
Ferry/Modes/Onboarding.swift:237:                onCode?(code)
Ferry/Modes/Onboarding.swift:252:            Text("A Mac you have not paired with still needs its code once: open Pair a phone in the Ferry menu on the Mac, then scan it. After pairing, Ferry remembers the Mac's addresses, including a Tailscale address, and tries them when Bonjour cannot find it.")
Ferry/Modes/Onboarding.swift:255:            Button("Scan the code") { model.onboarding = .scan }.buttonStyle(LoomButtonStyle())
Ferry/Modes/Onboarding.swift:275:            case .waitingForAllow(let code):
Ferry/Modes/Onboarding.swift:276:                Text("Check the code").font(Tok.serif(34)).foregroundStyle(palette.head)
Ferry/Modes/Onboarding.swift:279:                Text(code).font(Tok.serif(64, fixed: true)).tracking(2.5).foregroundStyle(palette.head).padding(.top, 40)
Ferry/Modes/Onboarding.swift:280:                    .accessibilityLabel("Code \(code.replacingOccurrences(of: " ", with: ""))")
Ferry/Modes/MainShell.swift:167:                    Row(icon: "qrcode.viewfinder", title: "Pair another Mac", subtitle: "Scan its code") {
FerryHost/Input/KeyboardLayoutMap.swift:38:              let raw = TISGetInputSourceProperty(layoutSource, kTISPropertyUnicodeKeyLayoutData) else { return }
FerryHost/Input/KeyboardLayoutMap.swift:50:                for code in UInt16(0)..<UInt16(51) where !skip.contains(code) {
FerryHost/Input/KeyboardLayoutMap.swift:54:                    let status = UCKeyTranslate(base, code, UInt16(kUCKeyActionDown), modState, kbType,
FerryHost/Input/KeyboardLayoutMap.swift:59:                          ch.unicodeScalars.allSatisfy({ !CharacterSet.controlCharacters.contains($0) }) else { continue }
FerryHost/Input/KeyboardLayoutMap.swift:60:                    if built[ch] == nil { built[ch] = (code, flags) }
FerryHost/Input/KeyboardLayoutMap.swift:74:/// The paste path for apps that ignore Unicode events (PRD KEY-2): save every item, write the text, press ⌘V,
FerryHost/Input/KeyboardLayoutMap.swift:75:/// and restore the saved items only if nobody else wrote to the pasteboard in the meantime.
FerryHost/Input/KeyboardLayoutMap.swift:79:    static func paste(_ text: String, pressPaste: @escaping @Sendable () -> Void) {
FerryHost/Input/KeyboardLayoutMap.swift:82:            let saved: [NSPasteboardItem] = (pb.pasteboardItems ?? []).map { item in
Ferry/Modes/More.swift:67:                                Task { await paste(providers) }
Ferry/Modes/More.swift:198:    private func paste(_ providers: [NSItemProvider]) async {
Ferry/Modes/More.swift:201:            c?.perform(.pasteToMac(.url(url.absoluteString)))
Ferry/Modes/More.swift:204:            c?.perform(.pasteToMac(.text(text)))
Ferry/Modes/More.swift:207:            c?.perform(.pasteToMac(.png(data)))
Ferry/Modes/More.swift:276:                    Picker("Open the keyboard on Mac text fields", selection: $model.settings.followFocus) {
Ferry/Modes/More.swift:281:                    Toggle("Autocorrect and capitals", isOn: $model.settings.autocorrect)
FerryHost/Input/Injector.swift:128:    func key(_ code: UInt16, down: Bool, modifiers: CGEventFlags) {
FerryHost/Input/Injector.swift:129:        if let mod = KeyCode.modifiers[code] {
FerryHost/Input/Injector.swift:132:            guard let e = CGEvent(keyboardEventSource: source, virtualKey: code, keyDown: down) else { return }
FerryHost/Input/Injector.swift:138:        if down { keysDown.insert(code) } else { keysDown.remove(code) }
FerryHost/Input/Injector.swift:139:        postKey(code, down: down, flags: modifiers.union(modifiersFromKeys).union(Injector.extraFlags(for: code)))
FerryHost/Input/Injector.swift:140:        if down { startRepeat(code, flags: modifiers) } else if repeatingKey == code { stopRepeat() }
FerryHost/Input/Injector.swift:144:    func tap(_ code: UInt16, flags: CGEventFlags) {
FerryHost/Input/Injector.swift:145:        let f = flags.union(Injector.extraFlags(for: code))
FerryHost/Input/Injector.swift:146:        postKey(code, down: true, flags: f)
FerryHost/Input/Injector.swift:147:        postKey(code, down: false, flags: f)
FerryHost/Input/Injector.swift:150:    private func postKey(_ code: UInt16, down: Bool, flags: CGEventFlags, autorepeat: Bool = false) {
FerryHost/Input/Injector.swift:151:        guard let e = CGEvent(keyboardEventSource: source, virtualKey: code, keyDown: down) else { return }
FerryHost/Input/Injector.swift:157:    private func startRepeat(_ code: UInt16, flags: CGEventFlags) {
FerryHost/Input/Injector.swift:159:        repeatingKey = code
FerryHost/Input/Injector.swift:164:            guard let self, self.keysDown.contains(code) else { self?.stopRepeat(); return }
FerryHost/Input/Injector.swift:165:            self.postKey(code, down: true, flags: flags.union(self.modifiersFromKeys).union(Injector.extraFlags(for: code)), autorepeat: true)
FerryHost/Input/Injector.swift:180:        for code in keysDown { postKey(code, down: false, flags: []) }
FerryHost/Input/Injector.swift:196:    enum TextPath: String, Sendable { case keys, unicode, paste }
FerryHost/Input/Injector.swift:199:    func type(_ text: String, deleting: Int, pasteApp: Bool) {
FerryHost/Input/Injector.swift:204:        if pasteApp, text.contains(where: { layout.lookup($0) == nil && !$0.isNewline }) {
FerryHost/Input/Injector.swift:205:            Paster.paste(text) { [weak self] in self?.tap(KeyCode.v, flags: .maskCommand) }
FerryHost/Input/Injector.swift:211:            if let (code, flags) = layout.lookup(ch) {
FerryHost/Input/Injector.swift:212:                tap(code, flags: flags)
FerryHost/Input/Injector.swift:214:                typeUnicode(String(ch))
FerryHost/Input/Injector.swift:219:    private func typeUnicode(_ s: String) {
FerryHost/Input/Injector.swift:225:                e.keyboardSetUnicodeString(stringLength: chunk.count, unicodeString: chunk)
FerryHost/Input/Injector.swift:324:    static func extraFlags(for code: UInt16) -> CGEventFlags {
FerryHost/Input/Injector.swift:326:        if arrows.contains(code) { return [.maskNumericPad, .maskSecondaryFn] }
FerryHost/Input/Injector.swift:327:        if KeyCode.functionKeys.contains(code) || [KeyCode.home, KeyCode.end, KeyCode.pageUp, KeyCode.pageDown, KeyCode.forwardDelete].contains(code) {
Ferry/Modes/Layouts/LayoutLibrary.swift:59:            guard let data = try? Data(contentsOf: f), let l = try? Layout.decode(data) else { continue }
Ferry/Modes/Layouts/LayoutLibrary.swift:128:            var l = try Layout.decode(try Data(contentsOf: url))
FerryHost/App/HostController.swift:86:            HostLog.write("allow requested by \(r.phoneName) code \(r.matchCode)")
Ferry/Modes/Pad.swift:221:    required init?(coder: NSCoder) { fatalError() }
Ferry/Modes/Layouts/LayoutInspector.swift:77:                            .textInputAutocapitalization(.never).autocorrectionDisabled()
Ferry/Modes/Layouts/LayoutInspector.swift:109:            KeyPickerSheet(title: "\(dir.name) key") { code in
Ferry/Modes/Layouts/LayoutInspector.swift:113:                    case .up: s.keys.up = code
Ferry/Modes/Layouts/LayoutInspector.swift:114:                    case .left: s.keys.left = code
Ferry/Modes/Layouts/LayoutInspector.swift:115:                    case .down: s.keys.down = code
Ferry/Modes/Layouts/LayoutInspector.swift:116:                    case .right: s.keys.right = code
Ferry/Modes/Layouts/LayoutInspector.swift:207:                        Button { pickingKey = d } label: { Keycap(text: KeyCode.label(for: s.keys.code(d))) }
Ferry/Modes/Layouts/LayoutInspector.swift:209:                            .accessibilityLabel("\(d.name) key, \(KeyCode.spokenName(for: s.keys.code(d)))")
Ferry/Modes/Layouts/LayoutInspector.swift:422:        case .combo(let codes):
Ferry/Modes/Layouts/LayoutInspector.swift:424:                ForEach(Array(codes.prefix(4).enumerated()), id: \.offset) { i, c in
FerryHost/UI/Views.swift:156:                    Text("Open Ferry on your phone and scan this code.").font(Tok.sans(15)).foregroundStyle(Tok.ink2).padding(.top, 8)
FerryHost/UI/Views.swift:212:                        Text("Check that the phone shows the same code.").font(Tok.sans(13.5)).foregroundStyle(Tok.ink2)

hook: PreToolUse
hook: PreToolUse
hook: PreToolUse
hook: PreToolUse
hook: PreToolUse Completed
hook: PreToolUse Completed
hook: PreToolUse Completed
hook: PreToolUse Completed
exec
/bin/zsh -lc "nl -ba Ferry/Modes/Media.swift | sed -n '1,170p'; nl -ba Ferry/Modes/Apps.swift | sed -n '1,130p'" in /Users/hatim/Desktop/ferry
 succeeded in 0ms:
     1	import SwiftUI
     2	import FerryKit
     3	
     4	/// Now Playing, transport, volume, output, brightness (PRD 6.6).
     5	struct MediaView: View {
     6	    @Environment(AppModel.self) private var model
     7	    @Environment(\.palette) private var palette
     8	    @State private var level: Double = 0.5
     9	    @State private var editing = false
    10	    @State private var outputs: [OutputDevice] = []
    11	    @State private var volume: VolumeState?
    12	    @State private var playing: NowPlaying?
    13	
    14	    private var c: MacConnection? { model.connection }
    15	
    16	    var body: some View {
    17	        ScrollView {
    18	            VStack(alignment: .leading, spacing: 0) {
    19	                if let n = playing {
    20	                    Eyebrow(text: "Now playing in \(n.app)")
    21	                    HStack(spacing: 16) {
    22	                        Artwork(data: n.artwork).frame(width: 112, height: 112)
    23	                        VStack(alignment: .leading, spacing: 4) {
    24	                            Text(n.title).font(Tok.serif(28)).foregroundStyle(palette.head).lineLimit(2)
    25	                            Text(n.artist).font(Tok.sans(15)).foregroundStyle(palette.text).lineLimit(1)
    26	                        }
    27	                    }
    28	                    .padding(.top, 12)
    29	                } else {
    30	                    Eyebrow(text: "Media")
    31	                    Text("Play, pause and skip reach Music, Spotify and Safari, and most other players.")
    32	                        .font(Tok.sans(14)).foregroundStyle(palette.text).padding(.top, 8)
    33	                }
    34	                HStack(spacing: 0) {
    35	                    transport("backward.end", "Previous") { c?.perform(.media(.previous)) }
    36	                    Button { c?.perform(.media(.playPause)); refreshSoon() } label: {
    37	                        Icon(name: (playing?.isPlaying ?? false) ? "pause" : "play", size: 30)
    38	                            .foregroundStyle(palette.onAccent).frame(width: 76, height: 76)
    39	                            .background(RoundedRectangle(cornerRadius: Tok.corner).fill(palette.accent))
    40	                    }
    41	                    .buttonStyle(.plain).accessibilityLabel("Play or pause")
    42	                    transport("forward.end", "Next") { c?.perform(.media(.next)); refreshSoon() }
    43	                }
    44	                .padding(.top, 18)
    45	
    46	                Eyebrow(text: "Volume").padding(.top, 26)
    47	                if let v = volume, let _ = v.level {
    48	                    HStack(spacing: 12) {
    49	                        Button { c?.perform(.setMuted(!(v.muted ?? false))) ; refreshSoon() } label: {
    50	                            Icon(name: v.muted == true ? "speaker.slash" : "speaker.wave.2", size: 20).foregroundStyle(palette.head)
    51	                        }.buttonStyle(.plain).accessibilityLabel(v.muted == true ? "Unmute" : "Mute")
    52	                        Slider(value: $level, in: 0...1) { e in
    53	                            editing = e
    54	                            if !e { c?.perform(.setVolume(Float(level))) }
    55	                        }
    56	                        .onChange(of: level) { _, newValue in if editing { throttledVolume(newValue) } }
    57	                        .accessibilityLabel("Volume")
    58	                        Text("\(Int((level * 100).rounded()))").font(Tok.sans(13, medium: true)).foregroundStyle(palette.head).frame(width: 30, alignment: .trailing)
    59	                    }
    60	                    .padding(.top, 6)
    61	                } else {
    62	                    Text("\(volume?.deviceName ?? "This output") has no volume control on the Mac. Use the device's own remote.")
    63	                        .font(Tok.sans(14)).foregroundStyle(palette.text).padding(.top, 8)
    64	                }
    65	                VStack(spacing: 0) {
    66	                    Menu {
    67	                        ForEach(outputs) { o in
    68	                            Button { c?.perform(.setOutputDevice(id: o.id)); refreshSoon() } label: {
    69	                                Label(o.name, systemImage: o.isDefault ? "checkmark" : "")
    70	                            }
    71	                        }
    72	                    } label: {
    73	                        RowLabel(icon: "hifispeaker", title: volume?.deviceName ?? "Output", subtitle: "Output")
    74	                    }
    75	                    if c?.welcome?.capabilities.brightnessAvailable == true {
    76	                        HStack(spacing: 12) {
    77	                            RowLabel(icon: "sun.max", title: "Brightness", subtitle: "Built-in display", chevron: false)
    78	                            stepper("minus", "Dimmer") { c?.perform(.stepBrightness(up: false)) }
    79	                            stepper("plus", "Brighter") { c?.perform(.stepBrightness(up: true)) }
    80	                        }
    81	                    }
    82	                }
    83	                .padding(.top, 10)
    84	            }
    85	            .padding(.horizontal, 10).padding(.top, 10)
    86	        }
    87	        .task(id: c?.state) { await poll() }
    88	        .onAppear { UIApplication.shared.isIdleTimerDisabled = playing?.isPlaying ?? false }
    89	        .onDisappear { UIApplication.shared.isIdleTimerDisabled = false }
    90	    }
    91	
    92	    private func transport(_ icon: String, _ label: String, _ action: @escaping () -> Void) -> some View {
    93	        Button(action: action) {
    94	            Icon(name: icon, size: 28).foregroundStyle(palette.head).frame(maxWidth: .infinity).frame(height: 56).contentShape(Rectangle())
    95	        }
    96	        .buttonStyle(.plain).accessibilityLabel(label)
    97	    }
    98	
    99	    private func stepper(_ icon: String, _ label: String, _ action: @escaping () -> Void) -> some View {
   100	        Button(action: action) {
   101	            Icon(name: icon, size: 16).foregroundStyle(palette.head).frame(width: 44, height: 36)
   102	                .background(RoundedRectangle(cornerRadius: Tok.corner).fill(palette.cap))
   103	                .overlay(RoundedRectangle(cornerRadius: Tok.corner).stroke(palette.capEdge))
   104	        }
   105	        .buttonStyle(.plain).accessibilityLabel(label)
   106	    }
   107	
   108	    @State private var lastVolumeSend = Date.distantPast
   109	    private func throttledVolume(_ v: Double) {
   110	        guard Date().timeIntervalSince(lastVolumeSend) > 0.08 else { return }
   111	        lastVolumeSend = Date()
   112	        c?.perform(.setVolume(Float(v)))
   113	    }
   114	
   115	    private func refreshSoon() {
   116	        Task {
   117	            try? await Task.sleep(for: .milliseconds(400))
   118	            await refresh()
   119	        }
   120	    }
   121	
   122	    private func poll() async {
   123	        while !Task.isCancelled {
   124	            await refresh()
   125	            try? await Task.sleep(for: .seconds(3))
   126	        }
   127	    }
   128	
   129	    private func refresh() async {
   130	        guard let c, c.state == .connected || c.state == .locked else { return }
   131	        if case .outputDevices(let list)? = try? await c.run(.listOutputDevices) { outputs = list }
   132	        if case .volume(let v)? = try? await c.run(.getVolume) {
   133	            volume = v
   134	            if !editing, let l = v.level { level = Double(l) }
   135	        }
   136	        if case .nowPlaying(let n)? = try? await c.run(.nowPlaying) { playing = n }
   137	        UIApplication.shared.isIdleTimerDisabled = playing?.isPlaying ?? false
   138	    }
   139	}
   140	
   141	struct Artwork: View {
   142	    var data: Data?
   143	    var body: some View {
   144	        ZStack {
   145	            if let data, let img = UIImage(data: data) {
   146	                Image(uiImage: img).resizable().scaledToFill()
   147	            } else {
   148	                RadialGradient(colors: [Tok.sage, Tok.ink, Tok.ink2], center: UnitPoint(x: 0.3, y: 0.25), startRadius: 0, endRadius: 120)
   149	                FerryMark().stroke(Tok.paper.opacity(0.85), style: StrokeStyle(lineWidth: 2.4, lineCap: .round)).padding(20)
   150	            }
   151	        }
   152	        .clipShape(RoundedRectangle(cornerRadius: Tok.corner))
   153	        .accessibilityHidden(true)
   154	    }
   155	}
   156	
   157	struct RowLabel: View {
   158	    var icon: String
   159	    var title: String
   160	    var subtitle: String?
   161	    var chevron = true
   162	    @Environment(\.palette) private var palette
   163	
   164	    var body: some View {
   165	        HStack(spacing: 12) {
   166	            Icon(name: icon, size: 18).foregroundStyle(palette.head).frame(width: 36, height: 36)
   167	                .background(RoundedRectangle(cornerRadius: Tok.corner).fill(palette.isNight ? Tok.ink : Tok.tint1))
   168	            VStack(alignment: .leading, spacing: 2) {
   169	                Text(title).font(Tok.sans(15, medium: true)).foregroundStyle(palette.head).lineLimit(1)
   170	                if let subtitle { Text(subtitle).font(Tok.sans(12.5)).foregroundStyle(palette.quiet) }
     1	import SwiftUI
     2	import FerryKit
     3	
     4	/// Running apps, launch anything, pinned apps (PRD 6.7).
     5	struct AppsView: View {
     6	    @Environment(AppModel.self) private var model
     7	    @Environment(\.palette) private var palette
     8	    @State private var running: [RunningApp] = []
     9	    @State private var installed: [InstalledApp] = []
    10	    @State private var query = ""
    11	    @State private var pinned: [String] = UserDefaults.standard.stringArray(forKey: "pinnedApps") ?? []
    12	    @State private var confirmForceQuit: RunningApp?
    13	    @State private var link = ""
    14	
    15	    private var c: MacConnection? { model.connection }
    16	
    17	    var body: some View {
    18	        List {
    19	            Section {
    20	                HStack(spacing: 10) {
    21	                    Icon(name: "magnifyingglass", size: 16).foregroundStyle(palette.quiet)
    22	                    TextField("Open an app", text: $query).font(Tok.sans(16)).foregroundStyle(palette.head)
    23	                        .textInputAutocapitalization(.never).autocorrectionDisabled()
    24	                }
    25	                .listRowBackground(Color.clear)
    26	                if !query.isEmpty {
    27	                    ForEach(installed.filter { $0.name.localizedCaseInsensitiveContains(query) }.prefix(12)) { app in
    28	                        Button { c?.perform(.launchApp(bundleID: app.bundleID)); query = ""; refreshSoon() } label: {
    29	                            AppRow(bundleID: app.bundleID, name: app.name, detail: "Open")
    30	                        }
    31	                        .buttonStyle(.plain).listRowBackground(Color.clear)
    32	                    }
    33	                }
    34	            }
    35	            if query.isEmpty {
    36	                Section {
    37	                    ForEach(running) { app in
    38	                        Button { c?.perform(.activateApp(bundleID: app.bundleID)); refreshSoon() } label: {
    39	                            AppRow(bundleID: app.bundleID, name: app.name,
    40	                                   detail: app.isHidden ? "Hidden" : app.windowCount == 0 ? "No windows" : app.windowCount == 1 ? "1 window" : "\(app.windowCount) windows",
    41	                                   pill: app.isFrontmost ? "In front" : nil)
    42	                        }
    43	                        .buttonStyle(.plain)
    44	                        .listRowBackground(Color.clear)
    45	                        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
    46	                            Button("Quit") { c?.perform(.quitApp(bundleID: app.bundleID)); refreshSoon() }.tint(Tok.ink)
    47	                            Button("Hide") { c?.perform(.hideApp(bundleID: app.bundleID)); refreshSoon() }.tint(Tok.sage)
    48	                        }
    49	                        .contextMenu {
    50	                            Button(pinned.contains(app.bundleID) ? "Unpin" : "Pin") { togglePin(app.bundleID) }
    51	                            Button("Force quit", role: .destructive) { confirmForceQuit = app }
    52	                        }
    53	                    }
    54	                } header: { Eyebrow(text: "Open now") }
    55	                if !pinned.isEmpty {
    56	                    Section {
    57	                        LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 4), spacing: 14) {
    58	                            ForEach(pinned, id: \.self) { id in
    59	                                Button { c?.perform(.launchApp(bundleID: id)); refreshSoon() } label: {
    60	                                    VStack(spacing: 6) {
    61	                                        AppIcon(bundleID: id).frame(width: 52, height: 52)
    62	                                        Text(name(for: id)).font(Tok.sans(12)).foregroundStyle(palette.text).lineLimit(1)
    63	                                    }
    64	                                }
    65	                                .buttonStyle(.plain)
    66	                                .contextMenu { Button("Unpin") { togglePin(id) } }
    67	                            }
    68	                        }
    69	                        .listRowBackground(Color.clear)
    70	                    } header: { Eyebrow(text: "Pinned") }
    71	                }
    72	                Section {
    73	                    HStack(spacing: 10) {
    74	                        TextField("Paste a link", text: $link).font(Tok.sans(15)).textInputAutocapitalization(.never).autocorrectionDisabled()
    75	                            .keyboardType(.URL)
    76	                        Button("Open on Mac") { c?.perform(.openURL(link)); link = "" }
    77	                            .font(Tok.sans(14, medium: true)).foregroundStyle(palette.head).disabled(link.isEmpty)
    78	                    }
    79	                    .listRowBackground(Color.clear)
    80	                    HStack(spacing: 8) {
    81	                        gestureButton("Mission Control", .missionControl)
    82	                        gestureButton("App Exposé", .appExpose)
    83	                        gestureButton("Desktop", .showDesktop)
    84	                    }
    85	                    .listRowBackground(Color.clear)
    86	                } header: { Eyebrow(text: "Windows and links") }
    87	            }
    88	        }
    89	        .listStyle(.plain)
    90	        .scrollContentBackground(.hidden)
    91	        .task(id: c?.state) { await poll() }
    92	        .confirmationDialog("Force quit \(confirmForceQuit?.name ?? "")?", isPresented: Binding(get: { confirmForceQuit != nil }, set: { if !$0 { confirmForceQuit = nil } }), titleVisibility: .visible) {
    93	            Button("Force quit", role: .destructive) {
    94	                if let a = confirmForceQuit { c?.perform(.forceQuitApp(bundleID: a.bundleID)); refreshSoon() }
    95	            }
    96	        } message: { Text("Unsaved changes in it will be lost.") }
    97	    }
    98	
    99	    private func gestureButton(_ title: String, _ g: GestureShortcut) -> some View {
   100	        Button { c?.send(.gesture(g)) } label: {
   101	            Text(title).font(Tok.sans(12.5, medium: true)).foregroundStyle(palette.head).frame(maxWidth: .infinity).frame(height: 40).glass()
   102	        }
   103	        .buttonStyle(.plain)
   104	    }
   105	
   106	    private func name(for id: String) -> String {
   107	        running.first { $0.bundleID == id }?.name ?? installed.first { $0.bundleID == id }?.name ?? id.components(separatedBy: ".").last ?? id
   108	    }
   109	
   110	    private func togglePin(_ id: String) {
   111	        if let i = pinned.firstIndex(of: id) { pinned.remove(at: i) } else { pinned.append(id) }
   112	        UserDefaults.standard.set(pinned, forKey: "pinnedApps")
   113	    }
   114	
   115	    private func refreshSoon() {
   116	        Task { try? await Task.sleep(for: .milliseconds(500)); await refresh() }
   117	    }
   118	
   119	    private func poll() async {
   120	        if installed.isEmpty, let c, case .installedApps(let list)? = try? await c.run(.listInstalledApps) { installed = list }
   121	        while !Task.isCancelled {
   122	            await refresh()
   123	            try? await Task.sleep(for: .seconds(3))
   124	        }
   125	    }
   126	
   127	    private func refresh() async {
   128	        guard let c, case .runningApps(let list)? = try? await c.run(.listRunningApps) else { return }
   129	        running = list
   130	    }

exec
/bin/zsh -lc "rg -n 'Start.*Shortcut|runShortcut|pinned|FerryShortcuts|MuteMacIntent' Ferry -g '*.swift'" in /Users/hatim/Desktop/ferry
exec
/bin/zsh -lc "rg -n 'Build|expiry|provision|embedded.mobileprovision|48' Ferry -g '*.swift'" in /Users/hatim/Desktop/ferry
 succeeded in 0ms:
Ferry/Intents/FerryIntents.swift:40:    var isLongRunning: Bool { if case .runShortcut = self { return true } else { return false } }
Ferry/Intents/FerryIntents.swift:139:struct MuteMacIntent: AppIntent {
Ferry/Intents/FerryIntents.swift:179:        let out = try await OneShot.run(.runShortcut(id: match.id, input: nil))
Ferry/Intents/FerryIntents.swift:203:struct FerryShortcuts: AppShortcutsProvider {
Ferry/Modes/Apps.swift:4:/// Running apps, launch anything, pinned apps (PRD 6.7).
Ferry/Modes/Apps.swift:11:    @State private var pinned: [String] = UserDefaults.standard.stringArray(forKey: "pinnedApps") ?? []
Ferry/Modes/Apps.swift:50:                            Button(pinned.contains(app.bundleID) ? "Unpin" : "Pin") { togglePin(app.bundleID) }
Ferry/Modes/Apps.swift:55:                if !pinned.isEmpty {
Ferry/Modes/Apps.swift:58:                            ForEach(pinned, id: \.self) { id in
Ferry/Modes/Apps.swift:111:        if let i = pinned.firstIndex(of: id) { pinned.remove(at: i) } else { pinned.append(id) }
Ferry/Modes/Apps.swift:112:        UserDefaults.standard.set(pinned, forKey: "pinnedApps")
Ferry/Modes/More.swift:13:    @State private var pinned: [String] = UserDefaults.standard.stringArray(forKey: "pinnedShortcuts") ?? []
Ferry/Modes/More.swift:53:                            ForEach(shortcuts.filter { pinned.contains($0.id) }) { s in shortcutRow(s) }
Ferry/Modes/More.swift:122:            .navigationDestination(isPresented: $showAllShortcuts) { AllShortcuts(shortcuts: shortcuts, pinned: $pinned, run: run) }
Ferry/Modes/More.swift:190:                if case .shortcutOutput(let out) = try await c?.run(.runShortcut(id: s.id, input: nil), timeout: 70) { output = out }
Ferry/Modes/More.swift:230:    @Binding var pinned: [String]
Ferry/Modes/More.swift:242:                        if let i = pinned.firstIndex(of: s.id) { pinned.remove(at: i) } else { pinned.append(s.id) }
Ferry/Modes/More.swift:243:                        UserDefaults.standard.set(pinned, forKey: "pinnedShortcuts")
Ferry/Modes/More.swift:244:                    } label: { Icon(name: pinned.contains(s.id) ? "pin.fill" : "pin", size: 16).foregroundStyle(palette.head) }
Ferry/Modes/More.swift:245:                        .buttonStyle(.plain).accessibilityLabel(pinned.contains(s.id) ? "Unpin" : "Pin")

 succeeded in 0ms:
Ferry/Design/Components.swift:7:        (CGPoint(x: 15, y: 24), CGPoint(x: 33, y: 24)), (CGPoint(x: 48, y: 15), CGPoint(x: 48, y: 33)),
Ferry/Design/Components.swift:8:        (CGPoint(x: 24, y: 39), CGPoint(x: 24, y: 57)), (CGPoint(x: 39, y: 48), CGPoint(x: 57, y: 48)),
Ferry/Design/Components.swift:11:        (CGPoint(x: 120, y: 39), CGPoint(x: 120, y: 57)), (CGPoint(x: 135, y: 48), CGPoint(x: 153, y: 48)),
Ferry/Design/Components.swift:42:                    let delays: [Double] = [0, 0.12, 0.12, 0.24, 0.3, 0.36, 0.48, 0.48, 0.6]
Ferry/Modes/Screen.swift:85:    @ViewBuilder private func picture(landscape: Bool) -> some View {
Ferry/Modes/MainShell.swift:42:    @ViewBuilder private var content: some View {
Ferry/Connection/FileSender.swift:102:            while offset - (confirmed[id] ?? 0) > 4 * 1_048_576 {
Ferry/Modes/More.swift:292:                    LabeledContent("This build expires", value: BuildExpiry.text)
Ferry/Modes/More.swift:315:enum BuildExpiry {
Ferry/Modes/More.swift:317:        guard let url = Bundle.main.url(forResource: "embedded", withExtension: "mobileprovision"),
Ferry/Modes/More.swift:333:        return d.timeIntervalSinceNow < 48 * 3600
Ferry/Modes/Layouts/LayoutTheme.swift:132:    @ViewBuilder private var button: some View {
Ferry/Modes/Layouts/LayoutStage.swift:21:    static func show(_ kind: Kind, orientation: LayoutOrientation, @ViewBuilder content: () -> some View) {
Ferry/Modes/Layouts/LayoutStage.swift:94:    @ViewBuilder var content: Content
Ferry/Modes/Layouts/LayoutPickers.swift:70:    @ViewBuilder private func keyTab(_ k: KeyPress) -> some View {
Ferry/Modes/Layouts/LayoutPickers.swift:83:    @ViewBuilder private func comboTab(_ codes: [UInt16]) -> some View {
Ferry/Modes/Layouts/LayoutPickers.swift:105:    @ViewBuilder private func sequenceTab(_ steps: [SequenceStep]) -> some View {
Ferry/Modes/Layouts/LayoutPickers.swift:146:    @ViewBuilder private func ferryTab(_ current: FerryAction) -> some View {
Ferry/Modes/Layouts/LayoutInspector.swift:145:    @ViewBuilder private var kindFields: some View {
Ferry/Modes/Layouts/LayoutInspector.swift:199:    @ViewBuilder private func stickFields(_ s: StickConfig, tilt: Bool) -> some View {
Ferry/Modes/Layouts/LayoutInspector.swift:340:    @ViewBuilder var value: Value
Ferry/Modes/Layouts/LayoutInspector.swift:343:    init(_ title: String, note: String? = nil, @ViewBuilder value: () -> Value) {
Ferry/Modes/Layouts/LayoutInspector.swift:406:            .frame(minWidth: large ? 56 : 30, minHeight: large ? 48 : 28)

exec
/bin/zsh -lc "rg -n 'getVolume|nowPlaying|listRunningApps|Timer.*volume|volume.*Timer|AudioObjectAddPropertyListener|Mission|Exposé|show desktop|space' Ferry FerryHost -g '*.swift'" in /Users/hatim/Desktop/ferry
 succeeded in 0ms:
Ferry/Intents/FerryIntents.swift:142:        guard case .volume(let v) = try await OneShot.run(.getVolume), let muted = v.muted else {
Ferry/Connection/MacConnection.swift:31:    private(set) var nowPlaying: NowPlaying?
Ferry/Connection/MacConnection.swift:231:        case .nowPlaying(let n): nowPlaying = n
Ferry/Modes/Keyboard.swift:113:        // An explicit backspace always goes through as the Delete key, even with nothing typed here.
Ferry/Modes/Keyboard.swift:144:        ("Spotlight", "⌘ space", KeyCode.space, .command), ("New tab", "⌘T", KeyCode.t, .command),
Ferry/Modes/Apps.swift:81:                        gestureButton("Mission Control", .missionControl)
Ferry/Modes/Apps.swift:82:                        gestureButton("App Exposé", .appExpose)
Ferry/Modes/Apps.swift:128:        guard let c, case .runningApps(let list)? = try? await c.run(.listRunningApps) else { return }
Ferry/Modes/Media.swift:132:        if case .volume(let v)? = try? await c.run(.getVolume) {
Ferry/Modes/Media.swift:136:        if case .nowPlaying(let n)? = try? await c.run(.nowPlaying) { playing = n }
Ferry/Modes/Layouts/PlayEngine.swift:89:                guard let c = AppModel.shared.connection, case .volume(let v)? = try? await c.run(.getVolume) else { return }
Ferry/Modes/Layouts/LayoutPickers.swift:26:            let codes = action.keyCodes.isEmpty ? [KeyCode.space] : action.keyCodes
Ferry/Modes/Layouts/LayoutPickers.swift:120:                    Text("\(step.delayMs) ms").font(Tok.sans(12.5, medium: true, fixed: true)).monospacedDigit().foregroundStyle(palette.head).frame(width: 58, alignment: .trailing)
Ferry/Modes/Layouts/LayoutPickers.swift:198:        if case .runningApps(let list)? = try? await c.run(.listRunningApps) {
Ferry/Modes/Layouts/LayoutPickers.swift:335:            guard let c = AppModel.shared.connection, case .runningApps(let list)? = try? await c.run(.listRunningApps) else { return }
Ferry/Modes/Layouts/LayoutPickers.swift:343:        let t = typed.trimmingCharacters(in: .whitespaces)
Ferry/Modes/Layouts/LayoutPickers.swift:349:        linked.append(typed.trimmingCharacters(in: .whitespaces))
Ferry/Modes/Layouts/LayoutPickers.swift:361:                    Text(id).font(.system(size: 11.5, design: .monospaced)).foregroundStyle(palette.quiet).lineLimit(1)
Ferry/Modes/Layouts/LayoutInspector.swift:104:            ActionEditor(action: model.field(\.buttonConfig?.action, key: "action", default: .key(KeyPress(KeyCode.space))))
Ferry/Modes/Layouts/LayoutInspector.swift:459:            Text("\(value)").font(Tok.sans(14, medium: true, fixed: true)).monospacedDigit().foregroundStyle(palette.head).frame(minWidth: 22)
Ferry/Modes/Layouts/LayoutInspector.swift:492:            Text(text).font(Tok.sans(13, medium: true, fixed: true)).monospacedDigit().foregroundStyle(palette.head).frame(minWidth: 42, alignment: .trailing)
Ferry/Modes/Layouts/LayoutPlayView.swift:140:                Text(Self.format(elapsed)).font(Tok.sans(12.5, medium: true, fixed: true)).monospacedDigit()
Ferry/Modes/More.swift:60:                            Text(output).font(.system(size: 13, design: .monospaced)).foregroundStyle(palette.text)
Ferry/Modes/Pad.swift:58:                        Text("Tap to click. Two fingers scroll.\nThree fingers switch spaces.")
Ferry/Modes/Pad.swift:373:        let g: GestureShortcut = abs(dy) > abs(dx) ? (dy < 0 ? .missionControl : .appExpose) : (dx < 0 ? .spaceRight : .spaceLeft)
FerryHost/Session/ControlSession.swift:126:        } else if let front = NSWorkspace.shared.frontmostApplication {
FerryHost/System/Monitors.swift:71:        let wc = NSWorkspace.shared.notificationCenter
FerryHost/System/Monitors.swift:72:        tokens.append(wc.addObserver(forName: NSWorkspace.willSleepNotification, object: nil, queue: nil) { [weak self] _ in
FerryHost/System/Monitors.swift:75:        tokens.append(wc.addObserver(forName: NSWorkspace.sessionDidResignActiveNotification, object: nil, queue: nil) { [weak self] _ in
FerryHost/System/Monitors.swift:78:        tokens.append(wc.addObserver(forName: NSWorkspace.sessionDidBecomeActiveNotification, object: nil, queue: nil) { [weak self] _ in
FerryHost/Session/CommandRouter.swift:25:        case .getVolume:
FerryHost/Session/CommandRouter.swift:46:        case .nowPlaying:
FerryHost/Session/CommandRouter.swift:47:            DispatchQueue.main.async { done(.success(.nowPlaying(NowPlayingReader.read()))) }
FerryHost/Session/CommandRouter.swift:50:        case .listRunningApps:
FerryHost/Session/CommandRouter.swift:74:            DispatchQueue.main.async { NSWorkspace.shared.open(url); done(.success(.done)) }
FerryHost/Apps/Apps.swift:7:        let front = NSWorkspace.shared.frontmostApplication?.bundleIdentifier
FerryHost/Apps/Apps.swift:9:        return NSWorkspace.shared.runningApplications
FerryHost/Apps/Apps.swift:68:        guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: id) else { done(false); return }
FerryHost/Apps/Apps.swift:69:        let config = NSWorkspace.OpenConfiguration()
FerryHost/Apps/Apps.swift:71:        NSWorkspace.shared.openApplication(at: url, configuration: config) { app, error in done(app != nil && error == nil) }
FerryHost/Apps/Apps.swift:75:        guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: id) else { return nil }
FerryHost/Apps/Apps.swift:76:        let image = NSWorkspace.shared.icon(forFile: url.path)
FerryHost/Apps/Apps.swift:125:                                      space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
FerryHost/Focus/FocusWatcher.swift:29:        token = NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main) { note in
FerryHost/Focus/FocusWatcher.swift:30:            let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
FerryHost/Focus/FocusWatcher.swift:33:        frontAppChanged(NSWorkspace.shared.frontmostApplication)
FerryHost/Input/KeyboardLayoutMap.swift:46:        let skip: Set<UInt16> = [36, 48, 49, 51, 53, 71, 76] // return, tab, space handled elsewhere; delete, esc, clear, enter
FerryHost/Input/KeyboardLayoutMap.swift:64:        // Space is always the space key.
FerryHost/Input/Injector.swift:236:            NSWorkspace.shared.open(URL(fileURLWithPath: "/System/Applications/Mission Control.app"))
FerryHost/Input/Injector.swift:239:        case .spaceLeft:
FerryHost/Input/Injector.swift:241:        case .spaceRight:
FerryHost/UI/Views.swift:371:                        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!)
FerryHost/UI/Views.swift:375:                        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture")!)

hook: PreToolUse
hook: PreToolUse
hook: PreToolUse
hook: PreToolUse
hook: PreToolUse Completed
hook: PreToolUse Completed
hook: PreToolUse Completed
hook: PreToolUse Completed
exec
/bin/zsh -lc "nl -ba FerryHost/Input/KeyboardLayoutMap.swift | sed -n '70,125p'; nl -ba FerryHost/Input/Injector.swift | sed -n '190,235p'" in /Users/hatim/Desktop/ferry
 succeeded in 0ms:
    70	        return Unmanaged<CFString>.fromOpaque(p).takeUnretainedValue() as String
    71	    }
    72	}
    73	
    74	/// The paste path for apps that ignore Unicode events (PRD KEY-2): save every item, write the text, press ⌘V,
    75	/// and restore the saved items only if nobody else wrote to the pasteboard in the meantime.
    76	enum Paster {
    77	    static let handoffDelay: TimeInterval = 0.3
    78	
    79	    static func paste(_ text: String, pressPaste: @escaping @Sendable () -> Void) {
    80	        DispatchQueue.main.async {
    81	            let pb = NSPasteboard.general
    82	            let saved: [NSPasteboardItem] = (pb.pasteboardItems ?? []).map { item in
    83	                let copy = NSPasteboardItem()
    84	                for type in item.types {
    85	                    if let d = item.data(forType: type) { copy.setData(d, forType: type) }
    86	                }
    87	                return copy
    88	            }
    89	            pb.clearContents()
    90	            pb.setString(text, forType: .string)
    91	            let ours = pb.changeCount
    92	            pressPaste()
    93	            DispatchQueue.main.asyncAfter(deadline: .now() + handoffDelay) {
    94	                guard pb.changeCount == ours else { return }
    95	                pb.clearContents()
    96	                if !saved.isEmpty { pb.writeObjects(saved) }
    97	            }
    98	        }
    99	    }
   100	}
   190	        for b in buttonsDown { button(b, down: false, modifiers: []) }
   191	        buttonsDown = []
   192	    }
   193	
   194	    // MARK: Text (PRD KEY-2)
   195	
   196	    enum TextPath: String, Sendable { case keys, unicode, paste }
   197	
   198	    /// Types text one grapheme cluster at a time, each through one path.
   199	    func type(_ text: String, deleting: Int, pasteApp: Bool) {
   200	        lastText.withLock { $0 = ProcessInfo.processInfo.systemUptime }
   201	        defer { lastText.withLock { $0 = ProcessInfo.processInfo.systemUptime } }
   202	        for _ in 0..<deleting { tap(KeyCode.delete, flags: []) }
   203	        guard !text.isEmpty else { return }
   204	        if pasteApp, text.contains(where: { layout.lookup($0) == nil && !$0.isNewline }) {
   205	            Paster.paste(text) { [weak self] in self?.tap(KeyCode.v, flags: .maskCommand) }
   206	            return
   207	        }
   208	        for ch in text.precomposedStringWithCanonicalMapping {
   209	            if ch == "\n" || ch == "\r\n" || ch == "\r" { tap(KeyCode.returnKey, flags: []); continue }
   210	            if ch == "\t" { tap(KeyCode.tab, flags: []); continue }
   211	            if let (code, flags) = layout.lookup(ch) {
   212	                tap(code, flags: flags)
   213	            } else {
   214	                typeUnicode(String(ch))
   215	            }
   216	        }
   217	    }
   218	
   219	    private func typeUnicode(_ s: String) {
   220	        let units = Array(s.utf16)
   221	        for chunk in stride(from: 0, to: units.count, by: 20).map({ Array(units[$0..<min($0 + 20, units.count)]) }) {
   222	            for down in [true, false] {
   223	                guard let e = CGEvent(keyboardEventSource: source, virtualKey: 0, keyDown: down) else { continue }
   224	                e.flags = []
   225	                e.keyboardSetUnicodeString(stringLength: chunk.count, unicodeString: chunk)
   226	                post(e)
   227	            }
   228	        }
   229	    }
   230	
   231	    // MARK: Gestures, media, system keys
   232	
   233	    func gesture(_ g: GestureShortcut) {
   234	        switch g {
   235	        case .missionControl:

exec
/bin/zsh -lc "rg -n 'func teardown|pending|closed\\(' Ferry/Connection/MacConnection.swift; nl -ba Ferry/Connection/MacConnection.swift | sed -n '130,280p'" in /Users/hatim/Desktop/ferry
 succeeded in 0ms:
46:    private var pending: [UInt32: CheckedContinuation<ReplyValue, Error>] = [:]
118:                    conn.closed(error)
139:    private func teardown(sendGoodbye: Bool) {
151:        for (_, c) in pending { c.resume(throwing: CommandFailure(.failed, "The connection closed.")) }
152:        pending = [:]
155:    private func closed(_ error: Error?) {
197:            guard let r = try? WireJSON.decode(Reply.self, from: frame.payload), let c = pending.removeValue(forKey: r.id) else { return }
328:            pending[id] = cont
331:                    guard let c = self, c.generation == gen, let p = c.pending.removeValue(forKey: id) else { return }
   130	            }
   131	        }
   132	    }
   133	
   134	    private func sendHello() {
   135	        let hello = Hello(role: .control, appVersion: DeviceInfo.appVersion, deviceName: DeviceInfo.name, deviceModel: DeviceInfo.model)
   136	        channel?.send(.hello, json: hello)
   137	    }
   138	
   139	    private func teardown(sendGoodbye: Bool) {
   140	        timers.forEach { $0.invalidate() }
   141	        timers = []
   142	        if sendGoodbye, let ch = channel {
   143	            ch.send(Frame(.input, InputMessage(seq: nextSeq(), touchTime: monotonicNanos(), event: .heartbeat(heldKeys: [], heldButtons: [])).encoded()))
   144	            ch.send(Frame(.goodbye, (try? WireJSON.encode(Goodbye(.userStopped))) ?? Data()), thenClose: true)
   145	        } else {
   146	            channel?.close()
   147	        }
   148	        channel = nil
   149	        heldKeys = []
   150	        heldButtons = []
   151	        for (_, c) in pending { c.resume(throwing: CommandFailure(.failed, "The connection closed.")) }
   152	        pending = [:]
   153	    }
   154	
   155	    private func closed(_ error: Error?) {
   156	        let wasConnected = state == .connected
   157	        teardown(sendGoodbye: false)
   158	        if case .stopped = state { return }
   159	        if state != .asleep, state != .locked {
   160	            state = .lost(wasConnected ? "Lost the Mac. Trying again." : "Cannot reach the Mac. Trying again.")
   161	        }
   162	        scheduleReconnect()
   163	    }
   164	
   165	    private func scheduleReconnect() {
   166	        guard wantConnected, UIApplication.shared.applicationState != .background else { return }
   167	        let delays: [Double] = [0.2, 0.5, 1, 2, 3]
   168	        let d = delays[min(attempt, delays.count - 1)]
   169	        attempt += 1
   170	        let gen = generation
   171	        DispatchQueue.main.asyncAfter(deadline: .now() + d) { [weak self] in
   172	            MainActor.assumeIsolated {
   173	                guard let c = self, AppModel.shared.connection === c, c.generation == gen, c.channel == nil, c.wantConnected else { return }
   174	                if case .stopped = c.state { return }
   175	                c.open()
   176	            }
   177	        }
   178	    }
   179	
   180	    // MARK: Frames
   181	
   182	    private func handle(_ frame: Frame) {
   183	        switch frame.type {
   184	        case .welcome:
   185	            guard let w = try? WireJSON.decode(Welcome.self, from: frame.payload) else { return }
   186	            welcome = w
   187	            permissions = w.permissions
   188	            paused = w.paused
   189	            state = w.locked ? .locked : .connected
   190	            attempt = 0
   191	            startTimers()
   192	            AppModel.shared.macConnected(self, welcome: w)
   193	        case .event:
   194	            guard let e = try? WireJSON.decode(HostEvent.self, from: frame.payload) else { return }
   195	            apply(e)
   196	        case .reply:
   197	            guard let r = try? WireJSON.decode(Reply.self, from: frame.payload), let c = pending.removeValue(forKey: r.id) else { return }
   198	            switch r.result {
   199	            case .success(let v): c.resume(returning: v)
   200	            case .failure(let f): c.resume(throwing: f)
   201	            }
   202	        case .pong:
   203	            guard let pong = try? Pong(decoding: frame.payload) else { return }
   204	            clock.add(pong, phoneReceived: monotonicNanos())
   205	            rttMs = clock.latestRTT.map { Double($0) / 1e6 }
   206	            quality = LinkQuality.from(rttP95: clock.rtt(percentile: 0.95))
   207	        case .goodbye:
   208	            let g = try? WireJSON.decode(Goodbye.self, from: frame.payload)
   209	            switch g?.reason {
   210	            case .userStopped?: state = .stopped("Stopped at the Mac.")
   211	            case .revoked?: state = .stopped("This phone was removed on the Mac. Pair again to use it.")
   212	            case .blocked?, .notPaired?: state = .stopped("The Mac does not accept this phone. Pair again at the Mac.")
   213	            case .versionMismatch?: state = .stopped(g?.message ?? "Update Ferry or Ferry Host.")
   214	            case .takenOver?: state = .stopped(g?.message ?? "Another phone took over.")
   215	            case .locked?: state = .connecting
   216	            default: break
   217	            }
   218	        default:
   219	            break
   220	        }
   221	    }
   222	
   223	    private func apply(_ e: HostEvent) {
   224	        switch e {
   225	        case let .frontApp(id, name): frontApp = (id, name)
   226	        case .focus(let f): focus = f
   227	        case .typingEpoch(let n):
   228	            typingEpoch = n
   229	            epochResets += 1
   230	        case .volume(let v): volume = v
   231	        case .nowPlaying(let n): nowPlaying = n
   232	        case .locked(let l): state = l ? .locked : .connected
   233	        case .paused(let p): paused = p
   234	        case .goingToSleep: state = .asleep
   235	        case .permissions(let p): permissions = p
   236	        case .displays, .capabilities, .pairing: break
   237	        case .localInput:
   238	            lastLocalInput = Date()
   239	            epochResets += 1
   240	            heldKeys = []
   241	            heldButtons = []
   242	        case .controlledBy(let name): controlledBy = name
   243	        case .screenError(let message):
   244	            screenError = message
   245	            AppModel.shared.notice = message
   246	        case .inputTimings(let list):
   247	            guard let offset = clock.offset else { return }
   248	            for t in list {
   249	                let ms = Double(Int64(bitPattern: t.injected) - offset - Int64(bitPattern: t.touchTime)) / 1e6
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

exec
/bin/zsh -lc "rg -n 'settings|InputSettings|paste.*app|follow.*app|File.*max|download' FerryHost/UI FerryHost/App Ferry/App Ferry/Modes/More.swift -g '*.swift'" in /Users/hatim/Desktop/ferry
 succeeded in 0ms:
Ferry/Modes/More.swift:255:/// Phone settings (PRD 6.14).
Ferry/Modes/More.swift:266:                    LabeledSlider(title: "Pointer speed", value: $model.settings.pointerSpeed, range: 0.4...2.5)
Ferry/Modes/More.swift:267:                    LabeledSlider(title: "Scroll speed", value: $model.settings.scrollSpeed, range: 0.4...2.5)
Ferry/Modes/More.swift:268:                    Toggle("Tap to click", isOn: $model.settings.tapToClick)
Ferry/Modes/More.swift:269:                    Toggle("Drag lock", isOn: $model.settings.dragLock)
Ferry/Modes/More.swift:270:                    Toggle("Relative pointer for games", isOn: $model.settings.relativePointer)
Ferry/Modes/More.swift:271:                    Toggle("Click buttons at the bottom", isOn: $model.settings.clickButtons)
Ferry/Modes/More.swift:272:                    Toggle("Three-finger shortcuts", isOn: $model.settings.gestureShortcuts)
Ferry/Modes/More.swift:273:                    Toggle("Haptics", isOn: $model.settings.haptics)
Ferry/Modes/More.swift:276:                    Picker("Open the keyboard on Mac text fields", selection: $model.settings.followFocus) {
Ferry/Modes/More.swift:277:                        Text("Automatically").tag(InputSettings.FollowFocus.automatic)
Ferry/Modes/More.swift:278:                        Text("Ask").tag(InputSettings.FollowFocus.ask)
Ferry/Modes/More.swift:279:                        Text("Never").tag(InputSettings.FollowFocus.off)
Ferry/Modes/More.swift:281:                    Toggle("Autocorrect and capitals", isOn: $model.settings.autocorrect)
Ferry/Modes/More.swift:284:                    Picker("Appearance", selection: $model.settings.appearance) {
Ferry/App/FerryApp.swift:24:        let palette = model.settings.appearance.palette(for: scheme)
FerryHost/UI/Windows.swift:9:    private var settings: NSWindow?
FerryHost/UI/Windows.swift:47:        if settings == nil { settings = window("Ferry Host Settings", SettingsView(), size: NSSize(width: 680, height: 560)) }
FerryHost/UI/Windows.swift:48:        present(settings!)
Ferry/App/AppModel.swift:30:struct InputSettings: Codable, Equatable {
Ferry/App/AppModel.swift:46:    static func load() -> InputSettings {
Ferry/App/AppModel.swift:47:        guard let d = UserDefaults.standard.data(forKey: "inputSettings"), let s = try? JSONDecoder().decode(InputSettings.self, from: d) else { return InputSettings() }
Ferry/App/AppModel.swift:74:    var settings = InputSettings.load() { didSet { settings.save() } }

exec
/bin/zsh -lc "rg -n 'class KeepAwake|final class KeepAwake|struct KeepAwake' FerryHost -g '*.swift'; nl -ba FerryHost/System/SystemInfo.swift | sed -n '1,260p' 2>/dev/null || true; rg -n 'keepAwake\\.set|phone:' FerryHost -g '*.swift'" in /Users/hatim/Desktop/ferry
 succeeded in 0ms:
FerryHost/System/SystemInfo.swift:70:final class KeepAwake: @unchecked Sendable {
     1	import AppKit
     2	import IOKit.ps
     3	import IOKit.pwr_mgt
     4	import FerryKit
     5	
     6	/// Facts about this Mac for the welcome message and system status.
     7	enum SystemInfo {
     8	    static var model: String {
     9	        var size = 0
    10	        sysctlbyname("hw.model", nil, &size, nil, 0)
    11	        var buf = [CChar](repeating: 0, count: max(size, 1))
    12	        sysctlbyname("hw.model", &buf, &size, nil, 0)
    13	        let id = String(decoding: buf.prefix(while: { $0 != 0 }).map { UInt8(bitPattern: $0) }, as: UTF8.self)
    14	        if id.hasPrefix("Mac") && hasBattery { return "MacBook" }
    15	        return id.isEmpty ? "Mac" : id
    16	    }
    17	
    18	    static var osVersion: String {
    19	        let v = ProcessInfo.processInfo.operatingSystemVersion
    20	        return "macOS \(v.majorVersion).\(v.minorVersion)" + (v.patchVersion > 0 ? ".\(v.patchVersion)" : "")
    21	    }
    22	
    23	    static var hasBattery: Bool { battery() != nil }
    24	
    25	    /// Battery percent and charging state, nil on Macs without a battery.
    26	    static func battery() -> (percent: Int, charging: Bool, onPower: Bool)? {
    27	        guard let info = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
    28	              let list = IOPSCopyPowerSourcesList(info)?.takeRetainedValue() as? [CFTypeRef] else { return nil }
    29	        for ps in list {
    30	            guard let d = IOPSGetPowerSourceDescription(info, ps)?.takeUnretainedValue() as? [String: Any],
    31	                  (d[kIOPSTypeKey] as? String) == kIOPSInternalBatteryType,
    32	                  let cur = d[kIOPSCurrentCapacityKey] as? Int, let max = d[kIOPSMaxCapacityKey] as? Int, max > 0 else { continue }
    33	            let charging = d[kIOPSIsChargingKey] as? Bool ?? false
    34	            let onPower = (d[kIOPSPowerSourceStateKey] as? String) == kIOPSACPowerValue
    35	            return (cur * 100 / max, charging, onPower)
    36	        }
    37	        return nil
    38	    }
    39	
    40	    static var onPower: Bool {
    41	        guard let b = battery() else { return true }
    42	        return b.onPower
    43	    }
    44	
    45	    static func displays() -> [DisplayInfo] {
    46	        NSScreen.screens.compactMap { screen in
    47	            guard let n = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber else { return nil }
    48	            let id = CGDirectDisplayID(n.uint32Value)
    49	            let b = CGDisplayBounds(id)
    50	            return DisplayInfo(id: id, name: screen.localizedName, x: b.minX, y: b.minY, width: b.width, height: b.height,
    51	                               scale: screen.backingScaleFactor, isMain: CGDisplayIsMain(id) != 0)
    52	        }
    53	    }
    54	
    55	    static var hasBuiltInDisplay: Bool {
    56	        NSScreen.screens.contains { s in
    57	            guard let n = s.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber else { return false }
    58	            return CGDisplayIsBuiltin(CGDirectDisplayID(n.uint32Value)) != 0
    59	        }
    60	    }
    61	
    62	    static func capabilities() -> Capabilities {
    63	        Capabilities(canPostEvents: CGPreflightPostEventAccess(), canReadAccessibility: AXIsProcessTrusted(),
    64	                     canCaptureScreen: CGPreflightScreenCaptureAccess(), volumeAvailable: Audio.currentVolume().level != nil,
    65	                     brightnessAvailable: hasBuiltInDisplay, hasBattery: hasBattery)
    66	    }
    67	}
    68	
    69	/// Keeps the Mac from idling to sleep while a switch or a session needs it (PRD SYS-4, INT-5).
    70	final class KeepAwake: @unchecked Sendable {
    71	    private let lock = NSLock()
    72	    private var assertion: IOPMAssertionID = 0
    73	    private var reasons: Set<String> = []
    74	
    75	    var isOn: Bool { lock.withLock { !reasons.isEmpty } }
    76	
    77	    func set(_ on: Bool, reason: String) {
    78	        lock.withLock {
    79	            if on { reasons.insert(reason) } else { reasons.remove(reason) }
    80	            if !reasons.isEmpty, assertion == 0 {
    81	                IOPMAssertionCreateWithName(kIOPMAssertionTypePreventUserIdleSystemSleep as CFString,
    82	                                            IOPMAssertionLevel(kIOPMAssertionLevelOn),
    83	                                            "Ferry: a phone asked to keep this Mac awake" as CFString, &assertion)
    84	            } else if reasons.isEmpty, assertion != 0 {
    85	                IOPMAssertionRelease(assertion)
    86	                assertion = 0
    87	            }
    88	        }
    89	    }
    90	}
FerryHost/Session/TrustStore.swift:55:    func add(_ phone: PairedPhone) { mutate { $0[phone.id] = phone } }
FerryHost/Session/HostCore.swift:167:        let session = ControlSession(core: self, channel: channel, phone: phone, address: address)
FerryHost/Session/ControlSession.swift:8:    let phone: PairedPhone
FerryHost/Session/ControlSession.swift:38:    init(core: HostCore, channel: SecureChannel, phone: PairedPhone, address: String) {
FerryHost/Session/CommandRouter.swift:80:            keepAwake.set(on, reason: "phone:\(session.phone.id)")
FerryHost/Files/FileReceiver.swift:113:    static func quarantine(_ url: URL, from phone: String) {
FerryHost/App/HostController.swift:131:    func forget(_ phone: PairedPhone) {
FerryHost/App/HostController.swift:137:    func setBlocked(_ phone: PairedPhone, _ blocked: Bool) {
FerryHost/App/HostController.swift:143:    func setPermission(_ phone: PairedPhone, _ p: Permissions, on: Bool) {

hook: PreToolUse
hook: PreToolUse
hook: PreToolUse
hook: PreToolUse
hook: PreToolUse Completed
hook: PreToolUse Completed
hook: PreToolUse Completed
hook: PreToolUse Completed
exec
/bin/zsh -lc "nl -ba FerryHost/Session/CommandRouter.swift | sed -n '1,115p;155,230p'" in /Users/hatim/Desktop/ferry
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
    11	    private let running = Mutex<[UInt32: Process]>([:])
    12	
    13	    typealias Done = @Sendable (Result<ReplyValue, CommandFailure>) -> Void
    14	
    15	    func run(_ env: CommandEnvelope, for session: ControlSession, done: @escaping Done) {
    16	        guard let core else { return }
    17	        let injector = core.injector
    18	        switch env.command {
    19	        // Media and sound
    20	        case .media(let a):
    21	            injector.queue.async {
    22	                injector.systemKey(a == .playPause ? .play : a == .next ? .next : .previous)
    23	                done(.success(.done))
    24	            }
    25	        case .getVolume:
    26	            done(.success(.volume(Audio.currentVolume())))
    27	        case .setVolume(let v):
    28	            done(Audio.setVolume(v) ? .success(.volume(Audio.currentVolume())) : .failure(noVolume()))
    29	        case .stepVolume(let up):
    30	            let cur = Audio.currentVolume()
    31	            guard let level = cur.level else { done(.failure(noVolume())); return }
    32	            _ = Audio.setVolume(level + (up ? 0.0625 : -0.0625))
    33	            done(.success(.volume(Audio.currentVolume())))
    34	        case .setMuted(let m):
    35	            done(Audio.setMuted(m) ? .success(.volume(Audio.currentVolume())) : .failure(noVolume()))
    36	        case .listOutputDevices:
    37	            done(.success(.outputDevices(Audio.outputDevices())))
    38	        case .setOutputDevice(let id):
    39	            done(Audio.setDefaultOutput(id) ? .success(.volume(Audio.currentVolume())) : .failure(CommandFailure(.failed, "Could not switch to that output.")))
    40	        case .stepBrightness(let up):
    41	            guard SystemInfo.hasBuiltInDisplay else {
    42	                done(.failure(CommandFailure(.unsupported, "Brightness works on the built-in display only. This Mac's screen is not open.")))
    43	                return
    44	            }
    45	            injector.queue.async { injector.systemKey(up ? .brightnessUp : .brightnessDown); done(.success(.done)) }
    46	        case .nowPlaying:
    47	            DispatchQueue.main.async { done(.success(.nowPlaying(NowPlayingReader.read()))) }
    48	
    49	        // Apps
    50	        case .listRunningApps:
    51	            DispatchQueue.main.async { done(.success(.runningApps(Apps.running()))) }
    52	        case .listInstalledApps:
    53	            work.async { done(.success(.installedApps(Apps.installed()))) }
    54	        case .activateApp(let id):
    55	            DispatchQueue.main.async { done(Apps.activate(id) ? .success(.done) : .failure(CommandFailure(.notFound, "That app is not open."))) }
    56	        case .hideApp(let id):
    57	            DispatchQueue.main.async { done(Apps.hide(id) ? .success(.done) : .failure(CommandFailure(.notFound, "That app is not open."))) }
    58	        case .quitApp(let id):
    59	            DispatchQueue.main.async { done(Apps.quit(id, force: false) ? .success(.done) : .failure(CommandFailure(.notFound, "That app is not open."))) }
    60	        case .forceQuitApp(let id):
    61	            DispatchQueue.main.async { done(Apps.quit(id, force: true) ? .success(.done) : .failure(CommandFailure(.notFound, "That app is not open."))) }
    62	        case .launchApp(let id):
    63	            Apps.launch(id) { ok in done(ok ? .success(.done) : .failure(CommandFailure(.notFound, "That app is not installed."))) }
    64	        case .appIcon(let id, let size):
    65	            DispatchQueue.main.async {
    66	                if let png = Apps.icon(id, size: min(max(size, 16), 256)) { done(.success(.icon(png))) }
    67	                else { done(.failure(CommandFailure(.notFound, "No icon."))) }
    68	            }
    69	        case .openURL(let s):
    70	            guard let url = URL(string: s), let scheme = url.scheme?.lowercased(), ["http", "https"].contains(scheme) else {
    71	                done(.failure(CommandFailure(.notPermitted, "Only web links open from the phone.")))
    72	                return
    73	            }
    74	            DispatchQueue.main.async { NSWorkspace.shared.open(url); done(.success(.done)) }
    75	
    76	        // System
    77	        case .power(let a):
    78	            power(a, done: done)
    79	        case .keepAwake(let on):
    80	            keepAwake.set(on, reason: "phone:\(session.phone.id)")
    81	            done(.success(.systemStatus(status())))
    82	        case .systemStatus:
    83	            done(.success(.systemStatus(status())))
    84	
    85	        // Shortcuts
    86	        case .listShortcuts:
    87	            work.async { [self] in done(listShortcuts()) }
    88	        case .runShortcut(let id, let input):
    89	            work.async { [self] in done(runShortcut(id, input: input, requestID: env.id)) }
    90	        case .cancel(let requestID):
    91	            running.withLock { $0[requestID]?.terminate() }
    92	            done(.success(.done))
    93	
    94	        // Clipboard
    95	        case .pasteToMac(let item):
    96	            DispatchQueue.main.async { Clipboard.write(item); done(.success(.done)) }
    97	        case .copyFromMac:
    98	            DispatchQueue.main.async { done(.success(.clipboard(Clipboard.read()))) }
    99	
   100	        case .keyboardClosed:
   101	            done(.success(.done))
   102	        case .openBulk:
   103	            done(.failure(CommandFailure(.failed, "Handled by the session.")))
   104	        case .startScreen, .updateScreen, .stopScreen, .requestKeyframe:
   105	            done(.failure(CommandFailure(.unsupported, "Screen arrives in a later build.")))
   106	        case .takeOver:
   107	            done(.success(.done))
   108	        }
   109	    }
   110	
   111	    private func noVolume() -> CommandFailure {
   112	        CommandFailure(.unsupported, "\(Audio.currentVolume().deviceName) has no volume control on the Mac. Use the device's own controls.")
   113	    }
   114	
   115	    func status() -> SystemStatus {
   155	
   156	    // MARK: Shortcuts (PRD SC-1)
   157	
   158	    private func listShortcuts() -> Result<ReplyValue, CommandFailure> {
   159	        let (code, out) = CommandRouter.run("/usr/bin/shortcuts", ["list", "--show-identifiers"], timeout: 20)
   160	        guard code == 0 else { return .failure(CommandFailure(.failed, "Could not read the Shortcuts library.")) }
   161	        let list = out.split(separator: "\n").compactMap { line -> ShortcutInfo? in
   162	            let s = String(line)
   163	            guard s.hasSuffix(")"), let open = s.range(of: " (", options: .backwards) else { return nil }
   164	            let id = String(s[open.upperBound..<s.index(before: s.endIndex)])
   165	            return ShortcutInfo(id: id, name: String(s[..<open.lowerBound]))
   166	        }
   167	        return .success(.shortcuts(list))
   168	    }
   169	
   170	    private func runShortcut(_ id: String, input: String?, requestID: UInt32) -> Result<ReplyValue, CommandFailure> {
   171	        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("ferry-shortcut-\(UUID().uuidString)")
   172	        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
   173	        defer { try? FileManager.default.removeItem(at: dir) }
   174	        var args = ["run", id, "--output-path", dir.appendingPathComponent("out.txt").path, "--output-type", "public.plain-text"]
   175	        if let input {
   176	            let inURL = dir.appendingPathComponent("in.txt")
   177	            try? Data(String(input.prefix(100_000)).utf8).write(to: inURL)
   178	            args += ["--input-path", inURL.path]
   179	        }
   180	        let (code, _) = CommandRouter.run("/usr/bin/shortcuts", args, timeout: 60, register: { [weak self] p in
   181	            self?.running.withLock { $0[requestID] = p }
   182	        })
   183	        running.withLock { $0[requestID] = nil }
   184	        if code == -2 { return .failure(CommandFailure(.timedOut, "The shortcut took longer than 60 seconds. It may be waiting for an answer on the Mac.")) }
   185	        if code == 15 || code == -15 { return .failure(CommandFailure(.cancelled, "Stopped.")) }
   186	        guard code == 0 else { return .failure(CommandFailure(.failed, "The shortcut stopped with an error.")) }
   187	        let out = (try? String(contentsOf: dir.appendingPathComponent("out.txt"), encoding: .utf8)) ?? ""
   188	        return .success(.shortcutOutput(String(out.prefix(20_000))))
   189	    }
   190	
   191	    // MARK: Processes
   192	
   193	    @discardableResult
   194	    static func exec(_ path: String, _ args: [String]) -> Int32 { run(path, args, timeout: 10).0 }
   195	
   196	    /// Runs a tool with an argument array (never a shell string). Returns (-2, "") on timeout.
   197	    static func run(_ path: String, _ args: [String], timeout: TimeInterval,
   198	                    register: ((Process) -> Void)? = nil) -> (Int32, String) {
   199	        let p = Process()
   200	        p.executableURL = URL(fileURLWithPath: path)
   201	        p.arguments = args
   202	        let pipe = Pipe()
   203	        p.standardOutput = pipe
   204	        p.standardError = Pipe()
   205	        do { try p.run() } catch { return (-1, "") }
   206	        register?(p)
   207	        let deadline = Date().addingTimeInterval(timeout)
   208	        var data = Data()
   209	        let reader = DispatchQueue(label: "ferry.proc.read")
   210	        let group = DispatchGroup()
   211	        group.enter()
   212	        let box = DataBox()
   213	        reader.async {
   214	            box.data = pipe.fileHandleForReading.readDataToEndOfFile()
   215	            group.leave()
   216	        }
   217	        while p.isRunning, Date() < deadline { usleep(20_000) }
   218	        if p.isRunning {
   219	            p.terminate()
   220	            _ = group.wait(timeout: .now() + 1)
   221	            return (-2, "")
   222	        }
   223	        _ = group.wait(timeout: .now() + 2)
   224	        data = box.data
   225	        return (p.terminationStatus, String(decoding: data, as: UTF8.self))
   226	    }
   227	}
   228	
   229	private final class DataBox: @unchecked Sendable { var data = Data() }

exec
/bin/zsh -lc "nl -ba FerryKit/Sources/FerryKit/Transport/NetworkTransport.swift 2>/dev/null || true; rg --files FerryKit/Sources/FerryKit | rg 'TCP|Network|Link'" in /Users/hatim/Desktop/ferry
exec
/bin/zsh -lc "rg -n 'final class TCPLink|class TCPLink|func send\\(' FerryKit/Sources/FerryKit/Transport -g '*.swift'; nl -ba FerryKit/Sources/FerryKit/Transport/TCPLink.swift 2>/dev/null || true" in /Users/hatim/Desktop/ferry
exec
/bin/zsh -lc "rg -n 'class NetworkLink|NWConnection|contentProcessed' FerryKit/Sources/FerryKit -g '*.swift'" in /Users/hatim/Desktop/ferry
 succeeded in 0ms:
FerryKit/Sources/FerryKit/Session/Link.swift
FerryKit/Sources/FerryKit/Testing/MemoryLink.swift

 succeeded in 0ms:
rg: FerryKit/Sources/FerryKit/Transport: IO error for operation on FerryKit/Sources/FerryKit/Transport: No such file or directory (os error 2)

 succeeded in 0ms:
FerryKit/Sources/FerryKit/Session/Link.swift:25:    public let connection: NWConnection
FerryKit/Sources/FerryKit/Session/Link.swift:30:    public init(connection: NWConnection, label: String = "ferry.link") {
FerryKit/Sources/FerryKit/Session/Link.swift:37:        self.init(connection: NWConnection(to: endpoint, using: TCPLink.parameters(serviceClass: serviceClass)))
FerryKit/Sources/FerryKit/Session/Link.swift:94:            connection.send(content: data, completion: .contentProcessed { [weak self] error in
FerryKit/Sources/FerryKit/Session/Link.swift:103:            connection.send(content: data, completion: .contentProcessed { [weak self] error in

hook: PreToolUse
hook: PreToolUse Completed
exec
/bin/zsh -lc "nl -ba FerryKit/Sources/FerryKit/Session/Link.swift | sed -n '1,135p'" in /Users/hatim/Desktop/ferry
 succeeded in 0ms:
     1	import Foundation
     2	import Network
     3	
     4	/// A reliable, ordered byte pipe: TCP in the apps, memory in tests.
     5	public protocol ByteLink: AnyObject, Sendable {
     6	    /// Starts delivery. Handlers are called on the link's own queue, in order, never concurrently.
     7	    func start(onReceive: @escaping @Sendable (Data) -> Void, onClose: @escaping @Sendable (Error?) -> Void)
     8	    func send(_ data: Data)
     9	    /// Sends, then calls `completion` once the bytes have left this process (or the link failed).
    10	    func send(_ data: Data, completion: @escaping @Sendable () -> Void)
    11	    func close()
    12	    /// A short human description of the far end, for logs.
    13	    var remoteDescription: String { get }
    14	}
    15	
    16	extension ByteLink {
    17	    public func send(_ data: Data, completion: @escaping @Sendable () -> Void) {
    18	        send(data)
    19	        completion()
    20	    }
    21	}
    22	
    23	/// `ByteLink` over a Network.framework TCP connection.
    24	public final class TCPLink: ByteLink, @unchecked Sendable {
    25	    public let connection: NWConnection
    26	    private let queue: DispatchQueue
    27	    private var closed = false
    28	    private var onClose: (@Sendable (Error?) -> Void)?
    29	
    30	    public init(connection: NWConnection, label: String = "ferry.link") {
    31	        self.connection = connection
    32	        self.queue = DispatchQueue(label: label)
    33	    }
    34	
    35	    /// Opens an outgoing TCP connection with no-delay and keepalive.
    36	    public convenience init(endpoint: NWEndpoint, serviceClass: NWParameters.ServiceClass = .interactiveVoice) {
    37	        self.init(connection: NWConnection(to: endpoint, using: TCPLink.parameters(serviceClass: serviceClass)))
    38	    }
    39	
    40	    public static func parameters(serviceClass: NWParameters.ServiceClass = .interactiveVoice) -> NWParameters {
    41	        let tcp = NWProtocolTCP.Options()
    42	        tcp.noDelay = true
    43	        tcp.enableKeepalive = true
    44	        tcp.keepaliveIdle = 2
    45	        tcp.keepaliveInterval = 1
    46	        tcp.keepaliveCount = 3
    47	        tcp.connectionTimeout = 4
    48	        let p = NWParameters(tls: nil, tcp: tcp)
    49	        p.serviceClass = serviceClass
    50	        p.includePeerToPeer = true
    51	        return p
    52	    }
    53	
    54	    public var remoteDescription: String { "\(connection.endpoint)" }
    55	
    56	    public func start(onReceive: @escaping @Sendable (Data) -> Void, onClose: @escaping @Sendable (Error?) -> Void) {
    57	        queue.async { [self] in
    58	            self.onClose = onClose
    59	            connection.stateUpdateHandler = { [weak self] state in
    60	                guard let self else { return }
    61	                switch state {
    62	                case .failed(let e): self.finish(e)
    63	                case .cancelled: self.finish(nil)
    64	                case .waiting(let e): self.finish(e)
    65	                default: break
    66	                }
    67	            }
    68	            receiveLoop(onReceive)
    69	            connection.start(queue: queue)
    70	        }
    71	    }
    72	
    73	    private func receiveLoop(_ onReceive: @escaping @Sendable (Data) -> Void) {
    74	        connection.receive(minimumIncompleteLength: 1, maximumLength: 256 * 1024) { [weak self] data, _, isComplete, error in
    75	            guard let self else { return }
    76	            if let data, !data.isEmpty { onReceive(data) }
    77	            if let error { self.finish(error); return }
    78	            if isComplete { self.finish(nil); return }
    79	            if !self.closed { self.receiveLoop(onReceive) }
    80	        }
    81	    }
    82	
    83	    private func finish(_ error: Error?) {
    84	        guard !closed else { return }
    85	        closed = true
    86	        connection.cancel()
    87	        onClose?(error)
    88	        onClose = nil
    89	    }
    90	
    91	    public func send(_ data: Data) {
    92	        queue.async { [self] in
    93	            guard !closed else { return }
    94	            connection.send(content: data, completion: .contentProcessed { [weak self] error in
    95	                if let error { self?.finish(error) }
    96	            })
    97	        }
    98	    }
    99	
   100	    public func send(_ data: Data, completion: @escaping @Sendable () -> Void) {
   101	        queue.async { [self] in
   102	            guard !closed else { completion(); return }
   103	            connection.send(content: data, completion: .contentProcessed { [weak self] error in
   104	                if let error { self?.finish(error) }
   105	                completion()
   106	            })
   107	        }
   108	    }
   109	
   110	    public func close() {
   111	        queue.async { [self] in finish(nil) }
   112	    }
   113	}

codex
The main failure modes are now clear: the bulk path has a handshake/ownership race that can make transfers fail outright, and several lifecycle checks are weaker than the PRD (lock/revocation, one-shot intent sessions, and token consumption). I’m doing a final pass to remove speculative items and keep only reproducible scenarios.
codex
1. **blocker** — [Ferry/Connection/FileSender.swift:52](/Users/hatim/Desktop/ferry/Ferry/Connection/FileSender.swift:52), [FerryHost/Session/HostCore.swift:284](/Users/hatim/Desktop/ferry/FerryHost/Session/HostCore.swift:284): sending begins before `SecureChannel.ready`, so the first offer encounters `transport == nil` and closes the channel. Even after waiting for readiness, frames sent immediately after hello are discarded while HostCore asynchronously replaces the frame sink. Add an authenticated `bulkReady` response after token validation; await it before sending offers.

2. **major** — [FerryHost/Session/ControlSession.swift:356](/Users/hatim/Desktop/ferry/FerryHost/Session/ControlSession.swift:356): locking stops video but leaves the bulk channel operational; revoking `.files` also leaves it open. A transfer can continue writing Downloads after lock or permission revocation. Close and clear `bulk` on both transitions and cancel pending receiver work.

3. **major** — [FerryHost/Files/FileReceiver.swift:31](/Users/hatim/Desktop/ferry/FerryHost/Files/FileReceiver.swift:31), [FerryHost/Session/ControlSession.swift:340](/Users/hatim/Desktop/ferry/FerryHost/Session/ControlSession.swift:340): offers and queued chunks are unbounded. Distinct offers exhaust descriptors; duplicate IDs orphan partial files; a peer ignoring progress can queue unlimited `Data`. Additionally, `ch → receiver → reply → ch` forms a cycle per bulk channel. Enforce transfer/count/queued-byte quotas, reject duplicate IDs, and weakly capture the channel.

4. **minor** — [FerryHost/Files/FileReceiver.swift:8](/Users/hatim/Desktop/ferry/FerryHost/Files/FileReceiver.swift:8), [FerryHost/Files/FileReceiver.swift:113](/Users/hatim/Desktop/ferry/FerryHost/Files/FileReceiver.swift:113): the limit is hard-coded rather than configurable, and both quarantine `setxattr` results are ignored after the file becomes visible. Inject the configured cap and treat failure to apply the quarantine marker as a failed transfer.

5. **major** — [FerryHost/Session/HostCore.swift:174](/Users/hatim/Desktop/ferry/FerryHost/Session/HostCore.swift:174), [FerryHost/Session/ControlSession.swift:135](/Users/hatim/Desktop/ferry/FerryHost/Session/ControlSession.swift:135): `oneShot` is client-asserted but imposes no restrictions. With no controller, unlimited one-shot sessions become active and can inject input, open video/bulk, keep awake, or call `takeOver`. Give one-shot sessions an explicit command allowlist, forbid input/secondary channels/takeover, permit one command, then close.

6. **major** — [FerryHost/Session/HostCore.swift:290](/Users/hatim/Desktop/ferry/FerryHost/Session/HostCore.swift:290): secondary hello does not check `protocolVersion`, and removes the token before validating role, phone key, expiry, and session. A wrong-key claimant with a copied token consumes it, denying the legitimate phone. Validate every binding first, then atomically remove; include the protocol version check.

7. **major** — [FerryHost/Session/HostCore.swift:265](/Users/hatim/Desktop/ferry/FerryHost/Session/HostCore.swift:265): repeated `openBulk` commands create unlimited 10-second tokens, with an O(n) full-table filter per issue. A paired client can cause quadratic CPU and memory growth. Retain at most one outstanding token per `(session, role)` and cap tokens globally.

8. **major** — [FerryHost/Session/HostCore.swift:157](/Users/hatim/Desktop/ferry/FerryHost/Session/HostCore.swift:157), [FerryHost/Session/ControlSession.swift:15](/Users/hatim/Desktop/ferry/FerryHost/Session/ControlSession.swift:15): hello arriving near the three-second deadline can deadlock: the session queue waits in `core.queue.sync(register)`, while the core timer waits in `session.queue.sync(hasHello)`. Store hello state in a mutex/atomic or explicitly notify HostCore without cross-queue synchronous calls.

9. **major** — [FerryHost/Session/ControlSession.swift:278](/Users/hatim/Desktop/ferry/FerryHost/Session/ControlSession.swift:278): completed state-changing IDs are evicted after 256 entries. After IDs 1…257, replaying ID 1 executes it again, violating the PRD’s exactly-once rule. Enforce monotonic IDs with a bounded replay window/bitmap and reject IDs older than the window.

10. **major** — [FerryHost/Session/CommandRouter.swift:11](/Users/hatim/Desktop/ferry/FerryHost/Session/CommandRouter.swift:11): running Shortcuts are keyed only by request ID, although IDs are session-scoped. After reconnect—or with concurrent one-shot sessions—another request ID 1 overwrites the first, and cancellation can terminate the wrong Shortcut. Key processes by `(session identity, request ID)`.

11. **major** — [FerryHost/Session/CommandRouter.swift:79](/Users/hatim/Desktop/ferry/FerryHost/Session/CommandRouter.swift:79), [FerryHost/Session/ControlSession.swift:392](/Users/hatim/Desktop/ferry/FerryHost/Session/ControlSession.swift:392): keep-awake reasons are never removed when a session ends. If the phone enables it and disconnects, the Mac remains prevented from sleeping until Host quits. Use a session-specific reason and clear it in `closed()`.

12. **major** — [FerryHost/Screen/ScreenStreamer.swift:36](/Users/hatim/Desktop/ferry/FerryHost/Screen/ScreenStreamer.swift:36), [FerryHost/Screen/ScreenStreamer.swift:70](/Users/hatim/Desktop/ferry/FerryHost/Screen/ScreenStreamer.swift:70): concurrent unstructured start/update tasks mutate `stream` and `request` outside the screen queue. Stopping while `start()` awaits shareable content can subsequently start an untracked capture. Serialize lifecycle operations and coalesce updates behind a generation/cancellation check.

13. **major** — [FerryHost/Screen/ScreenStreamer.swift:89](/Users/hatim/Desktop/ferry/FerryHost/Screen/ScreenStreamer.swift:89), [FerryHost/Screen/ScreenStreamer.swift:183](/Users/hatim/Desktop/ferry/FerryHost/Screen/ScreenStreamer.swift:183): requested region metadata and `forceKeyframe` are changed before ScreenCaptureKit applies the configuration. The spike shows up to three old-region frames, so they are mislabeled and can make touches hit the wrong location; the keyframe may also be spent on an old frame. Derive each frame’s region from `SCStreamFrameInfo.screenRect` and force the first matching new-region frame.

14. **major** — [FerryHost/Screen/ScreenStreamer.swift:171](/Users/hatim/Desktop/ferry/FerryHost/Screen/ScreenStreamer.swift:171): unacknowledged frames expire after one second, defeating the two-frame limit. A stalled phone causes two more frames per second to enter Network.framework’s send queue indefinitely. Never age out in-flight frames; close/restart the video channel after an ACK timeout.

15. **major** — [Ferry/Connection/ScreenSession.swift:212](/Users/hatim/Desktop/ferry/Ferry/Connection/ScreenSession.swift:212), [Ferry/Connection/ScreenSession.swift:227](/Users/hatim/Desktop/ferry/Ferry/Connection/ScreenSession.swift:227): `VideoSink.offset` is read on the channel queue and written on the main queue without synchronization, hidden by `@unchecked Sendable`. Protect it with a mutex or return the value to the channel queue.

16. **major** — [Ferry/Connection/ScreenSession.swift:76](/Users/hatim/Desktop/ferry/Ferry/Connection/ScreenSession.swift:76): channel callbacks mutate `AppModel.shared.screen` rather than the session that created them. After leaving and reopening Screen, an old callback can match the new session’s reused generation number and mark the new stream failed or overwrite its stats. Weakly capture the exact `ScreenSession` and verify channel identity.

17. **major** — [Ferry/Modes/Screen.swift:222](/Users/hatim/Desktop/ferry/Ferry/Modes/Screen.swift:222): adding a second finger after beginning a one-finger drag switches to scrolling without releasing the left button; the finish path then sends only scroll-ended. Heartbeats keep the button held indefinitely. Release the button when transitioning modes and during cancellation/touch-mode changes.

18. **major** — [Ferry/Connection/ScreenSession.swift:41](/Users/hatim/Desktop/ferry/Ferry/Connection/ScreenSession.swift:41): Screen always chooses the main display and exposes no display-selection operation, so SCR-5 cannot work on multi-display Macs. Add a picker backed by `Welcome.displays` and restart/update with the selected display ID.

19. **major** — [FerryHost/Session/ControlSession.swift:167](/Users/hatim/Desktop/ferry/FerryHost/Session/ControlSession.swift:167): `pasteApp` is permanently false, making the PRD’s per-app paste fallback unreachable. Apps that ignore Unicode CGEvents cannot receive affected text. Resolve the front app’s configured insertion policy and pass it to the injector.

20. **major** — [Ferry/Modes/Keyboard.swift:38](/Users/hatim/Desktop/ferry/Ferry/Modes/Keyboard.swift:38): every follow-focus mode except Automatic simply returns. “Ask” never presents its keyboard chip, and there is no per-app suppression. Implement the Ask state and persist the per-bundle allow/deny policy.

21. **major** — [Ferry/Intents/FerryIntents.swift:13](/Users/hatim/Desktop/ferry/Ferry/Intents/FerryIntents.swift:13), [Ferry/Intents/FerryIntents.swift:171](/Users/hatim/Desktop/ferry/Ferry/Intents/FerryIntents.swift:171), [Ferry/Intents/FerryIntents.swift:192](/Users/hatim/Desktop/ferry/Ferry/Intents/FerryIntents.swift:192): a live-connection Shortcut times out after eight seconds, the intent accepts any shortcut name rather than only pinned IDs, and iOS 26 `supportedModes` is not declared. Use the 70-second budget, validate against pinned IDs, and declare iOS 26 modes while retaining `openAppWhenRun` for iOS 18.
hook: Stop
hook: Stop Completed
tokens used
218,614
1. **blocker** — [Ferry/Connection/FileSender.swift:52](/Users/hatim/Desktop/ferry/Ferry/Connection/FileSender.swift:52), [FerryHost/Session/HostCore.swift:284](/Users/hatim/Desktop/ferry/FerryHost/Session/HostCore.swift:284): sending begins before `SecureChannel.ready`, so the first offer encounters `transport == nil` and closes the channel. Even after waiting for readiness, frames sent immediately after hello are discarded while HostCore asynchronously replaces the frame sink. Add an authenticated `bulkReady` response after token validation; await it before sending offers.

2. **major** — [FerryHost/Session/ControlSession.swift:356](/Users/hatim/Desktop/ferry/FerryHost/Session/ControlSession.swift:356): locking stops video but leaves the bulk channel operational; revoking `.files` also leaves it open. A transfer can continue writing Downloads after lock or permission revocation. Close and clear `bulk` on both transitions and cancel pending receiver work.

3. **major** — [FerryHost/Files/FileReceiver.swift:31](/Users/hatim/Desktop/ferry/FerryHost/Files/FileReceiver.swift:31), [FerryHost/Session/ControlSession.swift:340](/Users/hatim/Desktop/ferry/FerryHost/Session/ControlSession.swift:340): offers and queued chunks are unbounded. Distinct offers exhaust descriptors; duplicate IDs orphan partial files; a peer ignoring progress can queue unlimited `Data`. Additionally, `ch → receiver → reply → ch` forms a cycle per bulk channel. Enforce transfer/count/queued-byte quotas, reject duplicate IDs, and weakly capture the channel.

4. **minor** — [FerryHost/Files/FileReceiver.swift:8](/Users/hatim/Desktop/ferry/FerryHost/Files/FileReceiver.swift:8), [FerryHost/Files/FileReceiver.swift:113](/Users/hatim/Desktop/ferry/FerryHost/Files/FileReceiver.swift:113): the limit is hard-coded rather than configurable, and both quarantine `setxattr` results are ignored after the file becomes visible. Inject the configured cap and treat failure to apply the quarantine marker as a failed transfer.

5. **major** — [FerryHost/Session/HostCore.swift:174](/Users/hatim/Desktop/ferry/FerryHost/Session/HostCore.swift:174), [FerryHost/Session/ControlSession.swift:135](/Users/hatim/Desktop/ferry/FerryHost/Session/ControlSession.swift:135): `oneShot` is client-asserted but imposes no restrictions. With no controller, unlimited one-shot sessions become active and can inject input, open video/bulk, keep awake, or call `takeOver`. Give one-shot sessions an explicit command allowlist, forbid input/secondary channels/takeover, permit one command, then close.

6. **major** — [FerryHost/Session/HostCore.swift:290](/Users/hatim/Desktop/ferry/FerryHost/Session/HostCore.swift:290): secondary hello does not check `protocolVersion`, and removes the token before validating role, phone key, expiry, and session. A wrong-key claimant with a copied token consumes it, denying the legitimate phone. Validate every binding first, then atomically remove; include the protocol version check.

7. **major** — [FerryHost/Session/HostCore.swift:265](/Users/hatim/Desktop/ferry/FerryHost/Session/HostCore.swift:265): repeated `openBulk` commands create unlimited 10-second tokens, with an O(n) full-table filter per issue. A paired client can cause quadratic CPU and memory growth. Retain at most one outstanding token per `(session, role)` and cap tokens globally.

8. **major** — [FerryHost/Session/HostCore.swift:157](/Users/hatim/Desktop/ferry/FerryHost/Session/HostCore.swift:157), [FerryHost/Session/ControlSession.swift:15](/Users/hatim/Desktop/ferry/FerryHost/Session/ControlSession.swift:15): hello arriving near the three-second deadline can deadlock: the session queue waits in `core.queue.sync(register)`, while the core timer waits in `session.queue.sync(hasHello)`. Store hello state in a mutex/atomic or explicitly notify HostCore without cross-queue synchronous calls.

9. **major** — [FerryHost/Session/ControlSession.swift:278](/Users/hatim/Desktop/ferry/FerryHost/Session/ControlSession.swift:278): completed state-changing IDs are evicted after 256 entries. After IDs 1…257, replaying ID 1 executes it again, violating the PRD’s exactly-once rule. Enforce monotonic IDs with a bounded replay window/bitmap and reject IDs older than the window.

10. **major** — [FerryHost/Session/CommandRouter.swift:11](/Users/hatim/Desktop/ferry/FerryHost/Session/CommandRouter.swift:11): running Shortcuts are keyed only by request ID, although IDs are session-scoped. After reconnect—or with concurrent one-shot sessions—another request ID 1 overwrites the first, and cancellation can terminate the wrong Shortcut. Key processes by `(session identity, request ID)`.

11. **major** — [FerryHost/Session/CommandRouter.swift:79](/Users/hatim/Desktop/ferry/FerryHost/Session/CommandRouter.swift:79), [FerryHost/Session/ControlSession.swift:392](/Users/hatim/Desktop/ferry/FerryHost/Session/ControlSession.swift:392): keep-awake reasons are never removed when a session ends. If the phone enables it and disconnects, the Mac remains prevented from sleeping until Host quits. Use a session-specific reason and clear it in `closed()`.

12. **major** — [FerryHost/Screen/ScreenStreamer.swift:36](/Users/hatim/Desktop/ferry/FerryHost/Screen/ScreenStreamer.swift:36), [FerryHost/Screen/ScreenStreamer.swift:70](/Users/hatim/Desktop/ferry/FerryHost/Screen/ScreenStreamer.swift:70): concurrent unstructured start/update tasks mutate `stream` and `request` outside the screen queue. Stopping while `start()` awaits shareable content can subsequently start an untracked capture. Serialize lifecycle operations and coalesce updates behind a generation/cancellation check.

13. **major** — [FerryHost/Screen/ScreenStreamer.swift:89](/Users/hatim/Desktop/ferry/FerryHost/Screen/ScreenStreamer.swift:89), [FerryHost/Screen/ScreenStreamer.swift:183](/Users/hatim/Desktop/ferry/FerryHost/Screen/ScreenStreamer.swift:183): requested region metadata and `forceKeyframe` are changed before ScreenCaptureKit applies the configuration. The spike shows up to three old-region frames, so they are mislabeled and can make touches hit the wrong location; the keyframe may also be spent on an old frame. Derive each frame’s region from `SCStreamFrameInfo.screenRect` and force the first matching new-region frame.

14. **major** — [FerryHost/Screen/ScreenStreamer.swift:171](/Users/hatim/Desktop/ferry/FerryHost/Screen/ScreenStreamer.swift:171): unacknowledged frames expire after one second, defeating the two-frame limit. A stalled phone causes two more frames per second to enter Network.framework’s send queue indefinitely. Never age out in-flight frames; close/restart the video channel after an ACK timeout.

15. **major** — [Ferry/Connection/ScreenSession.swift:212](/Users/hatim/Desktop/ferry/Ferry/Connection/ScreenSession.swift:212), [Ferry/Connection/ScreenSession.swift:227](/Users/hatim/Desktop/ferry/Ferry/Connection/ScreenSession.swift:227): `VideoSink.offset` is read on the channel queue and written on the main queue without synchronization, hidden by `@unchecked Sendable`. Protect it with a mutex or return the value to the channel queue.

16. **major** — [Ferry/Connection/ScreenSession.swift:76](/Users/hatim/Desktop/ferry/Ferry/Connection/ScreenSession.swift:76): channel callbacks mutate `AppModel.shared.screen` rather than the session that created them. After leaving and reopening Screen, an old callback can match the new session’s reused generation number and mark the new stream failed or overwrite its stats. Weakly capture the exact `ScreenSession` and verify channel identity.

17. **major** — [Ferry/Modes/Screen.swift:222](/Users/hatim/Desktop/ferry/Ferry/Modes/Screen.swift:222): adding a second finger after beginning a one-finger drag switches to scrolling without releasing the left button; the finish path then sends only scroll-ended. Heartbeats keep the button held indefinitely. Release the button when transitioning modes and during cancellation/touch-mode changes.

18. **major** — [Ferry/Connection/ScreenSession.swift:41](/Users/hatim/Desktop/ferry/Ferry/Connection/ScreenSession.swift:41): Screen always chooses the main display and exposes no display-selection operation, so SCR-5 cannot work on multi-display Macs. Add a picker backed by `Welcome.displays` and restart/update with the selected display ID.

19. **major** — [FerryHost/Session/ControlSession.swift:167](/Users/hatim/Desktop/ferry/FerryHost/Session/ControlSession.swift:167): `pasteApp` is permanently false, making the PRD’s per-app paste fallback unreachable. Apps that ignore Unicode CGEvents cannot receive affected text. Resolve the front app’s configured insertion policy and pass it to the injector.

20. **major** — [Ferry/Modes/Keyboard.swift:38](/Users/hatim/Desktop/ferry/Ferry/Modes/Keyboard.swift:38): every follow-focus mode except Automatic simply returns. “Ask” never presents its keyboard chip, and there is no per-app suppression. Implement the Ask state and persist the per-bundle allow/deny policy.

21. **major** — [Ferry/Intents/FerryIntents.swift:13](/Users/hatim/Desktop/ferry/Ferry/Intents/FerryIntents.swift:13), [Ferry/Intents/FerryIntents.swift:171](/Users/hatim/Desktop/ferry/Ferry/Intents/FerryIntents.swift:171), [Ferry/Intents/FerryIntents.swift:192](/Users/hatim/Desktop/ferry/Ferry/Intents/FerryIntents.swift:192): a live-connection Shortcut times out after eight seconds, the intent accepts any shortcut name rather than only pinned IDs, and iOS 26 `supportedModes` is not declared. Use the 70-second budget, validate against pinned IDs, and declare iOS 26 modes while retaining `openAppWhenRun` for iOS 18.
exit 0
