pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Caelestia
import Caelestia.Config

// State of the tools on Settings -> Plugins. The work is in scripts/plugins.sh.
// A service, so that closing the page does not cut an installation short.
Singleton {
    id: root

    // id -> { state, login }, see plugins.sh
    property var states: ({})
    readonly property bool loaded: Object.keys(states).length > 0
    // The tool being worked on, and what is being done to it
    property string busyId
    property string busyAction
    // id -> why the last action on it failed
    property var errors: ({})

    readonly property string script: Quickshell.shellPath("scripts/plugins.sh")

    function refresh(): void {
        if (!statusProc.running)
            statusProc.running = true;
    }

    function run(action: string, id: string, option: string): void {
        if (busyId)
            return;
        busyId = id;
        busyAction = action;
        errors = Object.assign({}, errors, {
            [id]: ""
        });
        const args = option ? [action, id, option] : [action, id];
        actionProc.command = ["env", `PLUGIN_TERMINAL=${GlobalConfig.general.apps.terminal[0] ?? ""}`, script, ...args];
        actionProc.running = true;
    }

    Process {
        id: statusProc

        command: [root.script, "status"]
        stdout: StdioCollector {
            onStreamFinished: {
                const next = {};
                for (const line of text.trim().split("\n")) {
                    const [id, state, login] = line.split("|");
                    if (login)
                        next[id] = {
                            state,
                            login
                        };
                }
                root.states = next;
            }
        }
    }

    Process {
        id: actionProc

        stdout: StdioCollector {
            id: actionOut
        }
        onExited: exitCode => { // qmllint disable signal-handler-parameters
            if (exitCode !== 0)
                root.errors = Object.assign({}, root.errors, {
                    [root.busyId]: actionOut.text.trim().split("\n").pop() || qsTr("Something went wrong")
                });
            else if (root.busyAction.startsWith("install"))
                Toaster.toast(qsTr("Plugin installed"), root.busyId, "extension");
            root.busyId = "";
            root.busyAction = "";
            root.refresh();
        }
    }
}
