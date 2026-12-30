const fs = require("fs");
const vm = require("vm");
function eq(a, b, msg) {
  if (JSON.stringify(a) !== JSON.stringify(b)) throw new Error(`FAIL: ${msg}\n  got  ${JSON.stringify(a)}\n  want ${JSON.stringify(b)}`);
  console.log("  ok " + msg);
}
const ctx = {};
vm.createContext(ctx);
vm.runInContext(fs.readFileSync(__dirname + "/../shell/services/AppGroups.js", "utf8").replace(/^\.pragma library\s*$/m, ""), ctx);

const idOf = c => ({ firefox: "firefox", Code: "code", "code-url": "code" })[c] || "";
const win = (address, cls, recent = 0) => ({ address, title: address, cls, recent });
const ids = list => list.map(a => a.id + (a.pinned ? "*" : "") + a.windows.length);

eq(ids(ctx.group([], [], idOf)), [], "nothing pinned or open");
eq(ids(ctx.group(["code", "firefox"], [], idOf)), ["code*0", "firefox*0"], "pinned apps keep their order");
eq(ids(ctx.group(["firefox"], [win("1", "Code"), win("2", "firefox"), win("3", "code-url")], idOf)), ["firefox*1", "code2"], "windows of one app together, pinned first");
eq(ids(ctx.group([], [win("1", "thing"), win("2", "thing")], idOf)), ["class:thing2"], "an app that is not installed is still shown");
eq(ids(ctx.group([], [win("1", ""), null], idOf)), [], "a window without a class waits");
eq(ids(ctx.group(["code", "code", ""], [], idOf)), ["code*0"], "doubles and empty pins are dropped");
eq(ids(ctx.group(undefined, undefined, idOf)), [], "missing lists");
eq(ids(ctx.group([], [win("1", "constructor")], () => "constructor")), ["constructor1"], "names that JavaScript uses itself");

eq(ids(ctx.group([], [win("1", "org.quickshell"), win("2", "Code")], idOf)), ["code1"], "the shell's own windows are not apps");

const three = [win("1", "a", 4), win("2", "a", 1), win("3", "a", 2)];
eq(ctx.next(three, "9").address, "2", "from another app: the window used last");
eq(ctx.next(three, "2").address, "3", "app in front: the next window");
eq(ctx.next(three, "3").address, "1", "after the last comes the first");
eq(ctx.next([], "1"), null, "no window");

eq(ctx.toggled(["a", "b"], "a"), ["b"], "unpin");
eq(ctx.toggled(["a"], "b"), ["a", "b"], "pin at the end");
eq(ctx.toggled(undefined, "b"), ["b"], "first pin");
eq([ctx.canPin("code"), ctx.canPin("class:x"), ctx.canPin("")], [true, false, false], "only installed apps can be pinned");
