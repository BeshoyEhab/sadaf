.pragma library

// Pure arithmetic for the inactivity dim. No QML types and no imports, so it
// runs under node (tests/prelock_dim_math_test.js) exactly as the shell runs
// it. `PreLockDim.qml` owns the state and the hardware calls; every number and
// selection rule lives here.

// Dim to this fraction of the brightness that was there before the fade.
var DIM_RATIO = 0.3
// When the backlight was already this dark *before* the fade, the physical
// dim cannot read as "getting darker", so the click-through overlay fades in
// as well. Above the threshold the backlight alone is the visible change.
var OVERLAY_THRESHOLD = 0.2
// Overlay opacity at full progress when the threshold applies.
var OVERLAY_MAX = 0.5
// Both directions (dimming and restoring) animate for this long. Short enough
// that input feels instant, long enough that the backlight does not jump.
var FADE_MS = 500

// The idle timeout entry that locks the session, or null when none exists.
// Only its `respectInhibitors` is used now; the dim timing is independent of
// the lock so the user can pick an inactivity duration directly.
function lockEntry(timeouts) {
    var list = timeouts || []
    for (var i = 0; i < list.length; i++) {
        if (list[i] && list[i].idleAction === "lock")
            return list[i]
    }
    return null
}

// Seconds of inactivity before the dim starts. 0 (or anything invalid)
// disables the feature; fractional seconds are floored.
function dimDelay(dimAfter) {
    var value = Math.floor(Number(dimAfter) || 0)
    return value > 0 ? value : 0
}

// Backlight level the fade targets.
function dimTarget(saved) {
    return (Number(saved) || 0) * DIM_RATIO
}

function lerp(from, to, t) {
    var p = Math.max(0, Math.min(1, Number(t) || 0))
    return from + (to - from) * p
}

// Overlay opacity at progress t (0..1). Zero unless the *original* backlight
// was already under the threshold: a screen at normal brightness darkens via
// the backlight alone and must not get a curtain over it.
function overlayOpacity(saved, t) {
    if (saved >= OVERLAY_THRESHOLD)
        return 0
    return OVERLAY_MAX * Math.max(0, Math.min(1, Number(t) || 0))
}
