pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Services.SystemTray
import Caelestia.Config
import qs.components
import qs.services
import "Nearest.js" as Nearest

StyledRect {
    id: root

    property bool vertical: true
    readonly property alias layout: layout
    readonly property alias items: items
    readonly property alias expandIcon: expandIcon

    readonly property int padding: Config.bar.tray.background ? Tokens.padding.medium : 0
    readonly property int spacing: Config.bar.tray.background ? Tokens.spacing.small : 0

    property bool expanded

    // The number of the icon that is meant, or -1
    function indexAt(x: real, y: real): int {
        const all = [];
        for (let i = 0; i < items.count; i++)
            all.push(items.itemAt(i));
        return all.indexOf(Nearest.itemAt(all.filter(i => i), x - layout.x, y - layout.y, vertical));
    }
    property bool animationsReady: false

    Timer {
        interval: 350
        running: true
        repeat: false
        onTriggered: root.animationsReady = true
    }

    property real length: {
        if (items.count === 0)
            return 0;
        const all = vertical ? layout.implicitHeight : layout.implicitWidth;
        const arrow = vertical ? expandIcon.implicitHeight : expandIcon.implicitWidth;
        if (!Config.bar.tray.compact)
            return all + padding * 2;
        return (expanded ? arrow + all + spacing : arrow) + padding * 2;
    }

    clip: true
    visible: length > 0

    implicitWidth: vertical ? Tokens.sizes.bar.innerWidth : length
    implicitHeight: vertical ? length : Tokens.sizes.bar.innerWidth

    color: Qt.alpha(Colours.tPalette.m3surfaceContainer, (Config.bar.tray.background && items.count > 0) ? Colours.tPalette.m3surfaceContainer.a : 0)
    radius: Tokens.rounding.full

    Grid {
        id: layout

        x: root.vertical ? (root.width - width) / 2 : root.padding
        y: root.vertical ? root.padding : (root.height - height) / 2
        flow: root.vertical ? Grid.TopToBottom : Grid.LeftToRight
        rows: root.vertical ? -1 : 1
        columns: root.vertical ? 1 : -1
        spacing: Config.bar.tray.background ? Tokens.spacing.small : Tokens.spacing.medium

        opacity: root.expanded || !Config.bar.tray.compact ? 1 : 0

        add: Transition {
            enabled: root.animationsReady
            Anim {
                properties: "scale"
                from: 0
                to: 1
                easing: Tokens.anim.standardDecel
            }
        }

        move: Transition {
            enabled: root.animationsReady
            Anim {
                properties: "scale"
                to: 1
                easing: Tokens.anim.standardDecel
            }
            Anim {
                properties: "x,y"
            }
        }

        Repeater {
            id: items

            model: ScriptModel {
                values: SystemTray.items.values.filter(i => i.status !== Status.Passive && !GlobalConfig.bar.tray.hiddenIcons.includes(i.id))
            }

            TrayItem {}
        }

        Behavior on opacity {
            enabled: root.animationsReady
            Anim {
                type: Anim.DefaultEffects
            }
        }
    }

    Loader {
        id: expandIcon

        asynchronous: true

        x: root.vertical ? (root.width - width) / 2 : root.width - width
        y: root.vertical ? root.height - height : (root.height - height) / 2

        active: Config.bar.tray.compact && items.count > 0

        sourceComponent: Item {
            implicitWidth: expandIconInner.implicitWidth - (root.vertical ? 0 : Tokens.padding.small)
            implicitHeight: expandIconInner.implicitHeight - (root.vertical ? Tokens.padding.small : 0)

            MaterialIcon {
                id: expandIconInner

                property real inset: Config.bar.tray.background ? Tokens.padding.extraSmall : -Tokens.padding.extraSmall

                x: root.vertical ? (parent.width - width) / 2 : parent.width - width - inset
                y: root.vertical ? parent.height - height - inset : (parent.height - height) / 2
                text: "expand_less"
                fontStyle: Tokens.font.icon.large
                rotation: (root.expanded ? 180 : 0) - (root.vertical ? 0 : 90)

                Behavior on rotation {
                    enabled: root.animationsReady
                    Anim {}
                }

                Behavior on inset {
                    enabled: root.animationsReady
                    Anim {}
                }
            }
        }
    }

    Behavior on length {
        enabled: root.animationsReady
        Anim {}
    }
}
