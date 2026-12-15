# Inactivity dim Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Dim the backlight (with a two-way 0.5 s lerp and a click-through overlay fallback) after a user-chosen period without **device input**, restoring the exact saved brightness on the next real input or on unlock.

**Architecture:** A pure `PreLockDim.js` module owns the arithmetic (lock entry lookup, inactivity duration, dim target, overlay opacity); a `PreLockDim.qml` scope owns the fade state, the saved values and the per-screen overlay windows; `IdleMonitors.qml` arms it from the same gate as the rest of the idle subsystem.

**Tech Stack:** Quickshell QML scope components, the `Brightness` service (`brightnessctl`/`ddcutil`/`asdbctl`), the C++ config backend (`CONFIG_GLOBAL_PROPERTY`), Nexus settings rows, node + bash tests.

**Spec:** `docs/superpowers/specs/2026-12-15-pre-lock-dim-design.md`

## Global Constraints

- Dim target = `0.3 × saved` brightness; the `0.2` overlay threshold applies to the **saved** (original) level, not the target; overlay max opacity = `0.5`.
- `general.idle.dimAfter` (int seconds, default `30`) is an **absolute inactivity duration**, not a lead before the lock. `0` disables.
- Both directions animate for `FADE_MS = 500` ms: `progress` 0 → 1 dims, 1 → 0 restores.
- Hardware writes happen at most every 30 ms and only when the rounded percent changes; the fade must not pop the brightness OSD.
- The saved brightness is restored **exactly** on input; a brightness change made during the fade wins over the restore.
- The dim holds through the lock screen until the first input; unlocking is the fallback restore.
- Overlay windows are `WlrLayer.Overlay`, `ExclusionMode.Ignore`, empty `mask: Region {}` (never capture input), and hidden while locked.
- The deployed copies in `~/.config/quickshell/caelestia/` change with the repo copies (AGENTS.md), and the C++ plugin must be rebuilt for the new config property.

## Review Focus

- A dim armed while the idle subsystem is inhibited must not dim or leave a stale overlay.
- `brightnessctl`/`ddcutil` must not be called on every animation frame; only on whole-percent changes.
- Locking during the dim keeps the lock screen dimmed; its first input (mouse or password) restores the saved brightness, and unlocking is the fallback restore.
- A mid-dim config change (`dimAfter`, enable) must not leave a saved value stuck.
- A screen hotplugged mid-dim must not break the fade or restore.
- Only device input ends the dim: window opens, focus changes and IPC dispatches must not.

---

### Task 1: Pure dim math

**Files:**
- Create: `shell/modules/lock/PreLockDim.js`
- Test: `tests/prelock_dim_math_test.js`, wrapped by `tests/prelock_dim_math_test.sh`
- Modify: `tests/run.sh` (register after `hyprland_config_test`)

**Interfaces:**
- Produces: `lockEntry(timeouts) -> entry|null`, `dimDelay(dimAfter) -> int`, `dimTarget(saved) -> real`, `lerp(from, to, t) -> real`, `overlayOpacity(saved, t) -> real`, and constants `DIM_RATIO`, `OVERLAY_THRESHOLD`, `OVERLAY_MAX`, `FADE_MS`.

- [x] **Step 1: Write the failing test**

```js
const D = load("PreLockDim.js");
eq(D.lockEntry([{ timeout: 180, idleAction: "dpms off" }, { timeout: 300, idleAction: "lock" }]).timeout, 300, "finds the lock entry");
eq(D.lockEntry([]), null, "no lock entry");
eq(D.dimDelay(30), 30, "dim starts after the configured inactivity time");
eq(D.dimDelay(0), 0, "0 disables");
eq(D.dimDelay(12.9), 12, "fractional seconds are floored");
eq(D.FADE_MS, 500, "the fade lasts half a second in both directions");
eq(D.dimTarget(0.8), 0.24, "target is 30% of the saved value");
eq(D.lerp(0.8, 0.24, 0.5), 0.52, "lerp midpoint");
eq(D.overlayOpacity(0.8, 1), 0, "no overlay when the original was bright");
eq(D.overlayOpacity(0.2, 1), 0, "an original at the threshold needs no overlay");
eq(D.overlayOpacity(0.1, 1), 0.5, "overlay reaches 50% below the threshold");
```

