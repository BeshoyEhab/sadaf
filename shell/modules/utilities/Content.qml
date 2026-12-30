pragma ComponentBehavior: Bound

import "cards"
import QtQuick
import QtQuick.Layouts
import Caelestia.Config
import qs.components
import qs.services
import qs.modules.bar.popouts as BarPopouts

Item {
    id: root

    required property var props
    required property DrawerVisibilities visibilities
    required property BarPopouts.Wrapper popouts
    required property matrix4x4 deformMatrix

    readonly property var boxes: UtilityCards.boxes({
        quickToggles: Config.utilities.cards.quickToggles || Config.utilities.cards.keepAwake,
        focusTimer: FocusTimer.settings.card,
        recorder: Config.utilities.cards.recorder
    })
    readonly property real nonAnimHeight: {
        let height = Math.max(0, repeater.count - 1) * layout.spacing;
        for (let i = 0; i < repeater.count; i++)
            height += (repeater.itemAt(i) as Box)?.nonAnimHeight ?? 0;
        return height;
    }

    // Whether all cards are there; they arrive one by one
    function complete(): bool {
        for (let i = 0; i < repeater.count; i++) {
            const box = repeater.itemAt(i) as Box;
            if (box?.status !== Loader.Ready || (box.item as Tools)?.complete() === false)
                return false;
        }
        return repeater.count === boxes.length;
    }

    implicitWidth: layout.implicitWidth
    implicitHeight: layout.implicitHeight

    ColumnLayout {
        id: layout

        anchors.fill: parent
        spacing: Tokens.spacing.medium

        Repeater {
            id: repeater

            model: root.boxes.length

            Box {}
        }
    }

    RecordingDeleteModal {
        props: root.props
        deformMatrix: root.deformMatrix
    }

    component Box: Loader {
        id: box

        required property int index
        readonly property var cards: root.boxes[index] ?? []
        readonly property bool isToggles: cards[0] === "quickToggles"
        readonly property real nonAnimHeight: (item as Tools)?.nonAnimHeight ?? (item as Item)?.implicitHeight ?? 0

        Layout.fillWidth: true
        sourceComponent: isToggles ? togglesComp : toolsComp

        Component {
            id: togglesComp

            Toggles {
                visibilities: root.visibilities
                popouts: root.popouts
            }
        }

        Component {
            id: toolsComp

            Tools {
                cards: box.cards
                props: root.props
                visibilities: root.visibilities
            }
        }
    }
}
