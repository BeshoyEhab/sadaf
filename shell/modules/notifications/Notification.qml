pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell.Services.Notifications
import Caelestia.Config
import qs.components
import qs.components.controls
import qs.services
import qs.utils

StyledRect {
    id: root

    required property NotifData modelData
    readonly property bool critical: modelData.urgency === NotificationUrgency.Critical
    readonly property bool hasProgress: (root.modelData.hints?.value ?? -1) >= 0 && modelData.rule.progress >= 0
    readonly property int nonAnimHeight: Math.max(icon.implicitHeight, content.implicitHeight) + Tokens.padding.medium * 2
    property bool expanded: Config.notifs.openExpanded

    color: Colours.tPalette.m3surfaceContainer
    radius: Tokens.rounding.large
    border.width: critical ? 2 : 0
    border.color: Colours.palette.m3error
    clip: true

    implicitHeight: nonAnimHeight

    x: implicitWidth
    Component.onCompleted: {
        x = 0;
        modelData.lock(this);
    }
    Component.onDestruction: modelData.unlock(this)

    Behavior on x {
        Anim {
            easing: Tokens.anim.emphasizedDecel
        }
    }

    Behavior on implicitHeight {
        Anim {}
    }

    MouseArea {
        id: mouse

        property real startX
        property real startY
        property bool dragged

        anchors.fill: parent
        hoverEnabled: true
        cursorShape: body.hoveredLink ? Qt.PointingHandCursor : pressed && dragged ? Qt.ClosedHandCursor : undefined
        acceptedButtons: Qt.LeftButton | Qt.MiddleButton
        preventStealing: true

        onEntered: root.modelData.pause()
        onExited: {
            if (!pressed)
                root.modelData.resume();
        }

        drag.target: parent
        drag.axis: Drag.XAxis

        onPressed: event => {
            root.modelData.pause();
            startX = root.x + event.x;
            startY = event.y;
            dragged = false;
            if (event.button === Qt.MiddleButton)
                root.modelData.close();
        }
        onReleased: {
            if (!containsMouse)
                root.modelData.resume();

            if (Math.abs(root.x) < root.implicitWidth * Config.notifs.clearThreshold)
                root.x = 0;
            else
                root.modelData.popup = false;
        }
        onPositionChanged: event => {
            if (!pressed)
                return;
            const diffY = event.y - startY;
            if (Math.abs(diffY) > 6 || Math.abs(root.x + event.x - startX) > 6)
                dragged = true;
            if (Math.abs(diffY) > Config.notifs.expandThreshold)
                root.expanded = diffY > 0;
        }
        onClicked: event => {
            if (event.button === Qt.LeftButton && !dragged && Notifs.activate(root.modelData))
                root.modelData.popup = false;
        }

        // Under the content, so that it does not tint the buttons
        Rectangle {
            anchors.fill: parent
            radius: root.radius
            color: Colours.palette.m3onSurface
            opacity: mouse.containsMouse ? 0.05 : 0

            Behavior on opacity {
                Anim {
                    type: Anim.DefaultEffects
                }
            }
        }

        NotifIcon {
            id: icon

            anchors.left: parent.left
            anchors.top: parent.top
            anchors.margins: Tokens.padding.medium

            image: root.modelData.image
            appIcon: root.modelData.appIcon
            fallback: root.modelData.icon
            urgency: root.modelData.urgency
        }

        ColumnLayout {
            id: content

            anchors.left: icon.right
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: Tokens.padding.medium
            opacity: 1 - Math.abs(root.x) / Math.max(1, root.implicitWidth) * 0.5
            spacing: Tokens.spacing.extraSmall / 2

            RowLayout {
                Layout.fillWidth: true
                spacing: Tokens.spacing.small

                // Over a link, its real address
                StyledText {
                    Layout.fillWidth: true
                    Layout.maximumWidth: Math.ceil(implicitWidth)
                    text: body.hoveredLink || root.modelData.appName
                    color: body.hoveredLink ? Colours.palette.m3primary : Colours.palette.m3onSurfaceVariant
                    font: Tokens.font.label.medium
                    elide: Text.ElideRight
                }

                StyledText {
                    visible: !body.hoveredLink
                    text: root.modelData.timeStr
                    color: Colours.palette.m3onSurfaceVariant
                    font: Tokens.font.body.small
                }

                Item {
                    Layout.fillWidth: true
                }

                IconButton {
                    type: IconButton.Text
                    isRound: true
                    padding: 0
                    font: Tokens.font.icon.small
                    inactiveOnColour: Colours.palette.m3onSurfaceVariant
                    visible: root.expanded || summary.truncated || body.truncated
                    icon: "expand_more"
                    tooltip: root.expanded ? qsTr("Show less") : qsTr("Show more")
                    label.rotation: root.expanded ? 180 : 0
                    onClicked: root.expanded = !root.expanded
                }

                IconButton {
                    type: IconButton.Text
                    isRound: true
                    padding: 0
                    font: Tokens.font.icon.small
                    inactiveOnColour: Colours.palette.m3onSurfaceVariant
                    opacity: mouse.containsMouse || root.expanded || root.critical ? 1 : 0
                    icon: "close"
                    tooltip: qsTr("Dismiss")
                    onClicked: root.modelData.close()

                    Behavior on opacity {
                        Anim {
                            type: Anim.DefaultEffects
                        }
                    }
                }
            }

            StyledText {
                id: summary

                Layout.fillWidth: true
                Layout.rightMargin: Tokens.padding.extraLarge
                visible: text !== ""
                text: Strings.directionalText(root.modelData.summary)
                color: root.critical ? Colours.palette.m3error : Colours.palette.m3onSurface
                font: Tokens.font.title.small
                wrapMode: Text.WrapAtWordBoundaryOrAnywhere
                elide: Text.ElideRight
                maximumLineCount: root.expanded ? 4 : 1
                horizontalAlignment: Strings.textDirection(root.modelData.summary) === Qt.RightToLeft ? Text.AlignRight : Text.AlignLeft
            }

            NotifBody {
                id: body

                Layout.fillWidth: true
                Layout.rightMargin: Tokens.padding.extraLarge
                notif: root.modelData
                maximumLineCount: root.expanded ? 20 : 2
                onLinkOpened: root.modelData.popup = false
            }

            RowLayout {
                Layout.fillWidth: true
                Layout.topMargin: Tokens.spacing.extraSmall
                visible: root.hasProgress
                spacing: Tokens.spacing.small

                StyledRect {
                    Layout.fillWidth: true
                    implicitHeight: 6
                    radius: Tokens.rounding.full
                    color: Colours.palette.m3secondaryContainer

                    StyledRect {
                        anchors.left: parent.left
                        anchors.top: parent.top
                        anchors.bottom: parent.bottom
                        width: parent.width * Math.max(0, root.modelData.rule.progress) / 100
                        radius: Tokens.rounding.full
                        color: Colours.palette.m3primary

                        Behavior on width {
                            Anim {
                                type: Anim.DefaultEffects
                            }
                        }
                    }
                }

                StyledText {
                    text: Strings.percent(Math.max(0, root.modelData.rule.progress) / 100)
                    color: Colours.palette.m3onSurfaceVariant
                    font: Tokens.font.label.medium
                }
            }

            NotifButtons {
                Layout.fillWidth: true
                Layout.topMargin: Tokens.spacing.extraSmall
                notif: root.modelData
                showCopy: root.expanded
                onFinished: root.modelData.popup = false
            }
        }

        // The time left; stands still while the pointer is on the card
        Rectangle {
            id: timeLine

            property real part: 1

            function sync(): void {
                timeAnim.stop();
                part = root.modelData.timeLeft / Math.max(1, root.modelData.showTime);
                if (root.modelData.counting)
                    timeAnim.start();
            }

            anchors.left: parent.left
            anchors.bottom: parent.bottom
            anchors.leftMargin: root.radius
            width: (parent.width - root.radius * 2) * part
            height: 2
            radius: 1
            visible: root.modelData.expires && !root.hasProgress
            color: Colours.palette.m3primary
            opacity: root.modelData.counting ? 0.8 : 0.4

            Component.onCompleted: sync()

            Connections {
                function onCountingChanged(): void {
                    timeLine.sync();
                }

                function onTimeLeftChanged(): void {
                    timeLine.sync();
                }

                target: root.modelData
            }

            NumberAnimation {
                id: timeAnim

                target: timeLine
                property: "part"
                to: 0
                duration: root.modelData.timeLeft
            }
        }
    }
}
