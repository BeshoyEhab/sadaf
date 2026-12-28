#!/usr/bin/env bash
# Windows and files in the launcher: the rules, and the real fd in a scratch home.
set -euo pipefail
exec node "$(dirname "${BASH_SOURCE[0]}")/launcher_found_test.js"
