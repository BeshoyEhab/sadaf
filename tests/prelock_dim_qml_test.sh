#!/usr/bin/env bash
# Structural checks for the inactivity dim: the idle timer, the two-way fade,
# the saved-value restore, and the click-through overlay. Behaviour is verified
# live by the user (wait out the configured inactivity time); this suite only
# pins the wiring.
set -uo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
IDLE="$REPO_DIR/shell/modules/IdleMonitors.qml"
DIM="$REPO_DIR/shell/modules/lock/PreLockDim.qml"
MATH="$REPO_DIR/shell/modules/lock/PreLockDim.js"
CONFIG="$REPO_DIR/shell/plugin/src/Caelestia/Config/generalconfig.hpp"
PAGE="$REPO_DIR/shell/modules/nexus/pages/IdleLockPage.qml"
FAIL=0

ok() { echo "  PASS $1"; }
bad() { echo "  FAIL $1"; FAIL=1; }
has() { grep -qF -- "$2" "$1"; }

echo "═══ prelock_dim_qml ═══"

[[ -f "$DIM" ]] && ok "PreLockDim.qml exists" || bad "PreLockDim.qml missing"
[[ -f "$MATH" ]] && ok "PreLockDim.js exists" || bad "PreLockDim.js missing"

# Config + settings: one inactivity duration, not a lead before the lock.
has "$CONFIG" "dimAfter" && ok "config declares dimAfter" || bad "config lost dimAfter"
! has "$CONFIG" "dimBeforeLock" && ok "config dropped the before-lock timing" || bad "config still has dimBeforeLock"
has "$PAGE" "general.idle.dimAfter" && ok "settings row writes dimAfter" || bad "settings row lost dimAfter"
has "$PAGE" 'qsTr("Dim screen after")' && ok "settings row is labelled as an inactivity time" || bad "settings row label is wrong"
! has "$PAGE" 'text: qsTr("Screen lock")' && ok "no duplicate Screen lock heading" || bad "duplicate Screen lock heading remains"

# Idle wiring: the dim is armed from the same gate as the idle subsystem.
has "$IDLE" "PreLockDim {" && ok "IdleMonitors instantiates PreLockDim" || bad "IdleMonitors lost PreLockDim"
has "$IDLE" "sessionLock: root.lock.lock" && ok "PreLockDim receives the session lock" || bad "PreLockDim lost the session lock"

# Inactivity monitor: an absolute idle duration, independent of the lock.
has "$DIM" "DimMath.dimDelay" && ok "dim derives the inactivity duration" || bad "dim duration is not derived"
has "$DIM" "timeout: root.dimAfter" && ok "companion fires after the inactivity time" || bad "companion timeout is wrong"
! has "$DIM" "leadTime" && ok "no before-lock lead remains" || bad "lead time still exists"
! has "$DIM" "dimTimeout" && ok "no lock-relative timeout remains" || bad "lock-relative timeout still exists"
has "$DIM" "onIsIdleChanged" && ok "idle state drives begin/end" || bad "idle state does not drive begin/end"
# Hyprland resets idle notifications on device input only; keep that documented.
has "$DIM" "device input only" && ok "input-only activity is documented" || bad "input-only activity is undocumented"

# Saved-value restore: exactly the values captured before the fade, resolved
# through the screen so an unplug cannot strand a dead delegate.
has "$DIM" "monitor.brightness" && ok "saved brightness is captured" || bad "saved brightness is not captured"
has "$DIM" "Number.isFinite" && ok "monitors without a backlight are skipped" || bad "NaN brightness is not guarded"
has "$DIM" "Brightness.getMonitorForScreen" && ok "restore resolves the monitor by screen" || bad "restore holds a delegate"
has "$DIM" "setBrightnessSilently(monitor, entry.value)" && ok "saved value is restored" || bad "saved value is not restored"
has "$DIM" "onLockStateChanged" && ok "lock state is observed" || bad "lock state is not observed"
has "$DIM" "if (!root.sessionLock?.locked)" && ok "the dim holds through lock; unlock restores" || bad "lock handling is wrong"
has "$DIM" "Component.onDestruction" && ok "a reload restores the saved value" || bad "a reload can strand the dim"

# Both directions animate over half a second: down to the target, up to the
# saved value.
has "$DIM" "NumberAnimation {" && ok "the fade is animated" || bad "the fade is not animated"
has "$DIM" "DimMath.FADE_MS" && ok "the fade uses the shared duration" || bad "the fade duration is not fixed"
has "$DIM" "fade.to = 1" && ok "the dim fades down" || bad "the dim does not fade down"
has "$DIM" "fade.to = 0" && ok "the restore fades up" || bad "the restore does not fade up"
has "$DIM" "property bool restoring" && ok "the fade has a restore direction" || bad "no restore direction"
has "$DIM" "onFinished" && ok "the restore finishes explicitly" || bad "the restore never finishes"
has "$DIM" "property: \"progress\"" && ok "the animation drives progress" || bad "the animation does not drive progress"
has "$DIM" "dimTarget" && ok "backlight lerps toward the ratio target" || bad "backlight target missing"
has "$DIM" "percent === entry.percent" && ok "hardware calls are deduplicated by percent" || bad "hardware calls are not deduplicated"
has "$DIM" "entry.external" && ok "a user brightness change wins over the restore" || bad "the restore can stomp a user adjustment"

# OSD: only the fade's own writes are silent, so a brightness key still shows.
has "$DIM" "Brightness.suppressOsd = true" && ok "the dim silences its own writes" || bad "the dim does not suppress its writes"
has "$DIM" "Brightness.suppressOsd = false" && ok "suppression is lifted around each write" || bad "suppression is not lifted"
has "$REPO_DIR/shell/services/Brightness.qml" "property bool suppressOsd" && ok "Brightness exposes suppressOsd" || bad "Brightness lost suppressOsd"
has "$REPO_DIR/shell/modules/osd/Wrapper.qml" "Brightness.suppressOsd" && ok "the OSD honours the suppression" || bad "the OSD ignores the suppression"

# Overlay: only for an already-dark original, above everything, no input.
has "$MATH" "if (saved >= OVERLAY_THRESHOLD)" && ok "overlay is gated on the original brightness" || bad "overlay gate changed"
has "$DIM" "WlrLayer.Overlay" && ok "overlay is on the overlay layer" || bad "overlay is not on the overlay layer"
has "$DIM" "ExclusionMode.Ignore" && ok "overlay reserves no space" || bad "overlay reservations changed"
has "$DIM" "mask: Region {}" && ok "overlay is click-through" || bad "overlay is not click-through"
has "$DIM" "overlayFor" && ok "overlay opacity comes from saved values" || bad "overlay opacity source missing"

if [[ $FAIL -ne 0 ]]; then
    echo "RESULT: FAIL (inactivity dim wiring)"
    exit 1
fi
echo "RESULT: PASS (green)"
