import QtQuick
import Quickshell
import qs.components
import qs.services
import qs.modules.widgets
import qs.modules.surfaces

// A widget strip pinned to one of the twelve frame slots, inside the dock's
// already-inset interior (`Panels`), so it lives in the frame's layer surface:
// it is clipped, masked and stacked with the rest of the dock rather than
// getting a window of its own.
//
// Slots are `<edge>-<align>`: `top-start`, `bottom-center`, `right-end`, … An
// edge slot pins that edge and aligns along the other axis; the default
// `start` align means a left strip starts at the top, a top strip at the left.
Item {
    id: root

    required property var surface
    required property DrawerVisibilities visibilities
    property ShellScreen screen
    property bool fullscreen: false

    readonly property var hostContext: root
    readonly property PopoverBroker popovers: broker
    readonly property string slot: surface?.slot || ""
    readonly property string edge: (slot.split("-")[0] || "top")
    readonly property string align: (slot.split("-")[1] || "start")
    readonly property bool horizontal: edge === "top" || edge === "bottom"
    readonly property var surfaceItems: SurfaceLayout.itemsFor(surface, "")

    // Host contract, same properties a widget reads on the dock or in a window.
    readonly property real activeWindowMaxHeight: horizontal ? screen.width * 0.25 : Math.max(0, height * 0.5)

    // Screen-space provider for the layout editor. The dock's own provider
    // covers the frame regions; this one covers the strip pinned inside it.
    function target(): var {
        if (!root.surface || !root.screen || root.screen.name !== LayoutEditor.screenName)
            return null;
        const host = root.horizontal ? row : column;
        const origin = root.mapToItem(null, 0, 0);
        return {
            surfaceId: root.surface.id,
            region: "",
            kind: "panel",
            orientation: root.horizontal ? "horizontal" : "vertical",
            x: origin.x,
            y: origin.y,
            w: root.width,
            h: root.height,
            rawCount: root.surfaceItems.length,
            pictured: true, // See LayoutEditor.regionTarget
            items: LayoutEditor.itemsOf(host, 0, 0)
        };
    }

    Component.onCompleted: {
        if (root.surface) {
            SurfaceLayout.registerBroker(root.surface.id, broker);
            LayoutEditor.registerSurface("attached:" + root.surface.id, root.screen?.name ?? "", () => root.target(), root);
        }
    }

    Component.onDestruction: {
        if (root.surface) {
            SurfaceLayout.unregisterBroker(root.surface.id, broker);
            LayoutEditor.unregisterSurface("attached:" + root.surface.id, root);
        }
    }

    visible: surface ? surface.enabled !== false : false
    implicitWidth: horizontal ? row.implicitWidth : column.implicitWidth
    implicitHeight: horizontal ? row.implicitHeight : column.implicitHeight

    // A left/right slot pins its edge and starts at the top; a top/bottom slot
    // pins that edge and starts at the left. `center` and `end` move it along
    // the other axis. Both branches read `parent.width`/`parent.height` only.
    x: {
        if (edge === "left")
            return 0;
        if (edge === "right")
            return parent.width - width;
        if (align === "center")
            return (parent.width - width) / 2;
        if (align === "end")
            return parent.width - width;
        return 0;
    }

    y: {
        if (edge === "top")
            return 0;
        if (edge === "bottom")
            return parent.height - height;
        if (align === "center")
            return (parent.height - height) / 2;
        if (align === "end")
            return parent.height - height;
        return 0;
    }

    PopoverBroker {
        id: broker

        onDetachRequested: mode => console.log("[surfaces] detach from a panel ignored:", mode)
    }

    HostHover {
        widgets: root.horizontal ? row : column
        broker: broker
    }

    PopoverSurface {
        broker: broker
        anchorItem: root.horizontal ? row : column
        horizontal: root.horizontal
    }

    WidgetRowHost {
        id: row

        anchors.centerIn: parent
        visible: root.horizontal
        items: root.surfaceItems
        hostContext: root
        orientation: "horizontal"
    }

    WidgetHost {
        id: column

        anchors.centerIn: parent
        visible: !root.horizontal
        items: root.surfaceItems
        hostContext: root
        orientation: "vertical"
    }
}
