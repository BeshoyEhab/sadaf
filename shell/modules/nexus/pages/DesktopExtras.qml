import QtQuick
import QtQuick.Layouts
import Caelestia.Config
import qs.modules.nexus.common

PageBase {
    id: root

    title: qsTr("Clock & visualiser")

    ColumnLayout {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        width: root.cappedWidth
        spacing: Tokens.spacing.extraSmall / 2

        SectionHeader {
            first: true
            text: qsTr("Clock")
        }

        ToggleRow {
            first: true
            last: !GlobalConfig.background.desktopClock.enabled
            text: qsTr("Desktop clock")
            subtext: qsTr("Show a clock on the wallpaper")
            checked: GlobalConfig.background.desktopClock.enabled
            onToggled: GlobalConfig.background.desktopClock.enabled = checked
        }

        NavRow {
            last: true
            visible: GlobalConfig.background.desktopClock.enabled
            icon: "schedule"
            label: qsTr("Look of the clock")
            status: ({ cookie: qsTr("Cookie (Android)"), analog: qsTr("Analog") })[GlobalConfig.background.desktopClock.clockStyle] ?? qsTr("Digital")
            onClicked: root.nState.openSubPage(1)
        }

        SectionHeader {
            text: qsTr("Music visualiser")
        }

        ToggleRow {
            first: true
            text: qsTr("Music visualiser")
            subtext: qsTr("Bars on the wallpaper that move with the sound")
            checked: Config.background.visualiser.enabled
            onToggled: GlobalConfig.background.visualiser.enabled = checked
        }

        NavRow {
            last: true
            icon: "graphic_eq"
            label: qsTr("Look of the visualiser")
            status: qsTr("Bars, also in the dashboard, and microphone")
            onClicked: root.nState.openSubPage(2)
        }
    }
}
