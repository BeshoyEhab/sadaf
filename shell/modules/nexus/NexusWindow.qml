import QtQuick
import Quickshell
import Caelestia.Config
import qs.components
import qs.services
import qs.modules.nexus

// Created by WindowFactory
FloatingWindow {
    id: win

    color: Colours.tPalette.m3surface
    surfaceFormat.opaque: false

    // WindowFactory tracks live windows so the editor can close them all;
    // a window closed by its own close button must leave the list too.
    Component.onDestruction: WindowFactory.forget(win)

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

    title: qsTr("Settings — %1").arg(PageRegistry.pages[nexus.nState.currentPageIdx]?.label ?? "")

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
