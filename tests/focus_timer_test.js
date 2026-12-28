// FocusTimer.js unit tests — run with `node tests/focus_timer_test.js`
const fs = require("fs");
const vm = require("vm");
const ctx = {};
vm.createContext(ctx);
vm.runInContext(fs.readFileSync(__dirname + "/../shell/services/FocusTimer.js", "utf8").replace(/^\.pragma library\s*$/m, ""), ctx);

let failed = 0;
function eq(name, got, want) {
  const ok = JSON.stringify(got) === JSON.stringify(want);
  console.log(`  ${ok ? "PASS" : "FAIL"} ${name}${ok ? "" : `: got ${JSON.stringify(got)}, want ${JSON.stringify(want)}`}`);
  if (!ok) failed++;
}
const MIN = 60000, T0 = 1e12;
const set = ctx.cleanSettings({ rounds: 2 });

const seen = [];
let s = ctx.start(set, T0), now = T0;
for (let i = 0; i < 6; i++) { seen.push(`${s.phase}${s.round}:${(s.endsAt - now) / MIN}`); now = s.endsAt; s = ctx.tick(s, set, now).state; }
eq("a whole cycle and the start of the next", seen, ["work1:25", "shortBreak1:5", "work2:25", "longBreak2:15", "work1:25", "shortBreak1:5"]);
s = ctx.start(set, T0);
eq("nothing happens early", ctx.tick(s, set, T0 + 25 * MIN - 1).event, "");
eq("asleep past the end, briefly: goes on from now", (r => [r.event, r.state.phase, r.state.endsAt])(ctx.tick(s, set, T0 + 28 * MIN)), ["ended", "shortBreak", T0 + 33 * MIN]);
eq("asleep for hours: stops", (r => [r.event, r.state.phase])(ctx.tick(s, set, T0 + 200 * MIN)), ["away", "idle"]);
const p = ctx.pause(s, T0 + 10 * MIN);
eq("pause keeps the time", [ctx.remaining(p, T0 + 99 * MIN) / MIN, ctx.tick(p, set, T0 + 999 * MIN).event], [15, ""]);
eq("and resuming goes on with it", ctx.resume(p, T0 + 60 * MIN).endsAt, T0 + 75 * MIN);
eq("not by itself: waits with the full time", (st => [st.phase, st.paused, st.left / MIN])(ctx.tick(s, ctx.cleanSettings({ auto: false }), T0 + 25 * MIN).state), ["shortBreak", true, 5]);
eq("fewer rounds chosen meanwhile", ctx.next({ phase: "work", round: 4 }, set, T0, false).phase, "longBreak");

eq("silence: switches it on, then off again", [ctx.silence("", true, false), ctx.silence("ours", false, true)], [{ hold: "ours", set: true }, { hold: "", set: false }]);
eq("silence: was on already, stays on", [ctx.silence("", true, true), ctx.silence("theirs", false, true)], [{ hold: "theirs" }, { hold: "" }]);
eq("silence: again after a restart", ctx.silence("ours", true, false), { hold: "ours", set: true });

eq("odd settings are repaired one by one", (c => [c.work, c.shortBreak, c.rounds, c.silence, c.sound])(ctx.cleanSettings({ work: 50, shortBreak: "x", rounds: 99, silence: 3, sound: false })), [50, 5, 4, true, false]);
eq("odd saved states are dropped", [null, {}, { phase: "nap" }, { phase: "work", endsAt: "x", left: 0 }].map(x => ctx.cleanState(x).phase), ["idle", "idle", "idle", "idle"]);
console.log(`RESULT: ${failed} failed`);
process.exit(failed ? 1 : 0);
