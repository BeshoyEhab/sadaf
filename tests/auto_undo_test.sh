#!/usr/bin/env bash
# An update whose shell does not start is undone by itself, and nothing else is.
# The real install.sh and start_shell.sh, in scratch HOMEs with a pretend shell:
# the first word of its shell.qml says how it behaves.
DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PASS=0; FAIL=0
check() { if [[ "$2" == "$3" ]]; then echo "  PASS $1"; PASS=$((PASS+1)); else echo "  FAIL $1: got '$2', want '$3'"; FAIL=$((FAIL+1)); fi; }
unset WAYLAND_DISPLAY DISPLAY HYPRLAND_INSTANCE_SIGNATURE XDG_STATE_HOME XDG_CONFIG_HOME qsConfig
T="$(mktemp -d)"; BIN="$T/bin"; mkdir -p "$BIN" "$T/run"
trap 'cat "$T"/*/pids 2>/dev/null | xargs -r kill 2>/dev/null; rm -rf "$T"' EXIT
# Not kill -0: in a container without an init, a dead process stays as a zombie
cat > "$BIN/running" <<'R'
#!/usr/bin/env bash
[[ -n "${1:-}" ]] && grep -qs '^State:' "/proc/$1/status" && ! grep -qs '^State:.Z' "/proc/$1/status"
R
chmod +x "$BIN/running"
fake() { printf '#!/usr/bin/env bash\n%s\n' "$2" > "$BIN/$1"; chmod +x "$BIN/$1"; }
for c in pkexec pkill pgrep systemctl killall; do fake "$c" 'exit 1'; done
fake sudo 'exit 1'
fake quickshell 'echo " ERROR: Failed to load"; echo " ERROR:   caused by @a.qml[1:1]: Syntax error"'
fake hyprctl '[[ "$1" == notify ]] && echo "$*" >> "$HOME/../said"; [[ ! -e "$HOME/../nodesktop" ]]'
fake qs '
S="$HOME/.."; alive() { running "$(cat "$S/pid" 2>/dev/null)"; }
case " $* " in
    *" kill "*) alive || exit 255
        # "slow" needs three seconds to close
        [[ -e "$S/slow" ]] && { [[ -e "$S/closing" ]] || { touch "$S/closing"; (sleep 3; kill "$(cat "$S/pid")") >/dev/null 2>&1 & }; exit 0; }
        kill "$(cat "$S/pid")"; exit 0 ;;
    *" ipc "*) alive || exit 255; echo "$*" >> "$S/said"; exit 0 ;;
esac
alive && exit 0
if [[ " $* " == *" -d "* ]]; then setsid -f "$0" -c caelestia -n; exit 0; fi
echo start >> "$S/starts"; echo $$ > "$S/pid"; echo $$ >> "$S/pids"
read -r how _ < "$HOME/.config/quickshell/caelestia/shell.qml"
case "$how" in
    good) exec sleep 60 ;;
    broken) exit 255 ;;
    crashes) sleep 0.5; exit 255 ;;
    flaky) [[ $(wc -l < "$S/starts") -gt 1 ]] && exec sleep 60; exit 255 ;;
    logout) touch "$S/nodesktop"; exit 255 ;;
    stopped) exit 143 ;;
esac'

new() { # $1=name: "good v1" installed and proven
    N="$T/$1"; R="$N/repo"; H="$N/home"; Q="$H/.config/quickshell/caelestia"; J="$H/.local/state/caelestia/rollback"
    mkdir -p "$R/shell/scripts" "$R/shell/plugin/src" "$R/build" "$R/hyprland/.config/hypr/hyprland" "$Q" "$H/.config/hypr/hyprland"
    touch "$R/build/.plugin_build_stamp"; echo build > "$R/.gitignore"
    cp "$DIR"/{install,update}.sh "$R/"; cp "$DIR/shell/scripts/start_shell.sh" "$R/shell/scripts/"
    echo "good v1" > "$R/shell/shell.qml"; echo h1 > "$R/hyprland/.config/hypr/hyprland/a.lua"
    g init -q -b main; commit
    # The version before knew nothing of this file
    cp -r "$R/shell/." "$Q/"; update; rm -rf "$J"
}
g() { git -C "$R" -c user.name=t -c user.email=t@t "$@"; }
commit() { g add -A && g commit -qm "$(cat "$R/shell/shell.qml")"; }
run() { OUT=$(env HOME="$H" XDG_RUNTIME_DIR="$T/run" TRIAL_SECONDS=1 PATH="$BIN:$PATH" "$@" 2>&1 </dev/null); RC=$?; }
update() { run setsid -w "$R/install.sh" --update --non-interactive; }
to() { echo "$1" > "$R/shell/shell.qml"; commit; update; }
start() { run setsid -w bash "$Q/scripts/start_shell.sh" "$@"; }
has() { cat "$Q/shell.qml"; }
starts() { wc -l < "$N/starts" 2>/dev/null || echo 0; }
runs() { "$BIN/running" "$(cat "$N/pid" 2>/dev/null)" && echo yes || echo no; }
trials() { find "$J" -name trial 2>/dev/null | wc -l; }

