.pragma library

// Where panels open. A place is "<edge>-<align>": the panel slides out of that edge, and
// its hover area is there too. Pure, tested in tests/drawer_places_test.js.

var EDGES = ["top", "bottom", "left", "right"];
var ALIGNS = ["start", "center", "end"];

// usual: the place when nothing was chosen. old: how the settings name it.
// sides: full height, so only left or right. stacks: may stand beside another panel.
// width, height: the usual hover area, as in the C++ config
var PANELS = {
    sidebar: { usual: "right-start", old: "topRight", width: 10, height: 75, sides: true },
    dashboard: { usual: "top-center", old: "top", width: 850, height: 10 },
    launcher: { usual: "bottom-center", old: "bottom", width: 610, height: 10 },
    utilities: { usual: "bottom-end", old: "bottomRight", width: 480, height: 10 },
    session: { usual: "right-center", old: "right", width: 10, height: 450, stacks: true },
    osd: { usual: "right-center", old: "right", width: 10, height: 50, stacks: true }
};

// Names from before panels could move: only the hover area did
var OLD = {
    top: "top-center", bottom: "bottom-center", left: "left-center", right: "right-center",
    topLeft: "top-start", topRight: "top-end", bottomLeft: "bottom-start", bottomRight: "bottom-end"
};
var OLD_SIDES = {
    top: "right-start", bottom: "right-end", left: "left-center", right: "right-center",
    topLeft: "left-start", topRight: "right-start", bottomLeft: "left-end", bottomRight: "right-end"
};

function names() {
    return Object.keys(PANELS);
}

function split(place) {
    var parts = place.split("-");
    return { edge: parts[0], align: parts[1] };
}

function isSide(edge) {
    return edge === "left" || edge === "right";
}

function placesFor(name) {
    var out = [];
    for (var e = 0; e < EDGES.length; e++)
        for (var a = 0; a < ALIGNS.length; a++)
            if (!PANELS[name].sides || isSide(EDGES[e]))
                out.push(EDGES[e] + "-" + ALIGNS[a]);
    return out;
}

function mirrored(place) {
    if (place.indexOf("right-") === 0)
        return place.replace("right-", "left-");
    return isSide(split(place).edge) ? place : place.replace("-end", "-start");
}

// barEdge: "left", "right", "top" or "bottom". A panel on the right that nobody moved
// makes room for a bar on the right.
function resolve(name, stored, barEdge) {
    var panel = PANELS[name];
    if (!stored || stored === panel.old)
        return barEdge === "right" ? mirrored(panel.usual) : panel.usual;
    if (placesFor(name).indexOf(stored) !== -1)
        return stored;
    var old = panel.sides ? OLD_SIDES : OLD;
    return Object.prototype.hasOwnProperty.call(old, stored) ? old[stored] : panel.usual;
}

// Puts a panel somewhere. One that is there already takes its old place.
// places: { name: place }. Returns only what changes.
function move(places, name, to) {
    var out = {};
    if (placesFor(name).indexOf(to) === -1 || places[name] === to)
        return out;
    out[name] = to;
    if (PANELS[name].stacks)
        return out;
    for (var other in places) {
        if (other === name || places[other] !== to || PANELS[other].stacks)
            continue;
        out[other] = placesFor(other).indexOf(places[name]) !== -1 ? places[name] : freePlace(places, out, other);
    }
    return out;
}

function freePlace(places, changed, name) {
    var taken = Object.keys(places).filter(function (n) {
        return n !== name && !PANELS[n].stacks;
    }).map(function (n) {
        return changed[n] || places[n];
    });
    return [PANELS[name].usual].concat(placesFor(name)).filter(function (p) {
        return taken.indexOf(p) === -1;
    })[0];
}

// Two panels at one place can only come from an old or hand-written file. One that was put
// there keeps it, the other goes to a free place.
function settle(places) {
    var out = {}, usual = [], taken = [], n;
    for (n in places) {
        if (PANELS[n].stacks)
            out[n] = places[n];
        else if (places[n] === PANELS[n].usual || places[n] === mirrored(PANELS[n].usual) || taken.indexOf(places[n]) !== -1)
            usual.push(n);
        else {
            out[n] = places[n];
            taken.push(places[n]);
        }
    }
    usual.forEach(function (name) {
        out[name] = taken.indexOf(places[name]) === -1 ? places[name] : freePlace(Object.assign({}, places, out), {}, name);
        taken.push(out[name]);
    });
    var sorted = {};
    for (n in places)
        sorted[n] = out[n];
    return sorted;
}

// From how the settings name the places ({ name: hoverEdge }) to where the panels are
function fromStored(stored, barEdge) {
    var all = {};
    names().forEach(function (name) {
        all[name] = resolve(name, stored[name], barEdge);
    });
    return settle(all);
}

