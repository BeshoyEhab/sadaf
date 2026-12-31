pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Caelestia.Config
import qs.components
import qs.components.controls
import qs.components.misc
import qs.services
import qs.utils

// The recorder's row in the tools card, with the recordings under it on request.
Item {
    id: root

    required property var props
    required property DrawerVisibilities visibilities
    // By the icon of the menu item. Not an inline component of its own: a running
    // shell that reloads this file would not know the new type.
    readonly property var modeArgs: ({
            fullscreen: [],
            screenshot_region: ["-r"],
            select_to_speak: ["-s"],
            volume_up: ["-sr"]
        })
    readonly property bool showList: props.recordingListExpanded && !Recorder.running
    readonly property real nonAnimHeight: row.implicitHeight + (showList ? list.implicitHeight + list.anchors.topMargin : 0)

    implicitHeight: nonAnimHeight
    clip: true

    // Keeps Recorder polling (refCount guard) while this row is to be seen; the panel is kept when it closes
    Loader {
        active: root.visible
        sourceComponent: Ref {
            service: Recorder
        }
    }

    onVisibleChanged: {
        if (!visible)
            modeMenu.expanded = false;
    }

    RowLayout {
        id: row

        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        spacing: Tokens.spacing.medium

        StyledRect {
            implicitWidth: implicitHeight
            implicitHeight: icon.implicitHeight + Tokens.padding.large

            radius: Tokens.rounding.full
            color: Recorder.paused ? Colours.palette.m3tertiary : Recorder.running ? Colours.palette.m3error : Colours.palette.m3secondaryContainer

            MaterialIcon {
                id: icon

                anchors.centerIn: parent
                text: "screen_record"
                color: Recorder.paused ? Colours.palette.m3onTertiary : Recorder.running ? Colours.palette.m3onError : Colours.palette.m3onSecondaryContainer
                fontStyle: Tokens.font.icon.large

                SequentialAnimation on opacity {
                    running: Recorder.running && !Recorder.paused && root.visible
                    alwaysRunToEnd: true
                    loops: Animation.Infinite

                    Anim {
                        from: 1
                        to: 0.3
                        duration: Tokens.anim.durations.large
                        easing: Tokens.anim.emphasizedAccel
                    }
                    Anim {
                        from: 0.3
                        to: 1
                        duration: Tokens.anim.durations.extraLarge
                        easing: Tokens.anim.emphasizedDecel
                    }
                }
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 0

            StyledText {
                Layout.fillWidth: true
                text: Recorder.running ? Strings.clockDuration(Recorder.elapsed) : qsTr("Screen recorder")
                font: Tokens.font.body.medium
                elide: Text.ElideRight
            }

            StyledText {
                Layout.fillWidth: true
                text: Recorder.paused ? qsTr("Paused") : Recorder.running ? qsTr("Recording") : modeMenu.active?.activeText ?? ""
                color: Colours.palette.m3onSurfaceVariant
                font: Tokens.font.body.small
                elide: Text.ElideRight
            }
        }

        IconButton {
            visible: !Recorder.running
            Layout.rightMargin: -row.spacing // Room for the text
            type: IconButton.Text
            icon: "list"
            tooltip: root.props.recordingListExpanded ? qsTr("Hide recordings") : qsTr("Show recordings")
            isToggle: true
            checked: root.props.recordingListExpanded
            onClicked: root.props.recordingListExpanded = internalChecked
        }

        IconButton {
            id: modeBtn

            visible: !Recorder.running
            Layout.rightMargin: -row.spacing // Room for the text
            type: IconButton.Text
            icon: "expand_more"
            tooltip: qsTr("What to record")
            onClicked: modeMenu.expanded = !modeMenu.expanded
        }

        IconButton {
            visible: !Recorder.running
            icon: "fiber_manual_record"
            tooltip: qsTr("Start recording")
            onClicked: Recorder.start(root.modeArgs[modeMenu.active?.icon] ?? [])
        }

        IconButton {
            visible: Recorder.running
            type: IconButton.Text
            icon: Recorder.paused ? "play_arrow" : "pause"
            tooltip: Recorder.paused ? qsTr("Resume recording") : qsTr("Pause recording")
            onClicked: Recorder.togglePause()
        }

        IconButton {
            visible: Recorder.running
            icon: "stop"
            tooltip: qsTr("Stop recording")
            inactiveColour: Colours.palette.m3error
            inactiveOnColour: Colours.palette.m3onError
            onClicked: Recorder.stop()
        }
    }

    Loader {
        id: list

        anchors.top: row.bottom
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.topMargin: Tokens.spacing.medium

        // Stays until the closing animation has covered it
        asynchronous: true
        active: root.showList || root.implicitHeight > row.implicitHeight

        sourceComponent: RecordingList {
            props: root.props
            visibilities: root.visibilities
        }
    }

    // Opens upwards: this row sits at the bottom of the screen. Keep it the last
    // item: it moves to the window's root, and Qt then never draws the item after it.
    Menu {
        id: modeMenu

        attachTo: modeBtn
        attachSideY: Menu.Top
        thisSideY: Menu.Bottom
        marginY: -Tokens.spacing.small

        active: items.find(m => m.icon === root.props.recordingMode) ?? items[0]
        onItemSelected: item => root.props.recordingMode = item.icon

        items: [
            MenuItem {
                icon: "fullscreen"
                text: qsTr("Fullscreen, no sound")
            },
            MenuItem {
                icon: "screenshot_region"
                text: qsTr("Region, no sound")
            },
            MenuItem {
                icon: "select_to_speak"
                text: qsTr("Fullscreen with sound")
                activeText: qsTr("Fullscreen, sound")
            },
            MenuItem {
                icon: "volume_up"
                text: qsTr("Region with sound")
                activeText: qsTr("Region, sound")
            }
        ]
    }

    Behavior on implicitHeight {
        Anim {}
    }
}
