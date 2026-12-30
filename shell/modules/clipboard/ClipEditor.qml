import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Caelestia.Config
import qs.components
import qs.components.controls
import qs.services

// Changes an entry where it stands, or writes a new one
ColumnLayout {
    id: root

    property alias text: area.text
    property real most: 300 // Height; more text scrolls

    signal save
    signal cancel

    function start(): void {
        area.forceActiveFocus();
        area.cursorPosition = area.length;
    }

    spacing: Tokens.spacing.small

    StyledRect {
        Layout.fillWidth: true
        implicitHeight: Math.max(80, Math.min(root.most, area.implicitHeight))
        radius: Tokens.rounding.small
        color: Colours.palette.m3surfaceContainerLowest
        border.width: 2
        border.color: Colours.palette.m3primary

        ScrollView {
            anchors.fill: parent
            anchors.margins: 2

            TextArea {
                id: area

                Accessible.name: qsTr("Text of the entry")
                textFormat: TextEdit.PlainText
                wrapMode: TextEdit.Wrap
                selectByMouse: true
                color: Colours.palette.m3onSurface
                selectionColor: Colours.palette.m3primary
                selectedTextColor: Colours.palette.m3onPrimary
                font: Tokens.font.body.small
                background: null

                Keys.onPressed: event => {
                    const enter = event.key === Qt.Key_Return || event.key === Qt.Key_Enter;
                    event.accepted = true;
                    if (event.key === Qt.Key_Escape)
                        root.cancel();
                    else if (event.key === Qt.Key_F2 || (enter && (event.modifiers & Qt.ControlModifier)))
                        root.save();
                    else
                        event.accepted = false;
                }
            }
        }
    }

    RowLayout {
        Layout.alignment: Qt.AlignRight
        spacing: Tokens.spacing.small

        TextButton {
            type: TextButton.Text
            text: qsTr("Cancel")
            onClicked: root.cancel()
        }

        TextButton {
            text: qsTr("Save (Ctrl+Enter)")
            onClicked: root.save()
        }
    }
}
