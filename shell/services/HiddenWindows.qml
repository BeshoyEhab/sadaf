pragma Singleton

import QtQuick
import Quickshell
import qs.services
import "HiddenWindows.js" as Hidden

// Windows that changed their size on a hidden workspace draw themselves again, so that the overview
// has the right picture. The rules are in HiddenWindows.js.
Singleton {
    id: root

    property var known: ({})

    function look(): void {
        const windows = (Hypr.toplevels?.values ?? []).filter(t => t.lastIpcObject?.size && !Hypr.isSpecialWorkspace(t.workspace)).map(t => ({
                    address: t.address,
                    wsId: t.workspace?.id ?? 0,
                    size: Array.from(t.lastIpcObject.size),
                    x11: t.lastIpcObject.xwayland ?? false,
                    // Hyprland refuses to resize these, and would bring a hidden one to the front
                    fixed: (t.lastIpcObject.fullscreen ?? 0) !== 0 || (t.lastIpcObject.hidden ?? false)
                }));
        const found = Hidden.look(known, windows, (Hypr.monitors?.values ?? []).map(m => m.activeWorkspace?.id ?? 0));
        known = found.known;
        // Resizing a window by nothing ends its rest, wherever it is
        for (const address of found.wake)
            Hypr.dispatch(Hypr.usingLua ? `hl.dsp.window.resize({ x = 0, y = 0, relative = true, window = "address:0x${address}" })` : `resizewindowpixel 0 0,address:0x${address}`);
    }

    // Hyprland's answer comes a little after the event
    Timer {
        id: soon

        interval: 200
        onTriggered: root.look()
    }

    Connections {
        target: Hypr

        function onToplevelDataChanged(): void {
            soon.restart();
        }

        function onActiveWsIdChanged(): void {
            soon.restart();
        }
    }

    Connections {
        target: Hypr.toplevels

        function onValuesChanged(): void {
            soon.restart();
        }
    }
}
