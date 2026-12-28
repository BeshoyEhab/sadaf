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

    readonly property real nonAnimHeight: ((toggles.item as Toggles)?.implicitHeight ?? 0) + ((tools.item as Tools)?.nonAnimHeight ?? 0) + (toggles.active && tools.active ? layout.spacing : 0)

    implicitWidth: layout.implicitWidth
    implicitHeight: layout.implicitHeight

    ColumnLayout {
        id: layout

        anchors.fill: parent
        spacing: Tokens.spacing.medium

        Loader {
            id: toggles

            Layout.fillWidth: true
            active: Config.utilities.cards.quickToggles || Config.utilities.cards.keepAwake
            visible: active

            sourceComponent: Toggles {
                visibilities: root.visibilities
                popouts: root.popouts
            }
        }

        Loader {
            id: tools

            Layout.fillWidth: true
            active: FocusTimer.settings.card || Config.utilities.cards.recorder
            visible: active

            sourceComponent: Tools {
                props: root.props
                visibilities: root.visibilities
            }
        }
    }

    RecordingDeleteModal {
        props: root.props
        deformMatrix: root.deformMatrix
    }
}
