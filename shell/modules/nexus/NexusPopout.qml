import Quickshell
import qs.modules.nexus

// The settings inside the bar's popout, loaded by bar/popouts/Wrapper.qml
Nexus {
    required property ShellScreen screen
    property string page // Its id in PageRegistry
    property bool animating

    nState.screen: screen
    nState.animatingContainer: animating
    nState.currentPageIdx: Math.max(0, PageRegistry.pages.findIndex(p => p.id === page))
}
