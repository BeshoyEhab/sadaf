import QtQuick
import QtQuick.Layouts
import Caelestia.Config
import qs.components
import qs.services

// A widget as a word with its symbol: in the editor's panel, and in the hand when dragged from there
StyledRect {
    id: root

    property var meta // From WidgetRegistry
    property bool lifted
    property bool selected
    property bool addable

    readonly property color onColour: lifted || selected ? Colours.palette.m3onPrimaryContainer : Colours.palette.m3onSurface

    implicitWidth: row.implicitWidth + Tokens.padding.medium * 2
    implicitHeight: row.implicitHeight + Tokens.padding.small * 2
    radius: Tokens.rounding.full
    color: lifted || selected ? Colours.palette.m3primaryContainer : Colours.palette.m3surfaceContainerHighest

    RowLayout {
        id: row

        anchors.centerIn: parent
        spacing: Tokens.spacing.small

        MaterialIcon {
            text: root.meta?.icon ?? "widgets"
            color: root.onColour
            fontStyle: Tokens.font.icon.small
        }

        StyledText {
            Accessible.ignored: true // Said by the chip
            text: root.meta?.name ?? ""
            color: root.onColour
        }

        MaterialIcon {
            visible: root.addable
            text: "add"
            color: Colours.palette.m3primary
            fontStyle: Tokens.font.icon.small
        }
    }
}
