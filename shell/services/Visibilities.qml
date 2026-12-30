pragma Singleton

import Quickshell
import qs.components
import qs.services

Singleton {
    property var screens: new Map()
    property var bars: new Map()
    property int loads // A Map does not tell when it changes

    // Keyed by screen name, not by the Hyprland monitor object: the frame
    // registers during startup, when `monitorFor(screen)` can still be null,
    // and an object key can never be matched by `focusedMonitor` afterwards.
    // Only the frame registers here — a window or panel surface owns its own
    // DrawerVisibilities for its widgets, but registering it would replace the
    // frame's entry with a short-lived object and break every shortcut.
    function load(screen: ShellScreen, visibilities: DrawerVisibilities): void {
        if (!screen)
            return;
        screens.set(screen.name, visibilities);
        loads++;
    }

    // What a widget outside the frame opens and closes: the panels of its screen
    function forScreen(screen: ShellScreen): DrawerVisibilities {
        return loads && screen ? screens.get(screen.name) ?? null : null;
    }

    function getForActive(): DrawerVisibilities {
        const monitor = Hypr.focusedMonitor;
        if (monitor) {
            const found = screens.get(monitor.name);
            if (found)
                return found;
        }
        // Single-monitor fallback (and startup, before focus is reported).
        const values = [...screens.values()];
        return values.length === 1 ? values[0] : null;
    }
}
