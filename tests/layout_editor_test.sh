#!/usr/bin/env bash
# Structural gate for the layout editor: state, target registry, dock wiring
# and the layer/mask override. Behaviour is covered by layout_edit_math_test.js
# (pure math) and the opt-in tests/layout_editor_e2e.sh (live IPC).
set -uo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
EDITOR="$REPO_DIR/shell/modules/surfaces/LayoutEditor.qml"
WRAPPER="$REPO_DIR/shell/modules/bar/BarWrapper.qml"
BAR="$REPO_DIR/shell/modules/bar/Bar.qml"
CONTENT="$REPO_DIR/shell/modules/drawers/ContentWindow.qml"
INTERACTIONS="$REPO_DIR/shell/modules/drawers/Interactions.qml"
SHELL="$REPO_DIR/shell/shell.qml"
PASS=0
FAIL=0

pass() { echo -e "  \033[0;32mPASS\033[0m $1"; ((++PASS)); }
fail() { echo -e "  \033[0;31mFAIL\033[0m $1"; ((++FAIL)); }

echo "═══ layout_editor ═══"

[[ -f "$EDITOR" ]] && pass "LayoutEditor.qml exists" || fail "missing $EDITOR"
grep -q '^pragma Singleton' "$EDITOR" 2>/dev/null \
    && pass "LayoutEditor is a singleton" \
    || fail "LayoutEditor.qml is not a singleton"
grep -q 'import qs.services' "$EDITOR" 2>/dev/null \
    && pass "imports qs.services (Hypr, Visibilities)" \
    || fail "missing import qs.services"

grep -q 'fullscreen' "$EDITOR" 2>/dev/null \
    && grep -q '"fullscreen"' "$EDITOR" 2>/dev/null \
    && pass "enter() refuses fullscreen" \
    || fail "no fullscreen refusal"
grep -q 'active = false' "$EDITOR" 2>/dev/null \
    && pass "leave() clears active" \
    || fail "leave() does not clear active"
grep -q 'HISTORY_LIMIT\|historyLimit' "$EDITOR" 2>/dev/null \
    && fail "history lives in LayoutEditor (must stay in SurfaceLayout)" \
    || pass "no history in LayoutEditor"
grep -q 'screenName !== root.screenName\|screenName === root.screenName' "$EDITOR" 2>/dev/null \
    && grep -q 'return null' "$EDITOR" 2>/dev/null \
    && pass "targets are filtered by screen" \
    || fail "no screen filter in the target provider"
grep -q '!w.allowHelpers' "$EDITOR" 2>/dev/null \
    && grep -q 'Repeater' "$EDITOR" 2>/dev/null \
    && fail "LayoutEditor renders with a Repeater (should be data only)" \
    || pass "palette excludes helpers by capability, data singleton only"
grep -q 'group\.children' "$EDITOR" 2>/dev/null \
    && fail "palette branches on the group id" \
    || pass "palette never branches on the group id"
grep -q 'function registerWindow(' "$EDITOR" 2>/dev/null \
    && pass "registerWindow exists" \
    || fail "no registerWindow()"

grep -q 'forceVisible' "$WRAPPER" 2>/dev/null \
    && grep -q 'shouldBeVisible.*forceVisible\|forceVisible.*shouldBeVisible' "$WRAPPER" 2>/dev/null \
    && pass "BarWrapper.forceVisible is part of shouldBeVisible" \
    || fail "forceVisible is not wired into shouldBeVisible"
grep -q 'LayoutEditor.registerSurface' "$WRAPPER" 2>/dev/null \
    && pass "BarWrapper registers via LayoutEditor" \
    || fail "BarWrapper does not call LayoutEditor.registerSurface"
for region in start center end; do
    grep -q "\"$region\"" "$WRAPPER" 2>/dev/null \
        && pass "BarWrapper registers $region" \
        || fail "BarWrapper never registers $region"
done
grep -q 'Component.onDestruction' "$WRAPPER" 2>/dev/null \
    && grep -q 'unregisterSurface' "$WRAPPER" 2>/dev/null \
    && pass "BarWrapper unregisters its regions" \
    || fail "BarWrapper never unregisters"

grep -q 'regionHosts' "$BAR" 2>/dev/null \
    && pass "Bar exposes regionHosts" \
    || fail "Bar has no regionHosts"

