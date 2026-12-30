pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import Quickshell
import Caelestia.Config
import qs.components
import qs.components.controls
import qs.services
import qs.modules.bar as Bar
import qs.modules.bar.popouts as BarPopouts
import qs.modules.surfaces
import "../../services/DrawerPlaces.js" as Places

CustomMouseArea {
    id: root

    required property ShellScreen screen
    required property BarPopouts.Wrapper popouts
    required property DrawerVisibilities visibilities
    required property Panels panels
    required property Bar.BarWrapper bar
    required property real borderThickness
    required property bool fullscreen

    // Fullscreen yields input to the app unless overlap is opted into
    readonly property bool hideForFullscreen: fullscreen && !Config.general.showOverFullscreen

    readonly property bool barIsLeft: GlobalConfig.bar.positioningEdge === 0
    readonly property bool barIsRight: GlobalConfig.bar.positioningEdge === 1
    readonly property bool barIsTop: GlobalConfig.bar.positioningEdge === 2
    readonly property bool barIsBottom: GlobalConfig.bar.positioningEdge === 3
    readonly property bool barIsVertical: barIsLeft || barIsRight
    readonly property real barClampedThickness: barIsVertical ? bar.clampedWidth : bar.clampedHeight

    property point dragStart

    // Panels opened by a key or another program: they stay when the mouse is elsewhere.
    // The launcher's is in its visibilities, because Shortcuts.qml needs it.
    readonly property var byKey: ({})
    // They close when the mouse leaves the shell. The sidebar stays until you click elsewhere.
    readonly property list<string> passing: ["osd", "dashboard", "utilities", "session"]

    function setByKey(name: string, on: bool): void {
        if (name === "launcher")
            visibilities.launcherShortcutActive = on;
        else
            byKey[name] = on;
    }

    function isByKey(name: string): bool {
        return name === "launcher" ? visibilities.launcherShortcutActive : !!byKey[name];
    }

    // Whether the mouse alone opens it
    function hoverable(name: string): bool {
        return Config[name].enabled && Config[name].showOnHover;
    }

    function area(name: string): rect {
        const options = GlobalConfig[name];
        const a = Places.area(name, PanelPlaces.places[name], options.hoverWidth, options.hoverHeight, width, height, {
            edge: PanelPlaces.barEdge,
            size: barClampedThickness
        });
        return Qt.rect(a.x, a.y, a.width, a.height);
    }

    function inArea(name: string, x: real, y: real): bool {
        return Places.contains(area(name), x, y);
    }

    // Hover areas next to each other may overlap; only one panel opens there
    function wants(name: string, x: real, y: real): bool {
        if (!hoverable(name) || !inArea(name, x, y))
            return false;
        const areas = {};
        for (const n of PanelPlaces.names)
            if (hoverable(n))
                areas[n] = area(n);
        const first = Places.owner(PanelPlaces.places, areas, x, y);
        return first === name || (name === "session" && PanelPlaces.places[first] === PanelPlaces.places[name]);
    }

    // On the panel, or on the border where it is hidden. deeper: how far the mouse may be past it
    function onPanel(name: string, x: real, y: real, deeper = 0): bool {
        const s = panels.strip(name), round = Config.border.rounding, edge = PanelPlaces.edge(name);
        if (PanelPlaces.isSide(name)) {
            const more = Math.max(deeper, Config.border.minThickness - s.width);
            return Places.contains(Qt.rect(edge === "right" ? s.x - more : s.x, s.y - round, s.width + more, s.height + round * 2), x, y);
        }
        const more = Math.max(deeper, Config.border.minThickness - s.height);
        return Places.contains(Qt.rect(s.x - round, edge === "bottom" ? s.y - more : s.y, s.width + round * 2, s.height + more), x, y);
    }

    function near(name: string, x: real, y: real): bool {
        return inArea(name, x, y) || onPanel(name, x, y);
    }

    // The sidebar stands in front of what it pushed aside
    function behindSidebar(name: string, x: real, y: real): bool {
        return Places.before(PanelPlaces.places, name).includes("sidebar") && panels.opened("sidebar") && !(name === "utilities" && panels.utilities.attached) && onPanel("sidebar", x, y);
    }

    // Whether the mouse opens this panel or keeps it open
    function reaches(name: string, x: real, y: real): bool {
        if (PresentationMode.enabled || behindSidebar(name, x, y))
            return false;
        if (wants(name, x, y))
            return true;
        // The volume popup comes beside the session menu when the mouse is on that
        const beside = name === "osd" && hoverable(name) && panels.opened("session") && panels.push(name) > 0;
        return (panels.opened(name) || beside) && onPanel(name, x, y, name === "utilities" ? Config.border.rounding : 0);
    }

    // Pulling a panel out of the edge, or pushing it back
    function drag(name: string, x: real, y: real): void {
        const edge = PanelPlaces.edge(name), limit = Config[name].dragThreshold;
        const inwards = Places.distance(edge, x, y, width, height) - Places.distance(edge, dragStart.x, dragStart.y, width, height);
        const s = panels.strip(name), round = Config.border.rounding;
        const beside = PanelPlaces.isSide(name) ? y >= s.y - round && y <= s.y + s.height + round : x >= s.x - round && x <= s.x + s.width + round;
        if (!beside || !near(name, dragStart.x, dragStart.y) || behindSidebar(name, dragStart.x, dragStart.y))
            return;
        if (inwards > limit)
            visibilities[name] = true;
        else if (inwards < -limit)
            visibilities[name] = false;
    }

    // The sidebar can be pulled out along its whole edge
    function dragSidebar(x: real, y: real): void {
        const edge = PanelPlaces.edge("sidebar"), limit = Config.sidebar.dragThreshold;
        const from = Places.distance(edge, dragStart.x, dragStart.y, width, height);
        const inwards = Places.distance(edge, x, y, width, height) - from;
        if (panels.opened("sidebar")) {
            if (onPanel("sidebar", dragStart.x, dragStart.y) && inwards < -limit)
                visibilities.sidebar = false;
            return;
        }
        const s = panels.strip("sidebar");
        const inBar = PanelPlaces.barEdge === edge ? barClampedThickness : 0;
        if (inwards <= limit || from < inBar || from >= inBar + Math.max(s.width, Config.border.minThickness))
            return;
        // Behind the session menu, once that is out; not when another panel is meant
        const others = ["dashboard", "launcher", "session"].filter(n => PanelPlaces.edge(n) === edge && Config[n].enabled && near(n, dragStart.x, dragStart.y));
        if (others.every(n => n === "session" && panels.shown(n) >= 1))
            visibilities.sidebar = true;
    }

    function inBarArea(x: real, y: real): bool {
        if (barIsLeft) return x < bar.clampedWidth;
        if (barIsRight) return x > width - bar.clampedWidth;
        if (barIsTop) return y < bar.clampedHeight;
        if (barIsBottom) return y > height - bar.clampedHeight;
        return false;
    }

    function inBarClampedArea(x: real, y: real): bool {
        if (barIsLeft) return x < barClampedThickness;
        if (barIsRight) return x > width - barClampedThickness;
        if (barIsTop) return y < barClampedThickness;
        if (barIsBottom) return y > height - barClampedThickness;
        return false;
    }

    function onWheel(event: WheelEvent): void {
        if (LayoutEditor.active)
            return;
        if (hideForFullscreen)
            return;
        if (inBarArea(event.x, event.y)) {
            const pos = barIsVertical ? event.y : event.x;
            bar.handleWheel(pos, event.angleDelta);
        }
    }

    anchors.fill: parent
    acceptedButtons: hideForFullscreen ? Qt.NoButton : Qt.AllButtons
    hoverEnabled: true

    onPressed: event => dragStart = Qt.point(event.x, event.y)
    onContainsMouseChanged: {
        if (LayoutEditor.active)
            return;
        if (!containsMouse) {
            for (const name of passing)
                if (!isByKey(name) && (name !== "session" || hoverable(name)))
                    visibilities[name] = false;
            if (!isByKey("osd"))
                panels.osd.hovered = false;

            // Close launcher only if opened via hover (not keybind) and user hasn't typed
            if (!visibilities.launcherShortcutActive && visibilities.launcher && !onPanel("launcher", mouseX, mouseY)) {
                visibilities.launcher = false;
            }

            if (!popouts.currentName.startsWith("traymenu") || ((popouts.current as StackView)?.depth ?? 0) <= 1) {
                bar.cancelPendingPopout();
                // Leaving the whole drawer surface is unambiguous, so close
                // now. A deferred close could be cancelled by a stale position
                // event and leave the popover orphaned after the bar hides.
                popouts.close();
                bar.closeTray();
            }

            if (Config.bar.showOnHover)
                bar.isHovered = false;
        } else {
            popouts.cancelClose();
        }
    }

    onPositionChanged: event => {
        if (LayoutEditor.active)
            return;
        if (popouts.isDetached)
            return;

        const x = event.x;
        const y = event.y;

        if (hideForFullscreen) {
            root.panels.osd.hovered = onPanel("osd", x, y);
            return;
        }

        // Show bar in non-exclusive mode on hover, and hide it again once the
        // cursor leaves the bar strip. Without the hide branch isHovered
        // latches: on empty desktops dragMaskPadding stretches the input
        // mask to ~2x the bar width, so the bar stuck around until the
        // cursor travelled far past its edge. Kept while a popout is open
        // so using it doesn't yank the bar away.
        if (!PresentationMode.enabled && !visibilities.bar && Config.bar.showOnHover && inBarClampedArea(x, y))
            bar.isHovered = true;
        else if (Config.bar.showOnHover && bar.isHovered && !inBarClampedArea(x, y) && !popouts.hasCurrent)
            bar.isHovered = false;

        // Show/hide bar on drag
        if (pressed && inBarClampedArea(dragStart.x, dragStart.y)) {
            const dragAmount = barIsVertical ? x - dragStart.x : y - dragStart.y;
            const positiveDir = barIsLeft || barIsTop; // drag away from edge to show
            if ((positiveDir && dragAmount > Config.bar.dragThreshold) || (!positiveDir && dragAmount < -Config.bar.dragThreshold))
                visibilities.bar = true;
            else if ((positiveDir && dragAmount < -Config.bar.dragThreshold) || (!positiveDir && dragAmount > Config.bar.dragThreshold))
                visibilities.bar = false;
        }

        if (!PresentationMode.enabled && !panels.opened("sidebar") && !visibilities.sidebar && wants("sidebar", x, y))
            visibilities.sidebar = true;

        hoverPassing("osd", x, y);
        panels.osd.hovered = visibilities.osd && !isByKey("osd");

        if (pressed) {
            drag("session", x, y);
            dragSidebar(x, y);
        }
        if (hoverable("session"))
            hoverPassing("session", x, y);

        // The launcher opens with the mouse or by dragging, not both
        if (!PresentationMode.enabled && hoverable("launcher")) {
            if (!visibilities.launcher && wants("launcher", x, y)) {
                visibilities.launcher = true;
                setByKey("launcher", false);
            }
            if (visibilities.launcher && !isByKey("launcher") && !near("launcher", x, y) && !visibilities.launcherHasText)
                visibilities.launcher = false;
        } else if (pressed) {
            drag("launcher", x, y);
        }

        hoverPassing("dashboard", x, y);
        if (pressed) // For touch screens
            drag("dashboard", x, y);

        hoverPassing("utilities", x, y);

        // Show popouts on hover. While the cursor is on the bar or inside the
        // popout the menu stays put; only leaving both arms the close
        // countdown, and coming back cancels it.
        const traySubMenuOpen = popouts.currentName.startsWith("traymenu") && ((popouts.current as StackView)?.depth ?? 0) > 1;
        if (inBarArea(x, y)) {
            const pos = barIsVertical ? y : x;
            popouts.cancelClose();
            bar.checkPopout(pos);
        } else if (!inPopout(x, y) && !traySubMenuOpen) {
            bar.cancelPendingPopout();
            popouts.closeSoon();
            bar.closeTray();
        } else {
            bar.cancelPendingPopout();
            popouts.cancelClose();
        }

        // One that the mouse opened closes when the mouse is elsewhere
        if (!PresentationMode.enabled && !isByKey("sidebar") && visibilities.sidebar && !near("sidebar", x, y) && !(panels.utilities.attached && onPanel("utilities", x, y, Config.border.rounding)))
            visibilities.sidebar = false;
    }

    // A panel that is open while the mouse is on it
    function hoverPassing(name: string, x: real, y: real): void {
        const on = reaches(name, x, y);
        if (!isByKey(name))
            visibilities[name] = on;
        else if (name === "dashboard" ? wants(name, x, y) && !PresentationMode.enabled : on)
            // From here on it follows the mouse
            setByKey(name, false);
    }

    function inPopout(x: real, y: real): bool {
        const p = panels.popoutsWrapper, round = Config.border.rounding;
        if (!barIsVertical) {
            const left = panels.x + p.x;
            if (x < left - round || x > left + p.width + round)
                return false;
            return barIsBottom ? y > panels.y + p.y : y < panels.y + p.y + p.height;
        }
        const top = panels.y + p.y;
        if (y < top - round || y > top + p.height + round)
            return false;
        return barIsRight ? x > panels.x + p.x : x < panels.x + p.x + p.width;
    }

    // Opened while the mouse was elsewhere: it was a key
    function noteOpened(name: string): void {
        setByKey(name, visibilities[name] && !near(name, mouseX, mouseY));
    }

    // Monitor individual visibility changes
    Connections {
        function onLauncherChanged() {
            root.noteOpened("launcher");
            if (root.visibilities.launcher) {
                root.visibilities.launcherHasText = false;
                return;
            }
            for (const name of ["dashboard", "osd", "utilities"])
                root.setByKey(name, false);
            for (const name of ["dashboard", "osd"])
                if (!root.onPanel(name, root.mouseX, root.mouseY))
                    root.visibilities[name] = false;
            root.panels.osd.hovered = root.visibilities.osd;
        }

        function onDashboardChanged() {
            root.noteOpened("dashboard");
        }

        function onOsdChanged() {
            root.noteOpened("osd");
        }

        function onUtilitiesChanged() {
            root.noteOpened("utilities");
        }

        function onSessionChanged() {
            root.noteOpened("session");
        }

        function onSidebarChanged() {
            root.noteOpened("sidebar");
        }

        target: root.visibilities
    }

    // "Mark the area" in the settings
    Repeater {
        model: PanelPlaces.names.length

        Rectangle {
            required property int index
            readonly property string name: PanelPlaces.names[index]
            readonly property rect area: root.area(name)
            readonly property color tint: [Colours.palette.m3primary, Colours.palette.m3secondary, Colours.palette.m3tertiary][index % 3]

            visible: GlobalConfig[name].showHoverIndicator && root.hoverable(name)
            x: area.x
            y: area.y
            width: area.width
            height: area.height
            color: Qt.alpha(tint, 0.15)
            border.color: Qt.alpha(tint, 0.4)
            border.width: 2
            radius: 8
        }
    }

    // Last child, and above the instance-site `Panels`/`BarWrapper` (which are
    // added to this MouseArea by ContentWindow after its own children) via z.
    // The editor owns every pointer gesture while it is open.
    LayoutEditorCanvas {
        anchors.fill: parent
    }
}
