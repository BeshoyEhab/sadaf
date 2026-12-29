pragma Singleton

import QtQuick
import Quickshell

Singleton {
    id: root

    // Live Nexus toplevels. The editor is modal and draws on the dock's layer,
    // which sits under a floating Nexus window, so entering the editor must
    // close every one of them.
    property var windows: []

    // The settings are a fifth of the shell's files, so they are read when the
    // window first opens and not at every start. Naming NexusWindow as a type
    // here (or Nexus anywhere outside this folder) would undo that.
    property Component windowComp: null

    // Where Settings was when it opened another window: {window, page, subs, y}
    property var left: null

    function comeBack(from: string): void {
        if (left?.window === from)
            create(null, { row: left });
    }

    function create(parent: Item, props: var): void {
        left = null;
        if (!windowComp)
            windowComp = Qt.createComponent("NexusWindow.qml");
        if (windowComp.status === Component.Error) {
            console.error(windowComp.errorString());
            windowComp = null;
            return;
        }
        const win = windowComp.createObject(parent ?? dummy, props ?? {});
        if (!win)
            return;
        const next = root.windows.slice();
        next.push(win);
        root.windows = next;
    }

    function forget(win): void {
        root.windows = root.windows.filter(w => w !== win);
    }

    function closeAll(): void {
        const list = root.windows.slice();
        root.windows = [];
        for (var i = 0; i < list.length; i++) {
            if (list[i])
                list[i].destroy();
        }
    }

    QtObject {
        id: dummy
    }
}
