# APNs key for Ferry Code

Created 2026-11-11 10:36 +03 in Hatim's personal Chrome, Apple Developer, Certificates, Identifiers & Profiles, Keys.

| Field | Value |
|---|---|
| Key name | Ferry code (Hatim typed this name himself; the brief said "Ferry APNs") |
| Key ID | ND8QW9Q7QF |
| Team ID | 2U8YZJV343 |
| Services | Apple Push Notifications service (APNs), DeviceCheck (Hatim ticked DeviceCheck himself) |
| APNs environment | Sandbox & Production (Apple cannot change this after saving) |
| APNs key restriction | Team Scoped (All Topics) |
| File | `/Users/hatim/Library/Application Support/Ferry Host/apns/AuthKey_ND8QW9Q7QF.p8` |
| File permissions | folder 700, file 600, owner hatim; `openssl pkey -noout` parses it |

Apple keeps no server copy, so this file is the only one. Back it up only to a private place. It must never go into git, the vault, logs or the clipboard, and nobody should print it.

Used by CODE-NOTE-2 and CODE-PROG-12 (spike S13). The sender signs its JWT with the Key ID and Team ID above (ES256).
