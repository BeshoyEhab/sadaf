#!/bin/bash
# Quick restart script for shell development
# Usage:
#   ./restart.sh          — restart only (QML changes, no rebuild needed)
#   ./restart.sh --build  — rebuild C++ plugin THEN restart (for config.hpp changes)

set -euo pipefail

BUILD=false
if [[ "${1:-}" == "--build" ]]; then
    BUILD=true
fi

if $BUILD; then
    echo "Building C++ plugin..."
    # Under pipefail the pipeline status is cmake's: a broken build stops here.
    if ! cmake --build "$(dirname "$0")/build" 2>&1 | tail -5; then
        echo "Build failed!"
        exit 1
    fi
fi

# After an update this also watches the start, and undoes the update when the
# shell does not come up.
echo "Restarting shell..."
exec "$(dirname "${BASH_SOURCE[0]}")/shell/scripts/start_shell.sh" --restart
