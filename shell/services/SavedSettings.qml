pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Caelestia
import qs.utils

// Settings in one file, for Settings -> Backup & sharing. The work, and the rules about what a
// file may bring along, are in the sadaf command (plugin/src/sadaf/settings.cpp and look.cpp).
Singleton {
    id: root

    readonly property bool busy: proc.running
    property string action // The last thing done: save, show, load or undo
    property string error
    // Where the last file was saved, and what was left out of it
    property string savedTo
    property int leftOut
    // The opened file: { path, kind, made, parts, scheme, files }, or null
    property var opened: null
    readonly property bool canUndo: undoFile.loaded

    function save(onlyLook: bool): void {
        run("save", onlyLook ? ["--look"] : []);
    }

    function open(path: string): void {
        opened = null;
        proc.path = path;
        run("show", [path]);
    }

    function load(everything: bool): void {
        if (opened)
            run("load", everything ? ["--everything", opened.path] : [opened.path]);
    }

    // The looks someone keeps, one file each
    readonly property string looksDir: `${Paths.config}/looks`

    // A look from a file. The arrangement of now is kept among the own looks when it is not one of them
    function use(path: string): void {
        run("load", ["--keep", looksDir, path]);
    }

    function keepLook(name: string): void {
        run("save", ["--look", `${looksDir}/${name}.sadaf`]);
    }

    function undo(): void {
        run("undo", []);
    }

    function forget(): void {
        opened = null;
        error = "";
        savedTo = "";
    }

    function run(what: string, args: list<string>): void {
        if (proc.running)
            return;
        action = what;
        error = "";
        savedTo = "";
        proc.command = [Paths.cli, "settings", what, ...args];
        proc.running = true;
    }

    function done(text: string): void {
        const lines = text.trim().split("\n");
        if (action === "save") {
            savedTo = lines[lines.length - 1];
            leftOut = lines.length - 1;
        } else if (action === "show") {
            opened = Object.assign(JSON.parse(text), {
                path: proc.path
            });
        } else {
            opened = null;
            Toaster.toast(action === "undo" ? qsTr("Back to your settings from before") : qsTr("Settings loaded"), action === "undo" ? "" : qsTr("You can undo this in Settings"), "settings_backup_restore");
        }
    }

    Process {
        id: proc

        property string path

        stdout: StdioCollector {
            id: out
        }
        stderr: StdioCollector {
            id: err
        }
        onExited: exitCode => { // qmllint disable signal-handler-parameters
            if (exitCode === 0)
                root.done(out.text);
            else
                root.error = err.text.trim().split("\n").pop().replace(/\x1b\[[0-9;]*m/g, "").replace(/^:: Error: /, "") || qsTr("Something went wrong");
            undoFile.reload();
        }
    }

    FileView {
        id: undoFile

        path: `${Paths.state}/settings-undo.json`
        printErrors: false
    }
}
