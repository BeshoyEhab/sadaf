# Pre-lock dim — design

## Intent

`SUPER+/`-style warning before the idle lock: for the last N seconds of idle time the screen visibly darkens, so being locked mid-read is not a surprise. Any input cancels the dim and restores the exact brightness that was there before.

## Goals

- Real backlight dim through the existing `Brightness` service (`brightnessctl` / `ddcutil` / `asdbctl`).
- Remember the brightness before dimming and restore it exactly on activity or on lock.
- Smooth transition: every change is lerped, never a single jump.
- When the dimmed backlight is still too bright to read as "getting darker" (ratio result under a threshold), fade a click-through black overlay on top of the screen as well.
- Lead time editable by the user in Settings → Screen lock.

## Non-goals

- Dimming on manual lock (`SUPER+L` / `caelestia:lock`).
- Changing the DPMS-off or suspend timeouts.
- Per-monitor lead times or per-monitor ratios.
- Saving power (DPMS still owns that).

## Approaches considered

1. **A new entry in `general.idle.timeouts` with a brightness action.** Rejected: the list is a generic user-editable action list; injecting and reordering entries would show up in config, need migration, and can drift from the lock entry.
2. **A companion idle monitor in `IdleMonitors.qml`, derived from the lock timeout entry.** Chosen: one source of truth (`timeouts[0]` lock entry), no new list position, inherits the existing enable/inhibitor/media gates, and the lock action and the dim are driven by the same idle state.
3. **Let `hypridle` dim before lock.** Rejected: `hypridle` is only the resume re-lock fallback here; the shell owns idle timeouts.

## Behaviour

- New config: `general.idle.dimBeforeLock` (int seconds, default `10`, `0` disables). Global property, like the other idle settings.
- The dim only arms when the lock timeout entry is enabled. Effective lead is clamped to `lockTimeout − 1` seconds, and the feature turns off if the lock timeout is `0`.
- At `lockTimeout − dimBeforeLock` seconds of idle, for each monitor in `Brightness.monitors`:
  - Save `brightness` once (`saved`).
  - Target = `saved × 0.4`.
  - Lerp the backlight from `saved` to target over **2 seconds** (or the whole lead when it is shorter), stepping at most every ~100 ms and skipping steps whose rounded percentage is unchanged (hardware calls stay cheap).
- Overlay: when the **saved** brightness was below `0.2` absolute, fade a black overlay from `0` to `0.6` opacity over the same 2 seconds, so an already-dark monitor still visibly darkens. A screen above the threshold dims through the backlight alone and gets no overlay. The overlay is a per-screen, input-transparent `PanelWindow` in `WlrLayer.Overlay` with an empty `mask: Region {}` and `exclusionMode: Ignore`.
- The fade must not pop the brightness OSD: the `Brightness` singleton gets a `suppressOsd` flag that the OSD checks in `onBrightnessChanged`, set while a fade is running and cleared when it ends.
- On activity before lock: stop the lerp, restore `saved` exactly on every monitor, clear the overlay (overlay returns to `0` immediately, brightness restore is immediate too so the user never types on a dim screen).
- On lock: the dim is kept. The lock screen stays at the dimmed backlight (the overlay is hidden while locked), and the first input — a mouse move or the password keystroke — resets idle, ending the fade and restoring the exact saved values. Unlocking is the fallback that guarantees the restore. No dim can start while locked.
- Multi-monitor: every monitor gets its own saved value and target; the overlay covers every screen. Monitors without a controllable backlight only get the overlay path.

## Files

| File | Change |
|---|---|
| `shell/plugin/src/Caelestia/Config/generalconfig.hpp` | `CONFIG_GLOBAL_PROPERTY(int, dimBeforeLock, 10)` in `GeneralIdle` |
| `shell/modules/nexus/pages/IdleLockPage.qml` | "Dim before lock" stepper (0–60 s) under Screen lock |
| `shell/modules/IdleMonitors.qml` | Companion `IdleMonitor` + dim/restore state, lerp timer, per-monitor save map |
| `shell/modules/lock/PreLockDim.qml` (new) | Per-screen click-through overlay window (or an inline `Variants` block if it stays small) |
| `shell/README.md` | Document `dimBeforeLock` in the config example |

## Left to the builder

- Exact easing of the lerp (linear is fine; `Easing.InOutQuad` if it reads better).
- Overlay opacity step size; the value may be tuned during the user's manual test.
- Whether the dim monitor should also respect `respectInhibitors` from the lock entry (it should).

## Verification (user-run)

- Set the lock timeout to 2 minutes and `Dim before lock` to 10 s; leave the machine idle: the backlight fades over 2 s starting 10 s before the lock, then holds; the lock screen appears dimmed.
- Move the mouse or type on the lock screen: brightness returns to the pre-dim value; no overlay remains.
- Unlock without moving (keyboard-only): the unlock also restores the saved brightness.
- Break the idle with the mouse at ~5 s before lock: brightness returns to the pre-dim value and no overlay remains.
- Start with backlight below ~20 %: the overlay fades in as well; start above it and the backlight dim is the only change.
- `qs -c caelestia ipc call config` / shell reload keeps the saved value sane (no stuck dim after a reload).
  Known edge: a reload during the ~10 s fade loses the saved value, because it lives in memory only.
