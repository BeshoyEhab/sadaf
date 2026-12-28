pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Caelestia.Config
import qs.components
import qs.components.controls
import qs.services

FocusScope {
    id: root

    signal close

    readonly property bool hasSecond: Displays.monitors.filter(m => m.name !== Displays.mainName).length > 0
    readonly property var otherMonitors: Displays.monitors.filter(m => m.name !== Displays.mainName)

    implicitWidth: 920
    implicitHeight: column.implicitHeight + Tokens.padding.largeIncreased * 2
    focus: true

    Keys.onEscapePressed: root.close()
    readonly property bool keyboardNav: true // See KeyboardArea.js

    StyledRect {
        anchors.fill: parent
        radius: Tokens.rounding.extraLarge
        color: Colours.palette.m3surfaceContainerHigh
        border.width: 1
        border.color: Colours.palette.m3outlineVariant
    }

    ColumnLayout {
        id: column

        anchors.fill: parent
        anchors.margins: Tokens.padding.largeIncreased
        spacing: Tokens.spacing.large

        RowLayout {
            Layout.fillWidth: true
            spacing: Tokens.spacing.medium

            MaterialIcon {
                text: "monitor"
                color: Colours.palette.m3primary
                fontStyle: Tokens.font.icon.large
            }

            StyledText {
                text: qsTr("Displays")
                color: Colours.palette.m3onSurface
                font: Tokens.font.title.medium
            }

            Item {
                Layout.fillWidth: true
            }

            IconButton {
                icon: "refresh"
                tooltip: qsTr("Reload displays")
                type: IconButton.Text
                onClicked: Displays.refresh()
            }

            IconButton {
                icon: "close"
                tooltip: qsTr("Close")
                type: IconButton.Text
                onClicked: root.close()
            }
        }

        Item {
            Layout.fillWidth: true
            // Gives up height when a row appears: an open window cannot grow
            Layout.fillHeight: true
            Layout.preferredHeight: 280
            Layout.minimumHeight: 100

            LayoutPreview {
                anchors.fill: parent
                monitors: Displays.monitors
                mainName: Displays.mainName
            }

            StyledText {
                anchors.centerIn: parent
                visible: Displays.monitors.length === 0
                text: qsTr("Looking for displays…")
                color: Colours.palette.m3onSurfaceVariant
                font: Tokens.font.body.medium
            }
        }

        StyledText {
            Layout.fillWidth: true
            Layout.topMargin: Tokens.spacing.small
            visible: !root.hasSecond
            wrapMode: Text.WordWrap
            text: qsTr("Only one display is connected. Plug in a second screen to duplicate it, extend the desktop, or move this screen's output to the other one.")
            color: Colours.palette.m3onSurfaceVariant
            font: Tokens.font.body.medium
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: Tokens.spacing.small

            ToggleButton {
                toggled: Displays.mode === "main"
                icon: "monitor"
                label: qsTr("Main only")
                enabled: root.hasSecond
                opacity: enabled ? 1 : 0.5
                onClicked: {
                    if (root.hasSecond)
                        Displays.setMode("main");
                }
            }

            ToggleButton {
                toggled: Displays.mode === "duplicate"
                icon: "content_copy"
                label: qsTr("Duplicate")
                enabled: root.hasSecond
                opacity: enabled ? 1 : 0.5
                onClicked: {
                    if (root.hasSecond)
                        Displays.setMode("duplicate");
                }
            }

            ToggleButton {
                toggled: Displays.mode === "extend"
                icon: "desktop_windows"
                label: qsTr("Extend")
                enabled: root.hasSecond
                opacity: enabled ? 1 : 0.5
                onClicked: {
                    if (root.hasSecond)
                        Displays.setMode("extend");
                }
            }

            ToggleButton {
                toggled: Displays.mode === "second"
                icon: "tv"
                label: qsTr("Second only")
                enabled: root.hasSecond
                opacity: enabled ? 1 : 0.5
                onClicked: {
                    if (root.hasSecond)
                        Displays.setMode("second");
                }
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: Tokens.spacing.small
            visible: Displays.mode === "extend"

            StyledText {
                text: qsTr("Second screen position")
                color: Colours.palette.m3onSurfaceVariant
                font: Tokens.font.body.small
            }

            RowLayout {
                spacing: Tokens.spacing.small

                ToggleButton {
                    toggled: Displays.placement === "left"
                    icon: "arrow_back"
                    label: qsTr("Left")
                    onClicked: Displays.setPlacement("left")
                }

                ToggleButton {
                    toggled: Displays.placement === "top"
                    icon: "arrow_upward"
                    label: qsTr("Top")
                    onClicked: Displays.setPlacement("top")
                }

                ToggleButton {
                    toggled: Displays.placement === "right"
                    icon: "arrow_forward"
                    label: qsTr("Right")
                    onClicked: Displays.setPlacement("right")
                }

                ToggleButton {
                    toggled: Displays.placement === "bottom"
                    icon: "arrow_downward"
                    label: qsTr("Bottom")
                    onClicked: Displays.setPlacement("bottom")
                }
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: Tokens.spacing.small

            StyledText {
                text: qsTr("Main screen")
                color: Colours.palette.m3onSurfaceVariant
                font: Tokens.font.body.small
            }

            Flow {
                Layout.fillWidth: true
                spacing: Tokens.spacing.small

                Repeater {
                    model: Displays.activeMonitors.length

                    ToggleButton {
                        required property int index
                        readonly property var modelData: Displays.activeMonitors[index]

                        toggled: modelData?.name === Displays.mainName
                        icon: toggled ? "star" : "monitor"
                        label: modelData?.name ?? ""
                        onClicked: Displays.setMain(modelData.name)
                    }
                }
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: Tokens.spacing.small
            visible: root.otherMonitors.length > 1

            StyledText {
                text: qsTr("Second screen")
                color: Colours.palette.m3onSurfaceVariant
                font: Tokens.font.body.small
            }

            Flow {
                Layout.fillWidth: true
                spacing: Tokens.spacing.small

                Repeater {
                    model: root.otherMonitors.length

                    ToggleButton {
                        required property int index
                        readonly property var modelData: root.otherMonitors[index]

                        toggled: modelData?.name === Displays.secondaryName
                        icon: "tv"
                        label: modelData?.name ?? ""
                        onClicked: Displays.setSecondary(modelData.name)
                    }
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: Tokens.spacing.medium
            enabled: root.hasSecond
            opacity: enabled ? 1 : 0.5

            MaterialIcon {
                text: "workspaces"
                color: Colours.palette.m3onSurfaceVariant
                fontStyle: Tokens.font.icon.medium
            }

            StyledText {
                Layout.fillWidth: true
                text: qsTr("Second screen opens workspace")
                color: Colours.palette.m3onSurface
                font: Tokens.font.body.medium
            }

            IconButton {
                icon: "remove"
                tooltip: qsTr("Previous workspace")
                type: IconButton.Tonal
                disabled: Displays.pinnedWorkspace <= 1
                onClicked: Displays.setPinnedWorkspace(Displays.pinnedWorkspace - 1)
            }

            StyledText {
                Layout.preferredWidth: 28
                horizontalAlignment: Text.AlignHCenter
                text: String(Displays.pinnedWorkspace)
                color: Colours.palette.m3onSurface
                font: Tokens.font.title.small
            }

            IconButton {
                icon: "add"
                tooltip: qsTr("Next workspace")
                type: IconButton.Tonal
                disabled: Displays.pinnedWorkspace >= 10
                onClicked: Displays.setPinnedWorkspace(Displays.pinnedWorkspace + 1)
            }
        }

        StyledText {
            Layout.fillWidth: true
            visible: Displays.busy || Displays.lastError.length > 0
            wrapMode: Text.WordWrap
            text: Displays.lastError.length > 0 ? Displays.lastError : qsTr("Applying…")
            color: Displays.lastError.length > 0 ? Colours.palette.m3error : Colours.palette.m3onSurfaceVariant
            font: Tokens.font.body.small
        }
    }
}
