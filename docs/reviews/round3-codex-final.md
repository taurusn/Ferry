### Round-2 findings

**Codex**

1. Addressed — KEY-1 defines typing epochs, deletion bounds, reset events, and safety tests.
2. Addressed — KEY-2 preserves all items, delays restoration, checks ownership, and tests races.
3. Partly — lifecycle binding exists, but token placement/consumption conflicts with the no-side-effects rule.
4. Addressed — IK limitations, transport-message gating, channel binding, and replay testing are explicit.
5. Partly — grants/defaults and fresh unlock handshake exist, but CONN-7’s whitelist remains ambiguous.
6. Addressed — KEY-2 specifies mapping, normalization, modifier isolation, and per-app paths.
7. Addressed — the requested quantitative security, focus, lock, restart, and fault tests exist.

**Second reviewer**

1. Addressed — session-tap injection plus hardware-idle correlation is a validated alternative.
2. Partly — the PRD promises no message-1 side effects yet places and apparently consumes tokens there.
3. Addressed — both screens show a handshake-derived code; reuse cancels Allow; capture is excluded.
4. Addressed — Input is independently switchable and its authority is disclosed.
5. Partly — Keychain and intent sessions are defined, but authentication is unspecified for display-off/open-mode intents.
6. Addressed — all listed CryptoKit/Noise details and tests are present.
7. Addressed — spikes, split M3, daily-driver checkpoint, and slip order are present.
8. Addressed — private interfaces require adapters, fallbacks, and release review.
9. Addressed — Local Network behavior, app-launched tests, usage strings, and entitlement are covered.
10. Addressed — KEY-1 contains the requested resets and deletion cap.
11. Addressed — keep-awake, expiry warning, `/Applications`, and neutral discovery names are covered.
12. Addressed — the cited v0.2 sketch conflicts are removed; new sketch discrepancies remain below.

### Remaining blockers

- Security says pairing tokens are carried and consumed on first handshake use while also claiming message 1 causes no action. Secondary-token “first payload” is similarly ambiguous. Consumption must occur only after the authenticated first transport message.
- CONN-7 must say exactly whether the Media grant permits only transport/volume while locked or also output/brightness.
- Section 7 still calls the Allow value a “key fingerprint”; PAIR-3 and the sketch require the handshake match code.
- PAIR-4 assigns provisioning verification to M0, while milestone S assigns it to S. INT-5 belongs to no milestone, and M3b does not test every intent’s lock/authentication policy.
- The sketch’s Keys page omits forward delete; its Automation explanation incorrectly says Automation enables Lock; its “Media and volume” grant fails to disclose output and brightness.
- Neutral Bonjour naming, CONN references, and KEY-1/KEY-2 otherwise have no blocking contradiction.

APPROVE AFTER: resolve token timing, lock whitelist, match-code terminology, milestone ownership and intent tests, and the three sketch mismatches.
