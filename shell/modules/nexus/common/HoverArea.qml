import QtQuick
import QtQuick.Layouts
import Caelestia.Config
import qs.components.controls
import qs.services
import qs.modules.nexus
import qs.modules.nexus.common

// Where and how a panel opens with the mouse. The same for every panel.
ColumnLayout {
    id: root

    required property NexusState nState
    required property string panel // Its name in the config
    property int maxHeight: 200
    property string title: qsTr("Place and hover area")
    // Turn off where the page has its own row for it
    property bool hoverRow: true
    readonly property var options: GlobalConfig[panel]
    readonly property bool draggable: options.dragThreshold !== undefined

    function reset(): void {
        PanelPlaces.move(panel, PanelPlaces.usual(panel));
        const usual = PanelPlaces.usualArea(panel);
        options.hoverWidth = usual.width;
        options.hoverHeight = usual.height;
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

    LinkRow {
        first: true
        last: !root.hoverRow && !root.options.showOnHover && !root.draggable
        nState: root.nState
        icon: "dashboard_customize"
        text: qsTr("Where it opens: %1").arg(PanelPlaces.labels[PanelPlaces.places[root.panel]])
        subtext: qsTr("Arrange all panels on one map, and change their size")
        place: "places"
    }

    ToggleRow {
        visible: root.hoverRow
        last: !root.options.showOnHover && !root.draggable
        text: qsTr("Open with the mouse")
        subtext: qsTr("When it touches the screen edge there")
        checked: root.options.showOnHover
        onToggled: root.options.showOnHover = checked
    }

    StepperRow {
        visible: root.options.showOnHover
        label: qsTr("Area width")
        subtext: qsTr("Pixels")
        value: root.options.hoverWidth
        from: 10
        to: 1920
        stepSize: root.maxHeight > 200 ? 25 : 50
        onMoved: v => root.options.hoverWidth = v
    }

    StepperRow {
        visible: root.options.showOnHover
        label: qsTr("Area height")
        subtext: qsTr("Pixels")
        value: root.options.hoverHeight
        from: 10
        to: root.maxHeight
        stepSize: root.maxHeight > 200 ? 25 : 10
        onMoved: v => root.options.hoverHeight = v
    }

    ToggleRow {
        visible: root.options.showOnHover
        last: !root.draggable
        text: qsTr("Mark the area")
        subtext: qsTr("Show it in colour on the screen")
        checked: root.options.showHoverIndicator
        onToggled: root.options.showHoverIndicator = checked
    }

    StepperRow {
        visible: root.draggable
        last: true
        label: qsTr("Drag distance")
        subtext: qsTr("Pixels to drag from the edge before it opens")
        value: root.options.dragThreshold ?? 0
        from: 0
        to: 200
        stepSize: 5
        onMoved: v => root.options.dragThreshold = v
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
