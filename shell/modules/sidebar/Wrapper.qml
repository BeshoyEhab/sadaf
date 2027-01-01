pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Caelestia
import Caelestia.Config
import qs.components
import qs.utils

Item {
    id: root

    required property DrawerVisibilities visibilities
    readonly property Props props: Props {}
    // True when it opens at the left edge
    property bool dockLeft: false
    property real widthFactor: 1
    readonly property int sidePad: Tokens.padding.large

    readonly property bool shouldBeActive: visibilities.sidebar && Config.sidebar.enabled
    property real offsetScale: shouldBeActive ? 0 : 1
    readonly property real gap: Tokens.spacing.extraSmall
    // The utilities panel continues it at the bottom
    property bool continued: true

    visible: offsetScale < 1
    implicitWidth: Math.round(TextSize.wide(Tokens.sizes.sidebar.width) * widthFactor)
    opacity: 1 - offsetScale

    Behavior on offsetScale {
        PanelAnim {}
    }

    Loader {
        id: content

        anchors.top: parent.top
        anchors.bottom: parent.bottom
        x: root.dockLeft ? root.width - width - root.sidePad : root.sidePad
        anchors.margins: CUtils.clamp(root.sidePad - Config.border.thickness, 0, root.sidePad)
        anchors.bottomMargin: root.continued ? 0 : anchors.margins

        active: root.shouldBeActive || root.visible

        sourceComponent: Content {
            implicitWidth: root.implicitWidth - root.sidePad - content.anchors.margins
            props: root.props
            visibilities: root.visibilities
        }
    }
}
