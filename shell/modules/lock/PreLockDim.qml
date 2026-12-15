import QtQuick
import Quickshell
import Quickshell.Wayland
import Caelestia.Config
import qs.services
import "PreLockDim.js" as DimMath

// Warns that the idle lock is about to engage: for the last `dimBeforeLock`
// seconds of idle time the backlight fades (over two seconds) to 40% of
// whatever it was. When that original level was already under 20% a
// click-through black overlay fades in too, so the screen still visibly
// darkens. Any input restores the exact saved values; so does locking.
//
// The lock timeout entry in `general.idle.timeouts` stays the single source of
// truth: `lockEntry` finds it and `leadSeconds` derives the dim timeout from
// it, so no second list position can drift from the real lock.
Scope {
    id: root

    // The idle subsystem as a whole (inhibitors, media) is armed.
    required property bool enabled
    // The WlSessionLock; locked restores the saved brightness.
    required property var sessionLock

    // [{ monitor, value, percent }] captured once when the fade starts.
    property var saved: []
    property bool dimming: false
    property real progress: 0

    readonly property var lockEntry: DimMath.lockEntry(GlobalConfig.general.idle.timeouts)
    readonly property int lockTimeout: root.lockEntry?.timeout ?? 0
    readonly property int leadTime: DimMath.leadSeconds(root.lockTimeout, GlobalConfig.general.idle.dimBeforeLock)
    readonly property bool armed: root.enabled && (root.lockEntry?.enabled ?? true) && root.leadTime > 0

    function begin(): void {
        if (root.dimming || !root.armed || root.sessionLock?.locked)
            return;

        const entries = [];
        const monitors = Brightness.monitors;
        for (let i = 0; i < monitors.length; i++) {
            const monitor = monitors[i];
            entries.push({
                monitor: monitor,
                value: monitor.brightness,
                percent: Math.round(monitor.brightness * 100),
            });
        }

        // The fade writes brightness many times; the OSD must not pop for
        // each step. User input cancels the dim, which lifts this again.
        Brightness.suppressOsd = true;
        root.saved = entries;
        root.progress = 0;
        root.dimming = true;
        fade.restart();
    }

    function end(): void {
        if (!root.dimming) {
            Brightness.suppressOsd = false;
            return;
        }

        fade.stop();
        root.dimming = false;

        const entries = root.saved;
        for (let i = 0; i < entries.length; i++)
            entries[i].monitor.setBrightness(entries[i].value);

        root.saved = [];
        root.progress = 0;
        Brightness.suppressOsd = false;
    }

    // One hardware call per whole-percent change, never one per animation frame.
    function apply(): void {
        const entries = root.saved;
        for (let i = 0; i < entries.length; i++) {
            const entry = entries[i];
            const value = DimMath.lerp(entry.value, DimMath.dimTarget(entry.value), root.progress);
            const percent = Math.round(value * 100);
            if (percent === entry.percent)
                continue;
            entry.percent = percent;
            entry.monitor.setBrightness(value);
        }
    }

    function overlayFor(screen: ShellScreen): real {
        const entries = root.saved;
        for (let i = 0; i < entries.length; i++) {
            if (entries[i].monitor.modelData === screen)
                return DimMath.overlayOpacity(entries[i].value, root.progress);
        }
        return 0;
    }

    onProgressChanged: {
        if (root.dimming)
            root.apply();
    }

    onArmedChanged: {
        if (!root.armed)
            root.end();
    }

    onLeadTimeChanged: {
        // A lead change cannot retime a running fade; restore instead of
        // leaving a partially dimmed screen at the old level.
        if (root.dimming)
            root.end();
    }

    Connections {
        target: root.sessionLock

        function onLockedChanged(): void {
            if (root.sessionLock?.locked)
                root.end();
        }
    }

    // The companion of the lock IdleMonitor: fires leadTime seconds before it.
    IdleMonitor {
        enabled: root.armed
        timeout: root.leadTime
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
        duration: DimMath.fadeMs(root.leadTime)
        easing.type: Easing.InOutQuad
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
            WlrLayershell.namespace: "caelestia-pre-lock-dim"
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
