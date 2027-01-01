pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Caelestia.Config
import qs.components
import qs.components.controls
import qs.services
import qs.utils
import "../../services/EmojiRows.js" as EmojiRows

// All emojis in one list, recent ones first. A click pastes, Shift+click collects several
FocusScope {
    id: root

    readonly property var groups: [
        {
            id: "recent",
            icon: "schedule",
            name: qsTr("Recent")
        },
        {
            id: "0",
            icon: "mood",
            name: qsTr("Smileys")
        },
        {
            id: "1",
            icon: "waving_hand",
            name: qsTr("People and hands")
        },
        {
            id: "3",
            icon: "pets",
            name: qsTr("Animals and nature")
        },
        {
            id: "4",
            icon: "restaurant",
            name: qsTr("Food and drink")
        },
        {
            id: "5",
            icon: "directions_car",
            name: qsTr("Travel and places")
        },
        {
            id: "6",
            icon: "sports_soccer",
            name: qsTr("Activities")
        },
        {
            id: "7",
            icon: "lightbulb",
            name: qsTr("Objects")
        },
        {
            id: "8",
            icon: "emoji_symbols",
            name: qsTr("Symbols")
        },
        {
            id: "9",
            icon: "flag",
            name: qsTr("Flags")
        }
    ]
    readonly property string query: search.text.trim()
    readonly property var sections: query ? [
        {
            id: "",
            items: EmojiRows.find(Emojis.all, query)
        }
    ] : groups.map(g => ({
                id: g.id,
                items: g.id === "recent" ? EmojiRows.known(Emojis.all, Emojis.recent) : Emojis.all.filter(r => r.group === g.id)
            }))
    readonly property real room: list.width - Tokens.padding.medium // Beside the scroll bar
    readonly property int columns: Math.max(1, Math.floor(room / TextSize.wide(42)))
    readonly property real cell: room / columns
    readonly property var lines: EmojiRows.lines(sections, columns)

    property int current // The number of the selected one
    property var hovered: null
    readonly property var shown: hovered ?? EmojiRows.at(lines, current)
    property var collected: []
    property bool justCollected // Enter after Shift+Enter does not add it again
    property bool choosingTone
    readonly property var hand: Emojis.all.find(r => r.emoji === "👋") ?? null

    function pick(row: var, more: bool): void {
        if (!row)
            return;
        if (more) {
            collected = [...collected, row];
            justCollected = true;
        } else {
            Emojis.use([...collected, row]);
        }
    }

    function move(x: int, y: int): void {
        justCollected = false;
        hovered = null;
        current = EmojiRows.step(lines, current, x, y);
        const line = EmojiRows.lineOf(lines, current);
        // With the title above it, when it is the first
        list.positionViewAtIndex(line === 1 ? 0 : line, ListView.Contain);
    }

    function goTo(group: string): void {
        search.text = "";
        const line = lines.findIndex(l => l.section === group);
        if (line < 0)
            return;
        current = lines[line].from;
        list.positionViewAtIndex(line, ListView.Beginning);
        search.forceActiveFocus();
    }

    focus: true
    Component.onCompleted: search.forceActiveFocus()

    Keys.onPressed: event => {
        const more = (event.modifiers & Qt.ShiftModifier) !== 0;
        event.accepted = true;
        if (event.key === Qt.Key_Escape) {
            if (search.text)
                search.text = "";
            else if (collected.length > 0)
                collected = [];
            else
                Clipboard.close();
        } else if (event.key === Qt.Key_Down)
            move(0, 1);
        else if (event.key === Qt.Key_Up)
            move(0, -1);
        else if (event.key === Qt.Key_Left)
            move(-1, 0);
        else if (event.key === Qt.Key_Right)
            move(1, 0);
        else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
            if (!more && justCollected)
                Emojis.use(collected);
            else
                pick(EmojiRows.at(lines, current), more);
        } else
            event.accepted = false;
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: Tokens.spacing.small

        RowLayout {
            Layout.fillWidth: true
            spacing: Tokens.spacing.small

            StyledTextField {
                id: search

                Layout.fillWidth: true
                boxed: true
                focus: true
                placeholderText: qsTr("Search emojis")
                onTextChanged: {
                    root.current = 0;
                    root.hovered = null;
                    root.justCollected = false;
                    Qt.callLater(list.positionViewAtBeginning);
                }

                // The arrows move in the emojis; with Ctrl or Shift they belong to the text
                Keys.onPressed: event => {
                    const arrow = [Qt.Key_Left, Qt.Key_Right, Qt.Key_Up, Qt.Key_Down].includes(event.key);
                    const enter = event.key === Qt.Key_Return || event.key === Qt.Key_Enter;
                    event.accepted = false;
                    if (enter || (arrow && !(event.modifiers & (Qt.ControlModifier | Qt.ShiftModifier))))
                        root.Keys.pressed(event);
                }
            }

            TextButton {
                type: TextButton.Text
                accessibleName: qsTr("Skin tone")
                text: root.hand ? Emojis.toned(root.hand) : ""
                font: Tokens.font.title.medium
                implicitHeight: search.implicitHeight
                onClicked: root.choosingTone = !root.choosingTone
            }
        }

        RowLayout {
            visible: root.choosingTone && root.hand !== null
            Layout.fillWidth: true
            spacing: Tokens.spacing.extraSmall
            uniformCellSizes: true

            Repeater {
                model: 6

                TextButton {
                    required property int index

                    Layout.fillWidth: true
                    type: Emojis.tone === index ? TextButton.Tonal : TextButton.Text
                    accessibleName: [qsTr("No skin tone"), qsTr("Light skin"), qsTr("Medium light skin"), qsTr("Medium skin"), qsTr("Medium dark skin"), qsTr("Dark skin")][index]
                    text: root.hand ? EmojiRows.toned(root.hand, index) : ""
                    font: Tokens.font.title.medium
                    implicitHeight: search.implicitHeight
                    onClicked: {
                        Emojis.choose(index);
                        root.choosingTone = false;
                        search.forceActiveFocus();
                    }
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 0
            uniformCellSizes: true

            Repeater {
                model: root.groups.length

                Item {
                    id: group

                    required property int index
                    readonly property var info: root.groups[index]
                    readonly property bool here: !root.query && list.section === info.id

                    Layout.fillWidth: true
                    implicitHeight: button.implicitHeight

                    IconButton {
                        id: button

                        anchors.centerIn: parent
                        disabled: group.info.id === "recent" && Emojis.recent.length === 0
                        type: group.here ? IconButton.Tonal : IconButton.Text
                        padding: Tokens.padding.extraSmall / 2
                        icon: group.info.icon
                        tooltip: group.info.name
                        onClicked: root.goTo(group.info.id)
                    }
                }
            }
        }

        ListView {
            id: list

            readonly property string section: root.lines[Math.max(0, indexAt(1, contentY + 1))]?.section ?? ""

            Layout.fillWidth: true
            Layout.fillHeight: true
            visible: root.lines.length > 0
            clip: true
            reuseItems: true
            boundsBehavior: Flickable.StopAtBounds
            model: root.lines.length

            StyledScrollBar.vertical: StyledScrollBar {
                flickable: list
            }

            delegate: EmojiLine {
                required property int index

                line: root.lines[index] ?? null
                title: root.groups.find(g => g.id === line?.section)?.name ?? ""
                columns: root.columns
                cell: root.cell
                current: root.current
                onPointed: row => root.hovered = row
                onUnpointed: row => {
                    if (root.hovered === row)
                        root.hovered = null;
                }
                onPicked: (row, number, more) => {
                    root.current = number;
                    root.pick(row, more);
                }
            }
        }

        StyledText {
            Layout.fillWidth: true
            Layout.fillHeight: true
            visible: root.lines.length === 0
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            text: qsTr("Nothing found")
            color: Colours.palette.m3onSurfaceVariant
        }

        RowLayout {
            visible: root.collected.length > 0
            Layout.fillWidth: true
            spacing: Tokens.spacing.small

            Text {
                Accessible.name: root.collected.map(r => r.name).join(", ")
                Layout.fillWidth: true
                text: root.collected.map(r => Emojis.toned(r)).join("")
                color: Colours.palette.m3onSurface
                font.family: "emoji"
                font.pixelSize: TextSize.tall(22)
                elide: Text.ElideLeft // The latest stay in sight
            }

            IconButton {
                icon: "backspace"
                tooltip: qsTr("Remove the last one")
                type: IconButton.Text
                onClicked: {
                    root.collected = root.collected.slice(0, -1);
                    root.justCollected = root.collected.length > 0; // Enter pastes the rest
                }
            }

            TextButton {
                text: qsTr("Paste")
                onClicked: Emojis.use(root.collected)
            }
        }

        StyledText {
            Layout.fillWidth: true
            horizontalAlignment: Text.AlignHCenter
            text: root.shown ? qsTr("%1 · Shift+click collects several").arg(root.shown.name) : ""
            color: Colours.palette.m3onSurfaceVariant
            font: Tokens.font.label.small
            elide: Text.ElideRight
        }
    }
}
