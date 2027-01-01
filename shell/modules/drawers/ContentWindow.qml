pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Effects
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import Caelestia.Blobs
import Caelestia.Config
import qs.components
import qs.components.containers
import qs.services
import qs.modules.bar
import qs.modules.surfaces

StyledWindow {
    id: root

    readonly property alias bar: bar
    readonly property alias interactionWrapper: interactions

    readonly property HyprlandMonitor monitor: Hypr.monitorFor(screen)
    readonly property bool hasSpecialWorkspace: Hypr.specialNameFor(monitor) !== ""
    readonly property bool hasFullscreenOnNormalWs: Hypr.hasFullscreen(monitor?.activeWorkspace)
    readonly property bool hasFullscreen: Hypr.isFullscreenOn(screen)

    property real fsTransitionProg: hasFullscreen ? 1 : 0
    readonly property real sdfBorderOffset: 2 * fsTransitionProg // SDFs joins are not exact, so offset by 2px to ensure nothing shows
    readonly property real borderThickness: contentItem.Config.border.thickness * (1 - fsTransitionProg)
    readonly property real borderRounding: contentItem.Config.border.rounding * (1 - fsTransitionProg)
    readonly property real shadowOpacity: 0.7 * (1 - fsTransitionProg)
    readonly property real borderLayoutThickness: hasFullscreen ? 0 : contentItem.Config.border.thickness

    readonly property bool barIsLeft: GlobalConfig.bar.positioningEdge === 0
    readonly property bool barIsRight: GlobalConfig.bar.positioningEdge === 1
    readonly property bool barIsTop: GlobalConfig.bar.positioningEdge === 2
    readonly property bool barIsBottom: GlobalConfig.bar.positioningEdge === 3
    readonly property bool barIsVertical: barIsLeft || barIsRight

    property color surfaceColour: Colours.tPalette.m3surface

    readonly property int dragMaskPadding: {
        if (focusGrab.active || panels.popouts.isDetached)
            return 0;

        if (hasSpecialWorkspace || monitor?.activeWorkspace?.toplevels.values.length > 0)
            return 0;

        const thresholds = [];
        for (const panel of ["dashboard", "launcher", "session", "sidebar"])
            if (contentItem.Config[panel].enabled)
                thresholds.push(contentItem.Config[panel].dragThreshold);
        return thresholds.length ? Math.max(...thresholds) : 0;
    }

    // No corner where the sidebar and the utilities continue each other
    function joinRadius(radius: real): real {
        return panels.utilities.attached ? Math.max(0, Math.min(1, panels.sidebar.offsetScale / 0.3)) * radius : radius;
    }

    onHasFullscreenChanged: {
        visibilities.launcher = false;
        visibilities.session = false;
        visibilities.dashboard = false;
        panels.popouts.close();
    }

    // Arranging happens on one screen; the others stay as they are
    readonly property bool arranging: LayoutEditor.active && LayoutEditor.screenName === screen?.name

    // A panel is shown while Settings changes its size. The mouse and the keys stay with Settings
    readonly property bool trying: PanelSizes.trying !== ""

    name: "drawers"
    WlrLayershell.exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: arranging ? WlrLayer.Overlay : ((fsTransitionProg > 0 && contentItem.Config.general.showOverFullscreen) || (hasSpecialWorkspace && hasFullscreenOnNormalWs) ? WlrLayer.Overlay : WlrLayer.Top)
    WlrLayershell.keyboardFocus: arranging || (!trying && (visibilities.launcher || visibilities.session)) || visibilities.workspaceOverview ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

    mask: arranging ? fullScreenRegion : (visibilities.workspaceOverview ? fullScreenRegion : (hasFullscreen || trying ? emptyRegion : regions))

    anchors.top: true
    anchors.bottom: true
    anchors.left: true
    anchors.right: true
    implicitWidth: screen?.width ?? 1920
    implicitHeight: screen?.height ?? 1080

    Behavior on fsTransitionProg {
        Anim {}
    }

    Behavior on surfaceColour {
        CAnim {}
    }

    Region {
        id: emptyRegion

        x: panels.x + panels.notifications.x
        y: panels.y + panels.notifications.y
        width: panels.notifications.width
        height: panels.notifications.height

        Region {
            x: panels.strip("osd").x
            y: panels.strip("osd").y
            width: panels.strip("osd").width
            height: panels.strip("osd").height
        }
    }

    Region {
        id: fullScreenRegion
        x: 0
        y: 0
        width: root.width
        height: root.height
    }

    Regions {
        id: regions

        bar: bar
        panels: panels
        interactions: interactions
        win: root
    }

    HyprlandFocusGrab {
        id: focusGrab

        active: !root.trying && ((visibilities.launcher && root.contentItem.Config.launcher.enabled) || (visibilities.session && root.contentItem.Config.session.enabled) || (visibilities.sidebar && root.contentItem.Config.sidebar.enabled) || (!root.contentItem.Config.dashboard.showOnHover && visibilities.dashboard && root.contentItem.Config.dashboard.enabled) || (panels.popouts.currentName.startsWith("traymenu") && (panels.popouts.current as StackView)?.depth > 1) || visibilities.workspaceOverview)
        windows: [root]
        onCleared: {
            visibilities.launcher = false;
            visibilities.session = false;
            visibilities.sidebar = false;
            visibilities.dashboard = false;
            visibilities.workspaceOverview = false;
            panels.popouts.hasCurrent = false;
            bar.closeTray();
        }
    }

    StyledRect {
        anchors.fill: parent
        opacity: (visibilities.session && Config.session.enabled && !root.trying) || panels.popouts.detachedMode !== "" ? 0.5 : 0
        color: Colours.palette.m3scrim

        Behavior on opacity {
            Anim {
                type: Anim.SlowEffects
            }
        }
    }

    Item {
        anchors.fill: parent
        opacity: root.surfaceColour.a
        layer.enabled: true
        layer.effect: MultiEffect {
            shadowEnabled: true
            blurMax: 15
            shadowColor: Qt.alpha(Colours.palette.m3shadow, Math.max(0, root.shadowOpacity))
        }

        BlobGroup {
            id: blobGroup

            color: root.surfaceColour
            smoothing: root.contentItem.Config.border.smoothing
        }

        BlobInvertedRect {
            anchors.fill: parent
            anchors.margins: -50 // Make border thicker to smooth out bulge from closed drawers
            group: blobGroup
            radius: root.borderRounding
            borderLeft: (root.barIsLeft ? bar.implicitWidth : root.borderThickness) - anchors.margins - root.sdfBorderOffset
            borderRight: (root.barIsRight ? bar.implicitWidth : root.borderThickness) - anchors.margins - root.sdfBorderOffset
            borderTop: (root.barIsTop ? bar.implicitHeight : root.borderThickness) - anchors.margins - root.sdfBorderOffset
            borderBottom: (root.barIsBottom ? bar.implicitHeight : root.borderThickness) - anchors.margins - root.sdfBorderOffset
        }

        PanelBg {
            id: dashBg

            panel: panels.dashboard
            deformAmount: 0.1
        }

        PanelBg {
            id: launcherBg

            panel: panels.launcher
            deformAmount: 0.1
        }

        PanelBg {
            id: sessionBg

            panel: panels.sessionWrapper
            deformAmount: 0.2
            readonly property rect area: panels.background("session")

            x: area.x
            y: area.y
            implicitWidth: area.width
            implicitHeight: area.height
        }

        PanelBg {
            id: sidebarBg

            panel: panels.sidebar
            deformAmount: 0.03
            implicitHeight: panel.height * (1 / rawDeformMatrix.m22) + 2
            exclude: panels.sidebar.offsetScale > 0.08 || !panels.utilities.attached ? [] : [utilsBg]
            bottomLeftRadius: panels.sidebarLeft ? radius : root.joinRadius(radius)
            bottomRightRadius: panels.sidebarLeft ? root.joinRadius(radius) : radius
        }

        PanelBg {
            id: osdBg

            panel: panels.osdWrapper
            deformAmount: 0.25
            readonly property rect area: panels.background("osd")

            x: area.x
            y: area.y
            implicitWidth: area.width
            implicitHeight: area.height
        }

        PanelBg {
            id: notifsBg

            panel: panels.notifications
        }

        PanelBg {
            id: utilsBg

            panel: panels.utilities
            deformAmount: panels.sidebar.visible ? 0.1 : 0.15
            exclude: panels.sidebar.offsetScale > 0.08 || !panels.utilities.attached ? [] : [sidebarBg]
            topLeftRadius: panels.sidebarLeft ? radius : root.joinRadius(radius)
            topRightRadius: panels.sidebarLeft ? root.joinRadius(radius) : radius
        }

        PanelBg {
            id: popoutBg

            // Reaches under the bar, so that bending while it moves does not part it from the bar
            property real extra: panels.popouts.isDetached ? 0 : 0.2
            readonly property real extraWidth: root.barIsVertical ? panels.popouts.width * extra : 0
            readonly property real extraHeight: root.barIsVertical ? 0 : panels.popouts.height * extra

            panel: panels.popoutsWrapper
            deformAmount: panels.popouts.isDetached ? 0.05 : panels.popouts.hasCurrent ? 0.15 : 0.1
            x: panels.popoutsWrapper.x + panels.popouts.x + panels.x - (root.barIsLeft ? extraWidth : 0)
            y: panels.popoutsWrapper.y + panels.popouts.y + panels.y - (root.barIsTop ? extraHeight : 0)
            implicitWidth: panels.popouts.width + extraWidth
            implicitHeight: panels.popouts.height + extraHeight

            Behavior on extra {
                Anim {}
            }
        }
    }

    DrawerVisibilities {
        id: visibilities

        Component.onCompleted: Visibilities.load(root.screen, this)
    }

    Interactions {
        id: interactions

        screen: root.screen
        popouts: panels.popouts
        visibilities: visibilities
        panels: panels
        bar: bar
        borderThickness: root.borderLayoutThickness
        fullscreen: root.hasFullscreen

        Panels {
            id: panels

            screen: root.screen
            visibilities: visibilities
            fullscreen: root.hasFullscreen
            bar: bar
            borderThickness: root.borderThickness

            utilities.horizontalStretch: (sidebarBg.rawDeformMatrix.m11 - 1) / 2 + 1
            utilities.deformMatrix: utilsBg.rawDeformMatrix

            dashboard.transform: Matrix4x4 {
                matrix: dashBg.deformMatrix
            }
            launcher.transform: Matrix4x4 {
                matrix: launcherBg.deformMatrix
            }
            session.transform: Matrix4x4 {
                matrix: sessionBg.deformMatrix
            }
            sidebar.transform: Matrix4x4 {
                matrix: sidebarBg.deformMatrix
            }
            osd.transform: Matrix4x4 {
                matrix: osdBg.deformMatrix
            }
            notifications.transform: Matrix4x4 {
                matrix: notifsBg.deformMatrix
            }
            utilities.transform: Matrix4x4 {
                matrix: utilsBg.deformMatrix
            }
            popouts.transform: Matrix4x4 {
                matrix: popoutBg.deformMatrix
            }
        }

        BarWrapper {
            id: bar

            anchors.top: (root.barIsVertical || root.barIsTop) ? parent.top : undefined
            anchors.bottom: (root.barIsVertical || root.barIsBottom) ? parent.bottom : undefined
            anchors.left: (root.barIsLeft || !root.barIsVertical) ? parent.left : undefined
            anchors.right: (root.barIsRight || !root.barIsVertical) ? parent.right : undefined

            screen: root.screen
            visibilities: visibilities
            popouts: panels.popouts

            fullscreen: root.hasFullscreen
            forceVisible: root.arranging

            Component.onCompleted: Visibilities.bars.set(root.screen, this)
        }
    }

    component PanelBg: BlobRect {
        required property Item panel
        property real deformAmount: 0.15

        group: blobGroup
        x: panels.x + panel.x
        y: panels.y + panel.y
        implicitWidth: panel.width
        implicitHeight: panel.height
        radius: Tokens.rounding.extraLarge
        deformScale: (deformAmount * Config.appearance.deformScale) / 10000
    }
}
