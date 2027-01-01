pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Bluetooth
import Quickshell.Services.UPower
import Caelestia.Config
import qs.components
import qs.services
import qs.utils
import "Nearest.js" as Nearest

StyledRect {
    id: root

    property bool vertical: true
    property color colour: Colours.palette.m3secondary
    readonly property alias items: icons
    readonly property real gap: Tokens.spacing.medium / 2

    property bool animationsReady: false

    function iconAt(x: real, y: real): Item {
        return Nearest.itemAt([...icons.children].filter(c => c.name), x - icons.x, y - icons.y, vertical); // qmllint disable missing-property
    }

    // Ordered ids of enabled icons from the backend list. The old installed
    // plugin lacks `status.statusIcons`, so this degrades to [] (no icons).
    readonly property var enabledIcons: ((GlobalConfig.bar.status.statusIcons ?? []).filter(e => e.enabled).map(e => e.id))

    Timer {
        interval: 350
        running: true
        repeat: false
        onTriggered: root.animationsReady = true
    }

    color: Colours.tPalette.m3surfaceContainer
    radius: Tokens.rounding.full

    clip: true
    readonly property real length: (vertical ? icons.implicitHeight : icons.implicitWidth) + Tokens.padding.medium * 2 - (root.enabledIcons.includes("lockStatus") && !Hypr.capsLock && !Hypr.numLock ? gap : 0)

    implicitWidth: vertical ? Tokens.sizes.bar.innerWidth : length
    implicitHeight: vertical ? length : Tokens.sizes.bar.innerWidth

    StatusLine {
        id: icons

        vertical: root.vertical
        width: root.vertical ? root.width : implicitWidth
        height: root.vertical ? implicitHeight : root.height
        x: root.vertical ? 0 : root.width - width - Tokens.padding.medium
        y: root.vertical ? root.height - height - Tokens.padding.medium : 0

        rowSpacing: root.gap

        // Microphone, camera and screen, only while an app uses them
        WrappedLoader {
            name: "inuse"
            active: GlobalConfig.bar.status.inUse && InUse.active.length > 0

            sourceComponent: StatusLine {
                vertical: root.vertical
                rowSpacing: root.gap

                Repeater {
                    model: InUse.active.length

                    MaterialIcon {
                        required property int index

                        text: InUse.iconOf(InUse.active[index]?.kind ?? "")
                        color: Colours.palette.m3primary
                        fill: 1
                    }
                }
            }
        }

        // Focus timer, only while it is used
        WrappedLoader {
            name: "focustimer"
            active: FocusTimer.active

            sourceComponent: StatusLine {
                vertical: root.vertical
                rowSpacing: 0

                MaterialIcon {
                    Layout.alignment: Qt.AlignCenter
                    animate: true
                    text: FocusTimer.paused ? "timer_pause" : FocusTimer.icon
                    color: root.colour
                }

                StyledText {
                    Layout.alignment: Qt.AlignCenter
                    text: FocusTimer.minutesLeft
                    color: root.colour
                    font: Tokens.font.mono.small
                }
            }
        }

        // Lock keys status
        WrappedLoader {
            name: "lockstatus"
            active: root.enabledIcons.includes("lockStatus")

            sourceComponent: StatusLine {
                vertical: root.vertical
                rowSpacing: 0

                Item {
                    implicitWidth: Hypr.capsLock || root.vertical ? capslockIcon.implicitWidth : 0
                    implicitHeight: Hypr.capsLock || !root.vertical ? capslockIcon.implicitHeight : 0

                    MaterialIcon {
                        id: capslockIcon

                        anchors.centerIn: parent

                        scale: Hypr.capsLock ? 1 : 0.5
                        opacity: Hypr.capsLock ? 1 : 0

                        text: "keyboard_capslock_badge"
                        color: root.colour

                        Behavior on opacity {
                            enabled: root.animationsReady
                            Anim {
                                type: Anim.DefaultEffects
                            }
                        }

                        Behavior on scale {
                            enabled: root.animationsReady
                            Anim {}
                        }
                    }

                    Behavior on implicitWidth {
                        enabled: root.animationsReady
                        Anim {}
                    }

                    Behavior on implicitHeight {
                        enabled: root.animationsReady
                        Anim {}
                    }
                }

                Item {
                    readonly property real apart: Hypr.capsLock && Hypr.numLock ? root.gap : 0

                    Layout.topMargin: root.vertical ? apart : 0
                    Layout.leftMargin: root.vertical ? 0 : apart

                    implicitWidth: Hypr.numLock || root.vertical ? numlockIcon.implicitWidth : 0
                    implicitHeight: Hypr.numLock || !root.vertical ? numlockIcon.implicitHeight : 0

                    MaterialIcon {
                        id: numlockIcon

                        anchors.centerIn: parent

                        scale: Hypr.numLock ? 1 : 0.5
                        opacity: Hypr.numLock ? 1 : 0

                        text: "looks_one"
                        color: root.colour

                        Behavior on opacity {
                            enabled: root.animationsReady
                            Anim {
                                type: Anim.DefaultEffects
                            }
                        }

                        Behavior on scale {
                            enabled: root.animationsReady
                            Anim {}
                        }
                    }

                    Behavior on implicitWidth {
                        enabled: root.animationsReady
                        Anim {}
                    }

                    Behavior on implicitHeight {
                        enabled: root.animationsReady
                        Anim {}
                    }
                }
            }
        }

        // Audio icon (emits "audiopopout" — Content.qml's canonical audio popout name)
        WrappedLoader {
            name: "audiopopout"
            active: root.enabledIcons.includes("audio")

            sourceComponent: MaterialIcon {
                animate: true
                text: Icons.getVolumeIcon(Audio.volume, Audio.muted)
                color: root.colour
            }
        }

        // Microphone icon (opens shared audio popout via "mic" entry in Content.qml)
        WrappedLoader {
            name: "mic"
            active: root.enabledIcons.includes("microphone")

            sourceComponent: MaterialIcon {
                animate: true
                text: Icons.getMicVolumeIcon(Audio.sourceVolume, Audio.sourceMuted)
                color: root.colour
            }
        }

        // Keyboard layout icon
        WrappedLoader {
            name: "kblayout"
            active: root.enabledIcons.includes("kbLayout")

            sourceComponent: StyledText {
                animate: true
                text: Hypr.kbLayout
                color: root.colour
                font: Tokens.font.mono.medium
            }
        }

        // Network icon (single "network" list entry; ethernet gets its own popout)
        WrappedLoader {
            name: "network"
            active: root.enabledIcons.includes("network") && !Nmcli.activeEthernet

            sourceComponent: MaterialIcon {
                animate: true
                text: Nmcli.active ? Icons.getNetworkIcon(Nmcli.active.strength ?? 0) : "wifi_off"
                color: root.colour
            }
        }

        // Ethernet icon
        WrappedLoader {
            name: "ethernet"
            active: root.enabledIcons.includes("network") && Nmcli.activeEthernet

            sourceComponent: MaterialIcon {
                animate: true
                text: "cable"
                color: root.colour
            }
        }

        // Bluetooth section
        WrappedLoader {
            Layout.preferredWidth: implicitWidth
            Layout.preferredHeight: implicitHeight

            name: "bluetooth"
            active: root.enabledIcons.includes("bluetooth")

            sourceComponent: StatusLine {
                vertical: root.vertical
                rowSpacing: root.gap

                // Bluetooth icon
                MaterialIcon {
                    animate: true
                    text: {
                        if (!Bluetooth.defaultAdapter?.enabled) // qmllint disable unresolved-type
                            return "bluetooth_disabled";
                        if (Bluetooth.devices.values.some(d => d.connected)) // qmllint disable unresolved-type
                            return "bluetooth_connected";
                        return "bluetooth";
                    }
                    color: root.colour
                }

                // Connected bluetooth devices
                Repeater {
                    model: ScriptModel {
                        values: Bluetooth.devices.values.filter(d => d.state !== BluetoothDeviceState.Disconnected) // qmllint disable unresolved-type
                    }

                    MaterialIcon {
                        id: device

                        required property BluetoothDevice modelData

                        animate: true
                        text: Icons.getBluetoothIcon(modelData?.icon)
                        color: root.colour
                        fill: 1

                        SequentialAnimation on opacity {
                            running: device.modelData?.state !== BluetoothDeviceState.Connected // qmllint disable unresolved-type
                            alwaysRunToEnd: true
                            loops: Animation.Infinite

                            Anim {
                                from: 1
                                to: 0
                                duration: Tokens.anim.durations.large
                                easing: Tokens.anim.standardAccel
                            }
                            Anim {
                                from: 0
                                to: 1
                                duration: Tokens.anim.durations.large
                                easing: Tokens.anim.standardDecel
                            }
                        }
                    }
                }
            }

            Behavior on Layout.preferredWidth {
                enabled: root.animationsReady
                Anim {}
            }

            Behavior on Layout.preferredHeight {
                enabled: root.animationsReady
                Anim {}
            }
        }

        // Battery icon
        WrappedLoader {
            name: "battery"
            active: root.enabledIcons.includes("battery")

            sourceComponent: MaterialIcon {
                animate: true
                text: {
                    if (!UPower.displayDevice.isLaptopBattery) {
                        if (PowerProfiles.profile === PowerProfile.PowerSaver)
                            return "energy_savings_leaf";
                        if (PowerProfiles.profile === PowerProfile.Performance)
                            return "rocket_launch";
                        return "balance";
                    }
                    return Icons.getBatteryIcon(UPower.displayDevice.percentage, [UPowerDeviceState.Charging, UPowerDeviceState.FullyCharged, UPowerDeviceState.PendingCharge].includes(UPower.displayDevice.state));
                }
                color: !UPower.onBattery || UPower.displayDevice.percentage > 0.2 ? root.colour : Colours.palette.m3error
                fill: 1
            }
        }
    }

    component WrappedLoader: Loader {
        required property string name

        asynchronous: true
        Layout.alignment: Qt.AlignCenter
        visible: active
    }
}
