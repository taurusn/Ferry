# Ferry Probe

A small macOS test app, never shipped. It is the independent witness for Ferry: it records the
keyboard, mouse, scroll and text input that really reaches a real AppKit app, so automated tests
can check what Ferry Host injected by reading one log file.

Probe only receives input. It posts nothing and needs no privacy permissions.

## Build and run

```sh
FerryProbe/build.sh            # swiftc, Swift 6 mode, complete concurrency checking; prints the app path
FerryProbe/run.sh              # stops a running copy, launches, waits for "ready", prints the ready line
swift FerryProbe/probectl.swift focus:text
swift FerryProbe/selfcheck.swift   # guarded injection test, see "Self-check results"
```

- `build.sh` writes `build/FerryProbe.app` (bundle id `com.hatim.ferry.probe`, `LSUIElement` false,
  `NSHighResolutionCapable` true, minimum macOS 26.0, ad-hoc signed). `CONFIG=release` builds with `-O`.
  Compiler output goes to `build/logs/build.log`; the module cache to `build/FerryProbe.obj`.
- `run.sh` passes `--run-id <id>` and waits for the `ready` line carrying that id, so it never mistakes
  an old run for a new one. Timeout 20 s (`PROBE_READY_TIMEOUT`). Exit 0 ready, 1 timeout.
- At launch Probe calls `NSApp.activate()`. If that is refused (cooperative activation refuses an app
  started from a shell that is not frontmost), it asks LaunchServices once, as `open` would. The
  `launch_activate` line records the outcome. Pass `--no-activate` to skip this.

## Window and areas

One window titled "Ferry Probe". Its frame (title bar included) has its top-left at (40, 60) points
from the top-left of the main display and measures 1200 x 780. It is neither resizable nor movable.
On macOS 26.5 the title bar is 32 pt, so the content is 1200 x 748 at (40, 92).

Positions measured at launch on the 1920 x 1080 display, in CG coordinates (origin top-left of the
main display, y down). The `layout` lines in the log are the source of truth.

| # | Area | What it is | Frame (x, y, w, h) | Center |
|---|---|---|---|---|
| 1 | `text` | NSTextView in a scroll view | 62, 134, 562, 290 | 343, 279 |
| 2 | `web` | WKWebView with an inline page | 656, 134, 562, 290 | 937, 279 |
|   |  | `input#input` | 658, 155, 358, 30 | 837, 170 |
|   |  | `textarea#textarea` | 658, 208, 358, 66 | 837, 241 |
|   |  | `div#editable` (contenteditable) | 658, 297, 358, 66 | 837, 330 |
|   |  | `div#wheelpad` (scrollable) | 1026, 155, 190, 267 | 1121, 288.5 |
| 3 | `clicks` | 4 x 3 targets, 120 x 60 each, 12 pt gaps | 64, 482, 516, 204 | 322, 584 |
| 4 | `scroll` | NSScrollView over a 4000 x 4000 grid | 614, 476, 280, 320 | 754, 636 |
| 5 | `keys` | focusable key-hold view | 926, 476, 292, 134 | 1072, 543 |
| 6 | `game` | GCMouse reader (display only) | 926, 662, 292, 134 | 1072, 729 |

Click targets are named `r<row>c<col>`, row 1 at the top. Their centers are at x = 124, 256, 388, 520
and y = 512 (row 1), 584 (row 2), 656 (row 3).

What each area does:

1. **Text.** Every key event while the text view has focus (see "How key events are logged"),
   `insertText` with its replacement range, `setMarkedText` and `unmarkText` (input method
   composition), `doCommand` selectors (`insertNewline:`, `deleteBackward:`, arrows) and the full text
   after every change, capped at 2000 characters. Smart quotes, dashes, text replacement, spelling,
   autocorrection, completion, inline predictions and Writing Tools are all off, so the text is what
   arrived. An Edit menu gives Cmd+Z/X/C/V/A their normal effect.
2. **Web.** The page logs `keydown`, `keyup`, `beforeinput`, `input`, `compositionstart/update/end`,
   `focusin/focusout`, `wheel`, `pointerdown/up/move`, `click`, `dblclick`, `auxclick` and `contextmenu`
   (the menu is suppressed) and posts each as JSON to a `WKScriptMessageHandler`. Native key events
   that reach the web view are also logged, as `native_keyDown` and so on. The DOM has no wheel phase, so
   the page guesses: more than 300 ms since the last wheel event starts a gesture (`phase: "began"`),
   later events are `"changed"`, and after 300 ms of quiet it logs a synthetic `wheel_end` (`guess: true`).
   `pointermove` is limited to 30 per second; `skipped` counts the moves dropped in between, and the last
   move of a burst is always logged (`trailing: true`).
3. **Clicks.** Left, right and other buttons, down and up, with button number, `clickCount`, location in
   the window, on screen in both conventions and inside the target, modifier flags, pressure and the raw
   CG click state. Drags are logged at most 30 times a second: `deltaX`/`deltaY` are summed since the
   previous logged drag and `skipped` counts the drags folded in. A press in the gaps logs with
   `"target": null` and focuses the area (its key events then log under `clicks`).
