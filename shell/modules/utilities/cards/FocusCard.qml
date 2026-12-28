import QtQuick
import QtQuick.Layouts
import Caelestia.Config
import qs.components
import qs.services
import qs.modules.bar.popouts as BarPopouts

StyledRect {
    id: root

    readonly property real nonAnimHeight: view.implicitHeight + Tokens.padding.large * 2

    Layout.fillWidth: true
    implicitHeight: nonAnimHeight

    radius: Tokens.rounding.large
    color: Colours.tPalette.m3surfaceContainer
    clip: true

    BarPopouts.FocusTimerView {
        id: view

        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.margins: Tokens.padding.large
    }

    Behavior on implicitHeight {
        Anim {}
    }
}
