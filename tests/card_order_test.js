// CardOrder.js unit tests — run with `node tests/card_order_test.js`
const fs = require("fs");
const vm = require("vm");
const ctx = {};
vm.createContext(ctx);
// Not in Qt's JavaScript
vm.runInContext("delete String.prototype.matchAll; delete String.prototype.replaceAll; delete Object.fromEntries; delete Array.prototype.flat; delete Array.prototype.flatMap; delete Array.prototype.at;", ctx);
vm.runInContext(fs.readFileSync(__dirname + "/../shell/utils/CardOrder.js", "utf8").replace(/^\.pragma library\s*$/m, ""), ctx);

let failed = 0;
function eq(name, got, want) {
  const ok = JSON.stringify(got) === JSON.stringify(want);
  console.log(`  ${ok ? "PASS" : "FAIL"} ${name}${ok ? "" : `: got ${JSON.stringify(got)}, want ${JSON.stringify(want)}`}`);
  if (!ok) failed++;
}
const D = [["a", true], ["b", true], ["c", false], ["d", true]].map(([id, enabled]) => ({ id, enabled }));
const show = list => list.map(e => e.id + (e.enabled ? "+" : "-")).join(" ");
const merged = saved => show(ctx.merge(saved, D));

for (const [name, saved] of [["nothing", undefined], ["null", null], ["empty", []], ["a number", 7], ["text", "abcd"], ["an object", {}], ["rubbish", [null, 3, "", {}, []]]])
  eq(`${name} gives the usual list`, merged(saved), "a+ b+ c- d+");
eq("a saved order and its switches are kept", merged([{ id: "d", enabled: false }, { id: "c", enabled: true }, { id: "b", enabled: true }, { id: "a", enabled: true }]), "d- c+ b+ a+");
eq("plain names work too", merged(["b", "a", "d", "c"]), "b+ a+ d+ c-");
eq("unknown and double names go", merged(["x", "b", "b", "a", "d", "c", "a"]), "b+ a+ d+ c-");
eq("a missing one goes after its usual neighbour", merged(["d", "b", "a"]), "d+ b+ c- a+");
eq("the first one, missing, goes first", merged(["c", "b", "d"]), "a+ c- b+ d+");
eq("a switch that is not true or false counts as usual", merged([{ id: "c", enabled: "yes" }, { id: "a" }]), "c- d+ a+ b+");
eq("a list that is no real array", merged({ 0: { id: "b", enabled: false }, length: 1 }), "a+ b- c- d+");
const usual = ctx.merge([], D);
eq("move down", show(ctx.move(usual, 0, 2)), "b+ c- a+ d+");
eq("move up", show(ctx.move(usual, 3, 0)), "d+ a+ b+ c-");
eq("past the ends nothing moves", [show(ctx.move(usual, 0, -1)), show(ctx.move(usual, 3, 4))], ["a+ b+ c- d+", "a+ b+ c- d+"]);
eq("the list itself is not changed", show(usual), "a+ b+ c- d+");
eq("switch one", show(ctx.setEnabled(usual, "c", true)), "a+ b+ c+ d+");
eq("usual order", [ctx.sameOrder(usual, D), ctx.sameOrder(ctx.move(usual, 0, 1), D)], [true, false]);
eq("reset keeps the switches", show(ctx.reset(ctx.setEnabled(ctx.move(usual, 0, 3), "b", false), D)), "a+ b- c- d+");
// Cards that share one box while they are neighbours
const groups = ids => ctx.groups(ids, ["f", "r"]).map(g => g.join("+")).join(" ");
for (const [ids, want] of [["qfr", "q f+r"], ["qrf", "q r+f"], ["fqr", "f q r"], ["rqf", "r q f"], ["frq", "f+r q"], ["rfq", "r+f q"], ["qf", "q f"], ["fr", "f+r"], ["q", "q"], ["", ""]])
  eq(`boxes for "${ids}"`, groups(ids.split("").filter(c => c)), want);
process.exit(failed ? 1 : 0);