4. **Scroll.** Every `scrollWheel`: `scrollingDeltaX/Y`, line `deltaX/Y`, `hasPreciseScrollingDeltas`,
   `phase`, `momentumPhase`, `isDirectionInvertedFromDevice`, the content offset before and after AppKit
   handled it, and the raw CG scroll fields. `offset_settled` follows 250 ms after the content stops
   moving, because NSScrollView applies precise and smooth scrolling after the event returns.
5. **Keys.** While focused, every keyDown, keyUp and flagsChanged is logged and swallowed, so no
   shortcut acts (Cmd+Q does not quit here). Key-ups carry `held_s` and `repeats`; repeat key-downs carry
   `repeat_index`. The view shows what is held.
6. **Game mouse.** `GCMouse.mice()` plus `GCMouseDidConnect` / `GCMouseDidDisconnect`. Logs whether any
   GCMouse exists, `mouseMovedHandler` deltas (summed per mouse and flushed 30 times a second), button
   presses and scroll.

## Log

`build/logs/probe.jsonl`, next to the app. Probe truncates it at launch. Each event is one JSON object
on one line, written with a single `write(2)` on an `O_APPEND` descriptor, so a reader never sees half a
line and nothing waits in a buffer.

Every line starts with the same four keys, in this order:

| Key | Type | Meaning |
|---|---|---|
| `t` | number | Seconds from `CACurrentMediaTime()` when the line was written (mach_absolute_time). Every process on the Mac reads the same clock, so a test can compare `t` with its own `CACurrentMediaTime()`. |
| `wall` | string | ISO 8601 UTC with milliseconds, e.g. `2026-10-10T19:24:20.444Z` |
| `area` | string | `text`, `web`, `clicks`, `scroll`, `keys`, `game` or `app` |
| `type` | string | the event type, listed below |

Shared fields on native events:

| Key | Type | Meaning |
|---|---|---|
| `ts` | number | `NSEvent.timestamp`, the event's own time on the same clock as `t`. In the self-check, `t - ts` was 0.8 to 34 ms. |
| `src` | object | `{"pid", "state_id", "user_data"}` from the CGEvent source fields. Hardware input logs pid 0, state_id 1, user_data 0. An injecting process logs its own pid and whatever it put in `eventSourceUserData`, so Ferry Host can tag its events. |
| `modifierFlags` | array | names: `capsLock`, `shift`, `control`, `option`, `command`, `numericPad`, `help`, `function` |
| `modifierFlags_raw` | int | `NSEvent.ModifierFlags.rawValue`, device-specific bits included |
| points | object | `{"x", "y"}` |
| rects | object | `{"x", "y", "w", "h"}`. `*_cg` is top-left origin with y down (CGEvent). `*_appkit` is bottom-left origin with y up, rect origin at its bottom-left corner. For a rect, `y_cg = 1080 - y_appkit - h` on this display. |
| ranges | object | `{"location", "length"}`, location `null` for NSNotFound |

Strings are UTF-8. Control characters are escaped. Function keys arrive as private-use characters
(the down arrow is U+F701), which most terminals show as nothing.

### How key events are logged

One app-wide local event monitor sees every keyDown, keyUp and flagsChanged before AppKit dispatches
it, including Command shortcuts and the key-ups AppKit never sends to views while Command is held. Each
event is logged under the area that has keyboard focus: `text`, `keys`, `clicks`, `web` (as
`native_keyDown` / `native_keyUp` / `native_flagsChanged`), or `app` with a `responder` field otherwise.
Only the Keys area swallows them. Hold tracking spans all areas:

- keyDown, first press: no extra field, or `already_down: true` if no key-up was seen since the last down
- keyDown with `isARepeat`: `repeat_index`, `since_down_s` (or `unmatched: true`)
- keyUp: `held_s`, `repeats` (or `unmatched: true`)
- flagsChanged: `key` (`shift`, `rightShift`, `control`, `rightControl`, `option`, `rightOption`,
  `command`, `rightCommand`, `function`, `capsLock`), `pressed`, and on release `held_s`. Caps Lock
  logs `capsLockOn` with `pressed: null`. Pressed comes from the device-specific flag bits when the
  event has any, otherwise from the generic flag.

### Event reference

Examples marked "captured" are real lines from this Mac, from hardware (a person using the built-in
trackpad) or from the self-check. Lines marked "constructed" show the exact shape the code writes for
input that has not been produced here yet; their values are illustrative.

#### app

`launch`: run_id (string|null), pid, bundle_id, os, log. Captured:
```json
{"t":17458.655637,"wall":"2026-10-10T19:24:11.219Z","area":"app","type":"launch","run_id":"run-20261010-222410-91522","pid":91534,"bundle_id":"com.hatim.ferry.probe","os":"Version 26.5.1 (Build 25F80)","log":"/Users/hatim/Desktop/ferry/build/logs/probe.jsonl"}
```

