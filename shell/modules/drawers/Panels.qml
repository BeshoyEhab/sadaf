import QtQuick
import Quickshell
import Caelestia.Config
import qs.components
import qs.services
import qs.modules.bar as Bar
import qs.modules.dashboard as Dashboard
import qs.modules.launcher as Launcher
import qs.modules.notifications as Notifications
import qs.modules.osd as Osd
import qs.modules.session as Session
import qs.modules.sidebar as Sidebar
import qs.modules.utilities as Utilities
import qs.modules.workspaceoverview as WorkspaceOverview
import qs.modules.bar.popouts as BarPopouts
import qs.modules.utilities.toasts as Toasts
import qs.modules.surfaces
import "../../services/DrawerPlaces.js" as Places

Item {
    id: root

    required property ShellScreen screen
    required property DrawerVisibilities visibilities
    required property Bar.BarWrapper bar
    required property real borderThickness
    required property bool fullscreen

    readonly property bool barIsLeft: GlobalConfig.bar.positioningEdge === 0
    readonly property bool barIsRight: GlobalConfig.bar.positioningEdge === 1
    readonly property bool barIsTop: GlobalConfig.bar.positioningEdge === 2
    readonly property bool barIsBottom: GlobalConfig.bar.positioningEdge === 3

    readonly property alias osd: osd
    readonly property alias osdWrapper: osdWrapper
    readonly property alias notifications: notifications
    readonly property alias session: session
    readonly property alias sessionWrapper: sessionWrapper
    readonly property alias launcher: launcher
    readonly property alias dashboard: dashboard
    readonly property alias popouts: popoutsWrapper.content
    readonly property alias popoutsWrapper: popoutsWrapper
    readonly property alias utilities: utilities
    readonly property alias toasts: toasts
    readonly property alias sidebar: sidebar

    anchors.fill: parent
    anchors.margins: borderThickness
    anchors.leftMargin: barIsLeft ? bar.implicitWidth : borderThickness
    anchors.rightMargin: barIsRight ? bar.implicitWidth : borderThickness
    anchors.topMargin: barIsTop ? bar.implicitHeight : borderThickness
    anchors.bottomMargin: barIsBottom ? bar.implicitHeight : borderThickness

    // Panels are drawn in front of the bar: one that slides out from behind it would cover its widgets
    clip: PanelPlaces.names.some(n => PanelPlaces.edge(n) === PanelPlaces.barEdge && shown(n) > 0 && shown(n) < 1)

    // The sidebar, the messages and, in its lower corner, the utilities are one group
    readonly property bool sidebarLeft: PanelPlaces.edge("sidebar") === "left"
    readonly property real sidebarShown: sidebar.width * (1 - sidebar.offsetScale)

    // How large each is, see PanelSizes
    readonly property var sizes: {
        const all = {};
        for (const name of PanelPlaces.names)
            all[name] = PanelSizes.used(name, width, height);
        return all;
    }

    // What slides out for a panel, and what clips it (the same for most)
    function item(name: string): Item {
        return ({ dashboard, launcher, sidebar, utilities, session, osd })[name];
    }

    function frame(name: string): Item {
        return name === "session" ? sessionWrapper : name === "osd" ? osdWrapper : item(name);
    }

    function shown(name: string): real {
        return 1 - item(name).offsetScale; // qmllint disable missing-property
    }

    function depth(name: string): real {
        return (PanelPlaces.isSide(name) ? item(name).width : item(name).height) * shown(name);
    }

    function opened(name: string): bool {
        return shown(name) > 0;
    }

    // Room for the panels that stand between this one and the edge
    function push(name: string): real {
        if (name === "utilities" && utilities.attached)
            return 0;
        const mine = along(name);
        let sum = 0;
        for (const other of Places.before(PanelPlaces.places, name)) {
            if (!opened(other))
                continue;
            const its = along(other);
            if (other === "sidebar" || (its.x < mine.y && its.y > mine.x))
                sum += depth(other);
        }
        return sum;
    }

    // From where to where it reaches along its edge. Not read from the items: x and y would
    // depend on each other when a panel moves from a side to the top.
    function along(name: string): point {
        const me = frame(name), at = position(name, 0);
        return PanelPlaces.isSide(name) ? Qt.point(at.y, at.y + me.height) : Qt.point(at.x, at.x + me.width);
    }

    // Only the direction it slides in depends on the others
    function xOf(name: string): real {
        return position(name, PanelPlaces.isSide(name) ? push(name) : 0).x;
    }

    function yOf(name: string): real {
        return position(name, PanelPlaces.isSide(name) ? 0 : push(name)).y;
    }

    function position(name: string, pushed: real): var {
        const me = frame(name);
        const slides = me === item(name);
        const corner = !PanelPlaces.isSide(name) && !(name === "utilities" && utilities.attached);
        const inset = {
            start: corner && sidebarLeft ? sidebarShown : 0,
            end: corner && !sidebarLeft ? sidebarShown : 0
        };
        // What is clipped gets smaller instead of sliding
        const hidden = slides ? ((PanelPlaces.isSide(name) ? me.width : me.height) + item(name).gap) * item(name).offsetScale : 0; // qmllint disable missing-property
        return Places.position(PanelPlaces.places[name], me.width, me.height, width, height, hidden, pushed, inset);
    }

    // The background slides away behind the sidebar or session menu. Smaller panels would not
    // hide it, so there it shrinks.
    function background(name: string): rect {
        const it = item(name), me = frame(name);
        const small = Places.before(PanelPlaces.places, name).some(n => !["sidebar", "session"].includes(n) && opened(n));
        return small ? Qt.rect(x + me.x, y + me.y, me.width, me.height) : Qt.rect(x + me.x + it.x, y + me.y + it.y, it.width, it.height);
    }

    // Where a panel stands in the part that clips it
    function inFrame(name: string): point {
        const edge = PanelPlaces.edge(name), it = item(name), me = frame(name);
        const gap = it.gap * it.offsetScale; // qmllint disable missing-property
        if (edge === "left")
            return Qt.point(me.width - it.width - gap, 0);
        if (edge === "right")
            return Qt.point(gap, 0);
        if (edge === "top")
            return Qt.point(0, me.height - it.height - gap);
        return Qt.point(0, gap);
    }

    // What a panel covers in the window, from its inner side to the screen edge or the bar
    function strip(name: string): rect {
        const me = frame(name), W = parent.width, H = parent.height;
        const s = Places.strip(PanelPlaces.edge(name), {
            x: x + me.x,
            y: y + me.y,
            width: me.width,
            height: me.height
        }, W, H, {
            left: x,
            top: y,
            right: W - x - width,
            bottom: H - y - height
        }, {
            left: barIsLeft ? x : 0,
            top: barIsTop ? y : 0,
            right: barIsRight ? W - x - width : 0,
            bottom: barIsBottom ? H - y - height : 0
        });
        return Qt.rect(s.x, s.y, s.width, s.height);
    }

    // How much of the sidebar's upper or lower corner other panels take while it is closed
    function cornerDepth(vertical: string): real {
        const align = vertical === "top" ? "start" : "end";
        const places = [`${vertical}-${sidebarLeft ? "start" : "end"}`, `${sidebarLeft ? "left" : "right"}-${align}`];
        let most = 0;
        for (const name of PanelPlaces.names)
            if (name !== "sidebar" && places.includes(PanelPlaces.places[name]) && !(name === "utilities" && utilities.attached) && opened(name))
                most = Math.max(most, item(name).height * shown(name));
        return most * sidebar.offsetScale;
    }

    // Panels in their usual places never cover each other. Once one is somewhere else, the
    // panel that opened last closes the ones it would cover.
    property string latest
    readonly property string covered: {
        if (!latest || !visibilities[latest])
            return "";
        const mine = frame(latest);
        for (const name of ["dashboard", "launcher", "utilities", "session", "sidebar"]) {
            if (name === latest || !visibilities[name] || !opened(name) || !(PanelPlaces.moved(name) || PanelPlaces.moved(latest)))
                continue;
            if (utilities.attached && [name, latest].includes("utilities") && [name, latest].includes("sidebar"))
                continue;
            if (Places.overlap(mine, frame(name), 8))
                return name;
        }
        return "";
    }
    onCoveredChanged: {
        if (covered)
            Qt.callLater(() => {
                if (covered)
                    visibilities[covered] = false;
            });
    }

    Connections {
        function note(name: string): void {
            if (root.visibilities[name])
                root.latest = name;
        }

        function onDashboardChanged(): void {
            note("dashboard");
        }
        function onLauncherChanged(): void {
            note("launcher");
        }
        function onUtilitiesChanged(): void {
            note("utilities");
        }
        function onSessionChanged(): void {
            note("session");
        }
        function onSidebarChanged(): void {
            note("sidebar");
        }

        target: root.visibilities
    }

    // Slot name → FrameSlot item. The frame's interior is pass-through (see
    // Regions.qml), so each attached slot's rectangle has to be cut out of the
    // mask or a click lands on the window below it.
    property var attachedSlots: ({})

    function registerSlot(item): void {
        if (!item || !item.slot)
            return;
        const next = Object.assign({}, attachedSlots);
        next[item.slot] = item;
        attachedSlots = next;
    }

    function unregisterSlot(item): void {
        if (!item || !item.slot || attachedSlots[item.slot] !== item)
            return;
        const next = Object.assign({}, attachedSlots);
        delete next[item.slot];
        attachedSlots = next;
    }

    function slotItem(slot): var {
        return attachedSlots[slot] ?? null;
    }

    // Attached panels first: they are part of the frame, so they sit under the
    // drawers that open over the interior.
    Repeater {
        model: ScriptModel {
            values: SurfaceLayout.attachedFor(root.screen ? root.screen.name : "")
        }

        delegate: FrameSlot {
            required property var modelData

            surface: modelData
            screen: root.screen
            visibilities: root.visibilities
            fullscreen: root.fullscreen

            Component.onCompleted: root.registerSlot(this)
            Component.onDestruction: root.unregisterSlot(this)
        }
    }

    Item {
        id: osdWrapper

        x: root.xOf("osd")
        y: root.yOf("osd")
        clip: sidebar.visible || session.visible

        implicitWidth: osd.implicitWidth * (PanelPlaces.isSide("osd") ? 1 - osd.offsetScale : 1)
        implicitHeight: osd.implicitHeight * (PanelPlaces.isSide("osd") ? 1 : 1 - osd.offsetScale)

        Osd.Wrapper {
            id: osd

        Tokens.zoom: root.sizes.osd.scale
        lengthFactor: root.sizes.osd.height

            screen: root.screen
            visibilities: root.visibilities
            sidebarOrSessionVisible: sidebar.visible || session.visible

            x: root.inFrame("osd").x
            y: root.inFrame("osd").y
        }
    }

    Notifications.Wrapper {
        id: notifications

        Tokens.zoom: root.sizes.sidebar.scale
        widthFactor: root.sizes.sidebar.width

        visibilities: root.visibilities
        sidebarPanel: sidebar
        osdPanel: osdWrapper
        sessionPanel: sessionWrapper
        utilitiesPanel: utilities

        x: root.sidebarLeft ? 0 : root.width - width
        y: root.cornerDepth("top") - Tokens.spacing.extraSmall
    }

    Item {
        id: sessionWrapper

        x: root.xOf("session")
        y: root.yOf("session")
        clip: sidebar.visible

        implicitWidth: session.implicitWidth * (PanelPlaces.isSide("session") ? 1 - session.offsetScale : 1)
        implicitHeight: session.implicitHeight * (PanelPlaces.isSide("session") ? 1 : 1 - session.offsetScale)

        Session.Wrapper {
            id: session

        Tokens.zoom: root.sizes.session.scale

            visibilities: root.visibilities
            sidebarVisible: sidebar.visible

            x: root.inFrame("session").x
            y: root.inFrame("session").y
        }
    }

    Launcher.Wrapper {
        id: launcher

        Tokens.zoom: root.sizes.launcher.scale
        widthFactor: root.sizes.launcher.width

        screen: root.screen
        visibilities: root.visibilities
        panels: root

        x: root.xOf("launcher")
        y: root.yOf("launcher")
    }

    Dashboard.Wrapper {
        id: dashboard

        Tokens.zoom: root.sizes.dashboard.scale
        widthFactor: root.sizes.dashboard.width
        heightFactor: root.sizes.dashboard.height

        visibilities: root.visibilities
        maxHeight: root.height

        x: root.xOf("dashboard")
        y: root.yOf("dashboard")
    }

    BarPopouts.ClipWrapper {
        id: popoutsWrapper

        Tokens.zoom: PanelSizes.used("popouts", root.width, root.height).scale

        screen: root.screen
        borderThickness: root.borderThickness
        edge: PanelPlaces.barEdge
    }

    Utilities.Wrapper {
        id: utilities

        Tokens.zoom: root.sizes.utilities.scale
        widthFactor: root.sizes.utilities.width

        visibilities: root.visibilities
        sidebar: sidebar
        popouts: popoutsWrapper.content
        attached: PanelSizes.joined

        x: root.xOf("utilities")
        y: root.yOf("utilities")
    }

    Toasts.Toasts {
        id: toasts

        x: root.sidebarLeft ? sidebar.x + sidebar.width + Tokens.padding.medium : sidebar.x - width - Tokens.padding.medium
        y: (sidebar.visible ? root.height : utilities.attached ? utilities.y : root.height - root.cornerDepth("bottom")) - height - Tokens.padding.medium
    }

    Sidebar.Wrapper {
        id: sidebar

        Tokens.zoom: root.sizes.sidebar.scale
        widthFactor: root.sizes.sidebar.width

        visibilities: root.visibilities
        dockLeft: root.sidebarLeft
        continued: utilities.attached

        x: root.xOf("sidebar")
        y: notifications.y + notifications.height + Tokens.spacing.extraSmall
        height: (utilities.attached ? utilities.y : root.height) - y
    }

    WorkspaceOverview.Wrapper {
        id: workspaceOverview

        visibilities: root.visibilities

        anchors.fill: parent
    }
}
