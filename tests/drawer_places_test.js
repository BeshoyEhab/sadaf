const fs = require("fs");
const vm = require("vm");
function eq(a, b, msg) {
  if (JSON.stringify(a) !== JSON.stringify(b)) throw new Error(`FAIL: ${msg}\n  got  ${JSON.stringify(a)}\n  want ${JSON.stringify(b)}`);
  console.log("  ok " + msg);
}
const c = {};
vm.createContext(c);
vm.runInContext(fs.readFileSync(__dirname + "/../shell/services/DrawerPlaces.js", "utf8").replace(/^\.pragma library\s*$/m, ""), c);
const usual = bar => Object.fromEntries(c.names().map(n => [n, c.resolve(n, c.PANELS[n].old, bar)]));

eq(usual("left"), { sidebar: "right-start", dashboard: "top-center", launcher: "bottom-center", utilities: "bottom-end", session: "right-center", osd: "right-center" }, "the usual places");
eq(usual("right"), { sidebar: "left-start", dashboard: "top-center", launcher: "bottom-center", utilities: "bottom-start", session: "left-center", osd: "left-center" }, "with the bar on the right the side panels change sides");
eq(c.resolve("osd", "right-center", "right"), "right-center", "a chosen place stays, also beside the bar");
eq(c.resolve("dashboard", "left", "left"), "left-center", "a hover area moved in an older version");
eq(c.resolve("dashboard", "topRight", "left"), "top-end", "an old corner");
eq(c.resolve("sidebar", "bottomLeft", "left"), "left-end", "an old corner for the sidebar");
eq([c.resolve("sidebar", "top-center", "left"), c.resolve("dashboard", "nonsense", "left"), c.resolve("osd", undefined, "top"), c.resolve("osd", "constructor", "top")], ["right-start", "top-center", "right-center", "right-center"], "unknown and impossible places");
eq([c.placesFor("sidebar").length, c.placesFor("dashboard").length], [6, 12], "the sidebar is only for the sides");

const p = usual("left");
eq(c.move(p, "dashboard", "left-center"), { dashboard: "left-center" }, "to a free place");
eq(c.move(p, "dashboard", "bottom-center"), { dashboard: "bottom-center", launcher: "top-center" }, "to a taken one: they change places");
eq(c.move(p, "dashboard", "right-center"), { dashboard: "right-center" }, "the session menu and volume popup stand beside others");
eq(c.move(p, "session", "top-center"), { session: "top-center" }, "the session menu too");
eq(c.placesFor("sidebar").includes(c.move(p, "dashboard", "right-start").sidebar) && c.move(p, "dashboard", "right-start").sidebar !== "right-start", true, "to a side that is free");
eq([c.move(p, "sidebar", "top-center"), c.move(p, "dashboard", "top-center")], [{}, {}], "nothing to do");

// Whatever is moved where, no two panels share a place unless they may
for (const a of c.names()) for (const to of c.placesFor(a)) for (const b of c.names()) for (const to2 of c.placesFor(b)) {
  let now = { ...p, ...c.move(p, a, to) };
  now = { ...now, ...c.move(now, b, to2) };
  const fixed = c.names().filter(n => !c.PANELS[n].stacks).map(n => now[n]);
  if (new Set(fixed).size !== fixed.length || now[b] !== to2) throw new Error(`FAIL: ${a} to ${to}, ${b} to ${to2}: ${JSON.stringify(now)}`);
}
console.log("  ok every pair of moves leaves each place to one panel");

// Arranging everything on one map before it is used
const unset = Object.fromEntries(c.names().map(n => [n, c.PANELS[n].old]));
eq(c.fromStored(unset, "left"), usual("left"), "nothing chosen: the usual places");
const one = c.store(unset, "left", "dashboard", "bottom-center"), two = c.store(one, "left", "launcher", "left-center");
eq([c.fromStored(two, "left").dashboard, c.fromStored(two, "left").launcher], ["bottom-center", "left-center"], "several moves one after another");
eq(unset.dashboard, "top", "the settings themselves are not touched");
eq(c.store(two, "left", "dashboard", "top-center").dashboard, "top", "back at its usual place it has no place of its own");
eq([c.fromStored(two, "right").sidebar, c.fromStored(two, "right").launcher], ["left-start", "left-center"], "moving the taskbar to the right: only what nobody moved changes sides");
eq([c.nearestEdge(0.1, 0.5), c.nearestEdge(0.5, 0.05), c.nearestEdge(0.95, 0.4), c.nearestEdge(0.45, 0.9)], ["left", "top", "right", "bottom"], "where the taskbar lands");

