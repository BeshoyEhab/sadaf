import QtQuick
import qs.modules.widgets

// One part of the bar (start, center or end): a column on a bar at the side, a row on one
// at the top or bottom.
Loader {
    id: root

    required property bool vertical
    required property var items
    required property Item bar
    property real spacing

    readonly property var frames: item?.frames ?? [] // qmllint disable missing-property

    sourceComponent: vertical ? column : row

    Component {
        id: column

        WidgetHost {
            spacing: root.spacing
            items: root.items
            hostContext: root.bar
        }
    }

    Component {
        id: row

        WidgetRowHost {
            spacing: root.spacing
            items: root.items
            hostContext: root.bar
        }
    }
}
