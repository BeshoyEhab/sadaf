pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Caelestia.Config
import qs.components.filedialog
import qs.services
import qs.utils
import qs.modules.nexus.common

PageBase {
    id: root

    title: qsTr("Backup & sharing")

    readonly property var opened: SavedSettings.opened
    readonly property bool hasEverything: opened?.kind === "backup"

    readonly property FileDialog dialog: FileDialog {
        title: qsTr("Open a file with settings")
        filterLabel: qsTr("Sadaf settings")
        filters: ["sadaf"]
        onAccepted: path => SavedSettings.open(path)
    }

    Component.onDestruction: SavedSettings.forget()

    ColumnLayout {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        width: root.cappedWidth
        spacing: Tokens.spacing.extraSmall / 2

        SectionHeader {
            first: true
            text: qsTr("Save")
        }

        RowButton {
            first: true
            icon: "backup"
            text: qsTr("Back up everything")
            subtext: qsTr("All settings and your own Hyprland files. Keep this file to yourself: it has your commands and folders in it.")
            disabled: SavedSettings.busy
            onClicked: SavedSettings.save(false)
        }

        RowButton {
            last: !SavedSettings.savedTo
            icon: "share"
            text: qsTr("Save the look to share it")
            subtext: qsTr("Taskbar, widgets, panels, clock, fonts and colours. No commands, folders, app names or texts of yours, and no wallpaper.")
            disabled: SavedSettings.busy
            onClicked: SavedSettings.save(true)
        }

        InfoRow {
            last: true
            visible: SavedSettings.savedTo !== ""
            icon: "check_circle"
            label: qsTr("Saved")
            subtext: Paths.shortenHome(SavedSettings.savedTo) + (SavedSettings.leftOut > 0 ? "\n" + qsTr("Left out, because they are large or not text: %1 files").arg(SavedSettings.leftOut) : "")
        }

        SectionHeader {
            text: qsTr("Load")
        }

        RowButton {
            first: true
            last: !SavedSettings.canUndo && !root.opened && !SavedSettings.error
            icon: "folder_open"
            text: qsTr("Open a file")
            subtext: qsTr("A backup, or a look from someone else. Nothing changes until you choose what to use.")
            disabled: SavedSettings.busy
            onClicked: root.dialog.open()
        }

        InfoRow {
            last: !SavedSettings.canUndo && !root.opened
            visible: SavedSettings.error !== ""
            icon: "error"
            iconColour: Colours.palette.m3error
            label: qsTr("That did not work")
            subtext: SavedSettings.error
        }

        InfoRow {
            visible: root.opened !== null
            icon: root.hasEverything ? "backup" : "palette"
            label: root.hasEverything ? qsTr("A backup of everything") : qsTr("A look")
            subtext: root.opened ? Paths.shortenHome(root.opened.path) : ""
            value: root.opened?.made ?? ""
        }

        RowButton {
            visible: root.opened !== null
            last: !root.hasEverything && !SavedSettings.canUndo
            icon: "palette"
            text: qsTr("Use this look")
            subtext: qsTr("Safe with files from other people: it cannot run anything, and your apps, commands and texts stay.")
            disabled: SavedSettings.busy
            onClicked: SavedSettings.load(false)
        }

        RowButton {
            visible: root.hasEverything
            last: !SavedSettings.canUndo
            icon: "warning"
            iconLabel.color: Colours.palette.m3error
            text: qsTr("Restore everything")
            subtext: qsTr("Only for a backup you made yourself: it replaces your settings and %1 files, and brings commands that will run. Log out and in afterwards.").arg(root.opened?.files.length ?? 0)
            disabled: SavedSettings.busy
            onClicked: SavedSettings.load(true)
        }

        RowButton {
            visible: SavedSettings.canUndo
            last: true
            icon: "undo"
            text: qsTr("Undo the last load")
            subtext: qsTr("Brings back your settings from before it. What you changed since then is lost.")
            disabled: SavedSettings.busy
            onClicked: SavedSettings.undo()
        }
    }
}