- [x] **Step 2: Run test to verify it fails**

Run: `node tests/prelock_dim_math_test.js`
Expected: FAIL (`PreLockDim.js` missing).

- [x] **Step 3: Implement `shell/modules/lock/PreLockDim.js`**

`.pragma library`; pure functions, no QML imports. `lockEntry` picks the first entry whose `idleAction === "lock"` (only `respectInhibitors` is consumed). `dimDelay` floors the value and treats anything `<= 0` as disabled. `dimTarget` = `saved * 0.3`. `overlayOpacity(saved, t)` = `t * 0.5` when `saved < 0.2`, else `0`.

- [x] **Step 4: Run test to verify it passes**

Run: `node tests/prelock_dim_math_test.js`
Expected: PASS.

- [x] **Step 5: Commit**

```bash
git add shell/modules/lock/PreLockDim.js tests/prelock_dim_math_test.js tests/prelock_dim_math_test.sh tests/run.sh
git commit -m "feat(lock): inactivity dim math"
```

---

### Task 2: Config property and settings row

**Files:**
- Modify: `shell/plugin/src/Caelestia/Config/generalconfig.hpp` (`GeneralIdle`)
- Modify: `shell/modules/nexus/pages/IdleLockPage.qml`
- Modify: `shell/README.md` (config example)

**Interfaces:**
- Produces: `GlobalConfig.general.idle.dimAfter` (`int`, seconds, default `30`).
- Consumes: nothing.

- [x] **Step 1: Add the config property**

```cpp
CONFIG_GLOBAL_PROPERTY(int, dimAfter, 30)
```

- [x] **Step 2: Add the settings row**

In `IdleLockPage.qml`, after the "Lock screen after" `StepperRow`, add a `StepperRow` labelled `qsTr("Dim screen after")`, subtext `qsTr("Seconds of inactivity before the screen dims (0 = off)")`, `from: 0`, `to: 600`, `stepSize: 5`. Drop the redundant "Screen lock" `SectionHeader`: the page title already reads "Screen lock".

- [x] **Step 3: Document the default**

Add `"dimAfter": 30,` to the `general.idle` block of the config example in `shell/README.md`.

- [x] **Step 4: Check the property is referenced everywhere it should be**

Run: `grep -rn "dimAfter" shell/ | wc -l`
Expected: `4` or more (header, page, README, PreLockDim.qml).

- [x] **Step 5: Commit**

```bash
git add shell/plugin/src/Caelestia/Config/generalconfig.hpp shell/modules/nexus/pages/IdleLockPage.qml shell/README.md
git commit -m "feat(config): dimAfter inactivity setting"
```

---

### Task 3: PreLockDim scope and idle wiring

**Files:**
- Create: `shell/modules/lock/PreLockDim.qml`
- Modify: `shell/modules/IdleMonitors.qml`
- Test: `tests/prelock_dim_qml_test.sh`, register in `tests/run.sh`

**Interfaces:**
- Consumes: `GlobalConfig.general.idle.{timeouts,dimAfter}`, `Brightness.monitors`, `Brightness.getMonitorForScreen(screen)`, `Brightness.suppressOsd`, `Quickshell.screens`, the `WlSessionLock`'s `locked`/`lockStateChanged`.
- Produces: `PreLockDim { enabled: bool; sessionLock: var }` scope with `begin()`, `end()`, `dimming`, `restoring`, `progress`, and an internal `IdleMonitor`.

- [x] **Step 1: Write the failing structural test**

Assertions against `shell/modules/IdleMonitors.qml` and `shell/modules/lock/PreLockDim.qml`: `DimMath.dimDelay` derives the duration, the companion `IdleMonitor` uses `timeout: root.dimAfter`, `onIsIdleChanged` drives `begin`/`end`, both fade directions exist, `Brightness.monitors` is iterated with a NaN guard, the restore resolves the monitor by screen, OSD suppression is set and cleared, `WlrLayer.Overlay`/`ExclusionMode.Ignore`/`mask: Region {}` appear, and the lock holds the dim until unlock.

