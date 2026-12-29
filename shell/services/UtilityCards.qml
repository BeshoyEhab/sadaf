pragma Singleton

import QtQuick
import Quickshell
import Caelestia.Config
import "../utils/CardOrder.js" as CardOrder

// The cards of the utilities panel: names, order, and which are shown.
Singleton {
    id: root

    // In their usual order, as in utilitiesconfig.hpp
    readonly property var defaults: [
        { id: "quickToggles", enabled: true },
        { id: "focusTimer", enabled: true },
        { id: "recorder", enabled: true }
    ]
    readonly property var names: ({
            quickToggles: qsTr("Quick toggles"),
            focusTimer: qsTr("Focus timer"),
            recorder: qsTr("Screen recorder")
        })
    readonly property var hints: ({
            quickToggles: qsTr("The buttons chosen below"),
            focusTimer: qsTr("Work periods with breaks between them")
        })

    // Only the order is kept in a list; each card has had its own switch for longer
    readonly property var order: CardOrder.merge(GlobalConfig.utilities.cardOrder, defaults)
    readonly property var list: order.map(c => ({
                id: c.id,
                enabled: c.id === "focusTimer" ? FocusTimer.settings.card : GlobalConfig.utilities.cards[c.id]
            }))
    readonly property bool usualOrder: CardOrder.sameOrder(order, defaults)

    // The shown ones in their boxes; the focus timer and the recorder share one while
    // they are neighbours.
    function boxes(shown: var): var {
        return CardOrder.groups(order.map(c => c.id).filter(id => shown[id]), ["focusTimer", "recorder"]);
    }

    function move(from: int, to: int): void {
        GlobalConfig.utilities.cardOrder = CardOrder.move(order, from, to).map(c => c.id);
    }

    function setEnabled(id: string, on: bool): void {
        if (id === "focusTimer")
            FocusTimer.set("card", on);
        else
            GlobalConfig.utilities.cards[id] = on;
    }

    function resetOrder(): void {
        GlobalConfig.utilities.cardOrder = defaults.map(c => c.id);
    }
}
