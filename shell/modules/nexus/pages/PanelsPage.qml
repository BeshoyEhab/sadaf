import QtQuick.Layouts
import Caelestia.Config
import qs.services
import qs.modules.nexus.common
import qs.modules.surfaces

PageBase {
    id: root

    title: qsTr("Panels")

    ColumnLayout {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        width: root.cappedWidth
        spacing: Tokens.spacing.extraSmall / 2

        NavRow {
            first: true
            icon: "dashboard"
            label: qsTr("Dashboard")
            status: Config.dashboard.enabled ? qsTr("On") : qsTr("Off")
            onClicked: root.nState.openSubPage(1)
        }

        NavRow {
            icon: "dock_to_bottom"
            label: qsTr("Taskbar")
            status: Config.bar.persistent ? qsTr("Always visible") : Config.bar.showOnHover ? qsTr("Shows on hover") : qsTr("Shows when dragged")
            onClicked: root.nState.openSubPage(2)
        }

        NavRow {
            icon: "apps"
            label: qsTr("Launcher")
            status: Config.launcher.enabled ? qsTr("On") : qsTr("Off")
            onClicked: root.nState.openSubPage(3)
        }

        NavRow {
            icon: "dock_to_right"
            label: qsTr("Sidebar")
            status: Config.sidebar.enabled ? qsTr("On") : qsTr("Off")
            onClicked: root.nState.openSubPage(4)
        }

        NavRow {
            icon: "construction"
            label: qsTr("Utilities")
            status: Config.utilities.enabled ? qsTr("On") : qsTr("Off")
            onClicked: root.nState.openSubPage(5)
        }

        NavRow {
            icon: "dashboard_customize"
            label: qsTr("Arrange widgets")
            status: qsTr("Drag widgets around the desktop")
            onClicked: {
                root.nState.close();
                LayoutEditor.toggle();
            }
        }

        NavRow {
            last: true
            icon: "keyboard"
            label: qsTr("Keyboard shortcuts")
            status: qsTr("See all of them")
            onClicked: {
                root.nState.close();
                KeybindsModel.showRequested();
            }
        }

        SectionHeader {
            text: qsTr("Fullscreen")
        }

        ToggleRow {
            first: true
            last: true
            text: qsTr("Show over fullscreen")
            subtext: qsTr("Keep panels and overview usable above fullscreen windows")
            checked: Config.general.showOverFullscreen
            onToggled: GlobalConfig.general.showOverFullscreen = checked
        }
    }
}
