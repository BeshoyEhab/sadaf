#!/usr/bin/env bash
# TDD RED test: dev/test scripts must be safe under set -euo pipefail.
# - deploy.sh/restart.sh must detect BUILD failures (the `| tail -5; [[ $? ]]`
#   pattern tests tail's exit code, always 0: broken builds deploy silently).
# - restart.sh must not die on unguarded $1 (set -u) and needs strict mode.
# - tests/run.sh must complete ALL suites (the ((PASS++)) + set -e bug kills
#   the runner after the first suite: qml/widget tests never run), and every
#   tests/*_test.sh must be registered there or listed in OPT_IN_SUITES.
# Fails before the fix, passes after.
set -uo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
FAIL=0

echo "═══ script_safety ═══"

for s in deploy.sh restart.sh; do
    if grep -q "set -euo pipefail" "$REPO_DIR/$s"; then
        echo "  PASS $s strict mode"
    else
        echo "  FAIL $s missing 'set -euo pipefail'"
        FAIL=1
    fi
    if grep -q "tail -5" "$REPO_DIR/$s" && grep -q '\$?' "$REPO_DIR/$s"; then
        echo "  FAIL $s tests tail's exit code instead of the build's"
        FAIL=1
    else
        echo "  PASS $s build-failure detection"
    fi
done

if grep -q '"${1:-}"' "$REPO_DIR/restart.sh"; then
    echo "  PASS restart.sh guards \$1"
else
    echo "  FAIL restart.sh uses unguarded \$1 (dies under set -u with no args)"
    FAIL=1
fi

echo "-- run.sh must complete all suites --"
# A copy of the runner over stub suites: running the real one would recurse.
FIXTURE=$(mktemp -d)
trap 'rm -rf "$FIXTURE"' EXIT
mkdir -p "$FIXTURE/tests"
cp "$REPO_DIR/tests/run.sh" "$FIXTURE/tests/run.sh"
mapfile -t SUITES < <(grep -oE '^test_suite(_sandboxed)? +"[^"]+" +"[^"]+"' "$REPO_DIR/tests/run.sh" | awk '{gsub(/"/, "", $3); print $3}')

stub_suites() { # $1 = index of the failing suite, -1 for none
    local i status
    for i in "${!SUITES[@]}"; do
        status=0
        [[ $i -eq $1 ]] && status=1
        printf 'echo "%s" >> "%s/ran"\nexit %s\n' "${SUITES[$i]}" "$FIXTURE" "$status" > "$FIXTURE/${SUITES[$i]}"
    done
    rm -f "$FIXTURE/ran"
}

# Failing suite in the middle: passing suites run before and after it.
stub_suites 1
bash "$FIXTURE/tests/run.sh" > "$FIXTURE/out" 2>&1
rc=$?
if [[ ${#SUITES[@]} -ge 3 && "$(cat "$FIXTURE/ran")" == "$(printf '%s\n' "${SUITES[@]}")" ]]; then
    echo "  PASS run.sh continues past passing and failing suites (${#SUITES[@]} run)"
else
    echo "  FAIL run.sh stopped early"
    FAIL=1
fi
if [[ $rc -ne 0 ]] && grep -q "$((${#SUITES[@]} - 1)) passed, 1 failed" "$FIXTURE/out"; then
    echo "  PASS run.sh exits non-zero and counts the failure"
else
    echo "  FAIL run.sh exit status or counts wrong on failure (rc=$rc)"
    FAIL=1
fi

stub_suites -1
if bash "$FIXTURE/tests/run.sh" > "$FIXTURE/out" 2>&1; then
    echo "  PASS run.sh exits 0 when every suite passes"
else
    echo "  FAIL run.sh exits non-zero with no failing suite"
    FAIL=1
fi

echo "-- every test is registered or explicitly opt-in --"
OPT_IN=$(sed -n '/^OPT_IN_SUITES=(/,/^)/p' "$REPO_DIR/tests/run.sh" | awk 'NR > 1 && $1 != ")" {print "tests/" $1}')
missing=0
for path in "$REPO_DIR"/tests/*_test.sh; do
    rel="tests/${path##*/}"
    if ! printf '%s\n' "${SUITES[@]}" "$OPT_IN" | grep -xF "$rel" >/dev/null; then
        echo "  FAIL $rel is not in tests/run.sh (register it or add it to OPT_IN_SUITES)"
        missing=1
        FAIL=1
    fi
done
[[ $missing -eq 0 ]] && echo "  PASS no unregistered tests"

for s in deploy.sh restart.sh tests/run.sh tests/script_safety_test.sh; do
    if bash -n "$REPO_DIR/$s"; then
        echo "  PASS $s syntax"
    else
        echo "  FAIL $s syntax"
        FAIL=1
    fi
done

if grep -q '^exec .*/shell/scripts/start_shell.sh" --restart$' "$REPO_DIR/restart.sh"; then
    echo "  PASS restart.sh leaves stopping and starting to start_shell.sh"
else
    echo "  FAIL restart.sh does not use start_shell.sh (a broken update would not be undone)"
    FAIL=1
fi

echo "-- killall must not abort the script under set -e --"
for s in deploy.sh; do
    if grep -qE '^killall qs.*\|\|[[:space:]]*true' "$REPO_DIR/$s"; then
        echo "  PASS $s killall guarded"
    else
        echo "  FAIL $s killall unguarded (set -e aborts before launch)"
        FAIL=1
    fi
done

if [[ $FAIL -ne 0 ]]; then
    echo "RESULT: FAIL (red - script safety bugs present)"
    exit 1
fi
echo "RESULT: PASS (green)"
