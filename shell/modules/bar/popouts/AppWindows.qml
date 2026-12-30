pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Caelestia.Config
import qs.components
import qs.components.controls
import qs.services
import qs.utils
import qs.modules.launcher.services
import qs.modules.surfaces

// An app of the bar: its windows, one more window, and the pin.
ColumnLayout {
    id: root

    required property PopoverBroker popouts
    readonly property var app: OpenApps.find(OpenApps.selected)
    readonly property var windows: app?.windows ?? []
    readonly property bool pinned: app?.pinned ?? false

    property bool hadApp

    // Its last window was closed
    onAppChanged: {
        if (app)
            hadApp = true;
        else if (hadApp)
            Qt.callLater(() => popouts.close());
    }

    spacing: Tokens.spacing.small
    width: TextSize.wide(Tokens.sizes.bar.appsWidth)

    PopoutHeader {
        Layout.fillWidth: true
        title: OpenApps.nameOf(root.app)
    }

    StyledText {
        Layout.fillWidth: true
        visible: root.windows.length === 0
        text: qsTr("Not open")
        color: Colours.palette.m3onSurfaceVariant
    }

    Repeater {
        model: Math.min(root.windows.length, 8)

        StyledRect {
            id: row

            required property int index
            readonly property var window: root.windows[index] ?? null
            readonly property bool active: window?.address === OpenApps.activeAddress

            Layout.fillWidth: true
            implicitHeight: close.implicitHeight + Tokens.padding.extraSmall * 2
            radius: Tokens.rounding.small
            color: active ? Colours.palette.m3secondaryContainer : "transparent"

            StateLayer {
                accessibleName: row.window?.title ?? ""
                onClicked: OpenApps.focusWindow(row.window.address)
            }

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: Tokens.padding.medium
                anchors.rightMargin: Tokens.padding.extraSmall
                spacing: Tokens.spacing.small

                StyledText {
                    Layout.fillWidth: true
                    Accessible.ignored: true // Said by the row
                    text: row.window?.title || OpenApps.nameOf(root.app)
                    color: row.active ? Colours.palette.m3onSecondaryContainer : Colours.palette.m3onSurface
                    elide: Text.ElideRight
                }

                IconButton {
                    id: close

                    type: IconButton.Text
                    isRound: true
                    icon: "close"
                    tooltip: qsTr("Close window")
                    onClicked: OpenApps.closeWindow(row.window.address)
                }
            }
        }
    }

    RowLayout {
        Layout.topMargin: Tokens.spacing.small
        visible: OpenApps.canPin(root.app)
        spacing: Tokens.spacing.small

        IconTextButton {
            type: IconTextButton.Tonal
            icon: "open_in_new"
            text: root.windows.length > 0 ? qsTr("New window") : qsTr("Open")
            onClicked: Apps.start(OpenApps.entry(root.app.id))
        }

        IconTextButton {
            type: IconTextButton.Tonal
            icon: root.pinned ? "keep_off" : "keep"
            text: root.pinned ? qsTr("Unpin") : qsTr("Pin")
            onClicked: OpenApps.togglePin(root.app.id)
        }
    }

    PopoutSettings {
        popouts: root.popouts
        place: "barApps"
    }
}
