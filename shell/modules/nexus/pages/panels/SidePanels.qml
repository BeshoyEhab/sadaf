pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Caelestia.Config
import qs.components
import qs.services
import qs.modules.nexus.common

PageBase {
    id: root

    title: qsTr("Side panels")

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
            text: qsTr("Use the sidebar")
            subtext: qsTr("Your notifications, at the side of the screen")
            checked: Config.sidebar.enabled
            onToggled: GlobalConfig.sidebar.enabled = checked
        }

        ToggleRow {
            last: true
            text: qsTr("Use the utilities panel")
            subtext: qsTr("Quick toggles, focus timer and screen recorder")
            checked: Config.utilities.enabled
            onToggled: GlobalConfig.utilities.enabled = checked
        }

        SectionHeader {
            text: qsTr("Cards in the utilities panel")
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
            source: UtilityCards
        }

        SectionHeader {
            text: qsTr("Quick toggles")
        }

        OrderEditor {
            Layout.fillWidth: true
            source: QuickToggles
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

        MoreOptions {
            HoverArea {
                title: qsTr("Sidebar")
                nState: root.nState
                panel: "sidebar"
                maxHeight: 500
            }

            HoverArea {
                title: qsTr("Utilities panel")
                nState: root.nState
                panel: "utilities"
            }

            HoverArea {
                title: qsTr("Volume and brightness popup")
                nState: root.nState
                panel: "osd"
                maxHeight: 500
            }

            HoverArea {
                title: qsTr("Session menu")
                nState: root.nState
                panel: "session"
                maxHeight: 500
            }
        }
    }
}
