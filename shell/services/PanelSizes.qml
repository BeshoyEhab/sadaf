pragma Singleton

import QtQuick
import Quickshell
import Caelestia.Config
import qs.components
import qs.services
import "PanelSizes.js" as Sizes

// How large each panel is: a scale for everything in it, and its width and height on top of that.
Singleton {
    id: root

    // The panel whose size is being changed in Settings; it is open until a moment after that
    property string trying
    property DrawerVisibilities shownIn

    function show(name: string): void {
        rest.restart();
        if (trying === name)
            return;
        stop();
        const screen = Visibilities.getForActive();
        if (!screen || screen[name] || name === "popouts" || !GlobalConfig[name].enabled)
            return;
        trying = name;
        shownIn = screen;
        screen[name] = true;
    }

    function stop(): void {
        if (trying && shownIn)
            shownIn[trying] = false;
        trying = "";
        shownIn = null;
    }

    function set(name: string, knob: string, value: real): void {
        const range = limits(name, knob);
        const fine = knob === "maxShown" ? Math.round(value) : Math.round(value * 50) / 50;
        store(name)[knob] = Math.max(range[0], Math.min(range[1], fine));
        show(name);
    }

    Timer {
        id: rest

        interval: 1500
        onTriggered: root.stop()
    }

    // In the corner of the sidebar the utilities are one panel with it, so they have its size
    readonly property bool joined: PanelPlaces.touches("utilities", "bottom") && PanelPlaces.touches("utilities", PanelPlaces.edge("sidebar"))

    function owner(name: string): string {
        return name === "utilities" && joined ? "sidebar" : name;
    }

    function store(name: string): var {
        return name === "popouts" ? GlobalConfig.bar.popouts : GlobalConfig[owner(name)];
    }

    // All panels and the popouts of the taskbar at once: "small", "normal", "large", or "" for a mixture
    readonly property var everything: [...PanelPlaces.names, "popouts"]
    readonly property string all: Sizes.allOf(everything.map(n => value(n, "scale")))

    function setAll(size: string): void {
        for (const name of everything)
            store(name).scale = Sizes.ALL[size];
    }

    function value(name: string, knob: string): real {
        return store(name)[knob] ?? 1;
    }

    function wish(name: string): var {
        const o = store(name);
        return {
            scale: o.scale,
            widthScale: o.widthScale,
            heightScale: o.heightScale
        };
    }

    // W, H: the space that panels have on that screen
    function used(name: string, W: real, H: real): var {
        return Sizes.used(name, wish(name), name !== "popouts" && PanelPlaces.isSide(name), W, H);
    }

    // For the map: how many times the usual size
    readonly property var drawn: {
        const all = {};
        for (const name of PanelPlaces.names) {
            const o = store(name), rows = name === "launcher" ? o.maxShown / 7 : 1;
            const length = o.heightScale ?? 1, lying = name === "osd" && !PanelPlaces.isSide(name);
            all[name] = {
                w: o.scale * (o.widthScale ?? 1) * (lying ? length : 1),
                h: o.scale * rows * (lying ? 1 : length)
            };
        }
        return all;
    }

    function knobs(name: string): var {
        return Sizes.knobs(name);
    }

    function limits(name: string, knob: string): var {
        return Sizes.limits(name, knob);
    }

    function isUsual(name: string): bool {
        return knobs(name).every(k => value(name, k) === (k === "maxShown" ? 7 : 1));
    }

    function reset(name: string): void {
        for (const k of knobs(name))
            store(name)[k] = k === "maxShown" ? 7 : 1;
    }
}
