pragma Singleton

import QtQuick

// TEMPORARY spike (Task 1 of the layout-editor plan). It only answers two
// questions that must be proven before the editor is built: are the dock's
// widget rects readable in drawer/screen coordinates, and can the existing
// drawers layer surface be forced to Overlay with a full-screen mask while
// edit mode is on. Deleted when LayoutEditor replaces it.
QtObject {
    id: root

    property bool active: false
    property string screenName: ""
    property var registrations: []

    function register(screenName: string, region: string, host: var): void {
        const next = [];
        for (var i = 0; i < registrations.length; i++) {
            const reg = registrations[i];
            if (reg.screenName !== screenName || reg.region !== region)
                next.push(reg);
        }
        next.push({ screenName: screenName, region: region, host: host });
        registrations = next;
    }

    function unregister(screenName: string): void {
        const next = [];
        for (var i = 0; i < registrations.length; i++) {
            if (registrations[i].screenName !== screenName)
                next.push(registrations[i]);
        }
        registrations = next;
    }

    function frameEntries(host): var {
        const items = [];
        const frames = host.frames || [];
        for (var i = 0; i < frames.length; i++) {
            const frame = frames[i];
            if (!frame)
                continue;
            const p = frame.mapToItem(null, 0, 0);
            items.push({
                instance: frame.item?.instance ?? "",
                type: frame.entryId ?? "",
                x: p.x,
                y: p.y,
                w: frame.width,
                h: frame.height,
                rawIndex: i,
                enabled: true
            });
        }
        return items;
    }

    // One target per registered frame region. `mapToItem(null, …)` maps to the
    // drawers window content item; the surface covers the whole screen at 0,0,
    // so these are screen coordinates.
    function targetsJson(): string {
        const out = [];
        for (var i = 0; i < registrations.length; i++) {
            const reg = registrations[i];
            if (root.screenName && reg.screenName !== root.screenName)
                continue;
            const host = reg.host;
            if (!host)
                continue;
            const origin = host.mapToItem(null, 0, 0);
            const items = root.frameEntries(host);
            out.push({
                surfaceId: "shell",
                region: reg.region,
                kind: "frame",
                orientation: host.orientation,
                x: origin.x,
                y: origin.y,
                w: host.width,
                h: host.height,
                rawCount: items.length,
                items: items
            });
        }
        return JSON.stringify(out);
    }

    function targetAt(x: real, y: real): var {
        const targets = JSON.parse(root.targetsJson());
        // Later registrations sit on top (center before end, etc.).
        for (var i = targets.length - 1; i >= 0; i--) {
            const t = targets[i];
            if (x >= t.x && x < t.x + t.w && y >= t.y && y < t.y + t.h)
                return t;
        }
        return null;
    }
}