// The settings after a move, as a copy
function store(stored, barEdge, name, place) {
    var out = Object.assign({}, stored), changes = move(fromStored(stored, barEdge), name, place);
    for (var n in changes)
        out[n] = changes[n] === resolve(n, "", barEdge) ? PANELS[n].old : changes[n];
    return out;
}

function usualStored() {
    var out = {};
    names().forEach(function (name) {
        out[name] = PANELS[name].old;
    });
    return out;
}

// Panels at the same edge that `name` makes room for when they are open
function before(places, name) {
    var edge = split(places[name]).edge, all = names();
    return all.slice(0, all.indexOf(name)).filter(function (other) {
        return split(places[other]).edge === edge && (PANELS[other].sides || PANELS[name].stacks);
    });
}

// Whether a panel lies against that side of the screen
function touches(place, side) {
    var at = split(place);
    if (at.edge === side)
        return true;
    if (at.align === "center" || isSide(at.edge) === isSide(side))
        return false;
    return (at.align === "start") === (side === "left" || side === "top");
}

// Top left corner of a panel of w x h in a space of W x H. hidden: how far it has slid out;
// push: room left for panels before it; inset: room left at the start and end of the edge.
function position(place, w, h, W, H, hidden, push, inset) {
    var at = split(place), side = isSide(at.edge);
    var size = side ? h : w, space = side ? H : W;
    var across = push - hidden;
    var along = at.align === "start" ? inset.start : at.align === "end" ? space - size - inset.end : (space - size) / 2;
    along = Math.max(0, along); // One that is too large keeps its start on the screen
    var far = at.edge === "right" ? W - w - across : at.edge === "bottom" ? H - h - across : across;
    return side ? { x: far, y: along } : { x: along, y: far };
}

// What a panel covers, up to its edge. rect and the result in window coordinates, inset: the
// width of the border or bar on every side, outer: of the bar alone.
function strip(edge, rect, W, H, inset, outer) {
    var from;
    if (edge === "left")
        return { x: outer.left, y: rect.y, width: Math.max(rect.x + rect.width, inset.left) - outer.left, height: rect.height };
    if (edge === "top")
        return { x: rect.x, y: outer.top, width: rect.width, height: Math.max(rect.y + rect.height, inset.top) - outer.top };
    if (edge === "right") {
        from = Math.min(rect.x, W - inset.right);
        return { x: from, y: rect.y, width: W - outer.right - from, height: rect.height };
    }
    from = Math.min(rect.y, H - inset.bottom);
    return { x: rect.x, y: from, width: rect.width, height: H - outer.bottom - from };
}

// Which panel a point in several hover areas belongs to: the one whose middle is nearest,
// at the same place the big one. areas: { name: area }
function owner(places, areas, x, y) {
    var best = "", least = Infinity;
    names().forEach(function (n) {
        var a = areas[n];
        if (!a || !contains(a, x, y))
            return;
        var away = Math.abs(a.x + a.width / 2 - x) + Math.abs(a.y + a.height / 2 - y);
        if (PANELS[n].stacks && best && places[best] === places[n])
            return;
        if (away < least) {
            best = n;
            least = away;
        }
    });
    return best;
}

// The same, when only the place along the edge counts
function ownerAlong(areas, vertical, x, y) {
    var best = "", least = Infinity;
    names().forEach(function (n) {
        var a = areas[n];
        if (!a)
            return;
        var away = vertical ? Math.abs(a.y + a.height / 2 - y) : Math.abs(a.x + a.width / 2 - x);
        if (away < least) {
            best = n;
            least = away;
        }
    });
    return best;
}

function overlap(a, b, slack) {
    return Math.min(a.x + a.width, b.x + b.width) - Math.max(a.x, b.x) > slack && Math.min(a.y + a.height, b.y + b.height) - Math.max(a.y, b.y) > slack;
}

// The hover area in window coordinates. The sizes are meant for the panel's usual edge and
// turn with it. bar: { edge, size }; the area is beside the bar, not on it.
function area(name, place, width, height, W, H, bar) {
    var at = split(place);
    if (isSide(at.edge) !== isSide(split(PANELS[name].usual).edge)) {
        var turned = width;
        width = height;
        height = turned;
    }
    var left = bar.edge === "left" ? bar.size : 0, right = bar.edge === "right" ? bar.size : 0;
    var top = bar.edge === "top" ? bar.size : 0, bottom = bar.edge === "bottom" ? bar.size : 0;
    width = Math.min(width, W - left - right);
    height = Math.min(height, H - top - bottom);
    function along(align, size, from, to, whole) {
        return align === "start" ? from : align === "end" ? to - size : Math.max(from, Math.min(to - size, (whole - size) / 2));
    }
    return {
        x: at.edge === "left" ? left : at.edge === "right" ? W - right - width : along(at.align, width, left, W - right, W),
        y: at.edge === "top" ? top : at.edge === "bottom" ? H - bottom - height : along(at.align, height, top, H - bottom, H),
        width: width,
        height: height
    };
}

