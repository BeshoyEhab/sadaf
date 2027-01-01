import QtQuick

// Shared host behaviour. A host owns the layout (WidgetHost is a column,
// WidgetRowHost a row) and a Repeater; this object derives the live frame list
// from that repeater and answers hit tests against it, so neither host carries
// a second copy of the geometry rules.
QtObject {
    id: root

    // Set by the owning host to its Repeater.
    property var repeater: null

    // Where the widgets belong while the frames show them: an invisible item of the host.
    property Item nursery: null
    property var widgets: ({}) // By instance

    // The widget of an item: the one there is, or a new one. A frame that gets another item
    // takes that item's widget over from the frame before it, so moving a widget or changing
    // one option makes nothing again (each layout change gives new item objects).
    function widgetFor(item: var, frame: Item, context: var, orientation: string): var {
        const content = JSON.stringify(item);
        const kept = widgets[item.instance];
        if (kept?.widget && kept.type === item.type) {
            if (kept.content !== content) {
                kept.content = content;
                kept.widget.item = item;
            }
            kept.widget.parent = frame;
            return kept.widget;
        }
        const component = WidgetCatalog.componentFor(item.type);
        if (!component)
            return null;
        const widget = component.createObject(nursery, { item: item, host: context, orientation: orientation }) as Item;
        widget.parent = frame;
        widgets[item.instance] = { type: item.type, content: content, widget: widget };
        return widget;
    }

    // The widgets that are no longer in the list
    function forget(items: var): void {
        for (const instance of Object.keys(widgets)) {
            if (items.some(i => i.instance === instance && i.type === widgets[instance].type))
                continue;
            widgets[instance].widget?.destroy();
            delete widgets[instance];
        }
    }

    // The frames are the repeater's live delegates: the list is derived from
    // the repeater, so it re-evaluates when the repeater's count changes and
    // never retains a destroyed delegate.
    readonly property var frames: {
        const out = [];
        const source = root.repeater;
        if (!source)
            return out;
        for (let i = 0; i < source.count; i++) {
            const frame = source.itemAt(i);
            if (frame)
                out.push(frame);
        }
        return out;
    }

    // How many frames with nothing to show a frame makes up for: all those before it, up to the
    // one before; the last one also for those after it
    function emptyBeside(frame: Item, step: int): int {
        const all = frames;
        let n = 0, i = all.indexOf(frame) + step;
        if (i - step < 0)
            return 0;
        for (; all[i]?.empty; i += step)
            n++;
        return step > 0 && i < all.length ? 0 : n;
    }

    function hitTest(x: real, y: real): var {
        // A hit anywhere inside a frame maps back to the frame itself, not
        // to the inner child that contains the point.
        const frames = root.frames;
        for (let i = 0; i < frames.length; i++) {
            const frame = frames[i];
            if (frame && frame.x <= x && x < frame.x + frame.width &&
                          frame.y <= y && y < frame.y + frame.height)
                return frame;
        }
        return null;
    }

    function frameFor(type: string): var {
        const frames = root.frames || [];
        for (let i = 0; i < frames.length; i++) {
            const frame = frames[i];
            if (frame && frame.entryId === type)
                return frame;
        }
        return null;
    }
}