`screens`: reason (`launch`|`changed`), main_display_cg, screens[{name, frame_appkit, frame_cg, scale}]. Captured:
```json
{"t":17458.656133,"wall":"2026-10-10T19:24:11.220Z","area":"app","type":"screens","reason":"launch","main_display_cg":{"x":0,"y":0,"w":1920,"h":1080},"screens":[{"name":"Beyond TV","frame_appkit":{"x":0,"y":0,"w":1920,"h":1080},"frame_cg":{"x":0,"y":0,"w":1920,"h":1080},"scale":2}]}
```

`layout` (window): reason (`launch`|`command`|`cleared`|`window_moved`|`screens`), what (`window`), frame_cg, frame_appkit, content_cg, content_appkit, titlebar_height, requested_frame_cg, matches_request, main_display_cg, scale, window_number. Captured:
```json
{"t":17589.147126,"wall":"2026-10-10T19:26:21.709Z","area":"app","type":"layout","reason":"launch","what":"window","frame_cg":{"x":40,"y":60,"w":1200,"h":780},"frame_appkit":{"x":40,"y":240,"w":1200,"h":780},"content_cg":{"x":40,"y":92,"w":1200,"h":748},"content_appkit":{"x":40,"y":240,"w":1200,"h":748},"titlebar_height":32,"requested_frame_cg":{"x":40,"y":60,"w":1200,"h":780},"matches_request":true,"main_display_cg":{"x":0,"y":0,"w":1920,"h":1080},"scale":2,"window_number":971}
```

`launch_activate`: active, error (string|null), frontmost. Written only when the app was not already active after layout. Constructed:
```json
{"t":17083.79,"wall":"2026-10-10T19:17:56.360Z","area":"app","type":"launch_activate","active":true,"error":null,"frontmost":"com.hatim.ferry.probe"}
```

`ready`: run_id, pid, log, active, key_window, first_responder, window_matches_request. Always after all layout lines of the launch. Captured:
```json
{"t":17458.764988,"wall":"2026-10-10T19:24:11.329Z","area":"app","type":"ready","run_id":"run-20261010-222410-91522","pid":91534,"log":"/Users/hatim/Desktop/ferry/build/logs/probe.jsonl","active":true,"key_window":true,"first_responder":"text","window_matches_request":true}
```

`first_responder`: focus (`text`|`web`|`keys`|`clicks`|`scroll`|`window`|`other`|`none`), class, key_window. Captured:
```json
{"t":17534.986599,"wall":"2026-10-10T19:25:27.549Z","area":"app","type":"first_responder","focus":"web","class":"WKWebView","key_window":true}
```

`key_window`: key, first_responder. Captured:
```json
{"t":17458.681160,"wall":"2026-10-10T19:24:11.245Z","area":"app","type":"key_window","key":true,"first_responder":"window"}
```

`activate` / `deactivate`: frontmost (bundle id or null); activate adds key_window. Captured:
```json
{"t":17211.730538,"wall":"2026-10-10T19:20:04.298Z","area":"app","type":"activate","frontmost":"com.hatim.ferry.probe","key_window":true}
{"t":17209.718628,"wall":"2026-10-10T19:20:02.286Z","area":"app","type":"deactivate","frontmost":"com.googlecode.iterm2"}
```

`other_app_active`: bundle_id, name, pid of the app that became active. Captured:
```json
{"t":17209.688465,"wall":"2026-10-10T19:20:02.256Z","area":"app","type":"other_app_active","bundle_id":"com.googlecode.iterm2","name":"iTerm2","pid":697}
```

`window_moved`: frame_cg; layout lines follow. Constructed:
```json
{"t":17600.1,"wall":"2026-10-10T19:26:33.000Z","area":"app","type":"window_moved","frame_cg":{"x":40,"y":60,"w":1200,"h":780}}
```

`command`: command, id (string|null), ok, first_responder, key_window, active, plus per command: `element`, `dom_focused` (focus:web-*); `was_active`, `method` (`NSApp.activate`|`LaunchServices`), `error`, `frontmost` (activate); `ready`, `run_id` (ping); `error` (unknown command). Captured:
```json
{"t":17150.670938,"wall":"2026-10-10T19:19:03.240Z","area":"app","type":"command","command":"activate","id":"BAE83EF5-86FE-4476-9D69-AD1F5B2CC670","ok":true,"first_responder":"text","key_window":true,"active":true,"was_active":false,"method":"LaunchServices","error":null,"frontmost":"com.hatim.ferry.probe"}
{"t":17534.991246,"wall":"2026-10-10T19:25:27.554Z","area":"app","type":"command","command":"focus:web-input","id":"8C3B82A0-E8A1-4E12-BB60-C8BB42FBD0E7","ok":true,"first_responder":"web","key_window":true,"active":true,"element":"input","dom_focused":true}
{"t":17536.813909,"wall":"2026-10-10T19:25:29.376Z","area":"app","type":"command","command":"bogus","id":"B75E2F65-1011-446A-83A8-453D67493C39","ok":false,"first_responder":"text","key_window":true,"active":true,"error":"unknown command"}
```

