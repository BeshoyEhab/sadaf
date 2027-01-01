pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Caelestia.Config
import qs.components
import qs.services
import qs.modules.bar.popouts as BarPopouts

// The focus timer and the screen recorder, one row each.
StyledRect {
    id: root

    required property var props
    required property DrawerVisibilities visibilities

    required property var cards // "focusTimer", "recorder" or both, in their order
    readonly property real nonAnimHeight: {
        let height = Math.max(0, repeater.count - 1) * layout.spacing + Tokens.padding.large * 2;
        for (let i = 0; i < repeater.count; i++) {
            const item = (repeater.itemAt(i) as Loader)?.item;
            height += (item as Record)?.nonAnimHeight ?? (item as Item)?.implicitHeight ?? 0;
        }
        return height;
    }

    // Asked in every frame while the panel waits, so not a binding: an item that comes later is no change
    function complete(): bool {
        for (let i = 0; i < repeater.count; i++)
            if ((repeater.itemAt(i) as Loader)?.status !== Loader.Ready)
                return false;
        return repeater.count === cards.length;
    }

    implicitHeight: layout.implicitHeight + Tokens.padding.large * 2

    radius: Tokens.rounding.large
    color: Colours.tPalette.m3surfaceContainer

    ColumnLayout {
        id: layout

        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.margins: Tokens.padding.large
        spacing: Tokens.spacing.medium

        Repeater {
            id: repeater

            model: root.cards.length

            Loader {
                id: tool

                required property int index
                readonly property bool isFocus: root.cards[index] === "focusTimer"
                property bool settled // Its first height is not a change

                Layout.fillWidth: true
                Layout.preferredHeight: implicitHeight
                clip: isFocus
                sourceComponent: isFocus ? focusComp : recorderComp

                // A timer ends with its card, which can go again at once; a delayed call does not
                Timer {
                    interval: 0
                    running: tool.status === Loader.Ready
                    onTriggered: tool.settled = true
                }

                // The progress bar of the timer comes and goes
                Behavior on Layout.preferredHeight {
                    enabled: tool.isFocus && tool.settled

                    Anim {}
                }
            }
        }
    }

    Component {
        id: focusComp

        BarPopouts.FocusTimerView {}
    }

    Component {
        id: recorderComp

        Record {
            props: root.props
            visibilities: root.visibilities
        }
    }
}
