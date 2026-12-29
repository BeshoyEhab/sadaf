pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Caelestia.Config
import qs.components
import qs.services
import qs.modules.nexus.common

PageBase {
    id: root

    title: qsTr("Utilities")
    isSubPage: true

    ColumnLayout {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        width: root.cappedWidth
        spacing: Tokens.spacing.extraSmall / 2

        // General
        SectionHeader {
            first: true
            text: qsTr("General")
        }

        ToggleRow {
            first: true
            last: true
            text: qsTr("Use the utilities panel")
            subtext: qsTr("Show the utilities panel")
            checked: Config.utilities.enabled
            onToggled: GlobalConfig.utilities.enabled = checked
        }

        // Cards
        SectionHeader {
            text: qsTr("Cards")
        }

        StyledText {
            Layout.fillWidth: true
            Layout.leftMargin: Tokens.padding.small
            Layout.bottomMargin: Tokens.spacing.small
            text: qsTr("Drag to change the order, or press Alt with the up or down arrow.")
            color: Colours.palette.m3onSurfaceVariant
            font: Tokens.font.label.small
            wrapMode: Text.WordWrap
        }

        ListEditor {
            function labelFor(item: var): string {
                return UtilityCards.names[item.id] ?? item.id;
            }

            function hintFor(item: var): string {
                return UtilityCards.hints[item.id] ?? "";
            }

            function toggledFor(item: var): bool {
                return item.enabled;
            }

            z: 1
            first: true
            last: UtilityCards.usualOrder
            removable: false
            values: UtilityCards.list
            onItemMoved: (from, to) => UtilityCards.move(from, to)
            onItemToggled: (index, checked) => UtilityCards.setEnabled(UtilityCards.list[index].id, checked)
        }

        RowButton {
            visible: !UtilityCards.usualOrder
            last: true
            icon: "restart_alt"
            text: qsTr("Back to the usual order")
            onClicked: UtilityCards.resetOrder()
        }

        // Quick toggles
        SectionHeader {
            text: qsTr("Quick toggles")
        }

        ListEditor {
            function labelFor(item: var): string {
                return QuickToggles.names[item.id] ?? item.id;
            }

            function hintFor(item: var): string {
                return QuickToggles.hints[item.id] ?? "";
            }

            function toggledFor(item: var): bool {
                return item.enabled;
            }

            z: 1
            first: true
            last: QuickToggles.usualOrder
            removable: false
            values: QuickToggles.list
            onItemMoved: (from, to) => QuickToggles.move(from, to)
            onItemToggled: (index, checked) => QuickToggles.setEnabled(QuickToggles.list[index].id, checked)
        }

        RowButton {
            visible: !QuickToggles.usualOrder
            last: true
            icon: "restart_alt"
            text: qsTr("Back to the usual order")
            onClicked: QuickToggles.resetOrder()
        }
    }
}
