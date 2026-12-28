# Notifications Redesign Implementation Plan

**Goal:** readable, directly usable notification cards in popups, sidebar and lock screen.
**Architecture:** `NotifRules.js` decides (pure); `NotifData`/`Notifs` apply it; three shared
parts in `modules/notifications/` draw it.
**Spec:** `docs/superpowers/specs/2026-12-28-notifications-redesign-design.md`

## Constraints
- No new config options (C++). Theme tokens only. Every string through `qsTr`.
- `IconButton` always has a `tooltip`. `tests/qml_cliprect_test.sh` count stays in sync.
- Body text is untrusted: only b/i/u/br/a survive, only http(s)/mailto links open.

## Review focus
Cut-off or broken markup; `a < b & c`; right-to-left text; an ordinary number taken for a code;
restored notifications (no hints, actions that no longer work); hover near the end of the time.

## Tasks
- [x] 1. `NotifRules.js` with `tests/notif_rules_test.{js,sh}`, registered in `run.sh`:
      `plain`, `render(body, linkColour)`, `links`, `linkKind`, `classify`, `buttons`
- [x] 2. `NotifData`: `rule`, `buttons`, `pause()`/`resume()`/`restart()`; `Notifs`: replacing
      popups, songs, `openLink`, `activate`, `run`
- [x] 3. Shared parts `NotifIcon`, `NotifBody`, `NotifButtons`; popup `Notification.qml`
- [x] 4. Sidebar: header, sections, group, row; remove `NotifActionList`
- [x] 5. Lock screen uses the shared icon and text
- [x] 6. Lint, suites, rendered check, CHANGELOG, AGENTS.md, copy to the running config
