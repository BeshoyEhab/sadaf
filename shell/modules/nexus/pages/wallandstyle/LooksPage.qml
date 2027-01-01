pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Caelestia
import Caelestia.Config
import Caelestia.Models
import Quickshell
import qs.components
import qs.components.controls
import qs.services
import qs.utils
import qs.modules.nexus.common
import "../../../../services/Looks.js" as Looks

// Ready-made looks and one's own. One click chooses, "Apply" uses it. What was there before is kept
// among the own ones, so nothing is lost by trying.
PageBase {
    id: root

    property string chosen // The path of its file
    readonly property int columns: Math.max(1, Math.floor(cappedWidth / TextSize.wide(240)))
    readonly property real cardWidth: (cappedWidth - Tokens.spacing.medium * (columns - 1)) / columns
    readonly property var titles: ({
            caelestia: qsTr("Caelestia"),
            end4: qsTr("end-4"),
            minimal: qsTr("Minimal"),
            windows: qsTr("Windows"),
            work: qsTr("Work"),
            fancy: qsTr("Fancy"),
            focus: qsTr("Focus")
        })
    readonly property var descriptions: ({
            caelestia: qsTr("The usual look: taskbar on the left, in a round frame"),
            end4: qsTr("Taskbar on top with system load, ten workspaces and the time; launcher from above, dashboard from the left"),
            minimal: qsTr("A slim taskbar on top with only what you need"),
            windows: qsTr("Taskbar at the bottom, open apps in the middle, other icons behind an arrow"),
            work: qsTr("Open apps and system load on the left, less empty space"),
            fancy: qsTr("See-through and very round, with a turning clock, music bars and what plays"),
            focus: qsTr("Nothing but your windows: the taskbar hides at the left edge")
        })

    title: qsTr("Looks")

    readonly property FileSystemModel own: FileSystemModel {
        path: SavedSettings.looksDir
        filter: FileSystemModel.Files
        nameFilters: ["*.sadaf"]
    }

    ColumnLayout {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        width: root.cappedWidth
        spacing: Tokens.spacing.medium

        StyledText {
            Layout.fillWidth: true
            Layout.leftMargin: Tokens.padding.small
            text: qsTr("Choose one and change it from there. It sets the taskbar, widgets, panels, clock and shapes. Your apps, colours, wallpaper and text size stay.")
            color: Colours.palette.m3onSurfaceVariant
            font: Tokens.font.body.small
            wrapMode: Text.WordWrap
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: Tokens.spacing.small

            StyledText {
                Layout.fillWidth: true
                Layout.leftMargin: Tokens.padding.small
                text: SavedSettings.error || qsTr("When you apply one, how it is now is kept under \"Your own\".")
                color: SavedSettings.error ? Colours.palette.m3error : Colours.palette.m3onSurface
                font: Tokens.font.body.small
                wrapMode: Text.WordWrap
            }

            TextButton {
                type: TextButton.Text
                isRound: true
                horizontalPadding: Tokens.padding.large
                verticalPadding: Tokens.padding.small
                visible: SavedSettings.canUndo
                disabled: SavedSettings.busy
                text: qsTr("Undo")
                onClicked: SavedSettings.undo()
            }
        }

        SectionHeader {
            text: qsTr("Your own")
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: Tokens.spacing.medium

            StyledTextField {
                id: nameField

                readonly property string wanted: text.trim()
                // It becomes the name of a file
                readonly property bool good: /^[^./\\][^/\\]*$/.test(wanted)
                readonly property bool taken: [...root.own.entries].some(e => e.name === `${wanted}.sadaf`)

                Layout.fillWidth: true
                boxed: true
                maximumLength: 40
                verticalPadding: Tokens.padding.medium
                placeholderText: qsTr("Name for how it is now")
                onAccepted: keep.press()
            }

            TextButton {
                id: keep

                function press(): void {
                    if (disabled)
                        return;
                    SavedSettings.keepLook(nameField.wanted);
                    nameField.clear();
                }

                type: TextButton.Tonal
                isRound: true
                horizontalPadding: Tokens.padding.large
                verticalPadding: Tokens.padding.medium
                disabled: !nameField.good || SavedSettings.busy
                text: nameField.taken ? qsTr("Replace it") : qsTr("Keep it")
                onClicked: press()
            }
        }

        GridLayout {
            visible: root.own.entries.length > 0
            columns: root.columns
            columnSpacing: Tokens.spacing.medium
            rowSpacing: Tokens.spacing.medium

            Repeater {
                model: root.own

                LookCard {
                    required property FileSystemEntry modelData

                    Layout.preferredWidth: root.cardWidth
                    Layout.fillHeight: true
                    own: true
                    path: modelData?.path ?? ""
                    title: modelData?.name.slice(0, -6) ?? ""
                    description: qsTr("With its colours")
                    chosen: root.chosen === path
                    onClicked: root.chosen = path
                    onApplied: SavedSettings.use(path)
                    onDeleted: {
                        if (root.chosen === path)
                            root.chosen = "";
                        CUtils.deleteFile(Qt.resolvedUrl("file://" + path));
                    }
                }
            }
        }

        SectionHeader {
            text: qsTr("Ready-made")
        }

        GridLayout {
            Layout.fillWidth: true
            columns: root.columns
            columnSpacing: Tokens.spacing.medium
            rowSpacing: Tokens.spacing.medium
            uniformCellWidths: true

            Repeater {
                model: Looks.NAMES.length

                LookCard {
                    required property int index
                    readonly property string name: Looks.NAMES[index]

                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    path: Quickshell.shellPath(`assets/looks/${name}.sadaf`)
                    title: root.titles[name]
                    description: root.descriptions[name]
                    chosen: root.chosen === path
                    onClicked: root.chosen = path
                    onApplied: SavedSettings.use(path)
                }
            }
        }

        LinkRow {
            first: true
            last: true
            nState: root.nState
            icon: "share"
            text: qsTr("Share a look, or open one from a file")
            subtext: qsTr("In Backup & sharing")
            place: "backup"
        }
    }
}
