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

    readonly property bool hasFocus: FocusTimer.settings.card
    readonly property bool hasRecorder: Config.utilities.cards.recorder ?? true
    readonly property real nonAnimHeight: (hasFocus ? focus.implicitHeight : 0) + ((recorder.item as Record)?.nonAnimHeight ?? 0) + (hasFocus && hasRecorder ? layout.spacing : 0) + Tokens.padding.large * 2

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

        Loader {
            id: focus

            Layout.fillWidth: true
            Layout.preferredHeight: implicitHeight
            active: root.hasFocus
            visible: active
            clip: true

            sourceComponent: BarPopouts.FocusTimerView {}

            // Its progress bar comes and goes
            Behavior on Layout.preferredHeight {
                Anim {}
            }
        }

        Loader {
            id: recorder

            Layout.fillWidth: true
            active: root.hasRecorder
            visible: active

            sourceComponent: Record {
                props: root.props
                visibilities: root.visibilities
            }
        }
    }
}
