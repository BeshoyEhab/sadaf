import QtQuick
import Quickshell
import Quickshell.Bluetooth
import qs.modules.nexus.common

QtObject {
    property ShellScreen screen
    property bool isWindow
    property bool animatingContainer
    property int currentPageIdx
    property var subPageIdxStack: []
    property bool searchOpen
    property string searchText
    property var pendingRow: null

    property string selectedWallpaperCategory
    property BluetoothDevice selectedBtDevice
    property int editingVpnIndex: -1
    property string selectedNetworkSsid
    // Set when the "Add network" page opens to ask for this network's password
    property string passwordSsid
    property string selectedEthernetInterface
    property bool networkDetailsFromSaved
    property DesktopEntry selectedApp

    signal close
    signal reloadPage
    signal searchFocus
    signal searchClear
    signal searchAccepted
    signal subPageOpened(idx: int)
    signal subPageClosed

    function openSubPage(idx: int): void {
        subPageIdxStack = [...subPageIdxStack, idx];
        SearchIndex.pushSub(idx);
        subPageOpened(idx);
    }

    function closeSubPage(): void {
        subPageClosed();
        subPageIdxStack = subPageIdxStack.slice(0, -1);
        SearchIndex.popSub();
    }

    function gotoRow(e: var): void {
        // Pages opens the sub-page and scrolls once the page is loaded
        const samePage = currentPageIdx === e.page;
        pendingRow = e;
        if (samePage)
            reloadPage();
        else
            currentPageIdx = e.page;
    }

    onCurrentPageIdxChanged: subPageIdxStack = []
}
