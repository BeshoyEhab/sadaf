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

    // Keep awake may be on its own here, when the others are switched off
    readonly property var quickToggles: QuickToggles.list.filter(t => {
        if (!t.enabled || (t.id !== "keepAwake" && !Config.utilities.cards.quickToggles))
            return false;
        return t.id !== "vpn" || GlobalConfig.utilities.vpn.provider.some(p => typeof p === "object" ? (p.enabled === true) : false);
    })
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
                Accessible.name: qsTr("Night light strength")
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

    component QuickToggleRow: ColumnLayout {
        id: toggleRow

        property var model: []

        Layout.fillWidth: true
        spacing: Tokens.spacing.extraSmall

        ButtonRow {
            Layout.fillWidth: true
            spacing: Tokens.spacing.small

            Repeater {
                model: toggleRow.model

                delegate: DelegateChooser {
                    role: "id"

                    DelegateChoice {
                        roleValue: "wifi"
                        delegate: Toggle {
                            icon: "wifi"
                            tooltip: QuickToggles.names.wifi
                            checked: Nmcli.wifiEnabled
                            onClicked: Nmcli.toggleWifi()
                        }
                    }
                    DelegateChoice {
                        roleValue: "bluetooth"
                        delegate: Toggle {
                            icon: "bluetooth"
                            tooltip: QuickToggles.names.bluetooth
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
                            tooltip: QuickToggles.names.mic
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
                            tooltip: QuickToggles.names.settings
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
                            tooltip: QuickToggles.names.gameMode
                            checked: GameMode.enabled
                            onClicked: GameMode.enabled = !GameMode.enabled
                        }
                    }
                    DelegateChoice {
                        roleValue: "eco"
                        delegate: Toggle {
                            icon: "energy_savings_leaf"
                            tooltip: QuickToggles.names.eco
                            checked: PowerSaver.ecoActive
                            onClicked: PowerSaver.ecoActive ? PowerSaver.disable() : PowerSaver.enable()
                        }
                    }
                    DelegateChoice {
                        roleValue: "nightLight"
                        delegate: Toggle {
                            icon: "nightlight"
                            tooltip: QuickToggles.names.nightLight
                            checked: NightLight.active
                            onClicked: NightLight.toggle()
                        }
                    }
                    DelegateChoice {
                        roleValue: "dnd"
                        delegate: Toggle {
                            icon: "notifications_off"
                            tooltip: QuickToggles.names.dnd
                            checked: Notifs.dnd
                            onClicked: Notifs.dnd = !Notifs.dnd
                        }
                    }
                    DelegateChoice {
                        roleValue: "keepAwake"
                        delegate: Toggle {
                            icon: "coffee"
                            tooltip: IdleInhibitor.enabled ? qsTr("Keep awake, active since %1").arg(Qt.formatTime(IdleInhibitor.enabledSince, GlobalConfig.services.useTwelveHourClock ? "hh:mm a" : "hh:mm")) : QuickToggles.names.keepAwake
                            checked: IdleInhibitor.enabled
                            onClicked: IdleInhibitor.enabled = !IdleInhibitor.enabled
                        }
                    }
                    DelegateChoice {
                        roleValue: "vpn"
                        delegate: Toggle {
                            icon: "vpn_key"
                            tooltip: QuickToggles.names.vpn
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

        // Each name may use half of the gap on both sides of its button
        RowLayout {
            Layout.fillWidth: true
            Layout.leftMargin: -Tokens.spacing.small / 2
            Layout.rightMargin: -Tokens.spacing.small / 2
            spacing: 0

            Repeater {
                model: toggleRow.model.length

                StyledText {
                    required property int index

                    Layout.fillWidth: true
                    Layout.preferredWidth: 1 // All the same, like the buttons above
                    horizontalAlignment: Text.AlignHCenter
                    text: QuickToggles.names[toggleRow.model[index]?.id] ?? ""
                    color: Colours.palette.m3onSurfaceVariant
                    font: Tokens.font.label.small
                    fontSizeMode: Text.HorizontalFit
                    minimumPointSize: font.pointSize * 0.8
                    elide: Text.ElideRight
                    Accessible.ignored: true // The button has the same name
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
