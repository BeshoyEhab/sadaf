pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtQuick.Window
import Caelestia.Config
import qs.components
import qs.components.controls
import qs.services

// Two tabs, the clipboard history and the emojis. Only the one that is seen exists.
FocusScope {
    id: root

    readonly property bool keyboardNav: true // See KeyboardArea.js
    readonly property bool windowActive: Window.active
    property bool wasActive

    focus: true

    onWindowActiveChanged: {
        if (windowActive)
            wasActive = true;
        else if (wasActive && !(tab.item as ClipsTab)?.busy)
            Clipboard.close();
    }

    Keys.onPressed: event => {
        if (!(event.modifiers & Qt.ControlModifier) || (event.key !== Qt.Key_Tab && event.key !== Qt.Key_Backtab))
            return;
        event.accepted = true;
        Clipboard.show(Clipboard.tab === "clips" ? "emojis" : "clips");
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
            spacing: Tokens.spacing.extraSmall
            uniformCellSizes: true

            TextButton {
                Layout.fillWidth: true
                type: Clipboard.tab === "clips" ? TextButton.Tonal : TextButton.Text
                isRound: true
                text: qsTr("Clipboard")
                onClicked: Clipboard.show("clips")
            }

            TextButton {
                Layout.fillWidth: true
                type: Clipboard.tab === "emojis" ? TextButton.Tonal : TextButton.Text
                isRound: true
                text: qsTr("Emojis")
                onClicked: Clipboard.show("emojis")
            }
        }

        Loader {
            id: tab

            Layout.fillWidth: true
            Layout.fillHeight: true
            focus: true
            sourceComponent: Clipboard.tab === "emojis" ? emojis : clips
            onLoaded: (item as FocusScope)?.forceActiveFocus()
        }
    }

    Component {
        id: clips

        ClipsTab {}
    }

    Component {
        id: emojis

        EmojisTab {}
    }
}
