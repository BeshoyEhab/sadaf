pragma Singleton

import QtQuick
import Quickshell
import Caelestia.Config
import qs.services
import qs.utils
import "AppGroups.js" as AppGroups

// Pinned and open apps for the bar.
Singleton {
    id: root

    // The app whose details are shown beside the bar
    property string selected

    readonly property string activeAddress: Hypr.activeToplevel?.address ?? ""
    readonly property var windows: Hypr.toplevels.values.map(t => ({
                address: t.address,
                title: t.title || "",
                cls: t.lastIpcObject?.class ?? "",
                recent: t.lastIpcObject?.focusHistoryID ?? 1000
            }))
    // Emptied when apps are installed or removed
    readonly property var known: {
        DesktopEntries.applications.values;
        return new Map();
    }
    // A pin whose app is gone stays in the settings, not in the bar
    readonly property var list: AppGroups.group(GlobalConfig.bar.apps.pinned, windows, cls => idOf(cls)).filter(a => a.windows.length > 0 || entry(a.id))
    readonly property int shown: Math.min(list.length, GlobalConfig.bar.apps.maxShown)

    function idOf(cls: string): string {
        if (!known.has(cls))
            known.set(cls, DesktopEntries.heuristicLookup(cls)?.id ?? "");
        return known.get(cls);
    }

    function entry(id: string): DesktopEntry {
        DesktopEntries.applications.values;
        return AppGroups.canPin(id) ? DesktopEntries.byId(id) : null;
    }

    function find(id: string): var {
        return list.find(a => a.id === id) ?? null;
    }

    function nameOf(app: var): string {
        return app ? entry(app.id)?.name || app.cls || app.id : "";
    }

    function iconOf(app: var): string {
        return Quickshell.iconPath(app ? entry(app.id)?.icon : "", "image-missing");
    }

    function isActive(app: var): bool {
        return app?.windows.some(w => w.address === activeAddress) ?? false;
    }

    function canPin(app: var): bool {
        return AppGroups.canPin(app?.id ?? "");
    }

    function togglePin(id: string): void {
        GlobalConfig.bar.apps.pinned = AppGroups.toggled(GlobalConfig.bar.apps.pinned, id);
    }

    function focusNext(app: var): void {
        const window = AppGroups.next(app.windows, activeAddress);
        if (window)
            focusWindow(window.address);
    }

    function focusWindow(address: string): void {
        Hypr.dispatch(Hypr.usingLua ? `hl.dsp.focus({ window = "address:0x${address}" })` : `focuswindow address:0x${address}`);
    }

    function closeWindow(address: string): void {
        Hypr.dispatch(Hypr.usingLua ? `hl.dsp.window.close({ window = "address:0x${address}" })` : `closewindow address:0x${address}`);
    }
}
