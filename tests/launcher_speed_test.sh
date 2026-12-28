#!/usr/bin/env bash
# Wrapper so the node-based launcher speed suite runs from tests/run.sh.
set -euo pipefail
exec node "$(dirname "${BASH_SOURCE[0]}")/launcher_speed_test.js"
