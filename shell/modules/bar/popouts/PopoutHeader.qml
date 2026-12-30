import QtQuick
import QtQuick.Layouts
import Caelestia.Config
import qs.components
import qs.components.controls
import qs.services

// The first line of a popout: what it is, and its on/off switch or main value.
RowLayout {
    id: root

    required property string title
    property string value
    property bool switchable
    property alias checked: toggle.checked

    signal toggled(on: bool)

    spacing: Tokens.spacing.medium

    StyledText {
        Layout.fillWidth: true
        text: root.title
        font: Tokens.font.title.small
        elide: Text.ElideRight
    }

    StyledText {
        visible: text !== ""
        text: root.value
        color: Colours.palette.m3primary
        font: Tokens.font.title.small
    }

    StyledSwitch {
        id: toggle

        Accessible.name: root.title
        visible: root.switchable
        onToggled: root.toggled(checked)
    }
}
