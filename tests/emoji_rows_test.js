const fs = require("fs");
const vm = require("vm");
function eq(a, b, msg) {
  if (JSON.stringify(a) !== JSON.stringify(b)) throw new Error(`FAIL: ${msg}\n  got  ${JSON.stringify(a)}\n  want ${JSON.stringify(b)}`);
  console.log("  ok " + msg);
}
const c = {};
vm.createContext(c);
vm.runInContext("delete String.prototype.matchAll; delete String.prototype.replaceAll; delete Array.prototype.flat; delete Object.fromEntries;" +
  fs.readFileSync(__dirname + "/../shell/services/EmojiRows.js", "utf8").replace(/^\.pragma library\s*$/m, ""), c);
const all = c.parse(fs.readFileSync(__dirname + "/../shell/assets/emojis.tsv", "utf8"));
const first = (q, n) => c.find(all, q).slice(0, n || 1).map(r => r.emoji);

eq([all.length > 1850, all[0].emoji, all.every(r => r.emoji && r.name && c.GROUPS.indexOf(r.group) >= 0)], [true, "😀", true], "all of them, each with a name and a known group");
eq([c.parse(undefined), c.parse("# note\nbroken\n")], [[], []], "nothing, or broken lines");
eq(all.filter(r => r.tones.length).every(r => r.tones.length === 5), true, "five skin tones or none");

eq([first("dog"), first("DOG face"), first("red heart"), first("pizza")], [["🐕"], ["🐶"], ["❤️"], ["🍕"]], "search: the name itself comes first, in any case and order");
eq([first("face dog"), first("piz"), first("xyzzy")], [["🐶"], ["🍕"], []], "search: beginnings of words, nothing");
eq([c.find(all, "lol").some(r => r.emoji === "😂"), c.find(all, "  ").length === all.length], [true, true], "search: other words for it, only spaces");

const wave = all.find(r => r.name === "waving hand");
eq([c.toned(wave, 0), c.toned(wave, 5), c.toned(all[0], 3)], ["👋", "👋🏿", "😀"], "skin tone, where there is one");

eq(c.used(["a", "b", "c"], ["c", "d", "c"], 3), ["c", "d", "a"], "recent: the latest first, each once, not too many");
eq(c.known(all, ["👋🏿", "❤", "nothing", "😀", "👋"]).map(r => r.emoji), ["👋", "❤️", "😀"], "recent: with a skin tone or written another way, each once");

const e = n => all.slice(0, n);
const lines = c.lines([{ id: "recent", items: e(4) }, { id: "none", items: [] }, { id: "0", items: e(3) }], 3);
eq(lines.map(l => [l.section, l.header, l.from, l.items.length]), [["recent", true, 0, 0], ["recent", false, 0, 3], ["recent", false, 3, 1], ["0", true, 4, 0], ["0", false, 4, 3]], "lines: a title, then rows; no empty groups");
eq(c.lines([{ id: "", items: e(2) }], 3).map(l => l.header), [false], "lines: what was found has no title");
const go = (i, x, y) => c.step(lines, i, x, y);
eq([go(0, 1, 0), go(0, -1, 0), go(6, 1, 0), go(3, 1, 0)], [1, 0, 6, 4], "left and right, over the end of a row, not over the ends");
eq([go(2, 0, 1), go(3, 0, 1), go(6, 0, -1), go(1, 0, -1), go(5, 0, 1)], [3, 4, 3, 1, 5], "up and down: the same column, or the last of a shorter row");
eq([c.step([], 0, 1, 0), c.lineOf(lines, 5), c.at(lines, 5).emoji, c.at(lines, 9) === null], [0, 4, all[1].emoji, true], "no rows; where one is");
