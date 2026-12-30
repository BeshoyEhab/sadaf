pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Services.Pipewire
import Caelestia.Services
import qs.services
import "InUse.js" as Rules

// Which apps use the microphone, the camera or the screen right now. Rules: InUse.js.
Singleton {
    id: root

    readonly property var nodes: Pipewire.nodes.values.map(n => {
        const p = n.properties;
        return {
            id: n.id,
            name: n.name,
            type: p["media.class"] ?? "",
            app: p["application.name"] ?? "",
            binary: p["application.process.binary"] ?? "",
            appId: p["pipewire.access.portal.app_id"] || p["application.id"] || "",
            role: p["media.role"] ?? ""
        };
    })
    readonly property var links: Pipewire.linkGroups.values.map(l => ({
                source: l.source?.id ?? -1,
                target: l.target?.id ?? -1
            }))
    readonly property var uses: {
        const found = Rules.fromPipewire(nodes, links);
        const recording = Recorder.running ? [
            {
                kind: "screen",
                names: [qsTr("Screen recording")],
                own: false
            }
        ] : [];
        return [...found, ...Rules.fromCameras(cameras.programs, found), ...recording];
    }

    // One entry for microphone, camera and screen each: { kind, apps, own }
    readonly property var all: Rules.summary(uses, nameOf)
    // The visualiser of the shell alone is no reason for a warning, but it is named in the popout
    readonly property var active: all.filter(u => u.apps.length > 0)

    function nameOf(names: var): string {
        for (const name of names) {
            const entry = DesktopEntries.heuristicLookup(name);
            if (entry)
                return entry.name;
        }
        const name = names[0] ?? "";
        return name ? name.charAt(0).toUpperCase() + name.slice(1) : qsTr("An app");
    }

    function iconOf(kind: string): string {
        return ({
                microphone: "mic",
                camera: "videocam",
                screen: "screen_share"
            })[kind] ?? "";
    }

    function labelOf(kind: string): string {
        return ({
                microphone: qsTr("Microphone"),
                camera: qsTr("Camera"),
                screen: qsTr("Screen")
            })[kind] ?? "";
    }

    // Without it the properties of a node stay empty
    PwObjectTracker {
        objects: Pipewire.nodes.values
    }

    CameraWatch {
        id: cameras
    }
}
