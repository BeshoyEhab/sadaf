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

// ── nearEdge ────────────────────────────────────────────────────────────────
const screen = { width: 1920, height: 1200 };
eq(D.nearEdge({ x: 10, y: 10 }, screen, 48), "top", "corner tie resolves top first");
eq(D.nearEdge({ x: 1910, y: 600 }, screen, 48), "right", "right edge");
eq(D.nearEdge({ x: 4, y: 600 }, screen, 48), "left", "left edge");
eq(D.nearEdge({ x: 960, y: 1190 }, screen, 48), "bottom", "bottom edge");
eq(D.nearEdge({ x: 960, y: 600 }, screen, 48), "", "middle is not an edge");

// ── resolveDrop ─────────────────────────────────────────────────────────────
const base = { type: "power", screen, trash: null, chrome: [], band: 48 };
const ref = { surfaceId: "shell", region: "end", instance: "power" };

eq(D.resolveDrop([t], { x: 10, y: 60 }, base).target.index, 4, "drop below the last item maps to the raw end index");
eq(D.resolveDrop([t], { x: 10, y: 60 }, base).kind, "add", "a palette type over a target is add");

eq(D.resolveDrop([t], { x: 900, y: 1150 }, { ...base, ref, trash: { x: 900, y: 1150, r: 40 } }).kind, "remove", "trash wins over anything underneath");
eq(D.resolveDrop([t], { x: 900, y: 1150 }, { ...base, trash: { x: 900, y: 1150, r: 40 } }).reason, "trash", "a palette chip cannot be trashed");
eq(D.resolveDrop([t], { x: 900, y: 1150 }, { ...base, chrome: [ { x: 800, y: 1100, w: 400, h: 100 } ] }).reason, "chrome", "editor chrome cancels the drop");

eq(D.resolveDrop([], { x: 10, y: 10 }, base).slot, "top", "edge band creates a top panel");
eq(D.resolveDrop([], { x: 1910, y: 600 }, base).slot, "right", "edge band creates a right panel");
eq(D.resolveDrop([], { x: 960, y: 600 }, base).kind, "create-window", "nothing anywhere creates a centred window");
eq(D.resolveDrop([wA], { x: 520, y: 520 }, { ...base, ref }).kind, "create-window", "a dragged widget on empty desktop creates a window");
eq(D.resolveDrop([wA], { x: 120, y: 120 }, { ...base, ref }).kind, "move", "a dragged widget over a target moves");
eq(D.resolveDrop([wA], { x: 120, y: 120 }, { ...base, ref }).target.surfaceId, "window-1", "move carries the destination surface");
eq(D.resolveDrop([], { x: 960, y: 600 }, { ...base, ref: null }).kind, "create-window", "a palette chip on empty desktop creates a window");

console.log("layout_edit_math: all assertions passed");
