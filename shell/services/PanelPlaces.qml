pragma Singleton

import Quickshell
import Caelestia.Config
import "DrawerPlaces.js" as Places

// Where the panels open. The same on every screen for now; one per screen would start here.
Singleton {
    id: root

    readonly property string barEdge: ["left", "right", "top", "bottom"][GlobalConfig.bar.positioningEdge] ?? "left"
    readonly property list<string> names: Places.names()
    readonly property var places: {
        const all = {};
        for (const name of names)
            all[name] = Places.resolve(name, GlobalConfig[name].hoverEdge, barEdge);
        return Places.settle(all);
    }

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

    // All places as they would be after a move
    function after(name: string, place: string): var {
        return Object.assign({}, places, Places.move(places, name, place));
    }

    function sketch(all: var): var {
        return Places.sketch(all);
    }

    function spot(place: string): var {
        return Places.spot(place);
    }

    function nearest(name: string, x: real, y: real): string {
        return Places.nearest(name, x, y);
    }

    // The panel that is there takes the old place
    function move(name: string, place: string): void {
        const changes = Places.move(places, name, place);
        for (const n in changes)
            GlobalConfig[n].hoverEdge = changes[n] === usual(n) ? Places.PANELS[n].old : changes[n];
    }
}
