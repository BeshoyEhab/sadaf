.pragma library

// What a ready-made look puts where, read from its file for the small pictures in Settings.
// Pure, tested in tests/looks_test.js.

// Same order as in Settings; every name is a file in assets/looks
var NAMES = "caelestia end4 minimal windows work fancy focus".split(" ");
var EDGES = ["left", "right", "top", "bottom"];
var USUAL = { start: ["logo", "workspaces"], center: ["activeWindow"], end: ["tray", "clock", "statusIcons", "power"] };

function at(from, path, usual) {
    var keys = path.split(".");
    for (var i = 0; i < keys.length; i++) {
        if (from === null || typeof from !== "object" || from[keys[i]] === undefined)
            return usual;
        from = from[keys[i]];
    }
    return from;
}

// What is not in the file has its default, which is given here as the second value
function sketch(text) {
    var settings;
    try {
        settings = JSON.parse(text).look.settings;
    } catch (e) {
        settings = {};
    }
    var frame = at(settings, "layout.surfaces", []).filter(function (s) {
        return s.kind === "frame";
    })[0];
    var regions = {};
    for (var name in USUAL)
        regions[name] = frame ? (frame.regions[name] || []).map(function (w) {
            return w.type;
        }) : USUAL[name];
    return {
        edge: EDGES[at(settings, "bar.positioningEdge", 0)],
        hidden: !at(settings, "bar.persistent", true),
        regions: regions,
        border: at(settings, "border.thickness", 10),
        rounding: at(settings, "border.rounding", 25),
        clear: at(settings, "appearance.transparency.enabled", false),
        clock: at(settings, "background.desktopClock.enabled", false) ? at(settings, "background.desktopClock.clockStyle", "digital") : "",
        bars: at(settings, "background.visualiser.enabled", false)
    };
}
