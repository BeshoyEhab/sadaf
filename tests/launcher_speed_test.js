// The launcher scores every app on every pause in typing, on the thread that
// draws the shell. Run with `node tests/launcher_speed_test.js`
const fs = require("fs");
const vm = require("vm");

function assert(cond, msg) {
  if (!cond)
    throw new Error("FAIL: " + msg);
  console.log("  ok " + msg);
}

const read = f => fs.readFileSync(__dirname + "/../shell/" + f, "utf8");
const lev = {};
vm.createContext(lev);
vm.runInContext(read("utils/scripts/levendist.js"), lev);

// ── Same scores as the plain algorithm ──────────────────────────────────────
function plainDistance(a, b) {
  let prev = Array.from({ length: b.length + 1 }, (_, j) => j);
  for (let i = 1; i <= a.length; i++) {
    const cur = [i];
    for (let j = 1; j <= b.length; j++)
      cur[j] = Math.min(prev[j] + 1, cur[j - 1] + 1, prev[j - 1] + (a[i - 1] === b[j - 1] ? 0 : 1));
    prev = cur;
  }
  return prev[b.length];
}

function plainPartial(short, long) {
  if (!short.length)
    return 1;
  let best = 0;
  for (let i = 0; i <= long.length - short.length; i++)
    best = Math.max(best, 1 - plainDistance(short, long.slice(i, i + short.length)) / short.length);
  return best;
}

let seed = 7;
const rand = n => (seed = (seed * 1103515245 + 12345) % 2147483648) % n;
const word = (max, letters) => Array.from({ length: rand(max + 1) }, () => letters[rand(letters.length)]).join("");

const pairs = [["thubderbird", "thunderbird"], ["", "abc"], ["abc", ""], ["متصفح", "متصفح الويب"], ["firefox", "web browser"],
  ["a".repeat(31), "b" + "a".repeat(40)], ["a".repeat(32), "a".repeat(31) + "b"], ["ab".repeat(20), "ba".repeat(35)]];
for (let i = 0; i < 4000; i++)
  pairs.push([word(i % 10 ? 12 : 45, "abcd é"), word(70, "abcd é")]);

const wrong = pairs.filter(([a, b]) => {
  const [short, long] = a.length < b.length ? [a, b] : [b, a];
  return lev.levenshteinDistance(a, b) !== plainDistance(a, b) || lev.partialRatio(short, long) !== plainPartial(short, long);
});
assert(wrong.length === 0, `${pairs.length} pairs score as with the plain algorithm ${JSON.stringify(wrong[0] ?? "")}`);

// ── Little work ─────────────────────────────────────────────────────────────
// Compared with the plain algorithm on the same machine, so a slow computer
// does not fail it.
const texts = Array.from({ length: 1000 }, () => word(70, "abcdefghijklmnopqrstuvwxyz "));
const time = f => {
  const start = process.hrtime.bigint();
  for (const t of texts)
    t.length < 11 ? f(t, "thunderbird") : f("thunderbird", t);
  return Number(process.hrtime.bigint() - start);
};
const best = f => Math.min(time(f), time(f), time(f), time(f), time(f));
const ratio = best(plainPartial) / best(lev.partialRatio);
assert(ratio > 5, `finding a near match is much faster than the plain algorithm (${ratio.toFixed(1)}x)`);

// ── One search per text ─────────────────────────────────────────────────────
const appList = read("modules/launcher/AppList.qml");
const extras = read("modules/launcher/services/Extras.qml");
const apps = read("modules/launcher/services/Apps.qml");
assert(!/Extras\.mix\(\s*Apps\.search/.test(appList), "files and windows that arrive do not repeat the app search");
assert(!/Apps\.lastQuery/.test(extras), "mixing does not depend on what the search writes");
assert((apps.match(/^\s*keys = /gm) || []).length === 1, "the search fields are written in one place, only when they change");

// ── Enter right after typing ────────────────────────────────────────────────
const open = appList.slice(appList.indexOf("function openSelected"), appList.indexOf("function copyResult"));
assert(/openSelected\(\)/.test(read("modules/launcher/Content.qml")), "Enter opens through the list");
assert(open.includes("searchNow()") && open.indexOf("searchNow()") < open.indexOf("selected()"), "Enter searches for the typed text before it opens a result");
assert(!open.includes("currentItem"), "Enter does not use a row that may still show the previous results");
