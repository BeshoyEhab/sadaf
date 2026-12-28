#!/usr/bin/env bash
# The tools on Settings -> Plugins: what is installed and running, start, stop,
# start at login, install.
#
#   plugins.sh status            one line per tool: id|state|login
#       state: missing, broken, stopped, running, ready (opened by a shortcut)
#       login: on, off, own:<what already starts it>
#   plugins.sh start|stop <id>
#   plugins.sh login <id> on|off
#   plugins.sh login-run         start the chosen tools (Hyprland runs this once)
#   plugins.sh install <id>      official package: the desktop asks for the password
#   plugins.sh install-aur <id>  AUR package: in a terminal, so the build can be read
#
# On failure the last line of output says why.

IDS=(copyq emote pypr wayscriber hyprland-per-window-layout easyeffects tesseract)
LIST="${XDG_CONFIG_HOME:-$HOME/.config}/caelestia/plugins-login"
CUSTOM="${XDG_CONFIG_HOME:-$HOME/.config}/hypr/custom/execs.lua"

die() { echo "$*"; exit 1; }

known() { local i; for i in "${IDS[@]}"; do [[ "$i" == "$1" ]] && return; done; die "Unknown plugin: $1"; }
on_demand() { [[ "$1" == emote || "$1" == tesseract ]]; }
# The kernel keeps 15 characters of a process name. Only this user's processes.
running() { pgrep -u "$(id -u)" -x "${1:0:15}" >/dev/null 2>&1; }

package() {
    case "$1" in
        copyq | easyeffects | tesseract) echo "$1" ;;
        pypr) echo pyprland ;;
        wayscriber) echo wayscriber-bin ;;
        *) echo "$1" ;;
    esac
}
is_aur() { case "$1" in copyq | easyeffects | tesseract) return 1 ;; esac; }

# Installed, but cannot run: a Python tool built for an older Python.
broken() {
    [[ "$1" == pypr ]] || return 1
    local py; py="$(sed -n '1s/^#! *\([^ ]*python[^ ]*\).*/\1/p' "$(command -v pypr)" 2>/dev/null | tr -d '\0')"
    [[ -n "$py" ]] && ! "$py" -c 'import importlib.util, sys; sys.exit(importlib.util.find_spec("pyprland") is None)' 2>/dev/null
}

start_cmd() {
    case "$1" in
        # Under Wayland it only sees the clipboard while focused; X11 if there is any
        copyq) echo "${DISPLAY:+env QT_QPA_PLATFORM=xcb }copyq --start-server" ;;
        wayscriber) echo "wayscriber --daemon --no-tray" ;;
        easyeffects) echo "easyeffects --service-mode" ;;
        *) echo "$1" ;;
    esac
}

login_state() {
    local re="(^|[^[:alnum:]_-])$1([^[:alnum:]_-]|\$)"
    if grep -vE '^[[:space:]]*--' "$CUSTOM" 2>/dev/null | grep 'exec_cmd' | grep -qE "$re"; then
        echo "own:custom/execs.lua"
    elif grep -qxF "$1" "$LIST" 2>/dev/null; then echo on
    else echo off
    fi
}

state() {
    if ! command -v "$1" >/dev/null; then echo missing
    elif broken "$1"; then echo broken
    elif on_demand "$1"; then echo ready
    elif running "$1"; then echo running
    else echo stopped
    fi
}

start() {
    local id="$1" log i
    case "$(state "$id")" in
        running) return 0 ;;
        missing) die "$id is not installed" ;;
        broken) die "$id is installed but cannot run; reinstall it" ;;
        ready) die "$id opens with its shortcut" ;;
    esac
    log="$(mktemp)"
    # shellcheck disable=SC2046 # the command is split into words on purpose
    setsid -f $(start_cmd "$id") >"$log" 2>&1 </dev/null
    # Up, and still up a moment later: a tool that fails often lives briefly.
    for i in {1..20}; do
        sleep 0.2
        if running "$id"; then
            sleep 1
            if running "$id"; then rm -f "$log"; return 0; fi
            break
        fi
    done
    local why; why="$(grep -v '^[[:space:]]*$' "$log" | tail -n 1)"
    rm -f "$log"
    die "${why:-$id closed right after starting}"
}

stop() {
    local id="$1" i
    running "$id" || return 0
    case "$id" in
        copyq) timeout 5 copyq exit >/dev/null 2>&1 ;;
        pypr) timeout 5 pypr exit >/dev/null 2>&1 ;;
        easyeffects) timeout 5 easyeffects --quit >/dev/null 2>&1 ;;
    esac
    for i in {1..25}; do
        running "$id" || return 0
        # Asked nicely for a second, or there is no nicer way
        if [[ "$i" == 6 ]] || [[ "$i" == 1 && "$id" != copyq && "$id" != pypr && "$id" != easyeffects ]]; then
            pkill -u "$(id -u)" -x "${id:0:15}"
        fi
        sleep 0.2
    done
    die "$id did not stop"
}

login() {
    local tmp
    [[ "$2" == on || "$2" == off ]] || die "Use: login <id> on|off"
    mkdir -p "$(dirname "$LIST")" || die "Cannot write $LIST"
    tmp="$(mktemp "$LIST.XXXXXX")" || die "Cannot write $LIST"
    { grep -vxF "$1" "$LIST" 2>/dev/null; [[ "$2" == off ]] || echo "$1"; } >"$tmp"
    mv "$tmp" "$LIST"
}

login_run() {
    local id
    while read -r id; do
        [[ " ${IDS[*]} " == *" $id "* ]] && start "$id" &
    done < <(cat "$LIST" 2>/dev/null)
    wait
}

install() {
    local out
    is_aur "$1" && die "$(package "$1") is an AUR package: use install-aur"
    if ! out="$(pkexec pacman -S --needed --noconfirm "$(package "$1")" 2>&1)"; then
        grep -E 'error|not authorized|dismissed' <<<"$out" | tail -n 1 | grep . || echo "The installation failed"
        return 1
    fi
}

install_aur() {
    local helper pkg term
    helper="$(command -v paru || command -v yay)" || die "Needs an AUR helper: install paru or yay first"
    # A broken tool is rebuilt under the name it was installed as
    pkg="$(pacman -Qoq "$(command -v "$1")" 2>/dev/null)"
    pkg="${pkg:-$(package "$1")}"
    for term in ${PLUGIN_TERMINAL:+"$PLUGIN_TERMINAL"} foot kitty alacritty wezterm konsole xterm; do
        command -v "$term" >/dev/null || continue
        # shellcheck disable=SC2016 # expanded by the inner shell
        "$term" -e bash -c '"$1" -S --rebuild "$2" && echo "Done." || echo "Not installed."
            read -rp "Press Enter to close this window. "' bash "$helper" "$pkg" >/dev/null 2>&1
        [[ "$(state "$1")" != missing && "$(state "$1")" != broken ]] || die "$pkg was not installed"
        return 0
    done
    die "No terminal found"
}

case "${1:-}" in
    status) for id in "${IDS[@]}"; do echo "$id|$(state "$id")|$(login_state "$id")"; done ;;
    start | stop | install) known "${2:-}"; "$1" "$2" ;;
    install-aur) known "${2:-}"; install_aur "$2" ;;
    login) known "${2:-}"; login "$2" "${3:-}" ;;
    login-run) login_run ;;
    *) die "Use: plugins.sh status | start|stop|install|install-aur <id> | login <id> on|off | login-run" ;;
esac
