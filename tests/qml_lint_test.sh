#!/usr/bin/env bash
# Runs tests/qml_lint.py on the shell, after proving that it catches the
# mistakes it exists for. Needs the built plugin and Quickshell, so it is
# skipped without them; CI sets QML_LINT_REQUIRED=1.
DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PASS=0; FAIL=0
ok()  { echo "  PASS $1"; PASS=$((PASS+1)); }
bad() { echo "  FAIL $1"; FAIL=$((FAIL+1)); }

why=""
[[ -x /usr/lib/qt6/bin/qmllint ]] || why="qmllint is not installed"
[[ -d /usr/lib/qt6/qml/Quickshell ]] || why="Quickshell is not installed"
[[ -d "$DIR/build/qml/Caelestia" ]] || why="the plugin is not built here"
if [[ -z "$why" && -n "$(find "$DIR/shell/plugin/src" -type f -newer "$DIR/build/.ninja_log" -print -quit 2>/dev/null)" ]]; then
    why="the built plugin is older than its source"
fi
if [[ -n "$why" ]]; then
    [[ -n "${QML_LINT_REQUIRED:-}" ]] && { echo "  FAIL $why"; exit 1; }
    echo "  SKIP $why"; exit 0
fi

T="$(mktemp -d)"; trap 'rm -rf "$T"' EXIT
mkdir -p "$T/services" "$T/modules"; : > "$T/known"
printf 'pragma Singleton\nimport Quickshell\nSingleton { property int size: 1 }\n' > "$T/services/Colours.qml"
page() { printf 'import QtQuick\n%s\nItem { %s }\n' "$1" "$2" > "$T/modules/Page.qml"; }
lint() { OUT=$(QML_LINT_SHELL="$T" QML_LINT_KNOWN="$T/known" python3 "$DIR/tests/qml_lint.py" 2>&1); }

page 'import qs.services' 'width: Colours.size'
if lint; then ok "correct file passes"; else bad "correct file passes: $OUT"; fi
page '' 'width: Colours.size'
if ! lint && [[ "$OUT" == *'"Colours" is not defined'* ]]; then ok "missing import qs.services"; else bad "missing import qs.services: $OUT"; fi
page 'import qs.services' 'width: Colours.sizes'
if ! lint && [[ "$OUT" == *'"sizes" not found'* ]]; then ok "unknown property of a service"; else bad "unknown property of a service: $OUT"; fi
page 'import qs.nothere' ''
if ! lint && [[ "$OUT" == *'qs.nothere'* ]]; then ok "unknown module"; else bad "unknown module: $OUT"; fi
page 'import qs.services' 'width: ('
if ! lint && [[ "$OUT" == *'[syntax]'* ]]; then ok "syntax error"; else bad "syntax error: $OUT"; fi
page 'import Caelestia.Config' 'width: GlobalConfig.launcher.noSuchOption'
if ! lint && [[ "$OUT" == *'noSuchOption'* ]]; then ok "unknown config option"; else bad "unknown config option: $OUT"; fi

if OUT=$(python3 "$DIR/tests/qml_lint.py" 2>&1); then ok "the shell has no new problems"; else bad "the shell has new problems"; fi
echo "$OUT"
echo "RESULT: $PASS passed, $FAIL failed"; [[ "$FAIL" -eq 0 ]]
