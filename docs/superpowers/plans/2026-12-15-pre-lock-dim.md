# Pre-lock dim Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Dim the backlight (with a lerp and a click-through overlay fallback) for the last N seconds before the idle lock timeout engages, restoring the exact saved brightness on activity or lock.

**Architecture:** A pure `PreLockDim.js` module owns the arithmetic (lock entry lookup, lead clamp, dim target, overlay opacity); a `PreLockDim.qml` scope owns state and the per-screen overlay windows; `IdleMonitors.qml` arms it from the same `general.idle.timeouts` entry that locks.

**Tech Stack:** Quickshell QML singleton/scope components, the `Brightness` service (`brightnessctl`/`ddcutil`/`asdbctl`), the C++ config backend (`CONFIG_GLOBAL_PROPERTY`), Nexus settings rows, node + bash tests.

**Spec:** `docs/superpowers/specs/2026-12-15-pre-lock-dim-design.md`

## Global Constraints

- Dim ratio = `0.4` of the saved brightness; the `0.2` overlay threshold applies to the **saved** (original) level, not the target; overlay max opacity = `0.6`.
- Default lead = `10` seconds, configured by `general.idle.dimBeforeLock`; `0` disables; lead is clamped to `lockTimeout - 1` and the lock must exceed 1 second.
- The fade lasts `2` seconds (capped to the lead), not the whole lead: `IdleMonitor.timeout` is an idle duration, so the companion fires at `lockTimeout - lead`. The fade must not pop the brightness OSD.
- The saved brightness is restored **exactly** on activity and on lock.
- Only the lock timeout entry drives the feature; no manual-lock dim, no DPMS/suspend changes.
- Overlay windows are `WlrLayer.Overlay`, `ExclusionMode.Ignore`, empty `mask: Region {}` (never capture input).
- The deployed copies in `~/.config/quickshell/caelestia/` change with the repo copies (AGENTS.md), and the C++ plugin must be rebuilt for the new config property.

## Review Focus

- A dim armed while the lock entry is disabled or the idle subsystem is inhibited must not dim or leave a stale overlay.
- `brightnessctl`/`ddcutil` must not be called on every animation frame; only on whole-percent changes.
- Locking during the dim keeps the lock screen dimmed; its first input (mouse or password) restores the saved brightness, and unlocking is the fallback restore.
- A mid-dim config change (lead, enable) must not leave a saved value stuck.
- A screen hotplugged mid-dim must not break the fade or restore.

---

### Task 1: Pure dim math

**Files:**
- Create: `shell/modules/lock/PreLockDim.js`
- Test: `tests/prelock_dim_math_test.js`, `tests/prelock_dim_math_test.sh`
- Modify: `tests/run.sh:57` (register after `hyprland_config_test`)

**Interfaces:**
- Produces: `lockEntry(timeouts) -> entry|null`, `leadSeconds(lockTimeout, dimBeforeLock) -> int`, `dimTimeout(lockTimeout, lead) -> int`, `fadeMs(leadSeconds) -> int`, `dimTarget(saved) -> real`, `lerp(from, to, t) -> real`, `overlayOpacity(saved, t) -> real`, and constants `DIM_RATIO`, `OVERLAY_THRESHOLD`, `OVERLAY_MAX`, `FADE_MS`.

- [ ] **Step 1: Write the failing test**

```js
const D = load("PreLockDim.js");
eq(D.lockEntry([{ timeout: 180, idleAction: "dpms off" }, { timeout: 300, idleAction: "lock" }]).timeout, 300, "finds the lock entry");
eq(D.lockEntry([]), null, "no lock entry");
eq(D.leadSeconds(300, 10), 10, "lead is the configured value");
eq(D.leadSeconds(300, 0), 0, "0 disables");
eq(D.leadSeconds(300, 400), 299, "lead is clamped below the lock timeout");
eq(D.leadSeconds(1, 10), 0, "a one-second lock cannot dim");
eq(D.leadSeconds(0, 10), 0, "disabled lock timeout disables the dim");
eq(D.dimTimeout(300, 10), 290, "the companion fires ten seconds before a five-minute lock");
eq(D.dimTimeout(300, 0), 0, "no lead means no dim timeout");
eq(D.dimTimeout(300, 300), 0, "a lead equal to the lock never arms");
eq(D.fadeMs(10), 2000, "the fade lasts two seconds");
eq(D.fadeMs(1), 1000, "the fade never outlasts the lead");
eq(D.dimTarget(0.8), 0.32, "target is 40% of the saved value");
eq(D.lerp(0.8, 0.32, 0.5), 0.56, "lerp midpoint");
eq(D.overlayOpacity(0.8, 1), 0, "no overlay when the original was bright");
eq(D.overlayOpacity(0.2, 1), 0, "an original at the threshold needs no overlay");
eq(D.overlayOpacity(0.1, 0.5), 0.3, "overlay fades to 60% below the threshold");
```

