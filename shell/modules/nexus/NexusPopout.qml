import QtQuick
import Quickshell
import qs.modules.nexus

// The settings inside the bar's popout, loaded by bar/popouts/Wrapper.qml
Nexus {
    required property ShellScreen screen
    property string place // See NexusState.openPlace
    property bool animating

    nState.screen: screen
    nState.animatingContainer: animating
    Component.onCompleted: nState.openPlace(place)
}
