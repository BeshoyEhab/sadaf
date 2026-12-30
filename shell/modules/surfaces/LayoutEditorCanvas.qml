pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Caelestia.Config
import qs.components
import qs.services
import qs.modules.surfaces
import "LayoutDrop.js" as LayoutDrop

// Drawn over the real bar while widgets are arranged: a ring around each widget, the one that
// is held, its free place, the panel with all widgets and the card of the selected one.
// Every gesture goes to LayoutEditor, which decides and saves.
Item {
    id: root

    anchors.fill: parent
    // Every position is one of the edited screen
    visible: LayoutEditor.active && LayoutEditor.screenName === (QsWindow.window as QsWindow)?.screen?.name
    enabled: visible
    // Above the instance-site `Panels`/`BarWrapper` children of Interactions,
    // which are created after this component's own children.
    z: 10

    // The widgets on the screen in one list, for the rings
    readonly property var items: visible ? [].concat(...LayoutEditor.targets.map(t => t.items)) : []
    property string hovered: ""

    // Smallest box a widget can be grabbed by, and the halo around a normal one. Without it a
    // spacer (0×0) or a separator (a hairline) could not be hit. The ring is exactly this box.
    readonly property int minGrab: 20
    readonly property int grabMargin: 4

    function itemAt(x: real, y: real): var {
        return LayoutDrop.itemAt(LayoutEditor.targets, { x: x, y: y }, minGrab, grabMargin);
    }

    // ── Rings ────────────────────────────────────────────────────────────────
    // By number: new positions move the rings, they do not make them again
    Repeater {
        model: root.items.length

        StyledRect {
            id: ring

            required property int index
            readonly property var item: root.items[index]
            readonly property var box: item ? LayoutDrop.grabRect(item, root.minGrab, root.grabMargin) : ({ x: 0, y: 0, w: 0, h: 0 })
            readonly property bool selected: LayoutEditor.selected !== "" && item?.instance === LayoutEditor.selected
            readonly property bool hovered: root.hovered !== "" && item?.instance === root.hovered

            visible: !LayoutEditor.dragging
            x: box.x
            y: box.y
            width: box.w
            height: box.h
            radius: Tokens.rounding.medium
            color: Qt.alpha(Colours.palette.m3primary, selected ? 0.2 : hovered ? 0.12 : 0)
            border.width: selected ? 2 : 1
            border.color: Qt.alpha(Colours.palette.m3primary, selected || hovered ? 1 : 0.35)
        }
    }

    // ── Mouse ────────────────────────────────────────────────────────────────
    MouseArea {
        id: canvasArea

        anchors.fill: parent
        hoverEnabled: true
        cursorShape: LayoutEditor.dragging ? Qt.ClosedHandCursor : root.hovered ? Qt.OpenHandCursor : Qt.ArrowCursor

        onPressed: mouse => {
            keyScope.forceActiveFocus(); // Back from the number in the card
            const hit = root.itemAt(mouse.x, mouse.y);
            if (hit)
                LayoutEditor.beginDrag({ instance: hit.instance }, Qt.point(mouse.x, mouse.y));
            else
                LayoutEditor.selected = "";
        }
        onPositionChanged: mouse => {
            root.hovered = LayoutEditor.held ? "" : root.itemAt(mouse.x, mouse.y)?.instance ?? "";
            LayoutEditor.updateDrag(Qt.point(mouse.x, mouse.y));
        }
        onReleased: LayoutEditor.endDrag()
        onCanceled: LayoutEditor.cancelDrag()
        onExited: root.hovered = ""
    }

    LayoutEditorPanel {
        canvas: root
    }

    LayoutWidgetCard {}

    // ── The free place ───────────────────────────────────────────────────────
    StyledRect {
        readonly property var slot: LayoutEditor.slot
        property var last: ({ x: 0, y: 0, w: 0, h: 0 }) // To fade out where it was

        onSlotChanged: {
            if (slot)
                last = slot;
        }

        visible: opacity > 0
        opacity: LayoutEditor.dragging && slot ? 1 : 0
        x: last.x
        y: last.y
        width: last.w
        height: last.h
        radius: Tokens.rounding.medium
        color: Qt.alpha(Colours.palette.m3primary, 0.15)
        border.width: 1
        border.color: Qt.alpha(Colours.palette.m3primary, 0.6)
    }

    // ── What is held ─────────────────────────────────────────────────────────
    Item {
        id: picture

        readonly property var held: LayoutEditor.dragging ? LayoutEditor.held : null
        readonly property bool removing: LayoutEditor.action.kind === "remove"

        visible: held !== null
        x: LayoutEditor.heldX
        y: LayoutEditor.heldY
        width: held?.w ?? 0
        height: held?.h ?? 0
        opacity: removing ? 0.5 : 1

        Behavior on x {
            enabled: LayoutEditor.settling

            Anim {
                duration: LayoutEditor.settleTime
            }
        }

        Behavior on y {
            enabled: LayoutEditor.settling

            Anim {
                duration: LayoutEditor.settleTime
            }
        }

        Behavior on opacity {
            Anim {
                type: Anim.DefaultEffects
            }
        }

        // The widget itself, still running. Out of the bar it needs a ground of its own.
        StyledRect {
            anchors.fill: parent
            anchors.margins: -root.grabMargin
            visible: picture.held?.pictured ?? false
            radius: Tokens.rounding.medium
            color: Colours.palette.m3surfaceContainerHighest
            border.width: 2
            border.color: picture.removing ? Colours.palette.m3error : Colours.palette.m3primary

            ShaderEffectSource {
                anchors.fill: parent
                anchors.margins: root.grabMargin
                sourceItem: picture.held?.pictured ? picture.held.frame : null
                hideSource: true
            }
        }

        // One from the panel, or one whose picture cannot be shown here. A window that is only
        // moved follows the mouse itself.
        LayoutChip {
            anchors.centerIn: parent
            visible: picture.held !== null && !picture.held.pictured && LayoutEditor.action.kind !== "place"
            meta: picture.held && !picture.held.pictured ? LayoutEditor.metaOf(picture.held.type) : null
            lifted: true
        }
    }

    // ── Problems ─────────────────────────────────────────────────────────────
    StyledRect {
        visible: LayoutEditor.messageVisible
        anchors.horizontalCenter: parent.horizontalCenter
        y: Tokens.padding.extraLarge * 3 // Clear of a bar at the top
        implicitWidth: bannerLabel.implicitWidth + Tokens.padding.large * 2
        implicitHeight: bannerLabel.implicitHeight + Tokens.padding.medium * 2
        radius: Tokens.rounding.full
        color: Colours.palette.m3errorContainer

        StyledText {
            id: bannerLabel

            anchors.centerIn: parent
            text: LayoutEditor.message
            color: Colours.palette.m3onErrorContainer
        }
    }

    // ── Keys ─────────────────────────────────────────────────────────────────
    FocusScope {
        id: keyScope

        focus: root.visible

        // The dock is a layer surface with OnDemand keyboard focus: an item
        // must take active focus for the compositor to hand the keys over.
        Connections {
            target: LayoutEditor

            function onEntered() {
                keyScope.forceActiveFocus();
            }
        }

        Keys.onPressed: event => {
            const step = event.key === Qt.Key_Left || event.key === Qt.Key_Up ? -1 : event.key === Qt.Key_Right || event.key === Qt.Key_Down ? 1 : 0;
            event.accepted = true;
            if (event.key === Qt.Key_Escape) {
                if (LayoutEditor.held)
                    LayoutEditor.cancelDrag();
                else if (LayoutEditor.selected)
                    LayoutEditor.selected = "";
                else
                    LayoutEditor.leave();
            } else if (LayoutEditor.held) {
                return;
            } else if (event.key === Qt.Key_Z && event.modifiers & Qt.ControlModifier) {
                if (event.modifiers & Qt.ShiftModifier)
                    LayoutEditor.redo();
                else
                    LayoutEditor.undo();
            } else if (event.key === Qt.Key_Tab || event.key === Qt.Key_Backtab) {
                LayoutEditor.selectNext(event.key === Qt.Key_Tab ? 1 : -1);
            } else if (step && LayoutEditor.selectedWindow) {
                const by = step * (event.modifiers & Qt.ShiftModifier ? 1 : 10);
                const across = event.key === Qt.Key_Left || event.key === Qt.Key_Right;
                LayoutEditor.nudge(across ? by : 0, across ? 0 : by);
            } else if (step && LayoutEditor.selected) {
                LayoutEditor.moveSelected(step);
            } else if (step) {
                LayoutEditor.selectNext(step);
            } else if (event.key === Qt.Key_Delete || event.key === Qt.Key_Backspace) {
                LayoutEditor.removeSelected();
            } else {
                event.accepted = false;
            }
        }
    }
}
