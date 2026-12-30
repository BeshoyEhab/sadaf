pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Caelestia.Config
import qs.components
import qs.components.effects
import qs.services
import "../KeyboardArea.js" as KeyboardArea
import qs.modules.drawers

MouseArea {
    id: root

    enum Side {
        Top,
        Bottom,
        Left,
        Right
    }

    required property Item attachTo
    property int attachSideX: Menu.Right
    property int attachSideY: Menu.Bottom
    property int thisSideX: Menu.Right
    property int thisSideY: Menu.Top
    property real marginX
    property real marginY

    property list<MenuItem> items
    property MenuItem active: items[0] ?? null
    property bool expanded

    property bool keyboardNav
    property bool openedByKey
    property Item openedFrom

    signal itemSelected(item: MenuItem)

    function focusItem(index: int): void {
        const layer = repeater.itemAt((index + items.length) % items.length)?.children[0] as StateLayer;
        if (!layer)
            return;
        layer.pointerFocus = !openedByKey;
        layer.forceActiveFocus(Qt.PopupFocusReason);
    }

    function moveFrom(index: int, by: int): void {
        openedByKey = true;
        focusItem(index + by);
    }

    onExpandedChanged: {
        if (expanded) {
            keyboardNav = KeyboardArea.contains(attachTo);
            if (!keyboardNav)
                return;
            openedFrom = Window.activeFocusItem;
            openedByKey = (openedFrom as StateLayer)?.keyFocus ?? false;
            Qt.callLater(() => focusItem(Math.max(0, items.indexOf(active))));
        } else if (openedFrom) {
            const layer = openedFrom as StateLayer;
            openedFrom.forceActiveFocus(Qt.PopupFocusReason);
            if (layer)
                layer.pointerFocus = !openedByKey;
            openedFrom = null;
        }
    }

    Keys.onEscapePressed: expanded = false

    anchors.fill: parent

    enabled: expanded
    onClicked: expanded = false

    opacity: expanded ? 1 : 0
    visible: expanded

    Behavior on opacity {
        Anim {
            type: Anim.DefaultEffects
        }
    }

    // There is no window yet while this is made, and none any more once its
    // screen is switched off. The menu then stays where it is.
    Binding {
        readonly property Item host: {
            const win = QsWindow.window;
            const contentWin = win as ContentWindow; // If inside the drawer content window, put it inside the interaction wrapper so hover works
            return contentWin ? contentWin.interactionWrapper : ((win as QsWindow)?.contentItem ?? null);
        }

        target: root
        property: "parent"
        value: host
        when: host !== null
        restoreMode: Binding.RestoreNone
    }

    TransformWatcher {
        id: watcher

        a: root.parent
        b: root.attachTo
    }

    Elevation {
        id: menu

        x: {
            watcher.transform; // mapToItem is not reactive so this forces updates
            const item = root.attachTo;
            let off = root.attachSideX === Menu.Left ? 0 : item.width;
            if (root.thisSideX === Menu.Right)
                off -= width;
            return item.mapToItem(root.parent, off, 0).x + root.marginX;
        }
        y: {
            watcher.transform; // mapToItem is not reactive so this forces updates
            const item = root.attachTo;
            let off = root.attachSideY === Menu.Top ? 0 : item.height;
            if (root.thisSideY === Menu.Bottom)
                off -= height;
            return item.mapToItem(root.parent, 0, off).y + root.marginY;
        }

        radius: Tokens.rounding.large
        level: 2

        implicitWidth: Math.max(200, column.implicitWidth + column.anchors.margins * 2)
        implicitHeight: column.implicitHeight + column.anchors.margins * 2

        transform: Scale {
            yScale: root.expanded ? 1 : 0.1
            origin.y: root.thisSideY === Menu.Bottom ? menu.height : 0

            Behavior on yScale {
                Anim {}
            }
        }

        MouseArea {
            anchors.fill: parent
            hoverEnabled: true
            onWheel: e => e.accepted = true
        }

        StyledRect {
            anchors.fill: parent
            radius: parent.radius
            color: Colours.palette.m3surfaceContainerLow

            ColumnLayout {
                id: column

                anchors.fill: parent
                anchors.margins: Tokens.padding.extraSmall
                spacing: 0

                Repeater {
                    id: repeater

                    model: root.items

                    StyledRect {
                        id: item

                        required property int index
                        required property MenuItem modelData
                        readonly property bool active: modelData === root?.active

                        Layout.fillWidth: true
                        implicitWidth: menuOptionRow.implicitWidth + Tokens.padding.medium * 2
                        implicitHeight: menuOptionRow.implicitHeight + Tokens.padding.medium * 2

                        radius: active ? Tokens.rounding.medium : Tokens.rounding.extraSmall
                        topLeftRadius: index === 0 ? Tokens.rounding.medium : radius
                        topRightRadius: index === 0 ? Tokens.rounding.medium : radius
                        bottomLeftRadius: index === repeater?.count - 1 ? Tokens.rounding.medium : radius
                        bottomRightRadius: index === repeater?.count - 1 ? Tokens.rounding.medium : radius

                        color: Qt.alpha(Colours.palette.m3tertiaryContainer, active ? 1 : 0)

                        Behavior on radius {
                            Anim {}
                        }

                        StateLayer {
                            accessibleName: item.modelData?.text ?? ""
                            Keys.onUpPressed: root.moveFrom(item.index, -1)
                            Keys.onDownPressed: root.moveFrom(item.index, 1)
                            Keys.onTabPressed: root.moveFrom(item.index, 1)
                            Keys.onBacktabPressed: root.moveFrom(item.index, -1)

                            topLeftRadius: parent.topLeftRadius
                            topRightRadius: parent.topRightRadius
                            bottomLeftRadius: parent.bottomLeftRadius
                            bottomRightRadius: parent.bottomRightRadius

                            color: item.active ? Colours.palette.m3onTertiaryContainer : Colours.palette.m3onSurface
                            disabled: !root.expanded
                            onClicked: {
                                root.itemSelected(item.modelData);
                                root.active = item.modelData;
                                item.modelData.clicked();
                                root.expanded = false;
                            }
                        }

                        RowLayout {
                            id: menuOptionRow

                            anchors.fill: parent
                            anchors.margins: Tokens.padding.medium
                            spacing: Tokens.spacing.small

                            MaterialIcon {
                                Layout.alignment: Qt.AlignVCenter
                                text: item.modelData?.icon ?? ""
                                color: item.active ? Colours.palette.m3onTertiaryContainer : Colours.palette.m3onSurfaceVariant
                            }

                            StyledText {
                                Layout.alignment: Qt.AlignVCenter
                                Layout.fillWidth: true
                                text: item.modelData?.text ?? ""
                                color: item.active ? Colours.palette.m3onTertiaryContainer : Colours.palette.m3onSurface
                            }

                            Loader {
                                asynchronous: true
                                Layout.alignment: Qt.AlignVCenter
                                active: item.modelData?.trailingIcon.length > 0
                                visible: active

                                sourceComponent: MaterialIcon {
                                    text: item.modelData.trailingIcon
                                    color: item.active ? Colours.palette.m3onTertiaryContainer : Colours.palette.m3onSurfaceVariant
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
