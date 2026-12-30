import QtQuick
import Quickshell.Bluetooth

// Whether the last try to connect or pair a device came to nothing: Bluetooth itself only
// says "not connected" again.
Connections {
    id: root

    required property BluetoothDevice tried
    property bool connecting
    property bool pairing
    property bool connectFailed
    property bool pairFailed

    target: tried

    function onStateChanged(): void {
        const state = tried.state;
        if (state === BluetoothDeviceState.Connecting) // qmllint disable unresolved-type
            connectFailed = false;
        else
            connectFailed = connecting && state === BluetoothDeviceState.Disconnected; // qmllint disable unresolved-type
        connecting = state === BluetoothDeviceState.Connecting; // qmllint disable unresolved-type
    }

    function onPairingChanged(): void {
        pairFailed = pairing && !tried.pairing && !tried.paired;
        pairing = tried.pairing;
    }

    function onPairedChanged(): void {
        if (tried.paired)
            pairFailed = false;
    }
}
