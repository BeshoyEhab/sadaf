pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Caelestia.Config
import qs.components
import qs.components.controls
import qs.services
import qs.modules.nexus.common

PageBase {
    id: root

    title: qsTr("Launcher")

    ColumnLayout {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        width: root.cappedWidth
        spacing: Tokens.spacing.extraSmall / 2

        SectionHeader {
            first: true
            text: qsTr("General")
        }

        ToggleRow {
            first: true
            text: qsTr("Use the launcher")
            checked: Config.launcher.enabled
            onToggled: GlobalConfig.launcher.enabled = checked
        }

        ToggleRow {
            last: true
            text: qsTr("Open on hover")
            subtext: qsTr("Open when the mouse reaches the screen edge")
            checked: Config.launcher.showOnHover
            onToggled: GlobalConfig.launcher.showOnHover = checked
        }

        SectionHeader {
            text: qsTr("Results")
        }

        ToggleRow {
            first: true
            text: qsTr("Find open windows")
            subtext: qsTr("Type part of a title or app name to jump to it")
            checked: GlobalConfig.launcher.showWindows
            onToggled: GlobalConfig.launcher.showWindows = checked
        }

        ToggleRow {
            text: qsTr("Find files")
            subtext: qsTr("Files and folders in your home folder, from 3 letters")
            checked: GlobalConfig.launcher.showFiles
            onToggled: GlobalConfig.launcher.showFiles = checked
        }

        ToggleRow {
            text: qsTr("Calculate while typing")
            subtext: qsTr("Show the result of sums such as 2+3*4")
            checked: GlobalConfig.launcher.calcAutoDetect
            onToggled: GlobalConfig.launcher.calcAutoDetect = checked
        }

        ToggleRow {
            last: true
            text: qsTr("Most used apps first")
            checked: GlobalConfig.launcher.sortByFrequency
            onToggled: GlobalConfig.launcher.sortByFrequency = checked
        }

        MoreOptions {
            SectionHeader {
                text: qsTr("Keys and actions")
            }

            TextFieldRow {
                first: true
                id: prefixRow

                label: qsTr("Action prefix")
                subtext: qsTr("Type it first to see actions instead of apps")
                errorText: qsTr("Use a symbol, not a letter or number")
                value: GlobalConfig.launcher.actionPrefix === ">" ? "" : GlobalConfig.launcher.actionPrefix // TODO: replace with empty only when not loaded once loaded state is exposed
                placeholderText: ">"
                maximumLength: 1
                smallField: true
                validate: /^[^a-zA-Z0-9\s]$/
                onEditingFinished: value => {
                    if (!field.valid)
                        return;
                    /// TODO: replace with GlobalConfig.launcher.resetOption("actionPrefix") on empty commit when reset is fixed
                    GlobalConfig.launcher.actionPrefix = value || ">";
                    if (GlobalConfig.launcher.actionPrefix === ">")
                        clear();
                }
            }

            ToggleRow {
                text: qsTr("Allow shutting down")
                subtext: qsTr("Show the actions that shut down, restart or log out")
                checked: GlobalConfig.launcher.enableDangerousActions
                onToggled: GlobalConfig.launcher.enableDangerousActions = checked
            }

            ToggleRow {
                last: true
                text: qsTr("Vim keys")
                subtext: qsTr("Move through the results with Ctrl and H, J, K or L")
                checked: GlobalConfig.launcher.vimKeybinds
                onToggled: GlobalConfig.launcher.vimKeybinds = checked
            }

            SectionHeader {
                text: qsTr("How many")
            }

            StepperRow {
                first: true
                label: qsTr("Results shown")
                value: Config.launcher.maxShown
                from: 1
                to: 20
                stepSize: 1
                onMoved: v => GlobalConfig.launcher.maxShown = v
            }

            StepperRow {
                last: true
                label: qsTr("Wallpapers shown")
                value: Config.launcher.maxWallpapers
                from: 1
                to: 30
                stepSize: 1
                onMoved: v => GlobalConfig.launcher.maxWallpapers = v
            }

            SectionHeader {
                text: qsTr("Forgive typing mistakes in")
            }

            ToggleRow {
                first: true
                text: qsTr("Apps")
                checked: GlobalConfig.launcher.useFuzzy.apps
                onToggled: GlobalConfig.launcher.useFuzzy.apps = checked
            }

            ToggleRow {
                text: qsTr("Actions")
                checked: GlobalConfig.launcher.useFuzzy.actions
                onToggled: GlobalConfig.launcher.useFuzzy.actions = checked
            }

            ToggleRow {
                text: qsTr("Colour schemes")
                checked: GlobalConfig.launcher.useFuzzy.schemes
                onToggled: GlobalConfig.launcher.useFuzzy.schemes = checked
            }

            ToggleRow {
                text: qsTr("Colour styles")
                checked: GlobalConfig.launcher.useFuzzy.variants
                onToggled: GlobalConfig.launcher.useFuzzy.variants = checked
            }

            ToggleRow {
                last: true
                text: qsTr("Wallpapers")
                checked: GlobalConfig.launcher.useFuzzy.wallpapers
                onToggled: GlobalConfig.launcher.useFuzzy.wallpapers = checked
            }

            HoverArea {
                nState: root.nState
                panel: "launcher"
                defaultEdge: "bottom"
                defaultWidth: 600
                defaultHeight: 20
            }
        }
    }
}
