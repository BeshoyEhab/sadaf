import QtQuick
import Caelestia.Config
import qs.components
import qs.services

// One key of a shortcut, drawn like a physical keycap
StyledRect {
    id: root

    property string label

    visible: label.length > 0
    implicitWidth: capText.implicitWidth + Tokens.padding.small * 2
    implicitHeight: 32
    radius: Tokens.rounding.small
    color: Colours.palette.m3surfaceContainerHighest
    border.width: 1
    border.color: Colours.palette.m3outlineVariant

    StyledText {
        id: capText

        anchors.centerIn: parent
        text: root.label
        color: Colours.palette.m3onSurface
        font: Tokens.font.body.medium
    }
}
