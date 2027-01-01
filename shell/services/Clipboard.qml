pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Caelestia.Config
import qs.services
import qs.utils
import "ClipRows.js" as ClipRows

// The clipboard history, and its window, where the emojis are the other tab (Emojis.qml).
// scripts/clipboard.sh stores and pastes, modules/clipboard shows it.
Singleton {
    id: root

    readonly property bool enabled: GlobalConfig.services.clipboardHistory
    readonly property string script: `${Quickshell.shellDir}/scripts/clipboard.sh`
    readonly property var environment: ({
            CLIPBOARD_ITEMS: String(GlobalConfig.services.clipboardItems)
        })

    property bool opened
    property string tab: "clips" // or "emojis"
    property string target // The window to paste into
    property string query
    property var all: []
    property bool loaded
    readonly property var rows: ClipRows.filter(all, query, qsTr("picture"))
    signal arriving // Right before the list changes
    property var waiting: [] // Changes, one after the other

    // How the window was left: { width, height, preview }
    property var look: ({})
    readonly property bool preview: look.preview === true

    function open(which: string): void {
        tab = which;
        const address = Hypr.activeToplevel?.address ?? "";
        target = address ? `0x${address}` : "";
        query = "";
        if (which === "emojis")
            Emojis.start();
        reload();
        opened = true;
    }

    function close(): void {
        if (!opened)
            return;
        opened = false;
        change(["tidy"]);
    }

    // The key of the other tab goes there
    function toggle(which: string): void {
        if (!opened)
            open(which);
        else if (tab === which)
            close();
        else
            show(which);
    }

    function show(which: string): void {
        if (which === "emojis")
            Emojis.start();
        tab = which;
    }

    // Each tab opens in its own size
    function sizeOf(which: string): var {
        return (which === "emojis" ? look.emojis : look) ?? {};
    }

    function keepSize(width: real, height: real): void {
        const size = {
            width,
            height
        };
        remember(tab === "emojis" ? {
            emojis: size
        } : size);
    }

    function reload(): void {
        if (reader.running)
            reader.again = true;
        else
            reader.running = true;
    }

    // Not a Process: it has to go on when the window is gone
    function use(id: string, paste: bool): void {
        close();
        Quickshell.execDetached([script, ...(paste ? ["paste", target] : ["copy"]), id]);
    }

    // Not kept in the history
    function pasteText(text: string): void {
        close();
        Quickshell.execDetached([script, "paste-text", target, text]);
    }

    function change(args: var): void {
        waiting = [...waiting, args];
        next();
    }

    // Text for "edit <id>" or "new"
    function write(args: var, text: string): void {
        change([...args, {
                text
            }]);
    }

    function remember(changes: var): void {
        const next = Object.assign({}, look, changes);
        if (JSON.stringify(next) === JSON.stringify(look))
            return;
        look = next;
        lookFile.setText(JSON.stringify(look));
    }

    function next(): void {
        if (changer.running || waiting.length === 0)
            return;
        const args = waiting[0];
        waiting = waiting.slice(1);
        changer.input = args.find(a => a.text !== undefined)?.text ?? "";
        changer.command = [script, ...args.filter(a => typeof a === "string")];
        changer.stdinEnabled = true;
        changer.running = true;
    }

    Process {
        id: changer

        property string input

        environment: root.environment
        onStarted: {
            if (input)
                write(input);
            input = "";
            stdinEnabled = false; // The end of the text
        }
        onExited: {
            if (root.waiting.length > 0)
                Qt.callLater(root.next);
            else if (root.opened)
                root.reload();
        }
    }

    Process {
        id: reader

        property bool again

        command: [root.script, "list"]
        environment: root.environment
        stdout: StdioCollector {
            onStreamFinished: {
                root.arriving();
                root.all = ClipRows.parse(text);
                root.loaded = true;
            }
        }
        onExited: {
            if (again)
                Qt.callLater(root.reload);
            again = false;
        }
    }

    FileView {
        id: lookFile

        path: `${Paths.state}/clipboard-window.json`
        blockLoading: true
        printErrors: false
        Component.onCompleted: {
            try {
                const saved = JSON.parse(text());
                if (saved && typeof saved === "object")
                    root.look = saved;
            } catch (e) {}
        }
    }

    // Ends with the shell, also after a crash
    Process {
        id: watcher

        property real startedAt

        running: root.enabled
        command: ["setpriv", "--pdeathsig", "TERM", "wl-paste", "--watch", root.script, "keep"]
        environment: root.environment
        onStarted: startedAt = Date.now()
        onExited: {
            // Slower and slower when it cannot run at all
            restart.interval = Date.now() - startedAt > 10000 ? 3000 : Math.min(restart.interval * 2, 300000);
            restart.start();
        }
    }

    // Startup scripts for other clipboard programs like to end every wl-paste
    Timer {
        id: restart

        interval: 3000
        onTriggered: watcher.running = Qt.binding(() => root.enabled)
    }

    IpcHandler {
        function open(): void {
            root.open("clips");
        }

        function emojis(): void {
            root.open("emojis");
        }

        function close(): void {
            root.close();
        }

        function toggle(): void {
            root.toggle("clips");
        }

        function state(): string {
            return `open=${root.opened} tab=${root.tab} rows=${root.rows.length} watching=${watcher.running} size=${root.look.width ?? 0}x${root.look.height ?? 0}`;
        }

        target: "clipboard"
    }
}
