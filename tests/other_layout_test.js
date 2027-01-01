// The launcher finds what was typed in the wrong keyboard layout. Run with `node tests/other_layout_test.js`
const fs = require("fs");
const vm = require("vm");

const read = f => fs.readFileSync(__dirname + "/../shell/" + f, "utf8").replace(/^\.pragma library$/m, "");
function load(...files) {
  const ctx = {};
  vm.createContext(ctx);
  // Qt's JavaScript does not have these
  vm.runInContext("delete String.prototype.matchAll; delete String.prototype.replaceAll; delete Array.prototype.flat; delete Object.fromEntries;", ctx);
  for (const f of files)
    vm.runInContext(read(f), ctx);
  return ctx;
}
const constant = (ctx, name) => vm.runInContext(name, ctx);

function eq(a, b, msg) {
  if (JSON.stringify(a) !== JSON.stringify(b))
    throw new Error(`FAIL: ${msg}: ${JSON.stringify(a)} is not ${JSON.stringify(b)}`);
  console.log("  ok " + msg);
}

// The letter rows of "us" and "ara", as KeyboardLayouts gives them
const us = [..."qwertyuiop[]asdfghjkl;'zxcvbnm,./", ..."QWERTYUIOP{}ASDFGHJKL:\"ZXCVBNM<>?"];
const ara = [..."ضصثقفغعهخحجدشسيبلاتنمكطئءؤر", "ﻻ", ..."ىةوزظ", "َ", "ً", "ُ", "ٌ", "ﻹ", "إ", "`", "÷", "×", "؛", "<", ">", "ِ", "ٍ", "]", "[", "ﻷ", "أ", "ـ", "،", "/", ":", "\"", "~", "ْ", "}", "{", "ﻵ", "آ", "'", ",", ".", "؟"];
eq(us.length, ara.length, "both lists have the same keys");

const other = load("utils/OtherLayout.js");
const tables = other.tables([us, ara]);
const turned = t => other.otherTexts(t, tables);

eq(turned("بثقيهعة"), ["ferdium"], "Arabic keys give the English word");
eq(turned("ferdium"), ["بثقيهعة"], "and the other way");
eq(turned("بهقثبخء ىثص"), ["firefox new"], "spaces stay");
eq(turned("firefox 2"), [], "a sign that the other layout does not have: no guess");
eq(turned(""), [], "nothing typed");
eq(turned("  "), [], "only spaces");
eq(other.otherTexts("ferdium", other.tables([us])), [], "with one layout nothing changes");
eq(other.otherTexts("ferdium", other.tables([us, us])), [], "the same layout twice gives no second word");

// ── The search itself, out of Searcher.qml ──────────────────────────────────
const qml = read("utils/Searcher.qml");
const functions = qml.split(/^(?=    function )/m).slice(1).map(f => f.slice(0, f.indexOf("\n    }\n") + 7))
  .join("").replace(/^(\s*function \w+)\(([^)]*)\): [\w<>]+ \{/gm, (_, name, args) => `${name}(${args.replace(/: \w+/g, "")}) {`);
const search = load("utils/scripts/levendist.js");
Object.assign(search, {
  Lev: search, OtherLayout: { otherTexts: other.otherTexts, COST: constant(other, "COST"), ENOUGH: constant(other, "ENOUGH") },
  keys: ["name", "keywords"], layoutTables: tables, useUsage: true, useLearnedAliases: true, aliasIdField: "id", aliasBoostWeight: 0.5,
  aliases: {}, transformSearch: s => s
});
search.aliasBoost = q => search.aliases[q] || {};
vm.runInContext(functions, search);
const app = (name, frequency = 0, keywords = "") => ({ id: name, name, keywords, frequency });
const find = (text, ...list) => {
  search.list = list;
  return search.query(text).map(a => a.name);
};

eq(find("بثقيهعة", app("Discord"), app("Firefox"), app("Ferdium"))[0], "Ferdium", "the whole word in the wrong layout");
eq(find("بثقيه", app("Discord", 9), app("Files", 9), app("Ferdium"))[0], "Ferdium", "the start of the word");
eq(find("بثقيعة", app("Discord"), app("Files"), app("Ferdium"))[0], "Ferdium", "with a letter missing");
eq(find("ب", app("Discord"), app("Ferdium"))[0], "Ferdium", "a single letter");
eq(find("بثقيهعة", app("Discord"), app("Settings")), [], "nothing fits: nothing shown");

// Both languages have an app that fits equally well
eq(find("بثق", app("Ferdium"), app("بثق"), app("Discord")).slice(0, 2), ["بثق", "Ferdium"], "a tie goes to the language that was typed");
eq(find("ferd", app("بثقي"), app("Ferdium")).slice(0, 2), ["Ferdium", "بثقي"], "also in English");

// 0.1 is the border of a tie: usage may make the other one better by less or by more
const score = (match, usage) => match * 0.7 + usage * 0.3 * (1 - match);
eq(score(0.95, 0) - score(0.8, 0) > 0.1, true, "a start against a middle is more than a tie");
eq(find("بثق", app("Fer"), app("xx بثق"))[0], "Fer", "clearly better: the other language wins");
eq(find("بثق", app("xx fer"), app("xxx بثق"))[0], "xxx بثق", "equal: the typed one");
eq(find("بثق", app("Ferdium", 50), app("بثقيهع"))[0], "بثقيهع", "used more often, but within 0.1: the typed one");

search.aliases = { ferd: { Ferdium: 1 } };
eq(find("بثقي", app("Ferdinand"), app("Ferdium"))[0], "Ferdium", "what was picked for the word before counts in both layouts");

// ── Windows and the order with files ────────────────────────────────────────
const found = load("modules/launcher/services/Found.js");
const windows = [{ title: "Inbox", appClass: "ferdium" }, { title: "بثقيهعة notes", appClass: "kate" }];
eq(found.matchWindows(windows, "بثقيهعة", ["ferdium"]).map(w => w.appClass), ["kate", "ferdium"], "open windows too, the typed language first");
eq(found.matchWindows(windows, "ferdium").map(w => w.appClass), ["ferdium"], "without another layout as before");
const apps = [{ id: "f", name: "Ferdium" }, { id: "g", name: "Guess" }];
eq(found.mix(apps, [{ id: "w" }], [], "بثقيهعة", {}, ["ferdium"]).map(a => a.id), ["f", "w", "g"], "the app stays above windows and files");