grep -q 'LayoutEditor.active' "$SHELL" 2>/dev/null \
    && pass "shell.qml forces LayoutEditor to exist" \
    || fail "shell.qml never references LayoutEditor"
grep -q 'LayoutEditor.active' "$CONTENT" 2>/dev/null \
    && pass "ContentWindow binds the editor state" \
    || fail "ContentWindow does not bind LayoutEditor.active"

SPIKE_REFS=$(grep -rn 'LayoutSpike' "$REPO_DIR/shell" "$REPO_DIR/tests" --include='*.qml' --include='*.js' --include='*.sh' 2>/dev/null | grep -v '/upstream/' | grep -v 'layout_editor_test.sh' | wc -l)
[[ "$SPIKE_REFS" -eq 0 ]] \
    && pass "no LayoutSpike references remain" \
    || fail "$SPIKE_REFS LayoutSpike reference(s) remain"

grep -q 'arranging: LayoutEditor.active && LayoutEditor.screenName === screen?.name' "$CONTENT" 2>/dev/null \
    && pass "only the edited screen is in arrange mode" \
    || fail "arrange mode is not limited to the edited screen"
grep -q 'arranging ? WlrLayer.Overlay' "$CONTENT" 2>/dev/null \
    && pass "ContentWindow forces the Overlay layer while editing" \
    || fail "layer override missing"
grep -q 'mask: arranging ? fullScreenRegion' "$CONTENT" 2>/dev/null \
    && pass "ContentWindow masks the full screen while editing" \
    || fail "full-screen mask override missing"
grep -q 'hasFullscreen ? emptyRegion : regions' "$CONTENT" 2>/dev/null \
    && pass "the normal mask expression is intact" \
    || fail "the normal mask expression was lost"
grep -q '#08ffffff' "$CONTENT" 2>/dev/null \
    && fail "the spike tint is still in ContentWindow" \
    || pass "the spike tint is gone"

grep -q '^import qs.modules.surfaces' "$INTERACTIONS" 2>/dev/null \
    && pass "Interactions imports the surfaces module" \
    || fail "Interactions does not import qs.modules.surfaces"
GUARDS=$(grep -c 'if (LayoutEditor.active)' "$INTERACTIONS" 2>/dev/null || true)
[[ "$GUARDS" -ge 3 ]] \
    && pass "Interactions no-ops hover/wheel while editing ($GUARDS guards)" \
    || fail "expected 3 editing guards in Interactions, found $GUARDS"
grep -A1 'function checkPopout' "$BAR" 2>/dev/null | grep -q 'if (LayoutEditor.active) return;' \
    && pass "Bar.checkPopout is a no-op while editing" \
    || fail "checkPopout does not guard LayoutEditor.active"

# ── Task 7: slots, panels and windows register their targets ────────────────
SLOT="$REPO_DIR/shell/modules/surfaces/FrameSlot.qml"
PANEL="$REPO_DIR/shell/modules/surfaces/PanelSurface.qml"
WINDOW="$REPO_DIR/shell/modules/surfaces/WindowSurface.qml"

grep -q 'LayoutEditor.registerSurface("attached:" + root.surface.id' "$SLOT" 2>/dev/null \
    && pass "FrameSlot registers an attached panel target" \
    || fail "FrameSlot does not register with LayoutEditor"
grep -q 'LayoutEditor.unregisterSurface("attached:" + root.surface.id' "$SLOT" 2>/dev/null \
    && pass "FrameSlot unregisters on destruction" \
    || fail "FrameSlot never unregisters"
grep -q 'kind: "panel"' "$SLOT" 2>/dev/null \
    && pass "FrameSlot targets are panel kind" \
    || fail "FrameSlot target kind is not panel"

grep -q 'LayoutEditor.registerSurface' "$PANEL" 2>/dev/null \
    && pass "PanelSurface registers with LayoutEditor" \
    || fail "PanelSurface does not register"
grep -q 'LayoutEditor.unregisterSurface' "$PANEL" 2>/dev/null \
    && pass "PanelSurface unregisters on destruction" \
    || fail "PanelSurface never unregisters"
