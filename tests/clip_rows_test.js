const fs = require("fs");
const vm = require("vm");
function eq(a, b, msg) {
  if (JSON.stringify(a) !== JSON.stringify(b)) throw new Error(`FAIL: ${msg}\n  got  ${JSON.stringify(a)}\n  want ${JSON.stringify(b)}`);
  console.log("  ok " + msg);
}
const c = {};
vm.createContext(c);
vm.runInContext(fs.readFileSync(__dirname + "/../shell/services/ClipRows.js", "utf8").replace(/^\.pragma library\s*$/m, ""), c);
const rows = c.parse("pin:17\tMy address\n12\t[[ binary data 12 KiB png 1920x1080 ]]\n11\tgit  push\torigin\n10\t   \nbroken\n");
eq(rows.map(r => r.id), ["pin:17", "12", "11"], "one row per entry, none for spaces or broken lines");
eq(rows.map(r => [r.pinned, r.picture, r.text]), [[true, false, "My address"], [false, true, "1920x1080"], [false, false, "git push origin"]], "pinned, picture, text");
const find = q => c.filter(rows, q, "picture").map(r => r.id);
eq([find(""), find("PUSH git"), find("1920"), find("Picture"), find("nothing")], [["pin:17", "12", "11"], ["11"], ["12"], ["12"], []], "search: any case, any order, numbers, pictures");
eq(c.parse(undefined), [], "nothing yet");
const many = [1, 2, 0, 0, 0].map((p, i) => ({ id: String(i), pinned: p > 0 }));
eq([c.after(many, "pin", 4), c.after(many, "newest", 0), c.after(many, "delete", 3), c.after(many, "delete", 5), c.after([], "delete", 0)], [1, 2, 3, 4, 0], "after a change: the last pinned, the newest, or the same place");
