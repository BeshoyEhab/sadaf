import QtQuick
import QtQuick.Layouts
import Caelestia.Config
import qs.components.controls
import qs.modules.nexus
import qs.modules.nexus.common

// Where and how a panel opens with the mouse. The same for every panel.
ColumnLayout {
    id: root

    required property NexusState nState
    required property string panel // Its name in the config
    required property string defaultEdge
    required property int defaultWidth
    required property int defaultHeight
    property int maxHeight: 200
    property string title: qsTr("Opening with the mouse")
    readonly property var options: GlobalConfig[panel]

    readonly property list<string> edges: ["top", "bottom", "left", "right", "topLeft", "topRight", "bottomLeft", "bottomRight"]
    readonly property list<MenuItem> edgeItems: [
        MenuItem {
            text: qsTr("Top")
        },
        MenuItem {
            text: qsTr("Bottom")
        },
        MenuItem {
            text: qsTr("Left")
        },
        MenuItem {
            text: qsTr("Right")
        },
        MenuItem {
            text: qsTr("Top left")
        },
        MenuItem {
            text: qsTr("Top right")
        },
        MenuItem {
            text: qsTr("Bottom left")
        },
        MenuItem {
            text: qsTr("Bottom right")
        }
    ]

    function reset(): void {
        options.hoverEdge = defaultEdge;
        options.hoverWidth = defaultWidth;
        options.hoverHeight = defaultHeight;
        options.showHoverIndicator = false;
        const monitor = nState.screen?.name ? GlobalConfig.forScreen(nState.screen.name)?.[panel] : null;
        for (const o of monitor ? ["hoverEdge", "hoverWidth", "hoverHeight", "showHoverIndicator"] : [])
            monitor.resetOption(o);
    }

    Layout.fillWidth: true
    spacing: Tokens.spacing.extraSmall / 2

    SectionHeader {
        text: root.title
    }

    SelectRow {
        first: true
        label: qsTr("Screen edge")
        subtext: qsTr("Where the mouse opens this panel")
        menuItems: root.edgeItems
        active: root.edgeItems[Math.max(0, root.edges.indexOf(root.options.hoverEdge))]
        onSelected: item => root.options.hoverEdge = root.edges[root.edgeItems.indexOf(item)]
    }

    StepperRow {
        label: qsTr("Area width")
        subtext: qsTr("Pixels")
        value: root.options.hoverWidth
        from: 10
        to: root.maxHeight > 200 ? 500 : 1920
        stepSize: root.maxHeight > 200 ? 25 : 50
        onMoved: v => root.options.hoverWidth = v
    }

    StepperRow {
        label: qsTr("Area height")
        subtext: qsTr("Pixels")
        value: root.options.hoverHeight
        from: 10
        to: root.maxHeight
        stepSize: root.maxHeight > 200 ? 25 : 10
        onMoved: v => root.options.hoverHeight = v
    }

    StepperRow {
        label: qsTr("Drag distance")
        subtext: qsTr("Pixels to drag from the edge before it opens")
        value: root.options.dragThreshold
        from: 0
        to: 200
        stepSize: 5
        onMoved: v => root.options.dragThreshold = v
    }

    ToggleRow {
        last: true
        text: qsTr("Mark the area")
        subtext: qsTr("Show it in colour on the screen")
        checked: root.options.showHoverIndicator
        onToggled: root.options.showHoverIndicator = checked
    }

    TextButton {
        Layout.alignment: Qt.AlignRight
        Layout.topMargin: Tokens.spacing.small
        type: TextButton.Tonal
        isRound: true
        horizontalPadding: Tokens.padding.large
        text: qsTr("Reset to default")
        onClicked: root.reset()
    }
}
