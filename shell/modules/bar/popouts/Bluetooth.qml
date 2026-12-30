import qs.modules.surfaces
pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Bluetooth
import Caelestia.Config
import qs.components
import qs.components.controls
import qs.components.misc
import qs.services
import qs.utils

ColumnLayout {
    id: root

    required property PopoverBroker popouts

    width: TextSize.wide(Tokens.sizes.bar.bluetoothWidth)
    spacing: Tokens.spacing.small

    PopoutHeader {
        Layout.fillWidth: true
        Layout.rightMargin: Tokens.padding.extraSmall
        title: qsTr("Bluetooth")
        switchable: Bluetooth.defaultAdapter !== null // qmllint disable unresolved-type
        checked: Bluetooth.defaultAdapter?.enabled ?? false // qmllint disable unresolved-type
        onToggled: on => {
            const adapter = Bluetooth.defaultAdapter; // qmllint disable unresolved-type
            if (adapter)
                adapter.enabled = on;
        }
    }

    Toggle {
        visible: Bluetooth.defaultAdapter?.enabled ?? false // qmllint disable unresolved-type
        label: qsTr("Search for devices")
        checked: Bluetooth.defaultAdapter?.discovering ?? false // qmllint disable unresolved-type
        toggle.onToggled: {
            const adapter = Bluetooth.defaultAdapter; // qmllint disable unresolved-type
            if (adapter)
                adapter.discovering = checked;
        }
    }

    StyledText {
        Layout.topMargin: Tokens.spacing.small
        Layout.rightMargin: Tokens.padding.extraSmall
        text: {
            const devices = Bluetooth.devices.values; // qmllint disable unresolved-type
            const adapter = Bluetooth.defaultAdapter; // qmllint disable unresolved-type
            if (!adapter)
                return qsTr("No Bluetooth adapter found");
            if (adapter.state === BluetoothAdapterState.Blocked) // qmllint disable unresolved-type
                return qsTr("Blocked by a switch or airplane mode");
            if (!adapter.enabled)
                return qsTr("Bluetooth is off");
            let available = qsTr("Devices: %1").arg(devices.length);
            const connected = devices.reduce((total, d) => total + d.connected, 0);
            if (connected > 0)
                available += qsTr(" (%1 connected)").arg(connected);
            return available;
        }
        Layout.fillWidth: true
        wrapMode: Text.WordWrap
        color: Colours.palette.m3onSurfaceVariant
        font: Tokens.font.body.small
    }

    Repeater {
        model: ScriptModel {
            // Connected/paired devices first, then devices that report their own name, and unnamed ones last
            values: [...Bluetooth.devices.values].sort((a, b) => (b.connected - a.connected) || (b.paired - a.paired) || (!a.deviceName - !b.deviceName) || a.name.localeCompare(b.name)).slice(0, 5) // qmllint disable unresolved-type
        }

        RowLayout {
            id: device

            required property BluetoothDevice modelData
            readonly property bool loading: modelData.state === BluetoothDeviceState.Connecting || modelData.state === BluetoothDeviceState.Disconnecting // qmllint disable unresolved-type

            BluetoothAttempt {
                id: attempt

                tried: device.modelData
            }

            Layout.fillWidth: true
            Layout.rightMargin: Tokens.padding.extraSmall
            spacing: Tokens.spacing.small

            opacity: 0
            scale: 0.7

            Component.onCompleted: {
                opacity = 1;
                scale = 1;
            }

            Behavior on opacity {
                Anim {
                    type: Anim.DefaultEffects
                }
            }

            Behavior on scale {
                Anim {}
            }

            MaterialIcon {
                text: Icons.getBluetoothIcon(device.modelData.icon)
            }

            StyledText {
                Layout.leftMargin: Tokens.spacing.extraSmall
                Layout.rightMargin: Tokens.spacing.extraSmall
                Layout.fillWidth: true
                text: attempt.connectFailed ? qsTr("%1: no answer").arg(device.modelData.name) : device.modelData.name
                color: attempt.connectFailed ? Colours.palette.m3error : Colours.palette.m3onSurface
                elide: Text.ElideRight
            }

            MaterialIcon {
                visible: device.modelData.batteryAvailable && device.modelData.state === BluetoothDeviceState.Connected // qmllint disable unresolved-type
                text: Icons.getBatteryIcon(device.modelData.battery)
                color: device.modelData.battery < 0.2 ? Colours.palette.m3error : Colours.palette.m3onSurfaceVariant
            }

            StyledRect {
                id: connectBtn

                implicitWidth: implicitHeight
                implicitHeight: connectIcon.implicitHeight + Tokens.padding.extraSmall

                radius: Tokens.rounding.full
                color: Qt.alpha(Colours.palette.m3primary, device.modelData.state === BluetoothDeviceState.Connected ? 1 : 0) // qmllint disable unresolved-type

                CircularIndicator {
                    anchors.fill: parent
                    running: device.loading
                }

                StateLayer {
                    accessibleName: device.modelData?.connected ? qsTr("Disconnect %1").arg(device.modelData?.name) : qsTr("Connect %1").arg(device.modelData?.name)
                    color: device.modelData.state === BluetoothDeviceState.Connected ? Colours.palette.m3onPrimary : Colours.palette.m3onSurface // qmllint disable unresolved-type
                    disabled: device.loading
                    onClicked: device.modelData.connected = !device.modelData.connected
                }

                MaterialIcon {
                    id: connectIcon

                    anchors.centerIn: parent
                    animate: true
                    text: device.modelData.connected ? "link_off" : "link"
                    color: device.modelData.state === BluetoothDeviceState.Connected ? Colours.palette.m3onPrimary : Colours.palette.m3onSurface // qmllint disable unresolved-type

                    opacity: device.loading ? 0 : 1

                    Behavior on opacity {
                        Anim {
                            type: Anim.DefaultEffects
                        }
                    }
                }
            }

            Loader {
                visible: status === Loader.Ready
                asynchronous: true
                active: device.modelData.paired
                sourceComponent: Item {
                    implicitWidth: connectBtn.implicitWidth
                    implicitHeight: connectBtn.implicitHeight

                    StateLayer {
                        accessibleName: qsTr("Forget %1").arg(device.modelData?.name) ?? ""
                        radius: Tokens.rounding.full
                        onClicked: device.modelData.forget()
                    }

                    MaterialIcon {
                        anchors.centerIn: parent
                        text: "delete"
                    }
                }
            }
        }
    }

    PopoutSettings {
        Layout.fillWidth: true
        Layout.topMargin: Tokens.spacing.medium
        popouts: root.popouts
        place: "bluetooth"
    }

    component Toggle: RowLayout {
        required property string label
        property alias checked: toggle.checked
        property alias toggle: toggle

        Layout.fillWidth: true
        Layout.rightMargin: Tokens.padding.extraSmall
        spacing: Tokens.spacing.medium

        StyledText {
            Layout.fillWidth: true
            text: parent.label
        }

        StyledSwitch {
            id: toggle

            Accessible.name: parent.label
        }
    }
}
