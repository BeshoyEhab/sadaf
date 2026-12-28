#!/usr/bin/env bash
# Structural gate for runtime warnings seen in the live shell log. Deleting a
# fix must fail the suite.
set -uo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SHELL_DIR="$REPO_DIR/shell"
PASS=0
FAIL=0

pass() { echo -e "  \033[0;32mPASS\033[0m $1"; ((++PASS)); }
fail() { echo -e "  \033[0;31mFAIL\033[0m $1"; ((++FAIL)); }

# The delegate unlocks from Component.onDestruction, before it is deleted. An
# immediate destroy() there frees NotifData first and every binding reads null.
grep -qF 'Qt.callLater(() => notif.destroy());' "$SHELL_DIR/services/NotifData.qml" \
    && pass "NotifData outlives the delegate that released it" \
    || fail "NotifData is destroyed under a live delegate (modelData is null)"

grep -qF 'Component.onDestruction: modelData.unlock(this)' "$SHELL_DIR/modules/notifications/Notification.qml" \
    && pass "notification lock/unlock stays balanced" \
    || fail "the notification popup no longer unlocks its data"

grep -qF 'root.modelData.hints?.value' "$SHELL_DIR/modules/notifications/Notification.qml" \
    && pass "restored notifications without hints are handled" \
    || fail "hints is read unguarded (undefined after a restart)"

# A function in a Connections with no target only matches the parent item.
LAUNCHER="$SHELL_DIR/modules/launcher/Content.qml"
[[ $(grep -cF 'function onLauncherChanged' "$LAUNCHER") -eq 1 ]] \
    && perl -0777 -ne 'exit(/function onLauncherChanged\(\): void \{\s*search\.text = "";.*?target: root\.visibilities/s?0:1)' "$LAUNCHER" \
    && pass "one targeted launcher handler clears the search" \
    || fail "the launcher search clearing is missing or has no target"

grep -qF 'Toaster.toasts[i]?.closed' "$SHELL_DIR/modules/utilities/toasts/Toasts.qml" \
    && pass "toast preview tolerates an index past the toast list" \
    || fail "toast preview reads closed of undefined"

echo ""
echo "qml_log_errors_test: $PASS passed, $FAIL failed"
[[ $FAIL -eq 0 ]]