- [x] **Step 2: Run it to verify it fails**

Run: `bash tests/prelock_dim_qml_test.sh`
Expected: FAIL (files missing).

- [x] **Step 3: Implement `PreLockDim.qml`**

A `Scope` with `required property bool enabled`, `required property var sessionLock`, `property var saved` (array of `{ screen, value, percent, written, external }`), `property bool dimming`, `property bool restoring`, `property real progress`, `property double lastWrite`.

- `begin()` re-checks `armed`, captures each finite `Brightness.monitors[i].brightness` keyed by screen, resets `progress` and starts the `NumberAnimation` from 0 to 1.
- `end()` flips `dimming` off; when nothing was written it finishes immediately, otherwise it reverses the animation from the current `progress` to 0.
- `finishRestore()` writes `entry.value` back for every entry that was not taken over by an external change, then clears `saved`.
- `apply(force)` throttles to 30 ms, skips entries whose rounded percent is unchanged, and marks an entry `external` when its backlight no longer matches what the fade last wrote (non-DDC only — DDC writes are queued and lag).
- `overlayFor(screen)` returns 0 while locked, else `overlayOpacity(savedValue, progress)`.
- `Connections` on `sessionLock` restore only when the lock is released; `onArmedChanged`/`onDimAfterChanged` restore when the feature loses its timer.
- `Component.onDestruction` restores the saved values so a shell reload cannot strand the dim.
- Overlay: `Variants { model: Quickshell.screens }` of `PanelWindow`s, each with `screen: modelData`, `visible: opacity > 0.001`, `color: "transparent"`, `WlrLayershell.layer: WlrLayer.Overlay`, `WlrLayershell.exclusionMode: ExclusionMode.Ignore`, `WlrLayershell.keyboardFocus: WlrKeyboardFocus.None`, `mask: Region {}`, all four anchors, and a black `Rectangle` at the computed opacity.

- [x] **Step 4: Wire it into `IdleMonitors.qml`**

Add `PreLockDim { enabled: root.enabled; sessionLock: root.lock.lock }` after the `LogindManager` block.

- [x] **Step 5: Run the structural test**

Run: `bash tests/prelock_dim_qml_test.sh`
Expected: PASS.

- [x] **Step 6: Commit**

```bash
git add shell/modules/lock/PreLockDim.qml shell/modules/IdleMonitors.qml tests/prelock_dim_qml_test.sh tests/run.sh
git commit -m "feat(lock): inactivity dim with a two-way fade"
```

---

### Task 4: Deploy and build

**Files:**
- Copy: `shell/modules/lock/PreLockDim.qml`, `shell/modules/lock/PreLockDim.js`, `shell/modules/nexus/pages/IdleLockPage.qml`, `shell/services/Brightness.qml`, `shell/modules/osd/Wrapper.qml` to `~/.config/quickshell/caelestia/` (same relative paths).
- Build: C++ plugin (renamed config property).

- [ ] **Step 1: Copy the changed QML/JS into the running config**

- [ ] **Step 2: Rebuild and install the plugin**

Run: `./install.sh --build`
Expected: plugin builds and installs; no compile errors.

- [ ] **Step 3: Restart the shell so the new property exists**

Tell the user to restart (`caelestia shell -r`). Do not restart it for them.

## Verification (user-run; do not run the live idle test yourself)

- Settings → Screen lock shows "Dim screen after"; the redundant "Screen lock" heading is gone.
- Set `Dim screen after` to 10 s and leave the machine idle: the backlight fades down over half a second after 10 s and holds.
- Move the mouse or type: the backlight fades back up over half a second to the exact pre-dim value.
- With the lock timeout at 1 minute, the lock screen appears dimmed; the first mouse move or password keystroke fades the brightness back up.
- Unlock without moving (keyboard-only): the unlock also restores the saved brightness.
- Start below 20 % brightness: the overlay fades in to 50 % as well; start above it and the backlight dim is the only change.
- Open a window / run a command from another machine (no real input): the dim must stay.
- Press a brightness key during the fade: the OSD appears normally and that brightness wins.
- `caelestia shell -r` during the fade: the saved brightness comes back (no stuck dim).
