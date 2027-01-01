pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Caelestia
import Caelestia.Config
import qs.components
import qs.components.filedialog
import qs.services
import qs.utils

Item {
    id: root

    required property DrawerVisibilities visibilities
    required property DashboardState dashState
    required property FileDialog facePicker
    required property real maxHeight
    required property real widthFactor
    required property real heightFactor

    // At a side of the screen it is a column, where there is room for one
    readonly property bool narrow: PanelPlaces.isSide("dashboard") && maxHeight >= TextSize.tall(850)
    readonly property real columnWidth: Math.round(TextSize.wide(Tokens.sizes.dashboard.perfHeroCardWidth) * widthFactor)

    readonly property var dashboardTabs: {
        const allTabs = [
            {
                component: dashComponent,
                name: "dashboard",
                iconName: "dashboard",
                text: qsTr("Dashboard"),
                enabled: Config.dashboard.showDashboard
            },
            {
                component: mediaComponent,
                name: "media",
                iconName: "queue_music",
                text: qsTr("Media"),
                enabled: Config.dashboard.showMedia
            },
            {
                component: performanceComponent,
                name: "performance",
                iconName: "speed",
                text: qsTr("Performance"),
                enabled: Config.dashboard.showPerformance
            },
            {
                component: weatherComponent,
                name: "weather",
                iconName: "cloud",
                text: qsTr("Weather"),
                enabled: Config.dashboard.showWeather
            }
        ];
        return allTabs.filter(tab => tab.enabled);
    }

    readonly property real nonAnimWidth: dashboardTabs.length > 0 ? view.implicitWidth + padFor("left") + padFor("right") : 0
    readonly property real nonAnimHeight: dashboardTabs.length > 0 ? around + Math.min(view.implicitHeight, Math.max(0, maxHeight - around)) : 0
    readonly property real around: tabs.implicitHeight + tabs.anchors.topMargin + viewWrapper.anchors.topMargin + viewWrapper.anchors.bottomMargin

    function goToTab(): void {
        const i = dashboardTabs.findIndex(t => t.name === visibilities.dashboardTab);
        if (i >= 0)
            dashState.currentTab = i;
        visibilities.dashboardTab = "";
    }

    Component.onCompleted: if (visibilities.dashboardTab) goToTab()

    Connections {
        function onDashboardTabChanged(): void {
            if (root.visibilities.dashboardTab)
                root.goToTab();
        }

        target: root.visibilities
    }

    // The border is there already
    function padFor(side: string): real {
        const pad = Tokens.padding.large;
        return PanelPlaces.touches("dashboard", side) ? CUtils.clamp(pad - Config.border.thickness, 0, pad) : pad;
    }

    implicitWidth: nonAnimWidth
    implicitHeight: nonAnimHeight

    Tabs {
        id: tabs

        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.topMargin: root.padFor("top")
        anchors.leftMargin: root.padFor("left")
        anchors.rightMargin: root.padFor("right")

        nonAnimWidth: root.nonAnimWidth - anchors.leftMargin - anchors.rightMargin
        dashState: root.dashState
        tabs: root.dashboardTabs
    }

    ClipRect {
        id: viewWrapper

        anchors.top: tabs.bottom
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.topMargin: Tokens.padding.large
        anchors.leftMargin: root.padFor("left")
        anchors.rightMargin: root.padFor("right")
        anchors.bottomMargin: root.padFor("bottom")

        radius: Tokens.rounding.large
        color: "transparent"

        Flickable {
            id: view

            readonly property int currentIndex: Math.min(root.dashState.currentTab, repeater.count - 1)
            readonly property Item currentItem: {
                repeater.count; // Trigger update on count change
                return repeater.itemAt(currentIndex);
            }

            anchors.fill: parent

            // What is higher than the screen can be scrolled
            readonly property bool scrolls: implicitHeight > height + 1 && implicitHeight + root.around > root.maxHeight

            flickableDirection: scrolls ? Flickable.HorizontalAndVerticalFlick : Flickable.HorizontalFlick
            onCurrentItemChanged: contentY = 0

            implicitWidth: currentItem?.implicitWidth ?? 0
            implicitHeight: currentItem?.implicitHeight ?? 0

            contentX: currentItem?.x ?? 0
            contentWidth: row.implicitWidth
            contentHeight: scrolls ? implicitHeight : height

            onContentXChanged: {
                if (!moving || !currentItem)
                    return;

                const x = contentX - currentItem.x;
                if (x > currentItem.implicitWidth / 2)
                    root.dashState.currentTab = Math.min(root.dashState.currentTab + 1, tabs.count - 1);
                else if (x < -currentItem.implicitWidth / 2)
                    root.dashState.currentTab = Math.max(root.dashState.currentTab - 1, 0);
            }

            onDragEnded: {
                if (!currentItem)
                    return;

                const x = contentX - currentItem.x;
                if (x > currentItem.implicitWidth / 10)
                    root.dashState.currentTab = Math.min(root.dashState.currentTab + 1, tabs.count - 1);
                else if (x < -currentItem.implicitWidth / 10)
                    root.dashState.currentTab = Math.max(root.dashState.currentTab - 1, 0);
                else
                    contentX = Qt.binding(() => currentItem?.x ?? 0);
            }

            RowLayout {
                id: row

                Repeater {
                    id: repeater

                    model: ScriptModel {
                        values: root.dashboardTabs
                    }

                    onCountChanged: {
                        if (root.dashState.currentTab >= count)
                            root.dashState.currentTab = Math.max(0, count - 1);
                    }

                    delegate: Loader {
                        id: paneLoader

                        required property int index
                        required property var modelData

                        Layout.alignment: Qt.AlignTop

                        sourceComponent: modelData.component

                        Component.onCompleted: active = Qt.binding(() => Math.abs(index - view.currentIndex) <= 1)
                    }
                }
            }

            Component {
                id: dashComponent

                Dash {
                    visibilities: root.visibilities
                    dashState: root.dashState
                    facePicker: root.facePicker
                    narrow: root.narrow
                    columnWidth: root.columnWidth
                    widthFactor: root.widthFactor
                    heightFactor: root.heightFactor
                }
            }

            Component {
                id: mediaComponent

                Media {
                    visibilities: root.visibilities
                    narrow: root.narrow
                    columnWidth: root.columnWidth
                    widthFactor: root.widthFactor
                    heightFactor: root.heightFactor
                }
            }

            Component {
                id: performanceComponent

                Performance {
                    narrow: root.narrow
                    columnWidth: root.columnWidth
                    widthFactor: root.widthFactor
                    heightFactor: root.heightFactor
                }
            }

            Component {
                id: weatherComponent

                WeatherTab {
                    narrow: root.narrow
                    columnWidth: root.columnWidth
                    widthFactor: root.widthFactor
                    heightFactor: root.heightFactor
                }
            }

            Behavior on contentX {
                Anim {}
            }
        }
    }

    Behavior on implicitWidth {
        Anim {}
    }

    Behavior on implicitHeight {
        Anim {}
    }
}
