pragma ComponentBehavior: Bound

import "../../components/KeyboardArea.js" as KeyboardArea
import QtQuick
import QtQuick.Controls
import Caelestia.Blobs
import Caelestia.Config
import qs.components
import qs.components.controls
import qs.services
import qs.modules.nexus

Item {
    id: root

    readonly property NexusState nState: NexusState {
        id: nState

        onClose: root.close()
    }
    // Tab moves between the buttons, see KeyboardArea.js
    readonly property bool keyboardNav: true
    readonly property Item focusItem: Window.activeFocusItem
    property color blobColour: Colours.tPalette.m3surfaceContainerLow

    signal close

    // Bring what Tab reached into view
    onFocusItemChanged: {
        const item = focusItem;
        if (!item || !KeyboardArea.isInside(item, root))
            return;
        const layer = item as StateLayer;
        if (layer ? layer.pointerFocus : !KeyboardArea.onlyByKeyboard(item) && ![Qt.TabFocusReason, Qt.BacktabFocusReason].includes((item as Control)?.focusReason ?? (item as TextField)?.focusReason))
            return;
        for (let p = item.parent; p && p !== root; p = p.parent) {
            const view = p as Flickable;
            if (!view || view.contentHeight <= view.height)
                continue;
            const y = item.mapToItem(view.contentItem, 0, 0).y;
            const space = Tokens.padding.extraLarge * 2;
            const top = Math.max(-view.topMargin, y - space);
            const bottom = Math.min(view.contentHeight + view.bottomMargin, y + item.height + space) - view.height;
            view.contentY = view.contentY > top ? top : Math.max(view.contentY, bottom);
            return;
        }
    }

    Keys.onEscapePressed: event => {
        if (nState.searchText)
            nState.searchClear();
        else if (nState.subPageIdxStack.length > 0)
            nState.closeSubPage();
        else
            event.accepted = false;
    }
    Keys.onPressed: event => {
        if (event.key === Qt.Key_F && event.modifiers === Qt.ControlModifier) {
            nState.searchFocus();
            event.accepted = true;
        }
    }

    focus: true
    implicitWidth: Math.round(implicitHeight * Tokens.sizes.nexus.ratio)
    implicitHeight: Math.round(nState.screen.height * Tokens.sizes.nexus.heightMult)

    Behavior on blobColour {
        CAnim {}
    }

    TapHandler {
        onTapped: root.focus = true
    }

    BlobGroup {
        id: blobGroup

        smoothing: root.Tokens.rounding.medium
        color: root.blobColour
    }

    BlobInvertedRect {
        anchors.fill: parent
        group: blobGroup
        opacity: root.blobColour.a
        radius: Tokens.rounding.large

        borderLeft: navPane.width + navPane.anchors.margins * 2
        borderRight: Tokens.padding.medium
        borderTop: Tokens.padding.medium
        borderBottom: Tokens.padding.medium
    }

    BlobRect {
        id: windowBtnRect

        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: root.nState.isWindow ? 0 : Tokens.padding.extraSmall

        group: blobGroup
        opacity: root.blobColour.a
        radius: Tokens.rounding.medium

        implicitWidth: windowBtn.implicitWidth + (root.nState.isWindow ? Tokens.padding.extraSmall : Tokens.padding.small) * 2
        implicitHeight: windowBtn.implicitHeight + (root.nState.isWindow ? Tokens.padding.extraSmall : Tokens.padding.small)
    }

    IconButton {
        id: windowBtn

        anchors.centerIn: windowBtnRect
        icon: nState.isWindow ? "close" : "pip"
        tooltip: nState.isWindow ? qsTr("Close") : qsTr("Open in a window")
        type: IconButton.Text
        label.fill: 0
        inactiveOnColour: hovered ? nState.isWindow ? Colours.palette.m3error : Colours.palette.m3primary : Colours.palette.m3onSurfaceVariant
        stateLayer.opacity: 0
        onClicked: {
            if (!nState.isWindow)
                WindowFactory.create();
            root.close();
        }

        label.scale: pressed ? 0.8 : 1
        label.renderType: Text.QtRendering

        Behavior on label.scale {
            Anim {}
        }
    }

    NavPane {
        id: navPane

        anchors.top: parent.top
        anchors.bottom: parent.bottom
        anchors.left: parent.left
        anchors.margins: Tokens.padding.large

        nState: nState
        width: Math.min(Tokens.sizes.nexus.maxNavWidth, Math.round(root.width / 3))
    }

    Pages {
        anchors.left: navPane.right
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        anchors.leftMargin: navPane.anchors.margins + anchors.margins
        anchors.margins: Tokens.padding.extraLarge

        nState: nState
    }
}
