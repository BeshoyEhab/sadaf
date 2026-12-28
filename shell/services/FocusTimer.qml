pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Caelestia
import "FocusTimer.js" as Rules
import qs.services
import qs.utils

// Work and break periods, with notifications silenced during work.
Singleton {
    id: root

    property var settings: Rules.cleanSettings(null)
    property var state: Rules.idle()
    // Whether "do not disturb" is on because of us, see Rules.silence()
    property string hold: ""
    property bool loaded

    property int left: 0 // ms
    readonly property string phase: state.phase
    readonly property bool active: phase !== "idle"
    readonly property bool paused: active && state.paused
    readonly property bool working: phase === "work" && !state.paused
    readonly property int minutesLeft: Math.ceil(left / 60000)
    readonly property string clock: Strings.clockDuration(Math.ceil(left / 1000))
    readonly property real progress: active ? 1 - left / Math.max(1, Rules.length(phase, settings)) : 0
    readonly property string name: phase === "work" ? qsTr("Focus") : phase === "shortBreak" ? qsTr("Short break") : phase === "longBreak" ? qsTr("Long break") : qsTr("Focus timer")
    readonly property string icon: phase === "shortBreak" || phase === "longBreak" ? "coffee" : "timer"

    function set(key: string, value: var): void {
        const next = Object.assign({}, settings);
        next[key] = value;
        settings = Rules.cleanSettings(next);
        change(state);
    }

    function start(): void {
        if (!active)
            change(Rules.start(settings, Date.now()));
    }

    function stop(): void {
        change(Rules.idle());
    }

    function togglePause(): void {
        if (active)
            change(paused ? Rules.resume(state, Date.now()) : Rules.pause(state, Date.now()));
    }

    function skip(): void {
        if (active)
            change(Rules.next(state, settings, Date.now(), false));
    }

    function change(next: var): void {
        state = next;
        left = Rules.remaining(next, Date.now());
        applySilence();
        save();
    }

    function save(): void {
        file.setText(JSON.stringify({
            settings: settings,
            state: state,
            hold: hold
        }, null, 4));
    }

    function applySilence(): void {
        const r = Rules.silence(hold, state.phase === "work" && !state.paused && settings.silence, Notifs.dnd);
        // First, so that our own change below is not taken for one by hand
        hold = "";
        if (r.set !== undefined)
            Notifs.setDndQuietly(r.set);
        hold = r.hold;
    }

    function tick(): void {
        const r = Rules.tick(state, settings, Date.now());
        if (r.event === "") {
            left = Rules.remaining(state, Date.now());
            return;
        }
        change(r.state);
        if (r.event === "ended")
            announce();
    }

    function announce(): void {
        const minutes = Math.round(Rules.length(phase, settings) / 60000);
        if (phase === "work")
            Toaster.toast(qsTr("Break is over"), paused ? qsTr("Press play to start round %1").arg(state.round) : qsTr("Round %1 of %2, %3 minutes").arg(state.round).arg(settings.rounds).arg(minutes), "timer");
        else
            Toaster.toast(qsTr("Time for a break"), paused ? qsTr("Press play to start it") : qsTr("%1 minutes").arg(minutes), "coffee");
        if (settings.sound)
            Quickshell.execDetached(["sh", "-c", "f=/usr/share/sounds/freedesktop/stereo/complete.oga; pw-play $f || paplay $f"]);
    }

    Connections {
        function onDndChanged(): void {
            if (root.hold !== "ours")
                return;
            root.hold = "theirs";
            root.save();
        }

        target: Notifs
    }

    Timer {
        interval: 1000
        repeat: true
        running: root.loaded && root.active && !root.paused
        onTriggered: root.tick()
    }

    FileView {
        id: file

        path: `${Paths.state}/focus-timer.json`
        printErrors: false
        // Once: later changes of the file are our own
        onLoaded: {
            if (root.loaded)
                return;
            try {
                const d = JSON.parse(text());
                root.settings = Rules.cleanSettings(d.settings);
                root.state = Rules.cleanState(d.state);
                root.hold = ["ours", "theirs"].includes(d.hold) ? d.hold : "";
            } catch (e) {}
            root.loaded = true;
            root.tick();
            root.applySilence();
        }
        onLoadFailed: root.loaded = true
    }

    IpcHandler {
        // Starts, pauses or goes on: for one key
        function toggle(): void {
            root.active ? root.togglePause() : root.start();
        }

        function start(): void {
            root.start();
        }

        function stop(): void {
            root.stop();
        }

        function skip(): void {
            root.skip();
        }

        function state(): string {
            return `phase=${root.phase} round=${root.state.round} paused=${root.paused} left=${root.clock}`;
        }

        target: "focusTimer"
    }
}
