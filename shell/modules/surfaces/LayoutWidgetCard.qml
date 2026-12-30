import QtQuick
import QtQuick.Layouts
import Caelestia.Config
import qs.components
import qs.components.controls
import qs.services

// Beside the selected widget: what it is, and what can be done with it.
StyledRect {
    id: root

    readonly property var selection: LayoutEditor.selection
    readonly property var meta: selection?.meta ?? null
    readonly property var defaultSize: meta?.defaultOptions?.size
    readonly property var rect: selection?.rect ?? ({ x: 0, y: 0, w: 0, h: 0, horizontal: false })
    readonly property bool outside: selection !== null && selection.ref.surfaceId !== "shell"
    readonly property var inWindow: LayoutEditor.selectedWindow
    readonly property bool canStep: selection !== null && (LayoutEditor.stepOf(-1) !== null || LayoutEditor.stepOf(1) !== null)
    readonly property real gap: Tokens.spacing.large
    readonly property real roomX: parent.width - width - gap
    readonly property real roomY: parent.height - height - gap

    function beside(start: real, length: real, size: real, whole: real): real {
        return start + length / 2 < whole / 2 ? start + length + gap : start - size - gap;
    }

    visible: meta !== null && !LayoutEditor.dragging
    x: Math.max(gap, Math.min(roomX, rect.horizontal ? rect.x : beside(rect.x, rect.w, width, parent.width)))
    y: Math.max(gap, Math.min(roomY, rect.horizontal ? beside(rect.y, rect.h, height, parent.height) : rect.y))
    implicitWidth: layout.implicitWidth + Tokens.padding.large * 2
    implicitHeight: layout.implicitHeight + Tokens.padding.large * 2
    radius: Tokens.rounding.large
    color: Colours.palette.m3surfaceContainerHigh

    // Clicks between the buttons stay here
    MouseArea {
        anchors.fill: parent
    }

    ColumnLayout {
        id: layout

        anchors.centerIn: parent
        spacing: Tokens.spacing.medium

        StyledText {
            text: root.meta?.name ?? ""
            font: Tokens.font.title.small
        }

        StyledText {
            Layout.topMargin: -Tokens.spacing.small
            text: root.meta?.description ?? ""
            color: Colours.palette.m3onSurfaceVariant
            font: Tokens.font.label.medium
        }

        RowLayout {
            visible: root.defaultSize !== undefined
            spacing: Tokens.spacing.medium

            StyledText {
                Layout.fillWidth: true
                text: qsTr("Size")
            }

            CustomSpinBox {
                accessibleName: qsTr("Size")
                min: 0
                max: 200
                step: 4
                value: root.selection?.ref.options.size ?? root.defaultSize ?? 0
                onValueModified: value => LayoutEditor.setOption("size", value)
            }
        }

        RowLayout {
            spacing: Tokens.spacing.small

            IconTextButton {
                visible: (root.meta?.settings ?? "") !== ""
                type: IconTextButton.Tonal
                icon: "settings"
                text: qsTr("Settings")
                onClicked: LayoutEditor.openSettings()
            }

            IconButton {
                readonly property bool can: root.selection && LayoutEditor.stepOf(-1) !== null

                visible: root.canStep
                type: IconButton.Tonal
                icon: root.rect.horizontal ? "arrow_back" : "arrow_upward"
                tooltip: root.rect.horizontal ? qsTr("Move left") : qsTr("Move up")
                disabled: !can
                onClicked: LayoutEditor.moveSelected(-1)
            }

            IconButton {
                readonly property bool can: root.selection && LayoutEditor.stepOf(1) !== null

                visible: root.canStep
                type: IconButton.Tonal
                icon: root.rect.horizontal ? "arrow_forward" : "arrow_downward"
                tooltip: root.rect.horizontal ? qsTr("Move right") : qsTr("Move down")
                disabled: !can
                onClicked: LayoutEditor.moveSelected(1)
            }

            IconButton {
                type: IconButton.Tonal
                icon: "delete"
                tooltip: qsTr("Remove")
                onClicked: LayoutEditor.removeSelected()
            }
        }

        // One in its own window: where it lies
        ColumnLayout {
            visible: root.inWindow !== null
            spacing: Tokens.spacing.small

            StyledText {
                text: qsTr("Drag it to where you want it")
                color: Colours.palette.m3onSurfaceVariant
            }

            RowLayout {
                spacing: Tokens.spacing.small

                IconTextButton {
                    type: root.inWindow?.level === "above" ? IconTextButton.Filled : IconTextButton.Tonal
                    icon: "flip_to_front"
                    text: qsTr("Above windows")
                    onClicked: LayoutEditor.setLevel("above")
                }

                IconTextButton {
                    type: root.inWindow?.level === "below" ? IconTextButton.Filled : IconTextButton.Tonal
                    icon: "flip_to_back"
                    text: qsTr("Below windows")
                    onClicked: LayoutEditor.setLevel("below")
                }
            }
        }

        IconTextButton {
            visible: root.outside
            type: IconTextButton.Tonal
            icon: "undo"
            text: qsTr("Back to the taskbar")
            onClicked: LayoutEditor.backToBar()
        }

        // Out of the bar. By a button, so that it never happens by letting go too early.
        RowLayout {
            visible: !root.outside
            spacing: Tokens.spacing.small

            StyledText {
                Layout.fillWidth: true
                text: qsTr("Put in its own")
                color: Colours.palette.m3onSurfaceVariant
            }

            IconTextButton {
                type: IconTextButton.Tonal
                icon: "web_asset"
                text: qsTr("Window")
                onClicked: LayoutEditor.takeOut("")
            }

            IconTextButton {
                type: IconTextButton.Tonal
                icon: "dock_to_bottom"
                text: qsTr("Panel")
                onClicked: LayoutEditor.takeOut(LayoutEditor.freeEdge)
            }
        }
    }
}
