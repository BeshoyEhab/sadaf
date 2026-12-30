import QtQuick
import Caelestia.Config

// Opens the details of what the mouse rests on in a widget window, as Bar.checkPopout does
// for the bar. Put it on the background of the window; `widgets` is its host.
HoverHandler {
    id: root

    required property Item widgets
    required property PopoverBroker broker

    // Where a popover belongs that opens at this point: { name, item }, or { apps, item }
    function under(x: real, y: real): var {
        const p = widgets.mapFromItem(parent, x, y);
        const frame = widgets.hitTest(p.x, p.y); // qmllint disable missing-property
        const widget = frame?.widgetItem;
        if (!widget)
            return null;
        const at = widget.mapFromItem(parent, x, y);
        if (frame.entryId === "apps" && Config.bar.popouts.apps) {
            const icon = widget.iconAt(at.x, at.y);
            return icon ? { apps: widget, item: icon } : null;
        }
        if (frame.entryId === "statusIcons" && Config.bar.popouts.statusIcons) {
            const q = widget.items.mapFromItem(parent, x, y);
            const icon = widget.items.childAt(q.x, q.y);
            return icon?.name ? { name: icon.name, item: icon } : null;
        }
        if (frame.entryId === "tray" && Config.bar.popouts.tray) {
            if (Config.bar.tray.compact && !widget.expanded) {
                widget.expanded = true;
                return null;
            }
            for (let i = 0; i < widget.items.count; i++) {
                const icon = widget.items.itemAt(i);
                if (icon?.contains(icon.mapFromItem(parent, x, y)))
                    return { name: `traymenu${i}`, item: icon };
            }
        }
        return null;
    }

    function look(): void {
        if (LayoutEditor.active || broker.hasCurrent && !broker.byHover)
            return;
        const found = hovered ? under(point.position.x, point.position.y) : null;
        if (!found) {
            broker.cancelPending();
            if (broker.hasCurrent)
                broker.closeSoon();
            else
                broker.byHover = false;
            return;
        }
        if (!broker.hasCurrent)
            broker.byHover = true;
        if (found.apps)
            found.apps.showDetails(found.item);
        else
            broker.request(found.name, found.item, widgets);
    }

    onHoveredChanged: look()
    onPointChanged: look()
}
