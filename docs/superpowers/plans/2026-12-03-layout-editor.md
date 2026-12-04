# Plan C1 — Layout editor (drag-anywhere edit mode) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Add a modal edit mode that turns the real desktop into a drag-and-drop layout editor: drag widgets from a palette onto the bar, slots, panels, windows or empty desktop; reorder and move existing widgets; drop on the trash to remove; undo/redo everything, with every edit committed as it lands.

**Architecture:** `LayoutEditor` (QML singleton) owns edit state, registered surface targets and the drop resolver. Hosts register geometry providers; `LayoutDrop.js` resolves a pointer to an action; `LayoutSchema.js` mutates the layout purely; `SurfaceLayout.commit` validates, writes `GlobalConfig.layout.surfaces` and records history. The existing `drawers` ContentWindow is forced to `WlrLayer.Overlay` with a full-screen mask while editing, and `LayoutEditorCanvas` draws outlines/palette/trash above the real bar.

**Tech Stack:** Quickshell 0.3.1, QML (Qt 6), layer-shell (`WlrLayershell`), Quickshell `IpcHandler`, Node for pure-logic tests, Bash for structural/runtime gates.

**Spec:** `docs/superpowers/specs/2026-12-02-layout-editor-design.md` (commit `e7335ad5`)

## Global Constraints

- QML/Quickshell 0.3.1; **no new C++ types** (the plugin stays untouched; `./install.sh --build` is not required unless a C++ file changes).
- `qsTr(...)` everywhere. **Never `Tr.tr`** — this fork has no I18n module.
- Colours come from `Colours.palette.*`; spacing/rounding from `Tokens.*`. No hardcoded pixel sizes except the editor's own constants defined once in `LayoutEditor` (trash radius, palette height, edge band 48, hover debounce 250 ms).
- `pragma ComponentBehavior: Bound` must **not** be added to `Bar.qml`. Do not reintroduce `topLayout`/`bottomLayout` or per-region `ColumnLayout`s.
- Hosts never branch on widget ids for focus/popover/min-size; capability fields (`role`, `ownsPopover`, `wantsFocus`, `minSize`) only.
- No `Repeater` over a plain JS array model — use `Repeater { model: ScriptModel { values: ... } }` (proven pattern in `Panels.qml`/`WidgetHost.qml`).
- IPC functions have fixed arity (Quickshell rejects optional args); every verb returns a string.
- Every edit goes through `SurfaceLayout.commit`; it validates schema + widgets before writing.
- Edit state is session-only; never persisted.
- `bash tests/run.sh` must end `0 failed` before each commit; new suites are registered in `tests/run.sh`.
- Deploy every QML change to **both** `<repo>/shell/` and `~/.config/quickshell/caelestia/` (`./install.sh --update` does it; `settings.watchFiles: true` reloads live).
- Never run `./merge-upstream.sh merge-all`; never port cosmetic-only upstream commits.
- Do not delete `/tmp/opencode/hypr-cleanup-20261203-212424`; do not run sudo; do not touch `~/custom/`.

## Design decisions after self-review (flagged deviations)

The design was self-reviewed because subagents hit the free-usage limit. These are the inconsistencies found and the resolutions this plan implements. Each is a decision the user approves with the plan.

1. **Keybind:** the design says `SUPER+E`, but `hyprland/.config/hypr/hyprland/keybinds.lua:331` (and the user override at `custom/keybinds.lua:54`) bind it to the file manager. This plan binds **`SUPER+SHIFT+E`** to `caelestia:arrange`. Nexus "Arrange widgets" is the discoverable entry.
2. **Canvas host:** the design says "sibling of `BarWrapper` inside `Panels`". Those are mutually exclusive: `BarWrapper` is a sibling of `Panels` inside `Interactions` (`ContentWindow.qml:255-320`). The canvas is the **last child of `Interactions`**, above `BarWrapper`, so outlines/palette/trash paint over the bar. `Panels.qml` is not touched; `Interactions.qml` is.
3. **`Interactions.qml` added to the touched files** (design lifecycle step 5 requires it to no-op while editing; its table omits it).
4. **`targets` gains per-widget rects:** each target carries `items: [{instance, type, x, y, w, h, rawIndex, enabled}]` and `rawCount`. Without it, spike acceptance 2 ("the dock's seven widgets with rects") cannot be met by the design's flat shape.
5. **`editState` IPC added:** `hyprctl layers -j` reports layer/geometry but never the input mask. `editState` reports the editor's own geometry (screen, palette, trash) so runtime tests do not hardcode pixels; the mask itself is proven by an opt-in pointer check in Task 1.
6. **`LayoutDrop.js` added:** the drop resolver is pure geometry + intent, so it lives in a Node-testable module instead of QML glue (same pattern as `DisplayMath.js`, `Keybinds.js`).
7. **`addWidget` helper added to the schema** (generic add to a frame region or surface `items`); `addWidgetToFrame` is the thin, design-named wrapper.
8. **No-op detection compares the stored config, not the derived layout.** Otherwise the first edit that equals the in-memory migration would be silently dropped and never persisted.
9. **Spike wiring is promoted, not thrown away.** Task 1 is the spike the design requires. Its acceptance list *is* the walking skeleton (targets + mask + one drop). The temporary `LayoutSpike.qml` singleton is deleted in Task 5, but its bindings move into `LayoutEditor` and its measurements are recorded in Task 1, so no investigation is repeated. Task 2 onward adds the tests that pin the behaviour.

## File Structure

| File | Responsibility |
|---|---|
| `shell/modules/surfaces/LayoutSchema.js` | Pure schema mutators (modify) |
| `shell/modules/surfaces/LayoutDrop.js` | Pure drop resolver + geometry helpers (new) |
| `shell/modules/surfaces/LayoutEditor.qml` | Edit state, provider registry, history-agnostic apply, IPC-facing functions (new singleton) |
| `shell/modules/surfaces/LayoutEditorCanvas.qml` | Outlines, palette, trash, ghost, banner, pointer/keyboard (new) |
| `shell/modules/surfaces/SurfaceLayout.qml` | History, `undo`/`redo`, `edit`/`targets`/`move`/`add`/`drop` IPC (modify) |
| `shell/modules/drawers/ContentWindow.qml` | Layer/mask/keyboard override while editing (modify) |
| `shell/modules/drawers/Interactions.qml` | Hosts the canvas; no-op hover while editing (modify) |
| `shell/modules/bar/BarWrapper.qml` | `forceVisible`, register/unregister the three region hosts (modify) |
| `shell/modules/bar/Bar.qml` | Expose `regionHosts`, suppress `checkPopout` while editing (modify) |
| `shell/modules/surfaces/FrameSlot.qml` | Register the slot provider (modify) |
| `shell/modules/surfaces/PanelSurface.qml` | Register the panel provider with slot-derived origin (modify) |
| `shell/modules/surfaces/WindowSurface.qml` | Register the window provider; editor supplies position (modify) |
| `shell/shell.qml` | Force `LayoutEditor` to instantiate (modify) |
| `shell/modules/Shortcuts.qml` | `caelestia:arrange` (modify) |
| `shell/modules/nexus/WindowFactory.qml` | `closeAll()` so edit mode closes Nexus (modify) |
| `shell/modules/nexus/pages/PanelsPage.qml` | "Arrange widgets" row (modify) |
| `hyprland/.config/hypr/hyprland/keybinds.lua` | `SUPER + SHIFT + E` → `caelestia:arrange` (modify) |
| `tests/layout_schema_test.js` | Extend with mutator cases (modify) |
| `tests/layout_edit_math_test.js` / `.sh` | `insertIndexFor` + `LayoutDrop` (new) |
| `tests/layout_editor_test.sh` | Structural gates for editor/canvas/wiring (new) |
| `tests/layout_editor_e2e.sh` | Opt-in IPC end-to-end (new, not in `run.sh`) |
| `tests/layout_service_test.sh` | History/undo structural gates (modify) |
| `tests/qml_cliprect_test.sh` | ClipRect count 18 → 19 when the palette uses ClipRect (modify) |
| `tests/run.sh` | Register the two new non-opt-in suites (modify) |
| `AGENTS.md` | Editor section + IPC list (modify) |

