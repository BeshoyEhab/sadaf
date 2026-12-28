#!/usr/bin/env bash
# TDD RED test: h:mm:ss clock formatting must go through Strings.clockDuration(s).
# Duplicated in dashboard/media/Details.qml (lengthStr) and utilities/cards/Record.qml
# (inline block). Battery's words-format ("2 hours, 5 mins") is a different format
# with a single site: intentionally not covered. upstream/ mirror excluded by policy.
# Fails before the fix, passes after.
set -uo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
FAIL=0

echo "═══ qml_duration_helper ═══"

if grep -q "function clockDuration(" "$REPO_DIR/shell/utils/Strings.qml"; then
    echo "  PASS Strings.qml defines clockDuration()"
else
    echo "  FAIL Strings.qml has no clockDuration() helper"
    FAIL=1
fi

# Hand-rolled duration formatting = a file that both splits seconds into
# minutes/hours (/ 60, % 60, / 3600, % 3600) and zero-pads by hand. Padding
# alone is fine: clock faces pad wall-clock digits (Time.qml, CookieClock.qml).
SPLIT='[/%][[:space:]]*(60|3600)([^0-9.]|$)'
PAD="padStart\(2,|<[[:space:]]*10[[:space:]]*\?[[:space:]]*[\"']0"
DUPES=""
while IFS= read -r -d '' f; do
    if grep -qE "$SPLIT" "$f" && grep -qE "$PAD" "$f"; then
        DUPES+="${f#"$REPO_DIR"/}"$'\n'
    fi
done < <(find "$REPO_DIR/shell" -name upstream -prune -o \( -name '*.qml' -o -name '*.js' \) ! -path "$REPO_DIR/shell/utils/Strings.qml" -print0)
if [[ -z "$DUPES" ]]; then
    echo "  PASS no hand-rolled duration formatting outside Strings.qml"
else
    echo "  FAIL hand-rolled duration formatting remains:"
    printf '%s' "$DUPES" | head -10
    FAIL=1
fi

if grep -q "function lengthStr(" "$REPO_DIR/shell/modules/dashboard/media/Details.qml"; then
    echo "  FAIL Details.qml still carries local lengthStr()"
    FAIL=1
else
    echo "  PASS Details.qml uses the shared helper"
fi

if [[ $FAIL -ne 0 ]]; then
    echo "RESULT: FAIL (red - duplication present)"
    exit 1
fi
echo "RESULT: PASS (green)"
