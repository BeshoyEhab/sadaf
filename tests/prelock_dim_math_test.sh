#!/usr/bin/env bash
# Wrapper so the node-based pre-lock dim math suite runs from tests/run.sh.
set -euo pipefail
exec node "$(dirname "${BASH_SOURCE[0]}")/prelock_dim_math_test.js"
