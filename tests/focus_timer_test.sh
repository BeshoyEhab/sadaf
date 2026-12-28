#!/usr/bin/env bash
# Focus timer: the rules (node), then the real service with a pretend Notifs,
# including a shell that is restarted in the middle of a work period.
DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
node "$DIR/tests/focus_timer_test.js" || exit 1
if ! command -v quickshell >/dev/null; then echo "  SKIP the service needs Quickshell"; exit 0; fi
FAIL=0
T="$(mktemp -d)"; trap 'rm -rf "$T"' EXIT
mkdir -p "$T/bin" "$T/rt" "$T/app/services" "$T/app/utils" "$T/qml/Caelestia"; chmod 700 "$T/rt"
cp "$DIR"/shell/services/FocusTimer.{qml,js} "$T/app/services/"
printf 'module Caelestia\nsingleton Toaster 1.0 Toaster.qml\n' > "$T/qml/Caelestia/qmldir"
printf 'pragma Singleton\nimport QtQuick\nQtObject { property int count; function toast(a, b, c) { count++; } }\n' > "$T/qml/Caelestia/Toaster.qml"
printf 'pragma Singleton\nimport Quickshell\nSingleton { property bool dnd; function setDndQuietly(on) { dnd = on; } }\n' > "$T/app/services/Notifs.qml"
printf 'pragma Singleton\nimport Quickshell\nSingleton { readonly property string state: Quickshell.env("T") }\n' > "$T/app/utils/Paths.qml"
printf 'pragma Singleton\nimport Quickshell\nSingleton { function clockDuration(s) { return s; } }\n' > "$T/app/utils/Strings.qml"
printf '#!/bin/sh\necho x >> "$T/sounds"\n' > "$T/bin/pw-play"; chmod +x "$T/bin/pw-play"
run() { # $1=log name, $2=steps
    cat > "$T/app/shell.qml" <<Q
import QtQuick
import Quickshell
import Quickshell.Io
import qs.services
ShellRoot {
    id: root
    property int step: 0
    readonly property var steps: [ $2 ]
    property var lines: []
    FileView { id: out; path: Quickshell.env("T") + "/$1"; printErrors: false }
    Timer {
        interval: 300; repeat: true; running: FocusTimer.loaded; triggeredOnStart: true
        onTriggered: {
            if (root.step >= root.steps.length) { out.setText(root.lines.join("\n") + "\n"); running = false; quit.start(); return; }
            root.steps[root.step++]();
            root.lines.push(FocusTimer.phase + " " + (FocusTimer.paused ? "paused" : "runs") + " dnd=" + Notifs.dnd);
        }
    }
    Timer { id: quit; interval: 400; onTriggered: Qt.quit() }
}
Q
    env -u WAYLAND_DISPLAY -u DISPLAY -u QT_QPA_PLATFORMTHEME -u HYPRLAND_INSTANCE_SIGNATURE -u DBUS_SESSION_BUS_ADDRESS T="$T" PATH="$T/bin:$PATH" QML2_IMPORT_PATH="$T/qml" QML_IMPORT_PATH="$T/qml" \
        HOME="$T" XDG_RUNTIME_DIR="$T/rt" QT_QPA_PLATFORM=offscreen timeout 15 quickshell -p "$T/app/shell.qml" > "$T/out.$1" 2>&1
}
expect() { # $1=log, rest = "name:line"
    local log="$T/$1" i=0 got want; shift
    for want in "$@"; do
        i=$((i+1)); got="$(sed -n "${i}p" "$log" 2>/dev/null)"
        if [[ "$got" == "${want##*:}" ]]; then echo "  PASS ${want%:*}"; else echo "  FAIL ${want%:*}: got '$got', want '${want##*:}'"; FAIL=1; fi
    done
}
run a '() => {}, () => FocusTimer.start(), () => FocusTimer.togglePause(), () => FocusTimer.togglePause(), () => FocusTimer.skip(), () => FocusTimer.skip(),
  () => { Notifs.dnd = false; }, () => FocusTimer.set("work", 30), () => FocusTimer.stop(),
  () => { Notifs.dnd = true; FocusTimer.start(); }, () => FocusTimer.stop(),
  () => { Notifs.dnd = false; FocusTimer.start(); }, () => FocusTimer.set("silence", false), () => FocusTimer.set("silence", true)'
expect a "off at first:idle runs dnd=false" "work silences:work runs dnd=true" "paused: you hear them:work paused dnd=false" "going on silences again:work runs dnd=true" \
    "a break does not silence:shortBreak runs dnd=false" "the next round does:work runs dnd=true" "switched off by hand:work runs dnd=false" "  stays off:work runs dnd=false" "stop:idle runs dnd=false" \
    "already silent before:work runs dnd=true" "  is still silent after:idle runs dnd=true" "work:work runs dnd=true" "silence setting off, at once:work runs dnd=false" "  and on:work runs dnd=true"
run b '() => {}, () => FocusTimer.stop()'
expect b "a restarted shell goes on, silent again:work runs dnd=true" "  and gives it back:idle runs dnd=false"
# A period that ends while the shell runs
python3 -I - "$T/focus-timer.json" <<'P'
import json, sys, time
now = int(time.time() * 1000)
json.dump({"settings": {}, "state": {"phase": "work", "round": 1, "paused": False, "endsAt": now + 2500, "left": 0}, "hold": "ours"}, open(sys.argv[1], "w"))
P
run c '() => {}, () => {}, () => {}, () => {}, () => {}, () => {}, () => {}, () => {}, () => {}, () => {}, () => {}, () => {}, () => {}, () => {}'
if [[ "$(sed -n 1p "$T/c")" == "work runs dnd=true" && "$(tail -n 1 "$T/c")" == "shortBreak runs dnd=false" && "$(wc -l < "$T/sounds")" == 1 ]]; then
    echo "  PASS the time runs out: break, sound, notifications back"
else echo "  FAIL running out: $(paste -sd, "$T/c"), sounds: $(wc -l < "$T/sounds" 2>/dev/null)"; FAIL=1; fi
[[ "$FAIL" -eq 0 ]] || grep -hv INFO "$T"/out.* | head -8
exit "$FAIL"
