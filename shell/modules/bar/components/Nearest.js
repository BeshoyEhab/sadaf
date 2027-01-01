.pragma library

// The icon that the mouse means: the one under it, or beside a gap the one that is closest, so
// that nobody has to hit an icon exactly. Pure, tested in tests/nearest_icon_test.js.
// spans: [{ from, to }] along the bar; what has no length is not seen. Returns its number, or -1.
function nearest(spans, pos) {
    var best = -1, least = Infinity;
    for (var i = 0; i < spans.length; i++) {
        var s = spans[i];
        if (!s || !(s.to > s.from))
            continue;
        var away = pos < s.from ? s.from - pos : pos > s.to ? pos - s.to : 0;
        if (away < least) {
            least = away;
            best = i;
        }
    }
    return best;
}

// The same for items that are in one parent; x, y in that parent
function itemAt(items, x, y, vertical) {
    var i = nearest(items.map(function (item) {
        return !item || !item.visible ? null : vertical ? { from: item.y, to: item.y + item.height } : { from: item.x, to: item.x + item.width };
    }), vertical ? y : x);
    return i < 0 ? null : items[i];
}
