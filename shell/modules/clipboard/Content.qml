pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtQuick.Window
import Quickshell
import Caelestia.Config
import qs.components
import qs.components.controls
import qs.services
import qs.utils
import "../../services/ClipRows.js" as ClipRows

FocusScope {
    id: root

    readonly property bool keyboardNav: true // See KeyboardArea.js
    readonly property bool windowActive: Window.active
    property bool wasActive
    property string editing // The id of the entry that is being changed, or "new"
    property bool clearing // Asked once, a second click clears

    function change(action: string, entry: var): void {
        list.follow(action === "unpin" ? "newest" : action, Clipboard.rows.findIndex(r => r.id === entry.id));
        Clipboard.change([action, entry.id]);
    }

    function pin(entry: var): void {
        change(entry.pinned ? "unpin" : "pin", entry);
    }

    function edit(entry: var): void {
        if (entry && !entry.picture)
            editing = entry.id;
    }

    function finish(): void {
        editing = "";
        search.forceActiveFocus();
    }

    function save(id: string, text: string): void {
        if (id === "new") {
            list.follow("newest", 0);
            Clipboard.write(["new"], text);
        } else {
            // Its new version is the newest, except for a pinned one
            list.follow(id.startsWith("pin:") ? "edit" : "newest", list.currentIndex);
            Clipboard.write(["edit", id], text);
        }
        finish();
    }

    function selectFirst(): void {
        // The newest, not the pinned ones above it
        const newest = Clipboard.query ? 0 : Clipboard.rows.findIndex(r => !r.pinned);
        list.currentIndex = Math.max(0, newest);
        list.positionViewAtBeginning();
    }

    focus: true
    Component.onCompleted: search.forceActiveFocus()

    onWindowActiveChanged: {
        if (windowActive)
            wasActive = true;
        else if (wasActive && !editing) // Looking something up must not lose what was written
            Clipboard.close();
    }

    Keys.onPressed: event => {
        if (editing)
            return;
        const entry = Clipboard.rows[list.currentIndex];
        const ctrl = event.modifiers & Qt.ControlModifier;
        event.accepted = true;
        if (event.key === Qt.Key_Escape) {
            if (search.text)
                search.text = "";
            else
                Clipboard.close();
        } else if (event.key === Qt.Key_Down)
            list.step(1);
        else if (event.key === Qt.Key_Up)
            list.step(-1);
        else if (entry && (event.key === Qt.Key_Return || event.key === Qt.Key_Enter))
            Clipboard.use(entry.id, !(event.modifiers & Qt.ShiftModifier));
        else if (entry && event.key === Qt.Key_Delete)
            root.change("delete", entry);
        else if (event.key === Qt.Key_F7)
            Clipboard.remember({
                preview: !Clipboard.preview
            });
        else if (entry && event.key === Qt.Key_F2)
            root.edit(entry);
        else if (ctrl && event.key === Qt.Key_N)
            root.editing = "new";
        else if (entry && ctrl && event.key === Qt.Key_P)
            root.pin(entry);
        else
            event.accepted = false;
    }

    Connections {
        function onArriving(): void {
            list.kept = list.contentY - list.originY;
        }

        function onAllChanged(): void {
            Qt.callLater(list.settle); // Once the list has the new rows
        }

        target: Clipboard
    }

    StyledRect {
        anchors.fill: parent
        radius: Tokens.rounding.large
        color: Colours.palette.m3surfaceContainerHigh
        border.width: 1
        border.color: Colours.palette.m3outlineVariant
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: Tokens.padding.medium
        spacing: Tokens.spacing.small

        RowLayout {
            Layout.fillWidth: true
            spacing: Tokens.spacing.small

            StyledTextField {
                id: search

                Layout.fillWidth: true
                boxed: true
                focus: true
                placeholderText: qsTr("Search the clipboard")
                onTextChanged: {
                    Clipboard.query = text;
                    root.selectFirst();
                }

                // Keys it has no use for itself, before it takes them
                Keys.onPressed: event => {
                    const wanted = [Qt.Key_Return, Qt.Key_Enter, Qt.Key_Up, Qt.Key_Down];
                    const atEnd = event.key === Qt.Key_Delete && cursorPosition === length && !selectedText;
                    event.accepted = false;
                    if (wanted.includes(event.key) || atEnd)
                        root.Keys.pressed(event);
                }
            }

            IconButton {
                icon: "add"
                tooltip: qsTr("New entry (Ctrl+N)")
                type: IconButton.Text
                onClicked: root.editing = "new"
            }

            IconButton {
                visible: Clipboard.all.some(r => !r.pinned)
                icon: root.clearing ? "delete_forever" : "delete_sweep"
                tooltip: root.clearing ? qsTr("Click again to delete all") : qsTr("Delete all except pinned")
                type: root.clearing ? IconButton.Filled : IconButton.Text
                onClicked: {
                    if (root.clearing)
                        Clipboard.change(["clear"]);
                    root.clearing = !root.clearing;
                }
            }
        }

        Loader {
            Layout.fillWidth: true
            active: root.editing === "new"
            visible: active
            onLoaded: Qt.callLater(() => (item as ClipEditor)?.start())

            sourceComponent: ClipEditor {
                onSave: root.save("new", text)
                onCancel: root.finish()
            }
        }

        ListView {
            id: list

            // What was changed, to stay on it: see ClipRows.after
            property string action
            property int place
            property bool settled // Not the first list since it opened
            property real kept // How far it was scrolled

            function follow(what: string, at: int): void {
                action = what;
                place = at;
            }

            function settle(): void {
                if (!settled) {
                    settled = true;
                    root.selectFirst();
                    return;
                }
                currentIndex = ClipRows.after(Clipboard.rows, action, action ? place : currentIndex);
                action = "";
                // The list itself stays where it is
                forceLayout();
                contentY = originY + Math.max(0, Math.min(kept, contentHeight - height));
            }

            function step(by: int): void {
                currentIndex = Math.max(0, Math.min(currentIndex + by, count - 1));
                positionViewAtIndex(currentIndex, ListView.Contain);
            }

            // Only scrolling and the arrow keys move it, never a click
            highlightFollowsCurrentItem: false

            Layout.fillWidth: true
            Layout.fillHeight: true
            visible: count > 0
            clip: true
            spacing: Tokens.spacing.extraSmall
            // By id: a row belongs to its entry and moves with it. Never by number, or what a row
            // remembers (picture, opened text, pin) stays behind and shows on another entry.
            model: ScriptModel {
                values: Clipboard.rows.map(r => r.id)
            }

            StyledScrollBar.vertical: StyledScrollBar {
                flickable: list
            }

            delegate: ClipRow {
                required property int index
                required property string modelData

                width: list.width - Tokens.padding.medium
                entry: Clipboard.rows.find(r => r.id === modelData) ?? ({
                        id: modelData,
                        text: "",
                        picture: false,
                        pinned: false
                    })
                selected: ListView.isCurrentItem
                open: selected && Clipboard.preview
                editing: entry.id !== "" && root.editing === entry.id
                most: Math.max(120, list.height - TextSize.tall(100))
                onToggle: {
                    const on = !open;
                    list.currentIndex = index;
                    Clipboard.remember({
                        preview: on
                    });
                }
                onEdit: root.edit(entry)
                onCopied: Clipboard.use(entry.id, false)
                onChanged: text => root.save(entry.id, text)
                onCancelled: root.finish()
                onChosen: Clipboard.use(entry.id, true)
                onPin: root.pin(entry)
                onRemove: root.change("delete", entry)
            }
        }

        StyledText {
            Layout.fillWidth: true
            Layout.fillHeight: true
            visible: list.count === 0 && Clipboard.loaded
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            wrapMode: Text.WordWrap
            text: !Clipboard.enabled ? qsTr("The clipboard history is off.\nSettings → Apps") : Clipboard.query ? qsTr("Nothing found") : qsTr("What you copy appears here")
            color: Colours.palette.m3onSurfaceVariant
        }

        StyledText {
            Layout.fillWidth: true
            visible: list.count > 0
            horizontalAlignment: Text.AlignHCenter
            text: root.editing ? qsTr("Ctrl+Enter saves · Esc cancels") : qsTr("Enter pastes · F7 shows all · F2 edits · Ctrl+P pins")
            color: Colours.palette.m3onSurfaceVariant
            font: Tokens.font.label.small
            elide: Text.ElideRight
        }
    }
}
