pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Caelestia.Config
import qs.components
import qs.components.containers
import qs.components.controls
import qs.components.effects
import qs.services
import qs.utils
import "../../services/Keybinds.js" as Keybinds

FocusScope {
    id: root

    readonly property bool keyboardNav: true // See KeyboardArea.js

    // The five that lead to everything else, by their description in keybinds.lua
    readonly property var wanted: ["Shell: Toggle launcher", "App: Terminal", "Shell: Toggle nexus/settings", "Workspace: Toggle overview", "Shell: Toggle cheat sheet"]
    readonly property var names: [qsTr("Open an app, a file or the calculator"), qsTr("Terminal"), qsTr("Settings"), qsTr("All workspaces and windows"), qsTr("All keyboard shortcuts")]
    // The user's own keys for them; without any, the row goes away. Until they are read all rows
    // are there, because the window takes its size then and cannot grow later.
    property var keys: null

    implicitWidth: TextSize.wide(760)
    implicitHeight: column.implicitHeight + footer.implicitHeight + Tokens.spacing.large + Tokens.padding.extraLarge * 2
    focus: true

    Keys.onEscapePressed: Welcome.close()

    Process {
        running: true
        command: ["hyprctl", "binds", "-j"]
        stdout: StdioCollector {
            onStreamFinished: root.keys = Keybinds.keysOf(text, root.wanted)
        }
    }

    StyledRect {
        anchors.fill: parent
        radius: Tokens.rounding.extraLarge
        color: Colours.palette.m3surfaceContainerHigh
        border.width: 1
        border.color: Colours.palette.m3outlineVariant
    }

    StyledFlickable {
        anchors.fill: parent
        anchors.margins: Tokens.padding.extraLarge
        anchors.bottomMargin: footer.height + Tokens.padding.extraLarge + Tokens.spacing.large
        contentHeight: column.implicitHeight
        clip: contentHeight > height

        ColumnLayout {
            id: column

            width: parent.width
            spacing: Tokens.spacing.medium

            RowLayout {
                Layout.fillWidth: true
                spacing: Tokens.spacing.large

                ColouredIcon {
                    source: Qt.resolvedUrl(`${Quickshell.shellDir}/assets/sadaf-mono.svg`)
                    implicitSize: 56
                    colour: Colours.palette.m3primary
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 0

                    StyledText {
                        Layout.fillWidth: true
                        text: qsTr("Welcome to Sadaf")
                        font: Tokens.font.headline.small
                        elide: Text.ElideRight
                    }

                    StyledText {
                        Layout.fillWidth: true
                        text: qsTr("A few things to know, and to set up if you like.")
                        color: Colours.palette.m3onSurfaceVariant
                        font: Tokens.font.body.medium
                        wrapMode: Text.WordWrap
                    }
                }
            }

            StyledText {
                Layout.topMargin: Tokens.spacing.medium
                visible: !root.keys || root.keys.some(k => k.length > 0)
                text: qsTr("Good to know")
                color: Colours.palette.m3primary
                font: Tokens.font.title.small
            }

            Repeater {
                model: root.wanted.length

                RowLayout {
                    id: shortcut

                    required property int index
                    readonly property var caps: root.keys?.[index] ?? []

                    Layout.fillWidth: true
                    Layout.minimumHeight: TextSize.tall(32)
                    visible: !root.keys || caps.length > 0
                    spacing: Tokens.spacing.extraSmall

                    StyledText {
                        Layout.fillWidth: true
                        text: root.names[shortcut.index]
                        font: Tokens.font.body.medium
                        elide: Text.ElideRight
                    }

                    Repeater {
                        model: shortcut.caps.length

                        KeyCap {
                            required property int index

                            label: shortcut.caps[index] ?? ""
                            implicitHeight: TextSize.tall(32)
                        }
                    }
                }
            }

            StyledText {
                Layout.topMargin: Tokens.spacing.medium
                text: qsTr("Where should the taskbar be?")
                color: Colours.palette.m3primary
                font: Tokens.font.title.small
            }

            Flow {
                Layout.fillWidth: true
                spacing: Tokens.spacing.small

                Repeater {
                    model: 4

                    ToggleButton {
                        required property int index

                        icon: ["dock_to_right", "dock_to_left", "toolbar", "dock_to_bottom"][index]
                        label: [qsTr("Left"), qsTr("Right"), qsTr("Top"), qsTr("Bottom")][index]
                        toggled: GlobalConfig.bar.positioningEdge === index
                        onClicked: GlobalConfig.bar.positioningEdge = index
                    }
                }
            }

            StyledText {
                Layout.topMargin: Tokens.spacing.medium
                text: qsTr("Make it yours")
                color: Colours.palette.m3primary
                font: Tokens.font.title.small
            }

            Flow {
                Layout.fillWidth: true
                spacing: Tokens.spacing.small

                IconTextButton {
                    icon: "wallpaper"
                    text: qsTr("Wallpaper and colours")
                    type: IconTextButton.Tonal
                    onClicked: Welcome.settingsRequested("style")
                }

                IconTextButton {
                    icon: "wifi"
                    text: qsTr("Connect to Wi-Fi")
                    type: IconTextButton.Tonal
                    onClicked: Welcome.settingsRequested("network")
                }
            }
        }
    }

    // Always in sight, also when the rest has to scroll
    RowLayout {
        id: footer

        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.margins: Tokens.padding.extraLarge
        spacing: Tokens.spacing.medium

        StyledText {
            Layout.fillWidth: true
            text: qsTr("You find this again in Settings, under About.")
            color: Colours.palette.m3onSurfaceVariant
            font: Tokens.font.body.small
            wrapMode: Text.WordWrap
        }

        TextButton {
            text: qsTr("Done")
            type: TextButton.Filled
            onClicked: Welcome.close()
        }
    }
}
