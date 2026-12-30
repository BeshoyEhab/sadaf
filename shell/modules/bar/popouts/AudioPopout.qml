import qs.modules.surfaces
pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell.Services.Pipewire
import Caelestia.Config
import qs.components
import qs.components.controls
import qs.services
import qs.utils

Item {
    id: root

    required property PopoverBroker popouts
    readonly property int playing: Audio.playing.length
    readonly property int most: 6 // Lines, so that it fits on the screen

    implicitWidth: TextSize.wide(Tokens.sizes.bar.audioWidth)
    implicitHeight: layout.implicitHeight + Tokens.padding.medium * 2

    ButtonGroup {
        id: sinks
    }

    ButtonGroup {
        id: sources
    }

    ColumnLayout {
        id: layout

        anchors.left: parent.left
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        spacing: Tokens.spacing.medium

        PopoutHeader {
            Layout.fillWidth: true
            title: qsTr("Sound")
            value: Audio.muted ? qsTr("Muted") : Strings.percent(Audio.volume)
        }

        CustomMouseArea {
            scrolls: GlobalConfig.services.scrollSliders
            Layout.fillWidth: true
            implicitHeight: Tokens.padding.medium * 2

            function onWheel(event: WheelEvent): void {
                if (event.angleDelta.y > 0)
                    Audio.incrementVolume();
                else if (event.angleDelta.y < 0)
                    Audio.decrementVolume();
            }

            StyledSlider {
                Accessible.name: qsTr("Volume")
                anchors.left: parent.left
                anchors.right: parent.right
                implicitHeight: parent.implicitHeight

                value: Audio.volume
                onInteraction: value => Audio.setVolume(value)
            }
        }

        StyledText {
            Layout.topMargin: Tokens.spacing.small
            text: root.playing > 0 ? qsTr("Apps") : qsTr("No app is playing sound")
            color: Colours.palette.m3onSurfaceVariant
            font: Tokens.font.body.small
        }

        Repeater {
            model: Math.min(root.playing, root.most)

            VolumeLine {
                required property int index

                Layout.fillWidth: true
                node: Audio.playing[index] ?? null
                name: Audio.getStreamName(node)
                title: Audio.getStreamTitle(node)
                picture: Audio.getStreamPicture(node)
                metered: true
            }
        }

        StyledText {
            visible: root.playing > root.most
            text: qsTr("%1 more in Settings").arg(root.playing - root.most)
            color: Colours.palette.m3onSurfaceVariant
            font: Tokens.font.label.small
        }

        StyledText {
            Layout.topMargin: Tokens.spacing.small
            text: qsTr("Speakers and headphones")
            color: Colours.palette.m3onSurfaceVariant
            font: Tokens.font.body.small
        }

        Repeater {
            model: Audio.sinks

            StyledRadioButton {
                id: control

                required property PwNode modelData

                Layout.fillWidth: true
                ButtonGroup.group: sinks
                checked: Audio.sink?.id === modelData.id
                onClicked: Audio.setAudioSink(modelData)
                text: modelData.description
            }
        }

        StyledText {
            Layout.topMargin: Tokens.spacing.medium
            text: qsTr("Microphone")
            color: Colours.palette.m3onSurfaceVariant
            font: Tokens.font.body.small
        }

        VolumeLine {
            visible: Audio.source !== null
            Layout.fillWidth: true
            node: Audio.source
            name: qsTr("Microphone volume")
            symbol: "mic"
        }

        Repeater {
            model: Math.min(Audio.recording.length, root.most)

            VolumeLine {
                required property int index

                Layout.fillWidth: true
                node: Audio.recording[index] ?? null
                name: Audio.getStreamName(node)
                title: qsTr("uses the microphone")
                picture: Audio.getStreamPicture(node)
            }
        }

        Repeater {
            model: Audio.sources

            StyledRadioButton {
                required property PwNode modelData

                Layout.fillWidth: true
                ButtonGroup.group: sources
                checked: Audio.source?.id === modelData.id
                onClicked: Audio.setAudioSource(modelData)
                text: modelData.description
            }
        }

        PopoutSettings {
            Layout.fillWidth: true
            Layout.topMargin: Tokens.spacing.medium
            popouts: root.popouts
            place: "audio"
        }
    }
}
