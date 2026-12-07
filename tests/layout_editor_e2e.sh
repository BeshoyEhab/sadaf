#!/usr/bin/env bash
# Opt-in end-to-end check for the layout editor's drop glue and IPC verbs.
#
# Drives the live shell through IPC (no pointer): enters the editor, drops a
# widget inside the dock, proves refusals do not push history, removes a widget
# through the trash, and checks that leaving the editor clears the targets.
#
#   LAYOUT_E2E=1 bash tests/layout_editor_e2e.sh
#
# It edits ~/.config/caelestia/shell.json, so it backs the file up first and
# restores it on exit (the config watcher reloads it). It is not part of
# tests/run.sh because it needs a running Hyprland session.
set -euo pipefail

if [[ "${LAYOUT_E2E:-0}" != "1" ]]; then
    echo "skipped (set LAYOUT_E2E=1 to run)"
    exit 0
fi

PASS=0
FAIL=0

pass() { echo -e "  \033[0;32mPASS\033[0m $1"; PASS=$((PASS + 1)); }
fail() { echo -e "  \033[0;31mFAIL\033[0m $1"; FAIL=$((FAIL + 1)); }

ipc() { qs -c caelestia ipc call layout "$@"; }

CONFIG="${XDG_CONFIG_HOME:-$HOME/.config}/caelestia/shell.json"
BACKUP="$(mktemp)"
cp "$CONFIG" "$BACKUP"

cleanup() {
    ipc edit off >/dev/null 2>&1 || true
    cp "$BACKUP" "$CONFIG"
    sleep 1
    ipc edit off >/dev/null 2>&1 || true
    rm -f "$BACKUP"
}
trap cleanup EXIT

# ── preconditions ────────────────────────────────────────────────────────────
if ! qs -c caelestia ipc call layout editState >/dev/null 2>&1; then
    echo "refusing to run: the caelestia shell is not answering IPC"
    exit 1
fi
ipc edit off >/dev/null
sleep 0.5

# ── enter ────────────────────────────────────────────────────────────────────
ipc edit on >/dev/null
sleep 1
STATE=$(ipc editState)
if [[ "$(jq -r '.active' <<<"$STATE")" == "true" ]]; then
    pass "edit on enters the editor"
else
    fail "edit on did not enter: $STATE"
fi
if hyprctl layers -j | jq -e '[.[] | .levels | has("3")] | any' >/dev/null; then
    pass "the dock is on the Overlay layer while editing"
else
    fail "no layer-3 surface while editing"
fi

TARGETS=$(ipc targets)
COUNT=$(jq 'length' <<<"$TARGETS")
ITEMS=$(jq '[.[].items[]] | length' <<<"$TARGETS")
if [[ "$COUNT" -eq 3 ]]; then
    pass "three frame targets (start/center/end)"
else
    fail "expected 3 frame targets, got $COUNT: $TARGETS"
fi
if [[ "$ITEMS" -eq 7 ]]; then
    pass "seven widget rects across the dock"
else
    fail "expected 7 widget rects, got $ITEMS"
fi
if jq -e 'all(.[] | .items[]; .x >= 0 and .y >= 0)' <<<"$TARGETS" >/dev/null; then
    pass "every widget rect has screen coordinates"
else
    fail "a widget rect is at a negative coordinate"
fi

# ── drop inside the dock ─────────────────────────────────────────────────────
ORIGINAL=$(ipc list)
if jq -e '(.surfaces[] | select(.kind=="frame") | .regions.end | map(.type)) == ["tray","clock","statusIcons","power"]' <<<"$ORIGINAL" >/dev/null; then
    pass "precondition: clock is in the dock's end region"
else
    fail "precondition failed: clock is not in end: $ORIGINAL"
fi

TRAY=$(jq -c '[.[] | select(.region=="end")][0].items[] | select(.type=="tray")' <<<"$TARGETS")
DROP_X=$(jq -r '.x + .w / 2 | floor' <<<"$TRAY")
DROP_Y=$(jq -r '.y + .h / 2 - 10 | floor' <<<"$TRAY")
RESULT=$(ipc drop clock "$DROP_X" "$DROP_Y")
if [[ "$RESULT" == "ok" ]]; then
    pass "drop clock returns ok"
