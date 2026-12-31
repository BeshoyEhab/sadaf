pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import qs.components.controls

// One choice of a place by name, for whoever does not use the map
SelectRow {
    id: root

    required property string value
    required property list<string> values
    required property var names

    signal picked(value: string)

    // Choosing in the menu ends a binding of `active`, so it is set
    function showValue(): void {
        active = choices.instances[values.indexOf(value)] ?? null;
    }

    menuItems: choices.instances
    fallbackText: names[value] ?? ""
    onValueChanged: showValue()
    Component.onCompleted: showValue()
    onSelected: item => {
        root.picked(values[choices.instances.indexOf(item)]);
        showValue();
    }

    Variants {
        id: choices

        model: root.values

        MenuItem {
            required property string modelData

            text: root.names[modelData]
        }
    }
}
