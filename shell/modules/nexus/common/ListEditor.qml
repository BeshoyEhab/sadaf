pragma ComponentBehavior: Bound

import "../../../components/KeyboardArea.js" as KeyboardArea
import QtQuick
import QtQuick.Layouts
import Quickshell
import Caelestia.Config
import qs.components
import qs.components.controls
import qs.components.effects
import qs.services

ListView {
    id: root

    property alias values: valuesModel.values
    property bool first
    property bool last
    property bool removable: true
    property bool switchable: true

    signal itemMoved(from: int, to: int)
    signal itemRemoved(index: int)
    signal itemToggled(index: int, checked: bool)

    function labelFor(item: var): string {
        return item.label;
    }

    function toggledFor(item: var): bool {
        return false;
    }

    function hintFor(item: var): string {
        return "";
    }

    // Again even when it has the keyboard already, so that Settings scrolls to it
    function focusRow(index: int): void {
        forceLayout();
        const row = itemAtIndex(index);
        if (!row)
            return;
        row.focus = false;
        row.forceActiveFocus(Qt.TabFocusReason);
    }

    function dampOvershoot(overshoot: real, maxOvershoot: real): real {
        return overshoot / (1 + overshoot / maxOvershoot);
    }

    // A change goes to the config and comes back as new values, sometimes later and with
    // new rows. Until then the numbers of the rows are the old ones.
    property bool waiting

    function keepOn(row: int): void {
        waiting = true;
        settled.row = row;
        settled.restart();
    }

    function removeRow(index: int): void {
        keepOn(Math.max(0, Math.min(index, count - 2)));
        itemRemoved(index);
    }

    Connections {
        function onValuesChanged(): void {
            if (!root.waiting)
                return;
            Qt.callLater(() => {
                root.waiting = false;
                root.focusRow(settled.row);
            });
        }

        target: valuesModel
    }

    // The row slides to its new place; scroll there once it has arrived
    Timer {
        id: settled

        property int row

        interval: Tokens.anim.durations.expressiveDefaultSpatial + 50
        onTriggered: {
            root.waiting = false;
            if (root.itemAtIndex(row)?.activeFocus)
                root.focusRow(row);
        }
    }

    // One stop for Tab, which then goes through the rows as they are shown. Left to
    // itself it would follow the order in which they were made.
    activeFocusOnTab: count > 0
    onActiveFocusChanged: {
        if (activeFocus && Window.activeFocusItem === root)
            focusRow(0);
    }

    Layout.fillWidth: true
    implicitHeight: contentHeight

    spacing: Tokens.spacing.extraSmall / 2
    interactive: false

    model: DelegateModel {
        id: visualModel

        model: ScriptModel {
            id: valuesModel
        }

        delegate: ListRow {}
    }

    add: Transition {
        Anim {
            properties: "opacity"
            type: Anim.DefaultEffects
            from: 0
            to: 1
        }
    }

    remove: Transition {
        Anim {
            properties: "opacity"
            type: Anim.DefaultEffects
            to: 0
        }
    }

    move: Transition {
        Anim {
            properties: "opacity"
            type: Anim.DefaultEffects
            to: 1
        }
        Anim {
            properties: "y"
        }
    }

    displaced: Transition {
        Anim {
            properties: "opacity"
            type: Anim.DefaultEffects
            to: 1
        }
        Anim {
            properties: "y"
        }
    }

    Behavior on implicitHeight {
        Anim {}
    }

    component ListRow: Item {
        id: item

        required property var modelData
        readonly property bool keyboardOnly: true // A click does not focus it, see Nexus
        property bool held
        property point pressPos
        property int pressIndex
        property real lastMoveY

        property real topRadius: root?.first && DelegateModel.itemsIndex === 0 ? Tokens.rounding.extraLarge : Tokens.rounding.extraSmall
        property real bottomRadius: root?.last && DelegateModel.itemsIndex === root.count - 1 ? Tokens.rounding.extraLarge : Tokens.rounding.extraSmall
        property real radiusLerpProg

        function moveBy(step: int): void {
            const from = DelegateModel.itemsIndex;
            const to = from + step;
            if (to < 0 || to >= root.count)
                return;
            root.keepOn(to);
            root.itemMoved(from, to);
        }

        function flip(): void {
            if (!root.switchable)
                return;
            const at = DelegateModel.itemsIndex;
            root.keepOn(at);
            root.itemToggled(at, !enabledSwitch.checked);
        }

        function step(forward: bool): void {
            const to = DelegateModel.itemsIndex + (forward ? 1 : -1);
            settled.stop();
            if (to >= 0 && to < root.count) {
                root.focusRow(to);
                return;
            }
            let next = item;
            for (let n = 0; n < 200; n++) {
                next = next.nextItemInFocusChain(forward);
                if (next !== root && !KeyboardArea.isInside(next, root))
                    break;
            }
            next.forceActiveFocus(forward ? Qt.TabFocusReason : Qt.BacktabFocusReason);
        }

        Accessible.role: root?.switchable ? Accessible.CheckBox : Accessible.ListItem
        Accessible.name: qsTr("%1, %2 of %3").arg(label.text).arg(DelegateModel.itemsIndex + 1).arg(root?.count ?? 0)
        Accessible.description: qsTr("Alt with the up or down arrow moves it")
        Accessible.checkable: root?.switchable ?? false
        Accessible.checked: enabledSwitch.checked
        Accessible.onToggleAction: flip()
        Accessible.onPressAction: flip()

        Keys.onPressed: event => {
            const by = event.key === Qt.Key_Up ? -1 : event.key === Qt.Key_Down ? 1 : 0;
            if (root.waiting && event.key !== Qt.Key_Escape) {
                event.accepted = true; // The rows are not in their new places yet
                return;
            }
            if (by !== 0 && event.modifiers & Qt.AltModifier)
                moveBy(by);
            else if (event.key === Qt.Key_Tab || event.key === Qt.Key_Backtab)
                item.step(event.key === Qt.Key_Tab);
            else if (event.key === Qt.Key_Delete && root.removable)
                root.removeRow(DelegateModel.itemsIndex);
            else if (event.key === Qt.Key_Space || event.key === Qt.Key_Return || event.key === Qt.Key_Enter)
                flip();
            else
                return;
            event.accepted = true;
        }

        Component.onCompleted: SearchIndex.registerRow(item, () => label.text, () => hint.text)
        Component.onDestruction: SearchIndex.unregisterRow(item)

        function lerpRadius(a: real, b: real): real {
            return a + (b - a) * radiusLerpProg;
        }

        anchors.left: root?.contentItem.left
        anchors.right: root?.contentItem.right
        implicitHeight: row.implicitHeight + row.anchors.margins * 2
        z: held || returnAnim.running ? 1 : 0

        state: held ? "held" : ""

        states: State {
            name: "held"

            PropertyChanges {
                item.radiusLerpProg: 1
                placeholder.opacity: 0.1
                elevation.opacity: 1
                itemBg.color: Colours.palette.m3primaryContainer
                dragIcon.color: Colours.palette.m3onPrimaryContainer
                label.color: Colours.palette.m3onPrimaryContainer
            }
        }

        transitions: Transition {
            Anim {
                properties: "opacity,radiusLerpProg"
                type: Anim.SlowEffects
            }
            PropertyAction {
                properties: "color,inactiveOnColour"
            }
        }

        Behavior on topRadius {
            Anim {
                type: Anim.DefaultEffects
            }
        }

        Behavior on bottomRadius {
            Anim {
                type: Anim.DefaultEffects
            }
        }

        StyledRect {
            id: placeholder

            anchors.fill: parent
            color: Colours.palette.m3primary
            radius: Tokens.rounding.extraSmall
            topLeftRadius: item.topRadius
            topRightRadius: item.topRadius
            bottomLeftRadius: item.bottomRadius
            bottomRightRadius: item.bottomRadius
            opacity: 0
        }

        MouseArea {
            id: mouse

            anchors.fill: parent
            preventStealing: true

            onPressed: e => {
                returnAnim.stop();
                item.pressPos = Qt.point(e.x, e.y);
                item.pressIndex = item.DelegateModel.itemsIndex;
                item.lastMoveY = item.y;
                item.held = true;

                itemContent.x = Qt.binding(() => {
                    if (!root)
                        return 0;

                    const maxOvershoot = Tokens.padding.extraExtraLarge;
                    const x = mouse.mouseX - item.pressPos.x;
                    return root.dampOvershoot(Math.abs(x), maxOvershoot) * Math.sign(x);
                });
                itemContent.y = Qt.binding(() => {
                    if (!root)
                        return 0;

                    const maxOvershoot = Tokens.padding.extraLarge;
                    const yDiff = item.y - item.lastMoveY; // Extra offset if the y of the item changed between mouseY updates
                    const y = mouse.mouseY - item.pressPos.y - yDiff;
                    const absY = item.mapToItem(root.contentItem, 0, y).y;
                    const maxY = root.implicitHeight - item.implicitHeight;
                    if (absY < 0)
                        return y - absY - root.dampOvershoot(-absY, maxOvershoot);
                    if (absY > maxY)
                        return y - absY + maxY + root.dampOvershoot(absY - maxY, maxOvershoot);
                    return y;
                });
            }

            onPositionChanged: e => {
                item.lastMoveY = item.y;
                const absY = item.mapToItem(root.contentItem, 0, e.y).y;

                const swap = root.itemAt(0, absY);
                if (!swap || swap === item)
                    return;

                const idx = item.DelegateModel.itemsIndex;
                const swapIdx = swap.DelegateModel.itemsIndex;
                visualModel.items.move(idx, swapIdx);
            }

            onReleased: e => {
                // Break bindings
                itemContent.x = itemContent.x;
                itemContent.y = itemContent.y;
                returnAnim.start();
                item.held = false;

                const idx = item.DelegateModel.itemsIndex;
                if (idx !== item.pressIndex)
                    root.itemMoved(item.pressIndex, idx);
            }
        }

        Anim {
            id: returnAnim

            target: itemContent
            properties: "x,y"
            to: 0
        }

        Item {
            id: itemContent

            implicitWidth: item.width
            implicitHeight: item.implicitHeight

            Elevation {
                id: elevation

                anchors.fill: parent
                radius: itemBg.radius
                topLeftRadius: itemBg.topLeftRadius
                topRightRadius: itemBg.topRightRadius
                bottomLeftRadius: itemBg.bottomLeftRadius
                bottomRightRadius: itemBg.bottomRightRadius
                level: 3
                opacity: 0
            }

            StyledRect {
                id: itemBg

                anchors.fill: parent
                color: Colours.tPalette.m3surfaceContainer
                radius: item.lerpRadius(Tokens.rounding.extraSmall, Tokens.rounding.large)
                topLeftRadius: item.lerpRadius(item.topRadius, Tokens.rounding.large)
                topRightRadius: item.lerpRadius(item.topRadius, Tokens.rounding.large)
                bottomLeftRadius: item.lerpRadius(item.bottomRadius, Tokens.rounding.large)
                bottomRightRadius: item.lerpRadius(item.bottomRadius, Tokens.rounding.large)
            }

            MouseArea {
                id: stateLayer

                anchors.fill: parent
                acceptedButtons: Qt.NoButton
                hoverEnabled: true
                cursorShape: mouse.pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor

                StyledRect {
                    anchors.fill: parent
                    radius: itemBg.radius
                    topLeftRadius: itemBg.topLeftRadius
                    topRightRadius: itemBg.topRightRadius
                    bottomLeftRadius: itemBg.bottomLeftRadius
                    bottomRightRadius: itemBg.bottomRightRadius
                    color: Colours.palette.m3onSurface
                    opacity: parent.containsMouse && !item.held ? 0.08 : 0

                    Behavior on opacity {
                        Anim {
                            type: Anim.DefaultEffects
                        }
                    }
                }
            }

            RowLayout {
                id: row

                anchors.fill: parent
                anchors.margins: Tokens.padding.medium
                anchors.leftMargin: Tokens.padding.largeIncreased
                anchors.rightMargin: Tokens.padding.large

                spacing: Tokens.spacing.medium

                MaterialIcon {
                    id: dragIcon

                    text: "drag_indicator"
                    color: Qt.alpha(Colours.palette.m3onSurfaceVariant, enabledSwitch.checked ? 1 : 0.5)
                    fontStyle: Tokens.font.icon.medium
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 0

                    StyledText {
                        id: label

                        Layout.fillWidth: true
                        text: root.labelFor(item.modelData)
                        color: Qt.alpha(Colours.palette.m3onSurface, enabledSwitch.checked ? 1 : 0.5)
                        elide: Text.ElideRight
                    }

                    StyledText {
                        id: hint

                        Layout.fillWidth: true
                        visible: text !== ""
                        text: root.hintFor(item.modelData)
                        color: Colours.palette.m3onSurfaceVariant
                        font: Tokens.font.label.small
                        elide: Text.ElideRight
                    }
                }

                StyledSwitch {
                    id: enabledSwitch

                    Accessible.name: label.text

                    visible: root.switchable
                    checked: root.toggledFor(item.modelData)
                    font: Tokens.font.icon.medium
                    activeFocusOnTab: false // The row does the same
                    Accessible.ignored: true
                    onToggled: root.itemToggled(item.DelegateModel.itemsIndex, checked)
                }

                IconButton {
                    Layout.leftMargin: Tokens.spacing.large // Away from the switch
                    visible: root.removable
                    type: IconButton.Text
                    isRound: true
                    icon: "delete"
                    tooltip: qsTr("Remove")
                    inactiveOnColour: Colours.palette.m3error
                    font: Tokens.font.icon.medium
                    label.fill: 0

                    onClicked: root.itemRemoved(item.DelegateModel.itemsIndex)
                }
            }

            FocusRing {
                shown: item.activeFocus
                ringColour: Colours.palette.m3onSurface
                topLeftRadius: itemBg.topLeftRadius
                topRightRadius: itemBg.topRightRadius
                bottomLeftRadius: itemBg.bottomLeftRadius
                bottomRightRadius: itemBg.bottomRightRadius
            }
        }
    }
}
