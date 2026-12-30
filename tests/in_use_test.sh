#!/usr/bin/env bash
set -euo pipefail
exec node "$(dirname "$0")/in_use_test.js"
