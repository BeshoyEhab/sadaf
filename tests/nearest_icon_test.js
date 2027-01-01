const fs = require("fs"), vm = require("vm");
const c = {};
vm.createContext(c);
vm.runInContext(fs.readFileSync(__dirname + "/../shell/modules/bar/components/Nearest.js", "utf8").replace(/^\.pragma library\s*$/m, ""), c);
function eq(a, b, msg) {
  if (a !== b) throw new Error(`FAIL: ${msg}: got ${a}, want ${b}`);
  console.log("  ok " + msg);
}
const row = [{ from: 10, to: 30 }, { from: 40, to: 60 }, { from: 60, to: 60 }, { from: 70, to: 90 }];
eq(c.nearest(row, 20), 0, "on an icon");
eq(c.nearest(row, 33), 0, "in a gap, closer to the one before");
eq(c.nearest(row, 38), 1, "in a gap, closer to the one after");
eq(c.nearest(row, 0), 0, "before the first");
eq(c.nearest(row, 500), 3, "after the last");
eq(c.nearest(row, 62), 1, "one that is not seen is never meant");
eq(c.nearest([], 5), -1, "no icons");
for (let p = 10; p <= 90; p++) if (c.nearest(row, p) < 0) throw new Error("FAIL: nothing at " + p);
console.log("  ok every place in the group opens something");
const items = [{ name: "a", visible: true, x: 0, y: 0, width: 20, height: 20 }, { name: "b", visible: false, x: 24, y: 0, width: 20, height: 20 }, { name: "c", visible: true, x: 48, y: 0, width: 20, height: 20 }];
eq(c.itemAt(items, 30, 90, false).name, "a", "a hidden icon is left out");
eq(c.itemAt(items, 40, 90, false).name, "c", "only the place along the bar counts");
