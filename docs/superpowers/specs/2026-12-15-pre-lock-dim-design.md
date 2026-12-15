# Inactivity dim — design

## Intent

Dim the screen after a user-chosen period without input, as a screen-saver-style hint that the session is idle. Input fades the exact previous brightness back. The dim also holds through the idle lock screen until the first input, so the lock is not a surprise and the session is dark while unattended.

## Goals

- Real backlight dim through the existing `Brightness` service (`brightnessctl` / `ddcutil` / `asdbctl`).
- Remember the brightness before dimming and restore it exactly after input (or on unlock as a fallback).
- Smooth transition in both directions: a 0.5 s lerp down, and a 0.5 s lerp back up.
- When the original backlight was already too dark to read as "getting darker" (under 20 %), fade a click-through black overlay on top as well (up to 50 % opacity).
- Inactivity time editable by the user in Settings → Screen lock.
- Only *device input* counts as activity. Window opens, focus changes, IPC dispatches and agent activity must not cancel the dim.

## Non-goals

- Changing the DPMS-off or suspend timeouts.
- Per-monitor inactivity times or per-monitor ratios.
- Saving power (DPMS still owns that).

## Approaches considered

1. **A new entry in `general.idle.timeouts` with a brightness action.** Rejected: the list is a generic user-editable action list; injecting and reordering entries would show up in config, need migration, and can drift from the lock entry.
2. **A companion idle monitor in `IdleMonitors.qml`, timed independently of the lock.** Chosen: one extra `IdleMonitor` with the user's inactivity duration; no new list position, and the lock entry only supplies `respectInhibitors`.
3. **Let `hypridle` dim before lock.** Rejected: `hypridle` is only the resume re-lock fallback here; the shell owns idle timeouts.

## Behaviour

- New config: `general.idle.dimAfter` (int seconds, default `30`, `0` disables). Global property, like the other idle settings.
- At `dimAfter` seconds of idle, for each monitor in `Brightness.monitors`:
  - Save `brightness` once (`saved`).
  - Target = `saved × 0.3`.
  - Lerp the backlight from `saved` to target over **0.5 s**, stepping at most every 30 ms and skipping steps whose rounded percentage is unchanged (hardware calls stay cheap).
- Overlay: when the **saved** brightness was below `0.2` absolute, fade a black overlay from `0` to `0.5` opacity over the same 0.5 s, so an already-dark monitor still visibly darkens. A screen at or above the threshold dims through the backlight alone and gets no overlay. The overlay is a per-screen, input-transparent `PanelWindow` in `WlrLayer.Overlay` with an empty `mask: Region {}` and `exclusionMode: Ignore`.
- The fade must not pop the brightness OSD. `Brightness.suppressOsd` is set only around the fade's own hardware writes (synchronously, so the OSD's `onBrightnessChanged` sees it), which means a brightness key pressed during the fade still shows its OSD normally.
- On input: fade `saved` back up over 0.5 s (the overlay fades out with the same progress) and set the exact saved value at the end. A brightness change made during the fade wins over the restore.
- On lock: the dim is kept. The lock screen stays at the dimmed backlight (the overlay is hidden while locked), and the first input — a mouse move or the password keystroke — resets idle, ending the fade and restoring the exact saved values. Unlocking is the fallback that guarantees the restore. Because the timer is independent of the lock, a `dimAfter` longer than the lock timeout dims the lock screen itself.
- Activity definition: Hyprland resets `ext-idle-notification` on device input only (pointer motion, buttons, wheel, gestures, touch, tablet, keyboard keys and modifiers). Window opens, focus changes and IPC dispatches do not reset it, so an agent working on the machine cannot keep the screen bright or wake it from the dim.
- A shell reload during the fade restores the saved values in `Component.onDestruction`; the saved state lives in memory only.
- Multi-monitor: every monitor gets its own saved value and target; the overlay covers every screen. Monitors without a controllable backlight are skipped (their brightness is `NaN`).

## Files

| File | Change |
|---|---|
| `shell/plugin/src/Caelestia/Config/generalconfig.hpp` | `CONFIG_GLOBAL_PROPERTY(int, dimAfter, 30)` in `GeneralIdle` |
| `shell/modules/nexus/pages/IdleLockPage.qml` | "Dim screen after" stepper (0–600 s, step 5); redundant "Screen lock" section header removed (the page title already says it) |
| `shell/modules/IdleMonitors.qml` | Instantiates `PreLockDim` with the idle gate and session lock |
| `shell/modules/lock/PreLockDim.qml` | Idle monitor, two-way fade, saved values, OSD handling, per-screen overlay |
| `shell/modules/lock/PreLockDim.js` | Pure ratio/threshold/duration math |
| `shell/services/Brightness.qml` | `suppressOsd` flag read by the OSD |
| `shell/modules/osd/Wrapper.qml` | Skips showing the OSD for the fade's own writes |
| `shell/README.md` | Document `dimAfter` in the config example |

## Left to the builder

- Exact easing of the lerp (`Easing.InOutQuad` reads well).
- Overlay opacity; the value may be retuned during the user's manual test.

## Verification (user-run)

- Set the lock timeout to 2 minutes and `Dim screen after` to 10 s; leave the machine idle: the backlight fades over 0.5 s at 10 s and holds; the lock screen appears at 2 minutes dimmed.
- Move the mouse or type on the lock screen: brightness fades back to the pre-dim value over 0.5 s; no overlay remains.
- Unlock without moving (keyboard-only): the unlock also restores the saved brightness.
- Break the idle with the mouse before the lock: brightness returns to the pre-dim value and no overlay remains.
- Start with backlight below 20 %: the overlay fades in to 50 % as well; start above it and the backlight dim is the only change.
- Set `Dim screen after` longer than the lock timeout: the lock screen dims after that time instead of before the lock.
- `qs -c caelestia ipc call config` / shell reload during the fade restores the saved brightness (no stuck dim after a reload).
