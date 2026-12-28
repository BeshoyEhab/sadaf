// NightLight.js unit tests — run with `node tests/night_light_test.js`
const fs = require("fs");
const vm = require("vm");
const ctx = {};
vm.createContext(ctx);
vm.runInContext(fs.readFileSync(__dirname + "/../shell/services/NightLight.js", "utf8").replace(/^\.pragma library\s*$/m, ""), ctx);

let failed = 0;
function eq(name, got, want) {
  const ok = JSON.stringify(got) === JSON.stringify(want);
  console.log(`  ${ok ? "PASS" : "FAIL"} ${name}${ok ? "" : `: got ${JSON.stringify(got)}, want ${JSON.stringify(want)}`}`);
  if (!ok) failed++;
}
const at = t => ctx.minutes(t);
const sun = { sunrise: "2026-12-28 06:50", sunset: "2026-12-28 17:05" };
const hours = { from: "20:00", to: "07:00" };
const on = (mode, t, s = sun, h = hours) => ctx.scheduled(mode, at(t), s, h);

eq("reads a time", at("18:30"), 1110);
eq("reads the time of a date", at("2026-12-28 17:05"), 1025);
eq("refuses nonsense", [at("25:00"), at("7"), at(""), at(undefined), at("12:75")], [-1, -1, -1, -1, -1]);
eq("sunset: before, at, after midnight", [on("sun", "17:04"), on("sun", "17:05"), on("sun", "02:00")], [false, true, true]);
eq("sunrise ends it", [on("sun", "06:49"), on("sun", "06:50")], [true, false]);
eq("no weather yet: uses the hours", [on("sun", "18:00", { sunrise: "", sunset: "" }), on("sun", "21:00", { sunrise: "", sunset: "" })], [false, true]);
eq("chosen hours ignore the sun", [on("hours", "18:00"), on("hours", "20:00"), on("hours", "07:00")], [false, true, false]);
eq("hours within one day", [on("hours", "14:00", sun, { from: "13:00", to: "15:00" }), on("hours", "16:00", sun, { from: "13:00", to: "15:00" })], [true, false]);
eq("same start and end: never", on("hours", "20:00", sun, { from: "20:00", to: "20:00" }), false);
eq("off and always", [on("off", "23:00"), on("always", "12:00"), on("bogus", "23:00")], [false, true, false]);
eq("empty settings get defaults", ctx.clean(null), { mode: "off", temperature: 4500, from: "20:00", to: "07:00" });
eq("odd settings are repaired one by one", ctx.clean({ mode: "sun", temperature: 99999, from: "x", to: "06:15" }), { mode: "sun", temperature: 4500, from: "20:00", to: "06:15" });
eq("strength: weakest, warmest, middle", [6000, 1500, 3750].map(ctx.strength), [0, 1, 0.5]);
eq("strength back to temperature", [0, 1, 0.5, -3, 9].map(ctx.temperatureFor), [6000, 1500, 3750, 6000, 1500]);
console.log(`RESULT: ${failed} failed`);
process.exit(failed ? 1 : 0);