grep -q 'oy = panel.screen.height - bottom - panel.height' "$PANEL" 2>/dev/null \
    && pass "PanelSurface places bottom panels inside the reserved border" \
    || fail "PanelSurface has no bottom origin"
grep -q 'ox = panel.screen.width - right - panel.width' "$PANEL" 2>/dev/null \
    && pass "PanelSurface places right panels inside the reserved border" \
    || fail "PanelSurface has no right origin"

grep -q 'LayoutEditor.registerWindow(win.surface.id' "$WINDOW" 2>/dev/null \
    && pass "WindowSurface registers a window target" \
    || fail "WindowSurface does not registerWindow"
grep -q 'LayoutEditor.unregisterWindow(win.surface.id' "$WINDOW" 2>/dev/null \
    && pass "WindowSurface unregisters on destruction" \
    || fail "WindowSurface never unregisters"

grep -q '"hyprctl"' "$EDITOR" 2>/dev/null && grep -q '"clients"' "$EDITOR" 2>/dev/null \
    && grep -q '"-j"' "$EDITOR" 2>/dev/null \
    && pass "LayoutEditor polls hyprctl clients -j" \
    || fail "no hyprctl clients polling"
grep -q 'focusHistoryID' "$EDITOR" 2>/dev/null \
    && pass "window targets carry focusHistoryID" \
    || fail "window targets have no focusHistoryID"

# ── Task 8: drop glue, messages and IPC ────────────────────────────────────
LAYOUT="$REPO_DIR/shell/modules/surfaces/SurfaceLayout.qml"

grep -q 'import "LayoutDrop.js" as LayoutDrop' "$EDITOR" 2>/dev/null \
    && pass "LayoutEditor imports the drop resolver" \
    || fail "LayoutEditor does not import LayoutDrop.js"
grep -q 'function applyAction(' "$EDITOR" 2>/dev/null \
    && pass "applyAction exists" \
    || fail "no applyAction()"
for mutator in removeWidget moveWidget addWidget insertWidget takeWidget; do
    grep -q "LayoutSchema.$mutator" "$EDITOR" 2>/dev/null \
        && pass "applyAction maps to $mutator" \
        || fail "applyAction never calls $mutator"
done
grep -q 'showMessage(SurfaceLayout.lastError)' "$EDITOR" 2>/dev/null \
    && pass "a refused commit surfaces SurfaceLayout.lastError" \
    || fail "no inline error on refusal"
grep -q 'function dropToken(' "$EDITOR" 2>/dev/null \
    && grep -q '"no-target"' "$EDITOR" 2>/dev/null \
    && pass "dropToken refuses with no-target when inactive" \
    || fail "dropToken has no inactive refusal"
grep -q 'function findInstance(' "$EDITOR" 2>/dev/null \
    && pass "findInstance resolves a token to a ref" \
    || fail "no findInstance()"
grep -q 'LayoutDrop.resolveDrop' "$EDITOR" 2>/dev/null \
    && pass "dropToken uses the pure resolver" \
    || fail "dropToken does not call LayoutDrop.resolveDrop"
for verb in beginDrag updateDrag endDrag cancelDrag; do
    grep -q "function $verb(" "$EDITOR" 2>/dev/null \
        && pass "drag API has $verb" \
        || fail "drag API missing $verb"
done

for verb in 'move(fromSurface: string, fromRegion: string, instance: string, toSurface: string, toRegion: string, index: int)' \
            'add(type: string, surface: string, region: string, index: int)' \
            'drop(token: string, x: real, y: real)'; do
    grep -q "function $verb" "$LAYOUT" 2>/dev/null \
        && pass "IPC has ${verb%%(*}" \
        || fail "IPC missing ${verb%%(*}"
done
grep -q 'kind: "move"' "$LAYOUT" 2>/dev/null && grep -q 'kind: "add"' "$LAYOUT" 2>/dev/null \
    && pass "move/add build action objects" \
    || fail "move/add do not build actions"
MOVE_CALLS=$(grep -c 'LayoutEditor.applyAction' "$LAYOUT" 2>/dev/null || true)
[[ "$MOVE_CALLS" -ge 2 ]] \
    && pass "move/add call applyAction ($MOVE_CALLS call sites)" \
    || fail "move/add bypass applyAction"
