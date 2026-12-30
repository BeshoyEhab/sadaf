pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Caelestia.Config
import qs.components
import qs.components.controls
import qs.services
import qs.utils

// The one panel of the arrange mode: every widget, in use or not, and undo, reset and Done.
// While a widget of the bar is held, it is the place to remove it.
StyledRect {
    id: root

    required property Item canvas

    readonly property bool removes: LayoutEditor.dragging && LayoutEditor.held.ref !== null

    component Chips: Flow {
        id: chips

        required property var widgets // { instance, meta }, without an instance those to add

        Layout.fillWidth: true
        spacing: Tokens.spacing.small

        Repeater {
            model: chips.widgets.length

            LayoutChip {
                id: chip

                required property int index
                readonly property var widget: chips.widgets[index]

                meta: widget?.meta
                addable: !widget?.instance
                selected: !addable && widget?.instance === LayoutEditor.selected

                StateLayer {
                    property bool dragged

                    radius: parent.radius
                    accessibleName: chip.addable ? qsTr("Add %1").arg(chip.meta?.name ?? "") : chip.meta?.name ?? ""
                    cursorShape: chip.addable ? Qt.OpenHandCursor : Qt.PointingHandCursor
                    onPressed: mouse => {
                        if (chip.addable)
                            LayoutEditor.beginDrag({ type: chip.meta.id, w: chip.width, h: chip.height }, mapToItem(root.canvas, mouse.x, mouse.y));
                    }
                    onPositionChanged: mouse => LayoutEditor.updateDrag(mapToItem(root.canvas, mouse.x, mouse.y))
                    onReleased: {
                        dragged = LayoutEditor.dragging;
                        LayoutEditor.endDrag();
                    }
                    onCanceled: LayoutEditor.cancelDrag()
                    onClicked: { // Also from a screen reader, without a press before it
                        if (chip.addable && !dragged)
                            LayoutEditor.add(chip.meta.id);
                        else if (!chip.addable)
                            LayoutEditor.selected = chip.selected ? "" : chip.widget.instance;
                    }
                }
            }
        }
    }

    anchors.centerIn: parent
    implicitWidth: Math.min(TextSize.wide(560), parent.width * 0.7)
    implicitHeight: content.implicitHeight + Tokens.padding.extraLarge * 2
    radius: Tokens.rounding.extraLarge
    color: Colours.palette.m3surfaceContainer
    border.width: 1
    border.color: Colours.palette.m3outlineVariant

    // Where it is, for the drop rules
    Binding {
        when: root.canvas.visible
        target: LayoutEditor
        property: "panelRect"
        value: ({ x: root.x, y: root.y, w: root.width, h: root.height })
    }

    // Clicks between the buttons stay here
    MouseArea {
        anchors.fill: parent
    }

    ColumnLayout {
        id: content

        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: Tokens.padding.extraLarge
        spacing: Tokens.spacing.medium
        opacity: root.removes ? 0 : 1

        Behavior on opacity {
            Anim {
                type: Anim.DefaultEffects
            }
        }

        RowLayout {
            spacing: Tokens.spacing.small

            StyledText {
                Layout.fillWidth: true
                text: qsTr("Arrange widgets")
                font: Tokens.font.title.medium
                elide: Text.ElideRight
            }

            IconButton {
                type: IconButton.Text
                icon: "undo"
                tooltip: qsTr("Undo")
                disabled: !SurfaceLayout.canUndo
                onClicked: LayoutEditor.undo()
            }

            IconButton {
                type: IconButton.Text
                icon: "redo"
                tooltip: qsTr("Redo")
                disabled: !SurfaceLayout.canRedo
                onClicked: LayoutEditor.redo()
            }

            IconButton {
                type: IconButton.Text
                icon: "restart_alt"
                tooltip: qsTr("Back to the usual layout")
                onClicked: LayoutEditor.reset()
            }

            TextButton {
                text: qsTr("Done")
                onClicked: LayoutEditor.leave()
            }
        }

        StyledText {
            Layout.fillWidth: true
            text: qsTr("Drag a widget to move it. Click it for its settings.")
            color: Colours.palette.m3onSurfaceVariant
            wrapMode: Text.WordWrap
        }

        StyledText {
            Layout.topMargin: Tokens.spacing.small
            text: qsTr("In use")
            font: Tokens.font.label.large
        }

        Chips {
            widgets: LayoutEditor.placedWidgets
        }

        StyledText {
            Layout.topMargin: Tokens.spacing.small
            text: qsTr("Can be added")
            font: Tokens.font.label.large
        }

        Chips {
            widgets: LayoutEditor.addableWidgets.map(meta => ({ meta: meta }))
        }
    }

    StyledRect {
        id: bin

        readonly property bool over: LayoutEditor.action.kind === "remove"

        anchors.fill: parent
        radius: parent.radius
        visible: opacity > 0
        opacity: root.removes ? 1 : 0
        color: over ? Colours.palette.m3errorContainer : "transparent"
        border.width: 2
        border.color: Colours.palette.m3error

        Behavior on opacity {
            Anim {
                type: Anim.DefaultEffects
            }
        }

        Column {
            anchors.centerIn: parent
            spacing: Tokens.spacing.small

            MaterialIcon {
                anchors.horizontalCenter: parent.horizontalCenter
                text: "delete"
                color: bin.over ? Colours.palette.m3onErrorContainer : Colours.palette.m3error
                fontStyle: Tokens.font.icon.large
            }

            StyledText {
                text: qsTr("Drop here to remove")
                color: bin.over ? Colours.palette.m3onErrorContainer : Colours.palette.m3onSurface
            }
        }
    }
}
