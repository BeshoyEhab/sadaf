#!/usr/bin/env bash
# Every built plugin library must resolve all of its symbols. A shared library
# links fine with one missing; the shell then fails to start.
DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
if [[ ! -d "$DIR/build/qml/Caelestia" ]]; then
    [[ -n "${QML_LINT_REQUIRED:-}" ]] && { echo "  FAIL the plugin is not built here"; exit 1; }
    echo "  SKIP the plugin is not built here"; exit 0
fi
n=0; FAIL=0
while IFS= read -r lib; do
    n=$((n+1))
    missing=$(ldd -r "$lib" 2>&1 | grep -E 'not found|undefined symbol' | head -n 3)
    [[ -z "$missing" ]] || { echo "  FAIL ${lib#"$DIR"/}: $missing"; FAIL=1; }
done < <(find "$DIR/build/qml" -name '*.so')
[[ "$n" -gt 0 ]] || { echo "  FAIL no libraries found"; exit 1; }
[[ "$FAIL" -eq 0 ]] && echo "  PASS all $n plugin libraries load"
exit "$FAIL"
