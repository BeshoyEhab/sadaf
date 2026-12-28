#!/usr/bin/env bash
# The settings app is read when it first opens, not at every start of the shell.
M="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/shell/modules"; FAIL=0
check() { if [[ -z "$2" ]]; then echo "  PASS $1"; else echo "  FAIL $1:"; echo "$2"; FAIL=1; fi; }
check "nobody outside names the settings window as a type" \
    "$(grep -rnE '^\s*(Nexus|NexusWindow|NexusPopout|PageCompRegistry) \{' "$M" --include=*.qml | grep -v "^$M/nexus/")"
check "nor the window opener" "$(grep -nE '^\s*(Nexus|NexusWindow|NexusPopout) \{' "$M/nexus/WindowFactory.qml")"
check "no singleton brings the pages in" \
    "$(grep -rl '^pragma Singleton' "$M/nexus" --include=*.qml | xargs grep -n 'import qs.modules.nexus.pages')"
exit "$FAIL"