grep -q 'LayoutEditor.dropToken' "$LAYOUT" 2>/dev/null \
    && pass "drop delegates to LayoutEditor.dropToken" \
    || fail "drop does not call LayoutEditor.dropToken"

# ── Task 9: editor canvas ───────────────────────────────────────────────────
CANVAS="$REPO_DIR/shell/modules/surfaces/LayoutEditorCanvas.qml"

[[ -f "$CANVAS" ]] \
    && pass "LayoutEditorCanvas.qml exists" \
    || fail "missing $CANVAS"
BAR_LINE=$(grep -n 'id: sidebarIndicator' "$INTERACTIONS" 2>/dev/null | head -1 | cut -d: -f1)
CANVAS_LINE=$(grep -n 'LayoutEditorCanvas {' "$INTERACTIONS" 2>/dev/null | head -1 | cut -d: -f1)
[[ -n "$BAR_LINE" && -n "$CANVAS_LINE" && "$CANVAS_LINE" -gt "$BAR_LINE" ]] \
    && pass "Interactions hosts the canvas as its last child" \
    || fail "LayoutEditorCanvas is not the last child of Interactions"
grep -qE '^    z: [1-9][0-9]*' "$CANVAS" 2>/dev/null \
    && pass "the canvas stacks above the instance-site bar" \
    || fail "the canvas has no positive z, so the bar paints over it"
grep -q 'Repeater {' "$CANVAS" 2>/dev/null \
    && grep -q 'ScriptModel {' "$CANVAS" 2>/dev/null \
    && grep -q 'values: LayoutEditor.targets' "$CANVAS" 2>/dev/null \
    && pass "the canvas repeats over LayoutEditor.targets" \
    || fail "the canvas does not model LayoutEditor.targets"
grep -q 'LayoutEditor.paletteRect' "$CANVAS" 2>/dev/null \
    && grep -q 'LayoutEditor.trashRect' "$CANVAS" 2>/dev/null \
    && pass "palette and trash read the editor geometry" \
    || fail "palette/trash do not read LayoutEditor geometry"
grep -qE '\* *0\.6' "$CANVAS" 2>/dev/null \
    && fail "the canvas hardcodes the palette width ratio" \
    || pass "no hardcoded palette width ratio"
grep -qE '\b56\b' "$CANVAS" 2>/dev/null \
    && fail "the canvas hardcodes the trash size" \
    || pass "no hardcoded trash size"
grep -q 'Keys.onEscapePressed' "$CANVAS" 2>/dev/null \
    && pass "Escape is handled" \
    || fail "no Escape handler"
grep -q 'Qt.Key_Z' "$CANVAS" 2>/dev/null \
    && grep -q 'Qt.ControlModifier' "$CANVAS" 2>/dev/null \
    && grep -q 'Qt.ShiftModifier' "$CANVAS" 2>/dev/null \
    && pass "Ctrl+Z / Ctrl+Shift+Z are handled" \
    || fail "no undo/redo key handling"
ESCAPE_BLOCK=$(awk '/Keys.onEscapePressed/,/accepted: true/' "$CANVAS" 2>/dev/null)
CANCEL_LINE=$(grep -n 'LayoutEditor.cancelDrag()' <<<"$ESCAPE_BLOCK" | head -1 | cut -d: -f1)
LEAVE_LINE=$(grep -n 'LayoutEditor.leave()' <<<"$ESCAPE_BLOCK" | head -1 | cut -d: -f1)
[[ -n "$CANCEL_LINE" && -n "$LEAVE_LINE" && "$CANCEL_LINE" -lt "$LEAVE_LINE" ]] \
    && pass "Escape cancels the drag before leaving" \
    || fail "Escape does not cancel the drag before leaving"
grep -q 'LayoutEditor.paletteWidgets' "$CANVAS" 2>/dev/null \
    && pass "the palette lists LayoutEditor.paletteWidgets" \
    || fail "the palette does not use paletteWidgets"
grep -q '"group"' "$CANVAS" 2>/dev/null \
    && fail "the palette branches on the group id" \
    || pass "the palette never branches on the group id"
for verb in beginDrag updateDrag endDrag cancelDrag; do
    grep -q "LayoutEditor.$verb(" "$CANVAS" 2>/dev/null \
        && pass "the canvas drives $verb" \
        || fail "the canvas never calls $verb"
