pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Caelestia

// Runs install.sh for Settings -> Updates. Installing changes the shell's own
// files, which makes the shell reload in the middle, so the job runs on its own
// and leaves its state in a folder; whichever shell is running then reads it.
Singleton {
    id: root

    readonly property string installer: Quickshell.shellPath("scripts/install.sh")
    readonly property string folder: `${Quickshell.env("XDG_RUNTIME_DIR") || "/tmp"}/caelestia-update`

    // "update", "deploy" or "undo"; the last one, also after it ended
    property string action
    property bool running
    property int exitCode: -1
    // What the installer said last, and why it failed
    property string line
    property string reason
    property bool needsRestart
    // Tells this job from the one before; empty after a reload
    property string jobId

    function start(what: string, args: var): void {
        if (running)
            return;
        action = what;
        jobId = Date.now().toString();
        running = true;
        exitCode = -1;
        line = "";
        reason = "";
        needsRestart = false;
        // The new session keeps it alive whatever happens to the shell.
        Quickshell.execDetached(["setsid", "-f", "sh", "-c", `
            d=$1; rm -rf "$d"; mkdir -p "$d"
            echo $$ >"$d/pid"; echo "$2" >"$d/id"; echo "$3" >"$d/action"; shift 3
            "$@" >"$d/log" 2>&1 </dev/null
            echo $? >"$d/code.new"; mv "$d/code.new" "$d/code"`, "sh", folder, jobId, what, installer, ...args]);
        poll.restart();
    }

    function describe(what: string): string {
        if (action !== what)
            return "";
        if (running)
            return line || qsTr("Working…");
        if (exitCode === 0)
            return needsRestart ? qsTr("Done. Restart the shell to finish.") : qsTr("Done");
        return reason ? qsTr("Failed: %1").arg(reason) : qsTr("Failed");
    }

    Component.onCompleted: readProc.running = true

    Timer {
        id: poll

        interval: 700
        repeat: true
        running: root.running
        onTriggered: readProc.running = true
    }

    Process {
        id: readProc

        // The result is reported once, by whichever shell sees it first.
        command: ["sh", "-c", `
            cd "$1" 2>/dev/null && [ -f action ] || exit 0
            text() { sed 's/\\x1b\\[[0-9;]*m//g; s/.*\\r//' log 2>/dev/null | grep -v '^ *$'; }
            echo "ACTION=$(cat action)"; echo "ID=$(cat id)"
            if [ -f code ]; then echo "CODE=$(cat code)"
            elif kill -0 "$(cat pid)" 2>/dev/null; then echo "RUNNING=1"
            else echo "CODE=1"; fi
            [ -f code ] && mkdir seen 2>/dev/null && echo "NEWS=1"
            echo "LINE=$(text | tail -n 1 | sed 's/^ *\\[[^]]*\\] *//' | cut -c1-120)"
            echo "REASON=$(text | grep '^\\[x\\]' | tail -n 1 | cut -c4- | sed 's/^ *//')"
            text | grep -q 'restart the shell' && echo "RESTART=1"
            exit 0`, "sh", root.folder]
        stdout: StdioCollector {
            onStreamFinished: {
                const v = {};
                for (const l of text.split("\n")) {
                    const split = l.indexOf("=");
                    if (split > 0)
                        v[l.slice(0, split)] = l.slice(split + 1);
                }
                // Not written yet: the job is only just starting
                if (!v.ACTION || (root.jobId && v.ID !== root.jobId))
                    return;
                root.action = v.ACTION;
                root.line = v.LINE ?? "";
                root.reason = v.REASON ?? "";
                root.needsRestart = v.RESTART === "1";
                root.exitCode = v.CODE === undefined ? -1 : parseInt(v.CODE);
                root.running = v.RUNNING === "1";
                if (v.NEWS === "1") {
                    if (root.exitCode === 0)
                        Toaster.toast(root.action === "undo" ? qsTr("Update undone") : qsTr("Update installed"), root.describe(root.action), "check_circle", Toast.Success);
                    else
                        Toaster.toast(root.action === "undo" ? qsTr("Could not undo the update") : qsTr("Update failed"), root.reason || qsTr("See Settings, Updates"), "error", Toast.Error);
                }
            }
        }
    }
}
