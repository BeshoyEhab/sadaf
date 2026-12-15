#!/usr/bin/env bash
# Structural checks for the pre-lock dim: the idle companion, the saved-value
# restore, and the click-through overlay. Behaviour is verified live by the
# user (idle for the lock timeout); this suite only pins the wiring.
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

# Config + settings
has "$CONFIG" "dimBeforeLock" && ok "config declares dimBeforeLock" || bad "config lost dimBeforeLock"
has "$PAGE" "general.idle.dimBeforeLock" && ok "settings row writes dimBeforeLock" || bad "settings row lost dimBeforeLock"

# Idle wiring: the dim is armed from the same gate as the lock monitors.
has "$IDLE" "PreLockDim {" && ok "IdleMonitors instantiates PreLockDim" || bad "IdleMonitors lost PreLockDim"
has "$IDLE" "sessionLock: root.lock.lock" && ok "PreLockDim receives the session lock" || bad "PreLockDim lost the session lock"

# Companion monitor: derived from the lock entry, not a stored timeout, and
# armed at lockTimeout - lead (IdleMonitor.timeout is an idle duration).
has "$DIM" "DimMath.lockEntry" && ok "dim derives the lock entry" || bad "dim does not derive the lock entry"
has "$DIM" "DimMath.leadSeconds" && ok "dim derives the lead" || bad "dim does not derive the lead"
has "$DIM" "DimMath.dimTimeout" && ok "dim derives the absolute idle threshold" || bad "dim does not derive the idle threshold"
has "$DIM" "IdleMonitor {" && ok "companion IdleMonitor exists" || bad "companion IdleMonitor missing"
has "$DIM" "timeout: root.dimTimeout" && ok "companion fires at lock minus lead" || bad "companion timeout is wrong"
has "$DIM" "onIsIdleChanged" && ok "idle state drives begin/end" || bad "idle state does not drive begin/end"

# Saved-value restore: exactly the values captured before the fade, resolved
# through the screen so an unplug cannot strand a dead delegate.
has "$DIM" "monitor.brightness" && ok "saved brightness is captured" || bad "saved brightness is not captured"
has "$DIM" "Number.isFinite" && ok "monitors without a backlight are skipped" || bad "NaN brightness is not guarded"
has "$DIM" "Brightness.getMonitorForScreen" && ok "restore resolves the monitor by screen" || bad "restore holds a delegate"
has "$DIM" "setBrightness(entries[i].value)" && ok "saved value is restored" || bad "saved value is not restored"
has "$DIM" "onLockStateChanged" && ok "lock state is observed" || bad "lock state is not observed"
has "$DIM" "if (!root.sessionLock?.locked)" && ok "the dim holds through lock; unlock restores" || bad "lock handling is wrong"
has "$DIM" "if (root.sessionLock?.locked)" && ok "no dim starts while locked" || bad "dim can start while locked"
has "$DIM" "Component.onDestruction" && ok "destruction lifts the OSD suppression" || bad "destruction can strand suppression"
has "$DIM" "if (!root.armed)" && ok "disarming restores the saved value" || bad "disarming leaves a dim"

# A fade, not a jump: progress is animated over two seconds and the backlight
# follows it. The pre-lock dim must not pop the brightness OSD.
has "$DIM" "NumberAnimation {" && ok "the fade is animated" || bad "the fade is not animated"
has "$DIM" "DimMath.fadeMs" && ok "the fade is two seconds, capped by the lead" || bad "the fade duration is not fixed"
has "$DIM" "Brightness.suppressOsd = true" && ok "the dim suppresses the OSD" || bad "the dim does not suppress the OSD"
has "$REPO_DIR/shell/services/Brightness.qml" "property bool suppressOsd" && ok "Brightness exposes suppressOsd" || bad "Brightness lost suppressOsd"
has "$REPO_DIR/shell/modules/osd/Wrapper.qml" "Brightness.suppressOsd" && ok "the OSD honours the suppression" || bad "the OSD ignores the suppression"
has "$DIM" "property: \"progress\"" && ok "the animation drives progress" || bad "the animation does not drive progress"
has "$DIM" "dimTarget" && ok "backlight lerps toward the ratio target" || bad "backlight target missing"
has "$DIM" "percent === entry.percent" && ok "hardware calls are deduplicated by percent" || bad "hardware calls are not deduplicated"

# Overlay: only for an already-dark original, above everything, no input.
has "$MATH" "if (saved >= OVERLAY_THRESHOLD)" && ok "overlay is gated on the original brightness" || bad "overlay gate changed"
has "$DIM" "WlrLayer.Overlay" && ok "overlay is on the overlay layer" || bad "overlay is not on the overlay layer"
has "$DIM" "ExclusionMode.Ignore" && ok "overlay reserves no space" || bad "overlay reservations changed"
has "$DIM" "mask: Region {}" && ok "overlay is click-through" || bad "overlay is not click-through"
has "$DIM" "overlayFor" && ok "overlay opacity comes from saved values" || bad "overlay opacity source missing"

if [[ $FAIL -ne 0 ]]; then
    echo "RESULT: FAIL (pre-lock dim wiring)"
    exit 1
fi
echo "RESULT: PASS (green)"
