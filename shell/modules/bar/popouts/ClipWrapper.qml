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
    readonly property bool away: detachment > 0
    // 0 at the bar, 1 in the middle of the screen. Only this moves away from the bar: with an
    // animation of its own, the position would lag behind the size and leave a gap.
    property real detachment: content.isDetached ? 1 : 0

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

    // `at` the bar, or on the way to the middle
    function across(at: real, size: real, room: real): real {
        return at + ((room - size) / 2 - at) * detachment;
    }

    x: {
        if (!horizontal)
            return across(edge === "right" ? parent.width - width : 0, content.nonAnimWidth, parent.width);
        return content.isDetached ? (parent.width - content.nonAnimWidth) / 2 : beside(content.nonAnimWidth, parent.width);
    }
    y: {
        if (horizontal)
            return across(edge === "bottom" ? parent.height - height : 0, content.nonAnimHeight, parent.height);
        return content.isDetached ? (parent.height - content.nonAnimHeight) / 2 : beside(content.nonAnimHeight, parent.height);
    }

    Behavior on detachment {
        Anim {
            duration: content.animLength
            easing: content.animCurve
        }
    }

    Behavior on offsetScale {
        Anim {}
    }

    // Along the bar it moves only while it is seen
    Behavior on x {
        enabled: root.horizontal && root.offsetScale < 1

        Anim {
            duration: content.animLength
            easing: content.animCurve
        }
    }

    Behavior on y {
        enabled: !root.horizontal && root.offsetScale < 1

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
