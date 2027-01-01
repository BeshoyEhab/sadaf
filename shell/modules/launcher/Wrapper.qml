pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Caelestia.Config
import qs.components
import qs.services
import qs.modules.launcher.services

Item {
    id: root

    required property ShellScreen screen
    required property DrawerVisibilities visibilities
    required property var panels
    property real widthFactor: 1

    // Opening during the startup load used to show a partial list that then
    // re-sorted under the cursor. Once the cached first rows exist the launcher
    // opens immediately on them; otherwise (first run after install) it waits
    // for the DB. See Apps.previewReady.
    readonly property bool shouldBeActive: visibilities.launcher && Config.launcher.enabled && (Apps.settled || Apps.previewReady)

    readonly property real maxHeight: {
        let max = panels.height;
        // Only when they face each other; otherwise one of them closes
        if (visibilities.dashboard && !PanelPlaces.isSide("dashboard") && !PanelPlaces.isSide("launcher"))
            max -= panels.dashboard.nonAnimHeight;
        return max;
    }

    property real offsetScale: shouldBeActive ? 0 : 1
    readonly property real gap: 5

    onShouldBeActiveChanged: {
        if (shouldBeActive)
            implicitHeight = Qt.binding(() => content.implicitHeight);
        else
            implicitHeight = implicitHeight;
    }

    visible: offsetScale < 1
    implicitHeight: content.implicitHeight
    implicitWidth: content.implicitWidth || 630
    opacity: 1 - offsetScale

    Component.onCompleted: Qt.callLater(() => Apps)

    Behavior on offsetScale {
        PanelAnim {}
    }

    Loader {
        id: content

        anchors.top: parent.top
        anchors.horizontalCenter: parent.horizontalCenter

        active: root.shouldBeActive || root.visible

        sourceComponent: Content {
            visibilities: root.visibilities
            panels: root.panels
            maxHeight: root.maxHeight
            widthFactor: root.widthFactor
        }
    }
}
