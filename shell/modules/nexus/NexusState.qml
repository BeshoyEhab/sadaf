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

    // A page's id, or one of the sub-pages named here
    function locate(place: string): var {
        const [id, sub] = ({
                battery: ["power", 1],
                advanced: ["about", 1],
                barWindow: ["taskbar", 1],
                barTray: ["taskbar", 2],
                barIcons: ["taskbar", 3],
                barClock: ["taskbar", 4],
                barApps: ["taskbar", 5]
            })[place] ?? [place, 0];
        return {
            page: Math.max(0, PageRegistry.pages.findIndex(p => p.id === id)),
            subs: sub > 0 ? [sub] : []
        };
    }

    // For the rest of the shell, when it opens Settings
    function openPlace(place: string): void {
        const to = locate(place);
        currentPageIdx = to.page;
        for (const sub of to.subs)
            openSubPage(sub);
    }

    // From one page to another
    function visitPlace(place: string): void {
        gotoRow(Object.assign(locate(place), {
            label: ""
        }));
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
