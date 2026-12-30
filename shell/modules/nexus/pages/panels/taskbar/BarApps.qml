pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Caelestia.Config
import qs.components
import qs.services
import qs.modules.nexus.common
import qs.modules.surfaces

PageBase {
    id: root

    readonly property var pinned: GlobalConfig.bar.apps.pinned

    title: qsTr("Open and pinned apps")
    isSubPage: true

    ColumnLayout {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        width: root.cappedWidth
        spacing: Tokens.spacing.extraSmall / 2

        NavRow {
            first: true
            icon: "dashboard_customize"
            label: qsTr("Add to the taskbar")
            status: qsTr("Drag \"Open apps\" to where you want it")
            onClicked: root.nState.visit("arrange", root, () => LayoutEditor.enter() === "ok")
        }

        StepperRow {
            label: qsTr("Most icons")
            subtext: qsTr("Pinned apps come first, a number tells how many are left out")
            value: Config.bar.apps.maxShown
            from: 1
            to: 20
            stepSize: 1
            onMoved: v => GlobalConfig.bar.apps.maxShown = v
        }

        ToggleRow {
            last: true
            text: qsTr("Details on hover")
            subtext: qsTr("Windows and pin; a right click always shows them")
            checked: Config.bar.popouts.apps
            onToggled: GlobalConfig.bar.popouts.apps = checked
        }

        SectionHeader {
            text: qsTr("Pinned apps")
        }

        StyledText {
            Layout.fillWidth: true
            Layout.leftMargin: Tokens.padding.small
            Layout.bottomMargin: Tokens.spacing.small
            text: root.pinned.length > 0 ? qsTr("Drag to change the order, or press Alt with the up or down arrow.") : qsTr("None yet. Rest the mouse on an open app in the taskbar and choose Pin, or pick one in Apps.")
            color: Colours.palette.m3onSurfaceVariant
            font: Tokens.font.label.small
            wrapMode: Text.WordWrap
        }

        ListEditor {
            function labelFor(item: var): string {
                return OpenApps.entry(item)?.name ?? qsTr("%1 (not installed)").arg(item);
            }

            function toggledFor(item: var): bool {
                return true;
            }

            z: 1
            first: true
            last: true
            switchable: false
            values: root.pinned
            onItemMoved: (from, to) => {
                const list = [...root.pinned];
                list.splice(to, 0, ...list.splice(from, 1));
                GlobalConfig.bar.apps.pinned = list;
            }
            onItemRemoved: index => GlobalConfig.bar.apps.pinned = root.pinned.filter((_, i) => i !== index)
        }

        LinkRow {
            Layout.topMargin: Tokens.spacing.large
            first: true
            last: true
            nState: root.nState
            icon: "apps"
            text: qsTr("Apps")
            place: "apps"
        }
    }
}
