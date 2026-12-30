import QtQuick
import QtQuick.Layouts
import Caelestia.Config
import qs.components
import qs.components.controls
import qs.services

// The settings of the focus timer under its row; the page in Settings has the same ones.
ColumnLayout {
    id: root

    readonly property var lengths: [
        {
            key: "work",
            label: qsTr("Work, minutes"),
            min: 1,
            max: 180
        },
        {
            key: "shortBreak",
            label: qsTr("Short break, minutes"),
            min: 1,
            max: 60
        },
        {
            key: "longBreak",
            label: qsTr("Long break, minutes"),
            min: 1,
            max: 120
        },
        {
            key: "rounds",
            label: qsTr("Rounds before a long break"),
            min: 2,
            max: 12
        }
    ]
    readonly property var switches: [
        {
            key: "silence",
            label: qsTr("Silence notifications")
        },
        {
            key: "sound",
            label: qsTr("Sound at the end")
        },
        {
            key: "auto",
            label: qsTr("Continue by itself")
        }
    ]

    spacing: Tokens.spacing.small

    Repeater {
        model: root.lengths.length

        RowLayout {
            id: length

            required property int index
            readonly property var option: root.lengths[index]

            Layout.fillWidth: true
            spacing: Tokens.spacing.small

            StyledText {
                Accessible.ignored: true
                Layout.fillWidth: true
                text: length.option.label
                font: Tokens.font.body.small
                wrapMode: Text.WordWrap
            }

            CustomSpinBox {
                accessibleName: length.option.label
                value: FocusTimer.settings[length.option.key]
                min: length.option.min
                max: length.option.max
                onValueModified: value => {
                    FocusTimer.set(length.option.key, value);
                    // It writes its value itself, which ends the binding
                    this.value = Qt.binding(() => FocusTimer.settings[length.option.key]);
                }
            }
        }
    }

    Repeater {
        model: root.switches.length

        RowLayout {
            id: option

            required property int index
            readonly property var choice: root.switches[index]

            Layout.fillWidth: true
            spacing: Tokens.spacing.small

            StyledText {
                Accessible.ignored: true
                Layout.fillWidth: true
                text: option.choice.label
                font: Tokens.font.body.small
                wrapMode: Text.WordWrap
            }

            StyledSwitch {
                Accessible.name: option.choice.label
                checked: FocusTimer.settings[option.choice.key]
                onToggled: {
                    FocusTimer.set(option.choice.key, checked);
                    checked = Qt.binding(() => FocusTimer.settings[option.choice.key]);
                }
            }
        }
    }
}
