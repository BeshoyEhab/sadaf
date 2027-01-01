const fs = require("fs"), path = require("path");
const src = fs.readFileSync(path.join(__dirname, "../shell/services/PanelSizes.js"), "utf8").replace(".pragma library", "");
const s = new Function(src + "; return { KNOBS, ALL, allOf, used, knobs, limits, base };")();
let failed = 0;
function ok(cond, what, more) { console.log((cond ? "  ok " : "  FAIL ") + what + (cond ? "" : " " + JSON.stringify(more))); if (!cond) failed++; }
const same = (a, b) => JSON.stringify(a) === JSON.stringify(b);

for (const n of Object.keys(s.KNOBS))
    ok(same(s.used(n, { scale: 1, widthScale: 1, heightScale: 1 }, false, 1900, 1100), { scale: 1, width: 1, height: 1 }), n + ": the usual size stays exact");
ok(same(s.used("sidebar", { scale: 1.2, widthScale: 1.5 }, true, 1900, 1100), { scale: 1.2, width: 1.5, height: 1 }), "a wish that fits");
for (const bad of [NaN, "2", null, undefined, Infinity])
    ok(s.used("sidebar", { scale: bad, widthScale: bad }, true, 1900, 1100).scale === 1, "a broken value is the usual size: " + bad);
ok(s.used("session", { scale: 99 }, true, 1900, 2000).scale === 2, "no further than its limit");
ok(s.allOf([1, 1, 1]) === "normal" && s.allOf([0.85, 0.85]) === "small" && s.allOf([1.2, 1.2]) === "large", "one size for all is recognised");
ok(s.allOf([1, 1.2]) === "" && s.allOf([0.9, 0.9]) === "", "a mixture is none of them");
for (const n of Object.keys(s.KNOBS)) for (const size of Object.values(s.ALL))
    ok(size >= s.KNOBS[n].scale[0] && size <= s.KNOBS[n].scale[1], `${n}: ${size} is within its limits`);
let over = null;
for (const n of Object.keys(s.KNOBS)) for (const side of [true, false]) for (const [W, H] of [[1900, 1100], [1220, 700], [1000, 1900]])
    for (const scale of [0.5, 1, 1.3, 3]) for (const widthScale of [0.5, 1, 3]) {
        const u = s.used(n, { scale, widthScale }, side, W, H), b = s.base(n, side);
        if (u.scale > 1 && (b.w * u.scale > W + 1 || b.h * u.scale > H + 1) || u.width > 1 && b.w * u.scale * u.width > W + 1) over = over || { n, side, W, H, scale, widthScale, u };
    }
ok(!over, "nothing made larger leaves the screen", over);
process.exit(failed ? 1 : 0);
