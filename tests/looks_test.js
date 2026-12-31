const fs = require("fs");
const vm = require("vm");
function eq(a, b, msg) {
  if (JSON.stringify(a) !== JSON.stringify(b)) throw new Error(`FAIL: ${msg}\n  got  ${JSON.stringify(a)}\n  want ${JSON.stringify(b)}`);
  console.log("  ok " + msg);
}
const root = __dirname + "/../shell/";
const load = file => {
  const c = {};
  vm.createContext(c);
  vm.runInContext(fs.readFileSync(root + file, "utf8").replace(/^\.pragma library\s*$/m, ""), c);
  return c;
};
const c = load("services/Looks.js"), widgets = load("modules/widgets/WidgetRegistry.js").WIDGETS.map(w => w.id);
const text = n => fs.readFileSync(`${root}assets/looks/${n}.sadaf`, "utf8");

eq(fs.readdirSync(root + "assets/looks").sort(), c.NAMES.map(n => n + ".sadaf").sort(), "every file is offered, and every offer has a file");
for (const n of c.NAMES) {
  const s = c.sketch(text(n)), all = [...s.regions.start, ...s.regions.center, ...s.regions.end], file = JSON.parse(text(n));
  eq([all.filter(w => !widgets.includes(w)), new Set(all).size === all.length], [[], true], `${n}: only widgets that exist, each once`);
  eq([file.format, file.kind, "scheme" in file.look, "files" in file], ["sadaf", "look", false, false], `${n}: leaves the colours alone and brings no files`);
  // Whoever uses the mouse must be able to get to the programs, the status and out again
  eq(["tray", "statusIcons", "clock"].filter(w => !all.includes(w)), [], `${n}: nothing that people need is missing`);
}
eq(c.sketch("{}"), c.sketch(text("caelestia")), "a damaged file looks like the defaults");
eq(c.sketch(text("windows")).edge, "bottom", "the edge");
const pictures = c.NAMES.map(n => JSON.stringify(c.sketch(text(n))));
eq(new Set(pictures).size, c.NAMES.length, "no two pictures are the same");
