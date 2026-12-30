// Pure tests for layout-editor math: visible insertion index and drop
// resolution. Runs under node against the .js modules only (no QML), the same
// way layout_schema_test.js does.
const fs = require("fs");
const vm = require("vm");

function assert(cond, msg) {
  if (!cond) throw new Error("FAIL: " + msg);
  console.log("  ok " + msg);
}
function eq(a, b, msg) {
  assert(JSON.stringify(a) === JSON.stringify(b), msg);
}

function load(name) {
  const ctx = { console };
  vm.createContext(ctx);
  vm.runInContext(
    fs.readFileSync(__dirname + "/../shell/modules/surfaces/" + name, "utf8")
      .replace(/^\.pragma library\s*$/m, ""),
    ctx,
  );
  return ctx;
}

const L = load("LayoutSchema.js");
const D = load("LayoutDrop.js");

// ── insertIndexFor ──────────────────────────────────────────────────────────
const r = [ { x: 0, y: 0, w: 20, h: 10 }, { x: 30, y: 0, w: 20, h: 10 }, { x: 60, y: 0, w: 20, h: 10 } ];
eq(D.insertIndexFor(r, { x: 10, y: 5 }, "horizontal"), 0, "point on the first centre inserts before it");
eq(D.insertIndexFor(r, { x: 25, y: 5 }, "horizontal"), 1, "point between the first two inserts at 1");
eq(D.insertIndexFor(r, { x: 55, y: 5 }, "horizontal"), 2, "point between the last two inserts at 2");
eq(D.insertIndexFor(r, { x: 100, y: 5 }, "horizontal"), 3, "point past everything appends");
eq(D.insertIndexFor(r, { x: -10, y: 5 }, "horizontal"), 0, "point before everything inserts at 0");
eq(D.insertIndexFor([], { x: 0, y: 0 }, "horizontal"), 0, "empty list inserts at 0");

const v = [ { x: 0, y: 0, w: 10, h: 20 }, { x: 0, y: 30, w: 10, h: 20 }, { x: 0, y: 60, w: 10, h: 20 } ];
eq(D.insertIndexFor(v, { x: 5, y: 55 }, "vertical"), 2, "vertical uses y");
eq(D.insertIndexFor(v, { x: 5, y: 5 }, "horizontal"), 0, "orientation is authoritative even when x is inside");

// ── targetAt ────────────────────────────────────────────────────────────────
const t = {
  surfaceId: "shell", region: "end", kind: "frame", orientation: "vertical",
  x: 0, y: 0, w: 30, h: 300, rawCount: 4,
  items: [
    { instance: "tray", type: "tray", x: 0, y: 0, w: 30, h: 20, rawIndex: 0 },
    { instance: "clock", type: "clock", x: 0, y: 30, w: 30, h: 20, rawIndex: 2 },
  ],
};
assert(D.targetAt([t], { x: 10, y: 10 }).item.type === "tray", "targetAt returns the item under the point");
assert(D.targetAt([t], { x: 10, y: 60 }).item === null, "targetAt returns no item outside every item rect");
eq(D.targetAt([t], { x: 200, y: 200 }), null, "targetAt ignores points outside the surface");

const wA = {
  surfaceId: "window-1", kind: "window", orientation: "horizontal", focusHistoryID: 4,
  x: 100, y: 100, w: 400, h: 300, rawCount: 1,
  items: [ { instance: "clock", type: "clock", x: 100, y: 100, w: 100, h: 40, rawIndex: 0 } ],
};
const wB = {
  surfaceId: "window-2", kind: "window", orientation: "horizontal", focusHistoryID: 1,
  x: 150, y: 150, w: 400, h: 300, rawCount: 1,
  items: [ { instance: "tray", type: "tray", x: 150, y: 150, w: 100, h: 40, rawIndex: 0 } ],
};
eq(D.targetAt([wA, wB], { x: 160, y: 160 }).target.surfaceId, "window-2", "most recently focused window wins");
eq(D.targetAt([wB, wA], { x: 120, y: 120 }).target.surfaceId, "window-1", "a point only wA covers hits wA");

// ── resolveDrop ─────────────────────────────────────────────────────────────
const kind = (...a) => D.resolveDrop(...a).kind;
const ref = { surfaceId: "shell", region: "end", instance: "tray" };
const panel = { x: 500, y: 300, w: 400, h: 300 };
eq(kind([t], { x: 600, y: 400 }, { ref, panel }), "remove", "a widget let go over the panel is removed");
eq(kind([t], { x: 600, y: 400 }, { type: "power", panel }), "none", "one from the panel is only put back");
eq(kind([t], { x: 1200, y: 700 }, { ref, panel }), "none", "empty desktop does nothing");
eq(kind([t], { x: 1200, y: 2 }, { type: "power", panel }), "none", "the edge of the screen does nothing");
eq(D.resolveDrop([t], { x: 10, y: 60 }, { type: "power" }).target, { surfaceId: "shell", region: "end", index: 4 }, "below the last one: the end of the stored list");
eq(D.resolveDrop([t], { x: 10, y: 25 }, { type: "power" }).target.index, 2, "hidden widgets are counted in the stored index");
eq(D.resolveDrop([wA], { x: 120, y: 120 }, { ref }).target.surfaceId, "window-1", "a widget can go to an open window");

