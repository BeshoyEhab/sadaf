pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Shapes
import Quickshell
import Caelestia.Config
import qs.components
import qs.components.controls
import qs.services
import qs.modules.surfaces
import qs.modules.widgets
import "LayoutDrop.js" as LayoutDrop

// The editor's chrome: a dashed outline over every hosting surface, a solid
// outline around every widget, a palette of widgets to drag out, a trash, a
// drag ghost and the inline error banner.
//
// Pure rendering over LayoutEditor state. Every gesture is forwarded to the
// editor (beginDrag/updateDrag/endDrag/cancelDrag), which owns resolution and
// the single commit path; the canvas never mutates the layout itself.
Item {
    id: root

    anchors.fill: parent
    // Every position is one of the edited screen
    visible: LayoutEditor.active && LayoutEditor.screenName === (QsWindow.window as QsWindow)?.screen?.name
    enabled: visible
    // Above the instance-site `Panels`/`BarWrapper` children of Interactions,
    // which are created after this component's own children.
    z: 10

    readonly property var palette: LayoutEditor.paletteRect
    readonly property var trash: LayoutEditor.trashRect
    readonly property var action: LayoutEditor.dragAction
    readonly property bool removing: action !== null && action.kind === "remove"
    readonly property bool hovering: hoverItem !== null
    property var hoverItem: null

    // The surface a drag would drop into, so the action is visible before the
    // pointer is released. A create-panel/create-window has no placed target.
    readonly property var dropTarget: {
        const a = LayoutEditor.dragAction;
        if (!a || !a.target)
            return null;
        const targets = LayoutEditor.targets || [];
        for (var i = 0; i < targets.length; i++) {
            const t = targets[i];
            if (t.surfaceId === a.target.surfaceId && (t.region || "") === (a.target.region || ""))
                return t;
        }
        return null;
    }

    function nameFor(type: string): string {
        const widgets = LayoutEditor.paletteWidgets || [];
        for (var i = 0; i < widgets.length; i++) {
            if (widgets[i].id === type)
                return widgets[i].name || type;
        }
        return type || qsTr("Widget");
    }

    function regionLabel(region: string, horizontal: bool): string {
        switch (region) {
        case "start":
            return horizontal ? qsTr("Left") : qsTr("Top");
        case "center":
            return qsTr("Middle");
        case "end":
            return horizontal ? qsTr("Right") : qsTr("Bottom");
        }
        return region;
    }

    function dragName(): string {
        if (LayoutEditor.drag.ref)
            return root.nameFor(LayoutEditor.drag.ref.type);
        return root.nameFor(LayoutEditor.drag.type);
    }

    // Topmost widget under the pointer, by the grab box each one draws. The
    // small widgets the palette can add (a 0×0 spacer, a hairline separator)
    // would otherwise have no hit area at all and could never be dragged to
    // the trash. The geometry lives in LayoutDrop so it stays node-testable.
    function itemAt(x: real, y: real): var {
        return LayoutDrop.itemAt(LayoutEditor.targets, { x: x, y: y }, root.minGrab, root.grabMargin);
    }

    // Smallest box a widget can be grabbed by, and the halo around a normal
    // one. The visible box below is exactly this grab box.
    readonly property int minGrab: 20
    readonly property int grabMargin: 4

    function grabRect(r: var): var {
        return LayoutDrop.grabRect(r, root.minGrab, root.grabMargin);
    }

    // ── Outlines ─────────────────────────────────────────────────────────────
    Repeater {
        model: ScriptModel {
            values: LayoutEditor.targets
        }

        delegate: Item {
            id: outline

            required property var modelData
            readonly property var target: modelData

            x: target.x
            y: target.y
            width: target.w
            height: target.h

            Shape {
                anchors.fill: parent

                ShapePath {
                    strokeColor: Qt.alpha(Colours.palette.m3primary, 0.7)
                    strokeWidth: 1
                    strokeStyle: ShapePath.DashLine
                    dashPattern: [4, 4]
                    fillColor: "transparent"
                    startX: 0
                    startY: 0
                    PathLine { x: outline.width; y: 0 }
                    PathLine { x: outline.width; y: outline.height }
                    PathLine { x: 0; y: outline.height }
                    PathLine { x: 0; y: 0 }
                }
            }

            Repeater {
                model: ScriptModel {
                    values: outline.target.items || []
                }

                delegate: Rectangle {
                    id: itemBox

                    required property var modelData
                    readonly property var box: root.grabRect(modelData)

                    // Items carry screen coordinates; the outline is local. The
                    // box is the same one itemAt tests, so the visible handle
                    // and the grabbable area always match.
                    x: itemBox.box.x - outline.x
                    y: itemBox.box.y - outline.y
                    width: itemBox.box.w
                    height: itemBox.box.h
                    radius: Tokens.rounding.small
                    color: "transparent"
                    border.width: 1
                    border.color: Qt.alpha(Colours.palette.m3primary, 0.9)
                }
            }

            // Beside the region, where there is room: inside it, the name was
            // cut off and covered the first widget.
            StyledRect {
                id: regionTag

                readonly property bool horizontal: outline.target.orientation === "horizontal"
                readonly property real gap: Tokens.spacing.medium

                visible: regionName.text.length > 0
                x: horizontal ? 0 : outline.target.x < root.width / 2 ? outline.width + gap : -width - gap
                y: !horizontal ? 0 : outline.target.y < root.height / 2 ? outline.height + gap : -height - gap
                width: regionName.implicitWidth + Tokens.padding.medium * 2
                height: regionName.implicitHeight + Tokens.padding.extraSmall * 2
                radius: Tokens.rounding.full
                color: Colours.palette.m3primaryContainer

                StyledText {
                    id: regionName

                    anchors.centerIn: parent
                    text: root.regionLabel(outline.target.region || "", regionTag.horizontal)
                    font: Tokens.font.label.medium
                    color: Colours.palette.m3onPrimaryContainer
                }
            }
        }
    }

    // Drop target highlight, under the pointer layer so it never eats clicks.
    Rectangle {
        visible: root.dropTarget !== null
        x: root.dropTarget ? root.dropTarget.x : 0
        y: root.dropTarget ? root.dropTarget.y : 0
        width: root.dropTarget ? root.dropTarget.w : 0
        height: root.dropTarget ? root.dropTarget.h : 0
        radius: Tokens.rounding.medium
        color: Qt.alpha(Colours.palette.m3primary, 0.12)
        border.width: 2
        border.color: Qt.alpha(Colours.palette.m3primary, 0.8)
    }

    // Live placement: the dock has already reflowed the dragged widget into
    // the slot it would occupy, so this only rings that widget. `dragSlot` is
    // its live rect, so the ring follows the reflow exactly instead of
    // predicting geometry separately.
    Item {
        id: placement

        readonly property var slot: LayoutEditor.dragSlot

        visible: LayoutEditor.drag.active && slot !== null
        x: slot ? slot.x - 3 : 0
        y: slot ? slot.y - 3 : 0
        width: slot ? slot.w + 6 : 0
        height: slot ? slot.h + 6 : 0

        StyledRect {
            anchors.fill: parent
            radius: Tokens.rounding.medium
            color: Qt.alpha(Colours.palette.m3primary, 0.12)
            border.width: 2
            border.color: Colours.palette.m3primary
        }
    }

    // ── Pointer ──────────────────────────────────────────────────────────────
    // Covers the whole screen under the palette and trash cards. A press on a
    // widget starts a move; a press on empty desktop does nothing.
    MouseArea {
        id: canvasArea

        anchors.fill: parent
        acceptedButtons: Qt.LeftButton
        hoverEnabled: true
        cursorShape: LayoutEditor.drag.active ? Qt.ClosedHandCursor : (root.hovering ? Qt.OpenHandCursor : Qt.ArrowCursor)

        onPressed: mouse => {
            const hit = root.itemAt(mouse.x, mouse.y);
            if (!hit)
                LayoutEditor.selected = "";
            else
                LayoutEditor.beginDrag({ source: "target", instance: hit.instance, pointer: Qt.point(mouse.x, mouse.y) });
        }
        onPositionChanged: mouse => {
            root.hoverItem = LayoutEditor.drag.active ? null : root.itemAt(mouse.x, mouse.y);
            LayoutEditor.updateDrag(Qt.point(mouse.x, mouse.y));
        }
        onReleased: LayoutEditor.endDrag()
    }

    // ── Palette ──────────────────────────────────────────────────────────────
    ClipRect {
        id: paletteCard

        x: root.palette.x
        y: root.palette.y
        width: root.palette.w
        height: root.palette.h
        radius: Tokens.rounding.large
        color: Colours.tPalette.m3surfaceContainer

        // A wrapping grid, so every widget is visible at once. The horizontal
        // ListView this replaces clipped the tail of the palette with no
        // scrollbar, and a flickable list also stole the chip drag.
        Flow {
            anchors.fill: parent
            anchors.margins: Tokens.padding.medium
            spacing: Tokens.spacing.small

            Repeater {
                model: ScriptModel {
                    values: LayoutEditor.paletteWidgets
                }

                delegate: Rectangle {
                    id: chip

                    required property var modelData
                    readonly property var meta: modelData

                    width: LayoutEditor.paletteChipWidth
                    height: LayoutEditor.paletteChipHeight
                    radius: Tokens.rounding.medium
                    color: chipArea.containsMouse || (LayoutEditor.drag.active && LayoutEditor.drag.type === chip.meta.id) ? Qt.alpha(Colours.palette.m3primary, 0.18) : "transparent"

                    Column {
                        anchors.centerIn: parent
                        spacing: Tokens.spacing.extraSmall

                        MaterialIcon {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: chip.meta.icon || "widgets"
                            color: Colours.palette.m3onSurface
                            fontStyle: Tokens.font.icon.medium
                        }

                        StyledText {
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: chip.width - Tokens.padding.extraSmall * 2
                            horizontalAlignment: Text.AlignHCenter
                            fontSizeMode: Text.HorizontalFit
                            minimumPointSize: font.pointSize * 0.8
                            elide: Text.ElideRight
                            text: chip.meta.name || chip.meta.id
                            color: Colours.palette.m3onSurfaceVariant
                            font: Tokens.font.label.small
                        }
                    }

                    MouseArea {
                        id: chipArea

                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.OpenHandCursor

                        onPressed: mouse => LayoutEditor.beginDrag({
                            source: "palette",
                            type: chip.meta.id,
                            pointer: chipArea.mapToItem(root, mouse.x, mouse.y)
                        })
                        onPositionChanged: mouse => LayoutEditor.updateDrag(chipArea.mapToItem(root, mouse.x, mouse.y))
                        onReleased: LayoutEditor.endDrag()
                    }
                }
            }
        }
    }

    // ── Trash ────────────────────────────────────────────────────────────────
    Item {
        id: trashCard

        x: root.trash.x
        y: root.trash.y
        width: root.trash.w
        height: root.trash.h

        StyledRect {
            anchors.fill: parent
            radius: width / 2
            color: root.removing ? Qt.alpha(Colours.palette.m3error, 0.35) : Qt.alpha(Colours.tPalette.m3surfaceContainerHighest, 0.9)
            border.width: root.removing ? 2 : 1
            border.color: root.removing ? Colours.palette.m3error : Qt.alpha(Colours.palette.m3outline, 0.6)
        }

        MaterialIcon {
            anchors.centerIn: parent
            text: "delete"
            color: root.removing ? Colours.palette.m3onErrorContainer : Colours.palette.m3onSurfaceVariant
            fontStyle: Tokens.font.icon.medium
        }
    }

    LayoutEditorHint {
        x: (root.width - width) / 2
        y: root.palette.y - height - Tokens.spacing.medium
        visible: !(LayoutEditor.drag.active && LayoutEditor.dragMoved)
    }

    LayoutWidgetCard {}

    // ── Drag ghost ───────────────────────────────────────────────────────────
    StyledRect {
        id: ghost

        visible: LayoutEditor.drag.active
        x: LayoutEditor.drag.pointer.x + 12
        y: LayoutEditor.drag.pointer.y + 12
        width: ghostLabel.implicitWidth + Tokens.padding.medium * 2
        height: ghostLabel.implicitHeight + Tokens.padding.small * 2
        radius: Tokens.rounding.small
        color: Qt.alpha(Colours.palette.m3primary, 0.9)

        StyledText {
            id: ghostLabel

            anchors.centerIn: parent
            text: root.dragName()
            color: Colours.palette.m3onPrimary
            font: Tokens.font.label.small
        }
    }

    // ── Inline errors ────────────────────────────────────────────────────────
    StyledRect {
        id: banner

        visible: LayoutEditor.messageVisible
        x: (root.width - width) / 2
        y: Tokens.padding.large
        width: bannerLabel.implicitWidth + Tokens.padding.large * 2
        height: bannerLabel.implicitHeight + Tokens.padding.medium * 2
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

        anchors.fill: parent
        focus: root.visible

        // The dock is a layer surface with OnDemand keyboard focus: an item
        // must take active focus for the compositor to hand the keys over.
        Connections {
            target: LayoutEditor

            function onEntered() {
                keyScope.forceActiveFocus();
            }
        }

        Keys.onEscapePressed: event => {
            const wasDragging = LayoutEditor.drag.active;
            LayoutEditor.cancelDrag();
            if (!wasDragging && LayoutEditor.selected)
                LayoutEditor.selected = "";
            else if (!wasDragging)
                LayoutEditor.leave();
            event.accepted = true;
        }

        Keys.onPressed: event => {
            if (event.key !== Qt.Key_Z || !(event.modifiers & Qt.ControlModifier))
                return;
            if (event.modifiers & Qt.ShiftModifier)
                SurfaceLayout.redo();
            else
                SurfaceLayout.undo();
            event.accepted = true;
        }
    }
}
