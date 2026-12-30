import QtQuick
import QtQuick.Layouts
import Quickshell
import "WidgetRegistry.js" as Registry

// Vertical host: lays widget frames out in a column. Hit-testing and the live
// frame list come from WidgetHostCore and are exposed as properties, so call
// sites (`host.hitTest(...)`, `host.frames`) work the same on either host.
ColumnLayout {
    id: root

    required property var items
    property var hostContext
    property string orientation: "vertical"

    readonly property var frames: core.frames
    readonly property var hitTest: core.hitTest
    readonly property var frameFor: core.frameFor

    // One array drives both the repeater count and every delegate's item, so
    // the child order always equals the item order. A ScriptModel reorders its
    // values without moving the delegates it already created, which rendered a
    // dragged widget at its old slot.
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