- [ ] **Step 2: Run test to verify it fails**

Run: `node tests/prelock_dim_math_test.js`
Expected: FAIL (`PreLockDim.js` missing).

- [ ] **Step 3: Implement `shell/modules/lock/PreLockDim.js`**

`.pragma library`; pure functions, no QML imports. `lockEntry` picks the first entry whose `idleAction === "lock"`; `leadSeconds` returns `Math.min(n, Math.max(1, lockTimeout - 1))` for positive `n` and `lockTimeout > 0`; `dimTarget` = `saved * 0.4`; `overlayOpacity(saved, t)` = `t * 0.6` when `dimTarget(saved) < 0.2`, else `0`.

- [ ] **Step 4: Run test to verify it passes**

Run: `node tests/prelock_dim_math_test.js`
Expected: PASS.

- [ ] **Step 5: Commit**

```bash
git add shell/modules/lock/PreLockDim.js tests/prelock_dim_math_test.js tests/prelock_dim_math_test.sh tests/run.sh
git commit -m "feat(lock): pre-lock dim math"
```

---

### Task 2: Config property and settings row

**Files:**
- Modify: `shell/plugin/src/Caelestia/Config/generalconfig.hpp:31-32`
- Modify: `shell/modules/nexus/pages/IdleLockPage.qml:44-53`
- Modify: `shell/README.md:373-375`

**Interfaces:**
- Produces: `GlobalConfig.general.idle.dimBeforeLock` (`int`, seconds, default `10`).
- Consumes: nothing.

- [ ] **Step 1: Add the config property**

In `GeneralIdle`, next to `inhibitWhenAudio`:

```cpp
CONFIG_GLOBAL_PROPERTY(int, dimBeforeLock, 10)
```

- [ ] **Step 2: Add the settings row**

In `IdleLockPage.qml`, after the "Lock screen after" `StepperRow`, add a non-first `StepperRow` labelled `qsTr("Dim before lock")` with subtext `qsTr("Seconds the screen dims before the lock screen appears (0 = off)")`, `value: GlobalConfig.general.idle.dimBeforeLock`, `from: 0`, `to: 60`, `stepSize: 1`, `onMoved: v => GlobalConfig.general.idle.dimBeforeLock = Math.round(v)`. The lock row keeps `first: true`; the added row takes no `first`/`last`.

- [ ] **Step 3: Document the default**

Add `"dimBeforeLock": 10,` to the `general.idle` block of the config example in `shell/README.md`.

- [ ] **Step 4: Check the property is referenced everywhere it should be**

Run: `grep -rn "dimBeforeLock" shell/ | wc -l`
Expected: `3` or more (header, page, README).

- [ ] **Step 5: Commit**

```bash
git add shell/plugin/src/Caelestia/Config/generalconfig.hpp shell/modules/nexus/pages/IdleLockPage.qml shell/README.md
git commit -m "feat(config): dimBeforeLock idle setting"
```

---

### Task 3: PreLockDim scope and idle wiring

**Files:**
- Create: `shell/modules/lock/PreLockDim.qml`
- Modify: `shell/modules/IdleMonitors.qml:39-50`
- Test: `tests/prelock_dim_qml_test.sh`, register in `tests/run.sh`

**Interfaces:**
- Consumes: `GlobalConfig.general.idle.{timeouts,dimBeforeLock}`, `Brightness.monitors`, `Brightness.getMonitorForScreen(screen)`, `Quickshell.screens`, the `lock` object's `locked` property.
- Produces: `PreLockDim { enabled: bool; lock: var }` scope with `begin()`, `end()`, `active`, `progress`, and an internal companion `IdleMonitor`.

- [ ] **Step 1: Write the failing structural test**

