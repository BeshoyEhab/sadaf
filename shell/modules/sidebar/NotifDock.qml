pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets
import Caelestia.Config
import qs.components
import qs.components.containers
import qs.components.controls
import qs.components.effects
import qs.services
import qs.utils

Item {
    id: root

    required property Props props
    required property DrawerVisibilities visibilities
    readonly property int notifCount: Notifs.count
    property string clearPhase: "idle"
    property int clearAnimatedRemaining: 3

    anchors.fill: parent
    anchors.margins: Tokens.padding.medium

    Component.onCompleted: {
        Notifs.viewers++;
        for (const n of Notifs.popups.slice())
            n.popup = false;
    }
    Component.onDestruction: Notifs.viewers--

    RowLayout {
        id: title

        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.margins: Tokens.padding.extraSmall
        spacing: Tokens.spacing.small

        StyledText {
            text: qsTr("Notifications")
            font: Tokens.font.title.medium
        }

        StyledText {
            Layout.fillWidth: true
            text: root.notifCount > 0 ? root.notifCount : ""
            color: Colours.palette.m3onSurfaceVariant
            font: Tokens.font.label.large
        }

        IconButton {
            isToggle: true
            isRound: true
            checked: Notifs.dnd
            icon: Notifs.dnd ? "notifications_off" : "notifications"
            tooltip: Notifs.dnd ? qsTr("Do not disturb is on") : qsTr("Turn on do not disturb")
            font: Tokens.font.icon.small
            onClicked: Notifs.dnd = !Notifs.dnd
        }

        IconButton {
            isRound: true
            type: IconButton.Tonal
            disabled: root.notifCount === 0
            icon: "clear_all"
            tooltip: qsTr("Clear all notifications")
            font: Tokens.font.icon.small
            onClicked: clearTimer.start()
        }
    }

    ClipRect {
        id: clipRect

        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: title.bottom
        anchors.bottom: parent.bottom
        anchors.topMargin: Tokens.spacing.medium

        radius: Tokens.rounding.medium
        color: "transparent"

        Loader {
            asynchronous: true
            anchors.centerIn: parent
            active: opacity > 0
            opacity: root.notifCount > 0 ? 0 : 1

            sourceComponent: ColumnLayout {
                spacing: Tokens.spacing.extraLarge

                Image {
                    Layout.preferredWidth: clipRect.width * 0.8
                    Layout.preferredHeight: Layout.preferredWidth * implicitHeight / Math.max(1, implicitWidth)

                    asynchronous: true
                    source: Paths.absolutePath(Config.paths.noNotifsPic)
                    fillMode: Image.PreserveAspectFit
                    sourceSize.width: clipRect.width * 0.8 * ((QsWindow.window as QsWindow)?.devicePixelRatio ?? 1)

                    layer.enabled: true
                    layer.effect: Colouriser {
                        colorizationColor: Colours.palette.m3outlineVariant
                        brightness: 1
                    }
                }

                StyledText {
                    Layout.alignment: Qt.AlignHCenter
                    text: qsTr("No notifications")
                    color: Colours.palette.m3outlineVariant
                    font: Tokens.font.headline.builders.small.width(90).build()
                }
            }

            Behavior on opacity {
                Anim {
                    type: Anim.StandardExtraLarge
                }
            }
        }

        StyledFlickable {
            id: view

            anchors.fill: parent

            // ClipRect only hides what is outside; this also keeps groups that are
            // scrolled away from taking the clicks meant for the buttons above
            clip: true
            flickableDirection: Flickable.VerticalFlick
            contentWidth: width
            contentHeight: notifList.implicitHeight

            StyledScrollBar.vertical: StyledScrollBar {
                flickable: view
            }

            NotifDockList {
                id: notifList

                props: root.props
                visibilities: root.visibilities
                container: view
                clearPhase: root.clearPhase
            }
        }
    }

    Timer {
        id: clearTimer

        repeat: true
        triggeredOnStart: true
        interval: root.clearPhase === "instant" ? 5 : Math.max(15, Math.min(80, 69.8 - 12.3 * Math.log(Notifs.notClosed.length)))
        onTriggered: {
            if (Notifs.notClosed.length === 0) {
                Notifs.clearAll();
                root.clearPhase = "idle";
                stop();
                return;
            }

            if (root.clearPhase === "idle") {
                root.clearAnimatedRemaining = 3;
                root.clearPhase = "animated";
            }

            // After animated batch, close ALL remaining instantly
            if (root.clearPhase === "animated" && root.clearAnimatedRemaining <= 0) {
                root.clearPhase = "instant";
                Notifs.clearAll();
                root.clearPhase = "idle";
                stop();
                return;
            }

            root.clearAnimatedRemaining--;

            // Close one app group with normal timing
            const first = Notifs.notClosed[0];
            if (!first) {
                root.clearPhase = "idle";
                stop();
                return;
            }
            Notifs.clearApp(first.appName);
        }
    }
}
