import QtQuick
import QtQuick.Layouts
import Caelestia.Config
import qs.components
import qs.components.controls
import qs.services

// Beside the clicked widget: what it is, and what can be done with it.
StyledRect {
    id: root

    readonly property var selection: LayoutEditor.selection
    readonly property var meta: selection?.meta ?? null
    readonly property var defaultSize: meta?.defaultOptions?.size
    readonly property var rect: selection?.rect ?? ({ x: 0, y: 0, w: 0, h: 0, horizontal: false })
    readonly property real gap: Tokens.spacing.large
    readonly property real roomX: parent.width - width - gap
    readonly property real roomY: parent.height - height - gap

    function beside(start: real, length: real, size: real, whole: real): real {
        return start + length / 2 < whole / 2 ? start + length + gap : start - size - gap;
    }

    visible: meta !== null && !(LayoutEditor.drag.active && LayoutEditor.dragMoved)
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

            IconTextButton {
                type: IconTextButton.Tonal
                icon: "delete"
                text: qsTr("Remove")
                onClicked: LayoutEditor.removeSelected()
            }
        }
    }
}
