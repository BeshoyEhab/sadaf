pragma Singleton

import QtQuick
import Quickshell
import Caelestia.Config
import "DrawerPlaces.js" as Places

// Where the panels open. The same on every screen for now; one per screen would start here.
Singleton {
    id: root

    readonly property list<string> edges: ["left", "right", "top", "bottom"] // The numbers of bar.positioningEdge
    readonly property string barEdge: edges[GlobalConfig.bar.positioningEdge] ?? "left"
    readonly property list<string> names: Places.names()
    readonly property var stored: {
        const all = {};
        for (const name of names)
            all[name] = GlobalConfig[name].hoverEdge;
        return all;
    }
    readonly property var places: Places.fromStored(stored, barEdge)

    readonly property var titles: ({
            sidebar: qsTr("Sidebar"),
            dashboard: qsTr("Dashboard"),
            launcher: qsTr("Launcher"),
            utilities: qsTr("Utilities"),
            session: qsTr("Session menu"),
            osd: qsTr("Volume popup")
        })
    readonly property var icons: ({
            sidebar: "notifications",
            dashboard: "dashboard",
            launcher: "apps",
            utilities: "handyman",
            session: "power_settings_new",
            osd: "volume_up"
        })
    readonly property var labels: ({
            "top-start": qsTr("Top left"),
            "top-center": qsTr("Top"),
            "top-end": qsTr("Top right"),
            "bottom-start": qsTr("Bottom left"),
            "bottom-center": qsTr("Bottom"),
            "bottom-end": qsTr("Bottom right"),
            "left-start": qsTr("Left, upper part"),
            "left-center": qsTr("Left"),
            "left-end": qsTr("Left, lower part"),
            "right-start": qsTr("Right, upper part"),
            "right-center": qsTr("Right"),
            "right-end": qsTr("Right, lower part")
        })
    readonly property var edgeLabels: ({
            left: qsTr("Left"),
            right: qsTr("Right"),
            top: qsTr("Top"),
            bottom: qsTr("Bottom")
        })

    function edge(name: string): string {
        return Places.split(places[name]).edge;
    }

    function placesFor(name: string): var {
        return Places.placesFor(name);
    }

    function isSide(name: string): bool {
        return Places.isSide(edge(name));
    }

    function touches(name: string, side: string): bool {
        return Places.touches(places[name], side);
    }

    function usual(name: string): string {
        return Places.resolve(name, "", barEdge);
    }

    function usualArea(name: string): var {
        return Places.PANELS[name];
    }

    function moved(name: string): bool {
        return places[name] !== usual(name);
    }

    function sketch(all: var, sizes: var): var {
        return Places.sketch(all, sizes);
    }

    function handles(name: string, place: string, area: rect, knobs: var): var {
        return Places.handles(name, place, area, knobs);
    }

    function spot(place: string): var {
        return Places.spot(place);
    }

    function nearest(name: string, x: real, y: real): string {
        return Places.nearest(name, x, y);
    }

    function nearestEdge(x: real, y: real): string {
        return Places.nearestEdge(x, y);
    }

    // A plan is { stored, barEdge }: everything as it would be, without using it
    function plan(): var {
        return {
            stored: Object.assign({}, stored),
            barEdge: barEdge
        };
    }

    function usualPlan(edge: string): var {
        return {
            stored: Places.usualStored(),
            barEdge: edge
        };
    }

    function planned(plan: var): var {
        return Places.fromStored(plan.stored, plan.barEdge);
    }

    function withMove(plan: var, name: string, place: string): var {
        return {
            stored: Places.store(plan.stored, plan.barEdge, name, place),
            barEdge: plan.barEdge
        };
    }

    function withBar(plan: var, edge: string): var {
        return {
            stored: plan.stored,
            barEdge: edge
        };
    }

    // The taskbar last: its window is made again
    function use(plan: var): void {
        for (const n of names)
            if (GlobalConfig[n].hoverEdge !== plan.stored[n])
                GlobalConfig[n].hoverEdge = plan.stored[n];
        if (plan.barEdge !== barEdge)
            GlobalConfig.bar.positioningEdge = edges.indexOf(plan.barEdge);
    }

    // The panel that is there takes the old place
    function move(name: string, place: string): void {
        use(withMove(plan(), name, place));
    }
}
