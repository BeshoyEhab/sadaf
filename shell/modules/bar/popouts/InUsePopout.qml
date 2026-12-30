import QtQuick
import QtQuick.Layouts
import Caelestia.Config
import qs.components
import qs.services
import qs.utils
import qs.modules.surfaces

// Which apps use the microphone, the camera or the screen
ColumnLayout {
    id: root

    required property PopoverBroker popouts
    readonly property var shown: InUse.all.filter(u => u.apps.length > 0 || u.own)

    width: TextSize.wide(Tokens.sizes.bar.batteryWidth)
    spacing: Tokens.spacing.medium

    PopoutHeader {
        Layout.fillWidth: true
        title: qsTr("In use now")
    }

    StyledText {
        visible: root.shown.length === 0
        text: qsTr("Nothing any more")
        color: Colours.palette.m3onSurfaceVariant
    }

    Repeater {
        model: root.shown.length

        RowLayout {
            id: row

            required property int index
            readonly property var use: root.shown[index]

            Layout.fillWidth: true
            spacing: Tokens.spacing.medium

            MaterialIcon {
                Layout.alignment: Qt.AlignTop
                text: InUse.iconOf(row.use?.kind ?? "")
                color: Colours.palette.m3primary
                fill: 1
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 0

                StyledText {
                    text: InUse.labelOf(row.use?.kind ?? "")
                }

                StyledText {
                    Layout.fillWidth: true
                    text: [...(row.use?.apps ?? []), ...(row.use?.own ? [qsTr("Sadaf, for the visualiser")] : [])].join("\n")
                    textFormat: Text.PlainText
                    color: Colours.palette.m3onSurfaceVariant
                    wrapMode: Text.Wrap
                }
            }
        }
    }

    PopoutSettings {
        Layout.fillWidth: true
        popouts: root.popouts
        place: "barIcons"
    }
}
