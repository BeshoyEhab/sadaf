#!/usr/bin/env bash
# Manual acceptance gate for Task 1 (layout-editor spike). NOT registered in
# tests/run.sh: it drives the live shell, takes a screenshot and needs a
# running Hyprland session. Run it by hand:
#
#   bash tests/layout_spike.sh
#
# It exits non-zero on any of checks 1-4; the pointer check (5) is opt-in and
# is not attempted here.
set -uo pipefail

Q="qs -c caelestia"
SHELL_JSON="$HOME/.config/caelestia/shell.json"
BACKUP="/tmp/opencode/layout-spike-shell.json"
FAIL=0
pass() { echo "  PASS $1"; }
fail() { echo "  FAIL $1"; FAIL=1; }

mkdir -p /tmp/opencode
cp "$SHELL_JSON" "$BACKUP" 2>/dev/null || true

cleanup() {
    $Q ipc call layout spikeEdit off >/dev/null 2>&1 || true
    if [[ -f "$BACKUP" ]]; then
        cp "$BACKUP" "$SHELL_JSON"
        rm -f "$BACKUP"
    fi
}
trap cleanup EXIT

echo "═══ layout spike ═══"

MON=$(hyprctl monitors -j | jq -r '.[] | select(.focused) | .name')
drawers_layer() {
    hyprctl layers -j | jq -r --arg mon "$MON" '.[$mon].levels | to_entries[] | .key as $l | .value[] | select(.namespace=="caelestia-drawers") | "\($l) \(.w)x\(.h)"'
}

# 1. Overlay layer + full-screen geometry while editing.
$Q ipc call layout spikeEdit on
sleep 1
DRAWERS=$(drawers_layer)
echo "  drawers layer while editing: $DRAWERS"
case "$DRAWERS" in
    3\ 1920x1200) pass "check 1: drawers is Overlay and full-screen" ;;
    3*) pass "check 1: drawers is Overlay ($DRAWERS)" ;;
    *) fail "check 1: expected level 3, got '$DRAWERS'" ;;
esac

grim /tmp/opencode/spike-edit.png 2>/dev/null && pass "check 1b: screenshot /tmp/opencode/spike-edit.png" || fail "check 1b: grim failed"

# 2. Seven dock widgets with rects inside the bar strip.
TARGETS=$($Q ipc call layout spikeTargets)
echo "$TARGETS" | jq -r '.[] | "  \(.region): \(.w)x\(.h) @ \(.x),\(.y) [\(.items|length) items]"'
COUNT=$(echo "$TARGETS" | jq '[.[].items[]] | length')
[[ "$COUNT" -eq 7 ]] && pass "check 2: 7 dock widgets" || fail "check 2: expected 7 widgets, got $COUNT"
BAD=$(echo "$TARGETS" | jq '[.[].items[] | select(.w <= 0 or .h <= 0 or .x < 0 or .x > 40)] | length')
[[ "$BAD" -eq 0 ]] && pass "check 2b: every rect positive and inside the left bar strip" || fail "check 2b: $BAD rect(s) outside the bar strip"
echo "$TARGETS" | jq -r '.[].items[] | "  \(.type) @ \(.x),\(.y) \(.w)x\(.h)"'

# 3. One drop moves the clock to the start region; undo restores it.
DROP=$($Q ipc call layout spikeDrop 4 60)
[[ "$DROP" == "ok" ]] && pass "check 3: spikeDrop ok" || fail "check 3: spikeDrop returned '$DROP'"
START0=$($Q ipc call layout list | jq -r '.surfaces[0].regions.start[0].type')
[[ "$START0" == "clock" ]] && pass "check 3b: clock is now start[0]" || fail "check 3b: start[0] is '$START0'"
UNDO=$($Q ipc call layout spikeUndo)
[[ "$UNDO" == "ok" ]] && pass "check 3c: spikeUndo ok" || fail "check 3c: spikeUndo returned '$UNDO'"
END=$($Q ipc call layout list | jq -r '[.surfaces[0].regions.end[].type] | join(",")')
[[ "$END" == "tray,clock,statusIcons,power" ]] && pass "check 3d: end order restored" || fail "check 3d: end order is '$END'"
START=$($Q ipc call layout list | jq -r '[.surfaces[0].regions.start[].type] | join(",")')
[[ "$START" == "logo,workspaces" ]] && pass "check 3e: start order restored" || fail "check 3e: start order is '$START'"

# 4. Layer back to Top; the popover broker still works.
$Q ipc call layout spikeEdit off
sleep 1
AFTER=$(drawers_layer)
[[ "$AFTER" == 2* ]] && pass "check 4: drawers back to Top ($AFTER)" || fail "check 4: drawers layer is '$AFTER'"
$Q ipc call layout popover battery >/dev/null
STATE=$($Q ipc call layout popoverState)
[[ "$STATE" == open:battery@* ]] && pass "check 4b: popover broker opens ($STATE)" || fail "check 4b: popoverState is '$STATE'"
$Q ipc call layout popover ""

echo
echo "  Layer/mask pointer check (5) is opt-in: ask the user before clicking."
if [[ "$FAIL" -eq 0 ]]; then
    echo "layout spike: all non-interactive checks passed"
else
    echo "layout spike: FAILED"
fi
exit "$FAIL"
