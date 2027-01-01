pragma ComponentBehavior: Bound

import QtQuick
import Caelestia.Config
import qs.components
import qs.services
import qs.utils

// The title of a group, or a row of emojis
Item {
    id: root

    required property var line // See EmojiRows.lines
    required property string title
    required property int columns
    required property real cell
    required property int current

    signal pointed(row: var)
    signal unpointed(row: var)
    signal picked(row: var, number: int, more: bool)

    width: cell * columns
    height: line?.header ? TextSize.tall(32) : cell

    StyledText {
        visible: root.line?.header ?? false
        anchors.left: parent.left
        anchors.leftMargin: Tokens.padding.small
        anchors.verticalCenter: parent.verticalCenter
        text: root.title
        color: Colours.palette.m3onSurfaceVariant
        font: Tokens.font.label.medium
    }

    Row {
        visible: !(root.line?.header ?? true)

        Repeater {
            model: root.columns

            Item {
                id: one

                required property int index
                readonly property var row: root.line?.items[index] ?? null
                readonly property int number: (root.line?.from ?? 0) + index

                width: root.cell
                height: root.cell
                visible: row !== null

                Accessible.role: Accessible.Button
                Accessible.name: row?.name ?? ""
                Accessible.onPressAction: root.picked(row, number, false)

                Rectangle {
                    anchors.fill: parent
                    anchors.margins: 2
                    visible: area.containsMouse || one.number === root.current
                    radius: Tokens.rounding.small
                    color: one.number === root.current ? Colours.palette.m3secondaryContainer : Colours.palette.m3surfaceContainerHighest
                }

                Text {
                    Accessible.ignored: true
                    anchors.centerIn: parent
                    text: one.row ? Emojis.toned(one.row) : ""
                    textFormat: Text.PlainText
                    color: one.number === root.current ? Colours.palette.m3onSecondaryContainer : Colours.palette.m3onSurface
                    // Whichever emoji font is chosen. Without it, joined ones fall apart into their pieces
                    font.family: "emoji"
                    font.pixelSize: Math.round(root.cell * 0.58)
                }

                MouseArea {
                    id: area

                    anchors.fill: parent
                    hoverEnabled: true
                    onEntered: root.pointed(one.row)
                    onExited: root.unpointed(one.row)
                    onClicked: event => root.picked(one.row, one.number, (event.modifiers & Qt.ShiftModifier) !== 0)
                }
            }
        }
    }
}
