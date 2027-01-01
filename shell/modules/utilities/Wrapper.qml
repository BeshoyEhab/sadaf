pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Caelestia
import Caelestia.Config
import qs.components
import qs.services
import qs.modules.sidebar as Sidebar
import qs.modules.bar.popouts as BarPopouts
import qs.utils

Item {
    id: root

    required property DrawerVisibilities visibilities
    required property Sidebar.Wrapper sidebar
    required property BarPopouts.Wrapper popouts
    property real horizontalStretch
    property real widthFactor: 1
    // In the sidebar's lower corner they are one panel
    property bool attached: true
    property matrix4x4 deformMatrix

    readonly property PersistentProperties props: PersistentProperties {
        property bool recordingListExpanded: false
        property string recordingConfirmDelete
        property string recordingMode

        reloadableId: "utilities"
    }
    readonly property bool showUtils: visibilities.utilities && Config.utilities.enabled && !(visibilities.session && Config.session.enabled)
    readonly property bool shouldBeActive: (attached && sidebar.shouldBeActive) || showUtils
    readonly property real pad: Tokens.padding.large
    readonly property real edgePad: CUtils.clamp(pad - Config.border.thickness, 0, pad) // The border is there already
    readonly property real padLeft: PanelPlaces.touches("utilities", "left") ? edgePad : pad
    readonly property real padTop: PanelPlaces.touches("utilities", "top") ? edgePad : pad
    readonly property real widthPadding: padLeft + (PanelPlaces.touches("utilities", "right") ? edgePad : pad)
    readonly property real heightPadding: padTop + (PanelPlaces.touches("utilities", "bottom") ? edgePad : pad)
    readonly property real nonAnimHeight: ((content.item as Content)?.nonAnimHeight ?? 0) + heightPadding
    // Not before the cards stand in their places, or an empty strip slides in and then jumps
    property bool laidOut
    property real offsetScale: shouldBeActive && laidOut ? 0 : 1
    readonly property real gap: 5
    property real utilLerp: showUtils ? 0 : 1
    property real sidebarLerp

    visible: offsetScale < 1 || shouldBeActive // Some cards take their size only when visible
    implicitHeight: content.implicitHeight + heightPadding
    implicitWidth: {
        const a = sidebar.width * (1 - sidebar.offsetScale) * horizontalStretch;
        const b = TextSize.wide(Tokens.sizes.utilities.width) * widthFactor;
        const t = Math.min(sidebarLerp, Math.max(0, utilLerp));
        return a * t + b * (1 - t);
    }
    opacity: 1 - offsetScale

    states: State {
        name: "attachedToSidebar"
        when: root.attached && root.sidebar.shouldBeActive

        PropertyChanges {
            root.sidebarLerp: 1
        }
    }

    transitions: [
        Transition {
            from: ""

            Anim {
                property: "sidebarLerp"
                duration: Tokens.anim.durations.expressiveDefaultSpatial / 2
                easing: Tokens.anim.standardAccel
            }
        },
        Transition {
            to: ""

            Anim {
                property: "sidebarLerp"
                duration: Tokens.anim.durations.expressiveDefaultSpatial / 2
                easing: Tokens.anim.standardDecel
            }
        }
    ]

    Behavior on offsetScale {
        PanelAnim {}
    }

    Behavior on utilLerp {
        Anim {}
    }

    FrameAnimation {
        property real lastHeight: -1
        property int still
        property real waited

        running: root.shouldBeActive && content.status === Loader.Ready && !root.laidOut
        onRunningChanged: {
            lastHeight = -1;
            still = 0;
            waited = 0;
        }
        onTriggered: {
            // Only the height resting is not enough: on a busy computer it also rests between two cards,
            // and before they are given their places
            const panel = content.item as Content;
            const placed = panel?.complete() && content.implicitHeight > panel.nonAnimHeight * 0.9;
            still = placed && content.implicitHeight === lastHeight ? still + 1 : 0;
            waited += frameTime;
            root.laidOut = still >= 2 || waited > 1; // Never stay away
            lastHeight = content.implicitHeight;
        }
    }

    // Built before it is asked for and kept. Built with the sidebar, it gets only the time that the list of
    // notifications leaves, and comes in late.
    Timer {
        id: prepare

        property bool done

        interval: 3000 // After the start of the shell
        running: Config.utilities.enabled || root.attached
        onTriggered: done = true
    }

    Loader {
        id: content

        anchors.top: parent.top
        anchors.left: parent.left
        anchors.leftMargin: root.padLeft
        anchors.topMargin: root.padTop

        asynchronous: true
        active: root.shouldBeActive || root.visible || prepare.done
        onStatusChanged: {
            if (status !== Loader.Ready)
                root.laidOut = false;
        }

        sourceComponent: Content {
            implicitWidth: root.implicitWidth - root.widthPadding
            props: root.props
            visibilities: root.visibilities
            popouts: root.popouts
            deformMatrix: root.deformMatrix
        }
    }
}
