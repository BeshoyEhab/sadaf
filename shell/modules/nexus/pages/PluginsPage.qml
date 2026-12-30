pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Caelestia.Config
import qs.components
import qs.components.controls
import qs.services
import qs.modules.nexus.common

PageBase {
    id: root

    // Tools that keep running in the background
    readonly property list<var> background: [
        {
            id: "copyq",
            name: "CopyQ",
            description: qsTr("Clipboard history manager"),
            icon: "content_paste"
        },
        {
            id: "pypr",
            name: "Pyprland",
            description: qsTr("Scratchpads, magnifier, corner helpers"),
            icon: "widgets",
            aur: true
        },
        {
            id: "wayscriber",
            name: "Wayscriber",
            description: qsTr("Screen laser annotation tool"),
            icon: "draw",
            aur: true
        },
        {
            id: "hyprland-per-window-layout",
            name: "Hyprland Per-Window Layout",
            description: qsTr("Automatic keyboard layout per window"),
            icon: "keyboard",
            aur: true
        },
        {
            id: "easyeffects",
            name: "EasyEffects",
            description: qsTr("Audio effects and equalizer"),
            icon: "graphic_eq"
        }
    ]

    // Tools that only open when their shortcut is pressed
    readonly property list<var> onDemand: [
        {
            id: "emote",
            name: "Emote",
            description: qsTr("Emoji picker"),
            icon: "mood",
            aur: true
        },
        {
            id: "tesseract",
            name: "Tesseract OCR",
            description: qsTr("Optical character recognition from screenshots"),
            icon: "document_scanner"
        }
    ]

    title: qsTr("Plugins")

    ColumnLayout {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        width: root.cappedWidth
        spacing: Tokens.spacing.extraSmall / 2

        Timer {
            interval: 5000
            repeat: true
            running: true
            triggeredOnStart: true
            onTriggered: Plugins.refresh()
        }

        SectionHeader {
            first: true
            text: qsTr("Running in the background")
        }

        Repeater {
            model: root.background

            PluginRow {
                first: index === 0
                last: index === root.background.length - 1
            }
        }

        SectionHeader {
            text: qsTr("Opened with a shortcut")
        }

        Repeater {
            model: root.onDemand

            PluginRow {
                first: index === 0
                last: index === root.onDemand.length - 1
            }
        }
    }

    component PluginRow: ConnectedRect {
        id: row

        required property var modelData
        required property int index

        readonly property var info: Plugins.states[modelData.id] ?? null
        readonly property string status: info?.state ?? ""
        readonly property string login: info?.login ?? "off"
        readonly property bool startsElsewhere: login.startsWith("own:")
        readonly property bool needsInstall: status === "missing" || status === "broken"
        readonly property bool canRun: status === "running" || status === "stopped"
        readonly property bool busy: Plugins.busyId === modelData.id
        readonly property string error: Plugins.errors[modelData.id] ?? ""
        readonly property bool isBad: !busy && (error !== "" || status === "broken")

        readonly property string statusText: {
            if (busy) {
                switch (Plugins.busyAction) {
                case "start":
                    return qsTr("Starting…");
                case "stop":
                    return qsTr("Stopping…");
                case "install":
                    return qsTr("Installing…");
                case "install-aur":
                    return qsTr("Continue in the terminal window");
                }
            }
            if (error)
                return error;
            switch (status) {
            case "missing":
                return qsTr("Not installed");
            case "broken":
                return qsTr("Installed, but cannot run. Reinstall it to fix this.");
            case "running":
                return startsElsewhere ? qsTr("Running • started by your %1").arg(login.slice(4)) : qsTr("Running");
            case "stopped":
                return startsElsewhere ? qsTr("Not running, although your %1 starts it").arg(login.slice(4)) : qsTr("Not running");
            case "ready":
                return qsTr("Ready");
            }
            return qsTr("Checking…");
        }

        Layout.fillWidth: true
        implicitHeight: layout.implicitHeight + layout.anchors.margins * 2

        RowLayout {
            id: layout

            anchors.fill: parent
            anchors.margins: Tokens.padding.medium
            anchors.leftMargin: Tokens.padding.largeIncreased
            anchors.rightMargin: Tokens.padding.largeIncreased
            spacing: Tokens.spacing.medium

            MaterialIcon {
                text: row.modelData.icon
                color: row.needsInstall ? Colours.palette.m3onSurfaceVariant : Colours.palette.m3onSurfaceVariant
                fontStyle: Tokens.font.icon.medium
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 0

                StyledText {
                    Layout.fillWidth: true
                    text: row.modelData.name
                    font: Tokens.font.body.small
                    elide: Text.ElideRight
                }

                StyledText {
                    Layout.fillWidth: true
                    text: row.modelData.description
                    color: Colours.palette.m3onSurfaceVariant
                    font: Tokens.font.label.small
                    elide: Text.ElideRight
                }

                StyledText {
                    Layout.fillWidth: true
                    text: row.statusText
                    textFormat: Text.PlainText
                    color: row.isBad ? Colours.palette.m3error : row.status === "running" ? Colours.palette.m3primary : Colours.palette.m3onSurfaceVariant
                    font: Tokens.font.label.small
                    wrapMode: Text.Wrap
                    maximumLineCount: 3
                    elide: Text.ElideRight
                }
            }

            TextButton {
                visible: row.canRun && !row.startsElsewhere
                isRound: true
                isToggle: true
                type: TextButton.Tonal
                horizontalPadding: Tokens.padding.large
                text: row.login === "on" ? qsTr("Starts at login") : qsTr("Start at login")
                checked: row.login === "on"
                disabled: Plugins.busyId !== ""
                onClicked: Plugins.run("login", row.modelData.id, row.login === "on" ? "off" : "on")
            }

            StyledSwitch {
                id: runSwitch

                Accessible.name: row.modelData?.name ?? ""

                visible: row.canRun
                cLayer: 2
                checked: row.status === "running"
                disabled: Plugins.busyId !== ""
                onToggled: {
                    Plugins.run(checked ? "start" : "stop", row.modelData.id, "");
                    // Show what is, not what was asked for: starting can fail
                    checked = Qt.binding(() => row.busy ? Plugins.busyAction === "start" : row.status === "running");
                }
            }

            TextButton {
                visible: row.needsInstall
                isRound: true
                horizontalPadding: Tokens.padding.large
                text: row.status === "broken" ? qsTr("Reinstall") : qsTr("Install")
                disabled: Plugins.busyId !== ""
                onClicked: Plugins.run(row.modelData.aur ? "install-aur" : "install", row.modelData.id, "")
            }
        }
    }
}
