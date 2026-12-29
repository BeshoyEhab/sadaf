import QtQuick
import QtQuick.Layouts
import Caelestia.Config
import qs.components
import qs.components.controls
import qs.services

// What can be done in the arrange mode, and the way out of it.
StyledRect {
    implicitWidth: row.implicitWidth + Tokens.padding.large + Tokens.padding.small
    implicitHeight: row.implicitHeight + Tokens.padding.small * 2
    radius: Tokens.rounding.full
    color: Colours.palette.m3surfaceContainer

    RowLayout {
        id: row

        anchors.verticalCenter: parent.verticalCenter
        x: Tokens.padding.large
        spacing: Tokens.spacing.large

        StyledText {
            text: qsTr("Drag to move or add. Click a part of the bar for its settings.")
            color: Colours.palette.m3onSurfaceVariant
        }

        TextButton {
            text: qsTr("Done")
            onClicked: LayoutEditor.leave()
        }
    }
}