eq([c.before(p, "osd"), c.before(p, "session"), c.before(p, "utilities"), c.before(p, "sidebar")], [["sidebar", "session"], ["sidebar"], [], []], "who stands beside whom");
eq(c.before({ ...p, session: "top-start", osd: "top-center" }, "osd"), ["dashboard", "session"], "also at the top");
eq(c.before({ ...p, dashboard: "right-end", launcher: "right-center" }, "launcher"), ["sidebar"], "the big ones only make room for the sidebar");

eq(c.settle(p), p, "nothing to settle");
eq(c.settle({ ...p, dashboard: "bottom-center" }).launcher !== "bottom-center", true, "the one that was put there keeps the place");
eq(c.settle({ ...p, dashboard: "bottom-center" }).dashboard, "bottom-center", "and stays");
const all = c.settle(Object.fromEntries(c.names().map(n => [n, "left-center"])));
eq(new Set(["sidebar", "dashboard", "launcher", "utilities"].map(n => all[n])).size, 4, "all at one place");

eq([c.touches("top-end", "top"), c.touches("top-end", "right"), c.touches("top-end", "left"), c.touches("right-start", "top"), c.touches("right-center", "top"), c.touches("right-end", "left")], [true, true, false, true, false, false], "which sides a panel touches");
const none = { start: 0, end: 0 };
eq(c.position("top-center", 400, 200, 1000, 700, 0, 0, none), { x: 300, y: 0 }, "open at the top");
eq(c.position("top-center", 400, 200, 1000, 700, 205, 0, none), { x: 300, y: -205 }, "slid out at the top");
eq(c.position("right-end", 400, 200, 1000, 700, 0, 50, none), { x: 550, y: 500 }, "beside another at the right");
eq(c.position("bottom-end", 400, 200, 1000, 700, 205, 0, { start: 0, end: 100 }), { x: 500, y: 705 }, "slid out at the bottom, beside the sidebar");
eq(c.position("left-end", 400, 900, 1000, 700, 0, 0, none), { x: 0, y: 0 }, "larger than the screen: its top stays visible");
eq(c.position("left-start", 400, 200, 1000, 700, 404, 0, none), { x: -404, y: 0 }, "slid out at the left");

const inset = { left: 60, right: 10, top: 10, bottom: 10 }, outer = { left: 60, right: 0, top: 0, bottom: 0 };
eq(c.strip("top", { x: 300, y: -205, width: 400, height: 200 }, 1000, 700, inset, outer), { x: 300, y: 0, width: 400, height: 10 }, "closed: only the border");
eq(c.strip("right", { x: 590, y: 100, width: 400, height: 200 }, 1000, 700, inset, outer), { x: 590, y: 100, width: 410, height: 200 }, "open: up to the edge");
eq(c.strip("left", { x: 60, y: 100, width: 400, height: 200 }, 1000, 700, inset, outer), { x: 60, y: 100, width: 400, height: 200 }, "beside the bar, not on it");
eq(c.strip("bottom", { x: 0, y: 900, width: 400, height: 200 }, 1000, 700, inset, outer), { x: 0, y: 690, width: 400, height: 10 }, "closed at the bottom");
eq([c.overlap({ x: 0, y: 0, width: 10, height: 10 }, { x: 5, y: 5, width: 10, height: 10 }, 2), c.overlap({ x: 0, y: 0, width: 10, height: 10 }, { x: 9, y: 0, width: 10, height: 10 }, 2)], [true, false], "covering, and only touching");

