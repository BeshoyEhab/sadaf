# Movable cards (D10, with A3)

Status: approved on 2026-12-29. Steps 1 and 2 are done.

## Goal

People choose which cards the dashboard and the utilities panel show, and in which order,
and they choose the order of the quick toggles. By mouse or by keyboard, without editing a file.

**Not part of this:** resizing cards, moving a card from one panel to another, cards of the
Media, Performance and Weather tabs, a different order per screen, new cards.

**It has failed if** some order leaves a hole, cuts text off or makes a panel larger than
today, or if someone who changes nothing sees a difference.

## Today

- Quick toggles are drawn in the order of `utilities.quickToggles`, but the settings page
  rewrites that list in its own fixed order on every change. Keep awake is a separate
  setting and always comes last.
- Utilities: quick toggles first, then one card with the focus timer and the recorder. Fixed.
- Dashboard: `Dash.qml` is a grid with fixed cells. No card can be hidden or moved.
- `nexus/common/ListEditor.qml` is a list with drag handles and switches, used for the bar's
  status icons. It works only with the mouse and always has a delete button.

## Approaches

1. **Lists in Settings (chosen).** Every panel's page gets a list: drag to order, switch to
   show. The list exists already, it can work with the keyboard, and the panels only have to
   draw an order. The change is seen when the panel is opened, not while dragging.
2. **Drag the cards in the panel itself**, with an Edit button. Nicer to use, but the panels
   close when the mouse leaves them, the cards are full of buttons and sliders that take the
   press, and it still needs a second way for the keyboard. It can be added later on top of
   1, because both write the same order.
3. **Turn the cards into bar widgets** (`WidgetRegistry`, `SUPER+SHIFT+E`). One system for all,
   but bar widgets are small and sized by the bar. Cards need widths, rows and shared height,
   so the bar's code would carry both. Too much risk for what it gives.

## What people see

**Settings → Panels → Utilities**

    Cards                              Quick toggles
    ::  Quick toggles        (on)      ::  Wi-Fi            (on)
    ::  Focus timer          (on)      ::  Bluetooth        (on)
    ::  Screen recorder      (on)      ::  Keep awake       (on)
                                       ...
                                       Reset order

- The list replaces the switches that are there now, so every setting is in one place.
- The focus timer and the recorder share one card while they are neighbours, as today. With
  the quick toggles between them, each gets its own card.

**Settings → Panels → Dashboard**

    Cards in the wide row              Cards in the lower row
    ::  Weather              (on)      ::  Date and time    (on)
    ::  You and your system  (on)      ::  Calendar         (on)
                                       ::  Usage            (on)
    Music:  Left / Right / Hidden
    Wide row:  Top / Bottom

- A card moves inside its row, the two rows can change places, and the music card stands on
  the left or the right. Cards do not change rows: the clock and the usage rings are tall
  and narrow, weather and the user card are flat and wide. Mixed, they leave holes.
- When a card is hidden, the others in its row grow. An empty row disappears. With every card
  hidden, the tab shows one line that says where to switch them on.

**Keyboard:** Tab goes to a row, Alt+Up and Alt+Down move it, Space switches it.
A screen reader hears the name and the place ("Calendar, 2 of 3").

## How it is stored

| Key in `shell.json` | Content | New |
|---|---|---|
| `utilities.quickToggles` | `[{id, enabled}]`; its order now counts. `keepAwake` may stand in it for its place | no |
| `utilities.cards.*`, the focus timer's `card` | shown or not, as today | no |
| `utilities.cardOrder` | `["quickToggles", "focusTimer", "recorder"]` | yes |
| `dashboard.cards` | `{id, enabled}` list for all six cards, in order | yes |
| `dashboard.mediaSide`, `dashboard.wideRow` | `"right"`, `"top"` | yes |

- Existing files stay valid; nothing is rewritten until someone changes something.
- `CardOrder.js` (pure, tested with node) reads every list: unknown names are ignored,
  doubles are dropped, missing cards are added at their usual place. A card added in a later
  version therefore appears by itself, and a damaged list cannot empty a panel.
- The new keys are C++ properties, so steps 2 and 3 need the plugin rebuilt. `install.sh`
  does that before it copies the QML. The QML must also work while a key is missing.

## Steps

Each step is its own update: tested, installed, and committed when you say so.

### Step 1: order of the quick toggles, lists by keyboard (also finishes A3)

- [x] `shell/utils/CardOrder.js` and `tests/card_order_test.js` (test first; register in
      `tests/run.sh`): merge a saved list with the defaults, move an entry.
- [x] `ListEditor.qml`: `removable` (default true), focus ring, Alt+Up/Down, Space, names for
      screen readers. The bar's status icons get the keyboard too.
- [x] `UtilitiesPanel.qml`: one list for the quick toggles, with keep awake in it, and
      "Reset order". Writing keeps the order.
- [x] `Toggles.qml`: keep awake at its saved place; last when it has none.
- [x] The names of the toggles are kept once and used by the panel and by Settings.

### Step 2: cards of the utilities panel

- [x] `utilities.cardOrder` in `utilitiesconfig.hpp`; build the plugin.
- [x] `CardOrder.js`: group neighbours that share a card; tests for all six orders.
- [x] `Content.qml` draws the groups; `nonAnimHeight` is the sum of what is shown.
- [x] `UtilitiesPanel.qml`: the list replaces the three switches and writes the settings that
      exist now, so the focus timer's own page stays right.

### Step 3: cards of the dashboard

- [x] The three keys in `dashboardconfig.hpp`; build the plugin.
- [x] `Dash.qml`: two rows and a side instead of the grid. The calendar takes the space that
      is left; without it the other cards of the row share it. Measure the calendar's
      smallest width first and keep it as a minimum.
- [x] `DashboardPanel.qml`: the two lists and the two choices, "Reset order".
- [x] The line for an empty tab.

### In every step

- [x] `settings_search_rows.py --update`. Rows inside a list must be found by the search, as
      the switches are today.
- [x] CHANGELOG, TODO, ROADMAP, AGENTS.
- [x] Lint, all suites, the whole-shell test.

## How it is checked

- **No change without a change:** pictures of both panels before and after, with an untouched
  `shell.json`, must be equal.
- Utilities: pictures of all six orders. Dashboard: the reversed order, each card hidden once,
  one card alone, none, music left, rows swapped.
- By keyboard only: move a toggle from last to first, and see it in the panel.
- Damaged settings: unknown name, double name, text instead of a list.
- A panel that is open while its order changes.

## Risks

- **Upstream:** `Dash.qml` and the utilities' `Content.qml` move further from Caelestia's, so
  their changes there have to be carried over by hand. The cards themselves stay as they are.
- **Sizes that depend on each other:** the dashboard's cards take widths and heights from one
  another. Step 3 is last for that reason, and steps 1 and 2 are useful without it.