t_broken() {
    new broken; to "broken v2"
    check "a broken update is installed" "$(has) $(trials)" "broken v2 1"
    start --restart
    check "it is undone and the old version runs" "$(has) $(runs)" "good v1 yes"
    check "  after two tries" "$(starts)" 3
    grep -q "notify.*Going back" "$N/said" && grep -q 'toaster warn The last update was undone.*@a.qml\[1:1\]: Syntax error' "$N/said"; check "  and says why" "$?" 0
    update; check "the same version is refused afterwards" "$RC $(has)" "1 good v1"
    grep -q "did not start last time (@a.qml" <<<"$OUT"; check "  with the reason" "$?" 0
    run setsid -w "$R/install.sh" --install --non-interactive --no-install; check "  also by 'install the files again'" "$RC $(has)" "1 good v1"
    to "good v3"; start --restart; check "a newer version is accepted" "$(has) $(runs) $(trials)" "good v3 yes 0"
    check "  and forgets the bad one" "$([[ -e "$J/undone" ]] && echo kept)" ""
}
t_good() {
    new good; to "good v2"; start --restart
    check "a good update stays, started once" "$(has) $(runs) $(starts) $(trials)" "good v2 yes 1 0"
    start; check "starting twice changes nothing" "$(starts) $(runs)" "1 yes"
    echo "broken by hand" > "$Q/shell.qml"; start --restart
    check "a proven update is never undone" "$(has) $(find "$J" -name journal | wc -l)" "broken by hand 1"
}
t_crash() { new crash; to "crashes v2"; start --restart; check "an early crash is undone too" "$(has) $(runs)" "good v1 yes"; }
t_flaky() { new flaky; to "flaky v2"; start --restart; check "one failed start is forgiven" "$(has) $(runs) $(starts)" "flaky v2 yes 2"; }
t_slow() {
    new slow; start; touch "$N/slow"; to "good v2"; start --restart
    check "a shell that is slow to close is waited for" "$(has) $(runs) $(starts) $(trials)" "good v2 yes 2 0"
}
t_logout() { new logout; to "logout v2"; start --restart; check "logging out undoes nothing, the trial goes on" "$(has) $(trials) $(starts)" "logout v2 1 1"; }
t_stopped() { new stopped; to "stopped v2"; start --restart; check "stopping it undoes nothing" "$(has) $(trials) $(starts)" "stopped v2 1 1"; }
t_two() {
    new two; to "broken v2"; to "broken v3"; start --restart
    check "two updates without a start: both are undone" "$(has) $(runs)" "good v1 yes"
}
t_other() { new other; echo h2 > "$R/hyprland/.config/hypr/hyprland/a.lua"; commit; update; check "an update of other files needs no trial" "$(cat "$H/.config/hypr/hyprland/a.lua") $(trials)" "h2 0"; }
t_first() {
    new first; rm -rf "$J" "$Q"; mkdir -p "$Q"; to "broken v2"; start --restart
    check "a first installation is never removed" "$(has)" "broken v2"
}
t_busy() {
    new busy; to "broken v2"; bash -c 'exec -a "bash install.sh" sleep 30' & echo $! >> "$N/pids"
    echo $! > "$(dirname "$(find "$J" -name trial)")/pid"; sleep 0.2; start --restart
    check "nothing is undone while an update runs" "$(has)" "broken v2"
}
t_cut() {
    new cut; to "broken v2"; echo 999999999 > "$(dirname "$(find "$J" -name trial)")/pid"; start --restart
    check "an update cut off halfway is undone" "$(has)" "good v1"
}
ALL=(broken good crash flaky slow logout stopped two other first busy cut)
for t in "${ALL[@]}"; do ( PASS=0; FAIL=0; "t_$t"; exit "$FAIL" ) > "$T/$t.log" 2>&1 & P[${#P[@]}]=$!; done
for i in "${!ALL[@]}"; do wait "${P[$i]}" || FAIL=$((FAIL+1)); cat "$T/${ALL[$i]}.log"; done
PASS=$(cat "$T"/*.log | grep -c '^  PASS')
echo "RESULT: $PASS passed, $FAIL groups failed"; [[ "$FAIL" -eq 0 ]]
