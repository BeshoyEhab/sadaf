// Which hidden windows need a new picture. Run with `node tests/hidden_windows_test.js`
const fs = require("fs");
const vm = require("vm");

const ctx = {};
vm.createContext(ctx);
vm.runInContext(fs.readFileSync(__dirname + "/../shell/services/HiddenWindows.js", "utf8").replace(".pragma library", ""), ctx);

function eq(a, b, msg) {
  if (JSON.stringify(a) !== JSON.stringify(b))
    throw new Error(`FAIL: ${msg}: ${JSON.stringify(a)} is not ${JSON.stringify(b)}`);
  console.log("  ok " + msg);
}

const win = (address, wsId, w, h, more) => Object.assign({ address, wsId, size: [w, h] }, more);
const start = ctx.look({}, [win("a", 2, 800, 900), win("b", 2, 800, 900), win("c", 1, 1600, 900)], [1]);
const grown = [win("a", 2, 1600, 900), win("c", 1, 1600, 900)];

eq(start.wake, ["a", "b"], "all hidden ones once, when the shell starts");
const r = ctx.look(start.known, grown, [1]);
eq(r.wake, ["a"], "a window that grew on a hidden workspace");
eq(ctx.look(r.known, grown, [1]).wake, [], "only once");
eq(ctx.look(start.known, grown, [1, 2]).wake, [], "not when its workspace is on a second monitor");
eq(ctx.look(ctx.look(start.known, grown, [2]).known, grown, [1]).wake, [], "nor when it was seen meanwhile");

const moved = ctx.look({}, [win("a", 1, 800, 900), win("b", 3, 1600, 900)], [1]);
eq(ctx.look(moved.known, [win("a", 3, 790, 900), win("b", 3, 790, 900)], [1]).wake, ["a", "b"], "dragged to a hidden workspace: both windows there");

eq(ctx.look(start.known, [win("a", 2, 1600, 900, { x11: true })], [1]).wake, [], "X11 windows draw anyway");
const full = ctx.look(start.known, [win("a", 2, 1600, 900, { fixed: true })], [1]);
eq(full.wake, [], "not while it fills the screen or is behind others of its group");
eq(ctx.look(full.known, grown, [1]).wake, ["a"], "but after that");
eq(Object.keys(ctx.look({ gone: "1x1" }, [], [1]).known), [], "closed windows are forgotten");
