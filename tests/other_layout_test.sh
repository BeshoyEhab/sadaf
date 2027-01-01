#!/usr/bin/env bash
# Wrapper so the node suite runs from tests/run.sh.
set -euo pipefail
exec node "$(dirname "${BASH_SOURCE[0]}")/other_layout_test.js"
