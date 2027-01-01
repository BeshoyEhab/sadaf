import Caelestia.Config

// Panels and the bar sliding in and out: 0.1 s, so that nobody waits for them. Follows
// `appearance.anim.durations.scale`. Without the swing of Anim, which is only a twitch at this speed.
Anim {
    duration: Tokens.anim.durations.expressiveDefaultSpatial / 5
    easing: Tokens.anim.standardDecel
}
