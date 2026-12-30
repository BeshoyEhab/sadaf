pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Caelestia.Config
import qs.components
import qs.components.controls
import qs.services
import qs.modules.nexus.common

PageBase {
    id: root

    title: qsTr("Dashboard")

    ColumnLayout {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        width: root.cappedWidth
        spacing: Tokens.spacing.extraSmall / 2

        SectionHeader {
            first: true
            text: qsTr("General")
        }

        ToggleRow {
            first: true
            text: qsTr("Use the dashboard")
            checked: Config.dashboard.enabled
            onToggled: GlobalConfig.dashboard.enabled = checked
        }

        ToggleRow {
            last: true
            text: qsTr("Open on hover")
            subtext: qsTr("Open when the mouse reaches the screen edge")
            checked: Config.dashboard.showOnHover
            onToggled: GlobalConfig.dashboard.showOnHover = checked
        }

        SectionHeader {
            text: qsTr("Tabs")
        }

        ToggleRow {
            first: true
            text: qsTr("Dashboard")
            checked: Config.dashboard.showDashboard
            onToggled: GlobalConfig.dashboard.showDashboard = checked
        }

        ToggleRow {
            text: qsTr("Media")
            checked: Config.dashboard.showMedia
            onToggled: GlobalConfig.dashboard.showMedia = checked
        }

        ToggleRow {
            text: qsTr("Performance")
            checked: Config.dashboard.showPerformance
            onToggled: GlobalConfig.dashboard.showPerformance = checked
        }

        ToggleRow {
            last: true
            text: qsTr("Weather")
            checked: Config.dashboard.showWeather
            onToggled: GlobalConfig.dashboard.showWeather = checked
        }

        SectionHeader {
            text: qsTr("Cards in the wide row")
        }

        StyledText {
            Layout.fillWidth: true
            Layout.leftMargin: Tokens.padding.small
            Layout.bottomMargin: Tokens.spacing.small
            text: qsTr("Drag to change the order, or press Alt with the up or down arrow.")
            color: Colours.palette.m3onSurfaceVariant
            font: Tokens.font.label.small
            wrapMode: Text.WordWrap
        }

        OrderEditor {
            Layout.fillWidth: true
            source: DashboardCards.wide
        }

        SectionHeader {
            text: qsTr("Cards in the other row")
        }

        OrderEditor {
            Layout.fillWidth: true
            source: DashboardCards.tall
        }

        SectionHeader {
            text: qsTr("Places")
        }

        SelectRow {
            first: true
            label: qsTr("Music card")
            menuItems: [
                MenuItem {
                    text: qsTr("Right")
                    icon: "align_horizontal_right"
                    onClicked: GlobalConfig.dashboard.mediaSide = "right"
                },
                MenuItem {
                    text: qsTr("Left")
                    icon: "align_horizontal_left"
                    onClicked: GlobalConfig.dashboard.mediaSide = "left"
                },
                MenuItem {
                    text: qsTr("Hidden")
                    icon: "visibility_off"
                    onClicked: GlobalConfig.dashboard.mediaSide = "hidden"
                }
            ]
            active: menuItems[Math.max(0, ["right", "left", "hidden"].indexOf(GlobalConfig.dashboard.mediaSide))]
        }

        SelectRow {
            last: true
            label: qsTr("Wide row")
            menuItems: [
                MenuItem {
                    text: qsTr("Top")
                    icon: "align_vertical_top"
                    onClicked: GlobalConfig.dashboard.wideRow = "top"
                },
                MenuItem {
                    text: qsTr("Bottom")
                    icon: "align_vertical_bottom"
                    onClicked: GlobalConfig.dashboard.wideRow = "bottom"
                }
            ]
            active: menuItems[Math.max(0, ["top", "bottom"].indexOf(GlobalConfig.dashboard.wideRow))]
        }

        MoreOptions {
            SectionHeader {
                text: qsTr("Clock")
            }

            ToggleRow {
                first: true
                text: qsTr("Seconds on the clock")
                checked: Config.dashboard.showClockSeconds
                onToggled: GlobalConfig.dashboard.showClockSeconds = checked
            }

            LinkRow {
                last: true
                nState: root.nState
                icon: "schedule"
                text: qsTr("24 or 12 hours")
                subtext: qsTr("The same for every clock")
                place: "region"
            }

            SectionHeader {
                text: qsTr("On the Performance tab")
            }

            ToggleRow {
                first: true
                text: qsTr("Battery")
                checked: Config.dashboard.performance.showBattery
                onToggled: GlobalConfig.dashboard.performance.showBattery = checked
            }

            ToggleRow {
                text: qsTr("Graphics card")
                checked: Config.dashboard.performance.showGpu
                onToggled: GlobalConfig.dashboard.performance.showGpu = checked
            }

            ToggleRow {
                text: qsTr("Processor")
                checked: Config.dashboard.performance.showCpu
                onToggled: GlobalConfig.dashboard.performance.showCpu = checked
            }

            ToggleRow {
                text: qsTr("Memory")
                checked: Config.dashboard.performance.showMemory
                onToggled: GlobalConfig.dashboard.performance.showMemory = checked
            }

            ToggleRow {
                text: qsTr("Storage")
                checked: Config.dashboard.performance.showStorage
                onToggled: GlobalConfig.dashboard.performance.showStorage = checked
            }

            ToggleRow {
                last: true
                text: qsTr("Network")
                checked: Config.dashboard.performance.showNetwork
                onToggled: GlobalConfig.dashboard.performance.showNetwork = checked
            }

            HoverArea {
                nState: root.nState
                panel: "dashboard"
                defaultEdge: "top"
                defaultWidth: 850
                defaultHeight: 20
            }
        }
    }
}
