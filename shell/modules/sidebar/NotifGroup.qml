pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Services.Notifications
import Caelestia.Config
import qs.components
import qs.components.controls
import qs.modules.notifications
import qs.services

StyledRect {
    id: root

    required property string modelData
    required property Props props
    required property Flickable container
    required property DrawerVisibilities visibilities
    property string clearPhase: "idle"
    property bool hovered
    property int olderCount // Saved ones that are not loaded yet
    readonly property int total: notifCount + olderCount
    readonly property bool compact: !expanded && total > 1 // One line per notification

    signal clearRequested

    readonly property list<var> notifs: Notifs.list.filter(n => n.appName === modelData)
    readonly property list<var> activeNotifs: notifs.filter(n => !n.closed)
    readonly property int notifCount: activeNotifs.length
    readonly property string image: activeNotifs.find(n => n.image.length > 0)?.image ?? ""
    readonly property string appIcon: activeNotifs.find(n => n.appIcon.length > 0)?.appIcon ?? ""
    readonly property int urgency: {
        if (activeNotifs.find(n => n.urgency === NotificationUrgency.Critical))
            return NotificationUrgency.Critical;
        if (activeNotifs.find(n => n.urgency === NotificationUrgency.Normal))
            return NotificationUrgency.Normal;
        return NotificationUrgency.Low;
    }

    readonly property int nonAnimHeight: {
        const headerHeight = header.implicitHeight + (root.expanded ? Math.round(Tokens.spacing.extraSmall) : 0);
        const columnHeight = headerHeight + notifList.layoutHeight + (more.visible ? more.implicitHeight + column.spacing : 0);
        return Math.round(Math.max(TokenConfig.sizes.notifs.image, columnHeight) + Tokens.padding.medium * 2);
    }
    readonly property bool expanded: props.expandedNotifs.includes(modelData)

    // Always enough for the collapsed group, also after closing one of them
    function fill(): void {
        const missing = (expanded ? Math.max(20, Config.notifs.groupPreviewNum) : Config.notifs.groupPreviewNum) - notifCount;
        if (missing > 0 && olderCount > 0)
            Notifs.load(missing, modelData);
    }

    // Later: this changes the list that the bindings here are made from
    Component.onCompleted: Qt.callLater(fill)
    onNotifCountChanged: Qt.callLater(fill)
    onOlderCountChanged: Qt.callLater(fill)
    onExpandedChanged: Qt.callLater(fill)

    function toggleExpand(expand: bool): void {
        if (expand) {
            if (!expanded)
                props.expandedNotifs.push(modelData);
        } else if (expanded) {
            props.expandedNotifs.splice(props.expandedNotifs.indexOf(modelData), 1);
        }
    }

    Component.onDestruction: {
        if (total === 0 && expanded)
            props.expandedNotifs.splice(props.expandedNotifs.indexOf(modelData), 1);
    }

    anchors.left: parent?.left
    anchors.right: parent?.right
    implicitHeight: root.clearPhase === "instant" ? Tokens.sizes.notifs.image + Tokens.padding.medium * 2 : nonAnimHeight

    clip: true
    radius: Tokens.rounding.large
    color: Colours.layer(Colours.palette.m3surfaceContainer, 2)

    opacity: root.clearPhase === "instant" ? 0.3 : 1

    Behavior on implicitHeight {
        Anim {}
    }

    Behavior on opacity {
        Anim {
            type: root.clearPhase === "instant" ? Anim.DefaultEffects : Anim.Standard
        }
    }

    RowLayout {
        id: content

        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: Tokens.padding.medium

        spacing: Tokens.spacing.medium

        NotifIcon {
            Layout.alignment: Qt.AlignLeft | Qt.AlignTop
            image: root.image
            appIcon: root.appIcon
            fallback: root.activeNotifs[0]?.icon ?? "chat"
            urgency: root.urgency
        }

        Column {
            id: column

            Layout.fillWidth: true
            visible: root.clearPhase !== "instant"
            spacing: root.expanded ? Math.round(Tokens.spacing.extraSmall) : 0

            Behavior on spacing {
                Anim {}
            }

            RowLayout {
                id: header

                anchors.left: parent.left
                anchors.right: parent.right
                spacing: Tokens.spacing.small

                StyledText {
                    Layout.fillWidth: true
                    text: root.modelData
                    Layout.leftMargin: Tokens.padding.small
                    color: Colours.palette.m3onSurfaceVariant
                    font: Tokens.font.label.medium
                    elide: Text.ElideRight
                }

                StyledText {
                    visible: root.compact && !root.hovered
                    text: root.activeNotifs[0]?.timeStr ?? ""
                    color: Colours.palette.m3onSurfaceVariant
                    font: Tokens.font.body.small
                }

                IconButton {
                    visible: root.hovered || !root.compact
                    opacity: root.hovered ? 1 : 0
                    type: IconButton.Text
                    isRound: true
                    padding: 0
                    font: Tokens.font.icon.small
                    icon: "clear_all"
                    tooltip: qsTr("Clear %1").arg(root.modelData)
                    onClicked: root.clearRequested()
                }

                StyledRect {
                    implicitWidth: expandBtn.implicitWidth + Tokens.padding.large
                    implicitHeight: groupCount.implicitHeight + Tokens.padding.extraSmall

                    color: root.urgency === NotificationUrgency.Critical ? Colours.palette.m3error : Colours.layer(Colours.palette.m3surfaceContainerHigh, 3)
                    radius: Tokens.rounding.full

                    StateLayer {
                        accessibleName: root.expanded ? qsTr("Show less") : qsTr("Show more")
                        color: root.urgency === NotificationUrgency.Critical ? Colours.palette.m3onError : Colours.palette.m3onSurface
                        onClicked: root.toggleExpand(!root.expanded)
                    }

                    RowLayout {
                        id: expandBtn

                        anchors.centerIn: parent
                        spacing: Tokens.spacing.extraSmall

                        StyledText {
                            id: groupCount

                            Layout.leftMargin: Tokens.padding.extraSmall / 2
                            animate: true
                            visible: root.total > 1
                            text: root.total
                            color: root.urgency === NotificationUrgency.Critical ? Colours.palette.m3onError : Colours.palette.m3onSurfaceVariant
                            font: Tokens.font.body.small
                        }

                        MaterialIcon {
                            Layout.rightMargin: -Tokens.padding.extraSmall / 2
                            text: "expand_more"
                            color: root.urgency === NotificationUrgency.Critical ? Colours.palette.m3onError : Colours.palette.m3onSurfaceVariant
                            rotation: root.expanded ? 180 : 0
                            Layout.topMargin: root.expanded ? -Math.floor(Tokens.padding.extraSmall) : 0

                            Behavior on rotation {
                                Anim {}
                            }

                            Behavior on Layout.topMargin {
                                Anim {}
                            }
                        }
                    }
                }
            }

            NotifGroupList {
                id: notifList

                props: root.props
                notifs: root.notifs
                expanded: root.expanded
                compact: root.compact
                container: root.container
                visibilities: root.visibilities
                onRequestToggleExpand: expand => root.toggleExpand(expand)
            }

            TextButton {
                id: more

                visible: root.expanded && root.olderCount > 0
                type: TextButton.Text
                text: qsTr("Show older (%1)").arg(root.olderCount)
                onClicked: Notifs.load(20, root.modelData)
            }
        }
    }
}