const bar = { edge: "left", size: 60 };
eq(c.area("dashboard", "top-center", 850, 10, 1280, 720, bar), { x: 215, y: 0, width: 850, height: 10 }, "area of the dashboard");
eq(c.area("sidebar", "right-start", 10, 75, 1280, 720, bar), { x: 1270, y: 0, width: 10, height: 75 }, "area of the sidebar");
eq(c.area("dashboard", "right-center", 850, 10, 1280, 720, bar), { x: 1270, y: 0, width: 10, height: 720 }, "turned, and no longer than the edge");
eq(c.area("launcher", "left-end", 300, 10, 1280, 720, bar), { x: 60, y: 420, width: 10, height: 300 }, "beside the bar");
eq(c.ownerAlong({ dashboard: { x: 0, y: 56, width: 850, height: 10 }, launcher: { x: 655, y: 56, width: 610, height: 10 } }, false, 760, 0), "launcher", "against the edge behind the bar: the nearer middle");
const usualMap = c.sketch(c.fromStored(c.usualStored(), "left"));
eq(c.sketch(c.fromStored(c.usualStored(), "left"), { dashboard: { w: 1, h: 1 } }), usualMap, "the usual sizes change nothing on the map");
eq(c.sketch(c.fromStored(c.usualStored(), "left"), { dashboard: { w: 9, h: 9 } }).dashboard.width, 1, "no wider than the map");
eq(c.handles("sidebar", "right-start", { x: 80, y: 0, width: 20, height: 90 }, ["widthScale"]), [{ knob: "widthScale", x: 80, y: 45, px: -1, py: 0 }], "the sidebar at the right is pulled to the left");
eq(c.handles("dashboard", "top-center", { x: 30, y: 0, width: 40, height: 30 }, ["scale", "heightScale"]), [{ knob: "scale", x: 70, y: 30, px: 2, py: 0 }, { knob: "heightScale", x: 50, y: 30, px: 0, py: 1 }], "in the middle it grows at both ends");
eq(c.ownerAlong({}, true, 0, 5), "", "nothing opens there");
eq(c.area("dashboard", "top-start", 300, 10, 1280, 720, { edge: "top", size: 60 }), { x: 0, y: 60, width: 300, height: 10 }, "under a bar at the top");
eq([c.contains({ x: 0, y: 0, width: 5, height: 5 }, 5, 5), c.contains({ x: 0, y: 0, width: 5, height: 5 }, 6, 5)], [true, false], "inside and outside");
const areas = { dashboard: { x: 200, y: 0, width: 800, height: 10 }, launcher: { x: 700, y: 0, width: 600, height: 10 } };
eq([300, 750, 950, 1200, 100].map(x => c.owner(p, areas, x, 5)), ["dashboard", "dashboard", "launcher", "launcher", ""], "in two areas the nearer one opens");
eq(c.owner({ ...p, osd: "top-center" }, { dashboard: areas.dashboard, osd: { x: 575, y: 0, width: 50, height: 10 } }, 610, 5), "dashboard", "at one place the big one opens");
eq(["left", "right", "top", "bottom"].map(e => c.distance(e, 10, 20, 100, 200)), [10, 90, 20, 180], "distance from the edges");
for (const n of c.names()) {
  const cpp = fs.readFileSync(`${__dirname}/../shell/plugin/src/Caelestia/Config/${n}config.hpp`, "utf8");
  const get = o => cpp.match(new RegExp(`hover${o}, (?:u")?(\\w+)`))[1];
  eq([get("Edge"), +get("Width"), +get("Height")], [c.PANELS[n].old, c.PANELS[n].width, c.PANELS[n].height], `${n}: the same defaults as in the config`);
}

// The map in Settings
for (const bar of ["left", "right"])
  for (const n of c.names())
    for (const place of c.placesFor(n)) {
      const all = { ...usual(bar), ...c.move(usual(bar), n, place) }, map = c.sketch(all);
      const out = c.names().filter(m => map[m].x < -1e-9 || map[m].y < -1e-9 || map[m].x + map[m].width > 1 + 1e-9 || map[m].y + map[m].height > 1 + 1e-9);
      if (out.length) throw new Error(`FAIL: ${out} leaves the map with ${n} at ${place}`);
      const at = c.spot(place);
      if (c.nearest(n, at.x, at.y) !== place) throw new Error(`FAIL: a click on ${place} gives ${c.nearest(n, at.x, at.y)}`);
    }
console.log("  ok every panel at every place stays on the map, and a click finds the place");
eq([c.nearest("dashboard", 0.5, 0.2), c.nearest("sidebar", 0.5, 0.01), c.nearest("launcher", 0.95, 0.6)], ["top-center", "left-start", "right-center"], "a click beside a place");
eq(+c.sketch(p).sidebar.height.toFixed(2), 0.76, "the sidebar ends at the utilities");
