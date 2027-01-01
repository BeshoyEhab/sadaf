#!/usr/bin/env bash
# Settings -> Plugins: scripts/plugins.sh with stand-in tools. PATH holds only
# the stand-ins and a few basics, so no real program is started or stopped.
DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PASS=0; FAIL=0
T="$(mktemp -d)"; trap 'rm -rf "$T"' EXIT
mkdir -p "$T/bin" "$T/run" "$T/home/.config/hypr/custom"
for c in bash sh env id grep sed tail head mktemp mv mkdir dirname tr cat rm touch paste setsid timeout; do ln -s "$(command -v $c)" "$T/bin/$c"; done
fake() { printf '#!/bin/bash\n%s\n' "$2" > "$T/bin/$1"; chmod +x "$T/bin/$1"; }
REAL_SLEEP="$(command -v sleep)"
fake sleep "exec $REAL_SLEEP 0.03"
fake pgrep '[[ -e "$T/run/${@: -1}" ]]'
fake pkill 'echo "kill ${@: -1}" >> "$T/log"; rm -f "$T/run/${@: -1}"'
fake pacman '[[ "$1" == -Qoq ]] && echo "$OWNER"'
fake copyq 'case "$1" in exit) echo "asked to exit" >> "$T/log"; rm -f "$T/run/copyq" ;; *) touch "$T/run/copyq" ;; esac'
fake hyprland-per-window-layout 'touch "$T/run/hyprland-per-wi"'
fake easyeffects 'echo "Unknown option service-mode" >&2; exit 1'
fake tesseract ''
export T OWNER="" HOME="$T/home"; unset XDG_CONFIG_HOME PLUGIN_TERMINAL
p() { env PATH="$T/bin" bash "$DIR/shell/scripts/plugins.sh" "$@"; }
st() { p status | grep "^$1|"; }
check() { if [[ "$2" == "$3" ]]; then echo "  PASS $1"; PASS=$((PASS+1)); else echo "  FAIL $1: got '$2', want '$3'"; FAIL=$((FAIL+1)); fi; }

check "installed, not running"  "$(st copyq)" "copyq|stopped|off"
check "not installed"           "$(st wayscriber)" "wayscriber|missing|off"
check "opened by a shortcut"    "$(st tesseract)" "tesseract|ready|off"
p start copyq; check "start"    "$? $(st copyq)" "0 copyq|running|off"
p stop copyq;  check "stop: asks the tool first" "$? $(st copyq) $(paste -sd, "$T/log")" "0 copyq|stopped|off asked to exit"
p start hyprland-per-window-layout; p stop hyprland-per-window-layout
check "stop: long names are cut to 15 letters" "$(tail -n 1 "$T/log")" "kill hyprland-per-wi"
check "a tool that fails says why" "$(p start easyeffects; echo "$?")" $'Unknown option service-mode\n1'
check "starting a missing tool"  "$(p start wayscriber; echo "$?")" $'wayscriber is not installed\n1'
check "unknown name is refused"  "$(p stop firefox; echo "$?")" $'Unknown plugin: firefox\n1'

p login copyq on; p login easyeffects on; p login copyq on
check "start at login, kept once" "$(paste -sd, "$HOME/.config/caelestia/plugins-login")" "easyeffects,copyq"
check "  shown in the status"     "$(st copyq)" "copyq|stopped|on"
echo firefox >> "$HOME/.config/caelestia/plugins-login"
p login-run >/dev/null;  check "login starts the chosen tools" "$(st copyq)" "copyq|running|on"
p login copyq off;       check "off again" "$(st copyq)" "copyq|running|off"

printf '%s\n' '  -- hl.exec_cmd("copyq")' '  hl.exec_cmd("wayscriber --daemon")' '  hl.exec_cmd("my-easyeffects-thing")' > "$HOME/.config/hypr/custom/execs.lua"
fake wayscriber ''
check "your own startup file is recognised" "$(st wayscriber)" "wayscriber|stopped|own:custom/execs.lua"
check "  a commented line does not count"   "$(st copyq)" "copyq|running|off"
check "  nor a similar name"                "$(st easyeffects)" "easyeffects|stopped|on"

# pypr for a Python that no longer has its module
fake oldpython 'exit 1'; printf '#!%s/bin/oldpython\n' "$T" > "$T/bin/pypr"; chmod +x "$T/bin/pypr"
sed -i "s/oldpython/python-old/" "$T/bin/pypr"; mv "$T/bin/oldpython" "$T/bin/python-old"
check "installed but broken"              "$(st pypr)" "pypr|broken|off"

fake pkexec 'echo "root: $*" >> "$T/log"; echo "error: target not found: x"; exit 1'
check "failed install says why"           "$(p install tesseract; echo "$?")" $'error: target not found: x\n1'
check "  only the one package"            "$(tail -n 1 "$T/log")" "root: pacman -S --needed --noconfirm tesseract"
check "AUR package never as root"         "$(p install pypr; echo "$?")" $'pyprland is an AUR package: use install-aur\n1'
check "AUR without a helper"              "$(p install-aur pypr; echo "$?")" $'Needs an AUR helper: install paru or yay first\n1'
fake paru 'echo "paru $*" >> "$T/log"; printf "#!/bin/bash\n" > "$T/bin/pypr"'
fake kitty 'shift; "$@" </dev/null'
OWNER=pyprland-git p install-aur pypr
check "AUR reinstall keeps the package you had" "$? $(tail -n 1 "$T/log")" "0 paru -S --rebuild pyprland-git"
check "Hyprland starts the chosen tools"  "$(grep -c 'plugins.sh login-run' "$DIR/hyprland/.config/hypr/hyprland/execs.lua")" "1"
echo "RESULT: $PASS passed, $FAIL failed"; [[ "$FAIL" -eq 0 ]]
