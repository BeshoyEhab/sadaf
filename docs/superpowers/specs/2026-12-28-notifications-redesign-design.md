# Notifications redesign

**Why:** understand and deal with a notification at a glance, without expanding it first.
Approved in conversation on 2026-12-28, including the link rules. The situation rules were
requested then; their exact content is the builder's call.

## What it does
- **Popup card:** app and time, bold title, two lines of message, visible buttons. A thin line
  shows the time left and stands still while the pointer is on the card. Close on hover.
- **Click:** runs the app's `default` action. Swipe, vertical drag and middle click unchanged.
- **Urgent:** error-coloured edge, icon and title; stays until dismissed.
- **Sidebar:** Today / Earlier, grouped by app, message below the title, each group can be
  cleared, Do not disturb at the top.
- **Lock screen:** same look, same behaviour.
- **Links:** `<a>` and plain addresses work without expanding; hovering shows the real address.
  One link and no app buttons: "Open link". http(s) opens the browser, mailto the mail app,
  everything else is shown as text and never opened. The notification stays in the sidebar.

## Situations (`shell/services/NotifRules.js`; first match wins)
| Situation | What happens |
|---|---|
| Incoming call | stays until answered or dismissed |
| Verification code | "Copy <code>" button, at least 15 s |
| Progress (`value` hint) | bar with percentage; the time starts again on each step |
| Meeting link (Meet, Zoom, Teams, Webex) | "Join meeting", at least 20 s |
| Screenshot, recording, download with a file path | "Show in folder" when the app sent no buttons |
| Song change | only the newest song is kept |
| Chat message, mail | fitting icon |

For all: a newer popup from the same app with the same title replaces the older popup (both stay
in the sidebar); notifications marked transient are not kept once their popup was shown.

## Not included
Replying inside the notification (the server does not offer it), per-app settings, letting
calls through Do not disturb, new config options (they need a plugin rebuild).

## Approaches
1. **Shared parts used by popup, sidebar and lock screen, pure rules in JS** (picked): one look,
   rules testable with node, no C++ rebuild.
2. Restyle each of the three files: smaller diff, but the copies already drifted apart (the
   sidebar's urgent highlight compared a number with a word).
3. Upstream's C++ notification models (U3): much larger, and does not change the look.
