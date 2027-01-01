pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtQuick.Templates
import Quickshell
import Caelestia.Config
import qs.components
import qs.components.controls
import qs.services
import qs.utils

Item {
    id: root

    required property real nonAnimWidth
    required property DashboardState dashState
    required property var tabs

    readonly property alias count: bar.count
    readonly property bool tight: nonAnimWidth / Math.max(1, bar.count) < TextSize.wide(120)

    implicitHeight: bar.implicitHeight + bar.anchors.topMargin + indicator.implicitHeight + indicator.anchors.topMargin + separator.implicitHeight

    TabBar {
        id: bar

        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.topMargin: Tokens.sizes.dashboard.tabIndicatorSpacing

        currentIndex: root.dashState.currentTab
        onCurrentIndexChanged: root.dashState.currentTab = currentIndex

        implicitHeight: contentHeight
        background: null
        contentItem: RowLayout {
            spacing: 0

            Repeater {
                model: bar.contentModel
            }
        }

        Repeater {
            model: ScriptModel {
                values: root.tabs
            }

            delegate: Tab {
                required property var modelData

                iconName: modelData.iconName
                text: modelData.text
            }
        }
    }

    Item {
        id: indicator

        // Where it belongs. Nothing here may read x or implicitWidth: they are on their way there, and
        // a place that follows them starts its own way anew with every step, or never.
        // Not currentItem: the bar does not tell when the first one gets there, as on opening at another tab
        readonly property Item tab: bar.count > 0 ? bar.itemAt(bar.currentIndex) : null
        readonly property real length: tab ? Math.min(tab.implicitWidth, tab.width) : 0
        readonly property real place: tab ? tab.x + (tab.width - length) / 2 : 0
        // The tabs get their places a moment after the dashboard opens: no way to go from there
        property bool placed

        anchors.top: bar.bottom
        anchors.topMargin: Tokens.spacing.extraSmall

        implicitWidth: length
        implicitHeight: 3
        x: place

        Timer {
            interval: 100
            running: indicator.length > 0
            onTriggered: indicator.placed = true
        }

        clip: true

        StyledRect {
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            implicitHeight: parent.implicitHeight * 2

            color: Colours.palette.m3primary
            radius: Tokens.rounding.full
        }

        Behavior on x {
            enabled: indicator.placed

            Anim {}
        }

        Behavior on implicitWidth {
            enabled: indicator.placed

            Anim {}
        }
    }

    StyledRect {
        id: separator

        anchors.top: indicator.bottom
        anchors.left: parent.left
        anchors.right: parent.right

        implicitHeight: 1
        color: Colours.palette.m3outlineVariant
    }

    component Tab: TabButton {
        id: tab

        required property string iconName
        readonly property bool current: TabBar.tabBar.currentItem === this

        Layout.fillWidth: true
        // All equally wide, or where space is short as wide as their names need
        Layout.preferredWidth: root.tight ? label.implicitWidth : 1
        implicitWidth: implicitContentWidth
        implicitHeight: implicitContentHeight
        background: null

        contentItem: CustomMouseArea {
            id: mouse

            function onWheel(event: WheelEvent): void {
                if (event.angleDelta.y < 0)
                    root.dashState.currentTab = Math.min(root.dashState.currentTab + 1, bar.count - 1);
                else if (event.angleDelta.y > 0)
                    root.dashState.currentTab = Math.max(root.dashState.currentTab - 1, 0);
            }

            implicitWidth: Math.max(icon.width, label.implicitWidth)
            implicitHeight: icon.height + label.height

            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor

            onPressed: root.dashState.currentTab = tab.TabBar.index

            StateLayer {
                id: stateLayer

                anchors.fill: undefined
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                implicitHeight: parent.height + Tokens.sizes.dashboard.tabIndicatorSpacing * 2

                radius: Tokens.rounding.medium
                color: tab.current ? Colours.palette.m3primary : Colours.palette.m3onSurface
                onClicked: root.dashState.currentTab = tab.TabBar.index
            }

            MaterialIcon {
                id: icon

                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: label.top

                text: tab.iconName
                color: tab.current ? Colours.palette.m3primary : Colours.palette.m3onSurfaceVariant
                fill: tab.current ? 1 : 0
                fontStyle: Tokens.font.icon.medium

                Behavior on fill {
                    Anim {
                        type: Anim.DefaultEffects
                    }
                }
            }

            StyledText {
                id: label

                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom

                width: Math.min(implicitWidth, tab.width)
                elide: Text.ElideRight
                font: root.tight ? Tokens.font.label.medium : Tokens.font.body.small
                text: tab.text
                color: tab.current ? Colours.palette.m3primary : Colours.palette.m3onSurfaceVariant
            }
        }
    }
}
