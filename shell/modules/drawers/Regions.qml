pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Caelestia.Config
import qs.modules.bar as Bar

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

    // Hover areas take the mouse also over windows
    Hover {
        name: "dashboard"
    }
    Hover {
        name: "launcher"
    }
    Hover {
        name: "session"
    }
    Hover {
        name: "sidebar"
    }
    Hover {
        name: "osd"
    }
    Hover {
        name: "utilities"
    }

    // ponytail: bar hover zone — only as wide/tall as the bar itself so input doesn't leak to windows below
    Region {
        x: root.barIsLeft ? 0 : (root.barIsRight ? win.width - bar.clampedWidth : 0)
        y: root.barIsTop ? 0 : (root.barIsBottom ? win.height - bar.clampedHeight : 0)
        width: root.barIsLeft || root.barIsRight ? bar.clampedWidth : win.width
        height: root.barIsLeft || root.barIsRight ? win.height : bar.clampedHeight
        intersection: Intersection.Subtract
    }

    // Widgets in their own windows, but not over a bar or panel that is open
    WidgetHole {
        index: 0
        screenName: root.win.screen?.name ?? ""
    }
    WidgetHole {
        index: 1
        screenName: root.win.screen?.name ?? ""
    }
    WidgetHole {
        index: 2
        screenName: root.win.screen?.name ?? ""
    }
    WidgetHole {
        index: 3
        screenName: root.win.screen?.name ?? ""
    }
    WidgetHole {
        index: 4
        screenName: root.win.screen?.name ?? ""
    }
    WidgetHole {
        index: 5
        screenName: root.win.screen?.name ?? ""
    }
    WidgetHole {
        index: 6
        screenName: root.win.screen?.name ?? ""
    }
    WidgetHole {
        index: 7
        screenName: root.win.screen?.name ?? ""
    }
    R {
        panel: root.bar
        x: root.barIsRight ? root.win.width - width : 0
        y: root.barIsBottom ? root.win.height - height : 0
        width: root.barOpen ? panel.width : 0
        height: root.barOpen ? panel.height : 0
    }

    Strip {
        name: "dashboard"
    }
    Strip {
        name: "launcher"
    }
    Strip {
        name: "session"
    }
    Strip {
        name: "sidebar"
    }
    Strip {
        name: "osd"
    }
    Strip {
        name: "utilities"
    }

    R {
        panel: root.panels.notifications
    }

    R {
        panel: root.panels.popoutsWrapper
        width: panel.width * (root.barIsLeft || root.barIsRight ? 1 - root.panels.popoutsWrapper.offsetScale : 1)
        height: panel.height * (root.barIsLeft || root.barIsRight ? 1 : 1 - root.panels.popoutsWrapper.offsetScale)
    }

    component R: Region {
        required property Item panel

        x: root.panels.x + panel.x
        y: root.panels.y + panel.y
        width: panel.width
        height: panel.height
        intersection: Intersection.Subtract
    }

    component Strip: Region {
        required property string name
        readonly property rect area: root.panels.strip(name)

        x: area.x
        y: area.y
        width: area.width
        height: area.height
        intersection: Intersection.Subtract
    }

    component Hover: Region {
        required property string name
        readonly property rect area: root.interactions.hoverable(name) ? root.interactions.area(name) : Qt.rect(0, 0, 0, 0)

        x: area.x
        y: area.y
        width: area.width
        height: area.height
        intersection: Intersection.Subtract
    }

    // Attached panels sit inside the pass-through interior, so their rectangles
    // must be cut out of the mask exactly like a drawer, or clicks go to the
    // window below. Geometry is mapped into the content item, which is the
    // coordinate space the mask uses (the R offsets above are an approximation
    // of the same thing).
    component S: Region {
        required property var slotItem

        property point origin: slotItem ? slotItem.mapToItem(root.win.contentItem, 0, 0) : Qt.point(0, 0)

        x: Math.round(origin.x)
        y: Math.round(origin.y)
        width: slotItem ? Math.round(slotItem.width) : 0
        height: slotItem ? Math.round(slotItem.height) : 0
        intersection: Intersection.Subtract
    }

    S { slotItem: root.panels.slotItem("top-start") }
    S { slotItem: root.panels.slotItem("top-center") }
    S { slotItem: root.panels.slotItem("top-end") }
    S { slotItem: root.panels.slotItem("bottom-start") }
    S { slotItem: root.panels.slotItem("bottom-center") }
    S { slotItem: root.panels.slotItem("bottom-end") }
    S { slotItem: root.panels.slotItem("left-start") }
    S { slotItem: root.panels.slotItem("left-center") }
    S { slotItem: root.panels.slotItem("left-end") }
    S { slotItem: root.panels.slotItem("right-start") }
    S { slotItem: root.panels.slotItem("right-center") }
    S { slotItem: root.panels.slotItem("right-end") }
}
