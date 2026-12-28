// WorkspaceKeys unit tests: run with `node tests/workspace_keys_test.js`
const fs = require("fs");
const vm = require("vm");

function assert(cond, msg) {
  if (!cond)
    throw new Error("FAIL: " + msg);
  console.log("  ok " + msg);
}

const ctx = { console };
vm.createContext(ctx);
vm.runInContext(
  fs.readFileSync(__dirname + "/../shell/services/WorkspaceKeys.js", "utf8").replace(/^\.pragma library\s*$/m, ""),
  ctx
);
const { isSpecial, keyOf, findByKey, specialNameOf } = ctx;

// Hyprland 0.57 reports `id: null` for special workspaces, which Quickshell
// turns into 0 for every one of them.
const w1 = { id: 1, name: "1" };
const w2 = { id: 2, name: "2" };
const scratch = { id: 0, name: "special:special" };
const music = { id: 0, name: "special:music" };
const all = [scratch, music, w1, w2];

assert(isSpecial(scratch) && !isSpecial(w1), "special workspaces are recognised by name");
assert(!isSpecial(null) && !isSpecial({}) && !isSpecial(undefined), "missing workspaces are not special");
assert(keyOf(w1) === 1, "normal workspaces keep their numeric id");
assert(keyOf(scratch) !== keyOf(music), "two specials with the same id get distinct keys");
assert(keyOf({ id: -98, name: "special:music" }) === keyOf(music), "pre-0.57 negative ids give the same key");
assert(keyOf(null) === undefined, "a missing workspace has no key");
assert(findByKey(all, "special:music") === music, "a special is found by its key");
assert(findByKey(all, 2) === w2, "a normal workspace is found by its key");
assert(findByKey(all, 0) === null, "id 0 never matches a special");
assert(findByKey(all, undefined) === null && findByKey(undefined, 1) === null, "missing input finds nothing");

assert(specialNameOf({ specialWorkspace: { address: "", type: "", name: "" } }) === "", "closed special (0.57 shape) is empty");
assert(specialNameOf({ specialWorkspace: { id: 0, name: "" } }) === "", "closed special (0.56 shape) is empty");
assert(specialNameOf({ specialWorkspace: { name: "special:music" } }) === "special:music", "open special gives its name");
assert(specialNameOf({}) === "" && specialNameOf(undefined) === "", "unpopulated monitor data is empty, not undefined");