done
grep -q 'readonly property var dragSlot' "$EDITOR" 2>/dev/null \
    && pass "LayoutEditor exposes the resolved drop slot" \
    || fail "LayoutEditor has no dragSlot"
grep -q 'LayoutEditor.dragSlot' "$CANVAS" 2>/dev/null \
    && pass "the canvas rings the live placement" \
    || fail "the canvas ignores dragSlot"

# Live reflow: the dock renders the drag's preview, the editor owns it, and the
# commit still happens once, from the committed layout.
LAYOUT_SURFACES="$REPO_DIR/shell/modules/surfaces/SurfaceLayout.qml"
grep -q 'property string preview' "$LAYOUT_SURFACES" 2>/dev/null \
    && pass "SurfaceLayout carries a drag preview" \
    || fail "SurfaceLayout has no preview"
grep -q 'displayLayout' "$LAYOUT_SURFACES" 2>/dev/null \
    && pass "SurfaceLayout derives the display layout from the preview" \
    || fail "SurfaceLayout ignores the preview"
ITEMS_FOR=$(awk '/function itemsFor/,/^    }/' "$LAYOUT_SURFACES" 2>/dev/null)
grep -q 'displayLayout' <<<"$ITEMS_FOR" \
    && pass "itemsFor renders the preview" \
    || fail "itemsFor still renders the committed layout"
grep -q 'property string dragBaseline' "$EDITOR" 2>/dev/null \
    && pass "the editor freezes the drag baseline" \
    || fail "the editor has no drag baseline"
grep -q 'property var dragTargets' "$EDITOR" 2>/dev/null \
    && pass "the editor freezes the drag targets" \
    || fail "the editor has no frozen drag targets"
grep -q 'function previewFor' "$EDITOR" 2>/dev/null \
    && grep -q 'function updatePreview' "$EDITOR" 2>/dev/null \
    && pass "the editor builds and publishes the preview" \
    || fail "the editor does not publish a preview"
BEGIN_BLOCK=$(awk '/function beginDrag/,/^    }/' "$EDITOR" 2>/dev/null)
grep -q 'dragBaseline = ' <<<"$BEGIN_BLOCK" \
    && grep -q 'dragTargets = ' <<<"$BEGIN_BLOCK" \
    && grep -q 'updatePreview()' <<<"$BEGIN_BLOCK" \
    && pass "starting a drag captures the baseline and previews it" \
    || fail "beginDrag does not freeze or preview"
CANCEL_BLOCK=$(awk '/function cancelDrag/,/^    }/' "$EDITOR" 2>/dev/null)
grep -q 'SurfaceLayout.preview = ""' <<<"$CANCEL_BLOCK" \
    && pass "cancelling the drag drops the preview" \
    || fail "cancelDrag leaves the preview published"
END_BLOCK=$(awk '/function endDrag/,/^    }/' "$EDITOR" 2>/dev/null)
CANCEL_LINE=$(grep -n 'root.cancelDrag()' <<<"$END_BLOCK" | head -1 | cut -d: -f1)
APPLY_LINE=$(grep -n 'root.applyAction' <<<"$END_BLOCK" | head -1 | cut -d: -f1)
[[ -n "$CANCEL_LINE" && -n "$APPLY_LINE" && "$CANCEL_LINE" -lt "$APPLY_LINE" ]] \
    && pass "the drop clears the preview before the single commit" \
    || fail "endDrag commits before clearing the preview"
grep -q 'SurfaceLayout.preview = ""' "$EDITOR" 2>/dev/null \
    && pass "the editor clears the preview" \
    || fail "nothing clears SurfaceLayout.preview"
grep -q 'property bool dragMoved' "$EDITOR" 2>/dev/null \
    && grep -q 'root.dragMoved' "$EDITOR" 2>/dev/null \
    && pass "a click is not a drag" \
    || fail "the editor has no click threshold"
grep -q 'Flow {' "$CANVAS" 2>/dev/null \
    && grep -q 'LayoutEditor.paletteChipWidth' "$CANVAS" 2>/dev/null \
    && grep -q 'LayoutEditor.paletteChipHeight' "$CANVAS" 2>/dev/null \
    && pass "the palette wraps into a grid of every widget" \
    || fail "the palette can strand chips outside a clipped strip"
