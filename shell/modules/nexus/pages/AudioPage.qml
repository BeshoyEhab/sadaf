pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Caelestia.Config
import Caelestia.Services
import qs.components
import qs.components.controls
import qs.services
import qs.utils
import qs.modules.nexus.common

PageBase {
    id: root

    readonly property list<MenuItem> lyricsItems: [
        MenuItem {
            text: qsTr("Auto")
        },
        MenuItem {
            text: qsTr("Local")
        },
        MenuItem {
            text: qsTr("LRCLIB")
        },
        MenuItem {
            text: qsTr("NetEase")
        }
    ]

    title: qsTr("Sound")

    ColumnLayout {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        width: root.cappedWidth
        spacing: Tokens.spacing.extraSmall / 2

        // Output
        SectionHeader {
            first: true
            text: qsTr("Speakers and headphones")
        }

        SliderRow {
            first: true
            icon: Icons.getVolumeIcon(Audio.volume, Audio.muted)
            label: qsTr("Volume")
            valueLabel: Strings.percent(value)
            value: Audio.volume
            enabled: !Audio.muted
            onMoved: v => Audio.setVolume(v)
        }

        ToggleRow {
            text: qsTr("Muted")
            checked: Audio.muted
            onToggled: Audio.setStreamMuted(Audio.sink, checked)
        }

        AudioDeviceList {
            nodes: Audio.sinks
            currentId: Audio.sink?.id ?? -1
            iconName: "speaker"
            placeholderIcon: "speaker"
            placeholderText: qsTr("No output devices")
            onSelected: node => Audio.setAudioSink(node)
        }

        // Input
        SectionHeader {
            text: qsTr("Microphone")
        }

        SliderRow {
            first: true
            icon: Icons.getMicVolumeIcon(Audio.sourceVolume, Audio.sourceMuted)
            label: qsTr("Volume")
            valueLabel: Strings.percent(value)
            value: Audio.sourceVolume
            enabled: !Audio.sourceMuted
            onMoved: v => Audio.setSourceVolume(v)
        }

        ToggleRow {
            text: qsTr("Muted")
            checked: Audio.sourceMuted
            onToggled: Audio.setStreamMuted(Audio.source, checked)
        }

        AudioDeviceList {
            nodes: Audio.sources
            currentId: Audio.source?.id ?? -1
            iconName: "mic"
            placeholderIcon: "mic_off"
            placeholderText: qsTr("No input devices")
            onSelected: node => Audio.setAudioSource(node)
        }

        // Per-app volumes
        SectionHeader {
            text: qsTr("Apps")
        }

        NavRow {
            first: true
            last: true
            icon: "tune"
            label: qsTr("App volumes")
            status: Audio.playing.length === 0 ? qsTr("No apps playing audio") : Audio.playing.length === 1 ? qsTr("1 app playing audio") : qsTr("%1 apps playing audio").arg(Audio.playing.length)
            onClicked: root.nState.openSubPage(1)
        }

        // Detected running players, used as default-player options
        Variants {
            id: playerVariants

            model: [...new Set(Players.list.map(p => Players.getIdentity(p)).filter(id => id))]

            MenuItem {
                required property string modelData

                text: modelData
                icon: modelData === GlobalConfig.services.defaultPlayer ? "check" : ""
                activeIcon: "music_note"
            }
        }

        SectionHeader {
            text: qsTr("Volume")
        }

        StepperRow {
            first: true
            label: qsTr("Volume step")
            subtext: qsTr("How much one scroll or key press changes, in %")
            value: Math.round(GlobalConfig.services.audioIncrement * 100)
            from: 1
            to: 50
            stepSize: 1
            onMoved: v => GlobalConfig.services.audioIncrement = v / 100
        }

        StepperRow {
            label: qsTr("Loudest volume")
            subtext: qsTr("In %. Above 100 can distort the sound.")
            value: Math.round(GlobalConfig.services.maxVolume * 100)
            from: 50
            to: 200
            stepSize: 5
            onMoved: v => GlobalConfig.services.maxVolume = v / 100
        }

        LinkRow {
            last: true
            nState: root.nState
            icon: "swipe_vertical"
            text: qsTr("Change by scrolling")
            subtext: qsTr("On the taskbar and over sliders. Under More options")
            place: "taskbar"
        }

        SectionHeader {
            text: qsTr("Media")
        }

        SelectRow {
            first: true
            label: qsTr("Default player")
            subtext: qsTr("Used when several players are open")
            menuItems: playerVariants.instances
            active: menuItems.find(i => i.text === GlobalConfig.services.defaultPlayer) ?? null
            fallbackIcon: "music_note"
            fallbackText: GlobalConfig.services.defaultPlayer || qsTr("Auto")
            onSelected: item => GlobalConfig.services.defaultPlayer = item.text
        }

        SelectRow {
            last: true
            label: qsTr("Lyrics from")
            subtext: qsTr("Where synced lyrics are looked up")
            menuItems: root.lyricsItems
            active: root.lyricsItems[Lyrics.preferredBackend] ?? root.lyricsItems[0]
            onSelected: item => Lyrics.preferredBackend = root.lyricsItems.indexOf(item)
        }

    }
}
