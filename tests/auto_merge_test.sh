#!/usr/bin/env bash
# The merge job of ci.yml: waits for every other job, only runs for a push to
# dev, and its git commands move master forward without ever losing a commit.
CI="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/.github/workflows/ci.yml"
FAIL=0
check() { if [[ "$2" == "$3" ]]; then echo "  PASS $1"; else echo "  FAIL $1: got '$2', want '$3'"; FAIL=1; fi; }
jobs="$(sed -n '/^jobs:/,$p' "$CI" | grep -oE '^  [a-z][a-z-]*:' | tr -d ' :' | grep -vx merge | sort | paste -sd' ')"
job="$(sed -n '/^  merge:/,$p' "$CI")"
check "waits for every other job" "$(grep -oP 'needs: \[\K[^]]*' <<<"$job" | tr -d ',' | tr ' ' '\n' | sort | paste -sd' ')" "$jobs"
check "only for a push to dev" "$(grep -c "if: github.event_name == 'push' && github.ref == 'refs/heads/dev'" <<<"$job")" 1
check "only this job may write" "$(grep -c 'contents: write' "$CI")" 1
check "never forces" "$(grep -cE 'push.*(--force|-f |\+)' <<<"$job")" 0

T="$(mktemp -d)"; trap 'rm -rf "$T"' EXIT
sed -n '/^        run: |$/,$p' <<<"$job" | tail -n +2 | sed 's/^ \{10\}//' > "$T/merge.sh"
g() { git -C "$T/work" -c user.name=t -c user.email=t@t "$@" >/dev/null 2>&1; }
git init -q --bare "$T/hub"; git init -q -b master "$T/work"
g remote add origin "$T/hub"; g commit --allow-empty -m one; g push origin master
g checkout -b dev; g commit --allow-empty -m two
run() { OUT="$(cd "$T/work" && GITHUB_SHA="$(git rev-parse HEAD)" bash -e "$T/merge.sh" 2>&1)"; RC=$?; }
master() { git -C "$T/hub" log -1 --format=%s master; }
run; check "moves master to the tested commit" "$RC $(master)" "0 two"
run; check "a second time changes nothing" "$RC $(master)" "0 two"
g checkout -B master origin/master; g commit --allow-empty -m direct; g push origin master
g checkout dev; g commit --allow-empty -m three
run; check "master has something else: stops, keeps it" "$RC $(master) $(grep -c 'Merge master into dev' <<<"$OUT")" "1 direct 1"
exit "$FAIL"
