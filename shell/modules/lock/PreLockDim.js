.pragma library

// Pure arithmetic for the pre-lock dim. No QML types and no imports, so it
// runs under node (tests/prelock_dim_math_test.js) exactly as the shell runs
// it. `PreLockDim.qml` owns the state and the hardware calls; every number and
// selection rule lives here.

// Dim to this fraction of the brightness that was there before the fade.
var DIM_RATIO = 0.4
// When the backlight was already this dark *before* the fade, the physical
// dim cannot read as "getting darker", so the click-through overlay fades in
// as well. Above the threshold the backlight alone is the visible change.
var OVERLAY_THRESHOLD = 0.2
// Overlay opacity at full progress when the threshold applies.
var OVERLAY_MAX = 0.6
// The fade itself takes this long; the lead time only decides when it starts.
var FADE_MS = 2000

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
    if (lead <= 0 || lock <= 1)
        return 0
    return Math.min(lead, lock - 1)
}

// Absolute idle duration at which the fade starts. `IdleMonitor.timeout` is a
// duration, not a countdown to the lock: the companion must fire at
// lockTimeout - lead, or it would dim after `lead` seconds of idle and hold.
function dimTimeout(lockTimeout, lead) {
    var lock = Number(lockTimeout) || 0
    var value = Number(lead) || 0
    if (lock <= 0 || value <= 0 || value >= lock)
        return 0
    return lock - value
}

// Backlight level the fade targets.
function dimTarget(saved) {
    return (Number(saved) || 0) * DIM_RATIO
}

function lerp(from, to, t) {
    var p = Math.max(0, Math.min(1, Number(t) || 0))
    return from + (to - from) * p
}

// Fade duration in milliseconds: two seconds, never longer than the lead
// itself (a one-second lead cannot fade for two).
function fadeMs(leadSeconds) {
    var lead = Number(leadSeconds) || 0
    if (lead <= 0)
        return 0
    return Math.min(FADE_MS, lead * 1000)
}

// Overlay opacity at progress t (0..1). Zero unless the *original* backlight
// was already under the threshold: a screen at normal brightness darkens via
// the backlight alone and must not get a curtain over it.
function overlayOpacity(saved, t) {
    if (saved >= OVERLAY_THRESHOLD)
        return 0
    return OVERLAY_MAX * Math.max(0, Math.min(1, Number(t) || 0))
}
