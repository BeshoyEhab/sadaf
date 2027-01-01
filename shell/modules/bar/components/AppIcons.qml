pragma ComponentBehavior: Bound

import QtQuick
import Quickshell.Widgets
import Caelestia.Config
import qs.components
import qs.services
import qs.modules.launcher.services
import qs.modules.surfaces
import "Nearest.js" as Nearest

// Pinned and open apps. Click: open, or go through its windows. Middle click: one more
// window. Right click, or resting on it: its windows and the pin.
Item {
    id: root

    required property PopoverBroker popovers
    required property Item space // What the popout measures its place in, null in a widget window
    property bool vertical: true
    // Around an icon. It ends where the icons end, so that the bar's gaps look even
    readonly property int cellPadding: Tokens.padding.extraSmall
    readonly property int iconSize: Tokens.font.body.small.pointSize * 2
    readonly property int hidden: OpenApps.list.length - OpenApps.shown

    function iconAt(x: real, y: real): Item {
        return Nearest.itemAt([...grid.children].filter(c => c.app), x - grid.x, y - grid.y, vertical); // qmllint disable missing-property
    }

    function showDetails(icon: Item): void {
        const id = icon.app.id; // qmllint disable missing-property
        if (popovers.currentName === "app") {
            popovers.cancelPending();
            popovers.cancelClose();
            popovers.anchorItem = icon;
        } else {
            // Moved on to the next icon before it opened
            if (popovers.pendingAnchor !== icon)
                popovers.cancelPending();
            popovers.request("app", icon, space);
        }
        OpenApps.selected = id;
    }

    visible: OpenApps.shown > 0
    implicitWidth: visible ? grid.implicitWidth - (vertical ? 0 : cellPadding * 2) : 0
    implicitHeight: visible ? grid.implicitHeight - (vertical ? cellPadding * 2 : 0) : 0

    Grid {
        id: grid

        anchors.centerIn: parent
        flow: root.vertical ? Grid.TopToBottom : Grid.LeftToRight
        rows: root.vertical ? -1 : 1
        columns: root.vertical ? 1 : -1
        spacing: Tokens.spacing.extraSmall

        Repeater {
            model: OpenApps.shown

            Item {
                id: icon

                required property int index
                // The bar goes before its icons when a screen is switched off
                readonly property int size: root?.iconSize ?? 0
                readonly property bool vertical: root?.vertical ?? true
                readonly property var app: OpenApps.list[index] ?? null
                readonly property int length: size + (root?.cellPadding ?? 0) * 2
                readonly property int windows: app?.windows.length ?? 0
                readonly property bool active: OpenApps.isActive(app)

                implicitWidth: icon.vertical ? Tokens.sizes.bar.innerWidth : icon.length
                implicitHeight: icon.vertical ? icon.length : Tokens.sizes.bar.innerWidth

                StateLayer {
                    accessibleName: icon.windows > 0 ? qsTr("%1, open").arg(OpenApps.nameOf(icon.app)) : OpenApps.nameOf(icon.app)
                    radius: Tokens.rounding.small
                    acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
                    onClicked: event => {
                        if (event?.button === Qt.RightButton)
                            root.showDetails(icon);
                        else if (icon.windows > 0 && event?.button !== Qt.MiddleButton)
                            OpenApps.focusNext(icon.app);
                        else
                            Apps.start(OpenApps.entry(icon.app?.id ?? ""));
                    }
                }

                IconImage {
                    anchors.centerIn: parent
                    implicitSize: icon.size
                    source: OpenApps.iconOf(icon.app)
                }

                // Open: a dot. In front: a line.
                StyledRect {
                    property real length: icon.active ? icon.size * 0.6 : 4

                    x: !icon.vertical ? (parent.width - width) / 2 : GlobalConfig.bar.positioningEdge === 1 ? parent.width - width : 0
                    y: icon.vertical ? (parent.height - height) / 2 : GlobalConfig.bar.positioningEdge === 2 ? 0 : parent.height - height
                    implicitWidth: icon.vertical ? 3 : length
                    implicitHeight: icon.vertical ? length : 3
                    radius: Tokens.rounding.full
                    color: icon.active ? Colours.palette.m3primary : Colours.palette.m3onSurfaceVariant
                    opacity: icon.windows > 0 ? 1 : 0

                    Behavior on length {
                        Anim {}
                    }

                    Behavior on opacity {
                        Anim {
                            type: Anim.DefaultEffects
                        }
                    }
                }
            }
        }

        StyledText {
            visible: root.hidden > 0
            width: root.vertical ? Tokens.sizes.bar.innerWidth : implicitWidth
            height: root.vertical ? implicitHeight : Tokens.sizes.bar.innerWidth
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            text: qsTr("+%1").arg(root.hidden)
            color: Colours.palette.m3onSurfaceVariant
            font: Tokens.font.label.small
        }
    }
}