Assertions against `shell/modules/IdleMonitors.qml` and `shell/modules/lock/PreLockDim.qml`: the helper is imported, `PreLockDim` is instantiated with `enabled`/`lock`, a companion `IdleMonitor` exists with `timeout: root.leadTime`, `begin`/`end` are called from `onIsIdleChanged`, `Brightness.monitors` is iterated, `WlrLayer.Overlay`, `ExclusionMode.Ignore` and `mask: Region {}` appear, and `lock.locked` triggers `end()`.

- [ ] **Step 2: Run it to verify it fails**

Run: `bash tests/prelock_dim_qml_test.sh`
Expected: FAIL (files missing).

- [ ] **Step 3: Implement `PreLockDim.qml`**

A `Scope` with `required property bool enabled`, `required property var lock`, `property bool active`, `property real progress`, `property var saved` (array of `{ monitor, value, percent }`).
`begin()` captures `Brightness.monitors` values and restarts a `NumberAnimation` on `progress` from `0` to `1` over `leadTime * 1000` ms; `onProgressChanged` applies `saved[i].value` → `dimTarget` via `lerp`, calling `monitor.setBrightness` only when the rounded percent differs from `saved[i].percent`. `end()` stops the animation, restores every saved value, clears `saved`, and resets `progress`/`active`.
The companion `IdleMonitor` uses `enabled: root.armed`, `timeout: root.leadTime`, `respectInhibitors` copied from the lock entry, and `onIsIdleChanged: isIdle ? begin() : end()`. `armed` = `enabled && lockEntry && (lockEntry.enabled ?? true) && leadSeconds(...) > 0`. `Connections` on `lock` restore on `locked`; `onEnabledChanged`/`onArmedChanged` restore when either drops.
Overlay: `Variants { model: Quickshell.screens }` of `PanelWindow`s, each with `screen: modelData`, `visible: overlay > 0.001`, `color: "transparent"`, `WlrLayershell.layer: WlrLayer.Overlay`, `WlrLayershell.exclusionMode: ExclusionMode.Ignore`, `WlrLayershell.keyboardFocus: WlrKeyboardFocus.None`, `mask: Region {}`, all four anchors, and a black `Rectangle` at `opacity: overlayOpacity(savedValueFor(modelData), progress)`.

- [ ] **Step 4: Wire it into `IdleMonitors.qml`**

Add `PreLockDim { enabled: root.enabled; lock: root.lock }` after the `LogindManager` block.

- [ ] **Step 5: Run the structural test**

Run: `bash tests/prelock_dim_qml_test.sh`
Expected: PASS.

- [ ] **Step 6: Commit**

```bash
git add shell/modules/lock/PreLockDim.qml shell/modules/IdleMonitors.qml tests/prelock_dim_qml_test.sh tests/run.sh
git commit -m "feat(lock): dim before the idle lock"
```

---

### Task 4: Deploy and build

**Files:**
- Copy: `shell/modules/IdleMonitors.qml`, `shell/modules/lock/PreLockDim.qml`, `shell/modules/lock/PreLockDim.js`, `shell/modules/nexus/pages/IdleLockPage.qml` to `~/.config/quickshell/caelestia/` (same relative paths).
- Build: C++ plugin (new config property).

- [ ] **Step 1: Copy the changed QML/JS into the running config**

- [ ] **Step 2: Rebuild and install the plugin**

Run: `./install.sh --build`
Expected: plugin builds and installs; no compile errors.

- [ ] **Step 3: Restart the shell so the new property exists**

Tell the user to restart (`qs -c caelestia` is daemonized; a full logout/`pkill qs` then restart is needed). Do not restart it for them.

## Verification (user-run; do not run the live idle test yourself)

- Settings → Screen lock shows "Dim before lock"; with lock at 5 min and lead 10 s, the backlight fades from 4:50 over 2 s and the lock screen appears at 5:00 dimmed.
- Move the mouse or type the password on the lock screen: brightness returns to the pre-dim value.
- Move the mouse at ~4:55: brightness returns to the exact pre-dim value, no dark overlay remains.
- Set brightness below 20 % first: the overlay fades in as well; above 20 % the backlight dim is the only change.
- Press SUPER+L during the fade (input): the fade ends, so the manual lock appears at the restored brightness. An idle lock with no input keeps the dim until you touch the lock screen.
- `~/.config/caelestia/shell.json` gains `"dimBeforeLock": 10` under `general.idle`.
