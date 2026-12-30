import QtQuick
import Quickshell
import Quickshell.Wayland
import Caelestia.Config
import qs.components
import qs.components.containers
import qs.services
import qs.modules.widgets
import qs.modules.surfaces

// A widget (or a row of them) anywhere on the screen, above or below the windows.
//
// A layer surface and not a real window: Hyprland decides where a window goes, and one can
// never lie below the tiled windows. The place is kept in the layout and changed by dragging
// in LayoutEditor; `kind: "window"` stays the name in saved layouts.
//
// It is also the widget host: `host.screen`, `host.visibilities`, `host.fullscreen`,
// `host.activeWindowMaxHeight` and `host.popovers` all exist here exactly as they do on the
// dock. A missing one is a TypeError at creation, not a blank tile.
StyledWindow {
    id: win

    required property var surface

    // Host contract. `screen` comes from the window itself.
    readonly property PopoverBroker popovers: broker
    readonly property DrawerVisibilities visibilities: Visibilities.forScreen(win.screen) ?? ownVisibilities
    readonly property bool fullscreen: Hypr.isFullscreenOn(win.screen)
    readonly property real activeWindowMaxHeight: win.horizontal ? win.screen.width * 0.25 : Math.max(0, win.height * 0.5)

    readonly property var surfaceItems: SurfaceLayout.itemsFor(surface, "")
    readonly property bool horizontal: (surface?.orientation || "horizontal") === "horizontal"
    readonly property bool wantsFocus: surfaceItems.some(item => WidgetCatalog.meta(item.type)?.wantsFocus)

    // The middle is stored as a share of the screen, so it fits every screen
    readonly property var corner: LayoutEditor.cornerOf(win.surface, win.implicitWidth, win.implicitHeight, win.screen)
    readonly property bool arranged: LayoutEditor.active && win.screen?.name === LayoutEditor.screenName

    function target(): var {
        if (!win.surface || !win.arranged)
            return null;
        return {
            surfaceId: win.surface.id,
            region: "",
            kind: "window",
            orientation: win.horizontal ? "horizontal" : "vertical",
            x: win.corner.x,
            y: win.corner.y,
            w: win.implicitWidth,
            h: win.implicitHeight,
            rawCount: win.surfaceItems.length,
            items: LayoutEditor.itemsOf(inner, win.corner.x, win.corner.y)
        };
    }

    name: win.surface.id
    visible: surface.enabled !== false

    // From the corner of the screen, whatever the bar keeps free
    WlrLayershell.exclusionMode: ExclusionMode.Ignore
    // While arranging it comes up, or one below the windows could not be seen
    WlrLayershell.layer: win.surface?.level === "below" && !win.arranged ? WlrLayer.Bottom : WlrLayer.Top
    WlrLayershell.keyboardFocus: wantsFocus ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

    anchors.left: true
    anchors.top: true
    margins.left: win.corner.x
    margins.top: win.corner.y

    implicitWidth: inner.implicitWidth + contentItem.Tokens.padding.large * 2
    implicitHeight: inner.implicitHeight + contentItem.Tokens.padding.large * 2

    readonly property rect area: visible ? Qt.rect(corner.x, corner.y, implicitWidth, implicitHeight) : Qt.rect(0, 0, 0, 0)

    onAreaChanged: SurfaceLayout.setWindowArea(win, win.screen?.name ?? "", area)
    onCornerChanged: LayoutEditor.settleTargets()

    // Until the frame of this screen is there. Never registered in `Visibilities`.
    DrawerVisibilities {
        id: ownVisibilities
    }

    PopoverBroker {
        id: broker

        onDetachRequested: mode => console.log("[surfaces] detach from window ignored:", mode)
    }

    Component.onCompleted: {
        if (win.surface) {
            SurfaceLayout.registerBroker(win.surface.id, broker);
            LayoutEditor.registerSurface("window:" + win.surface.id, win.screen?.name ?? "", () => win.target(), win);
        }
    }

    Component.onDestruction: {
        SurfaceLayout.setWindowArea(win, "", Qt.rect(0, 0, 0, 0));
        if (win.surface) {
            SurfaceLayout.unregisterBroker(win.surface.id, broker);
            LayoutEditor.unregisterSurface("window:" + win.surface.id, win);
        }
    }

    ClipRect {
        id: shape

        anchors.fill: parent
        radius: contentItem.Tokens.rounding.extraLarge
        color: Colours.tPalette.m3surface

        HostHover {
            widgets: inner
            broker: broker
        }

        WidgetRowHost {
            id: inner

            anchors.centerIn: parent
            items: win.surfaceItems
            hostContext: win
            orientation: win.surface?.orientation || "horizontal"
        }
    }

    // The popover is a popup window anchored to the widget strip: a larger window would take
    // the clicks meant for what lies beside the widget.
    PopoverSurface {
        id: popover

        broker: broker
        anchorItem: inner
        horizontal: win.horizontal
    }
}
