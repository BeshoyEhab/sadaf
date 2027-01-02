# AGENTS.md

## Project Overview

**Sadaf** is a Hyprland desktop environment that merges [Caelestia Shell](https://github.com/caelestia-dots/shell) with [End-4's illogical-impulse](https://github.com/end-4/dots-hyprland) keybindings and utilities.

- **Author:** [Bisho](https://github.com/Bisho)
- **Git remote:** `https://github.com/BeshoyEhab/sadaf.git`
- **Previously named:** "Caelestia-Impulse" / "Celestimpulse", then "custom-caelestia" (GitHub redirects that address; never create a repository with that name again)
- **The name is only what people read.** Folders, commands, IPC, QML modules and `DISTRIBUTOR` stay `caelestia`: renaming them breaks updates, rollback and upstream syncs. The credits to Caelestia and end-4 stay too.
- **Logo:** the project's is `shell/assets/sadaf.svg` (README) and `sadaf-mono.svg` (one colour, About page). The bar, dashboard and lock screen show the distro's, through `SysInfo.osLogo`; `assets/computer.svg` when it has none.

## Important: Shell Config Locations

The shell runs via `qs -c caelestia` which loads from the **user config directory**, NOT the source directory.

| Location | Purpose |
|---|---|
| `~/.config/quickshell/caelestia/` | **Running config** - what `qs -c caelestia` actually loads |
| `/etc/xdg/quickshell/caelestia/` | System-installed config (fallback) |
| `<repo>/shell/` | Source files you edit |

**Always edit files in BOTH locations** when making changes:
1. `<repo>/shell/` (source of truth for version control)
2. `~/.config/quickshell/caelestia/` (what actually runs)

Alternatively, symlink the source into the user config directory.

## Known Issues & Solutions

### "Colours is not defined" ReferenceError

**Symptom:** QML pages render black icons/text instead of palette-colored ones.

**Cause:** Missing `import qs.services` - the `Colours` singleton is defined in `shell/services/Colours.qml` and exposed via the `qs.services` module.

**Fix:** Add `import qs.services` to the QML file's imports. Every QML file that uses `Colours.palette.*` must import this module.

**Example fix:**
```qml
// Before (broken)
import qs.components
import qs.components.controls
import qs.modules.nexus.common

// After (fixed)
import qs.components
import qs.components.controls
import qs.services
import qs.modules.nexus.common
```

### Files affected by this issue
- `modules/nexus/pages/UpdatesPage.qml`
- `modules/nexus/pages/PluginsPage.qml`

### Bar Rendering (modules/bar/)

The dock is three regions (`start`, `center`, `end`), each a `BarRegion` that holds a `WidgetHost` (column) for a bar at the side or a `WidgetRowHost` (row) for one at the top or bottom, inside `Bar.qml`'s `Item` root, replacing upstream's `DelegateChooser` and the old hardcoded `TopLoader`/`BottomLoader` loaders. Widgets come from the **frame surface** in `Config.layout.surfaces` (`SurfaceLayout.itemsFor(SurfaceLayout.frame, region)`); when that list is empty the layout is migrated in memory from `Config.bar.entries` through `WidgetRegistry.fromBarEntries(entries, region)` (spacers and unknown ids dropped, defaults merged), so an upgrade never rewrites `shell.json`. `WidgetHost` renders them as `WidgetFrame`s and answers `hitTest` for popout/wheel routing, with `hostContext` set to the `Bar` root so the adapters can bind `screen`, `fullscreen`, `visibilities` and `activeWindowMaxHeight`.

**Current entry regions (the frame's regions, identical to the old `Config.bar.entries` order):**
- `start` (`startHost`): `logo`, `workspaces`
- `center` (`centerHost`, in the middle of the screen, inside the clipping `centerWrapper`): `activeWindow`
- `end` (`endHost`): `tray`, `clock`, `statusIcons`, `power`

**Adding a widget:** a `WidgetRegistry.js` entry (including the capability fields `role`, `ownsPopover`, `wantsFocus`, `minSize`), a `WidgetCatalog.componentFor` case, and a component declaring `item`/`host`/`orientation`.

**Critical rules:**
1. **`pragma ComponentBehavior: Bound` must NOT be used in Bar.qml** — it prevents inline component loaders from resolving component references.
2. **No `ColumnLayout` root** — the root is `Item`; the three regions are `BarRegion`s (`startHost`, `centerHost` inside the clipping `centerWrapper`, `endHost`), each lays out `WidgetFrame`s. Do not reintroduce `topLayout`/`bottomLayout` or per-region `ColumnLayout`s in `Bar.qml`.
3. **Popout widths use Tokens** — each popout has a dedicated token: `batteryWidth` (250), `networkWidth` (320), `kbLayoutWidth` (320), `bluetoothWidth` (300), `trayMenuWidth` (300). Never hardcode pixel values.
4. **ContentWindow.qml BarWrapper anchoring**: For vertical bars, use `anchors.top/parent.top` + `anchors.bottom/parent.bottom`. For horizontal bars, use `anchors.left/parent.left` + `anchors.right/parent.right`. Never use conditional logic that removes both top AND bottom anchors for vertical bars — the BarWrapper gets 0 height and nothing renders.
5. **BarWrapper has no `implicitHeight`** — it gets its height from parent anchors (top+bottom for vertical, left+right for horizontal).
6. **`Tokens.sizes.bar.innerWidth`** is the content width; `contentWidth = innerWidth + padding*2`.
7. **Hosts never branch on widget ids** to decide focus, popover routing or minimum size — those read the registry's capability fields (`role`, `ownsPopover`, `wantsFocus`, `minSize`). `Bar.checkPopout` still routes hover by id (`tray`, `activeWindow`, status icons) until Plan C's per-widget routing; that is the only id branching left in a host.

8. **Both directions.** A widget gets `orientation` and needs both forms. Along the bar means y at the side and x at the
   top or bottom: use `Bar.pointIn(item, pos)` and `PopoverBroker.centerOf(item, space)`, never `mapToItem(..., 0, pos).y`.
   `activeWindowMaxHeight` is a length along the bar.
9. **Workspaces are turned** by -90 degrees for a bar at the top or bottom, because `LazyListView` only runs downwards.
   What stands in the circles is turned back (`turned`), so anything new with text or a picture there needs that too.

**A popout's position across the bar must have no animation of its own** (`ClipWrapper`): it follows the size, or the popout
comes loose while that changes. Only `detachment` moves it away. Tested with the tray menus of `tests/shell_start/fake_tray.py`.

**Even gaps:** a bar widget is exactly as long as what is seen of it, without empty space at its ends; the spacing of the region is the
only gap. One with nothing to show has length 0 and takes no gap (`WidgetFrame.before`, `after`). The center region stands in the middle of
the free space, equally far from both neighbours, not of the screen. `tests/shell_start/bar_widgets.py` checks this at every edge and in every look.

**Hovering an icon** never needs aiming: `Nearest.js` picks the closest one, so gaps open something too. A popout closes `PopoverBroker.patience`
after the mouse left it, also onto the desktop. `tests/shell_start/popouts.sh` tries every few pixels.

**Popouts** start with `PopoutHeader` and end with `PopoutSettings` when Settings has a page for them.

### Widget surfaces (modules/surfaces/)

Any widget can live in any container. A **surface** is a placement; a **widget** is content. Four kinds exist:

| Kind | Component | What it is |
|---|---|---|
| `frame` | the dock (`ContentWindow` → `Panels` → `BarWrapper`/`Bar`) | The one frame surface, `id: "shell"`, regions `start`/`center`/`end`; widgets inside it are the normal bar |
| `window` | `WindowSurface.qml` | A layer surface anywhere on the screen, `level` above or below the windows, `place` its middle as a share of the screen |
| `panel` (layer) | `PanelSurface.qml` | A layer-shell strip attached to `top`/`bottom`/`left`/`right`, `exclusiveZone: 0` (overlay, not a strut) |
| `panel` (attached) | `FrameSlot.qml` | A strip pinned to one of the twelve frame slots (`top-start`, `bottom-center`, `right-end`, …) inside the dock's own layer surface |

| File | Purpose |
|---|---|
| `shell/plugin/src/Caelestia/Config/layoutconfig.hpp` | `Config.layout.surfaces` — one global `QVariantList`, shared by every screen |
| `shell/modules/surfaces/LayoutSchema.js` | Pure model: `normalize`, `validate`, `fromBarEntries`, `detachItem`, `attachItem`, `addWindow`, `addPanel`, `setSurfaceEnabled`, `removeSurface`, `frameSurface`, `windowsFor`, `panelsFor`, `attachedFor`, `FRAME_SLOTS`/`PANEL_SLOTS` |
| `shell/modules/surfaces/SurfaceLayout.qml` | Singleton over the schema: `layout`, `frame`, `itemsFor`, `windowsFor`, `panelsFor`, `attachedFor`, broker registry, IPC target `layout` |
| `shell/modules/surfaces/Surfaces.qml` | One `Variants` per screen, one per window/panel surface on it |
| `shell/modules/surfaces/PopoverBroker.qml` | State + timing only: open/close, 150 ms hover debounce, anchor centre |
| `shell/modules/surfaces/PopoverSurface.qml` | `PopupWindow` (xdg_popup) renderer anchored to a widget, for window/panel/slot hosts |
| `shell/modules/surfaces/FrameSlot.qml` | Attached panel inside `Panels`; `Panels.registerSlot` feeds `Regions.qml`'s mask cut-outs |
| `shell/modules/surfaces/LayoutEditor*.qml`, `LayoutDrop.js` | "Arrange widgets", see below |

**Host contract** (every surface provides these to its widgets, because a widget cannot tell where it was put): `screen`, `visibilities`, `fullscreen`, `activeWindowMaxHeight`, `popovers`. A missing one is a `TypeError` at creation, not a blank tile. `WindowSurface` and `PanelSurface` hand out the frame's `DrawerVisibilities` (`Visibilities.forScreen`), so a power button there opens the real panel. Only `ContentWindow` registers one in `Visibilities` (keyed by `screen.name`), otherwise shortcuts toggle a dead object.

**Popovers are per hosting surface.** The dock keeps its inline renderer (`Popouts.Wrapper` → `PopoverBroker` inside the full-screen drawer, which already has a pass-through mask). Windows, layer panels and attached slots use `PopoverSurface`: a surface that grew to hold a popover would swallow the clicks beside the widget.

**IPC target `layout`:** `list` · `frame` · `validate` · `detach <type>` · `attach <id>` · `window <type>` · `panel <type> <slot>` · `enable <id>` · `hide <id>` · `remove <id>` · `popover <name>` · `popoverOn <surfaceId> <name>` · `popoverState` · `popoverStateOn <surfaceId>` · `edit <on|off>` · `undo` · `redo` · `reset` · `targets` · `move <fromSurface> <fromRegion> <instance> <toSurface> <toRegion> <index>` · `add <type> <surface> <region> <index>` · `drop <instance> <x> <y>` · `editState`. `show` is not a verb because the Quickshell CLI already owns it. Panel mount is inferred from the slot: a `FRAME_SLOTS` name is attached, an edge name is a layer surface.

**Surface rules that must not regress:**
1. **`close()` must clear `currentName`, not just `hasCurrent`** — the popout content keys off `currentName`, so clearing only the flag leaves it painting against a dead anchor (the "popup stuck at the top-left" bug).
2. **A popover must not outlive its host** — `BarWrapper` closes on hide, `Interactions` closes on surface leave, and `ClipWrapper` freezes the last live anchor centre while the close animation runs.
3. **`SurfaceLayout` is the only item accessor** (`itemsFor`) and the only writer (`commit`), which validates the whole layout and the widget list before writing `GlobalConfig.layout.surfaces`.
4. **The frame is never removed or re-enabled by IPC** — `remove("shell")` normalizes instead of deleting; the dock is the fallback surface.
5. **A widget's own window is not a real window.** Hyprland chooses where those go, and none can lie below tiled ones.
   `LayoutEditor.cornerOf` is the only place that works out its position; a drag gives the action `place`.
   At the edges the dock's own window waits for the mouse (hidden bar, hover areas). `SurfaceLayout.windowAreas` tells it
   where widgets are, and a `widget` entry for each in `Regions.qml` lets the mouse through. An open bar or panel comes later in that list and wins.
   `HostHover` opens details on hover in a widget window. Such a popover (`PopoverBroker.byHover`) does not grab the focus. `PopoverSurface`
   never opens without a size (a Wayland error that ends the shell) and waits until the size rests, or it is drawn squeezed.
   An entry in `Regions.qml` has only an `objectName`; `place()` says where it is. Never give one a property of its own: after a
   live reload Qt can lose it ("Cannot find member data"), and popouts close when the mouse enters them (`tests/mouse_mask_test.sh`).
6. **`Surfaces.qml` lists surfaces by id.** By object, every layout change would close and open them again.
7. **New popover renderers keep the `ClipRect` count in `tests/qml_cliprect_test.sh` in sync** (currently 15 call sites).

### Layout editor (SUPER+SHIFT+E)

"Arrange widgets", on the real bar. Enter with `SUPER+SHIFT+E` (`caelestia:arrange`), Settings → Taskbar → "Arrange widgets", or
`qs -c caelestia ipc call layout edit on`. Plan: `docs/superpowers/plans/2026-12-30-widget-editor.md`.

| File | Purpose |
|---|---|
| `shell/modules/surfaces/LayoutEditor.qml` | Session: positions, what is held, selected; the only way to `SurfaceLayout.commit` |
| `shell/modules/surfaces/LayoutEditorCanvas.qml` | Rings, the held picture, the free place, mouse and keys; last child of `Interactions`, `z: 10` |
| `shell/modules/surfaces/LayoutEditorPanel.qml`, `LayoutChip.qml` | All widgets, undo, redo, reset, Done; the place to remove |
| `shell/modules/surfaces/LayoutWidgetCard.qml` | Card of the selected widget |
| `shell/modules/surfaces/LayoutDrop.js` | Pure rules: `resolveDrop`, `arrange` (shifts and free place), `stepFrom`, `itemAt` |
| `tests/layout_edit_math_test.js`, `tests/layout_editor_test.sh` | Rules; structure |
| `tests/shell_windows_test.sh` | A real mouse on a bar at the side and at the top, counts rebuilt widgets |
| `tests/layout_editor_e2e.sh` | Opt-in live IPC test (`LAYOUT_E2E=1`) |

Rules that must not regress:

1. **The layout does not change during a drag.** Frames get a shift (`WidgetFrame.shiftX/Y`), worked out by `arrange` from
   the positions at the start (`dragTargets`). `finish()` drops the shifts and writes the layout in one step.
2. **Hosts keep their widgets.** `WidgetHostCore.widgetFor` keeps them by instance and passes them between frames. Every layout
   change gives new item objects, so never build a widget because its `item` changed. Only another part of the bar makes it anew.
3. **Hosts model items by number**; a `ScriptModel` reorder leaves delegates in creation order. The rings do the same.
4. **Only the bar and existing surfaces take a widget.** The desktop does nothing; windows and panels come from the card.
   One already in its own window moves with it. `dockRectFor` is the whole strip of the bar and 28 px beside it.
5. **Stored index is not the visible one** (hidden widgets), and `moveWidget` takes the widget out first: `storedIndex`.
6. **The ring is the grab box** (`grabRect`): a spacer is 0×0 and could not be hit otherwise.
7. **A press is a drag after 6 px**, otherwise a click, which selects.
8. The held widget is shown with a `ShaderEffectSource`, which only works in the same window (`pictured`). One from a window
   or a layer panel is shown as a chip.
9. **The editor is modal.** Entering sets the dock's layer to `Overlay`; `Shortcuts.qml` closes Nexus on entry
   (`WindowFactory.closeAll`), which is why `LayoutEditor` never imports the Nexus module.
10. **One screen is arranged.** `ContentWindow.arranging` and the canvas compare `LayoutEditor.screenName`; every position
    belongs to that screen.
11. **Only real fullscreen refuses the editor** (`Hypr.hasFullscreen`), with a toast. `showMessage` before `active` is never seen.
12. The card's settings page is the registry's `settings`, a name from `NexusState.locate`. The panel does not offer a
    `singleton` that is already placed.

### Display switcher (SUPER+P)

Windows-style projection picker: main screen, duplicate, extend (left/right/up/down of the main), second-screen-only, plus a workspace pin.

| File | Purpose |
|---|---|
| `shell/services/Displays.qml` | Singleton: refresh from `hyprctl monitors all -j`, apply, heal, persistence |
| `shell/services/DisplayMath.js` | Pure layout math, Lua generation, `healRules`, `keepsAPhysicalOutput`, `isVirtual` |
| `shell/modules/displays/DisplaySwitcher.qml` | Real window (FloatingWindow), IPC target `displays` |
| `tests/display_math_test.js` | Node suite (wrapped by `tests/display_math_test.sh`) |
| `tests/displays_e2e_test.sh` | Opt-in live test (`DISPLAYS_E2E=1`), creates a headless output |

Writes the same files as nwg-displays 0.4.3 so both tools share state:
`~/.config/hypr/monitors.lua` (`hl.monitor({...})`), `~/.config/hypr/workspaces.lua` (`hl.workspace_rule({...})`), and `~/.config/caelestia/displays.json` (`{main, secondary, workspace, placement}`).

Rules that must not regress:

1. **Apply with `hyprctl eval`, never `hyprctl reload`.** Reloading while a virtual output was disabled crashed Hyprland 0.56. The files are still written for the next login.
2. **`hl.monitor` merges into the rule already stored for that output.** An omitted field keeps its old value, so `disabled` and `mirror` are sticky: "main only" then "extend" left the second screen off, and "duplicate" then "extend" left it mirrored. Every enabled rule written by `luaMonitor()` states `disabled = false` and `mirror = ""` (or the mirror target) explicitly — runtime `eval` and the file both, because startup `heal()` reloads that file into the live rules.
3. **`keepsAPhysicalOutput()` guard.** Any layout that would leave only HEADLESS/FALLBACK enabled is refused with a visible message. A persisted "second only" on a transient virtual output left the next session with the panel disabled — that was the black-screen incident. `FALLBACK` is Hyprland's automatic output when every real output is off; treat it as virtual.
4. **Startup `heal()`.** When no physical output is active (or the panel is enabled but 0x0), rewrite a safe layout and `hyprctl reload`. Reload is used only here, the written file always keeps a physical panel on, and a failed heal is retried at most once a minute so the monitor poll cannot reload in a loop.
5. `hyprctl keyword` does not work under the Lua parser; use `eval`/`dispatch`.
6. `hyprctl monitors all -j` reports `mirrorOf` as the target monitor **ID string**, so mode detection compares both id and name.
7. `setMode("main")` must work with a single display (it writes the file and prunes workspace pins for missing outputs). Workspace pins are only kept for outputs the new layout leaves enabled.
8. **Never read a derived binding inside its source's change handler.** In `LayoutPreview.rebuild()`, `onMonitorsChanged` fires before QML has invalidated the bindings that depend on `monitors`, so a bound `activeMonitors` still returns the previous (empty) list and the preview stays blank until the next refresh. Filter `monitors` inline there; the same pattern caused the "no screen until I press reload" report.
9. The main/second monitor buttons are a `Flow` with an integer model: a horizontal `ListView` does not know the height of its buttons and cut them off. The window cannot grow while it is open, so the preview gives up height when a row appears.
10. `DisplaySwitcher` retries `Displays.refresh()` every 600ms while `monitors` is empty (the first `hyprctl` after login can beat Hyprland), capped at 20 tries, and `Displays.refresh()` queues a run if `hyprctl` is already in flight.

## Cheat sheet (SUPER+/)

Dynamic sheet built from `hyprctl binds -j` (the OSD moved to SUPER+Shift+/).

| File | Purpose |
|---|---|
| `shell/services/Keybinds.js` | Pure parser/grouping/filtering (`parseBinds`, `group`, `filterBinds`) |
| `shell/services/KeybindsModel.qml` | Singleton state: groups, rows, query, `includeUnlabeled`, reload |
| `shell/modules/cheatsheet/CheatSheet.qml` | Window, IPC target `cheatsheet`, `configreloaded` refresh |
| `shell/modules/cheatsheet/Content.qml` | Search field, category headers, keycap rows |
| `tests/keybinds_parse_test.js` | Node suite (wrapped by `tests/keybinds_parse_test.sh`) |

- Description prefix before `": "` is the category; binds without one go to `Without a description` and are **hidden by default** ("Show all" in the header).
- Repetitive binds collapse: workspace 1-10 → `<Number>`, keeping only the first. Directions are **not** merged: "focus left" and "focus right" are different actions, and merging produced eight-combo rows.
- Binds with the same description (case-insensitive) are the same action: they share one row, with one keycap line per combo (a nested `ListView` over `combos`).
- Hyprland reports `key: ""` for binds written as `code:<n>` (the loop-generated workspace binds); the parser recovers them from a trailing number in the description.
- Keycaps use Windows-style labels (`⊞ Ctrl Alt Shift`) and fit five slots in a 290px column. A `Repeater` over a JS array does not render, so the row spells out five `KeyCap` slots.
- **Both this popup and the display switcher are real `FloatingWindow` toplevels**, not layer-shell surfaces, so SUPER+Q closes them instead of the app behind. They get `float` + `center` window rules matched by title (`^(Keyboard shortcuts)$`, `^(Displays)$`) in `hyprland/.config/hypr/hyprland/rules.lua`; keep the titles and rules in sync. `onVisibleChanged` mirrors a compositor close back into `opened`, otherwise the next toggle would be a no-op.
- Use the attached form `StyledScrollBar.vertical: StyledScrollBar { flickable: list }`. Putting it as a plain child of a `ListView` makes the list scroll itself to the end instead of drawing a bar.

## Welcome window

- `services/Welcome.qml` opens it on the first start and remembers in `~/.local/state/caelestia/welcome` ("no" until it is closed,
  then "yes"). Whoever has a `launcher-preview.json` from before never sees it by itself. IPC target `welcome`.
- `modules/welcome/WelcomeCard.qml` shows the user's own keys (`Keybinds.keysOf`), found by the descriptions in `keybinds.lua`: keep
  `wanted` equal to them. The title `Welcome` has rules in `rules.lua`.
- This window, the cheat sheet and Displays stay on the screen they opened on (`Component.onCompleted: screen = …`). Following the
  focus hides them for a moment, which `onVisibleChanged` takes for closing.

## Launcher first open (SUPER+SUPER_L)

Opening the launcher during the startup app-DB load used to show a partial list that grew and re-sorted two or three times (rows jumped, panel height steady).

| File | Change |
|---|---|
| `shell/modules/launcher/services/Apps.qml` | `Apps.settled` + `settleTimer`: flips once `AppDb.appsChanged` has been quiet 400 ms (800 ms after the last `entriesChanged`, 1.5 s fallback with no entries). |
| `shell/modules/launcher/Wrapper.qml` | `shouldBeActive` requires `Apps.settled || Apps.previewReady`, so an early open paints the cached rows immediately; only a first run with no cache waits ~0.3–0.4 s. |
| `shell/modules/launcher/AppList.qml` | `openResults` snapshots the list at open: the preview rows pre-settle, `Apps.search("")` afterwards. Later DB re-sorts cannot move rows under the cursor. Typed queries still call `Apps.search()` live. |
| `shell/modules/launcher/items/AppItem.qml` | `modelData` is `var`, not `DesktopEntry`, so a preview row can be rendered; `Apps.launch()` resolves it by id. |

`Loader.active` in `Wrapper.qml` is `shouldBeActive || visible`, so the content (and the snapshot) is destroyed when the drawer closes and re-taken on the next open — apps installed while the launcher is open appear from the following open, which is the intended trade.

**Only the first rows are cached**, in `~/.local/state/caelestia/launcher-preview.json` (`Apps.previewPath`; `Paths.state` follows `XDG_STATE_HOME`): `{version, savedAt, rows: [{id, name, comment, icon}]}`, `Apps.previewCount` = 12 (maxShown is 7). AppDb needs ~300–400 ms to fill in, so the file is what lets the launcher open instantly at login instead of holding the drawer back. `PreviewCache.js` (pure, `tests/launcher_preview_test.js`, registered in `tests/run.sh`) parses/serialises/validates it and does the merge ordering.

Rules that keep it from flickering again:

- The file is rewritten on settle and 1.5 s after an `AppDb.appsChanged` batch (installs, removals, hidden apps) or a favourites change; there is no age timer.
- When the DB settles **while the launcher is open**, `Apps.expandPreview()` fills each preview row's `entry` and appends the remaining real entries. The preview row objects are kept (same identity), so the visible delegates are not rebuilt — replacing them would re-create the icons and blink the first screen.
- Order: preview rows keep their order, the rest follow AppDb. A preview id that no longer exists is skipped by the merge; a newly installed app is appended.
- The preview order therefore equals the first rows of the previous session; it converges to the live order on the next settle, and nothing moves mid-open.

## Launcher, text in the wrong keyboard layout

- `KeyboardLayouts` (plugin, xkbcommon) says what each key types in every layout of the keyboard; `utils/OtherLayout.js` turns the
  text, `Searcher.query` scores it. Only `Apps` sets `layoutTables`; `Found.js` uses the same texts for open windows.
- A result found that way loses `COST` (0.1) from its score. That is the tie rule: closer than 0.1, the typed language wins. Do not
  write it as a comparison of two results, or the order depends on who is compared first.

## Lock screen after a crash

- Hyprland stays locked when the shell ends, however it ends. `Lock.qml` asks `hyprctl locked` on
  every start and takes the lock over. Without that there is no password field.
- `PreLockDim.qml` writes the levels from before a dim to `$XDG_RUNTIME_DIR/caelestia-dim.json` and
  empties it after restoring them, so a new shell can undo a dim that a crash left behind.
- `tests/shell_windows_test.sh` kills a locked shell and checks both.

## The `sadaf` command

- C++ in `shell/plugin/src/sadaf`, built and installed with the plugin (`Caelestia/bin/sadaf`), so updates and
  rollback treat both as one. `shell/scripts/sadaf` starts it (`Paths.cli` in QML) and tells it where the shell
  is; schemes and templates are read from `shell/cli/data`. More in `shell/cli/README.md`.
- `material.cpp` holds the colour rules and `third_party/material-color-utilities` Google's library at a fixed
  commit. Do not update it: newer versions pick other colours. `tests/command_colours.py` compares with
  `command_colours.json`, made by the earlier Python version; rewrite that list only when colours should change.
- Never call `caelestia` from the shell or its scripts: the package may be any version, or missing.
- The arguments the shell uses are tested in `tests/command_test.sh`; add new ones there. It needs the plugin
  built, so on GitHub it runs in the `build` job. In the whole-shell test a stand-in replaces the command.
- Throw `Failure` for what the user can understand. One program that cannot take the colours must not stop the others.
- Its settings, state and theme files keep their `caelestia` names, so other programs still find them.

## Backup & sharing

- `sadaf settings save|show|load|undo` (`settings.cpp`, rules in `look.cpp`); `services/SavedSettings.qml` runs it for
  `pages/BackupPage.qml`.
- A look is made of the settings listed in `settingsOfLook()`, each with a rule for its values, and goes through that list
  when it is saved **and** when it is loaded. Add a new setting there only if it says how something looks and can never be a
  command, path, link, app name or the user's own text. Text size, contrast and motion belong to the person, so they stay out.
- Only `load --everything` brings files, and only to the places `placeOf()` knows. It can bring commands, so the page says it is
  for one's own backups.
- Whatever `load` writes must be in `rememberFor()` first, or `undo` misses it.
- Ready-made looks are such files in `assets/looks`, offered by `pages/wallandstyle/LooksPage.qml` with pictures drawn from the file
  (`services/Looks.js`). They leave out what has its default, so the running shell must put that back: `ConfigObject::restoreDefaults`
  after every read. A new one needs its name in `Looks.NAMES` and in the page; `tests/looks_test.js` checks the rest.
- One's own looks are files in `~/.config/caelestia/looks`. `settings load --keep <folder>` first saves the look of now there, unless
  the same one is there or among the ready-made ones. The page always uses it.
- `RootConfig` never saves what it has just read, and a file that changed wins over a change that waits to be saved.
- The clock saves which corner it was moved from (`from`), so that a restored place and move are not taken for a change of place.

## Shutdown countdown

- `services/ShutdownTimer.qml`, shortcut `caelestia:shutdownTimer`, IPC target `shutdown`. It counts only while the session menu shows
  its red button: closing the menu, choosing another button, locking or sleeping ends it. Never let it count unseen.
- The tests replace the command (`$T/off`). Never call `toggle` in a running real session.

## Space at the screen edges

- `drawers/Exclusions.qml` keeps windows clear of the bar and border with one `EdgeZone` (plugin, `Internal/edgezone.cpp`) per edge. It speaks Wayland directly; do not go back to `PanelWindow`s, each costs about 15 MB.
- The old and new shell share the surfaces during a live reload (`EdgeSurface::get`), otherwise all windows would jump.

- `Drawers.qml` makes the bar's window again when `bar.positioningEdge` changes. The new one comes before the old one goes, so whatever registers itself by name must be removed only by its owner (`LayoutEditor.registerSurface`, `SurfaceLayout.registerBroker`).
- The whole-shell test puts the bar on every edge and checks all widgets and a popout (`tests/shell_start/bar_widgets.py`).

## Where panels open

| File | Purpose |
|---|---|
| `services/DrawerPlaces.js` | Pure rules: the twelve places, old names, swapping, hover areas, positions, clicks |
| `services/PanelPlaces.qml` | Where every panel is now; `use(plan)` is the only writer |
| `drawers/Panels.qml` | `xOf`/`yOf` place a panel, `push` keeps room for others, `strip` is what it covers |
| `drawers/Interactions.qml` | One set of rules for all panels: `area`, `wants`, `reaches`, `drag` |

- Settings → Screen layout (`pages/panels/PlacesPanel.qml`) arranges the taskbar and all panels on one map, `PlaceMap.qml`. It
  changes a plan (`PanelPlaces.plan`, `withMove`, `withBar`); only "Apply" calls `PanelPlaces.use`, the only writer.
  The pages of the panels link there and keep only the hover area (`HoverArea`).
- The place is stored in `<panel>.hoverEdge`; the usual place keeps its old name (`top`), so a bar on the right still mirrors it. `Panels`, `Regions` and `ContentWindow` never name an edge themselves.
- The sidebar, messages, toasts and, in its lower corner, the utilities stay one group on the sidebar's side.
- With a fixed bar at the same edge, resting on an empty part of it or at the screen edge behind it opens the panel too (`pushed`,
  200 ms, 400 for a hidden bar); `staysOverBar` keeps it open on the way. A panel the mouse left closes after `patience` (0.1 s, launcher 0.05 s; `leave`, `closeLeft`), never at once.
  These waits are as the user wants them: making the slide (`PanelAnim`) faster is no reason to shorten them.
- `Panels` clips only while a panel slides out from behind the bar: panels are drawn in front of it.
- The dashboard is a column at a side with room for it (`Content.narrow`). `DashFlow.js` places the cards of the first tab; the other
  tabs take `narrow` and `columnWidth`. Show a new card or tab in both forms.
- Sizes: `<panel>.scale`, `widthScale`, `heightScale`. `PanelSizes.js` has the limits (never larger than the screen), `PanelSizes.set` also shows
  the panel (`trying`: the mouse and keys stay with Settings). The scale goes to `Tokens.zoom` on the panel's wrapper, and everything below gets
  larger tokens (`ZoomedTokens`, plugin). So inside a panel use `Tokens`, never `TokenConfig` or fixed pixels, and never `scale:`, which blurs text.
  The utilities share the sidebar's size while they are one panel (`joined`). Like the text size, sizes are not part of a look.
- `PanelSizes.setAll` sets the scale of all panels and of the popouts (`bar.popouts.scale`) together.
- `DrawerVisibilities.toggleDashboard(tab)` opens the dashboard at a tab by its name.
- A getter of `Tokens` must not emit `sourceChanged` directly (`announceSource`): it runs inside bindings, which Qt then reports as a loop.
- Panels and the bar slide with `PanelAnim` (0.3 s; 0.1 s was too fast for the user), not `Anim`.
- `along()` must not read an item's `x` or `y`: they would depend on each other when a panel changes from a side to the top.
- Mouse behaviour is recorded in `tests/shell_start/hover_steps.txt`; `PLACES_ALL=1` tries every panel at every place.

## Idle work

- `Hypr.hasFullscreen(workspace)`, `isFullscreenOnMonitor` and `isFullscreenOn(screen)` are the only fullscreen checks; do not read `lastIpcObject.fullscreen` elsewhere.
- `services/DesktopView.qml` says whether anyone can see the desktop (lock screen, fullscreen). Everything drawn there (video, visualiser, seconds of the clock) rests on it.
- `audiocollector.cpp` sleeps in the PipeWire loop and is woken by an event (`stop()`, `setMic()`); no timers. The microphone stream exists only while a `CavaProvider` with `mic: true` is in use. `CavaProcessor` skips its work when it hears nothing and the bars are down.

## In use: microphone, camera, screen

- `services/InUse.qml` with the rules in `InUse.js`. An app counts when its PipeWire stream is **linked** to a source; an open
  stream alone does not. Recording the speakers is not the microphone (the source is a sink).
- Most apps open a camera without PipeWire. `CameraWatch` (plugin, `Services/camerawatch.cpp`) is woken by inotify and only then
  looks through `/proc`; no timers. It waits 400 ms, because browsers open every camera for a moment to list them.
- The shell's own visualiser (`caelestia-shell-mic`) is named in the popout but does not light the icon by itself.
- `Recorder.running` stands for our own screen recording, which does not go through PipeWire.

## Clipboard history (SUPER+V)

- `scripts/clipboard.sh` stores (`cliphist`, own file in `~/.local/state/caelestia/clipboard`), pins and pastes; `services/Clipboard.qml`
  runs it and `wl-paste --watch`; `modules/clipboard` is the window, title `Clipboard` in `rules.lua`.
- Never store what is marked secret (`CLIPBOARD_STATE`, `passwordManagerHint`), and never paste unless the window it was opened from
  has the focus again. Terminals get Ctrl+Shift+V, recognised by the program's name.
  Keys go out with Hyprland's `send_shortcut` and `code:55`, never `wtype`: on its keyboard V is where Escape is, which triggers shortcuts.
  `send_shortcut` leaves the window on the first layout, so `press()` sets the current layout again afterwards (`resend_layout`).
- The list is a `ScriptModel` of ids, so what a row remembers moves with its entry. Not a number: rows would keep the state of others.
  Pinned entries stand in the order they were pinned. Only scrolling, the arrow keys and a new search move the list, never a click.
- Entries are untrusted text: `Text.PlainText` only.
- `Clipboard.look` keeps the size and whether entries open up (`clipboard-window.json`). While an entry is changed, the window
  stays open when another one is used.

### Emojis (SUPER+Period), the other tab

- `services/Emojis.qml` with the rules in `EmojiRows.js`; `EmojisTab.qml` and `EmojiLine.qml` show them, the history is `ClipsTab.qml`.
  `assets/emojis.tsv` is made by `scripts/make_emojis.py`, never by hand.
- One `ListView` of titles and rows, because a grid cannot have titles. Opening takes about 100 ms; keep `StateLayer` and tooltips out of its cells.
- Emojis are drawn with the font family `emoji`. Without it, joined ones fall apart into their pieces.
- `clipboard.sh paste-text` marks them like a secret, so that no history keeps them. Recent ones are kept without a skin tone.
- The tests type with one `wtype` per round, started before the window: a new keyboard takes the focus for a moment and the window closes.

## App volumes

- `AppStreams.js` says which streams are apps (as "Applications" in pavucontrol) and what to call them. Use `Audio.playing` and
  `Audio.recording` for people; `Audio.streams` holds everything, helpers too.
- `VolumeLine.qml` is one app or device in the sound popout. Its level bar (`PwNodePeakMonitor`) runs only while it is shown, and never
  for a microphone, which it would open.

## Workspace identity (Hyprland 0.57)

Special workspaces have no numeric `id` since Hyprland 0.57: they all look like 0 or -1. Identify workspaces with `Hypr.wsKey(ws)`, `Hypr.workspaceByKey(key)`, `Hypr.wsKeyForToplevel(t)` and `Hypr.specialNameFor(monitor)` (pure logic in `shell/services/WorkspaceKeys.js`, tests in `tests/workspace_keys_test.js`). A key is the id for a normal workspace and the full name (`special:music`) for a special one, so properties that hold one are `var`, not `int`. Never read `specialWorkspace.id`.

## Captive portal / portal Wi-Fi

**Symptom:** On cafe/hotel Wi-Fi the sign-in page never loads, NetworkManager never reports `PORTAL`, and the bar/Nexus offer no way to reach the login page.

**Cause:** Three independent root causes, each with its own fix:

1. **Strict `DNSOverTLS=yes`** — portal networks hand out DNS servers that don't speak DNS-over-TLS, so every lookup fails and the login page is unreachable.
   **Fix:** `system/resolved.conf.d/10-captive-portal.conf` (`DNSOverTLS=opportunistic`) applied to `/etc/systemd/resolved.conf.d/` by `install.sh`'s `deploy_system_config()` (needs `sudo`; skipped with `--no-install`, shown as `Would install` / `Would restart systemd-resolved` by `--dry-run`).
2. **No connectivity check** — without NetworkManager's connectivity probe there is no `PORTAL`/`LIMITED`/`unknown` state for the shell to react to.
   **Fix:** `system/NetworkManager/conf.d/30-connectivity-enabled.conf` (`enabled=true`), applied by the same `deploy_system_config()`; the runtime half is the unprivileged `busctl set-property org.freedesktop.NetworkManager /org/freedesktop/NetworkManager org.freedesktop.NetworkManager ConnectivityCheckEnabled b true`.
3. **No portal helper** — nothing probes for the portal or opens the login page.
   **Fix:** the `qs.services.CaptivePortal` singleton (`shell/services/CaptivePortal.qml`) driven by the `online|portal|unknown` classifier `hyprland/.config/hypr/hyprland/scripts/captive_portal_probe.sh`, plus the two "Sign in to network" rows: `shell/modules/bar/popouts/Network.qml` (bar network popout) and `shell/modules/nexus/pages/NetworkPage.qml` (Nexus, with "Recheck connection"). IPC: `qs -c caelestia ipc call captivePortal state|probe|open`, plus the debug-only `probeAuto <url>`, which drives the *automatic* open path (toast + episode key + launch) against a local fixture behind exactly the same guards.
4. **An ISP that rewrites every plain-HTTP request** — TE Data (Egypt) answers HTTP with a `307` to `megaplusredirection.tedata.net` whether the line is paid or not, while HTTPS to the same host works. Both NetworkManager's check and the shell's probe were http-only, so they classified `portal` forever on a working connection: the "Sign in to network" row and the sign-in window stayed up after the user recharged.
   **Fix:** three layers — (a) the probe is **https-first**: it requests the https URI and retries the same resource over http only when TLS cannot complete (a real captive portal blocks/resets TLS; an HTTP rewriter does not), so a completed TLS exchange is authoritative; (b) `CaptivePortal.active` follows the probe verdict (`lastProbe`), with `nmcliClaimsProblem` only a tie-breaker before the first probe lands, because NM's own check is http-only and can never leave `portal` on such an ISP; (c) the NM drop-in checks over https (`uri=https://…`, `response=…`, `interval=300`) and `deploy_system_config()` reloads NM's config with `sudo nmcli general reload conf` after installing it.

**Rules that must not regress:**
- `CaptivePortal.checkUri` is **https**. An http check is a permanent `portal` on an HTTP-rewriting ISP (and NetworkManager's is http-only regardless of our drop-in, until the drop-in is installed).
- A completed probe outranks `Nmcli.connectivity`. If the probe says `online`, the row hides even when NM says `portal` — that inversion is the fix for the "still asks me to sign in after I paid" report.
- The 60 s re-detect timer (`connected && !active && nmcliClaimsProblem`) exists because NM's verdict never changes on such an ISP, so no connectivity event announces the next gate. It stays off when NM reports `full`.
- `endEpisode()` runs on an online probe as well as on NM `full`. The episode key is the portal state (`"portal"`), not the portal URL — a URL key reopened a window every cooldown on portals that mint a fresh redirect URL per probe. It stays set until `endEpisode()` clears it, so the next gate still auto-opens once (and clicking "Sign in to network" always calls `open()` regardless of the episode marker).

**Verification notes:**
- On a healthy network `qs -c caelestia ipc call captivePortal state` must show `connectivity=full`, `connected=true`, `iface=` naming a real device (e.g. `wlp1s0`, never `lo`) and `active=false`; `ipc call captivePortal open` probes first and opens **no** window when the probe returns `online` (`lastProbe=online`).
- On an HTTP-rewriting ISP the same call shows `connectivity=portal` **and** `active=false lastProbe=online` once a probe lands — that combination is healthy, not a leak. The invariant is `active=false` whenever `lastProbe=online`; `connectivity` is NM's http-only verdict and only decides the row before the first probe.
- `tests/captive_portal_probe_test.sh` covers it hermetically: a plain-HTTP fixture reached over `https://` must fall back to http and still report the redirect (`portal … 302`), and a TLS fixture (self-signed cert trusted via `CURL_CA_BUNDLE`, never `-k`) must report `online`.
- **Known limit that reproduces the original symptom (not handled):** a gated portal that answers `200` with the exact body `NetworkManager is online` classifies `online`, so `active` is false, no row appears and there is no manual escape.
- **Known limit where the row still works:** an HTTPS-only portal with no redirect classifies `unknown`; `unknown` is part of the `active` gate, so the row appears and opens the URL by hand.
- **Residuals ruled on by the review ledger:**
  (a) `Nmcli.refreshStatus()`'s loopback exclusion closes the observed instance of its defect class, not the class itself: `lo` reports `connected (externally)` even with every real device down (now skipped), but an externally-connected virtual device (`docker0`/`virbr0`, `tun0`/`wg0`) still counts as connected. Blacklist over whitelist is deliberate — a blacklist fails *open* (an extra sign-in row), a whitelist fails *closed* (the rows never appear, i.e. the original bug).
  (b) The automatic path's reset when connectivity returns to `full`, and its 60 s floor, are reasoned from the code, not executed live (connectivity never left `full` on the test machine).
- Tests never touch `/etc`: `deploy_system_config` honours `SYSTEM_CONFIG_ROOT` and `CI_TEST`, and `tests/setup_scripts_test.sh` stubs `sudo`/`systemctl` on `PATH`.

## Workspace Overview (modules/workspaceoverview/)

**CRITICAL: Repeater with `property var` (JS array) models does NOT render delegates** in this Quickshell/Qt6 build. Delegates are created (Component.onCompleted fires, data is correct) but produce no visual output.

**Working patterns:**
- `model: <integer>` (e.g., `model: 3`, `model: root.workspacesShown`) — delegates render correctly
- `Component.createObject()` / `Qt.createQmlObject()` — dynamic creation works for JS data

**Solution used:** Dynamic object creation via `Component {}` + `createObject()`. Window data is stored in a JS array (`property var windowDataList`), and preview Items are created/destroyed in `onWindowDataListChanged`.

**Search, keyboard and paging (SUPER+TAB):**
- `OverviewMath.js` is pure logic (query matching, reading-order matches, page offsets, wraparound stepping) with `tests/overview_math_test.js`. Keep the QML free of matching/order rules; add cases there first.
- `windowDataList` holds windows from **every numbered workspace** (special/negative workspaces are skipped), so a query can find a window on another page. `refreshWindows` no longer filters by page; only `onWindowDataListChanged` skips previews outside `groupOffset..groupOffset + workspacesShown`. Filtering the list by page would silently shrink the match set and break cross-page Up/Down.
- Typing filters by title + app class; every whitespace-separated term must appear. Non-matching previews stay in place at `opacity: 0.18` with `enabled: false` (context stays visible, clicks/drags cannot hit them). The first match is auto-selected and the page follows it.
- Keys live on `Wrapper.qml`'s root and rely on the single-line `StyledTextField` not consuming Up/Down/Escape (it handles Enter via `onAccepted`). Up/Down step through matches with wraparound, Enter focuses the selected window (`focusWindow`, shared with the click path), Esc clears the query first and closes only on the second press.
- The search field must be cleared in `onShouldBeActiveChanged`, both when opening and closing: `grid.query = ""` alone leaves the field's text behind, so the next open shows a stale filter that dims every preview and makes Enter do nothing.
- `groupOffset` is mutable state (wheel / pager) rather than a binding on `activeWsId`; `onActiveWsIdChanged` re-pages only while no query is active and no drag is in progress. Pager label clamps to `maxWorkspaceId`; the whole pager hides when there is a single page.
- The footer shows the hovered (else selected) window's title and workspace (`grid.detail`), or the key hint. Do not add per-preview title strips: the previews are small tiles and the label collides with the close badge and app icon.
- Selected previews get a 3px `m3primary` ring at `z: 6`. Selection is by window address; `syncMatchState()` re-applies matched/selected flags after every preview rebuild.

**Live pictures of windows** go through `components/LiveWindow.qml`, never a plain `ScreencopyView`: Hyprland refuses a picture while a
window changes its size, and Quickshell then ends the view for good. Hyprland sends no event for a new size either, so
`OverviewGrid` asks every 300 ms while it is open. `OverviewMath.layerOf` stacks previews (tiled, floating, fullscreen).

**Windows that changed their size out of sight** (`services/HiddenWindows.qml`, rules in `HiddenWindows.js`): Hyprland suspends
windows on hidden workspaces, so kitty and Chromium keep their old picture. Resizing one by nothing (`window.resize`, 0, relative)
ends that wherever it is, without any event, until the next change of workspace. GTK and Qt draw anyway. A fullscreen window refuses.
Showing the workspace on a headless monitor works too, but halts Hyprland for 0.1 s and moves the mouse when it goes.

**Drag-and-drop (OverviewGrid.qml):**
- Cross-workspace: `hl.dsp.window.move({ window = "address:0x...", workspace = N, follow = false })` (`movetowsilent` non-Lua). `DropArea.onExited` must NOT reset `dragTargetWorkspace`.
- Same-workspace: floating windows reposition via `window.move({ x, y })`; tiled windows nudge one layout slot toward the drop point via `window.move({ window, direction })` (single dispatch: no focus change, no cursor warp, stays tiled). Exact positional insert is impossible — Hyprland exposes no such dispatcher. Never dispatch `cursor.move` on drag paths (Hyprland warp + our restore fight; see git log Sep 2026).
- Click vs drag split: `onReleased` handles drags, `onClicked` handles focus/close (guarded by `wasDragged` flag set in `onXChanged/onYChanged`).
- `WindowPreview.qml` / `WorkspaceCell.qml` were deleted (dead code); do not re-add.

**Known failures:**
- `ListModel` with `required property` causes "Unable to assign [undefined]" errors that break the entire component
- `model: root.windowDataList.length` with `root.windowDataList[index]` access also causes assignment errors

## Notifications

| File | Purpose |
|---|---|
| `shell/services/NotifRules.js` | Pure rules: cleaning the body, which links may open, situations (code, call, meeting, ...), buttons |
| `shell/services/NotifHistory.js` | Pure rules for the saved list: records, per-app groups, limit of 500 |
| `shell/services/Notifs.qml`, `NotifData.qml` | Server, loading/unloading, countdown (`pause`/`resume`/`restart`) |
| `shell/modules/notifications/Notif{Icon,Body,Buttons}.qml` | Parts shared by popup, sidebar and lock screen |

- Bodies come from any app or website. Show them only through `NotifData.bodyMarkup`/`bodyText`, open links only through `Notifs.openLink`.
- Saved notifications are plain records in `Notifs.older`. A sidebar group loads its own (`Notifs.load(n, app)`); 5 s after the last viewer (`Notifs.viewers`) is gone they become records again. Use `Notifs.count`, not `list.length`, for "how many".
- Nothing on a card may change its size or text while the pointer is on it, or a link moves away and hovering flickers. A link's address goes in the hint (`NotifBody`).
- A clicked notification stays in the history (`NotifData.used`, `retire()`), although the server and most apps close it then. One the app takes back without a click goes away.
- `DndMute.qml` mutes chosen apps with do not disturb; rules in `DndMute.js`. With `messages` also every app that ever sent a
  notification (`senders`), except while it plays music or a video (MPRIS) or is in a call. WirePlumber remembers a mute after the stream ends, so whatever we mute is written to `dnd-mute.json` (`held`) and given back when the app next plays.
- Do not add an inline `component` to an existing QML file: Qt does not find it when the running shell reloads, so a live update fails with "X is not a type" although a fresh start works. Use a new file.
- Qt's JavaScript lacks `matchAll`, `replaceAll`, `flat`, `Object.fromEntries`; the node tests delete them so that using one fails.

## Settings App ("Nexus")

The settings are compiled when first opened. Importing a module compiles all of its singletons, so `PageCompRegistry` must not be one, and nothing outside `modules/nexus/` may name `Nexus` as a type (`tests/lazy_settings_test.sh`). `WindowFactory` creates `NexusWindow.qml` by file name. Settings is always a window of its own, also from a popout, so that SUPER+Q closes it.

The settings app lives at `shell/modules/nexus/`. Key files:

| File | Purpose |
|---|---|
| `PageRegistry.qml` | The top-level pages: id, label, icon, description, category |
| `PageCompRegistry.qml` | Maps page indices to QML components |
| `NexusState.qml` | State management (current page, sub-page stack) |
| `common/NavRow.qml` | Reusable nav row component (icon + label + status + chevron) |
| `common/SectionHeader.qml` | Section header component |
| `common/ConnectedRect.qml` | Rounded rectangle group component |
| `common/PageBase.qml` | Base page layout |

### Pages

`PageRegistry.qml` (id, label, icon, keywords) and `PageCompRegistry.qml` (components) have the
same order, checked by `tests/settings_search_rows.py`. The place of a component inside its
`StackPage` is the number for `nState.openSubPage()`; keep Network's equal to upstream's.
From outside Settings, name a page by its id, or a sub-page listed in `NexusState.locate`
(`WindowFactory.create(null, { place })`, `PopoutSettings.place`), never by number.

- Pages stand under four headings (`PageRegistry.categories`), at most two clicks deep. There is no
  "Services" or "Panels" page: a setting goes where someone would look for it. `AdvancedPage`
  is only for refresh times and hardware overrides.
- A page starts with what most people change; the rest goes in one `MoreOptions` at the end. The
  search opens it (`reveal()` in `Pages.qml`).
- `LinkRow { place }` leads to a related page. Hide an option that does nothing at the moment
  (`visible`), and keep `first`/`last` right for the rows that stay.
- Lists that people put in order use `common/ListEditor.qml` (drag, Alt+arrows, search) and
  `utils/CardOrder.js`, which completes and cleans a saved list. A fixed set with an order and
  switches is one `OrderEditor { source: QuickToggles }` (or `UtilityCards`, `DashboardCards.wide`,
  `DashboardCards.tall`).
  Cards of the utilities panel: `services/UtilityCards.qml`.
- `common/HoverArea.qml` holds the "Opening with the mouse" rows of every panel.
- To open a window of the shell from Settings, use `nState.visit(name, page, open)`. It remembers
  the page and scroll position; `Shortcuts.qml` calls `WindowFactory.comeBack(name)` when that
  window closes (`Displays.windowClosed`, `KeybindsModel.windowClosed`, `LayoutEditor.left`).
- Write labels for people: no config words, one unit per page, "0 means never".

### Search, keyboard and text boxes

- After adding, renaming or moving a settings row, run `python3 tests/settings_search_rows.py --update`: closed pages do not exist, so the search uses that list (`navpane/SearchRows.qml`).
- Every `StateLayer` can be reached with Tab inside an item with `readonly property bool keyboardNav: true` (settings, displays, cheat sheet). Never set it on the drawers or the lock screen: Tab would leave the search or password field. Use `tabStop: false` when a second control does the same.
- Text uses `m3onSurface` or `m3onSurfaceVariant`. `m3outline` is too faint for text; keep it for borders.
- `StyledTextField`: `boxed: true` draws the box, `formField: true` also shows the name, icon, hint and error.

### Plugins page

`shell/scripts/plugins.sh` does the work (status, start, stop, login, install), `shell/services/Plugins.qml` runs it, `pages/PluginsPage.qml` only shows it. The service owns the process so closing the page cannot cut an installation short. "Start at login" is a list in `~/.config/caelestia/plugins-login` that Hyprland's `execs.lua` starts once per login; XDG autostart is not used because its systemd target is not active in this session. Tools already started by the user's `custom/execs.lua` are reported, never edited. AUR packages go through a terminal, never through `pkexec`.

## QML Conventions

### Colour tokens
Always use palette tokens from `Colours.palette`:
- `m3onSurface` - Primary text on surface
- `m3onSurfaceVariant` - Secondary text/icons on surface (descriptions, status, placeholders)
- `m3outline`, `m3outlineVariant` - Borders and dividers only, too faint for text
- `m3primary` - Active/selected indicators
- `m3onPrimary` - Text on primary

### Text size and high contrast
- `appearance.font.scale` makes all texts larger. A fixed size around text goes through `TextSize`
  (`qs.utils`): `tall()` for the height of lines, `wide()` for the width of a panel.
- `appearance.highContrast` changes the palette while it is loaded (`Colours.strengthen`), so use
  palette tokens and nothing else is needed.

### Icons from the icon theme
Never set `asynchronous: true` on `IconImage`, `ColouredIcon` or an `Image` with `Quickshell.iconPath`. It loads them on a
thread that ends when the shell reloads; KDE's icon loader (`QT_QPA_PLATFORMTHEME=kde`) is broken from then on and every
icon is blank with status `Ready`. Loading 12 new ones takes about 20 ms, once. `tests/qml_icons_test.sh` checks it.

### Component patterns
- `NavRow` - For navigation items (icon + label + status + chevron)
- `ToggleRow` - For boolean settings
- `IconButton` - Always give it a translated `tooltip`; it is also its name for screen readers
- `StateLayer` and the shared controls - Set `accessibleName` (sliders, switches: `Accessible.name`). When the text beside it says the same, set `Accessible.ignored: true` on the text. `tests/qml_spoken_names_test.sh` checks the code, `tests/shell_start/screen_reader.py` the running shell
- `StepperRow` - For numeric settings with +/- buttons
- `SelectRow` - For dropdown selections
- `InfoRow` - For read-only display values
- `ConnectedRect` - For grouping related rows
- `SectionHeader` - For section dividers

### Page structure
```qml
PageBase {
    id: root
    title: qsTr("Page Title")

    ColumnLayout {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        width: root.cappedWidth
        spacing: Tokens.spacing.extraSmall / 2

        // Content here
    }
}
```

### Bluetooth
`components/misc/BluetoothAttempt.qml` tells whether connecting or pairing failed, for the popout and the pages. The
whole-shell test runs `fake_bluez.py` on a system bus of its own, where each failure can be ordered.

## Build System

- **CMake** builds the C++ plugin (`shell/plugin/`)
- **Quickshell** loads QML files directly (no build step for QML)
- **QML that uses `Caelestia.Components` types needs the plugin installed first.** `ClipRect` (custom component) renders through the C++ `RoundedMask`, so deploy the plugin with `./install.sh --build` before `./install.sh --update`; deploying QML alone fails with `RoundedMask is not a type`. Backing libraries live in `/usr/lib/qt6/qml/Caelestia/lib/` (the loader's RUNPATH is `$ORIGIN:$ORIGIN/../lib`), so a leftover copy in a module directory shadows them — `--build` prunes those. `StyledClippingRect`/`ClippingRectangle` were deleted — `tests/qml_cliprect_test.sh` fails if a call site brings them back.
- **Nix** packages everything (`shell/nix/default.nix`)
- Run with `qs -c caelestia` from `~/.config/quickshell/caelestia/`

## Versions

- Every user-visible change adds a line under `[Unreleased]` in `CHANGELOG.md`, written for users.
- `./release.sh X.Y.Z` (on a clean `master`) moves those notes under the version, writes `shell/VERSION`, commits and tags. It does not push. Release only when CI is green.
- `shell/VERSION` is what Settings → About and `install.sh --version` show. The `2.0.3` in `CMakeLists.txt` is the upstream base; leave it, changing it rebuilds the plugin.

## Branches

- Push work to `dev`, not to `master`: `git push origin HEAD:dev`. When every CI job passes there, the `merge` job in `ci.yml` moves `master` to that commit. Settings and `install.sh --update` read `master`, so users only get tested code.
- The merge is fast-forward only. If `master` has commits that `dev` lacks, merge `master` into `dev` and push again; never force-push either.
- Every CI job must be in the merge job's `needs` (`tests/auto_merge_test.sh`).
- After the merge, `git pull --ff-only` on `master` before `./release.sh`. The release commit goes through `dev` too (`git push origin master:dev`); push the tag only after the merge.

## CI and QML lint

`.github/workflows/ci.yml` runs three jobs: shell syntax, the test suites, and `build` (C++ plugin, plugin libraries load, QML lint).

- `python3 tests/qml_lint.py` runs qmllint on `shell/` against the plugin in `build/qml`, with generated `qmldir` files for the `qs.*` modules. Style warnings are ignored; missing imports, unknown properties, functions, modules and config options fail. Run it after every QML change; build the plugin first if C++ changed.
- Accepted findings are in `tests/qml_lint_known.txt`. Fix new ones; only add one (`--update`) when qmllint is wrong or the code cannot be reached, and review the diff.
- It needs `quickshell-git`'s type files. CI builds the commit in `QUICKSHELL_REV` once and caches them; the packaged 0.3.2 describes too few types.
- A type name can mean the `qs.services` singleton: in `modules/bar/popouts/Content.qml`, `as Network` was always null. Use `LocalPopouts.Network`.

### New computer

`.github/workflows/new-computer.yml` runs the real installer on a bare Arch system when `install.sh` changes on `dev`, and every
Monday. It is not part of the merge job, because it needs the AUR and takes long: look at its result before a release.

### Whole-shell test

One run has a time limit of 7 minutes, so there are three, each with a shell of its own (`SHELL_START_PART`). Keep them about
equally long and below 5 minutes on a quiet computer; `gh run view <id> --log` has the time of every check.

| Test | Checks |
|---|---|
| `tests/shell_start_test.sh` | The first start, the taskbar and its icons, every panel, the mouse |
| `tests/shell_windows_test.sh` (`shell_start/windows.sh`) | Popouts, windows, clipboard, arranging widgets, messages, lock screen, settings |
| `tests/shell_looks_test.sh` (`shell_start/looks.sh` and others) | Emojis, sizes, hovering icons, looks, shutdown countdown, panels at the edges |

`tests/shell_start_test.sh` starts the real shell on an invisible screen (headless Sway,
software drawing) and fails on any QML error, naming the panel or page. It runs in CI and is
skipped where `sway` is missing. `tests/shell_start/fake_hyprland.py` answers for Hyprland; add
an answer there when the shell asks something new. Settings pages and popouts are found
automatically. `SHELL_START_KEEP=<folder>` keeps the log and a picture of every step,
`SHELL_START_LIGHT=1` uses light mode, `SHELL_START_SCREENS=2` two screens,
`SHELL_START_TEXT=1.5` large text, `SHELL_START_CONTRAST=true` high contrast (CI runs all four together), `SHELL_START_DIR=<shell>`
tests another copy. It must stay sealed off from the real desktop: new system commands
the shell runs need a stand-in in the test's `bin` folder.

## Install & Update Scripts

`install.sh` is the single setup script. `update.sh` is a compat stub that just
`exec`s `install.sh` — deployed `~/.config/quickshell/caelestia/scripts/update.sh`
symlinks and the Nexus Updates page keep working unchanged.

| Command | Purpose |
|---|---|
| `./install.sh` | Interactive menu (bare flags with no command → `--update`) |
| `./install.sh --install` | Full install: packages + configs + plugin |
| `./install.sh --update` | Update deployed configs (auto-detects installed sections) |
| `./install.sh --check` | Read-only status (`REPO_DIR`/`BRANCH`/`AHEAD`/`BEHIND`/`DIRTY`/`PLUGINS_STALE`); exit 0 = up to date, 1 = updates, 2 = could not tell (offline, detached HEAD; prints `ERROR=`) |
| `./install.sh --build` | Rebuild + install the C++ plugin only |
| `./install.sh --doctor` | Read-only health check (Quickshell, plugin, packages, config, running shell); exit 1 = problems found |
| `./install.sh --rollback` | Undo the last update from its journal in `~/.local/state/caelestia/rollback/` (last 3 kept). **Every new write or delete of a user file in `install.sh` must call `journal_file` first**, or rollback misses it |
| `./install.sh --rebuild-quickshell` | Rebuild Quickshell only (the AUR package when a helper exists, else from source) |

Shared flags (apply to any command): `--on-conflict ask|replace|keep|backup|new`,
`--backup`, `--dry-run`, `--force`, `--force-rebuild`, `--no-prune`, `--no-install`,
`--non-interactive`, `--rebuild-quickshell`, `-v/--verbose`, `-h/--help`.

Install sections:
1. **Core** (always installed): hyprland, quickshell; the C++ QML plugin is built locally (caelestia-shell is NOT installed from AUR — it conflicts with the locally-built plugin).
2. **Hyprland config**: window rules, keybinds, scripts, systemd, portal config
3. **Shell extras** (optional): fish, starship, btop, cava, kitty, foot, fuzzel, wlogout, fonts
4. **Quickshell config**: caelestia shell theme, modules, services

- **Reinstall-safe**: Uses `deploy_tree` that never destroys user files. Each deploy records a sha256 baseline per file; the next update updates files you never touched, and asks only about files you edited (showing the diff, defaulting to keeping yours, and saving a timestamped `.bak` when you take the repo version).
- Reads `.updateignore` to skip user-customized files
- Symlink-aware: removes old symlinks before deploying
- **Manifest pruning**: each deploy records `rel<TAB>mtime<TAB>sha256` in `.deploy-manifest`
  inside the target; update deletes files removed from the repo unless `--no-prune`
  (user-modified files are kept and warned about)

### Installer rules that must not regress
1. **Your edit survives unless the repo version of that file changed too.** The manifest hash is the baseline: repo file == baseline means only the user edited it → kept silently, in every mode. When both changed, `--non-interactive` also keeps the user's file. A kept conflict records the repo version it was decided against, so it is asked once per repo change.
2. **Nothing deploys from a tree that did not merge cleanly.** `git_pull_latest` aborts the merge and exits non-zero; conflict markers must never reach a live config.
3. **Plugin before QML.** A failed plugin build stops before any config is written.
4. **Unknown options exit 2.** They used to fall through to a real update (`--dry-rnu`).
5. **`--dry-run` runs no package, sudo or systemctl command**, for every command.
6. **Shell extras update only if `~/.config/fish/.deploy-manifest` exists.** A fish directory alone proves nothing, and the section also covers kitty, btop and nvim.
7. **`/usr/local/bin/quickshell` shadows the packaged binary** and stays on the Qt it was built for; `check_shadowed_quickshell` warns about it.
8. After a pull that changed `install.sh`, the new script takes over (`CAELESTIA_PULLED`).

9. **Settings never runs a file-changing command through a `Process`.** Deploying makes the shell reload, which drops the output pipe. `shell/services/Updates.qml` runs it in its own session and reads the state from `$XDG_RUNTIME_DIR/caelestia-update`; `survive_lost_output` in `install.sh` covers other callers. `tests/settings_update_test.sh` reproduces the reload.

10. **Start the shell only through `shell/scripts/start_shell.sh`.** The first start after an update is a trial (`trial` in the newest rollback journal). Two failed starts in a row undo the update; a proven update is never undone. Exit code 255 means a broken file, an early crash **or a logout**, so the script checks that Hyprland still answers before it counts a failure. Do not judge an update by the live reload: Quickshell can miss the last change. `tests/auto_undo_test.sh` covers this.

### .updateignore
File patterns to skip during updates. Read from repo root + user config dirs.
Defaults: `custom/`, `monitors.lua`, `monitors.conf`, `shell.json`, `shell.json.bak`

## Upstream Sync Cadence

- **Plan an upstream sync at least once every 2 weeks.** Never let the gap between sync plans (`~/caelestia` → `shell/upstream` → `shell/`) exceed 14 days, even if only a few upstream commits landed.
- Freshness check: `git -C ~/caelestia fetch origin && git -C ~/caelestia rev-list --count HEAD..origin/main`; last-plan date = newest `docs/superpowers/plans/*-upstream-sync.md`.
- Every sync gets its own plan in `docs/superpowers/plans/YYYY-MM-DD-upstream-sync.md`, modeled on `2026-09-21-upstream-sync.md` / `2026-10-10-upstream-sync.md`: refresh vendored base → verbatim-copy untouched files → targeted 3-way hand-ports of functional commits only → build/boot/deploy verification.
- Do not port cosmetic-only upstream commits (clang-tidy sweeps, formatting) into hand-merged custom files; they stay in `shell/upstream` only.
- Never run `./merge-upstream.sh merge-all`.

## Key Files to Know

| Path | Purpose |
|---|---|
| `shell/services/Colours.qml` | Colour palette singleton |
| `shell/services/CaptivePortal.qml` | Captive-portal helper singleton (probe chain, auto-open guard, IPC target `captivePortal`) |
| `shell/services/Displays.qml` | Display layout service (SUPER+P), IPC target `displays` |
| `shell/services/Keybinds.js` | Keybind parser used by the SUPER+/ cheat sheet |
| `shell/modules/cheatsheet/` | Cheat sheet window and UI |
| `hyprland/.config/hypr/hyprland/scripts/captive_portal_probe.sh` | Portal probe classifier — prints `online\|portal\|unknown <url> <http-status>`, exits `0\|1\|2` |
| `hyprland/.config/hypr/hyprland/scripts/open_portal_browser.sh` | Portal sign-in launcher — preferred Brave app-window on a throwaway profile, `xdg-open` fallback, refuses non-http(s) URLs (exit 2) |
| `system/resolved.conf.d/10-captive-portal.conf` | DoT drop-in (`DNSOverTLS=opportunistic`) installed into `/etc` by `deploy_system_config()` |
| `system/NetworkManager/conf.d/30-connectivity-enabled.conf` | NetworkManager connectivity-check drop-in (`enabled=true`) installed into `/etc` by `deploy_system_config()` |
| `shell/plugin/src/Caelestia/Config/` | C++ config backend (17 config classes) |
| `shell/flake.nix` | Nix flake definition |
| `install.sh` | Unified setup script: menu / `--install` / `--update` / `--check` / `--build` |
| `update.sh` | Compat stub — `exec`s `install.sh` |
| `.updateignore` | Files to skip during updates |
| `TODO.md` / `docs/ROADMAP.md` | Open tasks as a checklist / what each one means. Same IDs in both; update both together |
| `CMakeLists.txt` | Top-level CMake (project: caelestia-shell v2.0.3-custom) |
