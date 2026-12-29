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

    // For the rest of the shell: a page's id, or one of the sub-pages named here
    function openPlace(place: string): void {
        const [id, sub] = ({
                battery: ["power", 1],
                focustimer: ["notifications", 1],
                launcher: ["panels", 3],
                barWorkspaces: ["panels", 6],
                barWindow: ["panels", 7],
                barTray: ["panels", 8],
                barIcons: ["panels", 9],
                barClock: ["panels", 10]
            })[place] ?? [place, 0];
        currentPageIdx = Math.max(0, PageRegistry.pages.findIndex(p => p.id === id));
        if (sub > 0)
            openSubPage(sub);
    }

    // Opens another window in place of Settings, which returns to this spot when that
    // one closes (Shortcuts.qml). `open` answers false when it could not.
    function visit(window: string, page: PageBase, open: var): void {
        WindowFactory.left = {
            window: window,
            page: currentPageIdx,
            subs: subPageIdxStack.slice(),
            y: page.flickable.contentY
        };
        close();
        if (open() === false)
            WindowFactory.comeBack(window);
    }

    // A row the search found, or with `y` a place on the page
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
