import QtQuick
import QtQuick.Controls
import Caelestia.Config
import qs.components
import qs.components.effects
import qs.services

// A hint above `target` while the pointer rests on it. Buttons have a `tooltip`
// property that creates this on the first hover.
Popup {
    id: root

    required property Item target
    required property bool hovered
    required property string text
    property int delay: 500
    property real maxWidth: Number.POSITIVE_INFINITY

    readonly property bool wanted: hovered && target.visible && text !== ""
    property bool below

    function show(): void {
        // Above, unless the window ends there
        below = target.mapToItem(null, 0, 0).y < implicitHeight + Tokens.spacing.small * 2;
        open();
    }

    onWantedChanged: {
        if (!wanted)
            close();
    }

    parent: target
    x: Math.round((target.width - width) / 2)
    y: below ? target.height + Tokens.spacing.small : -height - Tokens.spacing.small
    margins: Tokens.spacing.small // Keeps it inside the window
    padding: 0
    modal: false
    focus: false
    closePolicy: Popup.NoAutoClose
    background: null

    enter: Transition {
        Anim {
            property: "opacity"
            from: 0
            to: 1
            type: Anim.DefaultEffects
        }
    }

    exit: Transition {
        Anim {
            property: "opacity"
            from: 1
            to: 0
            type: Anim.DefaultEffects
        }
    }

    contentItem: StyledRect {
        implicitWidth: label.width + Tokens.padding.medium * 2
        implicitHeight: label.implicitHeight + Tokens.padding.small * 2
        color: Colours.palette.m3surfaceContainerHighest
        radius: Tokens.rounding.small

        Elevation {
            anchors.fill: parent
            radius: parent.radius
            z: -1
            level: 3
        }

        StyledText {
            id: label

            anchors.centerIn: parent
            width: Math.min(Math.ceil(implicitWidth), root.maxWidth)
            elide: Text.ElideRight
            text: root.text
            color: Colours.palette.m3onSurface
            font: Tokens.font.body.small
        }

        Timer {
            running: root.wanted
            interval: root.delay
            onTriggered: root.show()
        }
    }
}
