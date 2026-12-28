pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Caelestia.Config
import qs.components
import qs.components.controls
import qs.services
import qs.modules.nexus.common

PageBase {
    id: root

    title: qsTr("Updates")

    property bool checking: false
    property string busyAction: ""
    property string lastCheck: ""
    property string statusText: ""
    property bool scriptAvailable: false

    function finish(message: string): void {
        checking = false;
        lastCheck = new Date().toLocaleString(Qt.locale(), Locale.ShortFormat);
        statusText = message;
    }

    function describeCheck(exitCode: int, output: string): string {
        const values = {};
        for (const line of output.trim().split("\n")) {
            const split = line.indexOf("=");
            if (split > 0)
                values[line.slice(0, split)] = line.slice(split + 1);
        }
        if (exitCode === 0)
            return qsTr("Up to date");
        if (exitCode !== 1)
            return qsTr("Could not check for updates: %1").arg(values.ERROR ?? qsTr("unknown error"));

        const parts = [];
        const behind = parseInt(values.BEHIND ?? "0");
        if (behind > 0)
            parts.push(qsTr("%n commit(s) behind", "", behind));
        if (values.PLUGINS_STALE === "true")
            parts.push(qsTr("plugin source changed"));
        return parts.length > 0 ? parts.join(", ") : qsTr("Updates available");
    }

    // The installer prints the reason on its last "[x]" line.
    function describeFailure(title: string, output: string): string {
        const reason = output.trim().split("\n").filter(l => l.startsWith("[x]")).pop();
        return reason ? `${title}: ${reason.slice(3).trim()}` : title;
    }

    Component.onCompleted: scriptCheckProc.running = true

    ColumnLayout {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        width: root.cappedWidth
        spacing: Tokens.spacing.extraSmall / 2

        Process {
            id: scriptCheckProc

            command: ["sh", "-c", "test -x ~/.config/quickshell/caelestia/scripts/update.sh"]
            onExited: exitCode => root.scriptAvailable = exitCode === 0
        }

        // --check exits 0 = up to date, 1 = updates, 2 = could not tell.
        Process {
            id: updateCheckProc

            command: ["sh", "-c", "exec ~/.config/quickshell/caelestia/scripts/update.sh --check"]
            stdout: StdioCollector {
                id: checkOutput
            }
            onExited: exitCode => root.finish(root.describeCheck(exitCode, checkOutput.text))
        }

        Process {
            id: updateRunProc

            command: ["sh", "-c", "exec ~/.config/quickshell/caelestia/scripts/update.sh --non-interactive 2>&1"]
            stdout: StdioCollector {
                id: updateOutput
            }
            onExited: exitCode => root.finish(exitCode === 0 ? qsTr("Update complete") : root.describeFailure(qsTr("Update failed"), updateOutput.text))
        }

        Process {
            id: deployRunProc

            command: ["sh", "-c", "exec ~/.config/quickshell/caelestia/scripts/install.sh --non-interactive --no-install 2>&1"]
            stdout: StdioCollector {
                id: deployOutput
            }
            onExited: exitCode => root.finish(exitCode === 0 ? qsTr("Deployment complete") : root.describeFailure(qsTr("Deployment failed"), deployOutput.text))
        }

        SectionHeader {
            first: true
            text: qsTr("Repository status")
        }

        InfoRow {
            first: true
            last: !root.scriptAvailable
            label: root.scriptAvailable ? (root.statusText || qsTr("custom-caelestia")) : qsTr("Repository not configured")
            value: root.scriptAvailable ? (root.lastCheck !== "" ? qsTr("Last checked: %1").arg(root.lastCheck) : "") : qsTr("Run install.sh first")
        }

        ConnectedRect {
            visible: !root.scriptAvailable
            Layout.fillWidth: true
            last: true
            implicitHeight: notConfiguredLayout.implicitHeight + notConfiguredLayout.anchors.margins * 2

            RowLayout {
                id: notConfiguredLayout

                anchors.fill: parent
                anchors.margins: Tokens.padding.medium
                anchors.leftMargin: Tokens.padding.largeIncreased
                anchors.rightMargin: Tokens.padding.largeIncreased
                spacing: Tokens.spacing.medium

                MaterialIcon {
                    text: "info"
                    color: Colours.palette.m3error
                    fontStyle: Tokens.font.icon.medium
                }

                StyledText {
                    Layout.fillWidth: true
                    text: qsTr("The update scripts are not available. Please run install.sh from the repository to set up the configuration.")
                    color: Colours.palette.m3onSurfaceVariant
                    font: Tokens.font.body.small
                    wrapMode: Text.WordWrap
                }
            }
        }

        SectionHeader {
            text: qsTr("Actions")
        }

        RowButton {
            first: true
            icon: "refresh"
            text: qsTr("Check for updates")
            subtext: root.busyAction === "check" ? root.statusText : ""
            disabled: root.checking
            onClicked: {
                root.checking = true;
                root.busyAction = "check";
                root.statusText = qsTr("Checking...");
                updateCheckProc.running = true;
            }
        }

        RowButton {
            icon: "download"
            text: qsTr("Update repository")
            subtext: root.busyAction === "update" ? root.statusText : ""
            disabled: root.checking
            onClicked: {
                root.checking = true;
                root.busyAction = "update";
                root.statusText = qsTr("Updating...");
                updateRunProc.running = true;
            }
        }

        RowButton {
            icon: "folder_special"
            text: qsTr("Deploy configurations")
            subtext: root.busyAction === "deploy" ? root.statusText : ""
            disabled: root.checking
            onClicked: {
                root.checking = true;
                root.busyAction = "deploy";
                root.statusText = qsTr("Deploying...");
                deployRunProc.running = true;
            }
        }

        RowButton {
            last: true
            icon: "restart_alt"
            text: qsTr("Reload shell")
            disabled: root.checking
            onClicked: {
                // Detached: this kills the shell that is running the command.
                Quickshell.execDetached(["sh", "-c", "qs kill -c caelestia; sleep 0.5; exec qs -c caelestia -n -d"]);
            }
        }

        SectionHeader {
            text: qsTr("Information")
        }

        InfoRow {
            first: true
            last: true
            label: qsTr("custom-caelestia combines the Caelestia shell with fast keybinds and utilities.")
        }
    }
}
