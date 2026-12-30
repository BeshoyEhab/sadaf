import QtQuick.Layouts
import Caelestia.Config
import qs.components.controls
import qs.utils
import qs.modules.nexus.common

PageBase {
    id: root

    readonly property list<MenuItem> textItems: [
        MenuItem {
            text: qsTr("Small")
        },
        MenuItem {
            text: qsTr("Normal")
        },
        MenuItem {
            text: qsTr("Large")
        },
        MenuItem {
            text: qsTr("Larger")
        },
        MenuItem {
            text: qsTr("Largest")
        }
    ]
    readonly property list<real> textSizes: [0.9, 1, 1.15, 1.3, 1.5]

    title: qsTr("Text & contrast")

    ColumnLayout {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        width: root.cappedWidth
        spacing: Tokens.spacing.extraSmall / 2

        SelectRow {
            first: true
            label: qsTr("Text size")
            subtext: qsTr("In the bar, the panels and Settings, not in apps")
            menuItems: root.textItems
            active: root.textItems[root.textSizes.findIndex(s => Math.abs(s - GlobalConfig.appearance.font.scale) < 0.01)] ?? null
            fallbackText: Strings.percent(GlobalConfig.appearance.font.scale)
            onSelected: item => GlobalConfig.appearance.font.scale = root.textSizes[root.textItems.indexOf(item)]
        }

        ToggleRow {
            last: true
            text: qsTr("High contrast")
            subtext: qsTr("Stronger text and borders, without transparency")
            checked: GlobalConfig.appearance.highContrast
            onToggled: GlobalConfig.appearance.highContrast = checked
        }
    }
}
