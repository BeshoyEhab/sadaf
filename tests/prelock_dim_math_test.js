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

// ── leadSeconds ─────────────────────────────────────────────────────────────
eq(D.leadSeconds(300, 10), 10, "lead is the configured value");
eq(D.leadSeconds(300, 0), 0, "0 disables");
eq(D.leadSeconds(300, -5), 0, "negative disables");
eq(D.leadSeconds(300, 400), 299, "lead is clamped below the lock timeout");
eq(D.leadSeconds(1, 10), 0, "a one-second lock timeout cannot dim");
eq(D.leadSeconds(0, 10), 0, "disabled lock timeout disables the dim");

// ── dimTimeout ──────────────────────────────────────────────────────────────
// IdleMonitor.timeout is a duration, so the companion must fire at the lock
// timeout minus the lead, never at the lead itself.
eq(D.dimTimeout(300, 10), 290, "dim starts ten seconds before a five-minute lock");
eq(D.dimTimeout(300, 0), 0, "no lead means no dim timeout");
eq(D.dimTimeout(300, 299), 1, "a full-length lead still fires one second early");
eq(D.dimTimeout(300, 300), 0, "a lead equal to the lock never arms");
eq(D.dimTimeout(0, 10), 0, "a disabled lock never arms");

// ── dimTarget / lerp ────────────────────────────────────────────────────────
near(D.dimTarget(0.8), 0.32, "target is 40% of the saved value");
near(D.dimTarget(0), 0, "a black screen stays black");
near(D.lerp(0.8, 0.32, 0), 0.8, "lerp start is the saved value");
near(D.lerp(0.8, 0.32, 1), 0.32, "lerp end is the target");
near(D.lerp(0.8, 0.32, 0.5), 0.56, "lerp midpoint");
near(D.lerp(0.8, 0.32, 2), 0.32, "lerp clamps above 1");
near(D.lerp(0.8, 0.32, -1), 0.8, "lerp clamps below 0");

// ── fadeMs ──────────────────────────────────────────────────────────────────
eq(D.fadeMs(10), 2000, "the fade lasts two seconds");
eq(D.fadeMs(2), 2000, "a two-second lead fades for two seconds");
eq(D.fadeMs(1), 1000, "the fade never outlasts the lead");
eq(D.fadeMs(0), 0, "no lead means no fade");

// ── overlayOpacity ──────────────────────────────────────────────────────────
eq(D.overlayOpacity(0.8, 1), 0, "no overlay when the original was bright");
eq(D.overlayOpacity(0.5, 1), 0, "no overlay at a normal original level");
eq(D.overlayOpacity(0.2, 1), 0, "an original at the threshold needs no overlay");
near(D.overlayOpacity(0.19, 1), 0.6, "overlay reaches 60% for an already-dark screen");
near(D.overlayOpacity(0.1, 0.5), 0.3, "overlay fades to 60% below the threshold");
near(D.overlayOpacity(0.1, 0), 0, "overlay starts transparent");

console.log("\nprelock_dim_math: PASS");
