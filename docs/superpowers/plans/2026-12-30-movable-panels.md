# Panels and cards that go anywhere (D11, with C8 and F3)

Status: steps 1 and 2 are built. Step 3 waits until we have looked at them together.

## Goal

You put any card in any panel, and any panel at any place along the screen edge. Several things
can open from the same hover area. Changing the layout takes a few drags, not a config file.

**It has failed if** someone who changes nothing sees a difference, if a panel can end up where it
cannot be opened or closed, or if two panels cover each other.

**Not part of this:** the lock screen, message popups, the shortcut and display windows, free
resizing of cards, third-party widgets.

## Today

| Part | Can move now | What holds it |
|---|---|---|
| Bar widgets | Yes, `SUPER+SHIFT+E`: regions, windows, edge strips | - |
| Dashboard, launcher, sidebar | Only the hover area | Anchors in `Panels.qml`: top, bottom, right |
| Utilities, volume popup, session menu | No | The same, and no hover setting at all (F3) |
| Dashboard and utilities cards | Order inside their own panel (D10) | Each panel draws its own cards |

- **The hover setting misleads.** Put the dashboard's area on the left, and it still opens at the top.
- `positioningEdge` exists for the dashboard, sidebar and launcher, but nothing reads it.
- `Interactions.qml` has separate open and close code for every panel, and the hover geometry
  is written a second time in `Regions.qml`.
- Sidebar, utilities, session menu, volume popup and messages are anchored to one another on
  the right side. That is the hardest part to loosen.

## The idea: three parts

1. **Card**: content. One entry in a list, with a smallest and a usual size and its settings page.
   It does not know where it is.
2. **Panel**: holds cards, in rows or as tabs. Slides out of the screen edge.
3. **Place**: one of the twelve that the arrange mode already knows (`top-start` ... `right-end`).
   A place has one hover area, and everything put there shares it.

    place "top-center"
      hover area 850 x 10
      panel  [ Home | Media | Performance | Weather ]     <- tabs
                 Home:  weather, user, clock, calendar     <- cards

### Sharing a hover area

When two panels are at one place, they become **tabs of one panel**, the last used one first. The
alternatives: *side by side* gets too wide on small screens, and *stacked* gets too tall.
Small cards can still share a tab by being moved into the same panel.

**Special panels.** The launcher needs the keyboard, the session menu must stay reachable, and the
volume popup opens by itself. They can change place, but do not become tabs and take no cards. If one
is put on an occupied place, the editor offers the nearest free one. The bar's edge works as now:
panels there open beside the bar.

## Approaches

1. **One system, in steps (recommended).** Panels become surfaces in `layout.surfaces`, next to the
   bar, windows and strips. Same editor, undo and checks. Every step is useful alone.
2. **Only make panels movable.** Steps 1 and 2 below. Much less work; cards stay in their panel.
3. **A hover area for every card.** Most freedom, but many small areas at the edges that open things
   by accident, and no order between them.

## How it is stored

    { "id": "dashboard", "kind": "drawer", "slot": "top-center",
      "hover": { "enabled": true, "width": 850, "height": 10 },
      "tabs": [ { "id": "home", "items": [ { "type": "weather" }, { "type": "calendar" } ] },
                { "id": "media", "items": [ { "type": "media" } ] } ] }

- Written only when something is changed. Until then the layout is made in memory from today's
  settings (`hoverEdge`, `dashboard.cards`, `utilities.cardOrder`, ...), as was done for the bar.
- The old settings stay in the file, so going back to an older version works.
- `LayoutSchema.js` checks it: unknown cards are skipped, a missing panel comes back at its usual
  place, and a layout without a way to open the session menu is refused.

## Steps

Each step is one update, tested and released alone.

### Step 1: one piece of code for all hover areas (nothing visible, except F3)

- [x] Before anything: tests that record what opens and closes today, for every panel, with the
      mouse, by drag, by shortcut, and when the pointer leaves. Pictures of every panel.
- [x] `DrawerPlaces.js`, pure and tested: geometry, which area a point is in, when to close.
- [x] `Interactions.qml` and `Regions.qml` use it; the per-panel code goes.
- [x] Utilities, volume popup and session menu get the same settings as the others.

### Step 2: panels move

- [x] `PanelPlaces.qml` and `Panels.qml` give a panel its position, slide direction, background shape and mouse mask
      from the place. `Panels.qml` loses its fixed anchors.
- [x] The five panels on the right no longer lean on one another: a place lines up what is on it.
- [x] The hover area moves with its panel. Settings asks once: "Where does it open?"
- [x] Remove the unused `positioningEdge` options.
- [x] Every panel at all twelve places, bar on the left and right (top and bottom wait for B3): opens, closes, stays on the screen.

### Step 3: one list of cards (C8)

- [ ] `CardRegistry.js` and a catalog, like `WidgetRegistry` for the bar: id, name, icon, sizes,
      settings page.
- [ ] Dashboard and utilities draw from it. `CardOrder.js` and the lists in Settings stay.

### Step 4: cards move between panels, panels share a place

- [ ] `kind: "drawer"` in `LayoutSchema.js`, migration in memory, validation.
- [ ] `DrawerHost.qml` draws tabs and rows. Cards declare a smallest width; a row that gets too
      narrow wraps instead of cutting text off.
- [ ] Two panels at one place become tabs.
- [ ] "New panel": an empty one at a free place.

### Step 5: arrange with the mouse

- [ ] `SUPER+SHIFT+E` shows hover areas as coloured strips and lets a panel be opened and kept open.
- [ ] Drag a strip to move its panel, a card to move the card, an edge of the strip to resize it.
- [ ] The palette gets a second tab with cards. Undo and the refusal messages work as now.

### Step 6: ready-made layouts

- [ ] Settings -> Layout: three or four to choose from, with a small picture, and "Back to the usual
      layout". Your own can be saved under a name (also covers part of F5).
- [ ] Everything from step 5 also with the keyboard and by screen reader, as lists.

## How it is checked

- An untouched config gives the same pictures before and after every step.
- Pure tests for geometry, opening and closing, migration and validation.
- `shell_start_test.sh` with three layouts: usual, mirrored, everything at one place. Each also on two
  screens and with large text.
- Damaged layouts: unknown card, a card twice, no panels, a screen that is gone.
- By hand on Hyprland: hover speed, touch dragging, fullscreen.

## Risks

- **The right side** (step 2). Sidebar, utilities and messages share sizes and animations.
  If they cannot be separated without a visible change, they move together as one panel.
- **Upstream.** `Panels.qml`, `Interactions.qml` and `Regions.qml` will differ more from Caelestia's.
  Later changes there have to be carried over by hand.
- **Memory.** Panels are built when opened, and that must stay so. Measure as for P5.

## Decided on 2026-12-30

1. Two panels at one place become tabs.
2. The same layout on every screen for now. One per screen comes later, so nothing stored may
   rule it out: a surface keeps room for a `screen`, as windows and strips have.
3. Steps 1 and 2 first, then look at it. Steps 3 to 6 need a new yes.
