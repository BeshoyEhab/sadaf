#!/usr/bin/env bash
# install.sh --doctor: finds each kind of problem, stays quiet when healthy,
# and changes nothing. Every tool it asks is a stub; the real desktop is not read.
SCRIPTS_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PASS=0; FAIL=0
ok()  { echo "  PASS $1"; PASS=$((PASS+1)); }
bad() { echo "  FAIL $1"; FAIL=$((FAIL+1)); }
unset WAYLAND_DISPLAY DISPLAY XDG_STATE_HOME XDG_CONFIG_HOME
T="$(mktemp -d)"; trap 'rm -rf "$T"' EXIT
stub() { printf '#!/usr/bin/env bash\n%s\n' "$2" > "$BIN/$1"; chmod +x "$BIN/$1"; }

healthy() { # a desktop with nothing wrong
    rm -rf "${T:?}"/*; BIN="$T/bin"; R="$T/repo"; H="$T/home"; C="$H/.config"
    mkdir -p "$BIN" "$R/.git" "$R/shell/plugin/src" "$R/build" "$C/hypr/hyprland" "$C/quickshell/caelestia" "$C/caelestia" \
        "$T/qml/Quickshell/Wayland/_Screencopy" "$T/plugins/Caelestia/lib" "$T/plugins/Caelestia/Internal" "$T/plugins/Caelestia/bin"
    printf '#!/bin/sh\n' > "$T/plugins/Caelestia/bin/sadaf"; chmod +x "$T/plugins/Caelestia/bin/sadaf"
    cp "$SCRIPTS_DIR/install.sh" "$R/"; touch "$R/build/.plugin_build_stamp" "$T/plugins/Caelestia/lib/libx.so"
    echo '{}' > "$C/caelestia/shell.json"; echo a > "$C/hypr/a.lua"; printf 'a.lua\t-\tx\n' > "$C/hypr/.deploy-manifest"
    stub git ''; stub ldd ''; stub systemctl ''; stub pacman ''; stub pkexec 'exit 1'; stub sudo "touch '$T/asked'; exit 1"
    stub qtpaths6 "echo '$T/qml'"
    stub hyprctl 'echo "no errors"'
    stub quickshell 'case "$*" in --version) echo "quickshell 0.3.2";; *log*) echo "  INFO: fine";; esac'
    stub pgrep 'case "$*" in *polkit*) echo 1;; *) echo 999999;; esac'
}
run() { OUT=$(HOME="$H" PATH="$BIN:$PATH" PLUGIN_DIR="$T/plugins" HYPRLAND_INSTANCE_SIGNATURE=x "$R/install.sh" --doctor 2>&1 </dev/null); RC=$?; }
finds() { # $1 = label, $2 = expected text
    run
    if [[ "$RC" -eq 1 && "$OUT" == *"$2"* && "$OUT" == *"1 problems"* ]]; then ok "$1"; else bad "$1 (rc=$RC): $OUT"; fi
}

healthy; before=$(cd "$T" && find . -type f -exec sha256sum {} + | sort); run
[[ "$RC" -eq 0 && "$OUT" == *"No problems found (0 notes)"* ]] && ok "healthy desktop: exit 0" || bad "healthy desktop: exit 0 (rc=$RC): $OUT"
[[ "$before" == "$(cd "$T" && find . -type f -exec sha256sum {} + | sort)" ]] && ok "changes nothing, never asks for root" || bad "changes nothing, never asks for root"

healthy; stub ldd 'echo "libQt6Core.so.6 => not found"' ; run
[[ "$RC" -eq 1 && "$OUT" == *"libraries are missing: libQt6Core.so.6"* ]] && ok "missing libraries" || bad "missing libraries: $OUT"
healthy; stub quickshell 'case "$*" in --version) echo "Quickshell was built against Qt 6.11 but the system has 6.12";; esac'; finds "Quickshell built for another Qt" "another Qt version"
healthy; rm -r "$T/plugins/Caelestia"; finds "plugin not installed" "plugin is not installed"
healthy; touch -d '+1 hour' "$R/shell/plugin/src/new.cpp"; finds "plugin older than its source" "older than its source"
healthy; touch "$T/plugins/Caelestia/Internal/libx.so"; finds "shadowed plugin library" "hide the new ones"
healthy; stub pacman 'echo "$*" > "'"$T"'/pac"; echo libcava'; finds "missing package" "Missing: libcava"
grep -q 'hyprland .*quickshell-git.*jemalloc' "$T/pac" && ok "asks about the installer's own package list" || bad "asks about the installer's own package list"
healthy; rm "$T/plugins/Caelestia/bin/sadaf"; finds "the sadaf command is missing" "sadaf command does not run"
healthy; rm "$C/hypr/a.lua"; finds "missing installed file" "1 installed files are missing"
healthy; printf '<<<<<<< HEAD\nx\n>>>>>>> y\n' > "$C/hypr/a.lua"; finds "conflict markers" "conflict markers"
healthy; ln -s /nonexistent "$C/hypr/dead"; finds "broken link" "Broken link"
healthy; echo '{' > "$C/caelestia/shell.json"; if command -v jq >/dev/null; then finds "invalid settings" "not valid JSON"; fi
healthy; stub hyprctl 'echo "line 3: bad option"'; finds "Hyprland config errors" "bad option"
healthy; stub pgrep 'case "$*" in *polkit*) echo 1;; *) printf "999998\n999999\n";; esac'; finds "two shells" "2 shells are running"
healthy; stub quickshell 'case "$*" in --version) echo v;; *log*) echo " ERROR scene: boom";; esac'; finds "errors in the log" "boom"
healthy; stub systemctl '[[ "$*" == *wireplumber* ]] && exit 3; exit 0'; finds "sound service stopped" "wireplumber is not running"
healthy; stub git '[[ "$*" == *--unmerged* ]] && echo x'; finds "unfinished merge" "unfinished merge"
healthy; stub pgrep 'exit 1'; run
[[ "$RC" -eq 0 && "$OUT" == *"not running"* && "$OUT" == *"(2 notes)"* ]] && ok "notes alone are not a failure" || bad "notes alone are not a failure (rc=$RC): $OUT"
[[ ! -e "$T/asked" ]] && ok "no password asked" || bad "no password asked"
echo "RESULT: $PASS passed, $FAIL failed"; [[ "$FAIL" -eq 0 ]]
