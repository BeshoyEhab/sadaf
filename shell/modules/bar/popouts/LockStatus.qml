import QtQuick.Layouts
import Caelestia.Config
import qs.components
import qs.services

ColumnLayout {
    spacing: Tokens.spacing.small

    PopoutHeader {
        Layout.fillWidth: true
        title: qsTr("Lock keys")
    }

    StyledText {
        text: Hypr.capsLock ? qsTr("Caps Lock is on") : qsTr("Caps Lock is off")
        color: Hypr.capsLock ? Colours.palette.m3primary : Colours.palette.m3onSurfaceVariant
    }

    StyledText {
        text: Hypr.numLock ? qsTr("Num Lock is on") : qsTr("Num Lock is off")
        color: Hypr.numLock ? Colours.palette.m3primary : Colours.palette.m3onSurfaceVariant
    }
}