## Review Focus

Inputs/conditions the spec implies but no task's code obviously covers. Each line names the test that pins it, in the owning task.

1. **Entering edit mode while the bar is unloaded** (persistent=false, not hovered): registration must happen after `forceVisible` loads the `Loader`, or `targets` is empty. Test: Task 5 structural (`shouldBeVisible` includes `forceVisible`, registration in `Loader.onLoaded`) + Task 8 e2e (`edit on` then 7 targets).
2. **Mask/layer not restored** after Escape/IPC/crash: the non-editing expressions must be byte-identical to today's. Test: Task 6 structural exact-string gate + e2e layer level 2 after `edit off`.
3. **Last widget leaves a window/panel:** the surface must disappear, never linger empty; the frame must never disappear. Test: Task 3 schema.
4. **Duplicate singleton drop** (`activeWindow`, `logo`, …): refusal must be visible inline and must not push history. Test: Task 8 e2e `add activeWindow shell center 0` → `refused`, message set, `undo` still reverts the previous edit.
5. **Drop on editor chrome** (palette card, banner) must cancel, not create a floating window on top of the palette. Test: Task 2 `LayoutDrop` chrome rects.
6. **Cross-screen providers:** a panel/window on another monitor contributes no targets. Test: Task 5 structural (provider filter); a second headless output is out of scope, so the filter is unit-pinned by the `screenName` guard.

---

### Task 1: Spike — geometry, layer/mask, one IPC drop (gate)

Throwaway-quality walking skeleton. No new tests in this task; the acceptance script below is the gate. Its wiring is promoted into `LayoutEditor` in Task 5 (decision 9), so it must be written as if it will be hardened.

**Files:**
- Create: `shell/modules/surfaces/LayoutSpike.qml` (temporary singleton; deleted in Task 5 when `LayoutEditor` replaces it)
- Modify: `shell/modules/drawers/ContentWindow.qml`, `shell/modules/bar/BarWrapper.qml`, `shell/modules/surfaces/SurfaceLayout.qml`, `shell/shell.qml`
- Create: `tests/layout_spike.sh` (manual script, **not** registered in `tests/run.sh`)

**Interfaces:**
- Produces (for verification only): IPC `layout spikeEdit <on|off>`, `layout spikeTargets`, `layout spikeDrop <x> <y>`, `layout spikeUndo`.

- [ ] **Step 1: Add the spike singleton**

`LayoutSpike.qml` (temporary, `pragma Singleton`):
```qml
property bool active: false
property string screenName: ""
function register(screenName, region, host): void   // pushes {screenName, region, host}
function targetsJson(): string                      // [{surfaceId:"shell", region, kind:"frame", orientation, x,y,w,h, items:[...]}]
function dropClockToStart(): bool                   // one hardcoded frame reorder (splice + write)
```
`targetsJson` maps `host.mapToItem(null, 0, 0)` and each `frame.mapToItem(null, 0, 0)`; the drawers window is at `0,0` and full-screen, so these are screen coordinates.

- [ ] **Step 2: Force the layer/mask and the bar**

In `ContentWindow.qml`:
```qml
WlrLayershell.layer: LayoutSpike.active ? WlrLayer.Overlay : (<today's expression>)
mask: LayoutSpike.active ? fullScreenRegion : (<today's expression>)
WlrLayershell.keyboardFocus: LayoutSpike.active || (<today's expression>) ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
```
In `BarWrapper.qml`: `forceVisible: LayoutSpike.active` folded into `shouldBeVisible`, and register the three hosts once `Loader.onLoaded` fires (add `Bar.regionHosts` in this step, then read it from `content.item`).

In the spike only, draw a `Rectangle { anchors.fill: parent; color: "#08ffffff" }` inside `ContentWindow` gated on `LayoutSpike.active` so a screenshot proves the surface covers the screen (2% tint).

`shell.qml`: add `readonly property bool spikeActive: LayoutSpike.active` inside the existing `QtObject`.

- [ ] **Step 3: Add the spike IPC**

In `SurfaceLayout.qml`'s `IpcHandler`:
```qml
function spikeEdit(state: string): string
function spikeTargets(): string
function spikeDrop(x: real, y: real): string
function spikeUndo(): string
```
`spikeDrop` finds the registered region whose rect contains the point and moves `clock` to its first index; `spikeUndo` restores a snapshot taken before the drop.

- [ ] **Step 4: Deploy and restart**

Run: `./install.sh --update`
Expected: files copied; shell reloads (`settings.watchFiles`). If not, `qs -c caelestia kill && qs -c caelestia &`.

- [ ] **Step 5: Run acceptance checks (in order)**

```bash
qs -c caelestia ipc call layout spikeEdit on
hyprctl layers -j | jq -r '.["eDP-1"].levels | to_entries[] | .key as $l | .value[] | select(.namespace=="caelestia-drawers") | "level=\($l) \(.w)x\(.h)"'
grim /tmp/opencode/spike-edit.png
qs -c caelestia ipc call layout spikeTargets | jq
qs -c caelestia ipc call layout spikeDrop 4 60
qs -c caelestia ipc call layout list | jq '.surfaces[0].regions'
qs -c caelestia ipc call layout spikeUndo
qs -c caelestia ipc call layout spikeEdit off
hyprctl layers -j | jq -r '.["eDP-1"].levels | to_entries[] | .key as $l | .value[] | select(.namespace=="caelestia-drawers") | "level=\($l)"'
```

- [ ] **Step 6: Record results and gate**

