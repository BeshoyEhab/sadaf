.pragma library

// Pure drop-resolution math for the layout editor. No QML types and no imports,
// so it runs under node (tests/layout_edit_math_test.js) exactly as the shell
// runs it.
//
// A *target* is a placed surface in screen coordinates:
//   { surfaceId, region, kind, orientation, x, y, w, h,
//     rawCount, focusHistoryID?, items: [{type, instance, x, y, w, h, rawIndex}] }
// `items` are the *visible* rects in visual order; `rawIndex` maps each one back
// to its index in the stored list (disabled items leave gaps), and `rawCount`
// is the stored list length. `region` is "" for window/panel targets.

// Visible insertion index 0..rects.length: count the item centres the pointer
// has passed along the orientation axis. Equal centres insert before (centre <
// point), so a pointer exactly on a centre never jumps after it.
function insertIndexFor(rects, point, orientation) {
    var list = rects || [];
    var horizontal = orientation === "horizontal";
    var value = horizontal ? point.x : point.y;
    var count = 0;
    for (var i = 0; i < list.length; i++) {
        var r = list[i] || {};
        if (typeof r.w !== "number" || typeof r.h !== "number")
            continue;
        var centre = (horizontal ? r.x : r.y) + (horizontal ? r.w : r.h) / 2;
        if (centre < value)
            count++;
    }
    return count;
}

function pointInRect(point, rect) {
    if (!point || !rect)
        return false;
    return point.x >= rect.x && point.x < rect.x + rect.w &&
           point.y >= rect.y && point.y < rect.y + rect.h;
}

function pointInCircle(point, circle) {
    if (!point || !circle || typeof circle.r !== "number")
        return false;
    var dx = point.x - circle.x;
    var dy = point.y - circle.y;
    return dx * dx + dy * dy <= circle.r * circle.r;
}

// Which screen edge the pointer is within `band` of. Checked top, bottom, left,
// right so a corner resolves deterministically (top wins).
function nearEdge(point, screen, band) {
    if (!point || !screen)
        return "";
    var b = typeof band === "number" ? band : 0;
    if (point.y < b)
        return "top";
    if (point.y > screen.height - b)
        return "bottom";
    if (point.x < b)
        return "left";
    if (point.x > screen.width - b)
        return "right";
    return "";
}

// Every target containing the point; among them the most recently focused
// window wins (lowest focusHistoryID), first registration on ties. Inside the
// winner an item rect beats the bare surface rect.
function targetAt(targets, point) {
    var list = targets || [];
    var best = null;
    var bestFocus = Infinity;
    for (var i = 0; i < list.length; i++) {
        var t = list[i];
        if (!t || !pointInRect(point, t))
            continue;
        var focus = typeof t.focusHistoryID === "number" ? t.focusHistoryID : Infinity;
        if (best !== null && focus >= bestFocus)
            continue;
        best = t;
        bestFocus = focus;
    }
    if (best === null)
        return null;
    var items = best.items || [];
    for (var j = 0; j < items.length; j++) {
        if (pointInRect(point, items[j]))
            return { target: best, item: items[j] };
    }
    return { target: best, item: null };
}

function rawIndexFor(target, point) {
    var items = target.items || [];
    var visible = insertIndexFor(items, point, target.orientation || "vertical");
    if (visible < items.length) {
        var raw = items[visible].rawIndex;
        return typeof raw === "number" ? raw : visible;
    }
    return typeof target.rawCount === "number" ? target.rawCount : items.length;
}

// Squared distance from a point to the nearest edge of a rect (0 inside).
function rectDistance(point, rect) {
    if (!point || !rect || typeof rect.w !== "number" || typeof rect.h !== "number")
        return Infinity;
    var dx = 0;
    var dy = 0;
    if (point.x < rect.x)
        dx = rect.x - point.x;
    else if (point.x > rect.x + rect.w)
        dx = point.x - (rect.x + rect.w);
    if (point.y < rect.y)
        dy = rect.y - point.y;
    else if (point.y > rect.y + rect.h)
        dy = point.y - (rect.y + rect.h);
    return dx * dx + dy * dy;
}

