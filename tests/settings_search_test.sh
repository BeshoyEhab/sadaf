#!/usr/bin/env bash
# The search in Settings finds rows of closed pages, and its list matches the pages.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")"
python3 -I settings_search_rows.py
exec node settings_search_test.js