Expected evidence:
1. `level=3 1920x1200` while editing; screenshot shows the tint over the whole screen.
2. `spikeTargets` lists 7 dock widgets with positive rects inside the bar strip (`x < 40` for the left bar); the clock rect is inside the clock glyph area (compare the crop with `grim`).
3. `spikeTargets` still lists the dock after the drop (bar reflowed); `regions.start[0].type == "clock"`; `spikeUndo` restores `end` order `tray,clock,statusIcons,power`.
4. `level=2` after `spikeEdit off`; the broker still works: `layout popover battery` then `layout popoverState` → `open:battery@…`, then `layout popover ""`. Hover popovers after leaving need a real pointer (ask the user).
5. Opt-in pointer check (**ask the user first**): focus a terminal, click empty desktop at `(960,600)` while editing → `hyprctl activewindow` unchanged; repeat with edit off → focus changes to the workspace. If the user declines, mark the mask check "structural only" and note it.

**STOP** if any of 1–4 fails: do not continue. Report which one failed and propose the hybrid fallback (design approach 2) before writing more code.

- [ ] **Step 7: Commit**

```bash
git add shell/modules/surfaces/LayoutSpike.qml shell/modules/drawers/ContentWindow.qml \
        shell/modules/bar/BarWrapper.qml shell/modules/surfaces/SurfaceLayout.qml \
        shell/shell.qml tests/layout_spike.sh
git commit -m "spike(layout): prove drawer geometry, overlay mask and an IPC drop"
```

---

### Task 2: `insertIndexFor` + `LayoutDrop` (pure math)

**Files:**
- Modify: `shell/modules/surfaces/LayoutSchema.js`
- Create: `shell/modules/surfaces/LayoutDrop.js`
- Create: `tests/layout_edit_math_test.js`, `tests/layout_edit_math_test.sh`
- Modify: `tests/run.sh`

**Interfaces:**
- Produces:
  - `LayoutSchema.insertIndexFor(rects, point, orientation) -> int` — `rects` are `{x,y,w,h}` in visual order, `point` is `{x,y}`, `orientation` is `"horizontal"|"vertical"`; returns a **visible** index `0..rects.length`.
  - `LayoutDrop.targetAt(targets, point) -> {target, item}|null`
  - `LayoutDrop.nearEdge(point, screen, band) -> ""|"top"|"bottom"|"left"|"right"`
  - `LayoutDrop.resolveDrop(targets, point, opts) -> action`
  - `LayoutDrop.pointInRect(point, rect) -> bool`, `LayoutDrop.pointInCircle(point, circle) -> bool`
  - `action` is one of:
    - `{kind:"none", reason:"chrome"|"trash"|"no-target"}`
    - `{kind:"remove", ref}`
    - `{kind:"move", ref, target:{surfaceId, region, index}}`
    - `{kind:"add", type, target:{surfaceId, region, index}}`
    - `{kind:"create-panel", ref?, type, slot}`
    - `{kind:"create-window", ref?, type}`
  - `opts = {ref, type, screen:{width,height}, trash:{x,y,r}, chrome:[rect], band}`

- [ ] **Step 1: Write the failing tests**

`tests/layout_edit_math_test.js` (loaded with `vm`, same pattern as `layout_schema_test.js`):
```js
// horizontal gaps by item centre
const r = [ {x:0,y:0,w:20,h:10}, {x:30,y:0,w:20,h:10}, {x:60,y:0,w:20,h:10} ];
eq(L.insertIndexFor(r, {x:10,y:5}, "horizontal"), 0);
eq(L.insertIndexFor(r, {x:25,y:5}, "horizontal"), 1);
eq(L.insertIndexFor(r, {x:55,y:5}, "horizontal"), 2);
eq(L.insertIndexFor(r, {x:100,y:5}, "horizontal"), 3);
eq(L.insertIndexFor(r, {x:-10,y:5}, "horizontal"), 0);
eq(L.insertIndexFor([], {x:0,y:0}, "horizontal"), 0);
// vertical uses y even when x is inside
const v = [ {x:0,y:0,w:10,h:20}, {x:0,y:30,w:10,h:20}, {x:0,y:60,w:10,h:20} ];
eq(L.insertIndexFor(v, {x:5,y:55}, "vertical"), 2);
eq(L.insertIndexFor(v, {x:5,y:5}, "horizontal"), 0);   // orientation is authoritative
// raw-index mapping: items[].rawIndex + rawCount survive disabled gaps
const t = { surfaceId:"shell", region:"end", kind:"frame", orientation:"vertical", x:0,y:0,w:30,h:300,
            rawCount:4, items:[ {instance:"tray",type:"tray",x:0,y:0,w:30,h:20,rawIndex:0},
                                 {instance:"clock",type:"clock",x:0,y:30,w:30,h:20,rawIndex:2} ] };
eq(D.resolveDrop([t], {x:10,y:60}, {type:"power", screen:{width:1920,height:1200}, trash:null, chrome:[], band:48}).target.index, 4);
// trash wins over a widget underneath
eq(D.resolveDrop([t], {x:900,y:1150}, {ref:{surfaceId:"shell",region:"end",instance:"power"}, type:"power", screen:{width:1920,height:1200}, trash:{x:900,y:1150,r:40}, chrome:[], band:48}).kind, "remove");
eq(D.resolveDrop([t], {x:900,y:1150}, {type:"power", screen:{width:1920,height:1200}, trash:{x:900,y:1150,r:40}, chrome:[], band:48}).reason, "trash", "a palette chip cannot be trashed");
// chrome cancels
eq(D.resolveDrop([t], {x:900,y:1150}, {type:"power", screen:{width:1920,height:1200}, trash:null, chrome:[{x:800,y:1100,w:400,h:100}], band:48}).reason, "chrome");
// edge band creates a panel; corner tie is deterministic (top first)
eq(D.resolveDrop([], {x:10,y:10}, {type:"clock", screen:{width:1920,height:1200}, trash:null, chrome:[], band:48}).slot, "top");
eq(D.resolveDrop([], {x:1910,y:600}, {type:"clock", screen:{width:1920,height:1200}, trash:null, chrome:[], band:48}).slot, "right");
// nothing anywhere -> centred window
eq(D.resolveDrop([], {x:960,y:600}, {type:"clock", screen:{width:1920,height:1200}, trash:null, chrome:[], band:48}).kind, "create-window");
// overlapping windows: lower focusHistoryID wins, item hit beats surface hit
const wA = { surfaceId:"window-1", kind:"window", orientation:"horizontal", focusHistoryID: 4,
             x:100,y:100,w:400,h:300, rawCount:1, items:[{instance:"clock",type:"clock",x:100,y:100,w:100,h:40,rawIndex:0}] };
const wB = { surfaceId:"window-2", kind:"window", orientation:"horizontal", focusHistoryID: 1,
             x:150,y:150,w:400,h:300, rawCount:1, items:[{instance:"tray",type:"tray",x:150,y:150,w:100,h:40,rawIndex:0}] };
eq(D.targetAt([wA, wB], {x:160,y:160}).target.surfaceId, "window-2", "most recently focused window wins");
eq(D.targetAt([wB, wA], {x:120,y:120}).target.surfaceId, "window-1", "a point only wA covers hits wA");
eq(D.resolveDrop([wA], {x:520,y:520}, {ref:{surfaceId:"shell",region:"end",instance:"power"}, type:"power", screen:{width:1920,height:1200}, trash:null, chrome:[], band:48}).kind, "create-window", "a dragged widget dropped on empty desktop creates a window");
eq(D.resolveDrop([wA], {x:120,y:120}, {ref:{surfaceId:"shell",region:"end",instance:"power"}, type:"power", screen:{width:1920,height:1200}, trash:null, chrome:[], band:48}).kind, "move", "a dragged widget over a target moves");
```

