pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Caelestia.Config
import qs.services
import "PreLockDim.js" as DimMath

// Dims the screen after `general.idle.dimAfter` seconds without input: the
// backlight lerps to 30% of whatever it was, and when the original level was
// already under 20% a click-through black overlay fades in too (up to 50%).
//
// "Input" is literal: Hyprland resets ext-idle-notification on device input
// only (pointer motion, buttons, wheel, gestures, touch, tablet, keyboard keys
// and modifiers). Opening windows, focus changes and IPC dispatches do not
// reset it, so an agent working on the machine cannot keep the screen bright
// or wake it from the dim.
//
// The dim holds through the lock screen. Input fades the saved values back
// over half a second; unlocking is the fallback restore.
Scope {
    id: root

    // The idle subsystem as a whole (inhibitors, media) is armed.
    required property bool enabled
    // The WlSessionLock; unlocking restores the saved brightness.
    required property var sessionLock

    // [{ screen, value, percent, written, external }] captured once when the
    // fade starts. The screen, not the Brightness delegate: an unplug destroys
    // that delegate (a Variants instance) and a stale reference would throw
    // mid-fade.
    property var saved: []
    property bool dimming: false
    property bool restoring: false
    property real progress: 0
    // `apply()` runs on every animation frame; one hardware call per 30 ms is
    // smooth at this fade length and avoids hundreds of process spawns.
    property double lastWrite: 0

    readonly property var lockEntry: DimMath.lockEntry(GlobalConfig.general.idle.timeouts)
    // Inactivity duration that starts the dim, independent of the lock.
    readonly property int dimAfter: DimMath.dimDelay(GlobalConfig.general.idle.dimAfter)
    readonly property bool armed: root.enabled && root.dimAfter > 0

    function setBrightnessSilently(monitor: var, value: real): void {
        // The OSD listens to brightnessChanged synchronously. Suppress only the
        // fade's own writes, so a brightness key pressed during the fade still
        // shows its OSD.
        Brightness.suppressOsd = true;
        try {
            monitor.setBrightness(value);
        } finally {
            Brightness.suppressOsd = false;
        }
    }

    function begin(): void {
        if (root.dimming || root.restoring || !root.armed)
            return;

        const entries = [];
        const monitors = Brightness.monitors;
        for (let i = 0; i < monitors.length; i++) {
            const monitor = monitors[i];
            // A monitor without a controllable backlight reports NaN (a failed
            // `brightnessctl g`); it must be skipped, not driven every frame.
            if (!Number.isFinite(monitor.brightness))
                continue;
            const value = monitor.brightness;
            entries.push({
                screen: monitor.modelData,
                value: value,
                percent: Math.round(value * 100),
                written: value,
                external: false,
            });
        }

        root.saved = entries;
        const before = {};
        for (const entry of entries)
            before[entry.screen.name] = entry.value;
        levels.setText(JSON.stringify(before));
        root.progress = 0;
        root.restoring = false;
        root.dimming = true;
        root.lastWrite = 0;
        fade.stop();
        fade.from = 0;
        fade.to = 1;
        fade.restart();
    }

    function end(): void {
        if (!root.dimming || root.restoring)
            return;

        root.dimming = false;

        // Nothing was written yet: there is nothing to animate back.
        if (root.progress <= 0) {
            root.finishRestore();
            return;
        }

        root.restoring = true;
        root.lastWrite = 0;
        fade.stop();
        fade.from = root.progress;
        fade.to = 0;
        fade.restart();
    }

    function finishRestore(): void {
        const entries = root.saved;
        for (let i = 0; i < entries.length; i++) {
            const entry = entries[i];
            if (entry.external)
                continue;
            const monitor = Brightness.getMonitorForScreen(entry.screen);
            if (!monitor || !Number.isFinite(monitor.brightness))
                continue;
            // A brightness change during the fade wins over the exact restore.
            // DDC writes are queued, so `brightness` may lag; restore it anyway.
            if (!monitor.isDdc && Math.abs(monitor.brightness - entry.written) > 0.005)
                continue;
            root.setBrightnessSilently(monitor, entry.value);
        }

        root.saved = [];
        levels.setText("{}");
        root.restoring = false;
        root.progress = 0;
    }

    // One hardware call per whole-percent change, never one per animation frame.
    function apply(force: bool): void {
        const now = Date.now();
        if (!force && now - root.lastWrite < 30)
            return;
        root.lastWrite = now;

        const entries = root.saved;
        for (let i = 0; i < entries.length; i++) {
            const entry = entries[i];
            if (entry.external)
                continue;
            const monitor = Brightness.getMonitorForScreen(entry.screen);
            if (!monitor || !Number.isFinite(monitor.brightness))
                continue;
            // Someone else changed this backlight (brightness key, bar scroll,
            // IPC): their value wins for the rest of the fade. DDC writes are
            // queued, so `brightness` can lag behind the value we just asked
            // for; only compare immediately-applied backlights.
            if (!monitor.isDdc && Math.abs(monitor.brightness - entry.written) > 0.005) {
                entry.external = true;
                continue;
            }

            const value = DimMath.lerp(entry.value, DimMath.dimTarget(entry.value), root.progress);
            const percent = Math.round(value * 100);
            if (percent === entry.percent)
                continue;
            entry.percent = percent;
            entry.written = value;
            root.setBrightnessSilently(monitor, value);
        }
    }

    function overlayFor(screen: ShellScreen): real {
        // The lock surface is above every layer, but do not keep a mapped
        // curtain behind it: the backlight carries the dim while locked.
        if (root.sessionLock?.locked)
            return 0;
        const entries = root.saved;
        for (let i = 0; i < entries.length; i++) {
            if (entries[i].screen === screen)
                return DimMath.overlayOpacity(entries[i].value, root.progress);
        }
        return 0;
    }

    onProgressChanged: {
        if (root.dimming || root.restoring)
            root.apply(false);
    }

    onArmedChanged: {
        if (!root.armed)
            root.end();
    }

    onDimAfterChanged: {
        // A retimed inactivity threshold cannot retime a running fade; restore
        // instead of leaving a partially dimmed screen at the old level.
        if (root.dimming)
            root.end();
    }

    Connections {
        target: root.sessionLock

        // Locking keeps the dim: the lock screen stays dark until the first
        // input (a mouse move or the password keystroke) resets idle and ends
        // the fade. Unlocking is the fallback restore. `locked` notifies
        // through `lockStateChanged`; there is no `lockedChanged` signal.
        function onLockStateChanged(): void {
            if (!root.sessionLock?.locked)
                root.end();
        }
    }

    Component.onDestruction: {
        // A shell reload during the fade would otherwise strand the backlight
        // at the dimmed level: the saved values only live in this scope.
        for (let i = 0; i < root.saved.length; i++) {
            const monitor = Brightness.getMonitorForScreen(root.saved[i].screen);
            if (monitor)
                monitor.setBrightness(root.saved[i].value);
        }
        if (root.saved.length > 0)
            levels.setText("{}");
    }

    // The levels from before the dim, for a shell that starts after a crash.
    // They would otherwise be lost and the screen would stay dark.
    FileView {
        id: levels

        path: `${Quickshell.env("XDG_RUNTIME_DIR")}/caelestia-dim.json`
        printErrors: false
        blockWrites: true
        onLoaded: {
            try {
                recovery.left = JSON.parse(text());
            } catch (e) {
                return;
            }
            recovery.running = Object.keys(recovery.left).length > 0;
        }
    }

    // The brightness of a screen is known a moment after the start
    Timer {
        id: recovery

        property var left: ({})
        property int tries: 0

        interval: 500
        repeat: true
        onTriggered: {
            for (const monitor of Brightness.monitors) {
                const level = left[monitor.modelData.name];
                // 0 and NaN: not known yet
                if (level === undefined || !(monitor.brightness > 0))
                    continue;
                delete left[monitor.modelData.name];
                // Brighter by now: somebody has set it already
                if (monitor.brightness < level)
                    root.setBrightnessSilently(monitor, level);
            }
            if (Object.keys(left).length > 0 && ++tries < 10)
                return;
            running = false;
            if (!root.dimming)
                levels.setText("{}");
        }
    }

    // The inactivity timer. IdleMonitor is reset by device input only, which
    // is exactly the activity that must cancel the dim.
    IdleMonitor {
        enabled: root.armed
        timeout: root.dimAfter
        respectInhibitors: root.lockEntry?.respectInhibitors ?? true
        onIsIdleChanged: {
            if (isIdle)
                root.begin();
            else
                root.end();
        }
    }

    NumberAnimation {
        id: fade

        target: root
        property: "progress"
        from: 0
        to: 1
        duration: DimMath.FADE_MS
        easing.type: Easing.InOutQuad
        onFinished: {
            if (root.restoring)
                root.finishRestore();
            else if (root.dimming)
                root.apply(true);
        }
    }

    // A layer-shell overlay rather than a surface of its own: it must be above
    // fullscreen windows, and the empty mask means it never takes a click.
    Variants {
        model: Quickshell.screens

        PanelWindow {
            id: shade

            required property ShellScreen modelData
            readonly property real shadeOpacity: root.overlayFor(modelData)

            screen: modelData
            visible: shadeOpacity > 0.001
            color: "transparent"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.exclusionMode: ExclusionMode.Ignore
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
            WlrLayershell.namespace: "caelestia-inactivity-dim"
            mask: Region {}

            anchors.top: true
            anchors.bottom: true
            anchors.left: true
            anchors.right: true

            Rectangle {
                anchors.fill: parent
                color: "black"
                opacity: shade.shadeOpacity
            }
        }
    }
}
