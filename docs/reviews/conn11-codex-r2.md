## Round-1 findings

| Finding | Status | Reason |
|---|---|---|
| C1 pre-hello promotion | Resolved | CONN-22 separates pending channels, limits promotion to full hello-complete sessions, and releases `preHello` exactly once. |
| C2 replacement/input ordering | Resolved | CONN-23 provides the required session/injector barrier; CONN-27 sends held state first on the new session. |
| C3 one-shot timeout | Resolved | CONN-24 preserves the 75-second one-shot cap and counts every valid frame as activity. |
| C4 multi-channel state machine | Resolved | Single-flight races, attempt IDs, one hello, session epochs, and cancellation when the old link recovers cover the identified races. Treat the attempt-ID language in section 7 as normative. |
| C5 effective endpoint | Resolved | The winner’s effective path endpoint is used for secondary channels; scoped link-local addresses are not persisted. |
| C6 Screen/files across swaps | Partly | Screen is resolved by the session epoch. File resend is not safe; see below. |
| C7 Network.framework signals | Resolved | One Bonjour service candidate, viability/better-path handling, path-monitor-as-hint, and deliberate `.waiting` behavior are all specified. |
| C8 background grace | Resolved by removal | I accept the cut. |
| C9 route model | Partly | Merge, provenance, timestamps, aging, migration, and tunnel classification exist, but manual and unclassified routes are missing. |
| C10 main-thread liveness | Resolved | Byte timestamps and liveness run on the link queue. |
| C11 App Nap | Resolved | The flags now allow idle system sleep and leave sleep prevention to INT-5. |

## Disagreements

I accept both:

- **One Bonjour candidate:** Network.framework already resolves/races the service endpoint. Per-interface candidates add complexity without measured benefit. The AWDL device gate and better-path replacement are sufficient reasons to defer splitting.
- **Cut background grace:** measured return is 30–90 ms, while iOS background assertions introduce substantial lifecycle state. Fast reconnect, session epochs, and host UI/history smoothing are the better 1.1 trade.

## Must change before building

No blockers remain, but three majors do:

1. **CONN-27 can duplicate a completed file.** The host moves the file into Downloads before sending `.saved` ([FileReceiver.swift](/Users/hatim/Desktop/ferry/FerryHost/Files/FileReceiver.swift:115)). If that reply is lost during the swap, resending from zero creates “file 2”; dropping partial files does not cover this case. It also contradicts CONN-9’s no-resend rule ([PRD.md](/Users/hatim/Desktop/ferry/docs/PRD.md:133)). Use a stable cross-session transfer ID with host-side completed-result deduplication, or do not auto-resend ambiguous transfers.

2. **CONN-17 cannot represent every required route.** Add a durable `manual` origin and an `unknown` kind for legacy addresses and hostnames. Manual routes must not expire merely because they were unseen for 30 days, and source should preserve multiple origins rather than being overwritten by `success`. CONN-2 explicitly permits manual IPs or hostnames ([PRD.md](/Users/hatim/Desktop/ferry/docs/PRD.md:126)).

3. **CONN-21 needs per-input semantics.** The wire has relative moves, absolute moves, scroll, low-level button/key transitions, text, and gestures ([Input.swift](/Users/hatim/Desktop/ferry/FerryKit/Sources/FerryKit/Wire/Input.swift:35)). “Moves add up” is valid only for relative moves; absolute moves must keep the latest position, click/tap pairs must be dropped atomically, and scroll/gesture/text behavior must be stated. Recovery must send the full held-state heartbeat before buffered motion.

The 1 s/3 s cadence, ten-second post-sleep cutoff, one-second tunnel wave, CONN-22, and CONN-23 otherwise look buildable. I would sign off after those three design corrections. No files modified.