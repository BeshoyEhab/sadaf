.pragma library

// Which hidden windows still have the picture of an older size (HiddenWindows.qml); tested by
// tests/hidden_windows_test.js. Hyprland lets windows on a hidden workspace rest, so one that
// changes its size there does not draw itself again until someone looks.

// known: { address: "WxH" }, the size each window last drew itself at
// windows: [{ address, wsId, size: [w, h], x11, fixed }]; shown: workspaces someone can see
// One seen for the first time may have changed before the shell started.
// Returns the new `known` and the windows to wake. They count as drawn from then on.
function look(known, windows, shown) {
    const now = {};
    const wake = [];
    for (const w of windows) {
        if (!w.size)
            continue;
        const size = `${w.size[0]}x${w.size[1]}`;
        const before = known[w.address];
        now[w.address] = size;
        // X11 windows are never told to rest
        if (before === size || w.x11 || shown.includes(w.wsId))
            continue;
        if (w.fixed)
            now[w.address] = before ?? "";
        else
            wake.push(w.address);
    }
    return { known: now, wake: wake };
}