// ── the bar: a, b, c at the start, d in the middle, e and f at the end ──────
const item = (instance, y, h, rawIndex) => ({ instance, type: instance, x: 5, y, w: 30, h, rawIndex });
const part = (region, y, h, items) => ({ surfaceId: "shell", region, kind: "frame", orientation: "vertical", x: 0, y, w: 40, h, rawCount: items.length, items });
const bar = [
  part("start", 10, 140, [item("a", 10, 80, 0), item("b", 100, 20, 1), item("c", 130, 20, 2)]),
  part("center", 380, 40, [item("d", 380, 40, 0)]),
  part("end", 720, 70, [item("e", 720, 40, 0), item("f", 770, 20, 1)]),
];
const dock = { x: -20, y: 0, w: 80, h: 800 };
// Drags a widget by its middle over a distance and gives the list that comes of it
function dragged(region, instance, by) {
  const from = bar.find(p => p.region === region).items.find(i => i.instance === instance);
  const own = { surfaceId: "shell", region, instance };
  const box = { x: from.x, y: from.y + by, w: from.w, h: from.h };
  const action = D.resolveDrop(bar, { x: 20, y: box.y + box.h / 2 }, { ref: own, box, dock });
  const lists = Object.fromEntries(bar.map(p => [p.region, p.items.map(i => i.instance)]));
  lists[region].splice(lists[region].indexOf(instance), 1); // As LayoutSchema.moveWidget does
  if (action.target) lists[action.target.region].splice(action.target.index, 0, instance);
  return { text: Object.values(lists).map(l => l.join("")).join(" "), ...D.arrange(bar, action, own, from, 10), from };
}
eq(dragged("start", "a", 0).text, "abc d ef", "not moved: the same place");
eq(dragged("start", "a", 25).text, "bac d ef", "one place later is one place, not two");
eq(dragged("start", "a", 60).text, "bca d ef", "two places later");
eq(dragged("start", "c", -25).text, "acb d ef", "one place earlier");
eq(dragged("start", "c", -100).text, "cab d ef", "to the front past a large one");
eq(dragged("start", "b", 280).text, "ac bd ef", "into the middle part");
eq(dragged("end", "f", -745).text, "fabc d e", "from one end of the bar to the other");
eq(dragged("end", "e", 40).text, "abc d fe", "within the end part");
eq(kind(bar, { x: 55, y: 200 }, { type: "x", dock }), "add", "just beside the bar still counts as the bar");
eq(kind(bar, { x: 300, y: 200 }, { type: "x", dock }), "none", "far from it does not");

// ── arrange ─────────────────────────────────────────────────────────────────
const shift = (r, instance) => r.shifts.find(s => s.instance === instance).y;
let r1 = dragged("start", "a", 25);
eq([shift(r1, "b"), shift(r1, "c"), r1.slot.y], [-90, 0, 40], "the neighbour takes the place, the one after it stays");
eq([shift(r1, "d"), shift(r1, "e")], [0, 0], "other parts stay when nothing gets longer");
r1 = dragged("start", "b", 0);
assert(r1.shifts.every(s => s.x === 0 && s.y === 0) && r1.slot.y === 100, "at its own place nothing slides");
r1 = dragged("end", "f", -745);
eq([r1.slot.y, shift(r1, "a"), shift(r1, "c")], [10, 30, 30], "the start part makes room downwards");
eq(shift(r1, "e"), 30, "the end part stays against the end");
eq(shift(r1, "d"), 30, "the middle stays between them");
r1 = D.arrange(bar, { kind: "remove", ref }, { surfaceId: "shell", region: "end", instance: "e" }, { w: 30, h: 40 }, 10);
eq([r1.slot, shift(r1, "f"), shift(r1, "d")], [null, 0, 25], "removing closes the gap");
r1 = D.arrange(bar, { kind: "none" }, { surfaceId: "shell", region: "start", instance: "a" }, { w: 30, h: 80 }, 10);
assert(r1.shifts.every(s => s.y === 0), "with nowhere to go everything stands as before");
const empty = [part("start", 10, 0, []), part("end", 790, 0, [])];
eq(D.arrange(empty, { kind: "add", target: { surfaceId: "shell", region: "end", index: 0 }, place: 0 }, null, { w: 30, h: 40 }, 10).slot.y, 750, "the first one of an empty end part stands against the end");

