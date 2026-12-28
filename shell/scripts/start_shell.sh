#!/usr/bin/env bash
# Start the shell. The first start after an update is a trial: when the shell
# dies twice in a row, the update is undone (install.sh --rollback) and the old
# version starts instead.
#
#   start_shell.sh             does nothing when it is already running
#   start_shell.sh --restart   stops the running one first
#
# install.sh leaves a "trial" file with each update; surviving the trial removes
# it. Without one this only starts the shell, so a crash on any other day never
# undoes anything.

CONFIG="${qsConfig:-caelestia}"
ROOT="${XDG_STATE_HOME:-$HOME/.local/state}/caelestia/rollback"
# Quickshell gives up when it crashes in its first 10 seconds; later than that
# it restarts itself.
TRIAL_SECONDS="${TRIAL_SECONDS:-12}"

desktop_alive() { timeout 3 hyprctl version >/dev/null 2>&1; }

# On the screen even when no shell is there to show notifications.
say() { # $1=hyprctl icon (0 warning, 3 error, 5 ok) $2=text
    echo "$2"
    timeout 3 hyprctl notify "$1" 15000 0 "  $2" >/dev/null 2>&1
}

stop_shell() {
    local i
    # One instance each time. Starting before the old one is gone would start
    # nothing, so give it up to 6 seconds to close.
    for ((i = 0; i < 20; i++)); do
        timeout 5 qs -c "$CONFIG" kill >/dev/null 2>&1 || break
        sleep 0.3
    done
    # Stuck, or started in a way the line above does not know
    pkill -u "$(id -u)" -f "^([^ ]*/)?(qs|quickshell) (-n )?-c $CONFIG( -n)?( -d)?\$" 2>/dev/null && sleep 0.5
    return 0
}

# The newest update that has not started yet and can be undone.
pending() {
    local dir
    dir="$(printf '%s\n' "$ROOT"/*/ | sort -r | while IFS= read -r d; do
        [[ -s "$d/journal" || -s "$d/plugin.tar.gz" ]] && { echo "${d%/}"; break; }; done)"
    [[ -n "$dir" && -e "$dir/trial" ]] || return 1
    # The installer is still at work
    grep -qs install.sh "/proc/$(cat "$dir/pid" 2>/dev/null || echo none)/cmdline" && return 1
    # A first installation: there is no old version to go back to
    grep -qs "^new.*/quickshell/$CONFIG/shell.qml\$" "$dir/journal" && return 1
    echo "$dir"
}

# 0 = it runs, 1 = it died by itself, 2 = somebody or the logout stopped it.
# Sets REASON.
try_start() {
    local pid code i
    setsid qs -c "$CONFIG" -n >/dev/null 2>&1 </dev/null &
    pid=$!
    for ((i = 0; i < TRIAL_SECONDS * 5; i++)); do
        kill -0 "$pid" 2>/dev/null || break
        sleep 0.2
    done
    if kill -0 "$pid" 2>/dev/null; then
        disown "$pid"
        return 0
    fi
    wait "$pid"; code=$?
    # 0: asked to quit, or one is already running; the rest: Ctrl+C, KILL, TERM
    case "$code" in 0 | 130 | 137 | 143) return 2 ;; esac
    # Logging out ends the shell with the same code as a broken file does
    sleep 1
    desktop_alive || return 2
    REASON="$(timeout 5 quickshell log "${XDG_RUNTIME_DIR:-/run/user/$(id -u)}/quickshell/by-pid/$pid/log.qslog" 2>/dev/null \
        | sed 's/\x1b\[[0-9;]*m//g' | grep 'ERROR' | tail -n 1 | sed 's/^.*ERROR[: ]*//; s/^ *caused by *//' | cut -c1-160)"
    [[ -n "$REASON" ]] || REASON="it stopped with code $code"
    return 1
}

main() {
    [[ "${1:-}" == --restart ]] && stop_shell

    local dir installer result undone=false
    installer="$HOME/.config/quickshell/$CONFIG/scripts/install.sh"
    while dir="$(pending)" && [[ -x "$installer" ]]; do
        $undone || echo "First start after an update, watching it for $TRIAL_SECONDS seconds..."
        try_start; result=$?
        if [[ $result == 1 ]]; then
            echo "It did not start: $REASON"
            echo "Trying once more..."
            try_start; result=$?
        fi
        case $result in
            0)
                rm -f "$ROOT"/*/trial
                if $undone; then report_undone; else echo "The shell is running."; fi
                return 0
                ;;
            2) return 0 ;;
        esac

        say 0 "The updated shell does not start. Going back to the version before..."
        local id; id="$(cat "$dir/id" 2>/dev/null)"
        if ! "$installer" --rollback --non-interactive </dev/null; then
            say 3 "The update could not be undone. In a terminal, run: $(readlink -f "$installer") --rollback"
            return 1
        fi
        # install.sh refuses to install this version again by itself
        printf '%s\n%s\n' "$id" "$REASON" > "$ROOT/undone"
        undone=true
    done

    qs -c "$CONFIG" -n -d >/dev/null 2>&1 </dev/null
    if $undone; then report_undone; fi
}

report_undone() {
    local i title="The last update was undone" text="The new version did not start: $REASON"
    for i in 1 2 3 4 5 6 7 8 9 10; do
        # A dead shell does not answer; an old version may not know "toaster"
        timeout 3 qs -c "$CONFIG" ipc call toaster warn "$title" "$text" history >/dev/null 2>&1 && { echo "$title. $text"; return; }
        sleep 1
    done
    say 0 "$title. $text"
}

# One line, so that bash has read all of it before an undo replaces this file
main "$@"; exit
