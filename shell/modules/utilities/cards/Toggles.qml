pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell.Bluetooth
import Caelestia.Components
import Caelestia.Config
import qs.components
import qs.components.controls
import qs.services
import qs.utils
import qs.modules.nexus
import qs.modules.bar.popouts as BarPopouts

StyledRect {
    id: root

    required property DrawerVisibilities visibilities
    required property BarPopouts.Wrapper popouts

    // Read GlobalConfig, NOT Config: once this key exists in shell.json
    // the per-screen overlay shadows it and stops syncing global writes,
    // so the drawer would never add/remove buttons after a Nexus change.
    // Array.from tolerates non-array list wrappers where Array.isArray
    // would read everything as off.
    readonly property var quickToggles: {
        const seenIds = new Set();
        const all = GlobalConfig.utilities.quickToggles;
        const list = all && Config.utilities.cards.quickToggles ? Array.from(all) : [];

        const shown = list.filter(item => {
            if (!(item.enabled ?? true))
                return false;

            if (seenIds.has(item.id)) {
                return false;
            }

            if (item.id === "vpn") {
                return GlobalConfig.utilities.vpn.provider.some(p => typeof p === "object" ? (p.enabled === true) : false);
            }

            seenIds.add(item.id);
            return true;
        });
        // Has its own setting, from when it was a card
        if (Config.utilities.cards.keepAwake)
            shown.push({
                id: "keepAwake"
            });
        return shown;
    }
    // Up to four in a row, spread evenly: seven become 4 + 3, five 3 + 2
    readonly property var rows: {
        const all = quickToggles;
        const count = Math.ceil(all.length / 4);
        const out = [];
        let start = 0;
        for (let i = 0; i < count; i++) {
            const end = start + Math.ceil((all.length - start) / (count - i));
            out.push(all.slice(start, end));
            start = end;
        }
        return out;
    }

    Layout.fillWidth: true
    implicitHeight: layout.implicitHeight + Tokens.padding.large * 2

    radius: Tokens.rounding.large
    color: Colours.tPalette.m3surfaceContainer

    ColumnLayout {
        id: layout

        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.margins: Tokens.padding.large
        spacing: Tokens.spacing.medium

        Repeater {
            model: root.rows.length

            QuickToggleRow {
                required property int index

                model: root.rows[index] ?? []
            }
        }

        // Night light strength, only while it is on
        RowLayout {
            visible: NightLight.active && Config.utilities.cards.quickToggles
            Layout.fillWidth: true
            spacing: Tokens.spacing.medium

            MaterialIcon {
                text: "nightlight"
                color: Colours.palette.m3onSurfaceVariant
                fontStyle: Tokens.font.icon.medium
            }

            StyledSlider {
                Layout.fillWidth: true
                implicitHeight: Tokens.padding.medium * 2
                radius: Tokens.rounding.small
                value: NightLight.strength
                onInteraction: v => NightLight.setStrength(v)
            }

            StyledText {
                Layout.preferredWidth: strengthWidth.width
                horizontalAlignment: Text.AlignRight
                text: Strings.percent(NightLight.strength)
                color: Colours.palette.m3onSurfaceVariant
                font: Tokens.font.body.small
            }

            // Keeps the slider still while the number grows
            TextMetrics {
                id: strengthWidth

                text: Strings.percent(1)
                font: Tokens.font.body.small
            }
        }
    }

    component QuickToggleRow: ButtonRow {
        property alias model: repeater.model

        Layout.fillWidth: true
        spacing: Tokens.spacing.small

        Repeater {
            id: repeater

            delegate: DelegateChooser {
                role: "id"

                DelegateChoice {
                    roleValue: "wifi"
                    delegate: Toggle {
                        icon: "wifi"
                        tooltip: qsTr("Wi-Fi")
                        checked: Nmcli.wifiEnabled
                        onClicked: Nmcli.toggleWifi()
                    }
                }
                DelegateChoice {
                    roleValue: "bluetooth"
                    delegate: Toggle {
                        icon: "bluetooth"
                        tooltip: qsTr("Bluetooth")
                        checked: Bluetooth.defaultAdapter?.enabled ?? false // qmllint disable unresolved-type
                        onClicked: {
                            const adapter = Bluetooth.defaultAdapter; // qmllint disable unresolved-type
                            if (adapter)
                                adapter.enabled = !adapter.enabled;
                        }
                    }
                }
                DelegateChoice {
                    roleValue: "mic"
                    delegate: Toggle {
                        icon: "mic"
                        tooltip: qsTr("Microphone")
                        checked: !Audio.sourceMuted
                        onClicked: {
                            const audio = Audio.source?.audio;
                            if (audio)
                                audio.muted = !audio.muted;
                        }
                    }
                }
                DelegateChoice {
                    roleValue: "settings"
                    delegate: Toggle {
                        icon: "settings"
                        tooltip: qsTr("Settings")
                        inactiveOnColour: Colours.palette.m3onSurfaceVariant
                        isToggle: false
                        onClicked: {
                            root.visibilities.utilities = false;
                            WindowFactory.create();
                        }
                    }
                }
                DelegateChoice {
                    roleValue: "gameMode"
                    delegate: Toggle {
                        icon: "gamepad"
                        tooltip: qsTr("Game mode")
                        checked: GameMode.enabled
                        onClicked: GameMode.enabled = !GameMode.enabled
                    }
                }
                DelegateChoice {
                    roleValue: "eco"
                    delegate: Toggle {
                        icon: "energy_savings_leaf"
                        tooltip: qsTr("Eco mode")
                        checked: PowerSaver.ecoActive
                        onClicked: PowerSaver.ecoActive ? PowerSaver.disable() : PowerSaver.enable()
                    }
                }
                DelegateChoice {
                    roleValue: "nightLight"
                    delegate: Toggle {
                        icon: "nightlight"
                        tooltip: qsTr("Night light")
                        checked: NightLight.active
                        onClicked: NightLight.toggle()
                    }
                }
                DelegateChoice {
                    roleValue: "dnd"
                    delegate: Toggle {
                        icon: "notifications_off"
                        tooltip: qsTr("Do not disturb")
                        checked: Notifs.dnd
                        onClicked: Notifs.dnd = !Notifs.dnd
                    }
                }
                DelegateChoice {
                    roleValue: "keepAwake"
                    delegate: Toggle {
                        icon: "coffee"
                        tooltip: IdleInhibitor.enabled ? qsTr("Keep awake, active since %1").arg(Qt.formatTime(IdleInhibitor.enabledSince, GlobalConfig.services.useTwelveHourClock ? "hh:mm a" : "hh:mm")) : qsTr("Keep awake")
                        checked: IdleInhibitor.enabled
                        onClicked: IdleInhibitor.enabled = !IdleInhibitor.enabled
                    }
                }
                DelegateChoice {
                    roleValue: "vpn"
                    delegate: Toggle {
                        icon: "vpn_key"
                        tooltip: qsTr("VPN")
                        checked: VPN.connected && VPN.status.state !== "needs-auth" && VPN.status.state !== "error"
                        enabled: !VPN.connecting
                        isToggle: VPN.status.state !== "needs-auth" && VPN.status.state !== "error"
                        inactiveOnColour: Colours.palette.m3onSurfaceVariant
                        onClicked: VPN.toggle()
                    }
                }
            }
        }
    }

    component Toggle: IconButton {
        inactiveColour: Colours.layer(Colours.palette.m3surfaceContainerHighest, 2)
        fillWidth: true
        isToggle: true
        isRound: true
        shapeMorph: true
    }
}