else
    fail "drop clock returned '$RESULT'"
fi
sleep 0.5
MOVED=$(ipc list)
if jq -e '(.surfaces[] | select(.kind=="frame") | .regions.end | map(.type))[0] == "clock"' <<<"$MOVED" >/dev/null; then
    pass "the drop moved clock to the front of end"
else
    fail "clock did not move: $(jq -c '.surfaces[] | select(.kind=="frame") | .regions.end | map(.type)' <<<"$MOVED")"
fi

# ── a refusal must not consume a history step ────────────────────────────────
if [[ "$(ipc add activeWindow shell center 0)" == "refused" ]]; then
    pass "adding a second activeWindow is refused"
else
    fail "duplicate activeWindow was accepted"
fi
ipc undo >/dev/null
sleep 0.5
if [[ "$(ipc list)" == "$ORIGINAL" ]]; then
    pass "undo after a refusal reverts the real edit (no history step consumed)"
else
    fail "undo after a refusal did not restore the original layout"
fi
ipc redo >/dev/null
sleep 0.5
if [[ "$(ipc list)" == "$MOVED" ]]; then
    pass "redo re-applies the drop (history survived the refusal)"
else
    fail "redo did not re-apply the drop"
fi
ipc undo >/dev/null
sleep 0.5

# ── add and remove through the trash ─────────────────────────────────────────
if [[ "$(ipc add separator shell end 99)" == "ok" ]]; then
    pass "add separator appends to end"
else
    fail "add separator was refused"
fi
sleep 0.5
if jq -e '(.surfaces[] | select(.kind=="frame") | .regions.end | map(.type)) | index("separator") != null' <<<"$(ipc list)" >/dev/null; then
    pass "separator is in the layout"
else
    fail "separator was not added"
fi

TRASH_X=$(ipc editState | jq -r '.trash.x + .trash.w / 2 | floor')
TRASH_Y=$(ipc editState | jq -r '.trash.y + .trash.h / 2 | floor')
if [[ "$(ipc drop separator "$TRASH_X" "$TRASH_Y")" == "removed" ]]; then
    pass "dropping a widget on the trash removes it"
else
    fail "trash drop did not report removed"
fi
sleep 0.5
if jq -e '(.surfaces[] | select(.kind=="frame") | .regions.end | map(.type)) | index("separator") == null' <<<"$(ipc list)" >/dev/null; then
    pass "the removed separator is gone"
else
    fail "the separator survived the trash drop"
fi

# ── leave ────────────────────────────────────────────────────────────────────
ipc edit off >/dev/null
sleep 0.5
STATE=$(ipc editState)
if [[ "$(jq -r '.active' <<<"$STATE")" == "false" ]]; then
    pass "edit off leaves the editor"
else
    fail "edit off left the editor active: $STATE"
fi
if [[ "$(ipc targets)" == "[]" ]]; then
    pass "targets are cleared while the editor is closed"
else
    fail "targets survived edit off: $(ipc targets)"
fi
if [[ "$(ipc drop clock "$DROP_X" "$DROP_Y")" == "no-target" ]]; then
    pass "drop answers no-target while the editor is closed"
else
    fail "drop did not answer no-target with the editor closed"
fi

ipc edit on >/dev/null
ipc edit off >/dev/null
sleep 0.5
if [[ "$(ipc editState | jq -r '.active')" == "false" ]]; then
    pass "edit on/off is idempotent"
else
    fail "the editor stayed active after an on/off round-trip"
fi

# ── restore and verify ───────────────────────────────────────────────────────
ipc edit off >/dev/null 2>&1 || true
cp "$BACKUP" "$CONFIG"
sleep 1.5
if cmp -s "$BACKUP" "$CONFIG"; then
    pass "shell.json restored byte-for-byte"
else
    fail "shell.json differs after restore"
fi

echo ""
echo "layout editor e2e: $PASS passed, $FAIL failed"
[[ $FAIL -eq 0 ]]
