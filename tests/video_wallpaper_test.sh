#!/usr/bin/env bash
# Video wallpapers stop costing power when nobody sees them. Runs the real
# service with a pretend mpvpaper; pkill/pgrep are stand-ins too, so a real
# player on this computer is never touched.
DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
if ! command -v quickshell >/dev/null || [[ ! -d "$DIR/build/qml/Caelestia" ]]; then
    echo "  SKIP needs Quickshell and the built plugin"; exit 0
fi
PASS=0; FAIL=0
T="$(mktemp -d)"; trap 'touch "$T/quit"; sleep 0.3; rm -rf "$T"' EXIT
mkdir -p "$T/bin" "$T/app/services" "$T/app/utils"
cp "$DIR/shell/services/"{VideoWallpaper,DesktopView}.qml "$T/app/services/"; cp "$DIR/shell/utils/Images.qml" "$T/app/utils/"
stub() { printf 'pragma Singleton\nimport QtQuick\nimport Quickshell\nSingleton { %s }\n' "$2" > "$T/app/services/$1.qml"; }
stub Wallpapers 'property string actualCurrent: "/v/a.mp4"'
stub PowerSaver 'property bool videoBlocked: false'
stub Hypr 'property var monitors: null; property var focusedWorkspace: null; function hasFullscreen(ws) { return false; } function monitorFor(s) { return null; } signal toplevelDataChanged'

cat > "$T/app/shell.qml" <<'Q'
import QtQuick
import Quickshell
import Caelestia.Config
import qs.services

ShellRoot {
    id: root

    property int step: 0
    readonly property var steps: [
        () => {},
        () => DesktopView.locked = true,
        () => DesktopView.locked = false,
        () => PowerSaver.videoBlocked = true,
        () => Wallpapers.actualCurrent = "/v/b.mp4",
        () => PowerSaver.videoBlocked = false,
        () => Wallpapers.actualCurrent = "/v/c.png"
    ]
    readonly property var names: ["play", "lock", "unlock", "eco", "change", "ecoOff", "picture"]

    Component.onCompleted: {
        GlobalConfig.background.videoAutoStop = Quickshell.env("T_STOP") === "1";
        VideoWallpaper.requestReconcile(); // singletons load on first use
    }

    Timer {
        interval: 1400
        repeat: true
        running: true
        onTriggered: {
            console.log(`STATE ${root.names[root.step]} on=${VideoWallpaper.externalActive} own=${VideoWallpaper.internal}`);
            Quickshell.execDetached(["sh", "-c", 'echo "== $1" >> "$S/log"', "sh", root.names[root.step + 1] ?? "end"]);
            root.step++;
            if (root.step < root.steps.length)
                act.start();
            else
                running = false;
        }
    }
    Timer {
        id: act // after the marker above is written

        interval: 200
        onTriggered: root.steps[root.step]()
    }
}
Q
cat > "$T/bin/mpvpaper" <<'P'
#!/usr/bin/env python3
import os, re, socket, sys, time
S = os.environ["S"]; args = " ".join(sys.argv[1:])
def log(t):
    with open(S + "/log", "a") as f: f.write(t + "\n")
log("start " + ("paused " if '"pause ' in args or "pause no-audio" in args else "playing ") + sys.argv[-1])
open(S + "/alive", "w").close()
path = re.search(r"input-ipc-server=(\S+)", args)[1]
if os.path.exists(path): os.unlink(path)
s = socket.socket(socket.AF_UNIX); s.bind(path); s.listen(); s.settimeout(0.1)
end = time.time() + 15; ino = os.stat(path).st_ino
while time.time() < end and not os.path.exists(os.environ["T"] + "/quit"):
    if not os.path.exists(path) or os.stat(path).st_ino != ino: break
    try: c, _ = s.accept()
    except TimeoutError: continue
    c.settimeout(1); log("told " + c.recv(500).decode().strip())
P
printf '#!/bin/sh\n[ -e "$S/alive" ] && echo stop >> "$S/log"; rm -f "$S/alive"\n' > "$T/bin/pkill"
printf '#!/bin/sh\n[ -e "$S/alive" ] && echo 1\n' > "$T/bin/pgrep"
chmod +x "$T/bin/"*

start() { # case, "stop when hidden"
    local s="$T/$1"; mkdir -p "$s/rt"; chmod 700 "$s/rt"; : > "$s/log"
    env -u WAYLAND_DISPLAY -u DISPLAY -u QT_QPA_PLATFORMTHEME -u HYPRLAND_INSTANCE_SIGNATURE -u DBUS_SESSION_BUS_ADDRESS \
        S="$s" T="$T" T_STOP="$2" PATH="$T/bin:$PATH" QT_QPA_PLATFORM=offscreen HOME="$s" XDG_RUNTIME_DIR="$s/rt" \
        XDG_CACHE_HOME="$s/c" XDG_STATE_HOME="$s/s" XDG_CONFIG_HOME="$s/cfg" \
        QML2_IMPORT_PATH="$DIR/build/qml" QML_IMPORT_PATH="$DIR/build/qml" \
        timeout 12 quickshell -p "$T/app/shell.qml" > "$s/out" 2>&1 &
}
start pause 0; start stop 1; wait

during() { sed -n "/^== $2\$/,/^== /p" "$T/$1/log" | grep -v '^==' | paste -sd';'; }
check() { if [[ "$2" == "$3" ]]; then echo "  PASS $1"; PASS=$((PASS+1)); else echo "  FAIL $1: got '$2', want '$3'"; FAIL=$((FAIL+1)); fi; }
P='told {"command":["set_property","pause",true]}'; R='told {"command":["set_property","pause",false]}'
check "starts playing"                      "$(grep -m1 start "$T/pause/log")" "start playing /v/a.mp4"
check "locked: pauses"                      "$(during pause lock)" "$P"
check "unlocked: continues"                 "$(during pause unlock)" "$R"
check "eco mode: pauses"                    "$(during pause eco)" "$P"
check "new video in eco mode: starts paused" "$(during pause change)" "stop;start paused /v/b.mp4"
check "eco mode off: continues"             "$(during pause ecoOff)" "$R"
check "picture wallpaper: player stopped"   "$(during pause picture)" "stop"
check "'stop when hidden', locked: stops"   "$(during stop lock)" "stop"
check "  unlocked: starts again"            "$(during stop unlock)" "start playing /v/a.mp4"
check "the shell's own player stays out of it" "$(cat "$T"/*/out | grep STATE | grep -v picture | grep -c own=true)" "0"
[[ "$FAIL" -eq 0 ]] || { cat "$T/pause/log"; grep -h 'ERROR\|WARN' "$T/pause/out" | head -5; }
echo "RESULT: $PASS passed, $FAIL failed"; [[ "$FAIL" -eq 0 ]]
