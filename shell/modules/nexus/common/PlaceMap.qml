pragma ComponentBehavior: Bound

import QtQuick
import Caelestia.Config
import qs.components
import qs.services

// A small picture of the screen with the bar and every panel at its place. A click picks
// the nearest place for `panel`.
Item {
    id: root

    required property string panel
    required property var places
    property list<string> moving // Others that change too
    readonly property var names: ({
            sidebar: qsTr("Sidebar"),
            dashboard: qsTr("Dashboard"),
            launcher: qsTr("Launcher"),
            utilities: qsTr("Utilities"),
            session: qsTr("Session menu"),
            osd: qsTr("Volume popup")
        })
    readonly property var icons: ({
            sidebar: "notifications",
            dashboard: "dashboard",
            launcher: "apps",
            utilities: "handyman",
            session: "power_settings_new",
            osd: "volume_up"
        })
    readonly property var areas: PanelPlaces.sketch(places)
    readonly property var choices: PanelPlaces.placesFor(panel)
    readonly property int barSize: 14

    signal picked(place: string)

    implicitWidth: 480
    implicitHeight: width * 9 / 16

    StyledRect {
        anchors.fill: parent
        radius: Tokens.rounding.medium
        color: Colours.palette.m3surfaceContainerLowest
        border.width: 2
        border.color: Colours.palette.m3outline
    }

    StyledRect {
        readonly property bool side: PanelPlaces.barEdge === "left" || PanelPlaces.barEdge === "right"

        x: PanelPlaces.barEdge === "right" ? parent.width - width - 4 : 4
        y: PanelPlaces.barEdge === "bottom" ? parent.height - height - 4 : 4
        width: side ? root.barSize - 4 : parent.width - 8
        height: side ? parent.height - 8 : root.barSize - 4
        radius: Tokens.rounding.full
        color: Colours.palette.m3outlineVariant
    }

    Item {
        id: space

        function gap(edge: string): real {
            return PanelPlaces.barEdge === edge ? root.barSize + 4 : 6;
        }

        anchors.fill: parent
        anchors.leftMargin: gap("left")
        anchors.rightMargin: gap("right")
        anchors.topMargin: gap("top")
        anchors.bottomMargin: gap("bottom")

        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: event => root.picked(PanelPlaces.nearest(root.panel, event.x / width, event.y / height))
        }

        Repeater {
            model: PanelPlaces.names.length

            StyledRect {
                id: shape

                required property int index
                readonly property string name: PanelPlaces.names[index]
                readonly property rect area: root.areas[name]
                readonly property bool own: name === root.panel
                readonly property bool moves: root.moving.includes(name)
                readonly property color ink: own ? Colours.palette.m3onPrimaryContainer : moves ? Colours.palette.m3onTertiaryContainer : Colours.palette.m3onSurfaceVariant

                x: area.x * space.width + 1
                y: area.y * space.height + 1
                width: area.width * space.width - 2
                height: area.height * space.height - 2
                z: own ? 2 : moves ? 1 : 0
                radius: Tokens.rounding.small
                color: own ? Colours.palette.m3primaryContainer : moves ? Colours.palette.m3tertiaryContainer : Colours.palette.m3surfaceContainerHigh
                border.width: own || moves ? 2 : 1
                border.color: own ? Colours.palette.m3primary : moves ? Colours.palette.m3tertiary : Colours.palette.m3outlineVariant

                Behavior on x {
                    Anim {}
                }

                Behavior on y {
                    Anim {}
                }

                Column {
                    anchors.centerIn: parent

                    MaterialIcon {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: root.icons[shape.name]
                        color: shape.ink
                    }

                    StyledText {
                        visible: implicitWidth < shape.width - 8
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: root.names[shape.name]
                        color: shape.ink
                        font: Tokens.font.label.small
                    }
                }
            }
        }

        // The places it can take
        Repeater {
            model: root.choices.length

            StyledRect {
                required property int index
                readonly property string place: root.choices[index]
                readonly property var at: PanelPlaces.spot(place)

                x: at.x * space.width - width * (at.x === 1 ? 1.4 : at.x === 0 ? -0.4 : 0.5)
                y: at.y * space.height - height * (at.y === 1 ? 1.4 : at.y === 0 ? -0.4 : 0.5)
                z: 3
                width: 10
                height: 10
                radius: Tokens.rounding.full
                color: root.places[root.panel] === place ? Colours.palette.m3primary : Colours.palette.m3surface
                border.width: 2
                border.color: Colours.palette.m3primary
            }
        }
    }
}
