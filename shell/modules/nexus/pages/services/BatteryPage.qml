pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Caelestia.Config
import qs.components.controls
import qs.modules.nexus.common

PageBase {
    id: root

    // Charge limit in %; 0 while unknown, or if this laptop has none
    property int limit
    // Another program's service that sets a limit too
    property string limitedBy
    property string limitError

    readonly property list<int> levels: [60, 70, 80, 90, 100]
    readonly property list<MenuItem> levelItems: [
        MenuItem {
            text: "60%"
        },
        MenuItem {
            text: "70%"
        },
        MenuItem {
            text: "80%"
        },
        MenuItem {
            text: "90%"
        },
        MenuItem {
            text: qsTr("No limit")
        }
    ]

    title: qsTr("Battery")
    isSubPage: true

    ColumnLayout {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        width: root.cappedWidth
        spacing: Tokens.spacing.extraSmall / 2

        Process {
            id: getProc

            running: true
            command: [Quickshell.shellPath("scripts/battery_limit.sh"), "get"]
            stdout: StdioCollector {
                onStreamFinished: {
                    root.limit = parseInt(text.match(/LIMIT=(\d+)/)?.[1] ?? "0");
                    root.limitedBy = text.match(/OTHER=(.+)/)?.[1] ?? "";
                    // The menu marks what was clicked; show what is really set
                    limitRow.active = Qt.binding(() => root.levelItems[root.levels.indexOf(root.limit)] ?? null);
                }
            }
        }

        Process {
            id: setProc

            stdout: StdioCollector {
                id: setOut
            }
            onExited: exitCode => { // qmllint disable signal-handler-parameters
                root.limitError = exitCode === 0 ? "" : setOut.text.trim() || qsTr("The level was not changed");
                getProc.running = true;
            }
        }

        SectionHeader {
            first: true
            visible: root.limit > 0
            text: qsTr("Battery health")
        }

        SelectRow {
            id: limitRow

            visible: root.limit > 0
            first: true
            last: true
            label: qsTr("Stop charging at")
            subtext: {
                if (setProc.running)
                    return qsTr("Waiting for the password window…");
                if (root.limitError)
                    return root.limitError;
                if (root.limitedBy)
                    return qsTr("%1 sets a limit too; this one wins").arg(root.limitedBy);
                return qsTr("80% makes a battery last more years");
            }
            menuItems: root.levelItems
            active: root.levelItems[root.levels.indexOf(root.limit)] ?? null
            fallbackText: `${root.limit}%`
            onSelected: item => {
                if (setProc.running)
                    return;
                setProc.command = [Quickshell.shellPath("scripts/battery_limit.sh"), "set", root.levels[root.levelItems.indexOf(item)].toString()];
                setProc.running = true;
            }
        }

        SectionHeader {
            first: root.limit === 0
            text: qsTr("Warning levels")
        }

        StepperRow {
            first: true
            label: qsTr("Low battery warning")
            subtext: qsTr("Show a warning when battery drops below this level (%)")
            value: GlobalConfig.general.battery.warningLevel
            from: 5
            to: 50
            stepSize: 1
            onMoved: v => GlobalConfig.general.battery.warningLevel = Math.round(v)
        }

        StepperRow {
            last: true
            label: qsTr("Critical battery warning")
            subtext: qsTr("Show an urgent alert when battery drops below this level (%)")
            value: GlobalConfig.general.battery.criticalLevel
            from: 1
            to: 30
            stepSize: 1
            onMoved: v => GlobalConfig.general.battery.criticalLevel = Math.round(v)
        }

        SectionHeader {
            text: qsTr("Auto actions")
        }

        StepperRow {
            last: true
            label: qsTr("Hibernate level")
            subtext: qsTr("Automatically hibernate when battery drops below this level (%)")
            value: GlobalConfig.general.battery.hibernateLevel
            from: 1
            to: 10
            stepSize: 1
            onMoved: v => GlobalConfig.general.battery.hibernateLevel = Math.round(v)
        }
    }
}