- [ ] **Step 2: Run it to verify it fails**

Run: `node tests/layout_edit_math_test.js`
Expected: `TypeError`/`undefined function` (no `insertIndexFor`, no `LayoutDrop.js`).

- [ ] **Step 3: Implement**

`LayoutSchema.insertIndexFor`: count items whose centre precedes the pointer along the orientation axis; return that count. Ignore items without numeric `w/h`.

`LayoutDrop.resolveDrop`, in this exact order:
1. `trash` circle contains the point → `remove` when `opts.ref` is set, otherwise `{kind:"none", reason:"trash"}` (a palette chip cannot be trashed).
2. Any `opts.chrome` rect contains the point → `none, reason:"chrome"`.
3. `targetAt` hit: map `insertIndexFor`'s visible index to a raw index via `items[visibleIndex].rawIndex` (or `rawCount` at the end); return `move` when `opts.ref`, else `add`.
4. `nearEdge` → `create-panel` with that slot; `move` carries `ref`, palette carries `type`.
5. Otherwise `create-window`.
`targetAt` gathers every containing target; picks the candidate with the lowest numeric `focusHistoryID` (`Infinity` when absent), keeping the first on ties; inside it prefers an item rect, else the surface rect.

- [ ] **Step 4: Run it to verify it passes + register**

```bash
node tests/layout_edit_math_test.js        # all assertions passed
```
Add `test_suite "layout_edit_math_test" "tests/layout_edit_math_test.sh"` after `layout_schema_test` in `tests/run.sh`.

- [ ] **Step 5: Commit**

```bash
git add shell/modules/surfaces/LayoutSchema.js shell/modules/surfaces/LayoutDrop.js \
        tests/layout_edit_math_test.js tests/layout_edit_math_test.sh tests/run.sh
git commit -m "feat(layout): pure insertion math and drop resolver"
```

---

### Task 3: Schema mutators (`takeWidget`, `insertWidget`, `moveWidget`, `removeWidget`, `addWidget`)

**Files:**
- Modify: `shell/modules/surfaces/LayoutSchema.js`
- Modify: `tests/layout_schema_test.js`

**Interfaces:**
- Produces (all normalize and return a **new** layout; input untouched):
  - `takeWidget(layout, ref) -> {layout, item}` — `ref = {surfaceId, region, instance}`; `region` only for the frame. Removes the item; a non-frame surface left empty is removed. Missing ref → `{layout: normalized, item: null}`.
  - `insertWidget(layout, item, target) -> layout` — `target = {surfaceId?, region?, index?, create?, slot?, mount?, screen?}`. `create:"window"|"panel"` creates the surface. `index < 0` appends. Clamps.
  - `moveWidget(layout, ref, target) -> layout`
  - `removeWidget(layout, ref) -> layout` (`takeWidget(...).layout`)
  - `addWidget(layout, type, target) -> layout` — fresh instance via `nextInstanceId` scoped to the destination list
  - `addWidgetToFrame(layout, type, region, index) -> layout` — wrapper over `addWidget` with the frame id

- [ ] **Step 1: Write the failing tests** (append to `tests/layout_schema_test.js`)

```js
const moved = L.moveWidget(migrated, {surfaceId:"shell",region:"end",instance:"clock"},
                           {surfaceId:"shell",region:"start",index:0});
eq(types(L.frameSurface(moved).regions.start), "clock,logo,workspaces", "frame reorder lands at the index");
eq(types(L.frameSurface(moved).regions.end), "tray,statusIcons,power", "source region loses the item");
eq(moved.surfaces[0].regions.start[0].instance, "clock", "instance preserved on move");
assert(L.validate(moved, ids).ok, "moveWidget output validates");
eq(JSON.stringify(migrated.surfaces), JSON.stringify(L.fromBarEntries(entries, regions, ids).surfaces), "moveWidget does not mutate its input");

const toWin = L.moveWidget(migrated, {surfaceId:"shell",region:"end",instance:"clock"},
                           {create:"window", screen:"eDP-1"});
eq(L.windowsFor(toWin, "eDP-1").length, 1, "move to a new window creates the surface");
eq(L.windowsFor(toWin, "eDP-1")[0].items[0].instance, "clock", "moved item keeps its instance");
eq(L.frameSurface(toWin).regions.end.some(i => i.type === "clock"), false, "moved item left the frame");

const winBack = L.moveWidget(toWin, {surfaceId:L.windowsFor(toWin,"eDP-1")[0].id, region:"", instance:"clock"},
                             {surfaceId:"shell", region:"end", index:2});
eq(types(L.frameSurface(winBack).regions.end), "tray,clock,statusIcons,power", "window to frame restores the order");
eq(winBack.surfaces.some(s => s.kind === "window"), false, "emptied window surface is removed");

const removed = L.removeWidget(migrated, {surfaceId:"shell",region:"start",instance:"logo"});
eq(types(L.frameSurface(removed).regions.start), "workspaces", "removeWidget removes a frame item");
assert(L.frameSurface(removed) !== null, "the frame is never removed");

const added = L.addWidgetToFrame(migrated, "clock", "start", 1);
eq(types(L.frameSurface(added).regions.start), "logo,clock,workspaces", "addWidgetToFrame inserts at the index");
eq(L.frameSurface(added).regions.start[1].instance, "clock-2", "second clock gets clock-2");
assert(L.validate(added, ids).ok, "addWidgetToFrame output validates");
eq(JSON.stringify(L.addWidgetToFrame(migrated, "clock", "nope", 0).surfaces),
   JSON.stringify(L.normalize(migrated).surfaces), "unknown region is a no-op");
const taken = L.takeWidget(migrated, {surfaceId:"shell",region:"end",instance:"missing"});
eq(taken.item, null, "missing ref yields no item");
eq(JSON.stringify(taken.layout.surfaces), JSON.stringify(L.normalize(migrated).surfaces), "missing ref leaves the layout untouched");
```

- [ ] **Step 2: Run to verify it fails**

Run: `node tests/layout_schema_test.js`
Expected: `L.moveWidget is not a function`.

