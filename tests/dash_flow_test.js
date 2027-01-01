const fs = require("fs"), path = require("path");
const src = fs.readFileSync(path.join(__dirname, "../shell/modules/dashboard/DashFlow.js"), "utf8").replace(".pragma library", "");
const f = new Function(src + "; return { rows, column };")();
const s = { weatherW: 275, userW: 340, dateW: 110, resourcesW: 138, mediaW: 200, wideH: 131, tallH: 302, mediaH: 310, gap: 12 };
let failed = 0;
function ok(cond, what, more) { console.log((cond ? "  ok " : "  FAIL ") + what + (cond ? "" : " " + JSON.stringify(more))); if (!cond) failed++; }
function sets(list) { return list.reduce((all, x) => all.concat(all.map(a => a.concat(x))), [[]]); }

const usual = { wide: ["weather", "user"], tall: ["dateTime", "calendar", "resources"], media: "right", wideBelow: false };
const r = f.rows(s, usual);
ok(r.width === 839 && r.height === 445, "the usual size", r);
ok(JSON.stringify(r.cards.calendar) === JSON.stringify({ x: 122, y: 143, width: 355, height: 302 }), "the calendar takes what is left", r.cards.calendar);
ok(JSON.stringify(r.cards.media) === JSON.stringify({ x: 639, y: 0, width: 200, height: 445 }), "the music beside both rows", r.cards.media);
const c = f.column(s, usual, 400);
ok(c.cards.dateTime.y === c.cards.weather.y && c.cards.resources.y === c.cards.media.y, "small cards share a line", c);
ok(c.height <= 920, "the column fits on a screen of 1080", c.height);

let bad = null, n = 0;
for (const wide of sets(["weather", "user"])) for (const tall of sets(["dateTime", "calendar", "resources"]))
    for (const media of ["left", "right", "hidden"]) for (const wideBelow of [false, true])
        for (const out of [f.rows(s, { wide, tall, media, wideBelow }), f.column(s, { wide, tall, media, wideBelow }, 400), f.column(s, { wide: wide.slice().reverse(), tall, media, wideBelow }, 400)]) {
            n++;
            const want = wide.concat(tall, media === "hidden" ? [] : ["media"]).sort().join();
            const got = Object.keys(out.cards), boxes = got.map(k => out.cards[k]);
            const inside = boxes.every(b => b.width > 0 && b.height > 0 && b.x >= 0 && b.y >= 0 && b.x + b.width <= out.width + 0.01 && b.y + b.height <= out.height + 0.01);
            const apart = boxes.every((a, i) => boxes.every((b, k) => i >= k || a.x + a.width <= b.x || b.x + b.width <= a.x || a.y + a.height <= b.y || b.y + b.height <= a.y));
            if (got.sort().join() !== want || !inside || !apart) bad = bad || { wide, tall, media, wideBelow, out };
        }
ok(!bad, n + " choices of cards: all there, inside, none over another", bad);
process.exit(failed ? 1 : 0);
