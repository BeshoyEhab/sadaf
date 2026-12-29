pragma Singleton

import QtQuick
import Quickshell
import Caelestia.Config
import "../utils/CardOrder.js" as CardOrder

// The buttons at the top of the utilities panel: names, order, and which are shown.
Singleton {
    id: root

    // In their usual order; `enabled` as in utilitiesconfig.hpp
    readonly property var defaults: [
        { id: "wifi", enabled: true },
        { id: "bluetooth", enabled: true },
        { id: "mic", enabled: true },
        { id: "settings", enabled: true },
        { id: "gameMode", enabled: true },
        { id: "eco", enabled: true },
        { id: "nightLight", enabled: false },
        { id: "dnd", enabled: true },
        { id: "vpn", enabled: false },
        { id: "keepAwake", enabled: true }
    ]
    readonly property var names: ({
            wifi: qsTr("Wi-Fi"),
            bluetooth: qsTr("Bluetooth"),
            mic: qsTr("Microphone"),
            settings: qsTr("Settings"),
            gameMode: qsTr("Game mode"),
            eco: qsTr("Eco mode"),
            nightLight: qsTr("Night light"),
            dnd: qsTr("Do not disturb"),
            vpn: qsTr("VPN"),
            keepAwake: qsTr("Keep awake")
        })
    // Only where the name does not say it
    readonly property var hints: ({
            settings: qsTr("Opens this window"),
            eco: qsTr("Fewer effects, longer battery life"),
            nightLight: qsTr("Warmer colours until the schedule changes them"),
            vpn: qsTr("Shown once a VPN is set up under Network"),
            keepAwake: qsTr("The screen does not turn off or lock")
        })

    // GlobalConfig, not Config: once the key is in shell.json, the copy per screen
    // no longer follows changes. Keep awake has a setting of its own, from when it
    // was a card; the list only holds its place.
    readonly property var list: CardOrder.merge(GlobalConfig.utilities.quickToggles, defaults).map(t => t.id === "keepAwake" ? {
        id: t.id,
        enabled: GlobalConfig.utilities.cards.keepAwake
    } : t)
    readonly property bool usualOrder: CardOrder.sameOrder(list, defaults)

    function move(from: int, to: int): void {
        GlobalConfig.utilities.quickToggles = CardOrder.move(list, from, to);
    }

    function setEnabled(id: string, on: bool): void {
        if (id === "keepAwake")
            GlobalConfig.utilities.cards.keepAwake = on;
        else
            GlobalConfig.utilities.quickToggles = CardOrder.setEnabled(list, id, on);
    }

    function resetOrder(): void {
        GlobalConfig.utilities.quickToggles = CardOrder.reset(list, defaults);
    }
}
