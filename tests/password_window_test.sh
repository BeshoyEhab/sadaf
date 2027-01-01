#!/usr/bin/env bash
# The window that asks for a password (updates from Settings need it): installed, started at login, and
# never beside another one. systemctl and pgrep are stand-ins here.
set -uo pipefail
REPO_DIR="${REPO_DIR:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
SCRIPT="$REPO_DIR/hyprland/.config/hypr/hyprland/scripts/password_window.sh"
FAIL=0
check() { if [[ "$2" == "$3" ]]; then echo "  PASS $1"; else echo "  FAIL $1: \"$2\" instead of \"$3\""; FAIL=1; fi; }

T="$(mktemp -d)"; trap 'rm -rf "$T"' EXIT
printf '#!/bin/sh\necho "$*" >> "%s/asked"\n' "$T" > "$T/systemctl"
# Looks through the command lines in a file, as pgrep -f does
printf '#!/bin/sh\nfor p; do :; done\ngrep -Eq -- "$p" "%s/running"\n' "$T" > "$T/pgrep"
chmod +x "$T/systemctl" "$T/pgrep"
with() { # <command line of what runs>
    : > "$T/asked"; echo "$1" > "$T/running"
    PATH="$T:$PATH" bash "$SCRIPT" 0 >/dev/null 2>&1; cat "$T/asked"
}
start="--user start hyprpolkitagent.service"
check "started when there is none" "$(with "/usr/lib/polkit-1/polkitd --no-debug")" "$start"
check "not beside the one of KDE" "$(with /usr/lib/polkit-kde-authentication-agent-1)" ""
check "not beside the one of GNOME" "$(with /usr/lib/polkit-gnome/polkit-gnome-authentication-agent-1)" ""
check "not beside itself" "$(with /usr/lib/hyprpolkitagent/hyprpolkitagent)" ""

check "can be run" "$([[ -x "$SCRIPT" ]] && echo yes)" yes
check "started at login" "$(grep -c 'hl.exec_cmd(.*scripts/password_window.sh' "$REPO_DIR/hyprland/.config/hypr/hyprland/execs.lua")" 1
check "installed" "$(grep -cE '^ *install_pkg hyprpolkitagent$' "$REPO_DIR/install.sh")" 1
exit "$FAIL"
