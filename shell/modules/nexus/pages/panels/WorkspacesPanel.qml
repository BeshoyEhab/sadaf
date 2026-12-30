import QtQuick.Layouts
import Caelestia.Config
import qs.components.controls
import qs.modules.nexus.common
import qs.services

PageBase {
    id: root

    title: qsTr("Workspaces & overview")

    ColumnLayout {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        width: root.cappedWidth
        spacing: Tokens.spacing.extraSmall / 2

        SectionHeader {
            first: true
            text: qsTr("Overview")
        }

        ToggleRow {
            first: true
            last: !Config.bar.workspaces.overviewEnabled
            text: qsTr("Use the overview")
            subtext: qsTr("All workspaces at once, with Super+Tab")
            checked: Config.bar.workspaces.overviewEnabled
            onToggled: GlobalConfig.bar.workspaces.overviewEnabled = checked
        }

        StepperRow {
            visible: Config.bar.workspaces.overviewEnabled
            label: qsTr("Rows")
            subtext: qsTr("Workspaces from top to bottom")
            value: Config.bar.workspaces.overviewRows
            from: 1
            to: 4
            stepSize: 1
            onMoved: v => GlobalConfig.bar.workspaces.overviewRows = v
        }

        StepperRow {
            visible: Config.bar.workspaces.overviewEnabled
            label: qsTr("Columns")
            subtext: qsTr("Workspaces from left to right")
            value: Config.bar.workspaces.overviewColumns
            from: 1
            to: 10
            stepSize: 1
            onMoved: v => GlobalConfig.bar.workspaces.overviewColumns = v
        }

        StepperRow {
            last: true
            visible: Config.bar.workspaces.overviewEnabled
            label: qsTr("Size")
            subtext: qsTr("Size of the previews, in %")
            value: Math.round(Config.bar.workspaces.overviewScale * 100)
            from: 10
            to: 50
            stepSize: 1
            onMoved: v => GlobalConfig.bar.workspaces.overviewScale = v / 100
        }

        SectionHeader {
            text: qsTr("On the taskbar")
        }

        StepperRow {
            first: true
            // TRANSLATORS: the number of workspaces shown on the bar
            label: qsTr("How many")
            subtext: qsTr("Workspaces shown at once")
            value: Config.bar.workspaces.shown
            from: 1
            to: 20
            stepSize: 1
            onMoved: v => GlobalConfig.bar.workspaces.shown = v
        }

        SelectRow {
            label: qsTr("Look")
            subtext: qsTr("Shapes, text or app icons")
            menuItems: [
                MenuItem {
                    text: qsTr("Shapes")
                },
                MenuItem {
                    text: qsTr("Text")
                },
                MenuItem {
                    text: qsTr("Icons")
                }
            ]
            active: menuItems[Config.bar.workspaces.displayType] ?? menuItems[1]
            onSelected: {
                const map = [0, 1, 2];
                GlobalConfig.bar.workspaces.displayType = map[menuItems.indexOf(item)] ?? 1;
            }
        }

        ToggleRow {
            text: qsTr("Show empty workspaces")
            subtext: qsTr("Also those without windows")
            checked: Config.bar.workspaces.showUnoccupied ?? true
            onToggled: GlobalConfig.bar.workspaces.showUnoccupied = checked
        }

        ToggleRow {
            text: qsTr("Icons of open windows")
            subtext: qsTr("On each workspace")
            checked: Config.bar.workspaces.showWindows
            onToggled: GlobalConfig.bar.workspaces.showWindows = checked
        }

        ToggleRow {
            last: true
            text: qsTr("Window list")
            subtext: qsTr("Right-click a workspace to see its windows")
            checked: Config.bar.workspaces.workspacePreviewEnabled ?? true
            onToggled: GlobalConfig.bar.workspaces.workspacePreviewEnabled = checked
        }

        MoreOptions {
            SectionHeader {
                text: qsTr("Marks")
            }

            ToggleRow {
                first: true
                text: qsTr("Mark the current workspace")
                checked: Config.bar.workspaces.activeIndicator
                onToggled: GlobalConfig.bar.workspaces.activeIndicator = checked
            }

            ToggleRow {
                text: qsTr("Trail when switching")
                checked: Config.bar.workspaces.activeTrail
                onToggled: GlobalConfig.bar.workspaces.activeTrail = checked
            }

            ToggleRow {
                last: true
                text: qsTr("Mark workspaces with windows")
                checked: Config.bar.workspaces.occupiedBg
                onToggled: GlobalConfig.bar.workspaces.occupiedBg = checked
            }

            SectionHeader {
                text: qsTr("App icons")
            }

            ToggleRow {
                first: true
                text: qsTr("App icons")
                subtext: qsTr("The last used app instead of a shape")
                checked: Config.bar.workspaces.showAppIcon ?? true
                onToggled: GlobalConfig.bar.workspaces.showAppIcon = checked
            }

            ToggleRow {
                text: qsTr("App icon on the current workspace")
                subtext: qsTr("Off: its label")
                checked: Config.bar.workspaces.showAppIconOnActive ?? false
                onToggled: GlobalConfig.bar.workspaces.showAppIconOnActive = checked
            }

            StepperRow {
                last: true
                // TRANSLATORS: maximum number of window icons shown per workspace
                label: qsTr("Most icons per workspace")
                value: Config.bar.workspaces.maxWindowIcons
                from: 0
                to: 20
                stepSize: 1
                onMoved: v => GlobalConfig.bar.workspaces.maxWindowIcons = v
            }

            SectionHeader {
                text: qsTr("Special workspaces")
            }

            SelectRow {
                first: true
                label: qsTr("Look of special workspaces")
                subtext: qsTr("Shapes, text or app icons")
                menuItems: [
                    MenuItem {
                        text: qsTr("Shapes")
                    },
                    MenuItem {
                        text: qsTr("Text")
                    },
                    MenuItem {
                        text: qsTr("Icons")
                    }
                ]
                active: menuItems[Config.bar.workspaces.specialDisplayType ?? 2] ?? menuItems[2]
                onSelected: {
                    const map = [0, 1, 2];
                    GlobalConfig.bar.workspaces.specialDisplayType = map[menuItems.indexOf(item)] ?? 2;
                }
            }

            ToggleRow {
                text: qsTr("App icons on special workspaces")
                subtext: qsTr("In the strip of special workspaces")
                checked: Config.bar.workspaces.showAppIconOnSpecialWorkspaces ?? true
                onToggled: GlobalConfig.bar.workspaces.showAppIconOnSpecialWorkspaces = checked
            }

            ToggleRow {
                last: true
                text: qsTr("Icons of their open windows")
                checked: Config.bar.workspaces.showWindowsOnSpecialWorkspaces
                onToggled: GlobalConfig.bar.workspaces.showWindowsOnSpecialWorkspaces = checked
            }

            SectionHeader {
                text: qsTr("Labels")
            }

            TextFieldRow {
                first: true
                label: qsTr("Empty workspace")
                subtext: qsTr("Leave empty for its number")
                value: (Config.bar.workspaces.label ?? "").trim()
                placeholderText: "1"
                maximumLength: 3
                smallField: true
                onEditingFinished: value => GlobalConfig.bar.workspaces.label = value.trim() || "  "
            }

            TextFieldRow {
                label: qsTr("Workspace with windows")
                subtext: qsTr("Leave empty for its number")
                value: (Config.bar.workspaces.occupiedLabel ?? "").trim()
                placeholderText: "󰮯"
                maximumLength: 3
                smallField: true
                onEditingFinished: value => GlobalConfig.bar.workspaces.occupiedLabel = value.trim() || "  "
            }

            TextFieldRow {
                label: qsTr("Current workspace")
                subtext: qsTr("Leave empty for its number")
                value: (Config.bar.workspaces.activeLabel ?? "").trim()
                placeholderText: "󰮯"
                maximumLength: 3
                smallField: true
                onEditingFinished: value => GlobalConfig.bar.workspaces.activeLabel = value.trim() || "  "
            }

            SelectRow {
                last: true
                label: qsTr("Capital letters")
                subtext: qsTr("In workspace names")
                menuItems: [
                    MenuItem {
                        text: qsTr("As written")
                    },
                    MenuItem {
                        text: qsTr("Uppercase")
                    },
                    MenuItem {
                        text: qsTr("Lowercase")
                    }
                ]
                active: {
                    const cap = String(Config.bar.workspaces.capitalisation ?? "preserve").toLowerCase();
                    return menuItems[cap === "upper" ? 1 : cap === "lower" ? 2 : 0];
                }
                onSelected: {
                    const map = ["preserve", "upper", "lower"];
                    GlobalConfig.bar.workspaces.capitalisation = map[menuItems.indexOf(item)] ?? "preserve";
                }
            }
        }
    }
}
