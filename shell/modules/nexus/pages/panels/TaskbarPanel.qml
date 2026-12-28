pragma ComponentBehavior: Bound

import QtQuick.Layouts
import Caelestia.Config
import qs.components
import qs.components.controls
import qs.services
import qs.modules.nexus.common

PageBase {
    id: root

    title: qsTr("Taskbar")
    isSubPage: true

    readonly property list<MenuItem> edgeItems: [
        MenuItem { text: qsTr("Left") },
        MenuItem { text: qsTr("Right") },
        MenuItem { text: qsTr("Top") },
        MenuItem { text: qsTr("Bottom") }
    ]

    readonly property list<MenuItem> showItems: [
        MenuItem { text: qsTr("Always") },
        MenuItem { text: qsTr("On hover") },
        MenuItem { text: qsTr("On drag") }
    ]

    ColumnLayout {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        width: root.cappedWidth
        spacing: Tokens.spacing.extraSmall / 2

        // Behaviour
        SectionHeader {
            first: true
            text: qsTr("Behaviour")
        }

        SelectRow {
            first: true
            last: Config.bar.persistent
            label: qsTr("Show the taskbar")
            subtext: Config.bar.persistent ? qsTr("Always visible") : Config.bar.showOnHover ? qsTr("When the mouse reaches the screen edge") : qsTr("When dragged from the screen edge")
            menuItems: root.showItems
            active: root.showItems[Config.bar.persistent ? 0 : Config.bar.showOnHover ? 1 : 2]
            onSelected: item => {
                const choice = root.showItems.indexOf(item);
                GlobalConfig.bar.persistent = choice === 0;
                if (choice > 0)
                    GlobalConfig.bar.showOnHover = choice === 1;
            }
        }

        StepperRow {
            visible: !Config.bar.persistent
            last: true
            label: qsTr("Drag distance")
            subtext: qsTr("Pixels to drag from the edge before it shows")
            value: Config.bar.dragThreshold
            from: 0
            to: 200
            stepSize: 5
            onMoved: v => GlobalConfig.bar.dragThreshold = v
        }

        // Position
        SectionHeader {
            text: qsTr("Position")
        }

        SelectRow {
            first: true
            last: true
            label: qsTr("Screen edge")
            subtext: qsTr("Takes effect after restarting the shell")
            menuItems: root.edgeItems
            active: root.edgeItems[GlobalConfig.bar.positioningEdge] ?? root.edgeItems[0]
            onSelected: item => GlobalConfig.bar.positioningEdge = root.edgeItems.indexOf(item)
        }

        // Components
        SectionHeader {
            text: qsTr("Parts")
        }

        NavRow {
            first: true
            icon: "workspaces"
            label: qsTr("Workspaces")
            status: qsTr("Indicators, window icons")
            onClicked: root.nState.openSubPage(6)
        }

        NavRow {
            icon: "web_asset"
            label: qsTr("Active window")
            status: qsTr("Title and preview")
            onClicked: root.nState.openSubPage(7)
        }

        NavRow {
            icon: "widgets"
            label: qsTr("Tray")
            status: qsTr("System tray icons")
            onClicked: root.nState.openSubPage(8)
        }

        NavRow {
            icon: "signal_cellular_alt"
            label: qsTr("Status icons")
            status: qsTr("Which icons to show")
            onClicked: root.nState.openSubPage(9)
        }

        NavRow {
            last: true
            icon: "schedule"
            label: qsTr("Clock")
            status: qsTr("Date, icon, background")
            onClicked: root.nState.openSubPage(10)
        }

        // Scroll actions
        SectionHeader {
            text: qsTr("Scrolling on the taskbar")
        }

        ToggleRow {
            first: true
            text: qsTr("Workspaces")
            subtext: qsTr("Scroll over the workspace indicator to switch workspaces")
            checked: Config.bar.scrollActions.workspaces
            onToggled: GlobalConfig.bar.scrollActions.workspaces = checked
        }

        ToggleRow {
            text: qsTr("Volume")
            subtext: qsTr("Scroll on the top half of the bar to adjust volume")
            checked: Config.bar.scrollActions.volume
            onToggled: GlobalConfig.bar.scrollActions.volume = checked
        }

        ToggleRow {
            last: true
            text: qsTr("Brightness")
            subtext: qsTr("Scroll on the bottom half of the bar to adjust brightness")
            checked: Config.bar.scrollActions.brightness
            onToggled: GlobalConfig.bar.scrollActions.brightness = checked
        }
    }
}
