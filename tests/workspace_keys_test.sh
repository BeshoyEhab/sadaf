#!/usr/bin/env bash
# Special workspaces have no numeric id since Hyprland 0.57 (upstream 40bb89f2),
# so nothing may identify them by id.
set -euo pipefail
REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
node "$REPO_DIR/tests/workspace_keys_test.js"

FAIL=0
check_absent() {
    local label="$1" pattern="$2"; shift 2
    if grep -nE "$pattern" "$@"; then
        echo "  FAIL $label"
        FAIL=1
    else
        echo "  PASS $label"
    fi
}
WS="$REPO_DIR/shell/modules/bar/components/workspaces"
check_absent "nothing reads specialWorkspace.id" 'specialWorkspace\??\.id|special\.id' \
    -r "$REPO_DIR/shell/modules" "$REPO_DIR/shell/services" --include='*.qml'
check_absent "shared workspace delegates look up by key" 'w\.id === ws' "$WS"/{Workspace,WorkspaceContent,SpecialWorkspaces}.qml
check_absent "shared workspace delegates accept string keys" 'required property int (ws|modelData|activeWsId)$' "$WS"/{Workspace,WorkspaceContent}.qml
check_absent "icon map keys are not forced to numbers" 'Number\(wsIdStr\)' "$REPO_DIR/shell/services/Hypr.qml"
exit $FAIL
