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

    readonly property string installer: Updates.installer
    readonly property bool busy: Updates.running || checkProc.running || doctorProc.running || previewProc.running

    property bool scriptAvailable: true
    property string checkText
    property string lastCheck
    property list<var> commits: []
    property int moreCommits
    // Result lines of "Check for problems": { bad, text, hint }
    property list<var> findings: []
    property string doctorText
    // What "Undo last update" would do; empty until it was asked
    property string undoText
    property bool undoReady

    function describeCheck(exitCode: int, output: string): string {
        const values = {};
        const subjects = [];
        for (const line of output.trim().split("\n")) {
            const split = line.indexOf("=");
            if (line.startsWith("COMMIT="))
                subjects.push(line.slice(split + 1));
            else if (split > 0)
                values[line.slice(0, split)] = line.slice(split + 1);
        }
        const behind = parseInt(values.BEHIND ?? "0");
        root.commits = subjects.slice(0, 10).map(s => root.describeCommit(s));
        root.moreCommits = Math.max(0, behind - root.commits.length);

        if (exitCode === 0)
            return qsTr("Up to date");
        if (exitCode !== 1)
            return qsTr("Could not check for updates: %1").arg(values.ERROR ?? qsTr("unknown error"));

        const parts = [];
        if (behind > 0)
            parts.push(behind === 1 ? qsTr("1 new change") : qsTr("%1 new changes").arg(behind));
        if (values.PLUGINS_STALE === "true")
            parts.push(qsTr("the plugin needs a rebuild"));
        return parts.length > 0 ? parts.join(", ") : qsTr("Updates available");
    }

    // "fix(wifi): ask for the password" -> { kind: "Fixed", text: "Ask for the password" }
    function describeCommit(subject: string): var {
        const m = subject.match(/^(\w+)(?:\([^)]*\))?!?:\s*(.+)$/);
        const kinds = {
            feat: qsTr("New"),
            fix: qsTr("Fixed"),
            perf: qsTr("Faster"),
            release: qsTr("Version")
        };
        const text = (m ? m[2] : subject).replace(/^v(?=\d)/, "");
        return {
            kind: kinds[m?.[1]] ?? qsTr("Other"),
            text: text.charAt(0).toUpperCase() + text.slice(1)
        };
    }

    function readFindings(output: string): void {
        const found = [];
        for (const raw of output.replace(/\x1b\[[0-9;]*m/g, "").split("\n")) {
            const line = raw.trim();
            if (line.startsWith("\u2717") || line.startsWith("!"))
                found.push({
                    bad: !line.startsWith("!"),
                    text: line.slice(1).trim(),
                    hint: ""
                });
            else if (line.startsWith("\u2192") && found.length > 0)
                found[found.length - 1].hint = line.slice(1).trim();
        }
        root.findings = found;
        root.doctorText = found.length === 0 ? qsTr("No problems found") : found.some(f => f.bad) ? qsTr("Problems found, see below") : qsTr("Nothing is broken, see the notes below");
    }

    function start(action: string, args: var): void {
        root.undoReady = false;
        root.undoText = "";
        Updates.start(action, args);
    }

    ColumnLayout {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        width: root.cappedWidth
        spacing: Tokens.spacing.extraSmall / 2

        Process {
            running: true
            command: ["test", "-x", root.installer]
            onExited: exitCode => root.scriptAvailable = exitCode === 0 // qmllint disable signal-handler-parameters
        }

        // These only read; everything that changes files is Updates.start().
        // --check exits 0 = up to date, 1 = updates, 2 = could not tell.
        Process {
            id: checkProc

            command: [root.installer, "--check"]
            stdout: StdioCollector {
                id: checkOutput
            }
            onExited: exitCode => { // qmllint disable signal-handler-parameters
                root.checkText = root.describeCheck(exitCode, checkOutput.text);
                root.lastCheck = new Date().toLocaleString(Qt.locale(), Locale.ShortFormat);
            }
        }

        Process {
            id: doctorProc

            command: [root.installer, "--doctor"]
            stdout: StdioCollector {
                id: doctorOutput
            }
            onExited: root.readFindings(doctorOutput.text) // qmllint disable signal-handler-parameters
        }

        Process {
            id: previewProc

            command: [root.installer, "--rollback", "--dry-run"]
            stdout: StdioCollector {
                id: previewOutput
            }
            onExited: exitCode => { // qmllint disable signal-handler-parameters
                const when = previewOutput.text.match(/update of ([0-9-]+ [0-9:]+)/);
                const files = previewOutput.text.match(/Files:\s+(\d+)(.*)/);
                root.undoReady = exitCode === 0 && !!when;
                if (!root.undoReady)
                    root.undoText = qsTr("There is no update to undo");
                else
                    root.undoText = qsTr("Update of %1, %2 files%3. Files you edited since are kept.").arg(when[1]).arg(files?.[1] ?? "?").arg(files?.[2] ?? "");
            }
        }

        SectionHeader {
            first: true
            text: qsTr("Repository status")
        }

        InfoRow {
            first: true
            last: !root.scriptAvailable
            label: root.scriptAvailable ? (root.checkText || qsTr("custom-caelestia")) : qsTr("Repository not configured")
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
            visible: root.commits.length > 0
            text: qsTr("In this update")
        }

        Repeater {
            model: root.commits

            InfoRow {
                required property var modelData
                required property int index

                first: index === 0
                last: index === root.commits.length - 1 && root.moreCommits === 0
                label: modelData.text
                value: modelData.kind
            }
        }

        InfoRow {
            visible: root.moreCommits > 0 && root.commits.length > 0
            last: true
            label: root.moreCommits === 1 ? qsTr("and 1 more") : qsTr("and %1 more").arg(root.moreCommits)
        }

        SectionHeader {
            text: qsTr("Actions")
        }

        RowButton {
            first: true
            icon: "refresh"
            text: qsTr("Check for updates")
            subtext: checkProc.running ? qsTr("Checking…") : root.checkText
            disabled: root.busy || !root.scriptAvailable
            onClicked: checkProc.running = true
        }

        RowButton {
            icon: "download"
            text: qsTr("Update")
            subtext: Updates.describe("update") || qsTr("Download the newest version and install it")
            disabled: root.busy || !root.scriptAvailable
            onClicked: root.start("update", ["--update", "--non-interactive"])
        }

        RowButton {
            icon: "folder_special"
            text: qsTr("Install the files again")
            subtext: Updates.describe("deploy") || qsTr("Without downloading anything")
            disabled: root.busy || !root.scriptAvailable
            onClicked: root.start("deploy", ["--install", "--non-interactive", "--no-install"])
        }

        RowButton {
            last: true
            icon: "restart_alt"
            text: qsTr("Restart the shell")
            disabled: root.busy
            onClicked: {
                // Detached: this kills the shell that is running the command.
                Quickshell.execDetached(["setsid", "-f", Quickshell.shellPath("scripts/start_shell.sh"), "--restart"]);
            }
        }

        SectionHeader {
            text: qsTr("If something is wrong")
        }

        RowButton {
            first: true
            icon: "stethoscope"
            text: qsTr("Check for problems")
            subtext: doctorProc.running ? qsTr("Checking…") : root.doctorText || qsTr("Looks only, changes nothing")
            disabled: root.busy || !root.scriptAvailable
            onClicked: doctorProc.running = true
        }

        Repeater {
            model: root.findings

            InfoRow {
                required property var modelData

                icon: modelData.bad ? "error" : "info"
                label: modelData.text
                subtext: modelData.hint
            }
        }

        RowButton {
            last: !root.undoReady
            icon: "undo"
            text: qsTr("Undo last update")
            subtext: Updates.describe("undo") || (previewProc.running ? qsTr("Checking…") : root.undoText) || qsTr("Shows what it would do first")
            disabled: root.busy || !root.scriptAvailable
            onClicked: previewProc.running = true
        }

        RowButton {
            visible: root.undoReady
            last: true
            icon: "check"
            text: qsTr("Yes, undo it")
            disabled: root.busy
            onClicked: root.start("undo", ["--rollback", "--non-interactive"])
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