// The nearest target to a point outside every region rect. Used for the empty
// stretches of the dock between regions, where the user is still clearly
// dropping onto the bar: ties keep the earlier (registration-order) target.
function nearestTarget(targets, point) {
    var list = targets || [];
    var best = null;
    var bestDistance = Infinity;
    for (var i = 0; i < list.length; i++) {
        var distance = rectDistance(point, list[i]);
        if (distance < bestDistance) {
            bestDistance = distance;
            best = list[i];
        }
    }
    return best;
}

// Resolve a pointer position to the single action a drop performs. Order is
// deliberate: the trash is a destination, chrome swallows the drop, a target
// decides between move and add, then the edge band creates a panel, and
// anything else creates a centred window.
function resolveDrop(targets, point, opts) {
    var o = opts || {};

    if (o.trash && pointInCircle(point, o.trash)) {
        if (o.ref)
            return { kind: "remove", ref: o.ref };
        return { kind: "none", reason: "trash" };
    }

    var chrome = o.chrome || [];
    for (var c = 0; c < chrome.length; c++) {
        if (pointInRect(point, chrome[c]))
            return { kind: "none", reason: "chrome" };
    }

    var hit = targetAt(targets, point);
    // Empty stretch inside the dock: snap to the region the pointer is
    // closest to instead of treating the dock's own background as desktop.
    // Without this, dragging through the gap between two regions fell through
    // to the edge band and dropped a new panel.
    if (!hit && o.dock && pointInRect(point, o.dock)) {
        var near = nearestTarget(targets, point);
        if (near)
            hit = { target: near, item: null };
    }
    if (hit) {
        var target = {
            surfaceId: hit.target.surfaceId,
            region: hit.target.region || "",
            index: rawIndexFor(hit.target, point),
        };
        if (o.ref)
            return { kind: "move", ref: o.ref, target: target };
        return { kind: "add", type: o.type, target: target };
    }

    var edge = nearEdge(point, o.screen, o.band);
    if (edge) {
        var panel = { kind: "create-panel", slot: edge };
        if (o.ref)
            panel.ref = o.ref;
        else
            panel.type = o.type;
        return panel;
    }

    var win = { kind: "create-window" };
    if (o.ref)
        win.ref = o.ref;
    else
        win.type = o.type;
    return win;
}

// The box a widget is both drawn and grabbed by. Normal widgets keep the small
// halo the editor already painted; a helper with no size (a spacer defaults to
// 0×0, a separator is a hairline) gets a floor, otherwise it can never be hit
// and therefore never dragged to the trash.
function grabRect(rect, minimum, margin) {
    var r = rect || {};
    var w0 = typeof r.w === "number" ? r.w : 0;
    var h0 = typeof r.h === "number" ? r.h : 0;
    var pad = typeof margin === "number" ? margin : 4;
    var min = typeof minimum === "number" ? minimum : 20;
    var w = Math.max(w0 + pad * 2, min);
    var h = Math.max(h0 + pad * 2, min);
    return { x: r.x - (w - w0) / 2, y: r.y - (h - h0) / 2, w: w, h: h };
}

// The widget under a point, tested against each item's grab box. Nearest centre
// breaks the tie where a tiny helper's floor overlaps its neighbour, so a press
// next to a separator grabs the separator instead of the icon beside it.
function itemAt(targets, point, minimum, margin) {
    var list = targets || [];
    var best = null;
    var bestDistance = Infinity;
    for (var i = list.length - 1; i >= 0; i--) {
        var items = list[i].items || [];
        for (var j = items.length - 1; j >= 0; j--) {
            var item = items[j];
            var r = grabRect(item, minimum, margin);
            if (point.x < r.x || point.x >= r.x + r.w || point.y < r.y || point.y >= r.y + r.h)
                continue;
            var dx = point.x - (item.x + item.w / 2);
            var dy = point.y - (item.y + item.h / 2);
            var d = dx * dx + dy * dy;
            if (d < bestDistance) {
                bestDistance = d;
                best = item;
            }
        }
    }
    return best;
}