- [ ] **Step 3: Implement** the six functions. Reuse `copyObject`/`cloneItem`/`emptySurface`/`nextSurfaceId`. Frame insertion always sets `item.region`; surface insertion sets it to `""`.

- [ ] **Step 4: Run to verify it passes**

Run: `node tests/layout_schema_test.js` → `all assertions passed`.

- [ ] **Step 5: Commit**

```bash
git add shell/modules/surfaces/LayoutSchema.js tests/layout_schema_test.js
git commit -m "feat(layout): schema mutators for move, add and remove"
```

---

### Task 4: History + `undo`/`redo` in `SurfaceLayout`

**Files:**
- Modify: `shell/modules/surfaces/SurfaceLayout.qml`
- Modify: `tests/layout_service_test.sh`

**Interfaces:**
- Produces: `SurfaceLayout.history` (`var`), `historyIndex` (`int`), `canUndo`/`canRedo` (bool), `lastError` (string), `undo() -> bool`, `redo() -> bool`; IPC `undo`, `redo`.

- [ ] **Step 1: Write the failing structural tests**

Append to `tests/layout_service_test.sh`:
```bash
grep -q 'HISTORY_LIMIT = 51' "$FILE" && pass "history keeps 50 undos" || fail "HISTORY_LIMIT = 51 missing"
grep -q 'property var history' "$FILE" && pass "history snapshots exist" || fail "no history property"
grep -q 'function undo()' "$FILE" && pass "undo exists" || fail "no undo()"
grep -q 'function redo()' "$FILE" && pass "redo exists" || fail "no redo()"
# The suite already pins a single `GlobalConfig.layout.surfaces =` assignment.
# That shared writer is what undo/redo must reuse; a second assignment fails it.
grep -q 'function applySnapshot(' "$FILE" && pass "undo/redo share one writer" || fail "no applySnapshot()"
```
(The Task 8 verbs `edit`/`drop` are deliberately **not** asserted here; they do not exist yet, and the suite must stay green at this commit.)

- [ ] **Step 2: Run to verify it fails**

Run: `bash tests/layout_service_test.sh` → failures for the missing history helpers.

- [ ] **Step 3: Implement**

`commit(next)`:
```
const after = JSON.stringify(LayoutSchema.normalize(next).surfaces)
const stored = GlobalConfig.layout.surfaces
const storedJson = (stored && stored.length) ? JSON.stringify(LayoutSchema.normalize({surfaces: stored}).surfaces) : ""
if (storedJson === after) return true                  // already stored: no-op, no history
...validate (schema + widgets); on failure set lastError and return false...
const before = storedJson || JSON.stringify(root.layout.surfaces)
applySnapshot(after)                                    // the one assignment lives here
pushHistory(before, after)
lastError = ""
```
`pushHistory`: slice at `historyIndex + 1`, seed with `before` when empty, push `after`, drop from the front while `length > HISTORY_LIMIT` (51), set `historyIndex`.
`applySnapshot(json)`: the only place that assigns `GlobalConfig.layout.surfaces` (parse → validate → assign).
`undo`/`redo`: move the index, parse the snapshot, validate, call `applySnapshot` **without** pushing. Fail → `lastError`, return false, index unchanged.
Set `lastError` to the first schema/widget error message on every refusal.

- [ ] **Step 4: Run to verify it passes**

`bash tests/layout_service_test.sh` green; `bash tests/run.sh` green.

- [ ] **Step 5: Deploy and verify live**

```bash
./install.sh --update
qs -c caelestia ipc call layout list > /tmp/opencode/pre.json
qs -c caelestia ipc call layout detach clock
qs -c caelestia ipc call layout undo
qs -c caelestia ipc call layout list | jq -e '.surfaces[0].regions.end | map(.type) | index("clock")'
qs -c caelestia ipc call layout redo
qs -c caelestia ipc call layout undo
```
Expected: `ok`, `ok`, index found, `ok`, `ok`; no `TypeError` in the shell log.

- [ ] **Step 6: Commit**

```bash
git add shell/modules/surfaces/SurfaceLayout.qml tests/layout_service_test.sh
git commit -m "feat(layout): 50-deep undo/redo history"
```

---

### Task 5: `LayoutEditor` core, dock registration, `forceVisible`

**Files:**
- Create: `shell/modules/surfaces/LayoutEditor.qml`
- Create: `tests/layout_editor_test.sh` (register in `tests/run.sh`)
- Modify: `shell/modules/bar/Bar.qml`, `shell/modules/bar/BarWrapper.qml`, `shell/shell.qml`
- Delete: `shell/modules/surfaces/LayoutSpike.qml`, `tests/layout_spike.sh` (its IPC and bindings are replaced here)

**Interfaces:**
- Produces:
  - `LayoutEditor.active: bool`, `screenName: string`, `screenWidth/screenHeight: real`
  - `targets: var` (array of target objects, shape in Task 2)
  - `paletteWidgets: var` (`Registry.registry().filter(w => !w.allowHelpers)`)
  - `trashRect: rect`, `paletteRect: rect` (single source of geometry; canvas renders them)
  - `enter() -> "ok"|"fullscreen"|"no-screen"`, `leave()`, `toggle() -> string`
  - signals `entered()`, `left()` (used by `Shortcuts` to close Nexus without `LayoutEditor` importing the Nexus module)
  - `registerSurface(key, screenName, provider)`, `unregisterSurface(key)`
  - `registerWindow(surfaceId, screenName, provider)`, `unregisterWindow(surfaceId)`
  - `refreshTargets()`, `targetsJson() -> string`, `stateJson() -> string`
  - `message: string`, `messageVisible: bool`, `showMessage(text)`
- `SurfaceLayout` IPC in this task: `edit(state)`, `targets()`, `editState()` (they only need the state/targets built here; `move`/`add`/`drop` arrive in Task 8).
- `Bar.regionHosts: var` = `({start: startHost, center: centerHost, end: endHost})`
- `BarWrapper.forceVisible: bool`

- [ ] **Step 1: Write the failing structural tests** (`tests/layout_editor_test.sh`)

Assertions:
- `LayoutEditor.qml` exists, `pragma Singleton`, imports `qs.services` (needs `Hypr`, `Visibilities`).
- `enter(` refuses fullscreen: file contains `fullscreen` and returns `"fullscreen"`.
- `active` cleared in `leave()`.
- `HISTORY_LIMIT` is **not** in `LayoutEditor.qml` (history lives in SurfaceLayout).
- Every registered provider is filtered by screen: `LayoutEditor.qml` compares against `screenName` and `regionTarget` returns `null` on a mismatch.
- `BarWrapper.qml` contains `forceVisible` inside `shouldBeVisible`.
- `BarWrapper.qml` registers `"start"`, `"center"`, `"end"` and unregisters in `Component.onDestruction`.
- `Bar.qml` contains `regionHosts`.
- `shell.qml` references `LayoutEditor.active`.
- No `LayoutSpike` references remain anywhere.
- Palette excludes `group`: `LayoutEditor.qml` filters with `!w.allowHelpers` and never `group.children`.
- No `Repeater` in `LayoutEditor.qml`.

