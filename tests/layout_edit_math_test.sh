#!/usr/bin/env bash
# Wrapper so the node-based layout-editor math suite runs from tests/run.sh.
set -euo pipefail
exec node "$(dirname "${BASH_SOURCE[0]}")/layout_edit_math_test.js"
