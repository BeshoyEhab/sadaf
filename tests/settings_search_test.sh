#!/usr/bin/env bash
# The search in Settings finds rows of closed pages, and its list matches the pages.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")"
python3 -I settings_search_rows.py
node settings_search_test.js

# "Open settings" in a popout must name a page, or a sub-page known to openPlace
N=../shell/modules/nexus bad=""
for place in $(grep -rhoP '^\s+place: "\K\w+' "$N/../bar/popouts" | sort -u); do
    grep -q "id: \"$place\"" "$N/PageRegistry.qml" || grep -qP "^\s+$place: \[" "$N/NexusState.qml" || bad+=" $place"
done
[[ -z "$bad" ]] || { echo "  FAIL popouts open settings pages that do not exist:$bad"; exit 1; }
echo "  PASS every popout opens a page that exists"