- [ ] **Step 2: Run to verify it fails**

Run: `bash tests/layout_editor_test.sh` → missing file.

- [ ] **Step 3: Implement `LayoutEditor`**

State as listed. `enter()`:
1. `const m = Hypr.focusedMonitor`; no monitor → message + `"no-screen"`.
2. `Hypr.focusedWorkspace?.toplevels.values.some(t => (t.lastIpcObject?.fullscreen ?? 0) > 0)` → message `qsTr("Exit fullscreen before arranging widgets")` + `"fullscreen"`.
3. Close drawers: `const v = Visibilities.getForActive(); v.launcher = v.dashboard = v.sidebar = v.utilities = v.session = v.osd = v.workspaceOverview = false;` and `SurfaceLayout.popover("", "")`. (Nexus closing is Task 10; the Overlay layer already renders above it.)
4. Set `screenName`, `screenWidth/focusedMonitor.width`, `screenHeight`, `active = true`, `refreshTargets()`.

`trashRect`: 56×56 at `(screenWidth - 72, screenHeight - 72)`. `paletteRect`: width `Math.min(screenWidth * 0.6, 720)`, height 112, centred, bottom margin 16.

`registerSurface` replaces by `key`; `refreshTargets` calls every provider whose `screenName` is empty or equals `screenName`, skips `null` results, then appends window targets (Task 9; empty for now). A `Timer { interval: 250; repeat: true; running: LayoutEditor.active; onTriggered: refreshTargets() }` keeps rects live.

- [ ] **Step 4: Wire the dock**

`Bar.qml`: `readonly property var regionHosts: ({ start: startHost, center: centerHost, end: endHost })`.
`BarWrapper.qml`: `property bool forceVisible: false`; `shouldBeVisible: !disabled && (forceVisible || (!hideForFullscreen && (Config.bar.persistent || visibilities.bar || isHovered)))`; add `import qs.modules.surfaces`.
In `Loader`: `onLoaded: { const hosts = content.item.regionHosts; for (const region of ["start","center","end"]) if (hosts[region]) LayoutEditor.registerSurface("shell:" + region, root.screen.name, () => LayoutEditor.regionTarget(root.screen.name, region, hosts[region])); }` and on unload/`Component.onDestruction` call `unregisterSurface("shell:" + region)` for each. Add `LayoutEditor.regionTarget(screenName, region, host)` (returns `null` when `screenName !== LayoutEditor.screenName`, else builds the target from `host.frames`, using `frame.rawIndex ?? idx` fallback and `host.items.length` as `rawCount`, `host.orientation` as orientation).
`ContentWindow.qml`: add `import qs.modules.surfaces`; `forceVisible: LayoutEditor.active && LayoutEditor.screenName === root.screen?.name` (and swap the spike bindings to `LayoutEditor`).
`shell.qml`: replace the spike binding with `readonly property bool editorActive: LayoutEditor.active`.

`registerWindow`/`unregisterWindow` stubs are allowed here; fill in Task 9.

- [ ] **Step 5: Run tests, deploy, verify live**

```bash
bash tests/run.sh
./install.sh --update
qs -c caelestia ipc call layout edit on
qs -c caelestia ipc call layout targets | jq 'length'
qs -c caelestia ipc call layout targets | jq '[.[].items | length]'
hyprctl layers -j | jq -r '.["eDP-1"].levels | to_entries[] | .key as $l | .value[] | select(.namespace=="caelestia-drawers") | $l'
qs -c caelestia ipc call layout editState
qs -c caelestia ipc call layout edit off
```
Expected: 3 targets, 2/1/4 items, `3`, state has the screen size and palette/trash rects, `ok`.

- [ ] **Step 6: Commit**

```bash
git add shell/modules/surfaces/LayoutEditor.qml shell/modules/bar/Bar.qml \
        shell/modules/bar/BarWrapper.qml shell/modules/drawers/ContentWindow.qml \
        shell/shell.qml tests/layout_editor_test.sh tests/run.sh
git rm shell/modules/surfaces/LayoutSpike.qml tests/layout_spike.sh
git commit -m "feat(layout): editor state, target registry and dock geometry"
```

---

### Task 6: Mask/layer regression gate + hover/popover suppression

**Files:**
- Modify: `shell/modules/drawers/Interactions.qml`, `shell/modules/bar/Bar.qml`, `shell/modules/drawers/ContentWindow.qml` (tint removal only)
- Modify: `tests/layout_editor_test.sh`

**Interfaces:**
- ContentWindow bindings were moved to `LayoutEditor` in Task 5; this task pins them with exact-string tests so they cannot drift.

- [ ] **Step 1: Write the failing structural tests**

```bash
grep -q 'LayoutEditor.active || (fsTransitionProg > 0' ContentWindow.qml   # layer
grep -q 'mask: LayoutEditor.active ? fullScreenRegion : (visibilities.workspaceOverview' ContentWindow.qml
grep -q 'hasFullscreen ? emptyRegion : regions' ContentWindow.qml   # the restored expression is intact
grep -q 'LayoutEditor.active' Interactions.qml                      # early returns
grep -q 'LayoutEditor.active' Bar.qml                               # checkPopout no-op
```
Additionally: `Bar.qml`'s `function checkPopout(pos: real): void {` body starts with `if (LayoutEditor.active) return;`, and `ContentWindow.qml` no longer contains the spike tint (`"#08ffffff"`).

- [ ] **Step 2: Run to verify it fails**

- [ ] **Step 3: Implement**

`Interactions.qml`: `onWheel`, `onPositionChanged`, `onContainsMouseChanged` start with `if (LayoutEditor.active) return;` (add `import qs.modules.surfaces`).
`Bar.qml`: `checkPopout` starts with `if (LayoutEditor.active) return;` (top of the function).
`ContentWindow.qml`: delete the spike's temporary 2 % tint `Rectangle`; confirm the three bindings from Task 5 are still exact.

- [ ] **Step 4: Verify**

`bash tests/run.sh`; deploy; `layout edit on` → `hyprctl layers` level 3; `layout edit off` → level 2. Popovers: `layout popover battery` while editing still opens via IPC (`popoverState` → `open:battery@…`) — proving the renderer survived; hover is suppressed by the `Interactions`/`Bar` early returns, which the structural test pins.

- [ ] **Step 5: Commit**

---

### Task 7: Surface registration for slots, panels and windows

**Files:**
- Modify: `shell/modules/surfaces/FrameSlot.qml`, `PanelSurface.qml`, `WindowSurface.qml`, `LayoutEditor.qml`
- Modify: `tests/layout_editor_test.sh`