`cleared`: id, run_id. The first line after a clear; the layout lines follow with reason `cleared`. Captured:
```json
{"t":17545.952248,"wall":"2026-10-10T19:25:38.515Z","area":"app","type":"cleared","id":"24BCE2D2-D884-49D8-81C9-744F85EE6266","run_id":"run-20261010-222410-91522"}
```

`quit`: reason (`command`|`SIGTERM`|`window_closed`|`terminate`). Always the last line. Captured:
```json
{"t":17579.552326,"wall":"2026-10-10T19:26:12.114Z","area":"app","type":"quit","reason":"command"}
```

`keyDown` / `keyUp` / `flagsChanged` under `app`: the key fields below plus `responder`, when focus is outside the logged areas.

#### text

`layout`: reason, frame_cg, frame_appkit, center_cg, box_cg, box_appkit (the box is the whole labelled area; the frame is the text view's scroll view). Every area's layout line has these fields. Captured:
```json
{"t":17083.771945,"wall":"2026-10-10T19:17:56.342Z","area":"text","type":"layout","reason":"launch","frame_cg":{"x":62,"y":134,"w":562,"h":290},"frame_appkit":{"x":62,"y":656,"w":562,"h":290},"center_cg":{"x":343,"y":279},"box_cg":{"x":52,"y":104,"w":582,"h":330},"box_appkit":{"x":52,"y":646,"w":582,"h":330}}
```

`keyDown` / `keyUp`: keyCode, characters, charactersIgnoringModifiers, isARepeat, modifierFlags, modifierFlags_raw, ts, src, then the hold fields. `flagsChanged` has no characters or isARepeat. Captured (self-check, then hardware):
```json
{"t":17468.046973,"wall":"2026-10-10T19:24:20.611Z","area":"text","type":"keyDown","keyCode":0,"characters":"م","charactersIgnoringModifiers":"م","isARepeat":false,"modifierFlags":[],"modifierFlags_raw":0,"ts":17468.033671708,"src":{"pid":91678,"state_id":1,"user_data":1178948185}}
{"t":17468.080232,"wall":"2026-10-10T19:24:20.644Z","area":"text","type":"keyUp","keyCode":0,"characters":"a","charactersIgnoringModifiers":"a","isARepeat":false,"modifierFlags":[],"modifierFlags_raw":0,"ts":17468.052113916,"src":{"pid":91678,"state_id":1,"user_data":1178948185},"held_s":0.018442208001943072,"repeats":0}
{"t":17150.472503,"wall":"2026-10-10T19:19:03.041Z","area":"text","type":"keyDown","keyCode":125,"characters":"","charactersIgnoringModifiers":"","isARepeat":false,"modifierFlags":["numericPad","function"],"modifierFlags_raw":10486016,"ts":17150.469677916,"src":{"pid":0,"state_id":1,"user_data":0}}
```
(The log holds U+F701 as a raw character; it is written escaped here so it is visible.)

`insertText`: string, replacementRange, selectedRange (before), hadMarkedText. Captured:
```json
{"t":17468.052217,"wall":"2026-10-10T19:24:20.616Z","area":"text","type":"insertText","string":"م","replacementRange":{"location":null,"length":0},"selectedRange":{"location":3,"length":0},"hadMarkedText":false}
```

`setMarkedText`: string, selectedRange, replacementRange, markedRange_before (range|null). Constructed:
```json
{"t":17700.1,"wall":"2026-10-10T19:28:00.000Z","area":"text","type":"setMarkedText","string":"か","selectedRange":{"location":1,"length":0},"replacementRange":{"location":null,"length":0},"markedRange_before":null}
```

`unmarkText`: markedRange (range|null). Constructed:
```json
{"t":17700.5,"wall":"2026-10-10T19:28:00.400Z","area":"text","type":"unmarkText","markedRange":{"location":0,"length":1}}
```

`doCommand`: selector. Captured:
```json
{"t":17150.481396,"wall":"2026-10-10T19:19:03.050Z","area":"text","type":"doCommand","selector":"moveDown:"}
```

`textChanged`: text (first 2000 characters), truncated, characters, length_utf16, selectedRange, markedRange (range|null). Captured:
```json
{"t":17468.286844,"wall":"2026-10-10T19:24:20.850Z","area":"text","type":"textChanged","text":"ok مرحبا","truncated":false,"characters":8,"length_utf16":8,"selectedRange":{"location":8,"length":0},"markedRange":null}
```

#### web

`layout`: the common layout fields plus elements (`input`, `textarea`, `editable`, `wheelpad`, each {frame_cg, frame_appkit, center_cg, css}), elements_fresh, page_loaded, page {innerWidth, innerHeight, dpr, scrollX, scrollY}. Captured (shortened to one element):
```json
{"t":17589.147217,"wall":"2026-10-10T19:26:21.709Z","area":"web","type":"layout","reason":"launch","frame_cg":{"x":656,"y":134,"w":562,"h":290},"frame_appkit":{"x":656,"y":656,"w":562,"h":290},"center_cg":{"x":937,"y":279},"box_cg":{"x":646,"y":104,"w":582,"h":330},"box_appkit":{"x":646,"y":646,"w":582,"h":330},"elements":{"input":{"frame_cg":{"x":658,"y":155,"w":358,"h":30},"frame_appkit":{"x":658,"y":895,"w":358,"h":30},"center_cg":{"x":837,"y":170},"css":{"x":2,"y":21,"w":358,"h":30}}},"elements_fresh":true,"page_loaded":true,"page":{"innerWidth":562,"innerHeight":290,"dpr":2,"scrollX":0,"scrollY":0}}
```

`loaded`: userAgent. Captured:
```json
{"t":17458.763940,"wall":"2026-10-10T19:24:11.328Z","area":"web","type":"loaded","userAgent":"Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko)"}
```

`keydown` / `keyup`: target, key, code, keyCode, location, repeat, isComposing, modifiers, js_ts (epoch ms). Constructed:
```json
{"t":17701.0,"wall":"2026-10-10T19:28:01.000Z","area":"web","type":"keydown","target":"input","key":"o","code":"KeyO","keyCode":79,"location":0,"repeat":false,"isComposing":false,"modifiers":[],"js_ts":1791660481000.123}
```

`beforeinput`: target, inputType, data, isComposing, js_ts. Constructed:
```json
{"t":17701.01,"wall":"2026-10-10T19:28:01.010Z","area":"web","type":"beforeinput","target":"input","inputType":"insertText","data":"o","isComposing":false,"js_ts":1791660481010.5}
```

`input`: target, inputType, data, isComposing, js_ts, value (first 2000 code points), length, truncated, and for the contenteditable also textContent (`value` is innerText there). Constructed:
```json
{"t":17701.02,"wall":"2026-10-10T19:28:01.020Z","area":"web","type":"input","target":"editable","inputType":"insertText","data":"م","isComposing":false,"js_ts":1791660481020.5,"value":"ok م","length":4,"truncated":false,"textContent":"ok م"}
```

`compositionstart` / `compositionupdate` / `compositionend`: target, data, js_ts. Constructed:
```json
{"t":17701.1,"wall":"2026-10-10T19:28:01.100Z","area":"web","type":"compositionupdate","target":"textarea","data":"か","js_ts":1791660481100.2}
```

`focusin` / `focusout`: target. Captured:
```json
{"t":17534.989298,"wall":"2026-10-10T19:25:27.552Z","area":"web","type":"focusin","target":"input"}
```

`wheel`: target, deltaX, deltaY, deltaZ, deltaMode (0 pixel, 1 line, 2 page), wheelDeltaX, wheelDeltaY, directionInvertedFromDevice (bool|null), phase (`began`|`changed`, a guess), gap_ms (number|null), clientX, clientY, modifiers, js_ts. Constructed:
```json
{"t":17702.0,"wall":"2026-10-10T19:28:02.000Z","area":"web","type":"wheel","target":"wheelpad","deltaX":0,"deltaY":12,"deltaZ":0,"deltaMode":0,"wheelDeltaX":0,"wheelDeltaY":-36,"directionInvertedFromDevice":false,"phase":"began","gap_ms":null,"clientX":465,"clientY":154,"modifiers":[],"js_ts":1791660482000.1}
```

`wheel_end` (synthetic, after 300 ms without wheel): phase (`ended`), guess (true), events, sumX, sumY, wheelpad_scrollTop, wheelpad_scrollLeft. Constructed:
```json
{"t":17702.4,"wall":"2026-10-10T19:28:02.400Z","area":"web","type":"wheel_end","phase":"ended","guess":true,"events":5,"sumX":0,"sumY":42,"wheelpad_scrollTop":42,"wheelpad_scrollLeft":0}
```

`pointerdown` / `pointerup` / `pointermove`: target, pointerId, pointerType, isPrimary, button, buttons, detail, clientX, clientY, screenX, screenY, modifiers, js_ts; pointermove adds skipped and, on the last move of a burst, trailing. Captured (hardware):
```json
{"t":17162.032068,"wall":"2026-10-10T19:19:14.601Z","area":"web","type":"pointermove","target":"editable","pointerId":1,"pointerType":"mouse","isPrimary":true,"button":-1,"buttons":0,"detail":0,"clientX":13.82421875,"clientY":223.83984375,"screenX":669.82421875,"screenY":357.83984375,"modifiers":[],"js_ts":1791659954582,"skipped":0}
```
In WebKit `screenX`/`screenY` matched the CG screen position (here 669.8, 357.8).

`click` / `dblclick` / `auxclick`: target, detail (click count), button, buttons, clientX, clientY, screenX, screenY, modifiers, js_ts. Constructed:
```json
{"t":17703.0,"wall":"2026-10-10T19:28:03.000Z","area":"web","type":"dblclick","target":"textarea","detail":2,"button":0,"buttons":0,"clientX":181,"clientY":107,"screenX":837,"screenY":241,"modifiers":[],"js_ts":1791660483000.4}
```

`contextmenu` (default menu suppressed): target, detail, button, clientX, clientY, modifiers, js_ts. Constructed:
```json
{"t":17703.5,"wall":"2026-10-10T19:28:03.500Z","area":"web","type":"contextmenu","target":"input","detail":0,"button":2,"clientX":181,"clientY":36,"modifiers":[],"js_ts":1791660483500.2}
```

`native_keyDown` / `native_keyUp` / `native_flagsChanged`: the same fields as text key events. Constructed:
```json
{"t":17701.0,"wall":"2026-10-10T19:28:01.000Z","area":"web","type":"native_keyDown","keyCode":31,"characters":"o","charactersIgnoringModifiers":"o","isARepeat":false,"modifierFlags":[],"modifierFlags_raw":256,"ts":17700.995,"src":{"pid":0,"state_id":1,"user_data":0}}
```

`js_error`: message, line. `bad_message`: reason, body (when the page posts something malformed). Constructed:
```json
{"t":17704.0,"wall":"2026-10-10T19:28:04.000Z","area":"web","type":"js_error","message":"ReferenceError: x is not defined","line":12}
```

#### clicks

`layout`: the common layout fields (the frame is the 516 x 204 grid) plus targets[{id, row, col, frame_cg, frame_appkit, center_cg}].

`mouseDown`, `mouseUp`, `rightMouseDown`, `rightMouseUp`, `otherMouseDown`, `otherMouseUp`: target (string|null), button, clickCount, window, screen_appkit, screen_cg, local (inside the target, top-left origin), modifierFlags, modifierFlags_raw, pressure, ts, src, cg_click_state; ups add drag_events. Captured (self-check double click, second press):
```json
{"t":17467.220540,"wall":"2026-10-10T19:24:19.784Z","area":"clicks","type":"mouseDown","target":"r2c3","button":0,"clickCount":2,"window":{"x":348,"y":256},"screen_appkit":{"x":388,"y":496},"screen_cg":{"x":388,"y":584},"local":{"x":60,"y":30},"modifierFlags":[],"modifierFlags_raw":0,"pressure":1,"ts":17467.219621916,"src":{"pid":91678,"state_id":1,"user_data":1178948185},"cg_click_state":2}
{"t":17467.270228,"wall":"2026-10-10T19:24:19.834Z","area":"clicks","type":"mouseUp","target":"r2c3","button":0,"clickCount":2,"window":{"x":348,"y":256},"screen_appkit":{"x":388,"y":496},"screen_cg":{"x":388,"y":584},"local":{"x":60,"y":30},"modifierFlags":[],"modifierFlags_raw":0,"pressure":0,"ts":17467.269471083,"src":{"pid":91678,"state_id":1,"user_data":1178948185},"cg_click_state":2,"drag_events":0}
```

`mouseDragged`, `rightMouseDragged`, `otherMouseDragged`: the same fields plus deltaX, deltaY, skipped. Captured (hardware):
```json
{"t":17189.481484,"wall":"2026-10-10T19:19:42.049Z","area":"clicks","type":"mouseDragged","target":"r3c1","button":0,"clickCount":1,"window":{"x":64.3515625,"y":164.921875},"screen_appkit":{"x":104.3515625,"y":404.921875},"screen_cg":{"x":104.3515625,"y":675.078125},"local":{"x":40.3515625,"y":49.078125},"modifierFlags":[],"modifierFlags_raw":0,"pressure":1,"ts":17189.455494666,"src":{"pid":0,"state_id":1,"user_data":0},"cg_click_state":1,"deltaX":0,"deltaY":0,"skipped":0}
```

#### scroll

`layout`: the common layout fields plus content_size, visible_size, offset.

`scrollWheel`: scrollingDeltaX, scrollingDeltaY, deltaX, deltaY, hasPreciseScrollingDeltas, phase, phase_raw, momentumPhase, momentumPhase_raw, isDirectionInvertedFromDevice, offset_before, offset_after, screen_cg, modifierFlags, modifierFlags_raw, ts, src, cg {continuous, scroll_phase, momentum_phase, delta_axis1, delta_axis2, point_delta_axis1, point_delta_axis2, fixed_delta_axis1, fixed_delta_axis2, scroll_count}. Phase names: `none`, `mayBegin`, `began`, `stationary`, `changed`, `ended`, `cancelled` (NSEvent raw 0, 32, 1, 2, 4, 8, 16). CG scroll_phase is 1 began, 2 changed, 4 ended, 8 cancelled, 128 mayBegin; CG momentum_phase is 0 none, 1 begin, 2 continue, 3 end. Captured:
```json
{"t":17467.483718,"wall":"2026-10-10T19:24:20.047Z","area":"scroll","type":"scrollWheel","scrollingDeltaX":0,"scrollingDeltaY":-6,"deltaX":0,"deltaY":-0.5999908447265625,"hasPreciseScrollingDeltas":true,"phase":"began","phase_raw":1,"momentumPhase":"none","momentumPhase_raw":0,"isDirectionInvertedFromDevice":false,"offset_before":{"x":0,"y":0},"offset_after":{"x":0,"y":0},"screen_cg":{"x":754,"y":636},"modifierFlags":[],"modifierFlags_raw":0,"ts":17467.468854625,"src":{"pid":91678,"state_id":1,"user_data":1178948185},"cg":{"continuous":1,"scroll_phase":1,"momentum_phase":0,"delta_axis1":-1,"delta_axis2":0,"point_delta_axis1":-6,"point_delta_axis2":0,"fixed_delta_axis1":-0.5999908447265625,"fixed_delta_axis2":0,"scroll_count":0}}
```

`offset_settled`: offset, moved_since_last_settled. Captured:
```json
{"t":17468.249485,"wall":"2026-10-10T19:24:20.813Z","area":"scroll","type":"offset_settled","offset":{"x":0,"y":81},"moved_since_last_settled":{"x":0,"y":81}}
```

#### keys

`layout`: the common layout fields.

`keyDown` / `keyUp` / `flagsChanged`: the key fields and hold fields described above. Constructed (a held Shift, then a held key with auto-repeat):
```json
{"t":17705.0,"wall":"2026-10-10T19:28:05.000Z","area":"keys","type":"flagsChanged","keyCode":56,"modifierFlags":["shift"],"modifierFlags_raw":131330,"ts":17704.998,"src":{"pid":0,"state_id":1,"user_data":0},"key":"shift","pressed":true}
{"t":17705.6,"wall":"2026-10-10T19:28:05.600Z","area":"keys","type":"keyDown","keyCode":0,"characters":"a","charactersIgnoringModifiers":"a","isARepeat":true,"modifierFlags":[],"modifierFlags_raw":256,"ts":17705.598,"src":{"pid":0,"state_id":1,"user_data":0},"repeat_index":1,"since_down_s":0.5}
{"t":17706.0,"wall":"2026-10-10T19:28:06.000Z","area":"keys","type":"keyUp","keyCode":0,"characters":"a","charactersIgnoringModifiers":"a","isARepeat":false,"modifierFlags":[],"modifierFlags_raw":256,"ts":17705.998,"src":{"pid":0,"state_id":1,"user_data":0},"held_s":0.9,"repeats":5}
```

#### game

`layout`: the common layout fields plus mice (count).

`mice`: reason (`launch`|`connect`|`disconnect`|`ready`), count, any, current, devices[{label, vendorName, productCategory, hasMouseInput, isCurrent, auxiliaryButtons}]. Captured:
```json
{"t":17458.729144,"wall":"2026-10-10T19:24:11.293Z","area":"game","type":"mice","reason":"connect","count":1,"any":true,"current":true,"devices":[{"label":"Apple Internal Keyboard / Trackpad#1","vendorName":"Apple Internal Keyboard / Trackpad","productCategory":"Mouse","hasMouseInput":true,"isCurrent":true,"auxiliaryButtons":0}]}
```

`moved`: mouse, dx, dy (summed over the 1/30 s window), samples. Captured (hardware):
```json
{"t":17152.928657,"wall":"2026-10-10T19:19:05.497Z","area":"game","type":"moved","mouse":"Apple Internal Keyboard / Trackpad#1","dx":0,"dy":2,"samples":1}
```

`button`: mouse, button (`left`|`right`|`middle`|`aux1`...), pressed, value. Captured (hardware):
```json
{"t":17189.456022,"wall":"2026-10-10T19:19:42.024Z","area":"game","type":"button","mouse":"Apple Internal Keyboard / Trackpad#1","button":"left","pressed":true,"value":1}
```

`scroll`: mouse, x, y. Constructed:
```json
{"t":17707.0,"wall":"2026-10-10T19:28:07.000Z","area":"game","type":"scroll","mouse":"Apple Internal Keyboard / Trackpad#1","x":0,"y":-1.5}
```

## Commands

Tests drive Probe with the distributed notification `com.hatim.ferry.probe.command`. The command is
the notification's object string or `userInfo["command"]`; an optional `userInfo["id"]` comes back in the
acknowledgement. Probe observes with `deliverImmediately`, so commands work while it is in the background.

| Command | Effect | Acknowledgement |
|---|---|---|
| `focus:text` | text view becomes first responder | `command`, ok |
| `focus:web-input` | web view first responder, DOM focus on `#input`, caret at end | `command` with element, dom_focused |
| `focus:web-textarea` | the same for `#textarea` | the same |
| `focus:web-editable` | the same for `#editable` | the same |
| `focus:keys` | Keys area becomes first responder | `command` |
| `focus:clicks` | Clicks area becomes first responder | `command` |
| `clear` | empties the text view, the three web fields, scroll offsets and the on-screen counters; truncates the log; writes `cleared` then the layout lines | `cleared` (the `command` line is truncated away) |
| `activate` | unhide, `NSApp.activate()`, front window; if still inactive after 300 ms, LaunchServices | `command` with was_active, method, frontmost |
| `layout` | writes the layout lines again (reason `command`) | `command` |
| `ping` | nothing | `command` with ready, run_id |
| `quit` | writes `quit` and terminates | `command`, then `quit` |

Focus commands do not activate the app; send `activate` first when key events must arrive.

`probectl.swift` posts a command with a fresh id and waits for that id in the log:

```sh
swift FerryProbe/probectl.swift focus:web-input      # prints the ack line
swift FerryProbe/probectl.swift --timeout 6 activate
swift FerryProbe/probectl.swift --no-wait quit
```

Exit status: 0 acknowledged with ok true, 1 ok false (for example an unknown command), 2 usage,
3 no acknowledgement in time.

## Self-check results

Run on 2026-10-10 at 19:24 UTC with `swift FerryProbe/selfcheck.swift`, on macOS 26.5.1 with a
1920 x 1080 TV as the only display. The script posted only after it confirmed: event
posting allowed, HID idle 85.3 s (over 60), Probe frontmost, and Probe's window the frontmost normal
window under every target point with no overlay. It then sent `clear`, `activate` and `focus:text`, and
posted at `.cgSessionEventTap` from a `.hidSystemState` source, tagging every event with
`eventSourceUserData = 0x46455259`. The injection took 1.53 s and the pointer was warped back afterwards.

| Check | Result |
|---|---|
| Click on r2c1 | mouseDown and mouseUp on r2c1, clickCount 1, cg_click_state 1, screen_cg (124, 584), the target's center |
| Double click on r2c3 | presses with clickCount 1 then 2; AppKit's clickCount followed the posted `mouseEventClickState` exactly |
| Event source | every event showed src pid 91678 (the script), state_id 1, user_data 1178948185 (the tag); no foreign events in the window |
| Scroll, continuous with CG phases 1, 2, 2, 2, 4 | four scrollWheel events: began (-6), changed (-24), changed (-12), ended (0). Two of the three changed events were coalesced into one. All had hasPreciseScrollingDeltas true, momentumPhase none, isDirectionInvertedFromDevice false, cg.continuous 1. offset_after stayed 0 during the gesture because NSScrollView applies it afterwards |
| Scroll, one line notch | phase none, hasPreciseScrollingDeltas false, deltaY -1, point_delta -10; offset_settled ended at y 81 |
| Text "ok مرحبا" (keyboardSetUnicodeString, virtual key 0) | arrived intact: 8 keyDowns with the right characters, 8 insertText calls one character each, final text `ok مرحبا`, scalars U+006F U+006B U+0020 U+0645 U+0631 U+062D U+0628 U+0627 in and out |
| keyUp characters | keyUp lines reported "a" (from virtual key 0 on the ABC layout); the unicode string set on key-ups is not what AppKit shows |
| Hold times | held_s 0.014 to 0.022 s for the 15 ms holds; repeats 0 |
| Clock | `t - ts` between 0.8 and 34 ms (mouse events about 1 ms, key events up to 34 ms); NSEvent.timestamp and CACurrentMediaTime share one clock |
| GCMouse | one GCMouse present (Apple Internal Keyboard / Trackpad). It logged no move or button events for the posted CGEvents. Real trackpad input earlier the same evening did produce `moved` and `button` events, so GameController reads hardware and ignores synthetic CGEvents |
| Pointer restore | warped to (969.3, 280.8); it reads back as (969, 280) |
| HID idle counter | the "any event" HID counter went from 85.3 s to 1.5 s across the injection, so it was reset near the first posted event. The per-type HID counters (mouseMoved, leftMouseDown, scrollWheel, keyDown) were not reset; only the combined-session counters showed the posted events. This differs from the PRD note that session-tap posts leave the HID counter alone. The cause is not established |

Real hardware input seen before the self-check, while someone was using the Mac (GameController
attributed it to Apple Internal Keyboard / Trackpad): src pid 0, state_id 1, user_data 0 on all 61
events; clickCount climbed to 6 on rapid clicking; 24 presses produced 11 logged drags, some with zero
delta between down and up; the GCMouse `button` handler ran within 1 ms of the event's `ts`, while AppKit
logged the matching mouseDown about 25 ms later. That session is saved in
`build/logs/probe-hardware-session.jsonl` (its `first_responder` lines come from an earlier build that
wrote the focus under a second `area` key).

## Notes

- Probe needs to be frontmost for key events, as any app does. Under macOS 14+ cooperative activation,
  `open` from a background shell can leave it behind the frontmost app; launch activation and the
  `activate` command handle that through LaunchServices, and the log says whether it worked.
- The web page's wheel phase is a timing guess. Native phases come from the Scroll area.
- WebKit does not fire `focusout` on the focused element when the web view loses first responder to
  another view; `first_responder` in the app area shows it.
- The window cannot be moved or resized, so the layout stays fixed unless the display changes. Then
  Probe logs `screens` and new layout lines.
