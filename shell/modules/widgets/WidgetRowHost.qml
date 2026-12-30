import QtQuick
import QtQuick.Layouts
import Quickshell
import Caelestia.Config
import "WidgetRegistry.js" as Registry

// Horizontal host: the row counterpart of WidgetHost, for windows and top or
// bottom panels. Same public surface (`items`, `hostContext`, `orientation`,
// `frames`, `hitTest`, `frameFor`) so a widget cannot tell which host it is in
// beyond the orientation it is given.
RowLayout {
    id: root

    required property var items
    property var hostContext
    property string orientation: "horizontal"

    spacing: Tokens.spacing.medium

    readonly property var frames: core.frames
    readonly property var hitTest: core.hitTest
    readonly property var frameFor: core.frameFor

    // Same integer-model rule as WidgetHost: the layout follows child order,
    // so the child order must be the item order at all times.
    readonly property var visibleItems: Registry.visibleItems(root.items)

    WidgetHostCore {
        id: core
        repeater: frameRepeater
        nursery: nursery
    }

    onVisibleItemsChanged: core.forget(visibleItems)

    Item {
        id: nursery

        visible: false // So the layout leaves it out
    }

    Repeater {
        id: frameRepeater

        model: root.visibleItems.length

        delegate: WidgetFrame {
            id: frame

            required property int index

            keeper: core
            item: root.visibleItems[index]
            hostContext: root.hostContext
            orientation: root.orientation
        }
    }
}