**Interfaces:**
- Providers return targets in **screen coordinates** for slots/panels, or **window-local** rects for windows (the editor offsets windows by their `hyprctl` position).
- `LayoutEditor.registerWindow(surfaceId, screenName, provider)` + a `Process` running `hyprctl clients -j` while active (250 ms timer, `running` guard) to place windows; matches `title === "caelestia-window:<surfaceId>"`, subtracts `Hypr.focusedMonitor.x/y`.

- [ ] **Step 1: Failing structural tests**

- `FrameSlot.qml` registers `"attached:" + surface.id` in `Component.onCompleted` and unregisters on destruction.
- `PanelSurface.qml` registers in `Component.onCompleted`, unregisters in `Component.onDestruction`, and its provider branches on `slot` for the origin (`top`/`bottom`/`left`/`right`).
- `WindowSurface.qml` calls `registerWindow` and `unregisterWindow` with `surface.id`.
- `LayoutEditor.qml` contains `"hyprctl"`, `"clients"`, `"-j"` and `focusHistoryID`.

- [ ] **Step 2: Run to verify it fails**

- [ ] **Step 3: Implement**

- `FrameSlot`: provider = `{surfaceId: root.surface.id, region:"", kind:"panel", orientation: root.horizontal ? "horizontal" : "vertical", ...mapToItem(null,...), items: frames of the visible host, rawCount: root.surfaceItems.length}`. Screen filter by `root.screen?.name`.
- `PanelSurface`: origin by slot — `top` → `(0,0)`, `bottom` → `(0, screenH - panel.height)`, `left` → `(0,0)`, `right` → `(screenW - panel.width, 0)`; item rects via `host.mapToItem(panel, …) + origin`.
- `WindowSurface`: provider returns `{orientation: win.horizontal ? "horizontal" : "vertical", items: [rects via host.mapToItem(win, …)]}`; editor merges position/size from `hyprctl`.

- [ ] **Step 4: Verify live**

```bash
./install.sh --update
qs -c caelestia ipc call layout edit on
qs -c caelestia ipc call layout window clock
qs -c caelestia ipc call layout targets | jq '[.[] | select(.kind=="window")]'
hyprctl clients -j | jq -r '.[] | select(.title|startswith("caelestia-window:")) | "\(.title) \(.at) \(.size)"'
qs -c caelestia ipc call layout undo
qs -c caelestia ipc call layout panel clock top
qs -c caelestia ipc call layout targets | jq '[.[] | select(.kind=="panel")] | length'
qs -c caelestia ipc call layout undo
qs -c caelestia ipc call layout edit off
```
Expected: one window target whose rect equals the `hyprctl clients` `at`/`size`; one panel target; both undos restore `clock` to the dock (`layout list` shows it in `end`). The undo between the two moves matters: `layout window`/`layout panel` only pull from the frame, so chaining them would create a duplicate clock instead of moving it. Use `layout move` (Task 8) for cross-surface moves.

- [ ] **Step 5: Commit**

---

### Task 8: Drop glue, messages and IPC (`edit`, `targets`, `move`, `add`, `drop`)

**Files:**
- Modify: `shell/modules/surfaces/LayoutEditor.qml`, `SurfaceLayout.qml`
- Modify: `tests/layout_editor_test.sh`
- Create: `tests/layout_editor_e2e.sh` (opt-in)

**Interfaces:**
- `LayoutEditor.applyAction(action) -> bool` maps `LayoutDrop` actions to `LayoutSchema` mutators + `SurfaceLayout.commit`:
  - `remove` → `removeWidget`
  - `move` → `moveWidget`
  - `add` → `addWidget` (frame) / `insertWidget`
  - `create-panel` → `takeWidget` (when `ref`) then `insertWidget(..., {create:"panel", slot, mount: mountForSlot(slot), screen})`
  - `create-window` → same with `{create:"window", screen}`
  On `commit` false → `showMessage(SurfaceLayout.lastError)`, return false.
- `LayoutEditor.dropToken(token, point) -> string`: `no-target` when `!active`; resolve `ref` by scanning the layout for `instance === token`, else treat the token as a type; run `LayoutDrop.resolveDrop`; `applyAction` → `"ok"`/`"refused"`/`"removed"`. Call `refreshTargets()` after a successful commit.
- `LayoutEditor.findInstance(token) -> ref|null`
- `LayoutEditor.beginDrag(desc)`, `updateDrag(point)`, `endDrag() -> bool`, `cancelDrag()`
- SurfaceLayout IPC (added in this task): `move(fromSurface, fromRegion, instance, toSurface, toRegion, index)`, `add(type, surface, region, index)`, `drop(token, x, y)`. (`edit`, `targets` and `editState` already exist from Task 5.)
- **Singleton direction:** every `SurfaceLayout` ↔ `LayoutEditor` reference sits inside a function body, never a root binding, so neither singleton instantiates the other at load. If the loader still reports a cycle, move `applyAction` into `SurfaceLayout` and have `LayoutEditor` emit `actionReady(action)`; never duplicate the commit path.

- [ ] **Step 1: Failing structural tests**

`layout_editor_test.sh` asserts every verb exists, `drop` refuses when `!active`, `move`/`add` call `applyAction`, and `showMessage` is called on refusal.

- [ ] **Step 2: Run to verify it fails**

- [ ] **Step 3: Implement** the glue + IPC. `move` splits the six args into `ref`/`target`; `add` with an empty region targets `items`; `index < 0` appends.
- [ ] **Step 4: Write the opt-in e2e**

`tests/layout_editor_e2e.sh` (mirror `tests/displays_e2e_test.sh`; not in `run.sh`):
- `LAYOUT_E2E=1` guard.
- Back up `~/.config/caelestia/shell.json`; `trap` restores it, then `ipc edit off` and waits for reload.
- `ipc edit on`; assert `hyprctl layers` level 3 and `editState.active`.
- `ipc targets` → 7 items (all inside the bar strip).
- Pick the `end` target's first-item rect; `ipc drop clock <x> <y>`; assert `layout list` moved the clock; `ipc undo` restores exact JSON; `ipc redo` re-applies; `ipc undo`.
- `ipc add activeWindow shell center 0` → `refused` (duplicate singleton), and `ipc undo` still reverts the previous edit (proves refusals do not push history).
- `ipc add separator shell end 99` creates a separator; `ipc drop separator <trash centre from editState>` returns `removed`; assert `layout list` no longer has it.
- `ipc drop clock <x> <y>` with edit off returns `no-target`.
- `ipc edit off`; assert `editState.active == false` and `targets` is `[]`.
- `ipc edit on`; `ipc edit off` (idempotence).

Run: `LAYOUT_E2E=1 bash tests/layout_editor_e2e.sh`.
Expected: all PASS, `shell.json` restored byte-for-byte (`cmp`).

- [ ] **Step 5: Run all gates + deploy + commit**

`bash tests/run.sh`, `LAYOUT_E2E=1 bash tests/layout_editor_e2e.sh`, then commit `feat(layout): drop resolver, IPC verbs and inline errors`.

---

### Task 9: `LayoutEditorCanvas`