function contains(rect, x, y) {
    return x >= rect.x && x <= rect.x + rect.width && y >= rect.y && y <= rect.y + rect.height;
}

// How far a point is from an edge
function distance(edge, x, y, W, H) {
    return edge === "left" ? x : edge === "right" ? W - x : edge === "top" ? y : H - y;
}

// For the map in Settings: every panel open at once, as shares of the space beside the bar.
// Sizes are typical ones, since a closed panel has none.
var SKETCH = {
    sidebar: { w: 0.22, h: 1 }, dashboard: { w: 0.42, h: 0.3 }, launcher: { w: 0.32, h: 0.34 },
    utilities: { w: 0.22, h: 0.24 }, session: { w: 0.07, h: 0.4 }, osd: { w: 0.07, h: 0.3 }
};

// The dashboard is a column at a side, the volume popup lies flat at the top or bottom
function sketchSize(name, side) {
    if (name === "osd" && !side)
        return { w: 0.22, h: 0.08 };
    return name === "dashboard" && side ? { w: 0.22, h: 0.8 } : SKETCH[name];
}

// sizes: { name: { w, h } }, how many times the usual size; may be left out
function sketch(places, sizes) {
    var out = {}, all = names();
    function sizeOf(name, side) {
        var usual = sketchSize(name, side), by = sizes && sizes[name] || { w: 1, h: 1 };
        return { w: Math.min(1, usual.w * by.w), h: Math.min(1, usual.h * by.h) };
    }
    all.forEach(function (name) {
        var side = isSide(split(places[name]).edge), size = sizeOf(name, side), push = 0;
        before(places, name).forEach(function (other) {
            push += side ? sizeOf(other, side).w : sizeOf(other, side).h;
        });
        var at = position(places[name], size.w, size.h, 1, 1, 0, push, { start: 0, end: 0 });
        out[name] = { x: at.x, y: at.y, width: size.w, height: size.h };
    });
    // The utilities take the lower end of the sidebar when they share its side
    if (touches(places.utilities, "bottom") && touches(places.utilities, split(places.sidebar).edge))
        out.sidebar.height = 1 - out.utilities.height;
    return out;
}

// Where a panel is taken hold of to change its size: on the sides that can move, away from its
// edge. area: where it is on the map; knobs: what can be changed. per: how much of the usual size
// one step of the mouse is; a panel in the middle grows at both ends.
function handles(name, place, area, knobs) {
    var at = split(place), side = isSide(at.edge), out = [];
    var right = at.edge === "left" || (!side && at.align !== "end"), lower = at.edge === "top" || (side && at.align !== "end");
    var hx = right ? area.x + area.width : area.x, hy = lower ? area.y + area.height : area.y;
    var px = (right ? 1 : -1) * (!side && at.align === "center" ? 2 : 1), py = (lower ? 1 : -1) * (side && at.align === "center" ? 2 : 1);
    knobs.forEach(function (knob) {
        var wide = knob === "widthScale" || (name === "osd" && knob === "heightScale" && !side);
        if (knob === "scale")
            out.push({ knob: knob, x: hx, y: hy, px: area.width >= area.height ? px : 0, py: area.width >= area.height ? 0 : py });
        else if (wide)
            out.push({ knob: knob, x: hx, y: area.y + area.height / 2, px: px, py: 0 });
        else
            out.push({ knob: knob, x: area.x + area.width / 2, y: hy, px: 0, py: py });
    });
    return out;
}

// Where a place is on that map, and the one nearest to a point
function spot(place) {
    var at = split(place), along = at.align === "start" ? 0.12 : at.align === "end" ? 0.88 : 0.5;
    var across = at.edge === "right" || at.edge === "bottom" ? 1 : 0;
    return isSide(at.edge) ? { x: across, y: along } : { x: along, y: across };
}

function nearest(name, x, y) {
    return placesFor(name).reduce(function (best, place) {
        var a = spot(best), b = spot(place);
        return Math.hypot(b.x - x, b.y - y) < Math.hypot(a.x - x, a.y - y) ? place : best;
    });
}

// The edge nearest to a point, for the taskbar on that map
function nearestEdge(x, y) {
    return EDGES.reduce(function (best, edge) {
        return distance(edge, x, y, 1, 1) < distance(best, x, y, 1, 1) ? edge : best;
    });
}
