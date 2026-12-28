pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Caelestia.Components
import Caelestia.Config
import qs.components
import qs.components.controls
import qs.services

// The app's own buttons and the ones NotifRules.js adds
ButtonRow {
    id: root

    required property NotifData notif
    property bool showCopy // Also offer to copy the whole message
    readonly property var entries: notif?.buttons ?? []
    readonly property bool canCopy: showCopy && (notif?.bodyText ?? "") !== ""

    signal finished

    function labelFor(button: var): string {
        switch (button.kind) {
        case "code":
            return qsTr("Copy %1").arg(button.value);
        case "meeting":
            return qsTr("Join meeting");
        case "folder":
            return qsTr("Show in folder");
        case "link":
            return qsTr("Open link");
        default:
            return button.text;
        }
    }

    visible: entries.length > 0 || canCopy
    spacing: Tokens.spacing.extraSmall

    Repeater {
        model: root.entries.length

        TextButton {
            id: button

            required property int index
            readonly property var entry: root.entries[index] ?? null
            readonly property bool main: entry !== null && entry.kind !== "action"

            isRound: true
            shapeMorph: true
            fillWidth: true
            inactiveColour: main ? Colours.palette.m3primary : Colours.palette.m3secondaryContainer
            inactiveOnColour: main ? Colours.palette.m3onPrimary : Colours.palette.m3onSecondaryContainer
            text: copied.running ? qsTr("Copied") : entry ? root.labelFor(entry) : ""
            onClicked: {
                if (!entry)
                    return;
                if (entry.kind === "code")
                    copied.restart();
                if (Notifs.press(root.notif, entry))
                    root.finished();
            }

            label.horizontalAlignment: Text.AlignHCenter
            label.anchors.left: left
            label.anchors.right: right
            label.anchors.verticalCenter: verticalCenter
            label.anchors.centerIn: undefined
            label.anchors.margins: Tokens.padding.medium
            label.elide: Text.ElideRight

            Timer {
                id: copied

                interval: 2000
            }
        }
    }

    IconButton {
        visible: root.canCopy
        isRound: true
        shapeMorph: true
        inactiveColour: Colours.layer(Colours.palette.m3surfaceContainerHighest, 2)
        inactiveOnColour: Colours.palette.m3onSurfaceVariant
        icon: copyTimer.running ? "inventory" : "content_copy"
        tooltip: copyTimer.running ? qsTr("Copied") : qsTr("Copy text")
        padding: Tokens.padding.extraSmall
        label.animate: true
        onClicked: {
            Quickshell.clipboardText = root.notif.bodyText;
            copyTimer.restart();
        }

        Timer {
            id: copyTimer

            interval: 3000
        }
    }
}
