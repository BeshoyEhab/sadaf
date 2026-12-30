.pragma library

// Which apps the bar shows: pinned ones in their own order, then the other open ones.
// Pure, tested in tests/app_groups_test.js.

var OWN = "org.quickshell"; // Settings, Displays, the welcome window, ...

// windows: [{ address, title, cls, recent }], recent is 0 for the one used last
// idOf: finds an app's id for a window class, "" when there is none
function group(pinned, windows, idOf) {
    var list = [], byId = {};
    function add(id, isPinned) {
        if (!id || Object.prototype.hasOwnProperty.call(byId, id))
            return;
        byId[id] = { id: id, pinned: isPinned, cls: "", windows: [] };
        list.push(byId[id]);
    }
    for (var i = 0; i < (pinned || []).length; i++)
        add(pinned[i], true);
    for (var j = 0; j < (windows || []).length; j++) {
        var w = windows[j];
        if (!w || !w.cls || w.cls === OWN)
            continue; // Not told yet, or a window of the shell itself
        var id = idOf(w.cls) || "class:" + w.cls;
        add(id, false);
        byId[id].cls = byId[id].cls || w.cls;
        byId[id].windows.push(w);
    }
    return list;
}

// The window a click leads to: the one used last, or the next when the app is in front
function next(windows, active) {
    if (!windows || windows.length === 0)
        return null;
    for (var i = 0; i < windows.length; i++)
        if (windows[i].address === active)
            return windows[(i + 1) % windows.length];
    var best = windows[0];
    for (var j = 1; j < windows.length; j++)
        if (windows[j].recent < best.recent)
            best = windows[j];
    return best;
}

function toggled(pinned, id) {
    var without = (pinned || []).filter(function (p) { return p !== id; });
    return without.length === (pinned || []).length ? without.concat([id]) : without;
}

// Only an installed app can be started again later
function canPin(id) {
    return !!id && id.indexOf("class:") !== 0;
}
