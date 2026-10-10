# Spike (a): Mac screen to iPhone pipeline, measured

Run 2026-10-10 on the MacBook Air M4 (16 GB), macOS 26.5.1 (25F80), Xcode 26.6, Swift 6.3.3 in Swift 6 language mode. Code: `spikes/screen/Spike.swift`, built by `spikes/screen/build.sh`. Raw logs: `spikes/screen/build/logs/` (gitignored, numbers only). No frame, screenshot or bitstream was written to disk; the pointer, keyboard and settings were not touched.

## Summary (2 minutes)

| # | Question | Answer | Key number |
|---|---|---|---|
| 1 | Does ScreenCaptureKit give 1920x1080 420v from the 4K display at up to 60 fps with queueDepth 3? | Yes, capped at 30 fps on this display | The TV runs 3840x2160 at **30 Hz**, so delivery peaks at 30.0 fps (605 frames in 20.2 s). 60 fps capture could not be tested here |
| 2 | On a static screen, how many complete vs idle frames? | Complete frames follow on-screen change; idle frames carry no pixels | 20 s runs: 384 complete + 184 idle (18.4 fps), and 605 complete + 0 idle (30 fps) when an overlay was animating. Only `complete` and `idle` statuses were ever seen |
| 3 | Does H.264 low-latency hardware encode work with High profile? | Yes | Encode p50 **6.4 to 6.8 ms**, p95 7.0 to 9.5 ms on 60 fps synthetic frames. High, Main, Constrained High, Constrained Baseline and Baseline all accepted and emitted |
| 4 | Is the hardware encoder used? | Yes (confirmed indirectly) | `UsingHardwareAcceleratedVideoEncoder` returns -12900 (unsupported) in low-latency mode. `RequireHardwareAcceleratedVideoEncoder` succeeds, and a software-only low-latency session fails with -12902 ("Low latency RC mode requires hardware encoder") |
| 5 | Does HEVC low-latency work, and is it better? | Yes, and yes | Text scroll at 720 px/s: P-frame p95 **12.3 kB vs 15.7 kB** (H.264), max 22 vs 60 kB, 3.85 vs 4.84 Mbps, luma PSNR 54.6 vs 50.5 dB. Same latency (p50 6.9 ms) |
| 6 | Can the Mac decode the stream with VTDecompressionSession from AVCC samples? | Yes, hardware decoder | Decode p50 **0.6 to 1.5 ms**, p95 0.7 to 2.3 ms |
| 7 | Can a receiver start from one keyframe plus parameter sets alone? | Yes | Late join at a keyframe: 60/60 frames decoded, 0 errors. P-frames fed without a keyframe return explicit errors (-12909 H.264, -17694 HEVC) and decoding recovers at the next keyframe |
| 8 | Can the zoom region change live with `updateConfiguration`, without stalls, errors or a new encoder session? | Yes | 196 region changes at 2 Hz: 0 errors, 0 stalls, the same encoder and decoder session throughout. First frame showing the new region arrives p50 **71 to 90 ms**, p95 ≤ 103 ms after the call |
| 9 | Can the region follow the pointer (continuous updates)? | Yes | About **29 updates/s** sustained. New region visible p50 51 ms, p95 68 ms after the call; 5 of 1,153 updates were superseded before they rendered |
| 10 | Should a zoom jump force a keyframe? | Yes | Without one, the first frame after a jump is a P-frame of up to **290 kB** (p50 128 kB). With one, it is a keyframe of at most 63 kB (p50 58 kB) |
| 11 | Pipeline latency on the Mac, capture to encoded and to decoded? | Measured | SCStream callback to encoder output p50 **10.2 ms**, p95 10.6 ms; callback to decoder output p50 **10.9 ms**, p95 11.4 ms (pan run). The frame's own timestamp lies about 26 ms after the callback, so decode finishes about 15 ms before the Mac itself shows that frame |
| 12 | Warnings, deprecations or permission prompts on macOS 26.5? | None from our code | 0 compiler warnings in strict Swift 6, even without `@preconcurrency`. No permission prompt (the terminal's grant covered it). Gotcha: `PrioritizeEncodingSpeedOverQuality` is rejected in low-latency mode |

**Recommendation in one line:** HEVC Main with low-latency rate control, hardware required, 8 Mbps average, keyframes only on request (stream start, phone request, zoom jump), parameter sets sent with every keyframe, one `SCStream` whose `sourceRect` is updated in place for zoom. H.264 High stays as the fallback on the same code path. Details below.

## Words used here

- **Keyframe (IDR):** a frame that decodes on its own. **P-frame:** a frame that only stores changes from earlier frames, so it needs them to decode.
- **Parameter sets (SPS, PPS, and VPS for HEVC):** a few dozen bytes describing the stream (size, profile, colour). A decoder needs them before the first keyframe.
- **AVCC:** each NAL unit (compressed chunk) is prefixed by its 4-byte length. This is what VideoToolbox produces and consumes. The alternative, Annex B, uses start codes; it is not needed here.
- **LLRC:** VideoToolbox low-latency rate control (`kVTVideoEncoderSpecification_EnableLowLatencyRateControl`).
- **PSNR:** how close the decoded luma is to the source, in dB; higher is closer. As a rough rule of thumb, differences above about 45 dB are hard to see.

## Setup as found

- One active display: "Beyond TV", display ID 3, 1920x1080 points, 3840x2160 pixels, `CGDisplayMode.refreshRate` = **30.0 Hz**. The built-in panel (ID 1) is online but inactive and mirrors the TV at 60 Hz (lid closed). `SCShareableContent` lists one display.
- The screen was near static. A small animated overlay was present (a Hammerspoon window appeared in the window list during one run), and dirty-rect area per frame varied from 0% to 60% of the screen. So the static numbers describe this screen as it was, with a little motion on it.
- Encoders reported by `VTCopyVideoEncoderList`: `ave.avc` and `ave.hevc` (hardware), plus software `h264` and `hevc.vcp`. Low-latency mode selects separate encoders: `com.apple.videotoolbox.videoencoder.h264.rtvc` and `...hevc.rtvc`.

## Method

One Swift command-line program, `screenspike <mode>`, compiled with `swiftc -O -swift-version 6`.

| Mode | What it does | Length |
|---|---|---|
| `info` | Display modes, SCShareableContent, encoder list, supported properties with and without LLRC, macOS 26 presets | instant |
| `profiles` | Every H.264 profile and HEVC Main under LLRC, plus non-LLRC and hardware-required or software-only variants; reads the profile back from the emitted SPS | 60 frames each |
| `params` | Encodes 120 frames with keyframes at 0 and 60, then decodes three ways: late join at keyframe 60, join at P-frame 30 waiting for a keyframe, and join at P-frame 30 decoding anyway. Repeated with session colour tags | 120 frames x 4 |
| `probe` | Capture only, prints every frame's attachments while `sourceRect` changes | 4.5 s |
| `sharp` | First complete frame for full display and a 960x540 pt region under `captureResolution` automatic, best and nominal; computes a luma gradient sharpness value in memory | 6 short streams |
| `static` | Capture + H.264 encode + decode, then capture + HEVC encode + decode | 20 s each |
| `zoom`, `zoom2` | Capture + encode + decode while `updateConfiguration` changes `sourceRect` every 500 ms through 9 positions of a 960x540 pt region, with full screen every 4th step. H.264 and HEVC, with and without a forced keyframe on region change | 25 s each |
| `pan` | Same, but the region moves on a smooth path and the next update is sent as soon as the previous one completes (about 29/s) | 20 s each |
| `synth` | Synthetic 1920x1080 420v IOSurface frames paced at 60 fps: "gradient" (moving gradients plus a window-sized block sliding across) and "scroll" (a text-like page scrolling at 720 px/s with a static toolbar and sidebar). H.264, HEVC, H.264 without LLRC, and both with `PrioritizeEncodingSpeedOverQuality` | 25 s each (1,500 frames) |
| `cadence` | Synthetic scroll paced at 30 fps with ExpectedFrameRate 60 vs 30 | 15 s each |
| `surface` | Pan capture three ways: encode the SCK buffer directly, lock it first, or copy it into an own buffer first | 15 s each |

How things were measured:

- All times come from `mach_absolute_time`. Encode latency runs from just before `VTCompressionSessionEncodeFrame` to the start of its output handler. Decode latency runs from just before `VTDecompressionSessionDecodeFrame` (asynchronous flag) to its output handler.
- The receiver is written the way the phone will work. It copies the encoder's output bytes (AVCC) into a fresh block buffer and takes parameter sets from the encoder's format description on each keyframe only. It builds its own format description from those bytes alone with `CMVideoFormatDescriptionCreateFrom{H264,HEVC}ParameterSets` and decodes on its own serial queue. Every decode in every scenario went through that path.
- Pipeline origin for captured frames is `SCStreamFrameInfo.displayTime`, which turned out to equal the sample PTS. The SCStream callback time is reported alongside it, for the reason in Gotcha 2.
- A region change counts as arrived when a complete frame's `SCStreamFrameInfo.screenRect` equals the requested `sourceRect` (within 1.5 pt).
- PSNR was computed against the regenerated synthetic source on every 15th decoded frame, in memory only.
- Permission prompts were watched for by diffing the on-screen window list (owner, layer and size only) before and after each run, and by reading the process's unified log.

## Raw numbers

### 1. Capture (ScreenCaptureKit)

SCStreamConfiguration: 1920x1080, `minimumFrameInterval` 1/60, `420v`, `queueDepth` 3, cursor shown, colour matrix 709. Frames arrive as IOSurface-backed 1920x1080 `420v` buffers tagged BT.709 (primaries, transfer and matrix), plus the TV's ICC colour space.

| Run | Wall s | Complete | Idle | Complete fps | Callbacks/s | Interval between complete frames p50 / p95 / max ms |
|---|---|---|---|---|---|---|
| static, H.264 encoding | 20.8 | 384 | 184 | 18.4 | 27.3 | 33.6 / 169.5 / 281.1 |
| static, HEVC encoding | 20.2 | 605 | 0 | 30.0 | 30.0 | 33.3 / 35.2 / 43.5 |
| zoom 2 Hz, H.264 | 25.1 | 548 | 204 | 21.9 | 30.0 | 33.3 / 100.7 / 529.2 |
| pan 29 Hz, H.264 | 20.0 | 584 | about 16 | 29.2 | 30.0 | 33.4 / 35.9 / 70.3 |
| pan 29 Hz, HEVC | 20.0 | 588 | about 13 | 29.4 | 30.0 | 33.4 / 36.1 / 70.1 |

- `startCapture()` returned in 34 to 64 ms and `stopCapture()` in 2 to 13 ms. No `didStopWithError` in any run.
- Idle frames carry no image buffer and no rect attachments. Statuses `blank`, `suspended`, `started` and `stopped` never appeared.
- `displayTime` equals the sample PTS (difference 0.00 ms in every frame). The callback arrives **p50 26 to 27 ms before** that time (range 13 to 30 ms before).
- Frame attachments: full display gives `contentScale` 0.5 and `scaleFactor` 2.0. A 960x540 pt region gives `contentScale` 1.0, which means the region is captured at native 2x pixels, 1:1 into the 1920x1080 output.
- Sharpness (mean absolute luma gradient, first frame):

| Source | automatic | best | nominal |
|---|---|---|---|
| Full display 1920x1080 pt into 1920x1080 px | 5.03 | 7.80 | 7.79 |
| Region 960x540 pt into 1920x1080 px | 4.34 | 4.34 | 4.34 |

For zoom regions the setting does not matter (identical pixels). For full screen, `.best` and `.nominal` keep about 55% more high-frequency detail than the default `.automatic`. Whether that reads as crisper text or as aliasing needs a look on the phone.

### 2. Encoder setup and profiles (H.264 and HEVC, 1920x1080)

| Configuration | Encoder ID | Profile emitted (parsed from SPS) | Parameter sets | Per-frame latency p50, one frame at a time |
|---|---|---|---|---|
| H.264 LLRC High_AutoLevel | `h264.rtvc` | High (100), level 4.2 | SPS 21 B, PPS 4 B | 6.6 ms |
| H.264 LLRC Main_AutoLevel | `h264.rtvc` | Main (77), level 4.2 | SPS 20 B, PPS 4 B | 7.8 ms |
| H.264 LLRC ConstrainedHigh_AutoLevel | `h264.rtvc` | Constrained High (100, flags 0x0C) | 21 B, 4 B | 7.8 ms |
| H.264 LLRC ConstrainedBaseline_AutoLevel | `h264.rtvc` | Constrained Baseline (66, flags 0xC0) | 20 B, 4 B | 7.7 ms |
| H.264 LLRC Baseline_AutoLevel | `h264.rtvc` | Baseline (66) | 20 B, 4 B | 7.8 ms |
| H.264 non-LLRC High | `ave.avc` | High (100), level 4.2 | SPS 12 B, PPS 4 B | 5.3 ms |
| HEVC LLRC Main_AutoLevel | `hevc.rtvc` | Main, Main tier, level 4.1, 2 sub-layers | VPS 26 B, SPS 48 B, PPS 7 B | 8.2 ms |
| HEVC non-LLRC Main | `ave.hevc` | Main, level 4.1, 1 sub-layer | VPS 24 B, SPS 37 B, PPS 7 B | 5.4 ms |
| H.264 / HEVC LLRC + RequireHardwareAcceleratedVideoEncoder | `rtvc` | as above | as above | 7.8 / 8.2 ms |
| H.264 / HEVC LLRC + EnableHardwareAcceleratedVideoEncoder=false | none | session create fails -12902 | | |

All encoder property sets returned ok, except `PrioritizeEncodingSpeedOverQuality`, which returned -12900 under LLRC. Readback on the LLRC sessions: RealTime 1, AllowFrameReordering 0, AverageBitRate 8000000, MaxKeyFrameInterval 36000, BaseLayerFrameRateFraction -1 (temporal layering off), `MaxFrameDelayCount` and `UsingHardwareAcceleratedVideoEncoder` unsupported. macOS 26 `SupportedPresetDictionaries` offers only `VideoConferencing`: AverageBitRate 11118750, RealTime 1, EnableLTR 1 for H.264 and 0 for HEVC.

(One-at-a-time latency includes a `CompleteFrames` call per frame. Use the streaming numbers below for real latency.)

### 3. Synthetic motion, 1920x1080 at 60 fps, 1,500 frames per row

Keyframe forced every 300 frames; no other keyframes occurred.

| Content, codec | Encode p50 / p95 / max ms | Keyframe kB p50 (max) | P-frame kB p50 / p95 / max | Avg Mbps | Decode p50 / p95 ms | Frame ready to decoded p50 / p95 ms | Luma PSNR p50 (min) dB |
|---|---|---|---|---|---|---|---|
| gradient, H.264 LLRC High | 6.41 / 6.96 / 62.7 | 6.1 (6.5) | 14.8 / 20.5 / 24.6 | 7.14 | 1.54 / 1.89 | 8.07 / 8.96 | 61.9 (54.4) |
| gradient, HEVC LLRC Main | 6.98 / 9.12 / 35.6 | 6.5 (6.6) | 11.9 / 17.6 / 24.1 | 6.20 | 1.14 / 1.54 | 8.31 / 10.42 | 56.2 (52.9) |
| scroll, H.264 LLRC High | 6.80 / 9.50 / 29.4 | 270.8 (280.9) | 9.2 / 15.7 / 60.4 | 4.84 | 1.20 / 1.55 | 8.24 / 11.06 | 50.5 (35.8) |
| scroll, HEVC LLRC Main | 6.87 / 7.76 / 40.1 | 278.7 (289.6) | 7.3 / 12.3 / 22.1 | 3.85 | 1.11 / 1.46 | 8.10 / 9.44 | 54.6 (36.6) |
| scroll, H.264 High without LLRC | 9.56 / 11.07 / 25.0 | 683.6 (740.3) | 11.0 / 17.7 / 45.7 | 6.02 | 1.21 / 1.81 | 10.83 / 12.95 | 55.7 (41.3) |
| scroll, either codec + PrioritizeEncodingSpeedOverQuality | identical to the row without it: the property is rejected and the output is byte-identical | | | | | | |

Cadence check (scroll, paced at 30 fps, 450 frames): H.264 LLRC encode p50 6.35 ms (ExpectedFrameRate 60) vs 6.73 ms (30). HEVC 7.02 vs 7.31 ms. H.264 without LLRC 10.06 ms. ExpectedFrameRate made no material difference. With ExpectedFrameRate 30, keyframes came out about 30% larger (H.264 363 vs 281 kB, HEVC 377 vs 290 kB), since the per-frame budget doubles.

Encoder output to decoder output (queue hop, sample-buffer build, decode) was p50 1.2 to 1.6 ms, p95 1.6 to 2.0 ms. Process CPU over these runs was 7 to 10% of one core, including the synthetic fill and PSNR. The encoder itself runs out of process (Gotcha 13).

### 4. Captured screen through encoder and decoder (the full Mac-side pipeline)

| Run | Codec | Encode p50 / p95 / max ms | Keyframe kB | P-frame kB p50 / p95 / max | Avg Mbps | Decode p50 / p95 ms | Callback to encoded p50 / p95 ms | Callback to decoded p50 / p95 ms | displayTime to decoded p50 / p95 ms |
|---|---|---|---|---|---|---|---|---|---|
| static | H.264 | 9.96 / 10.93 / 35.6 | 78.9 | 1.6 / 9.1 / 112.9 | 0.50 | 0.82 / 1.42 | 9.99 / 11.04 | 10.96 / 12.56 | -16.5 / -4.5 |
| static | HEVC | 10.35 / 11.33 / 23.2 | 53.8 | 1.7 / 23.5 / 77.1 | 1.45 | 0.74 / 1.38 | 10.39 / 11.43 | 11.17 / 12.97 | -16.1 / -13.7 |
| zoom 2 Hz | H.264 | 7.62 / 10.27 / 32.5 | 59.1 | 2.3 / 82.6 / 289.6 | 2.85 | 0.84 / 2.28 | 7.66 / 10.36 | 8.64 / 12.20 | -19.1 / -11.4 |
| zoom 2 Hz, key on change | H.264 | 9.79 / 11.59 / 37.1 | 50 keys, p50 57.9, max 62.8 | 3.3 / 32.9 / 35.8 | 2.10 | 1.13 / 1.81 | 9.86 / 11.67 | 11.17 / 13.14 | -12.4 / -8.5 |
| zoom 2 Hz | HEVC | 10.12 / 11.94 / 27.3 | 61.4 | 1.0 / 53.2 / 149.1 | 1.68 | 0.79 / 1.43 | 10.18 / 12.00 | 11.17 / 13.20 | -12.0 / -8.0 |
| zoom 2 Hz, key on change | HEVC | 8.20 / 11.07 / 25.8 | 50 keys, p50 51.4, max 64.5 | 1.6 / 27.1 / 36.5 | 1.47 | 0.98 / 1.49 | 8.27 / 11.15 | 9.47 / 12.46 | -18.0 / -12.2 |
| pan 29 Hz | H.264 | 10.19 / 10.63 / 35.0 | 53.7 | 2.3 / 12.8 / 21.5 | 0.95 | 0.68 / 0.80 | 10.21 / 10.65 | 10.94 / 11.37 | -14.9 / -12.5 |
| pan 29 Hz | HEVC | 10.55 / 10.93 / 24.6 | 49.5 | 1.1 / 5.6 / 52.3 | 0.46 | 0.63 / 0.71 | 10.57 / 10.96 | 11.24 / 11.67 | -14.5 / -12.1 |

- Every run: 0 encode errors, 0 dropped frames, 0 decode errors, 0 unrequested keyframes, 0 parameter-set changes, one decoder session, all output 1920x1080. Process CPU 1.8 to 2.8% of one core.
- Captured frames encode in about 10 ms vs 6.5 ms for synthetic ones. The SCK surface is not finished when the callback fires: locking it waited p50 2.3 ms (max 3.6 ms). With the lock or a copy done first, encode took 7.8 to 8.0 ms, but callback to encoded stayed 10.2 to 10.4 ms in all three variants. About 10 ms from callback to encoded is the floor here, and copying buys nothing.

### 5. Live region change (zoom)

| Run | Updates | `updateConfiguration` call to completion p50 / p95 / max ms | Call to first frame with new rect p50 / p95 / max ms | Completion to that frame p50 / p95 ms | Old-rect frames after the call | Errors |
|---|---|---|---|---|---|---|
| zoom 2 Hz H.264 | 49 | 57.8 / 67.4 / 68.9 | 71.4 / 103.3 / 106.4 | 27.1 / 38.2 | 0 to 3 per change | 0 |
| zoom 2 Hz H.264, key on change | 49 | 51.0 / 62.6 / 73.0 | 80.5 / 92.7 / 102.0 | 27.8 / 36.5 | 0 to 3 | 0 |
| zoom 2 Hz HEVC | 49 | 61.6 / 65.0 / 66.1 | 90.5 / 99.0 / 99.9 | 31.3 / 35.5 | 0 to 3 | 0 |
| zoom 2 Hz HEVC, key on change | 49 | 57.8 / 63.0 / 63.3 | 86.8 / 91.7 / 101.0 | 27.5 / 37.7 | 0 to 3 | 0 |
| pan H.264 (28.7 updates/s) | 575 | 30.6 / 38.4 / 56.4 | 50.6 / 67.7 / 82.3 | 19.5 / 31.3 | (overlapping) | 0; 3 never rendered |
| pan HEVC (28.9 updates/s) | 578 | 31.3 / 37.4 / 47.8 | 51.0 / 67.5 / 82.8 | 19.6 / 31.2 | (overlapping) | 0; 2 never rendered |

- Every region change produced a fresh complete frame, even with nothing moving on screen.
- No stall: the longest gap between complete frames during pan was 70 ms, which is two display frames at 30 Hz.
- The encoder session simply continued. The output size stays 1920x1080, the parameter sets never changed, and the decoder accepted every frame.
- Without a forced keyframe, the first frame of a new region was p50 128 kB, p95 237 kB, max 290 kB for H.264, and p50 70 kB, max 149 kB for HEVC. Those are P-frames larger than a keyframe of the same screen (50 to 92 kB).

### 6. Parameter sets and late join (synthetic scroll, 120 frames, keyframes at 0 and 60)

| Receiver | H.264 | HEVC |
|---|---|---|
| Format description built from parameter sets alone | ok (status 0), 1920x1080 | ok, 1920x1080 |
| Starts at keyframe 60 with its parameter sets only | 60 decoded, 0 errors | 60 decoded, 0 errors |
| Starts at P-frame 30, drops frames until a keyframe | skipped 30, then 60 decoded | same |
| Starts at P-frame 30 and decodes anyway | 30 errors -12909 (`kVTVideoDecoderBadDataErr`), recovers at keyframe 60 | 30 errors -17694 (`kVTVideoDecoderReferenceMissingErr`), recovers at 60 |
| NAL units inside samples | keyframe: one IDR slice (type 5); P: type 1. No SPS, PPS or SEI in band | keyframe: IDR_N_LP (type 20); P: TRAIL_R (type 1) |
| Colour in the stream without session colour properties | none (pixel-buffer 709 attachments are not carried) | none |
| Colour with session ColorPrimaries, TransferFunction and YCbCrMatrix set to 709 | ITU_R_709_2 for all three, present in the rebuilt format description | same |

## Settings that worked

Capture:

```swift
let c = SCStreamConfiguration()
c.width = 1920; c.height = 1080                       // fixed for the whole session, zoom included
c.minimumFrameInterval = CMTime(value: 1, timescale: 60)
c.pixelFormat = kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange   // '420v'
c.queueDepth = 3
c.showsCursor = true
c.colorMatrix = kCVImageBufferYCbCrMatrix_ITU_R_709_2
// zoom: c.sourceRect = CGRect(x:, y:, width: 960, height: 540)  (points, display coordinates)
let stream = SCStream(filter: SCContentFilter(display: display, excludingWindows: []), configuration: c, delegate: self)
try stream.addStreamOutput(self, type: .screen, sampleHandlerQueue: queue)
try await stream.startCapture()
try await stream.updateConfiguration(newConfigWithNewSourceRect)   // live zoom, same stream
```

Encoder (same for both codecs, codec type and profile swapped):

```swift
let spec: [CFString: Any] = [
    kVTVideoEncoderSpecification_EnableLowLatencyRateControl: true,
    kVTVideoEncoderSpecification_RequireHardwareAcceleratedVideoEncoder: true]   // session creation fails without a hardware encoder
VTCompressionSessionCreate(allocator: nil, width: 1920, height: 1080,
    codecType: kCMVideoCodecType_HEVC,              // or kCMVideoCodecType_H264
    encoderSpecification: spec as CFDictionary,
    imageBufferAttributes: [kCVPixelBufferPixelFormatTypeKey: kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange,
                            kCVPixelBufferWidthKey: 1920, kCVPixelBufferHeightKey: 1080,
                            kCVPixelBufferIOSurfacePropertiesKey: [:]] as CFDictionary,
    compressedDataAllocator: nil, outputCallback: nil, refcon: nil, compressionSessionOut: &session)
VTSessionSetProperty(s, key: kVTCompressionPropertyKey_RealTime, value: kCFBooleanTrue)
VTSessionSetProperty(s, key: kVTCompressionPropertyKey_AllowFrameReordering, value: kCFBooleanFalse)
VTSessionSetProperty(s, key: kVTCompressionPropertyKey_ProfileLevel, value: kVTProfileLevel_HEVC_Main_AutoLevel)
                                                   // H.264: kVTProfileLevel_H264_High_AutoLevel
VTSessionSetProperty(s, key: kVTCompressionPropertyKey_AverageBitRate, value: 8_000_000 as CFNumber)
VTSessionSetProperty(s, key: kVTCompressionPropertyKey_ExpectedFrameRate, value: 60 as CFNumber)
VTSessionSetProperty(s, key: kVTCompressionPropertyKey_MaxKeyFrameInterval, value: 36_000 as CFNumber)
VTSessionSetProperty(s, key: kVTCompressionPropertyKey_MaxKeyFrameIntervalDuration, value: 600 as CFNumber)
VTSessionSetProperty(s, key: kVTCompressionPropertyKey_ColorPrimaries, value: kCVImageBufferColorPrimaries_ITU_R_709_2)
VTSessionSetProperty(s, key: kVTCompressionPropertyKey_TransferFunction, value: kCVImageBufferTransferFunction_ITU_R_709_2)
VTSessionSetProperty(s, key: kVTCompressionPropertyKey_YCbCrMatrix, value: kCVImageBufferYCbCrMatrix_ITU_R_709_2)
VTCompressionSessionPrepareToEncodeFrames(s)
// per frame; keyframe on demand:
let props = forceKey ? [kVTEncodeFrameOptionKey_ForceKeyFrame: true] as CFDictionary : nil
VTCompressionSessionEncodeFrame(s, imageBuffer: sckPixelBuffer, presentationTimeStamp: sample.presentationTimeStamp,
                                duration: .invalid, frameProperties: props, infoFlagsOut: nil) { status, flags, sb in ... }
// keyframe = sample attachment kCMSampleAttachmentKey_NotSync absent;
// parameter sets: CMVideoFormatDescriptionGet{H264,HEVC}ParameterSetAtIndex on CMSampleBufferGetFormatDescription(sb)
```

Receiver (the phone's path, run here on the Mac):

```swift
// on a keyframe: build the format description from the raw parameter sets
CMVideoFormatDescriptionCreateFromHEVCParameterSets(allocator: kCFAllocatorDefault, parameterSetCount: 3,
    parameterSetPointers: ptrs, parameterSetSizes: sizes, nalUnitHeaderLength: 4, extensions: nil, formatDescriptionOut: &fd)
// (H.264: CMVideoFormatDescriptionCreateFromH264ParameterSets, count 2, nalUnitHeaderLength 4)
// if the session exists and VTDecompressionSessionCanAcceptFormatDescription(session, formatDescription: fd), keep it
VTDecompressionSessionCreate(allocator: nil, formatDescription: fd,
    decoderSpecification: [kVTVideoDecoderSpecification_EnableHardwareAcceleratedVideoDecoder: true] as CFDictionary,  // macOS only
    imageBufferAttributes: [kCVPixelBufferPixelFormatTypeKey: kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange,
                            kCVPixelBufferIOSurfacePropertiesKey: [:]] as CFDictionary,
    outputCallback: nil, decompressionSessionOut: &session)
VTSessionSetProperty(session, key: kVTDecompressionPropertyKey_RealTime, value: kCFBooleanTrue)
// per frame: CMBlockBuffer holding the received AVCC bytes -> CMSampleBufferCreateReady(... fd, timing with PTS ...)
// set kCMSampleAttachmentKey_NotSync on P-frames; then
VTDecompressionSessionDecodeFrame(session, sampleBuffer: sb, flags: [._EnableAsynchronousDecompression], infoFlagsOut: nil) { status, _, image, _, _ in ... }
```

## Gotchas

1. **The display sets the frame rate ceiling.** The TV is in a 3840x2160 at 30 Hz mode, so ScreenCaptureKit never delivered more than 30 fps, whatever `minimumFrameInterval` asked for. The 60 fps path was only verified on the encoder and decoder (synthetic frames).
2. **`displayTime` and PTS are in the future.** Both equal the vsync the frame is scheduled for, about 26 ms after the callback at 30 Hz. "Capture to encoded" measured from them comes out negative (decode finishes about 15 ms before the Mac shows the frame). For end-to-end latency on the phone, send the PTS (host clock) with each frame and compare against the phone's display time through the clock offset. That gives true "Mac glass to phone glass" latency.
3. **`UsingHardwareAcceleratedVideoEncoder` cannot confirm hardware in low-latency mode** (it returns -12900). Use `RequireHardwareAcceleratedVideoEncoder` in the encoder specification: session creation then fails if no hardware encoder is available. Low-latency mode has no software encoder at all: forcing software fails with -12902, and the log says "Low latency RC mode requires hardware encoder".
4. **Low-latency mode is a different encoder (`rtvc`) with a smaller property set.** `PrioritizeEncodingSpeedOverQuality` and `MaxFrameDelayCount` return -12900, even though the SDK header recommends the first for low latency. Setting it changed nothing (byte-identical output). `DataRateLimits`, `MaxAllowedFrameQP`, `ReferenceBufferCount`, `EnableLTR` and `BaseLayerFrameRateFraction` are supported but were not exercised.
5. **The HEVC low-latency encoder advertises H.264 profile strings** in its supported-property dictionary. This looks like an OS metadata bug. Setting `HEVC_Main_AutoLevel` still works and reads back correctly.
6. **No keyframes unless asked.** Across about 17,700 frames from the low-latency encoders there were 0 unrequested keyframes (infinite GOP), and every forced keyframe was honoured. A lost frame therefore never heals by itself: the phone must ask.
7. **Parameter sets never travel in band.** Samples hold only slice NAL units with 4-byte lengths, so the sender must ship SPS/PPS (and VPS) next to every keyframe. They never changed within a session, including across zoom changes.
8. **Colour tags are dropped unless set on the session.** SCK buffers carry BT.709 attachments, but the stream only describes colour when `ColorPrimaries`, `TransferFunction` and `YCbCrMatrix` are set on the compression session. Then a format description rebuilt from parameter sets alone carries them too.
9. **The SCK surface is still being written when the callback runs.** Locking it waits about 2.3 ms, and the encoder waits the same way. This is why captured frames take about 10 ms to encode against 6.5 ms for synthetic ones. Copying does not help.
10. **A zoom jump makes the next P-frame huge** (up to 290 kB, more than a keyframe). Forcing a keyframe at the jump caps it near 60 kB and also lowered the run's average bitrate (2.10 vs 2.85 Mbps for H.264).
11. **`updateConfiguration` takes one to two display frames.** It completes in about 31 ms when frames are flowing and 52 to 62 ms after idle periods. The new region's first frame lands 1 to 3 frames after the call. At about 29 updates/s, roughly 0.4% of updates were superseded before they rendered, which is harmless for pointer following. Each frame's `screenRect` attachment says exactly which region it shows.
12. **Temporal layering is off by default.** The HEVC SPS declares 2 sub-layers, but `BaseLayerFrameRateFraction` reads -1 and every frame is marked as a reference. So there are no droppable frames for congestion unless that property is turned on (not tested).
13. **Process CPU says nothing about hardware.** Encoding runs out of process (`com.apple.coremedia.videoencoder` XPC), so even the software H.264 encoder showed only 0.3 ms per frame of CPU in our process.
14. **Swift 6.** The build has no warnings, and a strict typecheck passes even with every `@preconcurrency` removed. Two things needed care. `VTSessionCopyProperty(..., valueOut: &optionalObject)` warns; wrap it in `withUnsafeMutablePointer`. The VideoToolbox output handlers are `@Sendable`, and `CMSampleBuffer`/`CVPixelBuffer` had to be boxed to cross queues.
15. **Log noise that is not ours.** ScreenCaptureKit loads ReplayKit and camera (CMIO) plug-ins and logs errors plus an `AVCaptureDeviceTypeExternal is deprecated` warning from inside the framework. A command-line binary also logs App Intents registration errors. None of it affected capture. `SCStreamConfiguration.colorMatrix` docs point at CGDisplayStream constants (`CGDisplayStreamCreate` is obsolete since macOS 15); the CoreVideo constant with the same string value works.
16. **Permissions.** No prompt appeared. The shell's Screen Recording grant covered the binary, and the log shows silent `TCCAccessRequest` calls. The only windows that appeared were small system indicators (two 29x28 at the top layer, one 42 to 48 x 30 at the status-bar layer, owned by Control Center at least once, most likely the recording indicator). Ferry Host launched normally (not from a shell) needs its own grant (PRD HOST-2).

## Recommendation for the production pipeline

**Codec.** Default to **HEVC Main with low-latency rate control**. On the Mac it encodes as fast as H.264 (p50 6.9 vs 6.8 ms under motion) and decodes as fast. Against H.264 it needs 20% fewer bits on text scrolling for 4 dB more PSNR, keeps its worst P-frame at 22 kB (H.264: 60 kB), and uses 30 to 50% fewer bits on the real screen (pan 0.46 vs 0.95 Mbps, zoom 1.68 vs 2.85 Mbps). Keep **H.264 High** with the same settings as the fallback; it is the same code path with a different codec type and profile string. Confirm the choice with decode latency measured on the iPhone, which this spike did not cover. Avoid the encoder without LLRC: it is about 3 ms slower per frame and its keyframes reach 740 to 811 kB.

**Encoder settings.** Use the block above: LLRC on, hardware required, RealTime on, frame reordering off, 8 Mbps average, MaxKeyFrameInterval 36000 / 600 s, and BT.709 colour properties on the session. Set ExpectedFrameRate to the display's refresh rate (it made no measurable difference, but it is the honest value). Leave `PrioritizeEncodingSpeedOverQuality` unset. Consider `DataRateLimits` as a hard cap per window (supported under LLRC) once the network spike shows what Wi-Fi can carry; it was not measured here. The current average bitrate is a soft limit: real screen content used 0.5 to 2.9 Mbps, and single frames still reached 290 kB without a zoom keyframe.

**Keyframe policy.** Force a keyframe on:
- the first frame;
- every phone request (decoder error, missing frame, reconnect);
- every zoom jump, meaning any region change larger than one pan step, entering or leaving zoom, and any change of zoom level.

Send no periodic keyframes; the encoder sends none of its own. Ship the parameter sets with every keyframe. On the phone, drop P-frames until a keyframe arrives (otherwise the decoder returns -12909 or -17694), then rebuild the format description from the parameter sets and keep the decoder session whenever `CanAcceptFormatDescription` says yes.

**Zoom.**
- Use one `SCStream` for the session with output size fixed at 1920x1080, and change only `sourceRect` through `updateConfiguration`. Never recreate the stream or the encoder for zoom.
- Serialise the updates: await each call and coalesce pointer moves to the latest rect. That gives about 29 updates/s at 30 Hz, with the new region on screen about 51 ms (p95 68 ms) after the call.
- A 960x540 pt region at 2x is native 1:1 pixels (`contentScale` 1.0), so zoomed text is sharp without changing `captureResolution`.
- Tag every frame with its `screenRect` and send it with the frame, so the phone maps touches to the region the frame actually shows. That matters for the 1 to 3 frames of the old region that still arrive after a change.

**Capture.**
- `minimumFrameInterval` 1/60 is the right request: delivery follows content changes and the display refresh.
- Skip idle frames (no pixels) and encode only complete ones; a static screen then costs almost nothing (0.5 Mbps, 2% of one core).
- `queueDepth` 3 caused no visible loss: complete-frame intervals held at 33 ms during motion.
- Compare `captureResolution` `.best` with the default on the phone for full-screen text before choosing (5.0 vs 7.8 on the detail metric).

**Latency budget.** On the Mac, the SCStream callback to an encoded frame ready to send is about 10 ms (p95 11 ms), and decoding adds 1 ms. Measured from the frame's own display time, encoding finishes about 16 ms early. Against the PRD target of capture-to-phone-display p50 ≤ 80 ms at 30 fps, nearly the whole budget is left for the network, the phone's decode and its display.

## Not covered here

- Decode and display on the iPhone (`AVSampleBufferDisplayLayer`), and Wi-Fi transport and loss. These are the next parts of spike (a).
- Capture at 60 Hz: no 60 Hz display was active. Open the lid as a second display to test it, and multi-display at the same time.
- `DataRateLimits`, temporal layers (`BaseLayerFrameRateFraction`), long-term references and HDR.
- A truly motion-free screen: an animated overlay was present throughout.

## How to rerun

```sh
spikes/screen/build.sh
spikes/screen/build/screenspike info|profiles|params|probe|sharp|static|zoom|zoom2|pan|synth|cadence|surface
```

Each run prints numbers and writes them to `spikes/screen/build/logs/<mode>-<time>.txt`. Capture modes need Screen Recording permission for whatever launches the binary. Log files used for this report: `info`, `profiles` (19:13), `params` (19:28), `probe` (19:15), `sharp`, `static`, `zoom`, `zoom2`, `pan` (19:22; the 19:17 pan log used a region matcher that was too strict for continuous updates, though its encoder numbers are valid), `synth`, `cadence`, `surface`, all 2026-10-10 UTC.
