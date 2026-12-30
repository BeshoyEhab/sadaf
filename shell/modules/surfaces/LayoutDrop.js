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

// The list a widget is dragged through, without the widget itself, and where it was in it (or -1)
function othersIn(target, ref) {
    var from = -1;
    var others = [];
    (target.items || []).forEach(function (item) {
        if (ref && target.surfaceId === ref.surfaceId && (target.region || "") === (ref.region || "") && item.instance === ref.instance)
            from = others.length;
        else
            others.push(item);
    });
    return { items: others, from: from };
}

// Where between the others it goes. Within its own list a neighbour gives way as soon as
// the edge of the dragged picture passes the neighbour's middle, so a large widget need not
// be pulled past its own length. Coming from elsewhere, the pointer decides.
function placeAmong(target, point, ref, box) {
    var list = othersIn(target, ref);
    if (list.from < 0 || !box)
        return insertIndexFor(list.items, point, target.orientation);
    var horizontal = target.orientation === "horizontal";
    var start = horizontal ? box.x : box.y;
    var end = start + (horizontal ? box.w : box.h);
    var count = 0;
    list.items.forEach(function (r, i) {
        var centre = horizontal ? r.x + r.w / 2 : r.y + r.h / 2;
        if (centre < (i < list.from ? start : end))
            count++;
    });
    return count;
}

// From the place among the visible others to the index in the stored list. That list has
// hidden widgets too, and the dragged one is taken out of it before it is put back.
function storedIndex(target, place, ref) {
    var list = othersIn(target, ref);
    var raw = function (item, fallback) { return typeof item.rawIndex === "number" ? item.rawIndex : fallback; };
    var total = typeof target.rawCount === "number" ? target.rawCount : (target.items || []).length;
    if (list.from < 0)
        return place < list.items.length ? raw(list.items[place], place) : total;
    var own = raw(target.items[list.from], list.from);
    if (place >= list.items.length)
        return total - 1;
    var index = raw(list.items[place], place);
    return index > own ? index - 1 : index;
}

// What letting go here does: remove (over the editor's panel), move or add (over the bar or
// another surface), or nothing. Empty desktop is nothing: windows and panels are made with a
// button, never by missing the bar.
//   opts: { ref | type, box: the dragged picture, dock: the whole strip of the bar, panel }
function resolveDrop(targets, point, opts) {
    var o = opts || {};
    if (pointInRect(point, o.panel))
        return o.ref ? { kind: "remove", ref: o.ref } : { kind: "none" };

    // One alone in its window takes the window along; it cannot land in it
    var own = o.ref && (targets || []).find(function (t) { return t.kind === "window" && t.surfaceId === o.ref.surfaceId; });
    var hit = targetAt(own && own.items.length < 2 ? targets.filter(function (t) { return t !== own; }) : targets, point);
    var target = hit ? hit.target : null;
    // Between two parts of the bar, or just beside it
    if (!target && pointInRect(point, o.dock))
        target = nearestTarget((targets || []).filter(function (t) { return t.kind === "frame"; }), point);
    if (!target)
        return own ? { kind: "place", surfaceId: own.surfaceId } : { kind: "none" };

    var place = placeAmong(target, point, o.ref, o.box);
    var dest = { surfaceId: target.surfaceId, region: target.region || "", index: storedIndex(target, place, o.ref) };
    return o.ref ? { kind: "move", ref: o.ref, target: dest, place: place } : { kind: "add", type: o.type, target: dest, place: place };
}

// How far every widget slides to show what the action would do, and the free place that is
// left. Everything is worked out from the positions at the start of the drag, so nothing has
// to be laid out again and an earlier step cannot disturb a later one.
//   size: {w, h} of the dragged one; spacing: between widgets of the bar
// Returns { shifts: [{surfaceId, instance, x, y}], slot: rect or null }
function arrange(targets, action, ref, size, spacing) {
    var shifts = [];
    var slot = null;
    var active = action && action.kind !== "none";
    var grown = { start: 0, end: 0 };

    var plans = (targets || []).map(function (target) {
        var horizontal = target.orientation === "horizontal";
        var pos = horizontal ? "x" : "y", len = horizontal ? "w" : "h";
        var items = target.items || [];
        var gap = spacing || 0;
        if (items.length > 1)
            gap = items[1][pos] - items[0][pos] - items[0][len];
        var here = active && action.target && action.target.surfaceId === target.surfaceId && action.target.region === (target.region || "");
        var list = active ? othersIn(target, ref).items : items;
        var row = list.slice();
        if (here)
            row.splice(action.place, 0, null);
        var total = function (l) {
            return l.reduce(function (sum, item) { return sum + (item ? item[len] : size[len]); }, 0) + Math.max(0, l.length - 1) * gap;
        };
        var before = total(items), after = total(row);
        if (target.kind === "frame" && target.region in grown)
            grown[target.region] = after - before;
        return { target: target, pos: pos, len: len, gap: gap, row: row, before: before, after: after, items: items };
    });

    plans.forEach(function (p) {
        var t = p.target;
        var at = p.items.length ? p.items[0][p.pos] : t[p.pos];
        if (t.kind === "frame" && t.region === "end")
            at += (p.items.length ? 0 : t[p.len]) + p.before - p.after; // It stands against the far end
        else if (t.kind === "frame" && t.region === "center")
            at += (p.items.length ? 0 : t[p.len] / 2) + (p.before - p.after) / 2 + (grown.start - grown.end) / 2;
        p.row.forEach(function (item) {
            if (item) {
                var by = at - item[p.pos];
                shifts.push({ surfaceId: t.surfaceId, instance: item.instance, x: p.pos === "x" ? by : 0, y: p.pos === "y" ? by : 0 });
            } else {
                slot = p.pos === "x" ? { x: at, y: t.y + (t.h - size.h) / 2, w: size.w, h: size.h }
                                     : { x: t.x + (t.w - size.w) / 2, y: at, w: size.w, h: size.h };
            }
            at += (item ? item[p.len] : size[p.len]) + p.gap;
        });
    });
    return { shifts: shifts, slot: slot };
}

// One step earlier (-1) or later (1), for the arrow keys. `lists` are the stored lists in the
// order on the screen: the parts of the bar, or the one list of another surface. Hidden
// widgets are passed over. Returns { list, index } or null at the end.
function stepFrom(lists, instance, step) {
    for (var l = 0; l < lists.length; l++) {
        for (var i = 0; i < lists[l].length; i++) {
            if (lists[l][i].instance !== instance)
                continue;
            for (var j = i + step; j >= 0 && j < lists[l].length; j += step) {
                if (lists[l][j].enabled !== false)
                    return { list: l, index: j };
            }
            var next = l + step;
            if (next < 0 || next >= lists.length)
                return null;
            return { list: next, index: step > 0 ? 0 : lists[next].length };
        }
    }
    return null;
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
