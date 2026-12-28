// Found.js unit tests — run with `node tests/launcher_found_test.js`
const fs = require("fs"), vm = require("vm"), os = require("os"), path = require("path"), cp = require("child_process");
const ctx = {};
vm.createContext(ctx);
vm.runInContext(fs.readFileSync(__dirname + "/../shell/modules/launcher/services/Found.js", "utf8").replace(/^\.pragma library\s*$/m, ""), ctx);
let failed = 0;
function eq(name, got, want) {
  const ok = JSON.stringify(got) === JSON.stringify(want);
  console.log(`  ${ok ? "PASS" : "FAIL"} ${name}${ok ? "" : `: got ${JSON.stringify(got)}, want ${JSON.stringify(want)}`}`);
  if (!ok) failed++;
}
const win = [["1", "Inbox - Thunderbird", "thunderbird"], ["2", "notes.md - Editor", "code"], ["3", "Notes to self", "kitty"], ["4", "a", "notes"], ["5", "notes 5", "x"]].map(([address, title, appClass]) => ({ address, title, appClass }));
eq("window by title or app, any case, every word", [ctx.matchWindows(win, "BIRD in"), ctx.matchWindows(win, "code")].map(l => l.map(w => w.address)), [["1"], ["2"]]);
eq("one letter finds no windows", ctx.matchWindows(win, "n"), []);
eq("three windows at most", ctx.matchWindows(win, "notes").length, 3);
eq("short text searches no files", [ctx.fileCommand("ab", "/h"), ctx.fileCommand("  ", "/h")], [null, null]);
const app = (id, name, keywords) => ({ id, name, genericName: "", keywords: keywords || [] });
const apps = [app("g", "KGet"), app("b", "Budget Planner"), app("m", "Money", ["budget", "bank"]), app("q", "Qt D-Bus Viewer")];
const ids = l => l.map(x => x.id || x);
eq("apps that match, then windows, files, then guesses", ids(ctx.mix(apps, ["W"], ["F"], "budget", {})), ["b", "m", "W", "F", "g", "q"]);
eq("an app picked before for this text counts as a match", ids(ctx.mix(apps, [], ["F"], "bdgt", { q: 0.5 })), ["q", "F", "g", "b", "m"]);
eq("nothing extra: the app list as it was", ids(ctx.mix(apps, [], [], "budget", {})), ["g", "b", "m", "q"]);
eq("only files", ctx.mix([], [], ["F"], "x", {}), ["F"]);
eq("icons", [{ folder: true, name: "x.png" }, { name: "a.PNG" }, { name: "b.tar.gz" }, { name: "Makefile" }].map(ctx.iconFor), ["folder", "image-x-generic", "package-x-generic", "text-x-generic"]);

if (cp.spawnSync("fd", ["--version"]).status !== 0) console.log("  SKIP searching needs fd");
else {
  const home = fs.mkdtempSync(path.join(os.tmpdir(), "found-"));
  for (const f of ["Budget 2026.ods", "work/deep/budget old.txt", "work/my-budget.pdf", ".secret/budget.txt", "node_modules/budget.js", "budget/x", "--budget -x $(touch pwned)", "b.dget.txt"]) {
    fs.mkdirSync(path.dirname(path.join(home, f)), { recursive: true });
    fs.writeFileSync(path.join(home, f), "");
  }
  const find = t => { const c = ctx.fileCommand(t, home); const r = cp.spawnSync(c[0], c.slice(1), { encoding: "utf8", cwd: home }); return ctx.rankFiles(r.stdout, t).map(x => path.relative(home, x.path) + (x.folder ? "/" : "")); };
  eq("files: names that start with it, near ones first", find("budget"), ["budget/", "Budget 2026.ods", "work/deep/budget old.txt", "--budget -x $(touch pwned)", "work/my-budget.pdf"]);
  eq("files: every word", find("budget old"), ["work/deep/budget old.txt"]);
  eq("files: text is text, not a pattern or an option", [find("b.dget"), find("--budget"), find("$(touch pwned)").length], [["b.dget.txt"], ["--budget -x $(touch pwned)"], 1]);
  eq("files: options in later words too", find("budget --exec"), []);
  eq("nothing was run", fs.existsSync(path.join(home, "pwned")), false);
  fs.rmSync(home, { recursive: true });
}
console.log(`RESULT: ${failed} failed`);
process.exit(failed ? 1 : 0);