grep -q 'readonly property int paletteRows' "$EDITOR" 2>/dev/null \
    && grep -q 'paletteRows \* paletteChipHeight' "$EDITOR" 2>/dev/null \
    && pass "the palette card grows with its rows" \
    || fail "the palette card height ignores its rows"
grep -qE '\b92\b' "$CANVAS" 2>/dev/null \
    && fail "the canvas hardcodes the chip width" \
    || pass "the chip size lives in the editor"
grep -q 'function grabRect' "$CANVAS" 2>/dev/null \
    && grep -q 'readonly property int minGrab' "$CANVAS" 2>/dev/null \
    && grep -q 'LayoutDrop.itemAt' "$CANVAS" 2>/dev/null \
    && grep -q 'function grabRect' "$REPO_DIR/shell/modules/surfaces/LayoutDrop.js" 2>/dev/null \
    && pass "tiny helpers have a grabbable box" \
    || fail "a zero-size spacer can never be grabbed"
grep -q 'readonly property var box: root.grabRect(modelData)' "$CANVAS" 2>/dev/null \
    && pass "the drawn box is the grab box" \
    || fail "the outline and the hit area disagree"
grep -q 'function dockRectFor' "$EDITOR" 2>/dev/null \
    && grep -q 'dock:' "$EDITOR" 2>/dev/null \
    && pass "the editor owns the dock strip for gap drops" \
    || fail "gap drops still fall through to the screen edge"
grep -q 'function nearestTarget' "$REPO_DIR/shell/modules/surfaces/LayoutDrop.js" 2>/dev/null \
    && pass "drop resolution snaps to the nearest region" \
    || fail "drop resolution has no nearest region"

# ── Task 10: entry points ───────────────────────────────────────────────────
SHORTCUTS="$REPO_DIR/shell/modules/Shortcuts.qml"
ARRANGE_PAGE="$REPO_DIR/shell/modules/nexus/pages/panels/TaskbarPanel.qml"
FACTORY="$REPO_DIR/shell/modules/nexus/WindowFactory.qml"
KEYBINDS="$REPO_DIR/hyprland/.config/hypr/hyprland/keybinds.lua"

grep -q 'name: "arrange"' "$SHORTCUTS" 2>/dev/null \
    && pass "the arrange shortcut is registered" \
    || fail "no CustomShortcut registers arrange"
grep -q 'LayoutEditor.toggle()' "$SHORTCUTS" 2>/dev/null \
    && pass "the arrange shortcut toggles the editor" \
    || fail "the arrange shortcut does not toggle the editor"
grep -q 'WindowFactory.closeAll()' "$SHORTCUTS" 2>/dev/null \
    && pass "entering the editor closes Nexus" \
    || fail "Nexus stays open over the editor"
grep -q 'function closeAll' "$FACTORY" 2>/dev/null \
    && grep -q 'Component.onDestruction: WindowFactory.forget' "${FACTORY%/*}/NexusWindow.qml" 2>/dev/null \
    && pass "WindowFactory tracks and closes its windows" \
    || fail "WindowFactory cannot close all Nexus windows"
places=$(sed -n '/function locate/,/^    }/p' "$REPO_DIR/shell/modules/nexus/NexusState.qml")
missing=""
for place in $(grep -oP '^\s+settings: "\K\w+' "$REPO_DIR/shell/modules/widgets/WidgetRegistry.js"); do
    grep -q "$place: \[" <<<"$places" || grep -q "id: \"$place\"" "$REPO_DIR/shell/modules/nexus/PageRegistry.qml" || missing+=" $place"
done
[[ -z "$missing" ]] \
    && pass "every widget's settings page is a known place" \
    || fail "widgets name unknown settings places:$missing"
grep -q 'visit("arrange".*LayoutEditor.enter' "$ARRANGE_PAGE" 2>/dev/null \
    && pass "Nexus offers an arrange row" \
    || fail "Nexus has no arrange entry"
grep -q 'caelestia:arrange' "$KEYBINDS" 2>/dev/null \
    && pass "SUPER+SHIFT+E dispatches caelestia:arrange" \
    || fail "no keybind dispatches caelestia:arrange"

echo ""
echo "layout_editor_test: $PASS passed, $FAIL failed"
[[ $FAIL -eq 0 ]]
