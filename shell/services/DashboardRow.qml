import QtQuick
import Caelestia.Config
import "../utils/CardOrder.js" as CardOrder

// One row of cards on the dashboard, for OrderEditor and Dash.qml. Both rows are kept in
// one list; what the other row has there is not known here and goes back unchanged.
QtObject {
    id: root

    required property var names
    readonly property var hints: ({})
    readonly property var defaults: Object.keys(names).map(id => ({
                id: id,
                enabled: true
            }))
    readonly property var list: CardOrder.merge(GlobalConfig.dashboard.cards, defaults)
    readonly property bool usualOrder: CardOrder.sameOrder(list, defaults)
    readonly property var shown: list.filter(c => c.enabled).map(c => c.id)

    function save(next: var): void {
        const others = Array.from(GlobalConfig.dashboard.cards ?? []).filter(c => typeof c?.id === "string" && !(c.id in names));
        GlobalConfig.dashboard.cards = [...others, ...next];
    }

    function move(from: int, to: int): void {
        save(CardOrder.move(list, from, to));
    }

    function setEnabled(id: string, on: bool): void {
        save(CardOrder.setEnabled(list, id, on));
    }

    function resetOrder(): void {
        save(CardOrder.reset(list, defaults));
    }
}
