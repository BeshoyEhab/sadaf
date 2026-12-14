.pragma library

// Pure arithmetic for the pre-lock dim. No QML types and no imports, so it
// runs under node (tests/prelock_dim_math_test.js) exactly as the shell runs
// it. `PreLockDim.qml` owns the state and the hardware calls; every number and
// selection rule lives here.

// Dim to this fraction of the brightness that was there before the fade.
var DIM_RATIO = 0.4
// Below this absolute backlight level the physical dim reads as "already
// dark", so the click-through overlay fades in as well.
var OVERLAY_THRESHOLD = 0.2
// Overlay opacity at full progress when the threshold applies.
var OVERLAY_MAX = 0.6

// The idle timeout entry that locks the session, or null when none exists.
// Derived instead of stored: the settings list remains the single source of
// truth and no new list position can drift from the lock entry.
function lockEntry(timeouts) {
    var list = timeouts || []
    for (var i = 0; i < list.length; i++) {
        if (list[i] && list[i].idleAction === "lock")
            return list[i]
    }
    return null
}

// Seconds between the start of the dim and the lock. 0 disables the feature.
// Clamped to lockTimeout - 1 so the dim can always be seen before locking,
// and to at least 1 so a dim never arms for zero seconds.
function leadSeconds(lockTimeout, dimBeforeLock) {
    var lead = Number(dimBeforeLock) || 0
    var lock = Number(lockTimeout) || 0
    if (lead <= 0 || lock <= 0)
        return 0
    return Math.min(lead, Math.max(1, lock - 1))
}

// Backlight level the fade targets.
function dimTarget(saved) {
    return (Number(saved) || 0) * DIM_RATIO
}

function lerp(from, to, t) {
    var p = Math.max(0, Math.min(1, Number(t) || 0))
    return from + (to - from) * p
}

// Overlay opacity at progress t (0..1). Zero unless the dimmed level would
// land under the threshold, which is when the backlight alone cannot read as
// "getting darker".
function overlayOpacity(saved, t) {
    if (dimTarget(saved) >= OVERLAY_THRESHOLD)
        return 0
    return OVERLAY_MAX * Math.max(0, Math.min(1, Number(t) || 0))
}
