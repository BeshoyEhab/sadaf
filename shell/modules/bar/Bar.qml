import "popouts" as BarPopouts
import QtQuick
import Quickshell
import Caelestia.Config
import qs.components
import qs.services
import qs.modules.surfaces

Item {
    id: root

    required property ShellScreen screen
    required property DrawerVisibilities visibilities
    required property BarPopouts.Wrapper popouts
    required property bool fullscreen

    // Hover routing drives the broker directly; the wrapper owns it and the
    // renderers still read the legacy `popouts.*` aliases.
    readonly property PopoverBroker popovers: popouts.popovers

    readonly property bool isVertical: GlobalConfig.bar.positioningEdge === 0 || GlobalConfig.bar.positioningEdge === 1
    readonly property int vPadding: Tokens.padding.large

    // The dock's widget lists come from the layout's frame surface. On a fresh
    // config that surface is migrated from Config.bar.entries in memory; once
    // the layout is written, this is the only source.
    readonly property var startItems: SurfaceLayout.itemsFor(SurfaceLayout.frame, "start")
    readonly property var centerItems: SurfaceLayout.itemsFor(SurfaceLayout.frame, "center")
    readonly property var endItems: SurfaceLayout.itemsFor(SurfaceLayout.frame, "end")

    // Along the bar: a height at the side, a width at the top or bottom
    readonly property int activeWindowMaxHeight: Math.max(0, along(centerWrapper.width, centerWrapper.height) - root.vPadding * 2)

    // The three region hosts, read by BarWrapper once the bar loads so the
    // editor can ask each host for its live widget rects.
    readonly property var regionHosts: ({ start: startHost.item, center: centerHost.item, end: endHost.item })

    function along(x: real, y: real): real {
        return isVertical ? y : x;
    }

    // The point in an item that lies at this position along the bar, in the middle of its thickness
    function pointIn(target: Item, pos: real): point {
        const p = target.mapFromItem(root, isVertical ? 0 : pos, isVertical ? pos : 0);
        return isVertical ? Qt.point(target.width / 2, p.y) : Qt.point(p.x, target.height / 2);
    }

    function closeTray(): void {
        if (!Config.bar.tray.compact)
            return;

        const hosts = [startHost, endHost];
        for (let h = 0; h < hosts.length; h++) {
            const frames = hosts[h].frames;
            for (let i = 0; i < frames.length; i++) {
                const frame = frames[i];
                if (frame?.entryId !== "tray")
                    continue;
                const tray = frame.widgetItem;
                if (tray)
                    tray.expanded = false;
            }
        }
    }

    function findEntry(pos: real): var {
        // The active window region first, matching the old ordering. Without room it is cut off, and
        // what cannot be seen must not cover the icons beside it.
        const inCenter = pointIn(centerWrapper, pos);
        const seen = along(inCenter.x, inCenter.y) >= 0 && along(inCenter.x, inCenter.y) < along(centerWrapper.width, centerWrapper.height);
        const hosts = seen ? [centerHost.item, startHost.item, endHost.item] : [startHost.item, endHost.item];
        for (const host of hosts) {
            const p = pointIn(host, pos);
            const frame = host.hitTest(p.x, p.y);
            if (frame)
                return frame;
        }
        return null;
    }

    function checkPopout(pos: real): void {
        if (LayoutEditor.active) return;
        const ch = findEntry(pos);

        if (ch?.entryId !== "tray")
            closeTray();

        if (!ch) {
            popovers.cancelPending();
            popouts.closeSoon();
            return;
        }

        const id = ch.entryId;

        if (id === "statusIcons" && Config.bar.popouts.statusIcons) {
            const items = ch.widgetItem?.items;
            const p = items ? pointIn(items, pos) : null;
            const icon = items?.childAt(p.x, p.y) ?? null;
            if (icon) {
                popovers.request(icon.name, icon, root);
            } else {
                popovers.cancelPending();
                popouts.closeSoon();
            }
        } else if (id === "tray" && Config.bar.popouts.tray) {
            const tray = ch.widgetItem;
            const p = tray ? pointIn(tray, pos) : null;
            if (!tray) {
                popovers.cancelPending();
                popouts.closeSoon();
            } else if (!Config.bar.tray.compact || (tray.expanded && !tray.expandIcon.contains(tray.mapToItem(tray.expandIcon, p)))) {
                const index = Math.floor(((along(p.x, p.y) - tray.padding * 2 + tray.spacing) / along(tray.layout.implicitWidth, tray.layout.implicitHeight)) * tray.items.count);
                const trayItem = tray.items.itemAt(index);
                if (trayItem) {
                    popovers.request(`traymenu${index}`, trayItem, root);
                } else {
                    popovers.cancelPending();
                    popouts.closeSoon();
                }
            } else {
                popovers.cancelPending();
                popouts.closeSoon();
                tray.expanded = true;
            }
        } else if (id === "apps" && Config.bar.popouts.apps) {
            const p = ch.widgetItem ? pointIn(ch.widgetItem, pos) : null;
            const icon = ch.widgetItem?.iconAt(p.x, p.y);
            if (icon) {
                ch.widgetItem.showDetails(icon);
            } else {
                popovers.cancelPending();
                popouts.closeSoon();
            }
        } else if (id === "activeWindow" && Config.bar.popouts.activeWindow && Config.bar.activeWindow.showOnHover) {
            popovers.request(id.toLowerCase(), ch.widgetItem, root);
        } else {
            popovers.cancelPending();
        }
    }

    function handleWheel(pos: real, angleDelta: point): void {
        const ch = findEntry(pos);
        if (ch?.entryId === "workspaces" && Config.bar.scrollActions.workspaces) {
            const mon = Hypr.monitorFor(screen);
            const specialWs = Hypr.specialNameFor(mon);
            if (specialWs?.length > 0)
                Hypr.dispatch(Hypr.usingLua ? `hl.dsp.workspace.toggle_special("${specialWs.slice(8)}")` : `togglespecialworkspace ${specialWs.slice(8)}`);
            else if (angleDelta.y < 0 || mon.activeWorkspace?.id > 1)
                Hypr.dispatch(Hypr.usingLua ? `hl.dsp.focus({ workspace = "r${angleDelta.y > 0 ? "-" : "+"}1" })` : `workspace r${angleDelta.y > 0 ? "-" : "+"}1`);
        } else if (pos < along(screen.width, screen.height) / 2 && Config.bar.scrollActions.volume) {
            if (angleDelta.y > 0)
                Audio.incrementVolume();
            else if (angleDelta.y < 0)
                Audio.decrementVolume();
        } else if (Config.bar.scrollActions.brightness) {
            const monitor = Brightness.getMonitorForScreen(screen);
            if (angleDelta.y > 0)
                monitor.setBrightness(monitor.brightness + GlobalConfig.services.brightnessIncrement);
            else if (angleDelta.y < 0)
                monitor.setBrightness(monitor.brightness - GlobalConfig.services.brightnessIncrement);
        }
    }

    BarRegion {
        id: startHost

        x: root.isVertical ? (root.width - width) / 2 : root.vPadding
        y: root.isVertical ? root.vPadding : (root.height - height) / 2
        width: root.isVertical ? root.width : implicitWidth
        height: root.isVertical ? implicitHeight : root.height

        vertical: root.isVertical
        spacing: Tokens.spacing.medium
        items: root.startItems
        bar: root
    }

    Item {
        id: centerWrapper

        x: root.isVertical ? 0 : startHost.x + startHost.width
        y: root.isVertical ? startHost.y + startHost.height : 0
        width: root.isVertical ? root.width : endHost.x - x
        height: root.isVertical ? endHost.y - y : root.height

        clip: true

        BarRegion {
            id: centerHost

            // In the middle of the screen, not of the space that the other two leave. It gives way
            // only where one of them would touch it.
            function middleOf(screen: real, start: real, room: real, size: real): real {
                const gap = Tokens.spacing.medium;
                if (size + gap * 2 > room)
                    return (room - size) / 2;
                return Math.round(Math.max(gap, Math.min(room - size - gap, (screen - size) / 2 - start)));
            }

            x: root.isVertical ? 0 : middleOf(root.width, parent.x, parent.width, width)
            y: root.isVertical ? middleOf(root.height, parent.y, parent.height, height) : 0
            width: root.isVertical ? root.width : implicitWidth
            height: root.isVertical ? implicitHeight : root.height

            vertical: root.isVertical
            spacing: Tokens.spacing.medium
            items: root.centerItems
            bar: root
        }
    }

    BarRegion {
        id: endHost

        x: root.isVertical ? (root.width - width) / 2 : root.width - width - root.vPadding
        y: root.isVertical ? root.height - height - root.vPadding : (root.height - height) / 2
        width: root.isVertical ? root.width : implicitWidth
        height: root.isVertical ? implicitHeight : root.height

        vertical: root.isVertical
        spacing: Tokens.spacing.medium
        items: root.endItems
        bar: root
    }
}
