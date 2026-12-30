import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Caelestia.Config
import qs.components
import qs.components.controls
import qs.services
import qs.utils

// One entry: a click pastes it. It opens in its place to show everything or to be changed.
StyledRect {
    id: root

    required property var entry
    property bool selected
    property bool open // Shows everything
    property bool editing
    property real most: 300 // Height of an open one
    property string full // All of the text, once it was read
    readonly property bool wantsText: (open || editing) && !entry.picture

    signal chosen
    signal copied
    signal pin
    signal remove
    signal toggle
    signal edit
    signal changed(text: string)
    signal cancelled

    implicitHeight: Math.max(TextSize.tall(44), content.implicitHeight + Tokens.padding.small * 2)
    radius: Tokens.rounding.medium
    color: selected ? Colours.palette.m3secondaryContainer : Colours.palette.m3surfaceContainerHighest

    // A pinned entry keeps its id when it is edited
    readonly property string start: entry.text
    onStartChanged: {
        full = "";
        reading.active = false;
        reading.active = Qt.binding(() => root.wantsText);
    }

    Loader {
        id: reading

        active: root.wantsText

        sourceComponent: ClipText {
            entry: root.entry.id
            onReady: content => {
                root.full = content;
                if (editor.item)
                    (editor.item as ClipEditor).text = content;
            }
        }
    }

    StateLayer {
        disabled: root.editing
        accessibleName: root.entry.picture ? qsTr("Picture %1").arg(root.entry.text) : root.entry.text
        radius: root.radius
        onClicked: root.chosen()
    }

    ColumnLayout {
        id: content

        anchors.left: parent.left
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        anchors.leftMargin: Tokens.padding.medium
        anchors.rightMargin: Tokens.padding.small
        spacing: Tokens.spacing.small

        RowLayout {
            visible: !root.editing
            Layout.fillWidth: true
            spacing: Tokens.spacing.extraSmall

            StyledText {
                Accessible.ignored: true
                visible: !root.entry.picture && !(root.open && root.full)
                Layout.fillWidth: true
                text: root.entry.text
                textFormat: Text.PlainText
                color: root.selected ? Colours.palette.m3onSecondaryContainer : Colours.palette.m3onSurface
                wrapMode: Text.Wrap
                maximumLineCount: 3
                elide: Text.ElideRight
            }

            Flickable {
                id: all

                visible: root.open && root.full !== ""
                Layout.fillWidth: true
                Layout.preferredHeight: Math.min(root.most, contentHeight)
                contentHeight: allText.implicitHeight
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                interactive: contentHeight > height

                StyledScrollBar.vertical: StyledScrollBar {
                    flickable: all
                }

                StyledText {
                    id: allText

                    Accessible.ignored: true
                    width: all.width - Tokens.padding.small
                    text: root.open ? root.full : ""
                    textFormat: Text.PlainText
                    color: root.selected ? Colours.palette.m3onSecondaryContainer : Colours.palette.m3onSurface
                    wrapMode: Text.Wrap
                }
            }

            Loader {
                Layout.fillWidth: true
                Layout.preferredHeight: root.open ? root.most : 110
                active: root.entry.picture
                visible: active

                sourceComponent: ClipPicture {
                    entry: root.entry.id
                    sourceSize.height: root.open ? 1200 : 320
                }
            }

            IconButton {
                Layout.alignment: Qt.AlignTop
                icon: root.open ? "unfold_less" : "unfold_more"
                tooltip: root.open ? qsTr("Show less (F7)") : qsTr("Show everything (F7)")
                type: IconButton.Text
                onClicked: root.toggle()
            }

            IconButton {
                Layout.alignment: Qt.AlignTop
                icon: "keep"
                tooltip: root.entry.pinned ? qsTr("Unpin (Ctrl+P)") : qsTr("Pin: stays at the top (Ctrl+P)")
                type: IconButton.Text
                isToggle: true
                checked: root.entry.pinned
                onClicked: root.pin()
            }

            IconButton {
                Layout.alignment: Qt.AlignTop
                icon: "delete"
                tooltip: qsTr("Delete")
                type: IconButton.Text
                onClicked: root.remove()
            }
        }

        Flow {
            visible: root.open && !root.editing
            Layout.fillWidth: true
            spacing: Tokens.spacing.extraSmall

            TextButton {
                visible: !root.entry.picture
                type: TextButton.Text
                text: qsTr("Edit (F2)")
                onClicked: root.edit()
            }

            TextButton {
                type: TextButton.Text
                text: qsTr("Only copy")
                onClicked: root.copied()
            }

            TextButton {
                visible: /^https?:\/\/\S+$/.test(root.full.trim())
                type: TextButton.Text
                text: qsTr("Open the link")
                onClicked: {
                    Notifs.openLink(root.full.trim());
                    Clipboard.close();
                }
            }

            StyledText {
                visible: !root.entry.picture && root.full !== ""
                height: parent.children[0].height
                verticalAlignment: Text.AlignVCenter
                text: qsTr("%1 characters").arg(root.full.length)
                color: root.selected ? Colours.palette.m3onSecondaryContainer : Colours.palette.m3onSurfaceVariant
                font: Tokens.font.label.small
            }
        }

        Loader {
            id: editor

            Layout.fillWidth: true
            active: root.editing
            visible: active
            onLoaded: {
                const field = item as ClipEditor;
                field.text = root.full;
                Qt.callLater(() => field?.start());
            }

            sourceComponent: ClipEditor {
                most: root.most
                onSave: root.changed(text)
                onCancel: root.cancelled()
            }
        }
    }
}
