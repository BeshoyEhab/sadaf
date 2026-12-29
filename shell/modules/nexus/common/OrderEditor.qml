import QtQuick
import QtQuick.Layouts
import Caelestia.Config
import qs.components
import qs.services

// Order and on/off of a fixed set of things. `source` is a service such as QuickToggles or
// UtilityCards: list ({ id, enabled }), names, hints, usualOrder, move, setEnabled, resetOrder.
ColumnLayout {
    id: root

    required property var source

    z: 1 // A dragged row passes over what follows
    spacing: Tokens.spacing.extraSmall / 2

    ListEditor {
        function labelFor(item: var): string {
            return root.source.names[item.id] ?? item.id;
        }

        function hintFor(item: var): string {
            return root.source.hints[item.id] ?? "";
        }

        function toggledFor(item: var): bool {
            return item.enabled;
        }

        z: 1
        first: true
        last: root.source.usualOrder
        removable: false
        values: root.source.list
        onItemMoved: (from, to) => root.source.move(from, to)
        onItemToggled: (index, checked) => root.source.setEnabled(root.source.list[index].id, checked)
    }

    RowButton {
        visible: !root.source.usualOrder
        last: true
        icon: "restart_alt"
        text: qsTr("Back to the usual order")
        onClicked: root.source.resetOrder()
    }
}
