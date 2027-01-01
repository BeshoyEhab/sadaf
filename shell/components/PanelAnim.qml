import Caelestia.Config

// Panels and the bar sliding in and out: 0.3 s, slow enough to see where they come from. Follows
// `appearance.anim.durations.scale`. Without the swing of Anim.
Anim {
    duration: Tokens.anim.durations.expressiveDefaultSpatial * 0.6
    easing: Tokens.anim.standardDecel
}