// ── stepFrom ────────────────────────────────────────────────────────────────
const lists = [[{ instance: "a" }, { instance: "b", enabled: false }, { instance: "c" }], [], [{ instance: "e" }]];
eq(D.stepFrom(lists, "a", 1), { list: 0, index: 2 }, "a step passes over hidden widgets");
eq(D.stepFrom(lists, "c", 1), { list: 1, index: 0 }, "a step past the end goes to the next part");
eq(D.stepFrom(lists, "e", -1), { list: 1, index: 0 }, "a step back goes to the part before");
eq([D.stepFrom(lists, "a", -1), D.stepFrom(lists, "e", 1), D.stepFrom(lists, "x", 1)], [null, null, null], "nothing beyond the ends");

// ── grab boxes ──────────────────────────────────────────────────────────────
// The palette only adds helpers (a spacer defaults to 0×0, a separator is a
// hairline), and a zero-size rect can never be hit: dragging such a widget to
// the trash silently did nothing.
const zero = { instance: "spacer", type: "spacer", x: 30, y: 824, w: 0, h: 0, rawIndex: 2 };
eq(D.grabRect(zero, 20, 4), { x: 20, y: 814, w: 20, h: 20 }, "a zero-size helper gets a floor");
eq(D.grabRect({ x: 10, y: 8, w: 19, h: 1 }, 20, 4), { x: 6, y: -1.5, w: 27, h: 20 }, "a hairline separator gets a floor on its thin axis");
eq(D.grabRect({ x: 0, y: 0, w: 40, h: 48 }, 20, 4), { x: -4, y: -4, w: 48, h: 56 }, "a normal widget keeps its halo");
eq(D.grabRect({ x: 5, y: 5 }, 20, 4), { x: -5, y: -5, w: 20, h: 20 }, "a missing size still yields a box");

const helperTargets = [
  { surfaceId: "shell", region: "end", items: [
    { instance: "tray", type: "tray", x: 10, y: 776, w: 40, h: 48, rawIndex: 0 },
    { instance: "spacer", type: "spacer", x: 30, y: 824, w: 0, h: 0, rawIndex: 1 },
    { instance: "separator", type: "separator", x: 10, y: 836, w: 19, h: 1, rawIndex: 2 },
  ] },
];
eq(D.itemAt(helperTargets, { x: 30, y: 824 }, 20, 4).instance, "spacer", "a zero-size spacer is grabbable at its position");
eq(D.itemAt(helperTargets, { x: 30, y: 829 }, 20, 4).instance, "spacer", "the spacer's floor covers a few pixels around it");
eq(D.itemAt(helperTargets, { x: 13, y: 839 }, 20, 4).instance, "separator", "a separator is grabbable beside its hairline");
eq(D.itemAt(helperTargets, { x: 30, y: 800 }, 20, 4).instance, "tray", "a normal widget is still hit inside its halo");
eq(D.itemAt(helperTargets, { x: 30, y: 880 }, 20, 4), null, "nothing is hit far from every box");
eq(D.itemAt([], { x: 0, y: 0 }, 20, 4), null, "no targets means no hit");

// Overlap: a tiny helper's floor reaches into its neighbour; nearest centre
// must give the helper the press on its own marker, not the big neighbour.
const overlapTargets = [
  { surfaceId: "shell", region: "end", items: [
    { instance: "clock", type: "clock", x: 10, y: 700, w: 40, h: 133, rawIndex: 0 },
    { instance: "spacer", type: "spacer", x: 30, y: 836, w: 0, h: 0, rawIndex: 1 },
  ] },
];
eq(D.itemAt(overlapTargets, { x: 30, y: 836 }, 20, 4).instance, "spacer", "the nearest centre wins over a tall neighbour");
eq(D.itemAt(overlapTargets, { x: 30, y: 800 }, 20, 4).instance, "clock", "a press well inside the neighbour is not stolen");

// A widget in its own window: over the desktop the window moves, the bar takes it back
const alone = [
  { surfaceId: "shell", region: "end", kind: "frame", orientation: "vertical", x: 0, y: 400, w: 60, h: 300, rawCount: 0, items: [] },
  { surfaceId: "window-9", region: "", kind: "window", orientation: "horizontal", x: 300, y: 300, w: 80, h: 60, rawCount: 1,
    items: [{ instance: "clock", type: "clock", x: 320, y: 310, w: 40, h: 40, rawIndex: 0 }] },
];
const own = { ref: { surfaceId: "window-9", region: "", instance: "clock" }, dock: { x: 0, y: 0, w: 88, h: 720 }, panel: { x: 900, y: 100, w: 200, h: 200 } };
eq(D.resolveDrop(alone, { x: 700, y: 500 }, own), { kind: "place", surfaceId: "window-9" }, "over the desktop the window gets a new place");
eq(D.resolveDrop(alone, { x: 330, y: 320 }, own).kind, "place", "also when it only moved a little");
eq(D.resolveDrop(alone, { x: 30, y: 500 }, own).kind, "move", "the bar takes it back");
eq(D.resolveDrop(alone, { x: 950, y: 150 }, own).kind, "remove", "the panel removes it");

console.log("layout_edit_math: all assertions passed");
