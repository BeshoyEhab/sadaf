// What the search in Settings finds (shell/modules/nexus/navpane/SettingsSearch.js)
const fs = require("fs"), path = require("path"), assert = require("assert");
const nexus = path.join(__dirname, "../shell/modules/nexus");
const { find } = new Function(fs.readFileSync(nexus + "/navpane/SettingsSearch.js", "utf8").replace(/^\.pragma.*$/m, "") + "; return { find };")();

const qml = (file, name) => new Function("qsTr", "qsTranslate",
    "return " + fs.readFileSync(nexus + file, "utf8").split(name)[1].replace(/\}\s*$/, ""))(s => s, (c, s) => s);
const pages = qml("/PageRegistry.qml", "pages:"), rows = qml("/navpane/SearchRows.qml", "rows:");
const search = (q, live = []) => find(q, pages, rows, live);
const pageOf = r => pages[r.page].label;

// These gave an empty list while their page was closed
for (const q of ["bluetooth", "volume", "vim", "pomodoro", "battery"])
    assert(search(q).length > 0, `nothing found for "${q}"`);
assert.equal(pageOf(search("bluetooth").find(r => r.isPage)), "Connected devices");
assert(search("vim").some(r => !r.isPage && r.label.toLowerCase().includes("vim")));

assert.deepEqual(search("  "), []);
assert.deepEqual(search("qqzzxx"), []);
assert.equal(search("VOLUME").length, search("volume").length);
assert(search("e").length <= 30);

const P = [{ label: "Sound", description: "Speakers", keywords: "mic" }, { label: "Bar", description: "" }];
const R = [
    { page: 1, subs: [2], title: "Clock", label: "Show seconds", sub: "" },
    { page: 1, subs: [2], title: "Clock", label: "Enabled", sub: "First" },
    { page: 1, subs: [2], title: "Clock", label: "Enabled", sub: "Second" },
];
const f = (q, live = []) => find(q, P, R, live).map(r => r.label + r.occurrence);
assert.deepEqual(f("mic"), ["Sound0"], "keywords open the page");
assert.deepEqual(f("clock seconds"), ["Show seconds0"], "words may name the page and the row");
assert.deepEqual(f("clock"), [], "a page's name alone does not list all of its rows");
assert.deepEqual(f("second"), ["Show seconds0", "Enabled1"], "names before descriptions, right one of two");
assert.deepEqual(f("headset", [{ page: 0, subs: [], label: "My headset", sub: "" }]), ["My headset0"]);
assert.deepEqual(f("seconds", [R[0]]), ["Show seconds0"], "an open page does not list its rows twice");
console.log("  PASS settings search");
