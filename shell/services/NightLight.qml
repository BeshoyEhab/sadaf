pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import "NightLight.js" as Schedule
import qs.services
import qs.utils

// Warmer screen colours in the evening, through hyprsunset.
Singleton {
    id: root

    // { mode, temperature, from, to }, see NightLight.js
    property var settings: Schedule.clean(null)
    property bool loaded
    property bool available

    property int now: 0
    readonly property bool scheduled: Schedule.scheduled(settings.mode, now, {
        sunrise: Weather.cc?.sunrise ?? "",
        sunset: Weather.cc?.sunset ?? ""
    }, settings)
    // Set by the quick toggle, until the schedule next changes its mind:
    // undefined, true or false
    property var override: undefined
    readonly property bool active: available && (override ?? scheduled)

    // 0 to 1, how warm the screen gets
    readonly property real strength: Schedule.strength(settings.temperature)
    // Shows a strength being chosen for a moment, also while the light is off
    readonly property bool previewing: previewTimer.running
    readonly property bool shown: active || (available && previewing)

    function setStrength(level: real): void {
        previewTimer.restart();
        set("temperature", Schedule.temperatureFor(level));
    }

    function set(key: string, value: var): void {
        // A half-typed time: keep the old one
        if ((key === "from" || key === "to") && Schedule.minutes(value) < 0)
            return;
        const next = Object.assign({}, settings);
        next[key] = value;
        settings = Schedule.clean(next);
        if (key === "mode")
            override = undefined;
        // A slider sends many values a second; save the last one
        saveTimer.restart();
    }

    function save(): void {
        file.setText(JSON.stringify(settings, null, 4));
    }

    function toggle(): void {
        const next = !active;
        override = next === scheduled ? undefined : next;
    }

    function tick(): void {
        const d = new Date();
        now = d.getHours() * 60 + d.getMinutes();
    }

    function apply(): void {
        if (!loaded || !available)
            return;
        // One at a time and in order; the newest wish wins.
        if (applyProc.running) {
            applyProc.again = true;
            return;
        }
        // Built here, not bound: a binding on "active" still has the old value
        // while onActiveChanged runs.
        const wish = available && (previewTimer.running || (override ?? scheduled)) ? settings.temperature.toString() : "off";
        applyProc.command = ["sh", "-c", applyProc.script, "sh", wish];
        applyProc.running = true;
    }

    onScheduledChanged: override = undefined
    onShownChanged: apply()
    onSettingsChanged: if (shown)
        apply()

    Component.onCompleted: tick()

    Component.onDestruction: if (saveTimer.running)
        save()

    Timer {
        id: saveTimer

        interval: 400
        onTriggered: root.save()
    }

    Timer {
        id: previewTimer

        interval: 1500
    }

    Timer {
        interval: 30000
        repeat: true
        running: root.settings.mode === "sun" || root.settings.mode === "hours"
        triggeredOnStart: true
        onTriggered: root.tick()
    }

    Process {
        running: true
        command: ["sh", "-c", "command -v hyprsunset"]
        stdout: StdioCollector {
            onStreamFinished: {
                root.available = text.trim() !== "";
                if (root.active)
                    root.apply();
            }
        }
    }

    // hyprsunset only runs while the light is on. One that was already running
    // is told the new temperature instead of being started twice.
    Process {
        id: applyProc

        property bool again

        readonly property string script: `
            if [ "$1" = off ]; then
                pkill -u "$(id -u)" -x hyprsunset || exit 0
                for i in 1 2 3 4 5 6 7 8 9 10; do
                    pgrep -u "$(id -u)" -x hyprsunset >/dev/null || exit 0
                    sleep 0.1
                done
                exit 1
            fi
            pgrep -u "$(id -u)" -x hyprsunset >/dev/null || setsid -f hyprsunset -t "$1" >/dev/null 2>&1 </dev/null
            for i in 1 2 3 4 5 6 7 8 9 10; do
                [ "$(hyprctl hyprsunset temperature "$1" 2>/dev/null)" = ok ] && exit 0
                sleep 0.2
            done
            exit 1`
        onExited: { // qmllint disable signal-handler-parameters
            if (again) {
                again = false;
                root.apply();
            }
        }
    }

    FileView {
        id: file

        path: `${Paths.state}/night-light.json`
        printErrors: false
        onLoaded: {
            try {
                root.settings = Schedule.clean(JSON.parse(text()));
            } catch (e) {}
            root.loaded = true;
            if (root.active)
                root.apply();
        }
        onLoadFailed: root.loaded = true
    }

    IpcHandler {
        function toggle(): void {
            root.toggle();
        }

        function isActive(): bool {
            return root.active;
        }

        // 0 to 100
        function setStrength(percent: int): void {
            root.setStrength(percent / 100);
        }

        function state(): string {
            return `active=${root.active} mode=${root.settings.mode} temperature=${root.settings.temperature} strength=${Math.round(root.strength * 100)} available=${root.available}`;
        }

        target: "nightLight"
    }
}
