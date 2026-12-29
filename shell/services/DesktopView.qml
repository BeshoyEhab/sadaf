pragma Singleton

import QtQuick
import Quickshell
import qs.services

// Whether anybody can see the desktop, for what is drawn on it: the video, the
// visualiser and the clock rest while nobody can.
Singleton {
    id: root

    property bool locked // Set by Lock.qml

    // On one screen at least. Without an answer from Hyprland it counts as visible,
    // so that nothing stays black.
    readonly property bool visible: !locked && isAnyUncovered(Hypr.monitors?.values ?? [])

    function isAnyUncovered(monitors: var): bool {
        return monitors.length === 0 || monitors.some(m => !Hypr.hasFullscreen(m.activeWorkspace));
    }

    function visibleOn(screen: ShellScreen): bool {
        return !locked && !Hypr.hasFullscreen(Hypr.monitorFor(screen)?.activeWorkspace);
    }

    // Nothing but floating windows
    function emptyOn(screen: ShellScreen): bool {
        return Hypr.monitorFor(screen)?.activeWorkspace?.toplevels?.values.every(t => t.lastIpcObject?.floating) ?? true;
    }
}
