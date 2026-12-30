pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Caelestia.Config
import qs.components
import qs.services

RowLayout {
    id: root

    property real value
    property real max: Infinity
    property real min: -Infinity
    property real step: 1
    property alias repeatRate: timer.interval

    property bool isEditing: false
    property string accessibleName
    property string displayText: root.value.toString()

    signal valueModified(value: real)

    function stepBy(steps: int): void {
        // Round to avoid floating point precision errors
        const scale = root.step < 1 ? 10 ** Math.max(1, Math.ceil(-Math.log10(root.step))) : 1;
        const newValue = Math.round(Math.max(root.min, Math.min(root.max, root.value + steps * root.step)) * scale) / scale;
        root.value = newValue;
        root.displayText = newValue.toString();
        root.valueModified(newValue);
        if (textField.activeFocus)
            textField.text = root.displayText;
    }

    spacing: Tokens.spacing.small

    onValueChanged: {
        if (!root.isEditing) {
            root.displayText = root.value.toString();
        }
    }

    StyledTextField {
        id: textField

        Accessible.name: root.accessibleName

        Keys.onUpPressed: root.stepBy(1)
        Keys.onDownPressed: root.stepBy(-1)

        inputMethodHints: Qt.ImhFormattedNumbersOnly
        selectByMouse: true
        text: root.isEditing ? text : root.displayText
        validator: DoubleValidator {
            bottom: root.min
            top: root.max
            decimals: root.step < 1 ? Math.max(1, Math.ceil(-Math.log10(root.step))) : 0
        }
        onActiveFocusChanged: {
            if (activeFocus) {
                root.isEditing = true;
                Qt.callLater(selectAll);
            } else {
                root.isEditing = false;
                root.displayText = root.value.toString();
            }
        }
        onAccepted: {
            const numValue = parseFloat(text);
            if (!isNaN(numValue)) {
                const clampedValue = Math.max(root.min, Math.min(root.max, numValue));
                root.value = clampedValue;
                root.displayText = clampedValue.toString();
                root.valueModified(clampedValue);
            } else {
                text = root.displayText;
            }
            root.isEditing = false;
        }
        onEditingFinished: {
            if (text !== root.displayText) {
                const numValue = parseFloat(text);
                if (!isNaN(numValue)) {
                    const clampedValue = Math.max(root.min, Math.min(root.max, numValue));
                    root.value = clampedValue;
                    root.displayText = clampedValue.toString();
                    root.valueModified(clampedValue);
                } else {
                    text = root.displayText;
                }
            }
            root.isEditing = false;
        }

        padding: Tokens.padding.extraSmall
        leftPadding: Tokens.padding.medium
        rightPadding: Tokens.padding.medium

        background: StyledRect {
            implicitWidth: 100
            radius: Tokens.rounding.medium
            color: Colours.tPalette.m3surfaceContainerHigh
            border.width: textField.activeFocus ? 2 : 0
            border.color: Colours.palette.m3primary
        }
    }

    StyledRect {
        radius: Tokens.rounding.medium
        color: Colours.palette.m3secondaryContainer

        implicitWidth: implicitHeight
        implicitHeight: upIcon.implicitHeight + Tokens.padding.small

        StateLayer {
            id: upState

            color: Colours.palette.m3onSecondaryContainer

            onPressAndHold: timer.start()
            onReleased: timer.stop()

            accessibleName: qsTr("Increase")
            tabStop: false // The arrow keys do this in the field
            onClicked: root.stepBy(1)
        }

        MaterialIcon {
            id: upIcon

            anchors.centerIn: parent
            text: "keyboard_arrow_up"
            color: Colours.palette.m3onSecondaryContainer
        }
    }

    StyledRect {
        radius: Tokens.rounding.medium
        color: Colours.palette.m3secondaryContainer

        implicitWidth: implicitHeight
        implicitHeight: downIcon.implicitHeight + Tokens.padding.small

        StateLayer {
            id: downState

            accessibleName: qsTr("Decrease")
            tabStop: false // The arrow keys do this in the field
            onClicked: root.stepBy(-1)

            color: Colours.palette.m3onSecondaryContainer

            onPressAndHold: timer.start()
            onReleased: timer.stop()
        }

        MaterialIcon {
            id: downIcon

            anchors.centerIn: parent
            text: "keyboard_arrow_down"
            color: Colours.palette.m3onSecondaryContainer
        }
    }

    Timer {
        id: timer

        interval: 100
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            if (upState.pressed)
                upState.clicked();
            else if (downState.pressed)
                downState.clicked();
        }
    }
}
