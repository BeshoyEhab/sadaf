// NotifHistory.js unit tests — run with `node tests/notif_history_test.js`
const fs = require("fs");
const vm = require("vm");
const ctx = {};
vm.createContext(ctx);
// Not in Qt's JavaScript
vm.runInContext("delete String.prototype.matchAll; delete String.prototype.replaceAll; delete Object.fromEntries; delete Array.prototype.flat; delete Array.prototype.flatMap; delete Array.prototype.at;", ctx);
vm.runInContext(fs.readFileSync(__dirname + "/../shell/services/NotifHistory.js", "utf8").replace(/^\.pragma library\s*$/m, ""), ctx);

let failed = 0;
function eq(name, got, want) {
  const ok = JSON.stringify(got) === JSON.stringify(want);
  console.log(`  ${ok ? "PASS" : "FAIL"} ${name}${ok ? "" : `: got ${JSON.stringify(got)}, want ${JSON.stringify(want)}`}`);
  if (!ok) failed++;
}
const n = (appName, time) => ({ appName, time });
const old = [n("a", 9), n("b", 8), n("a", 7), n("c", 6), n("a", 5)];

eq("damaged files start empty", ["", "{", "null", "{}", "[null, 3]"].map(t => ctx.parse(t).length), [0, 0, 0, 0, 0]);
eq("the format before: dates as text, dead buttons", ctx.parse(JSON.stringify([{ time: "2026-12-28T10:00:00.000Z", id: "4", summary: "s", body: "", appIcon: "", appName: "a", image: "", expireTimeout: -1, urgency: 1, resident: false, hasActionIcons: false, actions: [{ text: "x" }] }])),
  [{ time: Date.parse("2026-12-28T10:00:00Z"), id: "4", summary: "s", appName: "a" }]);
eq("saved and read again", ctx.parse(ctx.stringify([{ time: new Date(20), id: 3, appName: "z", urgency: 2, body: "b".repeat(900) }], old)).map(r => [r.time, r.appName, r.urgency, r.body?.length]).slice(0, 2), [[20, "z", 2, 500], [9, "a", null, null]]);
eq("low urgency is kept", ctx.toRecord({ time: 1, urgency: 0 }).urgency, 0);
eq("only the newest 500", (r => [r.length, r[0].time])(ctx.parse(ctx.stringify([], Array.from({ length: 700 }, (_, i) => n("a", i))))), [500, 699]);
eq("two of one app", (r => [r.taken.map(x => x.time), r.rest.map(x => x.time)])(ctx.take(old, 2, "a")), [[9, 7], [8, 6, 5]]);
eq("two of any", ctx.take(old, 2).taken.map(x => x.time), [9, 8]);
eq("groups", ctx.groups([n("c", new Date(30))], old), [{ app: "c", time: 30, older: 1 }, { app: "a", time: 9, older: 3 }, { app: "b", time: 8, older: 1 }]);
const seen = new Map(), order = list => ctx.groups([], list, seen).map(g => g.app).join("");
eq("a group stays in place when its newest is removed, and moves up for a new one",
  [order(old), order(old.slice(1)), order(old.slice(2)), order([n("c", 10), ...old.slice(2)])], ["abc", "abc", "ac", "ca"]);
eq("an app without a name", ctx.groups([], [{ time: 1 }]), [{ app: "", time: 1, older: 1 }]);
process.exit(failed ? 1 : 0);
