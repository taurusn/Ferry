# Round 2, Codex, on PRD v0.2

v0.2 is substantially stronger and suitable for the stated personal-prototype scope once the issues below are specified.

## Round-1 blockers

| Round-1 blocker | Status | Reason |
|---|---|---|
| #2 six-digit PIN used as key | **Resolved** | Launch pairing now uses a 128-bit one-time QR secret and pinned Mac key. |
| #8 dropping encoded H.264 frames | **Resolved** | Frames are dropped before encoding; GOP recovery and parameter-set delivery are defined. |
| #11 unsupported `usbmuxd` transport | **Resolved** | USB is explicitly experimental and post-launch. |
| #18 free-signing/distribution assumptions | **Resolved** | The build is clearly a seven-day personal prototype; paid distribution is separate. |
| #20 no Mac-side approval | **Resolved** | PAIR-3 now requires Allow at the Mac and an encrypted phone confirmation. |
| #24 unbound secondary connections | **Partly resolved** | The random session token is a viable binding mechanism, but identity, role, expiry, consumption and invalidation rules remain unspecified. |
| #27 sessions survive lock/user switch | **Partly resolved** | Input and capture stop, but the session and secondary tokens survive; post-unlock restoration and console-user binding are undefined. |
| #28 undifferentiated authority | **Partly resolved** | Grants exist, but pointer/keyboard are mandatory, media has no grant, Power is overly broad, and defaults are absent. |
| #41 meaningless priorities | **Resolved** | Launch/1.x/Later now have distinct meanings. |
| #43 security features not launch blockers | **Resolved** | QR pairing, history, pill and kill hotkey are Launch requirements. |
| #56 distribution undecided | **Resolved for this prototype** | Direct public distribution is correctly deferred to a paid release phase. |
| #57 identity-based transport | **Resolved in substance** | Noise IK provides pinned device identities and authenticated encryption; mTLS is not uniquely required. |

## Recorded disagreements

- **Noise instead of mTLS: accept the conclusion, not the assurance claim.** Noise IK is reasonable here. Test vectors and fuzzing demonstrate conformance and parser robustness, not overall cryptographic correctness. Public release still needs an audited implementation or independent review.
- **No PAKE for QR: accept.** A random 128-bit QR token does not need a PAKE. The future six-digit method needs ephemeral DH plus a transcript-derived short authentication string, explicit comparison/confirmation on both devices, and abort-on-mismatch; “commit-then-reveal” alone is underspecified.
- **Keep the broad Launch scope: accept as an owner decision.** Apps, Shortcuts and pasteboard integration are cheap to call, but not cheap to secure and test; milestones should reflect that.
- **Defer the XPC broker: accept for the personal prototype.** However, Appendix A says it is in the release phase while milestone “Release phase” does not include it. Add it explicitly as a public-release security gate.
- **No repeated first-use confirmations: accept conditionally.** Explicit Mac-side grants can replace repeated prompts if sensitive grants default off and remain independently revocable. The current permission model does not yet meet that condition.
- **No Intel/10,000-device test requirement: accept no Intel testing.** Do not accept the claim that fault injection runs “thousands” until the test plan specifies count, seeds and pass criteria.
- **Automatic Follow Focus: accept for this prototype**, provided a measurable false-open gate is added before treating Automatic as validated.

## Current findings

1. **Blocker — NEW: KEY-1 can delete unrelated Mac text.** The shadow assumes the Mac caret remains after Ferry’s last insertion. A local click, arrow, selection change, undo, app-driven caret move or reconnect can make autocorrection backspaces erase other content.  
   **Fix:** Define a typing epoch. Invalidate composition/shadow state on focus or selection change, any navigation/pointer action, local input, reconnect and keyboard dismissal. Permit retroactive deletion only while the caret invariant is confirmed; otherwise switch to append-only insertion. Add concurrent-caret tests.

2. **Major — NEW: pasteboard restoration is racy.** Restoring immediately can happen before the target processes ⌘V, while restoring later can overwrite a clipboard change made by the user or another app. AppKit exposes `changeCount` specifically for checking continued ownership.  
   **Fix:** Preserve all pasteboard items, record ownership/change count, restore only if Ferry still owns it, and test a bounded handoff delay per supported app. Never overwrite a subsequent change. [Apple NSPasteboard documentation](https://developer.apple.com/documentation/appkit/nspasteboard/changecount)

3. **Major — secondary-channel lifecycle remains incomplete.**  
   **Fix:** Associate tokens with the control peer’s exact static key and handshake hash; issue distinct single-use video/bulk tokens bound to role and protocol version; expire them quickly; consume atomically; invalidate them on control closure, lock, revocation and handoff. Put version/role/session ID in the Noise prologue.

4. **Major — the Noise forward-secrecy claim is too broad.** IK’s first initiator payload lacks forward secrecy against later responder-static-key compromise, and responder transport initially has weaker guarantees until it receives initiator transport.  
   **Fix:** Say precisely what is protected, require the phone’s encrypted confirmation/hello before the Mac sends session secrets, and test replayed first messages. The Noise specification also recommends its handshake hash for channel binding. [Noise specification](https://noiseprotocol.org/noise.html)

5. **Major — lock policy and permissions disagree.** CONN-7 permits media, volume, display sleep and sleep while locked, but media has no permission and Power is bundled.  
   **Fix:** Add separate Input, Media and narrowly divided Power grants; default sensitive grants off; enforce grants even for locked-state exceptions; require a fresh control handshake after unlock or bind resumption to the same console session.

6. **Major — KEY-2 remains underdefined.** Character-to-keycode mapping must cover dead keys, modifiers and layout changes; mixing paths within a word can change semantics. Apple confirms apps may ignore Unicode event strings.  
   **Fix:** Define the mapping algorithm, modifier isolation, grapheme/normalization rules, and stable per-app fallback order. [Apple CGEvent documentation](https://developer.apple.com/documentation/coregraphics/cgevent/keyboardsetunicodestring%28stringlength%3Aunicodestring%3A%29)

7. **Major — still untestable.** Missing quantified criteria include Follow Focus false-open rate and field identity/reset rules; security cases for wrong/expired/replayed/cross-role tokens; permission revocation mid-operation; lock/switch/unlock transitions; duplicate request IDs across host restart; handshake flooding; and deterministic fault-test counts/seeds. Add these to section 13.

**Verdict: approve after listed changes.**
