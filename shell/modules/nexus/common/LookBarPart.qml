pragma ComponentBehavior: Bound

import QtQuick
import Caelestia.Config
import qs.components
import qs.services

// The widgets of one part of the taskbar as simple shapes, for LookPicture
Grid {
    id: root

    required property bool side
    required property real unit
    required property list<string> widgets
    readonly property var lengths: ({
            workspaces: 14,
            activeWindow: 10,
            apps: 16,
            clock: 6,
            statusIcons: 7,
            tray: 5,
            resources: 8,
            media: 9
        })

    columns: side ? 1 : -1
    rows: side ? -1 : 1
    spacing: unit * 1.5

    Repeater {
        model: root.widgets.length

        StyledRect {
            required property int index
            readonly property string name: root.widgets[index] ?? ""
            readonly property real length: root.unit * (root.lengths[name] ?? 3)

            width: root.side ? root.unit * 3 : length
            height: root.side ? length : root.unit * 3
            radius: Tokens.rounding.full
            color: name === "workspaces" || name === "logo" ? Colours.palette.m3primary : name === "apps" ? Colours.palette.m3tertiary : name === "power" ? Colours.palette.m3error : Colours.palette.m3onSurfaceVariant
        }
    }
}
