pragma ComponentBehavior: Bound

import QtQuick
import Caelestia.Config
import qs.components
import qs.services

// A small drawing of the desktop with a look from Looks.sketch
Item {
    id: root

    required property var sketch
    readonly property bool side: sketch.edge === "left" || sketch.edge === "right"
    readonly property real unit: width / 100
    readonly property real barSize: unit * 7
    readonly property real frame: Math.max(1, sketch.border * unit * 0.16)
    readonly property color panel: Qt.alpha(Colours.palette.m3surface, sketch.clear ? 0.65 : 1)

    function inset(edge: string): real {
        return edge === sketch.edge && !sketch.hidden ? barSize : frame;
    }

    implicitHeight: width * 9 / 16

    // The wallpaper, seen through a clear frame
    StyledRect {
        anchors.fill: parent
        radius: Tokens.rounding.small
        gradient: Gradient {
            GradientStop {
                position: 0
                color: Colours.palette.m3primaryContainer
            }

            GradientStop {
                position: 1
                color: Colours.palette.m3tertiaryContainer
            }
        }
    }

    StyledRect {
        anchors.fill: parent
        radius: Tokens.rounding.small
        color: root.panel
    }

    StyledRect {
        id: desk

        anchors.fill: parent
        anchors.leftMargin: root.inset("left")
        anchors.rightMargin: root.inset("right")
        anchors.topMargin: root.inset("top")
        anchors.bottomMargin: root.inset("bottom")
        radius: root.sketch.rounding * root.unit * 0.16
        clip: true
        gradient: Gradient {
            GradientStop {
                position: 0
                color: Colours.palette.m3primaryContainer
            }

            GradientStop {
                position: 1
                color: Colours.palette.m3tertiaryContainer
            }
        }

        Row {
            visible: root.sketch.bars
            anchors.bottom: parent.bottom
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: root.unit

            Repeater {
                model: 16

                StyledRect {
                    required property int index

                    anchors.bottom: parent?.bottom
                    width: root.unit * 3
                    height: root.unit * (3 + 9 * Math.abs(Math.sin(index * 1.7)))
                    color: Qt.alpha(Colours.palette.m3primary, 0.5)
                }
            }
        }

        StyledRect {
            visible: root.sketch.clock !== ""
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.margins: root.unit * 5
            width: root.unit * (root.sketch.clock === "cookie" ? 15 : 18)
            height: root.unit * (root.sketch.clock === "cookie" ? 15 : 7)
            radius: root.sketch.clock === "cookie" ? width / 2 : root.unit * 2
            color: Colours.palette.m3primary
        }
    }

    // The hidden taskbar waits at its edge
    StyledRect {
        visible: root.sketch.hidden
        x: root.sketch.edge === "right" ? parent.width - width : root.side ? 0 : (parent.width - width) / 2
        y: root.sketch.edge === "bottom" ? parent.height - height : root.side ? (parent.height - height) / 2 : 0
        width: root.unit * (root.side ? 1.5 : 30)
        height: root.unit * (root.side ? 20 : 1.5)
        radius: Tokens.rounding.full
        color: Colours.palette.m3primary
    }

    Item {
        id: bar

        visible: !root.sketch.hidden
        x: root.sketch.edge === "right" ? parent.width - width : 0
        y: root.sketch.edge === "bottom" ? parent.height - height : 0
        width: root.side ? root.barSize : parent.width
        height: root.side ? parent.height : root.barSize

        LookBarPart {
            anchors.left: parent.left
            anchors.top: parent.top
            anchors.margins: root.unit * 2
            side: root.side
            unit: root.unit
            widgets: root.sketch.regions.start
        }

        LookBarPart {
            anchors.centerIn: parent
            side: root.side
            unit: root.unit
            widgets: root.sketch.regions.center
        }

        LookBarPart {
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.margins: root.unit * 2
            side: root.side
            unit: root.unit
            widgets: root.sketch.regions.end
        }
    }
}
