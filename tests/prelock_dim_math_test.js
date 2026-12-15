// Pure tests for the pre-lock dim math. Runs under node against the .js module
// only (no QML), the same way layout_edit_math_test.js does.
const fs = require("fs");
const vm = require("vm");

function assert(cond, msg) {
  if (!cond) throw new Error("FAIL: " + msg);
  console.log("  ok " + msg);
}
function eq(a, b, msg) {
  assert(JSON.stringify(a) === JSON.stringify(b), msg);
}
function near(a, b, msg) {
  assert(Math.abs(a - b) < 1e-9, msg + " (" + a + " ≈ " + b + ")");
}

function load(name) {
  const ctx = { console };
  vm.createContext(ctx);
  vm.runInContext(
    fs.readFileSync(__dirname + "/../shell/modules/lock/" + name, "utf8")
      .replace(/^\.pragma library\s*$/m, ""),
    ctx,
  );
  return ctx;
}

const D = load("PreLockDim.js");

// ── lockEntry ───────────────────────────────────────────────────────────────
eq(D.lockEntry([{ timeout: 180, idleAction: "dpms off" }, { timeout: 300, idleAction: "lock" }]).timeout, 300, "finds the lock entry");
eq(D.lockEntry([{ timeout: 300, idleAction: "lock" }, { timeout: 600, idleAction: "lock" }]).timeout, 300, "the first lock entry wins");
eq(D.lockEntry([{ timeout: 180, idleAction: "dpms off" }]), null, "no lock entry is null");
eq(D.lockEntry([null, undefined]), null, "null entries are skipped");
eq(D.lockEntry(undefined), null, "undefined list is null");

// ── dimDelay ────────────────────────────────────────────────────────────────
// The dim is timed independently of the lock: this is the inactivity duration.
eq(D.dimDelay(30), 30, "dim starts after the configured inactivity time");
eq(D.dimDelay(0), 0, "0 disables");
eq(D.dimDelay(-5), 0, "negative disables");
eq(D.dimDelay(undefined), 0, "missing disables");
eq(D.dimDelay(12.9), 12, "fractional seconds are floored");
eq(D.FADE_MS, 500, "the fade lasts half a second in both directions");

// ── dimTarget / lerp ────────────────────────────────────────────────────────
near(D.dimTarget(0.8), 0.24, "target is 30% of the saved value");
near(D.dimTarget(0), 0, "a black screen stays black");
near(D.lerp(0.8, 0.24, 0), 0.8, "lerp start is the saved value");
near(D.lerp(0.8, 0.24, 1), 0.24, "lerp end is the target");
near(D.lerp(0.8, 0.24, 0.5), 0.52, "lerp midpoint");
// The restore is the same lerp with progress running from 1 back to 0.
near(D.lerp(0.8, 0.24, 0.75), 0.38, "restore quarter point");
near(D.lerp(0.8, 0.24, 2), 0.24, "lerp clamps above 1");
near(D.lerp(0.8, 0.24, -1), 0.8, "lerp clamps below 0");

// ── overlayOpacity ──────────────────────────────────────────────────────────
eq(D.overlayOpacity(0.8, 1), 0, "no overlay when the original was bright");
eq(D.overlayOpacity(0.5, 1), 0, "no overlay at a normal original level");
eq(D.overlayOpacity(0.2, 1), 0, "an original at the threshold needs no overlay");
near(D.overlayOpacity(0.19, 1), 0.5, "overlay reaches 50% for an already-dark screen");
near(D.overlayOpacity(0.1, 0.5), 0.25, "overlay fades to 50% below the threshold");
near(D.overlayOpacity(0.1, 0), 0, "overlay starts transparent");

console.log("\nprelock_dim_math: PASS");
