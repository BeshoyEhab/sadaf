import QtQuick
import QtQuick.Layouts
import Caelestia.Config
import qs.components
import qs.services
import qs.modules.nexus.common

PageBase {
    id: root

    title: qsTr("Keyboard shortcuts")

    ColumnLayout {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        width: root.cappedWidth
        spacing: Tokens.spacing.extraSmall / 2

        NavRow {
            first: true
            icon: "keyboard"
            label: qsTr("All shortcuts")
            status: qsTr("See and search them, also with Super+/")
            onClicked: root.nState.visit("keybinds", root, () => KeybindsModel.showRequested())
        }

        LinkRow {
            last: true
            nState: root.nState
            icon: "apps"
            text: qsTr("Keys in the launcher")
            subtext: qsTr("Under More options")
            place: "launcher"
        }

        StyledText {
            Layout.fillWidth: true
            Layout.topMargin: Tokens.spacing.medium
            Layout.leftMargin: Tokens.padding.small
            text: qsTr("To add or change shortcuts, edit ~/.config/hypr/custom/keybinds.lua. Updates leave that file alone.")
            color: Colours.palette.m3onSurfaceVariant
            font: Tokens.font.body.small
            wrapMode: Text.WordWrap
        }
    }
}
