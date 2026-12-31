#!/usr/bin/env bash
# Updating from Settings changes the shell's own files, so the shell reloads in
# the middle. The update must finish anyway and its result must still be shown.
DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PASS=0; FAIL=0
check() { if [[ "$2" == "$3" ]]; then echo "  PASS $1"; PASS=$((PASS+1)); else echo "  FAIL $1: got '$2', want '$3'"; FAIL=$((FAIL+1)); fi; }
T="$(mktemp -d)"; trap 'rm -rf "$T"' EXIT

# Settings runs the installer through a link in the shell's scripts folder
mkdir -p "$T/scripts"
check "installer finds the project through its link" "$(sed -n '/^REPO_DIR=/p' "$DIR/install.sh" | { read -r l; printf '%s\necho "$REPO_DIR"\n' "$l" >"$T/real.sh"; ln -s "$T/real.sh" "$T/scripts/real.sh"; bash "$T/scripts/real.sh"; })" "$T"

# The installer loses the program that reads its output
{ echo 'set -euo pipefail'; sed -n '/^has_tty()/p; /^survive_lost_output()/,/^}/p' "$DIR/install.sh"
  echo 'survive_lost_output; echo one; sleep 0.5; echo two; echo err >&2; sleep 0.2; echo three; touch "$1"'; } > "$T/lost.sh"
env -u CAELESTIA_RELAY setsid -w bash "$T/lost.sh" "$T/lost" 2>&1 </dev/null | head -n 1 >/dev/null
sleep 0.5; check "installer finishes when nobody reads its output" "$([[ -e "$T/lost" ]] && echo yes)" "yes"
check "and its output is complete when somebody does" \
    "$(env -u CAELESTIA_RELAY setsid -w bash "$T/lost.sh" "$T/x" 2>&1 </dev/null | paste -sd,)" "one,two,err,three"

# --check lists what an update contains
g() { git -c user.name=t -c user.email=t@t -c init.defaultBranch=master "$@"; }
export GIT_CONFIG_GLOBAL=/dev/null
g init -q "$T/origin"; cp "$DIR/install.sh" "$T/origin/"; mkdir -p "$T/origin/shell/plugin" "$T/origin/build"; echo 1.0.0 > "$T/origin/shell/VERSION"
g -C "$T/origin" add -A; g -C "$T/origin" commit -qm "first"; git clone -q "$T/origin" "$T/clone"
g -C "$T/origin" commit -q --allow-empty -m "fix(wifi): ask first"; g -C "$T/origin" commit -q --allow-empty -m "feat: new thing"
check "--check lists the new changes" "$(HOME="$T" bash "$T/clone/install.sh" --check 2>/dev/null </dev/null | grep COMMIT= | paste -sd,)" "COMMIT=feat: new thing,COMMIT=fix(wifi): ask first"
g -C "$T/clone" pull -q; check "  and nothing when up to date" "$(HOME="$T" bash "$T/clone/install.sh" --check 2>/dev/null </dev/null | grep -c COMMIT=)" "0"

# The whole path, with a real shell that reloads
if ! command -v quickshell >/dev/null || [[ ! -d "$DIR/build/qml/Caelestia" ]]; then
    echo "  SKIP the reload needs Quickshell and the built plugin"
else
    app() { # case
        A="$T/$1"; mkdir -p "$A/app/services" "$A/app/scripts" "$A/rt"; chmod 700 "$A/rt"
        cp "$DIR/shell/services/Updates.qml" "$A/app/services/"
        printf 'import QtQuick\nItem { property int v: 1 }\n' > "$A/app/Other.qml"
        cat > "$A/app/shell.qml" <<'Q'
import QtQuick
import Quickshell
import Quickshell.Io
import Caelestia
import qs.services
ShellRoot {
    settings.watchFiles: true
    Other {}
    Component.onCompleted: { console.log("LOADED"); Updates.action; }
    Connections { target: Toaster; function onToastsChanged(): void { console.log("TOAST", Toaster.toasts.map(t => t.title + "/" + t.message).join(";")); } }
    Connections { target: Updates; function onRunningChanged(): void { console.log("RUNNING", Updates.running, Updates.describe("update")); } }
    Timer { interval: 300; running: true; onTriggered: if (!Updates.action) Updates.start("update", ["--update"]) }
}
Q
        cat > "$A/app/scripts/install.sh"; chmod +x "$A/app/scripts/install.sh"
        env -u WAYLAND_DISPLAY -u DISPLAY -u QT_QPA_PLATFORMTHEME -u HYPRLAND_INSTANCE_SIGNATURE -u DBUS_SESSION_BUS_ADDRESS \
            A="$A" HOME="$A" XDG_RUNTIME_DIR="$A/rt" XDG_CONFIG_HOME="$A/c" XDG_STATE_HOME="$A/s" XDG_CACHE_HOME="$A/k" QT_QPA_PLATFORM=offscreen \
            QML2_IMPORT_PATH="$DIR/build/qml" QML_IMPORT_PATH="$DIR/build/qml" timeout 8 quickshell -p "$A/app/shell.qml" > "$A/out" 2>&1 &
    }
    app good <<'I'
#!/usr/bin/env bash
set -euo pipefail
echo "[*] Deploying $1"; sleep 1.2; echo '// changed' >> "$A/app/Other.qml"
for i in 1 2 3 4; do sleep 0.5; echo "[*] step $i"; done
echo x >> "$A/finished"; echo "[!] One more step: press Ctrl+Super+R to restart the shell. Until then, new options do nothing."
I
    app bad <<'I'
#!/usr/bin/env bash
sleep 0.5; echo "[x] No space left"; exit 1
I
    wait
    out() { sed 's/\x1b\[[0-9;]*m//g' "$T/$1/out"; }
    check "the shell did reload during the update" "$([[ "$(out good | grep -c LOADED)" -ge 2 ]] && echo yes)" "yes"
    check "the update still finished, once" "$(cat "$T/good/finished" 2>/dev/null)" "x"
    check "its result is shown once, after the reload" "$(out good | grep -c 'TOAST Update installed/Done. Restart the shell to finish.')" "1"
    check "a failure says why" "$(out bad | grep -c 'TOAST Update failed/No space left')" "1"
    [[ "$FAIL" -eq 0 ]] || out good | grep -v INFO | head -20
fi
echo "RESULT: $PASS passed, $FAIL failed"; [[ "$FAIL" -eq 0 ]]
