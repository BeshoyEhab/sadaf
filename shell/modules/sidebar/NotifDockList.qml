pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Caelestia.Components
import Caelestia.Config
import qs.components
import qs.services
import "../../services/NotifHistory.js" as NotifHistory

LazyListView {
    id: root

    required property Props props
    required property Flickable container
    required property DrawerVisibilities visibilities
    property string clearPhase: "idle"

    // Names only; each group loads its own notifications once it is near the screen
    readonly property var seen: new Map()
    readonly property var groups: NotifHistory.groups(Notifs.notClosed, Notifs.older, seen)
    readonly property var olderCounts: {
        const counts = {};
        for (const g of groups)
            counts[g.app] = g.older;
        return counts;
    }

    // The app that starts each section, as { app: title }. Apps are in the order
    // of their newest notification, so every section is one run of them.
    readonly property var sections: {
        const today = new Date(Notifs.now).setHours(0, 0, 0, 0);
        const titles = {};
        let last = "";
        for (const g of groups) {
            const title = g.time >= today ? qsTr("Today") : qsTr("Earlier");
            if (title !== last)
                titles[g.app] = title;
            last = title;
        }
        return titles;
    }

    anchors.left: parent?.left
    anchors.right: parent?.right
    implicitHeight: contentHeight

    spacing: Tokens.spacing.small
    readyDelay: 1
    cacheBuffer: 400
    asynchronous: true

    onViewportAdjustNeeded: d => {
        if (contentYAnim.running)
            contentYAnim.complete();
        contentYAnim.to = Math.max(0, container.contentY + d);
        contentYAnim.start();
    }

    useCustomViewport: true
    viewport: Qt.rect(0, container.contentY, width, container.height)

    removeDuration: Tokens.anim.durations.normal

    model: ScriptModel {
        values: {
            const map = new Map(root.groups.map(g => [g.app, null]));
            // Those still fading out
            for (const n of Notifs.list)
                map.set(n.appName, null);
            return [...map.keys()];
        }
    }

    delegate: Component {
        Item {
            id: entry

            required property int index
            required property string modelData

            readonly property bool closed: notifInner.total === 0
            readonly property string section: root.sections[modelData] ?? ""
            readonly property real headerHeight: section ? header.implicitHeight + Tokens.spacing.small : 0

            LazyListView.trackViewport: !notifInner.expanded && notifInner.nonAnimHeight < notifInner.implicitHeight
            LazyListView.preferredHeight: closed ? 0 : headerHeight + notifInner.nonAnimHeight
            LazyListView.visibleHeight: headerHeight + notifInner.implicitHeight
            implicitHeight: headerHeight + notifInner.implicitHeight

            opacity: LazyListView.removing || closed || LazyListView.adding ? 0 : 1
            scale: LazyListView.removing || closed ? 0.6 : LazyListView.adding ? 0 : 1

            StyledText {
                id: header

                anchors.left: parent.left
                anchors.leftMargin: Tokens.padding.small
                visible: entry.section !== ""
                text: entry.section
                color: Colours.palette.m3onSurfaceVariant
                font: Tokens.font.label.large
            }

            MouseArea {
                id: notif

                property int startY

                function closeAll(): void {
                    Notifs.clearApp(entry.modelData);
                }

                y: entry.headerHeight
                width: parent.width
                height: notifInner.implicitHeight

                hoverEnabled: true
                cursorShape: pressed ? Qt.ClosedHandCursor : undefined
                acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                preventStealing: true
                enabled: !entry.closed

                drag.target: this
                drag.axis: Drag.XAxis

                onPressed: event => {
                    startY = event.y;
                    if (event.button === Qt.RightButton)
                        notifInner.toggleExpand(!notifInner.expanded);
                    else if (event.button === Qt.MiddleButton)
                        closeAll();
                }
                onPositionChanged: event => {
                    if (pressed) {
                        const diffY = event.y - startY;
                        if (Math.abs(diffY) > Config.notifs.expandThreshold)
                            notifInner.toggleExpand(diffY > 0);
                    }
                }
                onReleased: event => {
                    if (Math.abs(x) < width * Config.notifs.clearThreshold)
                        x = 0;
                    else
                        closeAll();
                }

                NotifGroup {
                    id: notifInner

                    modelData: entry.modelData
                    props: root.props
                    container: root.container
                    visibilities: root.visibilities
                    clearPhase: root.clearPhase
                    hovered: notif.containsMouse
                    olderCount: root.olderCounts[entry.modelData] ?? 0
                    onClearRequested: notif.closeAll()
                }

                Behavior on x {
                    Anim {}
                }
            }

            Behavior on y {
                enabled: entry.LazyListView.ready

                Anim {}
            }

            Behavior on opacity {
                Anim {
                    type: Anim.DefaultEffects
                }
            }

            Behavior on scale {
                Anim {}
            }
        }
    }

    Anim {
        id: contentYAnim

        target: root.container
        property: "contentY"
    }
}
