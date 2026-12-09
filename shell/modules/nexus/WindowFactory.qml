pragma Singleton

import QtQuick
import Quickshell
import Caelestia.Config
import qs.components
import qs.services
import qs.modules.nexus

Singleton {
    id: root

    // Live Nexus toplevels. The editor is modal and draws on the dock's layer,
    // which sits under a floating Nexus window, so entering the editor must
    // close every one of them.
    property var windows: []

    function create(parent: Item, props: var): void {
        const win = nexusComp.createObject(parent ?? dummy, props);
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

    Component {
        id: nexusComp

        FloatingWindow {
            id: win

            color: Colours.tPalette.m3surface
            surfaceFormat.opaque: false

            // The factory tracks live windows so the editor can close them all;
            // a window closed by its own close button must leave the list too.
            Component.onDestruction: root.forget(win)

            onVisibleChanged: {
                if (!visible)
                    destroy();
            }

            implicitWidth: nexus.implicitWidth
            implicitHeight: nexus.implicitHeight

            minimumSize.width: contentItem.Tokens.sizes.nexus.minWidth
            minimumSize.height: contentItem.Tokens.sizes.nexus.minHeight

            contentItem.Config.screen: screen.name
            contentItem.Tokens.screen: screen.name

            title: qsTr("Nexus — %1").arg(PageRegistry.pages[nexus.nState.currentPageIdx]?.label ?? "")

            Nexus {
                id: nexus

                anchors.fill: parent
                nState.screen: win.screen
                nState.isWindow: true
                onClose: win.destroy()
            }

            Behavior on color {
                CAnim {}
            }
        }
    }
}
