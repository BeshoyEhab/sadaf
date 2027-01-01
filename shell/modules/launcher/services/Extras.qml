pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Caelestia.Config
import qs.services
import qs.utils
import "Found.js" as Found

// Open windows and files among the launcher's results.
Singleton {
    id: root

    // Rows for the text last given to findFiles()
    property var files: []
    property string filesFor

    function mix(apps: var, text: string): var {
        if (text.startsWith(GlobalConfig.launcher.specialPrefix))
            return apps;
        return Found.mix(apps, windows(text), filesFor === text ? files : [], text, Apps.aliasScores(Apps.activeQuery(text)), Apps.otherTexts(text));
    }

    function windows(text: string): var {
        if (!GlobalConfig.launcher.showWindows)
            return [];
        const open = Hypr.toplevels.values.map(t => ({
                    address: t.address,
                    title: t.title || "",
                    appClass: t.lastIpcObject?.class ?? "",
                    workspace: t.workspace?.name ?? ""
                }));
        return Found.matchWindows(open, text, Apps.otherTexts(text)).map(w => ({
                    kind: "window",
                    id: `window:${w.address}`,
                    address: w.address,
                    name: w.title || w.appClass,
                    comment: w.workspace.startsWith("special") ? qsTr("Open window") : qsTr("Open window, workspace %1").arg(w.workspace),
                    source: Icons.getAppIcon(w.appClass, "image-missing")
                }));
    }

    function findFiles(text: string): void {
        const special = text.startsWith(GlobalConfig.launcher.specialPrefix) || text.startsWith(GlobalConfig.launcher.actionPrefix);
        const command = GlobalConfig.launcher.showFiles && !special ? Found.fileCommand(text, Paths.home) : null;
        search.running = false;
        if (!command) {
            files = [];
            filesFor = "";
            return;
        }
        search.text = text;
        search.command = command;
        search.running = true;
    }

    function open(row: var): void {
        if (row?.kind === "window")
            Hypr.dispatch(Hypr.usingLua ? `hl.dsp.focus({ window = "address:0x${row.address}" })` : `focuswindow address:0x${row.address}`);
        else if (row?.kind === "file")
            Quickshell.execDetached(["app2unit", "-O", "--", row.path]);
        else
            Apps.launch(row);
    }

    Process {
        id: search

        property string text

        stdout: StdioCollector {
            onStreamFinished: {
                root.files = Found.rankFiles(text, search.text).map(f => ({
                            kind: "file",
                            id: `file:${f.path}`,
                            path: f.path,
                            name: f.name,
                            comment: Paths.shortenHome(f.parent),
                            icon: Found.iconFor(f)
                        }));
                root.filesFor = search.text;
            }
        }
    }
}
