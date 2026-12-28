import Quickshell
import qs.modules.nexus

// The settings inside the bar's popout, loaded by bar/popouts/Wrapper.qml
Nexus {
    required property ShellScreen screen
    property int page
    property bool animating

    nState.screen: screen
    nState.animatingContainer: animating
    nState.currentPageIdx: page
}
