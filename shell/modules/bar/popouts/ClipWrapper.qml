pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import qs.components
import qs.modules.bar.popouts // Need to import this module so the Wrapper type is the same as others

Item {
    id: root

    required property ShellScreen screen
    required property real borderThickness
    required property string edge // Of the bar

    readonly property bool horizontal: edge === "top" || edge === "bottom"

    readonly property alias content: content
    property real offsetScale: away || content.hasCurrent ? 0 : 1

    // Not at the bar: detached, or on its way back
    readonly property bool away: edge === "left" ? x > 0 : edge === "right" ? x < parent.width : edge === "top" ? y > 0 : y < parent.height

    // While a popover closes, its anchor (an item inside the bar) can be
    // unloaded before the close animation ends. Mapping a destroyed item yields
    // 0, which used to snap the closing popover to the top of the screen. Keep
    // the last centre observed while it was live.
    property real lastCenter: 0
    readonly property real center: content.hasCurrent ? content.currentCenter : lastCenter
    onCenterChanged: if (content.hasCurrent) root.lastCenter = root.center

    visible: width > 0 && height > 0
    clip: true

    implicitWidth: content.implicitWidth * (horizontal ? 1 : 1 - offsetScale)
    implicitHeight: content.implicitHeight * (horizontal ? 1 - offsetScale : 1)

    // In the middle of what it belongs to, but not past the ends
    function beside(size: real, room: real): real {
        return Math.max(0, Math.min(root.center - borderThickness - size / 2, room - Math.ceil(size)));
    }

    x: {
        if (content.isDetached)
            return (parent.width - content.nonAnimWidth) / 2;
        return horizontal ? beside(content.nonAnimWidth, parent.width) : edge === "right" ? parent.width - width : 0;
    }
    y: {
        if (content.isDetached)
            return (parent.height - content.nonAnimHeight) / 2;
        return !horizontal ? beside(content.nonAnimHeight, parent.height) : edge === "bottom" ? parent.height - height : 0;
    }

    Behavior on offsetScale {
        Anim {}
    }

    // Along the bar it moves only while it is seen
    Behavior on x {
        enabled: !root.horizontal || root.offsetScale < 1

        Anim {
            duration: content.animLength
            easing: content.animCurve
        }
    }

    Behavior on y {
        enabled: root.horizontal || root.offsetScale < 1

        Anim {
            duration: content.animLength
            easing: content.animCurve
        }
    }

    Wrapper {
        id: content

        screen: root.screen
        offsetScale: root.offsetScale

        readonly property real hidden: ((root.horizontal ? implicitHeight : implicitWidth) + 5) * root.offsetScale

        x: root.edge === "left" ? -hidden : root.edge === "right" ? parent.width - width + hidden : (parent.width - width) / 2
        y: root.edge === "top" ? -hidden : root.edge === "bottom" ? parent.height - height + hidden : (parent.height - height) / 2
    }
}
