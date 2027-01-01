import QtQuick
import QtQuick.Layouts
import qs.components
import qs.services

// The place of one widget in its host. The host keeps the widget itself (see
// WidgetHostCore.widgetFor); the frame shows it, stretches it when the item opted in via
// options.fillWidth, and reports failures through errorText instead of letting a bad widget
// take the whole host down.
Item {
    id: root

    required property var item
    required property var hostContext
    required property WidgetHostCore keeper
    property string orientation: "vertical"

    readonly property string entryId: root.item?.type ?? ""

    // Not an alias: `created` is a property of this item, not an object id, so
    // an alias reference cannot resolve it and the whole type fails to load.
    readonly property var widgetItem: root.created

    property string errorText: ""

    property var created: null

    // Arranging widgets: the others slide aside, without a change of the layout
    property real shiftX
    property real shiftY
    property bool sliding

    transform: Translate {
        x: root.shiftX
        y: root.shiftY
    }

    Behavior on shiftX {
        enabled: root.sliding

        Anim {
            type: Anim.StandardSmall
        }
    }

    Behavior on shiftY {
        enabled: root.sliding

        Anim {
            type: Anim.StandardSmall
        }
    }

    function showWidget(): void {
        // Without an item only for a moment, while the list and the number of frames catch
        // up with each other
        if (!root.item?.type) {
            root.created = null;
            return;
        }
        try {
            root.created = root.keeper.widgetFor(root.item, root, root.hostContext, root.orientation);
            root.errorText = root.created ? "" : "Unknown widget type: " + root.item.type;
        } catch (err) {
            root.created = null;
            root.errorText = "Widget failed to create: " + err;
        }
    }

    onItemChanged: root.showWidget()
    Component.onCompleted: root.showWidget()

    Layout.alignment: root.orientation === "vertical" ? Qt.AlignHCenter : Qt.AlignVCenter

    // A widget with nothing to show, like an empty tray, takes no gap either. Its neighbour moves
    // closer for it: a layout does not go below 0 for the empty one itself.
    readonly property bool empty: root.created && !root.errorText && !root.Layout.fillWidth && (root.orientation === "vertical" ? root.implicitHeight : root.implicitWidth) <= 0
    readonly property real spacing: (root.parent as ColumnLayout)?.spacing ?? (root.parent as RowLayout)?.spacing ?? 0
    readonly property real before: root.empty ? 0 : -root.spacing * root.keeper.emptyBeside(root, -1)
    readonly property real after: root.empty ? 0 : -root.spacing * root.keeper.emptyBeside(root, 1)

    Layout.topMargin: root.orientation === "vertical" ? root.before : 0
    Layout.bottomMargin: root.orientation === "vertical" ? root.after : 0
    Layout.leftMargin: root.orientation === "vertical" ? 0 : root.before
    Layout.rightMargin: root.orientation === "vertical" ? 0 : root.after
    Layout.fillWidth: root.item?.options?.fillWidth ?? false

    Binding {
        target: root.widgetItem
        property: "width"
        value: root.width
        when: root.widgetItem !== null && (root.item?.options?.fillWidth ?? false)
    }

    Text {
        id: errorLabel

        visible: root.errorText !== ""

        text: root.errorText

        color: Colours.palette.m3error
    }

    implicitWidth: root.errorText !== "" ? errorLabel.implicitWidth : (root.created ? root.created.implicitWidth : 0)

    implicitHeight: root.errorText !== "" ? errorLabel.implicitHeight : (root.created ? root.created.implicitHeight : 0)
}
