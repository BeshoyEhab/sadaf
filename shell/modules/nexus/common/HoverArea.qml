import QtQuick
import QtQuick.Layouts
import Quickshell
import Caelestia.Config
import qs.components
import qs.components.controls
import qs.services
import qs.utils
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

    readonly property list<string> places: PanelPlaces.placesFor(panel)
    readonly property var placeNames: ({
            "top-start": qsTr("Top left"),
            "top-center": qsTr("Top"),
            "top-end": qsTr("Top right"),
            "bottom-start": qsTr("Bottom left"),
            "bottom-center": qsTr("Bottom"),
            "bottom-end": qsTr("Bottom right"),
            "left-start": qsTr("Left, upper part"),
            "left-center": qsTr("Left"),
            "left-end": qsTr("Left, lower part"),
            "right-start": qsTr("Right, upper part"),
            "right-center": qsTr("Right"),
            "right-end": qsTr("Right, lower part")
        })

    // Chosen here, but not used until "Apply"
    property string chosen
    readonly property string place: PanelPlaces.places[panel]
    readonly property bool waiting: chosen !== "" && chosen !== place
    readonly property var after: PanelPlaces.after(panel, waiting ? chosen : place)
    readonly property var others: waiting ? PanelPlaces.names.filter(n => n !== panel && after[n] !== PanelPlaces.places[n]) : []

    function reset(): void {
        chosen = "";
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

    // Choosing in the menu ends a binding of `active`, so it is set
    function showChoice(): void {
        row.active = choices.instances[places.indexOf(after[panel])] ?? null;
    }

    onAfterChanged: showChoice()

    SelectRow {
        id: row

        first: true
        Component.onCompleted: root.showChoice()
        label: qsTr("Where it opens")
        subtext: qsTr("Choose here or click on the map")
        menuItems: choices.instances
        fallbackText: root.placeNames[root.after[root.panel]] ?? ""
        onSelected: item => root.chosen = root.places[choices.instances.indexOf(item)]

        Variants {
            id: choices

            model: root.places

            MenuItem {
                required property string modelData

                text: root.placeNames[modelData]
            }
        }
    }

    ConnectedRect {
        Layout.fillWidth: true
        last: !root.hoverRow && !root.options.showOnHover && !root.draggable
        implicitHeight: preview.implicitHeight + Tokens.padding.large * 2

        ColumnLayout {
            id: preview

            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: Tokens.padding.large
            spacing: Tokens.spacing.medium

            PlaceMap {
                id: map

                Layout.alignment: Qt.AlignHCenter
                Layout.fillWidth: true
                Layout.maximumWidth: 520
                panel: root.panel
                places: root.after
                moving: root.others
                onPicked: place => root.chosen = place
            }

            RowLayout {
                spacing: Tokens.spacing.small

                StyledText {
                    Layout.fillWidth: true
                    // Always two lines high, so that nothing moves away under the mouse
                    Layout.minimumHeight: TextSize.tall(34)
                    verticalAlignment: Text.AlignVCenter
                    wrapMode: Text.WordWrap
                    color: Colours.palette.m3onSurfaceVariant
                    font: Tokens.font.label.small
                    text: {
                        if (!root.waiting)
                            return qsTr("This is how it is now.");
                        const moves = root.others.map(n => qsTr("%1 moves to: %2.").arg(map.names[n]).arg(root.placeNames[root.after[n]]));
                        return [qsTr("Not changed yet."), ...moves].join(" ");
                    }
                }

                TextButton {
                    type: TextButton.Text
                    disabled: !root.waiting
                    text: qsTr("Cancel")
                    onClicked: root.chosen = ""
                }

                TextButton {
                    type: TextButton.Filled
                    isRound: true
                    horizontalPadding: Tokens.padding.large
                    disabled: !root.waiting
                    text: qsTr("Apply")
                    onClicked: {
                        PanelPlaces.move(root.panel, root.chosen);
                        root.chosen = "";
                    }
                }
            }
        }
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
