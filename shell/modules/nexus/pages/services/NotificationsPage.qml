import QtQuick
import QtQuick.Layouts
import Caelestia.Config
import qs.components
import qs.components.controls
import qs.services
import qs.modules.nexus.common

PageBase {
    id: root

    // Notification fullscreen visibility, mapped to GlobalConfig.notifs.fullscreen
    readonly property list<MenuItem> notifFullscreenItems: [
        MenuItem {
            text: qsTr("Off")
            icon: "notifications_off"
        },
        MenuItem {
            text: qsTr("On")
            icon: "notifications"
        }
    ]
    readonly property list<string> notifFullscreenValues: ["off", "on"]

    // Toast fullscreen visibility, mapped to GlobalConfig.utilities.toasts.fullscreen
    readonly property list<MenuItem> toastFullscreenItems: [
        MenuItem {
            text: qsTr("Off")
            icon: "notifications_off"
        },
        MenuItem {
            text: qsTr("Important")
            icon: "priority_high"
        },
        MenuItem {
            text: qsTr("On")
            icon: "notifications"
        }
    ]
    readonly property list<string> toastFullscreenValues: ["off", "important", "all"]

    title: qsTr("Notifications")

    ColumnLayout {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        width: root.cappedWidth
        spacing: Tokens.spacing.extraSmall / 2

        SectionHeader {
            first: true
            text: qsTr("Notifications")
        }

        SelectRow {
            first: true
            label: qsTr("Show over fullscreen apps")
            subtext: qsTr("For example during a video or a game")
            menuItems: root.notifFullscreenItems
            active: root.notifFullscreenItems[Math.max(0, root.notifFullscreenValues.indexOf(GlobalConfig.notifs.fullscreen))]
            onSelected: item => GlobalConfig.notifs.fullscreen = root.notifFullscreenValues[root.notifFullscreenItems.indexOf(item)]
        }

        ToggleRow {
            last: !GlobalConfig.notifs.expire
            text: qsTr("Hide by themselves")
            subtext: qsTr("Otherwise they stay until you close them")
            checked: GlobalConfig.notifs.expire
            onToggled: GlobalConfig.notifs.expire = checked
        }

        StepperRow {
            last: true
            visible: GlobalConfig.notifs.expire
            label: qsTr("Hide after")
            subtext: qsTr("Seconds, unless the app asks for another time")
            value: GlobalConfig.notifs.defaultExpireTimeout / 1000
            from: 1
            to: 60
            stepSize: 0.5
            onMoved: v => GlobalConfig.notifs.defaultExpireTimeout = Math.round(v * 1000)
        }

        SectionHeader {
            text: qsTr("Mute with do not disturb")
        }

        ToggleRow {
            first: true
            last: true
            text: qsTr("Mute notification sounds")
            subtext: qsTr("Mutes all apps that send you notifications. Calls, and an app that plays music or a video, are still heard.")
            checked: DndMute.messages
            onToggled: DndMute.setMessages(checked)
        }

        StyledText {
            Layout.fillWidth: true
            Layout.leftMargin: Tokens.padding.small
            Layout.topMargin: Tokens.spacing.small
            Layout.bottomMargin: Tokens.spacing.small
            text: DndMute.choices.length > 0 ? qsTr("Or choose apps that make no sound at all then: no messages, music or videos. Calls are still heard.") : qsTr("Apps appear here once they have played a sound.")
            color: Colours.palette.m3onSurfaceVariant
            font: Tokens.font.body.small
            wrapMode: Text.WordWrap
        }

        Repeater {
            model: DndMute.choices.length

            ToggleRow {
                required property int index
                readonly property string app: DndMute.choices[index] ?? ""

                first: index === 0
                last: index === DndMute.choices.length - 1
                text: DndMute.nameOf(app)
                checked: DndMute.apps.includes(app)
                onToggled: DndMute.setMuted(app, checked)
            }
        }

        SectionHeader {
            text: qsTr("Focus")
        }

        LinkRow {
            first: true
            last: true
            nState: root.nState
            icon: "timer"
            text: qsTr("Focus timer")
            subtext: qsTr("Can silence notifications while you work")
            place: "focustimer"
        }

        MoreOptions {
            SectionHeader {
                text: qsTr("Look")
            }

            ToggleRow {
                first: true
                text: qsTr("Open in full")
                subtext: qsTr("Show the whole text and the buttons at once")
                checked: GlobalConfig.notifs.openExpanded
                onToggled: GlobalConfig.notifs.openExpanded = checked
            }

            StepperRow {
                last: true
                label: qsTr("Shown per app")
                subtext: qsTr("In the sidebar, before the rest is folded away")
                value: GlobalConfig.notifs.groupPreviewNum
                from: 1
                to: 10
                stepSize: 1
                onMoved: v => GlobalConfig.notifs.groupPreviewNum = Math.round(v)
            }

            SectionHeader {
                text: qsTr("Short messages from the shell")
            }

            SelectRow {
                first: true
                label: qsTr("Show over fullscreen apps")
                subtext: qsTr("Such as “Caps Lock is on”")
                menuItems: root.toastFullscreenItems
                active: root.toastFullscreenItems[Math.max(0, root.toastFullscreenValues.indexOf(GlobalConfig.utilities.toasts.fullscreen))]
                onSelected: item => GlobalConfig.utilities.toasts.fullscreen = root.toastFullscreenValues[root.toastFullscreenItems.indexOf(item)]
            }

            StepperRow {
                last: true
                label: qsTr("At the same time")
                subtext: qsTr("The most messages shown at once")
                value: GlobalConfig.utilities.maxToasts
                from: 1
                to: 10
                stepSize: 1
                onMoved: v => GlobalConfig.utilities.maxToasts = Math.round(v)
            }

            SectionHeader {
                text: qsTr("Tell me about")
            }

            ToggleRow {
                first: true
                text: qsTr("Charging")
                checked: GlobalConfig.utilities.toasts.chargingChanged
                onToggled: GlobalConfig.utilities.toasts.chargingChanged = checked
            }

            ToggleRow {
                text: qsTr("Game mode")
                checked: GlobalConfig.utilities.toasts.gameModeChanged
                onToggled: GlobalConfig.utilities.toasts.gameModeChanged = checked
            }

            ToggleRow {
                text: qsTr("Do not disturb")
                checked: GlobalConfig.utilities.toasts.dndChanged
                onToggled: GlobalConfig.utilities.toasts.dndChanged = checked
            }

            ToggleRow {
                text: qsTr("Speakers or headphones changed")
                checked: GlobalConfig.utilities.toasts.audioOutputChanged
                onToggled: GlobalConfig.utilities.toasts.audioOutputChanged = checked
            }

            ToggleRow {
                text: qsTr("Microphone changed")
                checked: GlobalConfig.utilities.toasts.audioInputChanged
                onToggled: GlobalConfig.utilities.toasts.audioInputChanged = checked
            }

            ToggleRow {
                text: qsTr("Caps Lock")
                checked: GlobalConfig.utilities.toasts.capsLockChanged
                onToggled: GlobalConfig.utilities.toasts.capsLockChanged = checked
            }

            ToggleRow {
                text: qsTr("Num Lock")
                checked: GlobalConfig.utilities.toasts.numLockChanged
                onToggled: GlobalConfig.utilities.toasts.numLockChanged = checked
            }

            ToggleRow {
                text: qsTr("Keyboard layout")
                checked: GlobalConfig.utilities.toasts.kbLayoutChanged
                onToggled: GlobalConfig.utilities.toasts.kbLayoutChanged = checked
            }

            ToggleRow {
                text: qsTr("VPN")
                checked: GlobalConfig.utilities.toasts.vpnChanged
                onToggled: GlobalConfig.utilities.toasts.vpnChanged = checked
            }

            ToggleRow {
                last: true
                text: qsTr("New song")
                checked: GlobalConfig.utilities.toasts.nowPlaying
                onToggled: GlobalConfig.utilities.toasts.nowPlaying = checked
            }
        }
    }
}
