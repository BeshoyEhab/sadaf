pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Caelestia.Config
import qs.modules.bar as Bar
import qs.modules.surfaces

Region {
    id: root

    required property Bar.BarWrapper bar
    required property Panels panels
    required property Interactions interactions
    required property var win

    readonly property bool barIsLeft: GlobalConfig.bar.positioningEdge === 0
    readonly property bool barIsRight: GlobalConfig.bar.positioningEdge === 1
    readonly property bool barIsTop: GlobalConfig.bar.positioningEdge === 2
    readonly property bool barIsBottom: GlobalConfig.bar.positioningEdge === 3
    readonly property bool barOpen: (barIsLeft || barIsRight ? bar.width : bar.height) > borderThickness + 1
    readonly property real borderThickness: win.contentItem.Config.border.thickness
    readonly property real clampedThickness: win.contentItem.Config.border.clampedThickness

    x: (barIsLeft ? bar.clampedWidth : clampedThickness) + win.dragMaskPadding
    y: (barIsTop ? bar.clampedHeight : clampedThickness) + win.dragMaskPadding
    width: win.width - (barIsLeft || barIsRight ? bar.clampedWidth : 0) - clampedThickness * 2 - win.dragMaskPadding * 2
    height: win.height - (barIsTop || barIsBottom ? bar.clampedHeight : 0) - clampedThickness * 2 - win.dragMaskPadding * 2
    intersection: Intersection.Xor

    // Where an entry of the list below is. The entries keep no values of their own: after a live
    // reload Qt can throw those away (they are only listed here, nothing else holds them), and then
    // the mouse goes through an open popout to the window below. objectName is kept by Qt itself.
    function place(entry: string): rect {
        const [kind, name] = entry.split(" ");
        if (kind === "hover")
            return interactions.hoverable(name) ? interactions.area(name) : Qt.rect(0, 0, 0, 0);
        if (kind === "strip")
            return panels.strip(name);
        if (kind === "widget")
            return SurfaceLayout.windowAreas.filter(a => a.screen === win.screen?.name)[Number(name)]?.area ?? Qt.rect(0, 0, 0, 0);
        if (kind === "slot") {
            const item = panels.slotItem(name);
            const at = item ? item.mapToItem(win.contentItem, 0, 0) : Qt.point(0, 0);
            return Qt.rect(Math.round(at.x), Math.round(at.y), item ? Math.round(item.width) : 0, item ? Math.round(item.height) : 0);
        }
        if (kind === "bar")
            return Qt.rect(barIsRight ? win.width - bar.width : 0, barIsBottom ? win.height - bar.height : 0, barOpen ? bar.width : 0, barOpen ? bar.height : 0);
        if (kind === "notifications") {
            const n = panels.notifications;
            return Qt.rect(panels.x + n.x, panels.y + n.y, n.width, n.height);
        }
        const p = panels.popoutsWrapper, shown = 1 - p.offsetScale, side = barIsLeft || barIsRight;
        return Qt.rect(panels.x + p.x, panels.y + p.y, p.width * (side ? shown : 1), p.height * (side ? 1 : shown));
    }

    // Hover areas take the mouse also over windows
    R {
        objectName: "hover dashboard"
    }
    R {
        objectName: "hover launcher"
    }
    R {
        objectName: "hover session"
    }
    R {
        objectName: "hover sidebar"
    }
    R {
        objectName: "hover osd"
    }
    R {
        objectName: "hover utilities"
    }

    // ponytail: bar hover zone — only as wide/tall as the bar itself so input doesn't leak to windows below
    Region {
        x: root.barIsLeft ? 0 : (root.barIsRight ? win.width - bar.clampedWidth : 0)
        y: root.barIsTop ? 0 : (root.barIsBottom ? win.height - bar.clampedHeight : 0)
        width: root.barIsLeft || root.barIsRight ? bar.clampedWidth : win.width
        height: root.barIsLeft || root.barIsRight ? win.height : bar.clampedHeight
        intersection: Intersection.Subtract
    }

    // Widgets in their own windows, at the edges and beside them on an empty desktop, but not over
    // a bar or panel that is open
    R {
        objectName: "widget 0"
        intersection: Intersection.Combine
    }
    R {
        objectName: "widget 1"
        intersection: Intersection.Combine
    }
    R {
        objectName: "widget 2"
        intersection: Intersection.Combine
    }
    R {
        objectName: "widget 3"
        intersection: Intersection.Combine
    }
    R {
        objectName: "widget 4"
        intersection: Intersection.Combine
    }
    R {
        objectName: "widget 5"
        intersection: Intersection.Combine
    }
    R {
        objectName: "widget 6"
        intersection: Intersection.Combine
    }
    R {
        objectName: "widget 7"
        intersection: Intersection.Combine
    }

    R {
        objectName: "bar"
    }
    R {
        objectName: "strip dashboard"
    }
    R {
        objectName: "strip launcher"
    }
    R {
        objectName: "strip session"
    }
    R {
        objectName: "strip sidebar"
    }
    R {
        objectName: "strip osd"
    }
    R {
        objectName: "strip utilities"
    }
    R {
        objectName: "notifications"
    }
    R {
        objectName: "popout"
    }

    // Attached panels stand inside the part that lets the mouse through
    R {
        objectName: "slot top-start"
    }
    R {
        objectName: "slot top-center"
    }
    R {
        objectName: "slot top-end"
    }
    R {
        objectName: "slot bottom-start"
    }
    R {
        objectName: "slot bottom-center"
    }
    R {
        objectName: "slot bottom-end"
    }
    R {
        objectName: "slot left-start"
    }
    R {
        objectName: "slot left-center"
    }
    R {
        objectName: "slot left-end"
    }
    R {
        objectName: "slot right-start"
    }
    R {
        objectName: "slot right-center"
    }
    R {
        objectName: "slot right-end"
    }

    component R: Region {
        x: root.place(objectName).x
        y: root.place(objectName).y
        width: root.place(objectName).width
        height: root.place(objectName).height
        intersection: Intersection.Subtract
    }
}
