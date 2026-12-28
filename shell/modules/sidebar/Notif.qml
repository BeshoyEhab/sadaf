pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell.Services.Notifications
import Caelestia.Config
import qs.components
import qs.components.controls
import qs.modules.notifications
import qs.services
import qs.utils

StyledRect {
    id: root

    required property NotifData modelData
    required property Props props
    required property bool expanded
    required property bool hovered
    required property DrawerVisibilities visibilities

    readonly property alias body: body
    readonly property bool critical: modelData?.urgency === NotificationUrgency.Critical
    readonly property real nonAnimHeight: content.implicitHeight + content.anchors.margins * 2

    implicitHeight: nonAnimHeight

    radius: Tokens.rounding.medium
    color: Qt.alpha(Colours.layer(Colours.palette.m3surfaceContainerHigh, 2), expanded || hovered ? 1 : 0)
    border.width: critical ? 1 : 0
    border.color: Colours.palette.m3error

    ColumnLayout {
        id: content

        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: Tokens.padding.small
        spacing: Tokens.spacing.extraSmall / 2

        RowLayout {
            Layout.fillWidth: true
            spacing: Tokens.spacing.small

            // Over a link, its real address
            StyledText {
                Layout.fillWidth: true
                text: body.hoveredLink || Strings.directionalText(root.modelData?.summary || root.modelData?.appName || "")
                color: body.hoveredLink ? Colours.palette.m3primary : root.critical ? Colours.palette.m3error : Colours.palette.m3onSurface
                font: Tokens.font.title.small
                wrapMode: root.expanded && !body.hoveredLink ? Text.WrapAtWordBoundaryOrAnywhere : Text.NoWrap
                maximumLineCount: root.expanded && !body.hoveredLink ? 4 : 1
                elide: Text.ElideRight
                horizontalAlignment: !body.hoveredLink && Strings.textDirection(root.modelData?.summary ?? "") === Qt.RightToLeft ? Text.AlignRight : Text.AlignLeft
            }

            // The time gives way to the close button, in the same place
            Item {
                Layout.alignment: Qt.AlignTop
                implicitWidth: Math.max(time.implicitWidth, close.implicitWidth)
                implicitHeight: Math.max(time.implicitHeight, close.implicitHeight)

                StyledText {
                    id: time

                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    opacity: root.hovered ? 0 : 1
                    text: root.modelData?.timeStr ?? ""
                    color: Colours.palette.m3outline
                    font: Tokens.font.body.small
                }

                IconButton {
                    id: close

                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    opacity: root.hovered ? 1 : 0
                    type: IconButton.Text
                    isRound: true
                    padding: 0
                    font: Tokens.font.icon.small
                    icon: "close"
                    tooltip: qsTr("Dismiss")
                    onClicked: root.modelData?.close()
                }
            }
        }

        NotifBody {
            id: body

            Layout.fillWidth: true
            notif: root.modelData
            maximumLineCount: root.expanded ? 40 : 2
            onLinkOpened: root.visibilities.sidebar = false
        }

        NotifButtons {
            Layout.fillWidth: true
            Layout.topMargin: Tokens.spacing.extraSmall
            notif: root.modelData
            showCopy: root.expanded
            onFinished: root.visibilities.sidebar = false
        }
    }

    Behavior on implicitHeight {
        Anim {}
    }
}
