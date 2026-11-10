# Ferry Code outside the app: what Apple allows

> Note added 2026-11-10 13:20: review round 2 (R2-4, `docs/reviews/code-r2-claude.md`) replaced Local Push and the relay as the way news reaches these surfaces: Ferry Host sends alerts and Live Activity updates to Apple's push service itself, with the owner's key, alerts encrypted to the phone (PRD-code CODE-NOTE-2, CODE-PROG-12). Local Push is Later (CODE-NOTE-6). The rows below are the study as read before that change.

Read 2026-11-10 from Apple's documentation, saved as JSON with extracted text in `claude-code/apple/`. Every rule below is quoted or paraphrased from those saved files; the file is named in brackets.

## Two-minute read

| Surface | What Apple allows | What Ferry Code does with it | How it stays fresh |
|---|---|---|---|
| **Live Activity and Dynamic Island** | "A Live Activity can be active for up to eight hours", then stays on the Lock Screen "for up to four additional hours" (12 at most). Data "can't exceed a combined size of 4 KB". Start "while the app is in the foreground", or from a `LiveActivityIntent`; update "from your app while it runs in the background" or by ActivityKit push. [activitykit_displaying…] | Sessions at a glance; compact shows the count or the countdown; expanded holds the waiting item with Allow once and Deny | While Ferry runs or is woken; push only with the relay. A 60 s stale date makes it say "Last heard" instead of guessing |
| **Buttons in the island** | For `LiveActivityIntent`, "the system runs the app intent in the app's process"; "the system launches your app process without opening the app". [widgetkit_adding-interactivity…, appintents_liveactivityintent] | Allow once, Deny, a question's options, answered over the local link without opening Ferry | The tap itself wakes Ferry (spike S10 checks the time budget) |
| **Notifications** | Actions, and "an action that accepts user-typed text" (`UNTextInputNotificationAction`). Time Sensitive notifications "can break through system controls such as Notification Summary and Focus" and people can turn that off. [usernotifications_*] | Approval, Question, Plan, Done, Failed, Shown; Deny and tell Claude, Other and Reply as typed replies; countdowns Time Sensitive | Local Push on the home Wi-Fi (entitlement requested from Apple), the relay's push away from home |
| **Local Push Connectivity** | "a local network replacement for APNs" that runs when the phone "joins a Wi-Fi network that has an SSID matching a configured SSID"; needs the `app-push-provider` entitlement, requested from Apple; described for networks "that don't have access to APNs". [networkextension_local-push-connectivity] | Home delivery of every kind above with no cloud | Running whenever the phone is on the home Wi-Fi |
| **Widgets** | "WidgetKit uses a budget to distribute widget reloads over the course of the day"; buttons and toggles run App Intents. [widgetkit_keeping…, widgetkit_adding-interactivity…] | Small, medium, large on the Home Screen; circular, rectangular, inline on the Lock Screen; StandBy | Reloaded by Ferry when it hears from the Mac; each says "as of 14:20" |
| **Controls** | "A control allows your app to execute an action, launch your app to a specific view" from "Control Center, the Lock Screen, and the Action button"; a control can perform a `LiveActivityIntent` "without opening your app". [widgetkit_controls, appintents_liveactivityintent] | New Personal session, New HUMAIN session, Answer next, Watch sessions | Acts on tap |

## What this decides

1. **Freshness is the whole problem.** Every surface is a view of what Ferry last heard. Without the relay's push, Ferry hears from the Mac only while it runs, when a button or control wakes it, or at home through Local Push. So each surface carries its age and drops its buttons when stale (CODE-ISL-4).
2. **The island can answer.** A `LiveActivityIntent` button runs inside Ferry's process without opening it, the same shape as Ferry's existing Siri intents (parent PRD INT-1, a 4 s budget). Spike S10 proves it end to end.
3. **Typed replies need no app.** A Deny note, an Other answer and a Reply to a finished session all fit a notification's text action, gated by Steer.
4. **Lock-screen Allow only when the whole command fits** (review r1 F8). Notifications truncate; principle 3 says the command is never cut short.

## Not verified here

- Whether a Local Push provider extension can update a Live Activity (spike S10).
- How long a `LiveActivityIntent` may run before the system stops it.
- The Time Sensitive capability's exact requirements for a personal-team build.
