.pragma library

// How large the panels are. Pure, tested in tests/panel_sizes_test.js.

// What can be changed, and how far. "rows" is the number of results.
var KNOBS = {
    dashboard: { scale: [0.7, 1.6], widthScale: [0.9, 1.6], heightScale: [1, 1.6] },
    launcher: { scale: [0.7, 1.6], widthScale: [0.6, 1.8], maxShown: [3, 15] },
    sidebar: { scale: [0.7, 1.6], widthScale: [0.8, 1.8] },
    utilities: { scale: [0.7, 1.6], widthScale: [0.8, 1.8] },
    session: { scale: [0.6, 2] },
    osd: { scale: [0.6, 2], heightScale: [0.6, 2.5] },
    popouts: { scale: [0.7, 1.6] } // Those of the taskbar
};

// The usual size in pixels. Of the dashboard the widest tab, and the narrowest form at a side
var BASE = {
    dashboard: { w: 1032, h: 560 }, launcher: { w: 632, h: 200 }, sidebar: { w: 430, h: 400 },
    utilities: { w: 430, h: 400 }, session: { w: 112, h: 500 }, osd: { w: 62, h: 530 },
    popouts: { w: 400, h: 560 }
};
// One choice for all of them
var ALL = { small: 0.85, normal: 1, large: 1.2 };
var COLUMN = { w: 432, h: 560 }, FLAT = { w: 610, h: 62 };

function knobs(name) {
    return Object.keys(KNOBS[name]);
}

function limits(name, knob) {
    return KNOBS[name][knob];
}

// Which of them it is, or "" when the scales differ
function allOf(scales) {
    for (var name in ALL)
        if (scales.every(function (s) { return Math.abs(s - ALL[name]) < 0.001; }))
            return name;
    return "";
}

function clamp(value, range) {
    return typeof value === "number" && isFinite(value) ? Math.max(range[0], Math.min(range[1], value)) : 1;
}

function base(name, side) {
    if (name === "session" && !side)
        return { w: BASE.session.h, h: BASE.session.w };
    return name === "dashboard" && side ? COLUMN : name === "osd" && !side ? FLAT : BASE[name];
}

// What is used: the wish, but never more than the screen has room for. W, H: the space beside the bar
function used(name, wish, side, W, H) {
    var k = KNOBS[name], b = base(name, side);
    var scale = clamp(wish.scale, k.scale);
    if (W > 0 && H > 0)
        scale = Math.max(Math.min(scale, 1), Math.min(scale, W / b.w, H / b.h));
    var width = k.widthScale ? clamp(wish.widthScale, k.widthScale) : 1;
    if (W > 0)
        width = Math.max(Math.min(width, 1), Math.min(width, W / (b.w * scale)));
    var height = k.heightScale ? clamp(wish.heightScale, k.heightScale) : 1;
    var room = name === "osd" && !side ? W / (b.w * scale) : H / (b.h * scale); // What lies flat gets longer
    if (room > 0)
        height = Math.max(Math.min(height, 1), Math.min(height, room));
    return { scale: scale, width: width, height: height };
}
