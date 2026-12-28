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
    property bool compact // One line: title and message side by side
    required property DrawerVisibilities visibilities

    readonly property NotifBody body: compact ? line : text
    readonly property bool critical: modelData?.urgency === NotificationUrgency.Critical
    readonly property real nonAnimHeight: content.implicitHeight + content.anchors.topMargin * 2

    implicitHeight: nonAnimHeight

    radius: Tokens.rounding.medium
    color: Qt.alpha(Colours.layer(Colours.palette.m3surfaceContainerHighest, 2), !compact || hovered ? 1 : 0)
    border.width: critical && !compact ? 1 : 0
    border.color: Colours.palette.m3error

    ColumnLayout {
        id: content

        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: Tokens.padding.small
        anchors.topMargin: root.compact ? Tokens.padding.extraSmall / 2 : Tokens.padding.small
        spacing: Tokens.spacing.extraSmall / 2

        RowLayout {
            Layout.fillWidth: true
            spacing: Tokens.spacing.small

            // Over a link, its real address
            StyledText {
                Layout.fillWidth: !root.compact || !line.visible
                Layout.maximumWidth: root.compact && line.visible ? Math.min(Math.ceil(implicitWidth), root.width * 0.55) : Number.POSITIVE_INFINITY
                text: root.body.hoveredLink || Strings.directionalText(root.modelData?.summary || root.modelData?.appName || "")
                color: root.body.hoveredLink ? Colours.palette.m3primary : root.critical ? Colours.palette.m3error : Colours.palette.m3onSurface
                font: root.compact ? Tokens.font.label.medium : Tokens.font.title.small
                wrapMode: root.expanded && !root.body.hoveredLink ? Text.WrapAtWordBoundaryOrAnywhere : Text.NoWrap
                maximumLineCount: root.expanded && !root.body.hoveredLink ? 4 : 1
                elide: Text.ElideRight
                horizontalAlignment: !root.body.hoveredLink && Strings.textDirection(root.modelData?.summary ?? "") === Qt.RightToLeft ? Text.AlignRight : Text.AlignLeft
            }

            NotifBody {
                id: line

                Layout.fillWidth: true
                notif: root.modelData
                singleLine: true
                visible: root.compact && message !== ""
                maximumLineCount: 1
                onLinkOpened: root.visibilities.sidebar = false
            }

            // The time gives way to the close button, in the same place. One line shows no
            // time but keeps the place free, so that hovering does not move the text
            Item {
                Layout.alignment: Qt.AlignTop
                implicitWidth: root.compact ? close.implicitWidth : Math.max(time.implicitWidth, close.implicitWidth)
                implicitHeight: root.compact ? time.implicitHeight : Math.max(time.implicitHeight, close.implicitHeight)

                StyledText {
                    id: time

                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    opacity: root.hovered || root.compact ? 0 : 1
                    text: root.modelData?.timeStr ?? ""
                    color: Colours.palette.m3onSurfaceVariant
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
            id: text

            Layout.fillWidth: true
            Layout.rightMargin: Tokens.padding.extraLarge
            visible: !root.compact && message !== ""
            notif: root.modelData
            maximumLineCount: root.expanded ? 40 : 2
            onLinkOpened: root.visibilities.sidebar = false
        }

        NotifButtons {
            Layout.fillWidth: true
            Layout.topMargin: Tokens.spacing.extraSmall
            visible: !root.compact && (entries.length > 0 || canCopy)
            notif: root.modelData
            showCopy: root.expanded
            onFinished: root.visibilities.sidebar = false
        }
    }

    Behavior on implicitHeight {
        Anim {}
    }
}
