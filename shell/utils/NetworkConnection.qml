pragma Singleton

import QtQuick
import Quickshell.Io
import Caelestia
import qs.services

/**
 * Joining Wi-Fi networks, shared by the bar and the settings app.
 *
 * NetworkConnection.handleConnect(network, null, network => {
 *     // show a password field, then call connectWithPassword(network, ...)
 * });
 */
QtObject {
    id: root

    // The attempt is over: connected, failed, or waiting for a password.
    signal finished(ssid: string)

    // Prints "yes" when a saved profile for this SSID has connected before. One
    // that never did usually has no password: NetworkManager keeps the profile
    // of a failed attempt.
    readonly property string knownScript: `
        set -e
        ids=$(nmcli -t -f UUID,TYPE,TIMESTAMP connection show | sed -n 's/^\\([^:]*\\):802-11-wireless:[1-9][0-9]*$/\\1/p')
        [ -n "$ids" ] || { echo no; exit 0; }
        ssids=$(nmcli -e no -g 802-11-wireless.ssid connection show $ids)
        if printf '%s\\n' "$ssids" | grep -Fxq -- "$1"; then echo yes; else echo no; fi`

    readonly property Component knownCheck: Component {
        Process {
            id: check

            property var onResult

            // If the check itself fails, try to connect: that still asks when
            // NetworkManager says a password is missing.
            stdout: StdioCollector {
                onStreamFinished: {
                    check.onResult(text.trim() !== "no");
                    check.destroy(1000);
                }
            }
        }
    }

    /**
     * Connect to a network from the list.
     *
     * The current connection stays up until there is something to connect with;
     * NetworkManager switches over by itself.
     *
     * @param network The network (ssid, bssid, isSecure, security)
     * @param session Unused, kept for upstream's callers
     * @param onPasswordNeeded function(network), called when a password is needed
     */
    function handleConnect(network, session, onPasswordNeeded): void {
        if (!network)
            return;

        // A copy: the list entry is destroyed when a scan no longer sees it.
        const target = {
            ssid: network.ssid,
            bssid: network.bssid,
            isSecure: network.isSecure,
            security: network.security
        };

        // Company logins (802.1X) and OWE do not take a plain password.
        const takesPassword = target.isSecure && /WPA|WEP/.test(target.security) && !target.security.includes("802.1X");
        if (!takesPassword) {
            root.connectToNetwork(target, null);
            return;
        }

        knownCheck.createObject(root, {
            command: ["sh", "-c", root.knownScript, "sh", target.ssid],
            onResult: known => {
                if (known)
                    root.connectToNetwork(target, onPasswordNeeded);
                else
                    root.askPassword(target, onPasswordNeeded);
            },
            running: true
        });
    }

    function askPassword(network, onPasswordNeeded): void {
        root.finished(network.ssid);
        if (onPasswordNeeded)
            onPasswordNeeded(network);
        else
            root.reportFailure(network.ssid);
    }

    function reportFailure(ssid: string): void {
        Toaster.toast(qsTr("Could not connect"), qsTr("Connecting to %1 failed").arg(ssid), "wifi_off");
    }

    function connectToNetwork(network, onPasswordNeeded): void {
        let done = false; // Nmcli can report one result twice
        Nmcli.connectToNetwork(network.ssid, "", network.bssid, result => {
            if (done)
                return;
            done = true;

            if (result.needsPassword && onPasswordNeeded) {
                root.askPassword(network, onPasswordNeeded);
                return;
            }
            root.finished(network.ssid);
            if (!result.success)
                root.reportFailure(network.ssid);
        });
    }

    /**
     * Connect to a wireless network with a provided password.
     * Used by password dialogs when the user has already entered a password.
     *
     * @param network The network object to connect to (must have ssid, bssid properties)
     * @param password The password to use for connection
     * @param onResult Optional callback function(result) called with connection result
     */
    function connectWithPassword(network, password, onResult): void {
        if (!network) {
            return;
        }

        Nmcli.connectToNetwork(network.ssid, password || "", network.bssid || "", onResult || null);
    }
}