**Files:**
- Create: `shell/modules/surfaces/LayoutEditorCanvas.qml`
- Modify: `shell/modules/drawers/Interactions.qml` (host it last, above `BarWrapper`)
- Modify: `tests/layout_editor_test.sh`, `tests/qml_cliprect_test.sh`

**Interfaces:**
- Canvas root `Item { anchors.fill: parent; visible: LayoutEditor.active; enabled: visible }` containing a `FocusScope { focus: LayoutEditor.active; Keys… }` and a full-size `MouseArea`.

- [ ] **Step 1: Failing structural tests**

- `Interactions.qml` has `LayoutEditorCanvas {` after the `BarWrapper` block.
- Canvas uses `Repeater { model: ScriptModel { values: LayoutEditor.targets } }`.
- Palette card width uses `LayoutEditor.paletteRect`, trash uses `LayoutEditor.trashRect` (no hardcoded 0.6/56).
- `Keys.onEscapePressed`, `Ctrl+Z` / `Ctrl+Shift+Z` handling, `LayoutEditor.cancelDrag()` before leave.
- Palette shows `LayoutEditor.paletteWidgets` and no `group` id literal.
- `ClipRect {` count in the shell becomes 19 (update `qml_cliprect_test.sh` in the same commit).

- [ ] **Step 2: Run to verify it fails**

- [ ] **Step 3: Implement**

- Outlines: for each target, a dashed 1px `m3primary` rect on the surface and a 4px-padded solid outline per item; region name `Text` at the top-left of each frame target; grab cursor on hover.
- Palette: `ClipRect` card at `paletteRect`, horizontal `ListView` of chips (`icon` + `name`), wheel mapped to horizontal scroll; chip press → `LayoutEditor.beginDrag({source:"palette", type, pointer})`.
- Trash: circle at `trashRect` (`m3error` tint), emphasised when the current action is `remove`.
- Ghost: small rounded rect following `LayoutEditor.drag.pointer` with the widget name; `action` outlined in the target.
- Banner: top-centre card bound to `LayoutEditor.message`, auto-clears after 3 s (`LayoutEditor` owns the timer).
- Pointer: `onPressed` → item hit → widget drag, else palette chip handled by the chip's own `MouseArea`; `onPositionChanged` → `updateDrag`; `onReleased` → `endDrag`; `onExited` while dragging → `cancelDrag`.
- Keys: Escape cancels a drag, else `LayoutEditor.leave()`; Ctrl+Z → `SurfaceLayout.undo()`, Ctrl+Shift+Z → `redo()`.

- [ ] **Step 4: Verify (visual, ask before pointer work)**

`bash tests/run.sh`; deploy; `layout edit on`; screenshot with `grim`; ask the user to drag one widget and confirm reflow; `layout edit off`. If the user declines pointer testing, verify by IPC only (Task 8 e2e) and note it.

- [ ] **Step 5: Commit**

---

### Task 10: Entry points — global, keybind, Nexus

**Files:**
- Modify: `shell/modules/Shortcuts.qml`, `shell/modules/nexus/pages/PanelsPage.qml`, `shell/modules/nexus/WindowFactory.qml`, `hyprland/.config/hypr/hyprland/keybinds.lua`
- Modify: `tests/hyprland_config_test.sh` (only if it needs an explicit `arrange` assertion), `tests/layout_editor_test.sh`

**Interfaces:**
- `CustomShortcut { name: "arrange"; description: "Arrange widgets"; onPressed: LayoutEditor.toggle() }` in `Shortcuts.qml` (add `import qs.modules.surfaces`).
- `Connections { target: LayoutEditor; function onEntered() { WindowFactory.closeAll(); } }` in `Shortcuts.qml` — this is where Nexus is closed, so `LayoutEditor` never imports `qs.modules.nexus` (avoids a module cycle through `PanelsPage`).
- `WindowFactory.closeAll()` destroys tracked Nexus windows (track created windows in an array; remove on `onVisibleChanged`/destroy).
- Nexus `PanelsPage`: a final `NavRow { first: true; last: true; icon: "dashboard_customize"; label: qsTr("Arrange widgets"); status: qsTr("Drag widgets around the desktop"); onClicked: { root.nState.close(); LayoutEditor.toggle(); } }` (add `import qs.modules.surfaces`).
- `keybinds.lua`: `hl.bind("SUPER + SHIFT + E", hl.dsp.global("caelestia:arrange"), { description = "Shell: Arrange widgets" })`

- [ ] **Step 1: Failing tests**

- `Shortcuts.qml` has `name: "arrange"`; `keybinds.lua` has `caelestia:arrange`; `PanelsPage.qml` has `LayoutEditor.toggle`.
- `hyprland_config_test.sh`'s global-registration loop then passes for `arrange` automatically (it derives names from `hyprland/`).

- [ ] **Step 2: Run to verify it fails**

- [ ] **Step 3: Implement** all four pieces.

- [ ] **Step 4: Verify**

`bash tests/run.sh`; deploy; `hyprctl binds -j | jq '[.[]|select(.description|test("Arrange"))]|length'` → 1; `qs -c caelestia ipc call layout edit on` via the global cannot be called headlessly, so verify `edit on`/`off` and note the keybind is structural; open Nexus → Panels → the row closes Nexus and enters edit mode (user confirms visually).

- [ ] **Step 5: Commit**

---

### Task 11: AGENTS.md + final verification

**Files:**
- Modify: `AGENTS.md`

- [ ] **Step 1: Document** a "Layout editor (SUPER+SHIFT+E)" section: files, IPC verbs (`edit`, `undo`, `redo`, `targets`, `move`, `add`, `drop`, `editState`), the mask/layer override rule, the palette/trash geometry single-source rule, the visible→raw index rule, and the "no second write path" history rule. Update the existing surfaces IPC list.

- [ ] **Step 2: Run the full gate**

```bash
bash tests/run.sh
LAYOUT_E2E=1 bash tests/layout_editor_e2e.sh
hyprctl configerrors
git status -sb
diff -rq shell ~/.config/quickshell/caelestia | grep -v -E 'upstream|deploy-manifest|\.bak|scripts/(install|update)\.sh|Only in shell: plugin'
```
Expected: `0 failed`; e2e all PASS with `shell.json` restored; no config errors; parity clean.

- [ ] **Step 3: Check the live log** for new `TypeError`, `ReferenceError`, `Unable to assign`, or `[layout] refused` lines unrelated to a deliberately refused test drop. `qs -c caelestia ipc call layout list` shows the expected dock; every widget dragged out for a surface test is back in the bar.

- [ ] **Step 4: Commit**

```bash
git add AGENTS.md
git commit -m "docs: layout editor"
```

---

## Execution handoff

Task 1 is the design's gate. Do not start Task 2 until its acceptance list is recorded and green. If Task 1 fails, stop and bring the failure back to the user with the hybrid fallback (design approach 2) before continuing.
