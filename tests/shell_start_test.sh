#!/usr/bin/env bash
# Starts the whole shell on an invisible screen, opens every panel, popout,
# dashboard tab and settings page, and fails when one of them logs a QML error.
#
# Sway draws without a graphics card and fake_hyprland.py plays Hyprland, so
# this also runs on GitHub. Nothing reaches the real desktop: own home, own
# message bus that cannot start programs, no network, and system commands that
# do nothing.
#
# SHELL_START_LIGHT=1 uses light mode, SHELL_START_SCREENS=2 two screens,
# SHELL_START_TEXT=1.5 larger text, SHELL_START_CONTRAST=true high contrast, and
# SHELL_START_KEEP=<folder> keeps the log and a picture of every step.
DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SHELL_DIR="${SHELL_START_DIR:-$DIR/shell}"

missing=()
for c in sway quickshell dbus-daemon busctl python3 unshare; do command -v "$c" >/dev/null || missing+=("$c"); done
[[ -d "$DIR/build/qml/Caelestia" ]] || missing+=("the built plugin")
if [[ ${#missing[@]} -gt 0 ]]; then
    [[ -n "${SHELL_START_REQUIRED:-}" ]] && { echo "  FAIL missing: ${missing[*]}"; exit 1; }
    echo "  SKIP missing: ${missing[*]}"; exit 0
fi

# Second round, without network where the system allows it
if [[ -z "${SHELL_START_INSIDE:-}" ]]; then
    T="$(mktemp -d "${TMPDIR:-/tmp}/shell-start-XXXXXX")"; trap 'rm -rf "$T"' EXIT
    net=(); unshare -rn true 2>/dev/null && net=(unshare -rn)
    SHELL_START_INSIDE="$T" timeout -k 5 330 "${net[@]}" bash "${BASH_SOURCE[0]}"
    exit $?
fi

T="$SHELL_START_INSIDE"; FAIL=0; PIDS=()
# shellcheck disable=SC2329 # called by the trap
stop() { local i; for ((i = ${#PIDS[@]} - 1; i >= 0; i--)); do kill "${PIDS[i]}" 2>/dev/null; done; wait 2>/dev/null; }
trap stop EXIT
wait_for() { local i; for ((i = 0; i < 100; i++)); do "$@" >/dev/null 2>&1 && return 0; sleep 0.1; done; return 1; }

mkdir -p "$T/bin" "$T/run" "$T/home"; chmod 700 "$T/run"
unset DISPLAY WAYLAND_DISPLAY HYPRLAND_INSTANCE_SIGNATURE SWAYSOCK DBUS_SESSION_BUS_ADDRESS
SCREENS="${SHELL_START_SCREENS:-1}"
export HOME="$T/home" XDG_RUNTIME_DIR="$T/run" XDG_CONFIG_HOME="$T/home/.config" XDG_STATE_HOME="$T/home/.local/state" \
    XDG_CACHE_HOME="$T/home/.cache" XDG_DATA_HOME="$T/home/.local/share" XDG_CURRENT_DESKTOP=Hyprland LC_ALL=C.UTF-8 \
    TEST_LOCKED="$T/locked" TEST_SCREEN="$(seq -s, -f HEADLESS-%g "$SCREENS")" DBUS_SYSTEM_BUS_ADDRESS="unix:path=$T/run/no-system-bus"
for c in systemctl loginctl nmcli bluetoothctl sudo pkexec ddcutil gsettings dconf pkill killall app2unit \
    xdg-open wpctl pactl powerprofilesctl hyprsunset hyprpicker checkupdates yay paru reboot poweroff asdbctl rfkill mpvpaper swappy wl-copy notify-send; do
    printf '#!/bin/sh\nexit 0\n' > "$T/bin/$c"
done
# A backlight at 20%
printf '#!/bin/sh\ncase "$1" in g) echo 20;; m) echo 100;; s) echo "$2" >> "%s/brightness";; esac\n' "$T" > "$T/bin/brightnessctl"
cat > "$T/bin/caelestia" <<'X'
#!/bin/sh
case "$*" in
    "scheme get"*) printf 'test\nplain\ntonalspot\n' ;;
    "scheme list"*) echo '{"test": {"plain": {"primary": "aabbcc", "surface": "112233"}}}' ;;
esac
X
printf '#!/bin/sh\nexec python3 "%s" hyprctl "$@"\n' "$DIR/tests/shell_start/fake_hyprland.py" > "$T/bin/hyprctl"
chmod +x "$T/bin/"*
# What the shell shows: a profile picture, an application and a file
mkdir -p "$XDG_DATA_HOME/applications"
cp "$DIR/tests/shell_start/face.png" "$HOME/.face"; touch "$HOME/testing notes.txt"
mkdir -p "$XDG_CONFIG_HOME/caelestia"
if [[ -n "${SHELL_START_LIGHT:-}" ]]; then
    mkdir -p "$XDG_STATE_HOME/caelestia"; cp "$DIR/tests/shell_start/light.json" "$XDG_STATE_HOME/caelestia/scheme.json"
fi
# Short animations: less to draw, less to wait for
echo '{"appearance": {"anim": {"durations": {"scale": 0.1}}, "highContrast": '"${SHELL_START_CONTRAST:-false}"', "font": {"scale": '"${SHELL_START_TEXT:-1}"'}}}' > "$XDG_CONFIG_HOME/caelestia/shell.json"
printf '[Desktop Entry]\nType=Application\nName=Testing App\nExec=true\n' > "$XDG_DATA_HOME/applications/testing.desktop"

cat > "$T/bus.conf" <<X
<busconfig><type>session</type><listen>unix:path=$T/run/bus</listen>
<policy context="default"><allow send_destination="*" eavesdrop="true"/><allow eavesdrop="true"/><allow own="*"/></policy></busconfig>
X
dbus-daemon --config-file="$T/bus.conf" --nofork >"$T/bus.log" 2>&1 & PIDS+=($!)
export DBUS_SESSION_BUS_ADDRESS="unix:path=$T/run/bus"
# What a screen reader is told, where its parts are installed
READER=
if [[ -x /usr/lib/at-spi-bus-launcher && -x /usr/lib/at-spi2-registryd ]] && python3 -c 'import gi; gi.require_version("Atspi", "2.0")' 2>/dev/null; then
    for ((i = 0; i < 20; i++)); do [[ -S "$T/run/bus" ]] && break; sleep 0.1; done
    /usr/lib/at-spi-bus-launcher --launch-immediately >"$T/reader.log" 2>&1 & PIDS+=($!)
    for ((i = 0; i < 30; i++)); do
        AT_SPI_BUS_ADDRESS="$(timeout 2 busctl --address="$DBUS_SESSION_BUS_ADDRESS" call org.a11y.Bus /org/a11y/bus org.a11y.Bus GetAddress 2>/dev/null | cut -d'"' -f2)"
        [[ -n "$AT_SPI_BUS_ADDRESS" ]] && break; sleep 0.1
    done
    export AT_SPI_BUS_ADDRESS QT_LINUX_ACCESSIBILITY_ALWAYS_ON=1
    /usr/lib/at-spi2-registryd >>"$T/reader.log" 2>&1 & PIDS+=($!); READER=1
fi
reader() { # A busy shell answers late, above all after the long list of apps
    [[ -n "$READER" ]] || return 0
    local said i
    for i in {1..10}; do said="$(timeout 40 python3 "$DIR/tests/shell_start/screen_reader.py" "$@" 2>&1)" && return 0; sleep 1; done
    echo "$said"; return 1
}

# A copy: the installed one asks for a permission that containers refuse
cp "$(command -v sway)" "$T/bin/sway"
{
    printf 'xwayland disable\noutput * mode 1280x720\n'
    # In the order that fake_hyprland.py tells
    for ((i = 0; i < SCREENS; i++)); do echo "output HEADLESS-$((i + 1)) position $((1280 * i)) 0"; done
} > "$T/sway.conf"
WLR_BACKENDS=headless WLR_HEADLESS_OUTPUTS="$SCREENS" WLR_LIBINPUT_NO_DEVICES=1 WLR_RENDERER=pixman "$T/bin/sway" -c "$T/sway.conf" >"$T/sway.log" 2>&1 & PIDS+=($!)
wait_for test -S "$T/run/wayland-1" || { echo "  FAIL no invisible screen"; tail -n 5 "$T/sway.log"; exit 1; }
export WAYLAND_DISPLAY=wayland-1 HYPRLAND_INSTANCE_SIGNATURE=test LIBGL_ALWAYS_SOFTWARE=1 PATH="$T/bin:$PATH"
python3 "$DIR/tests/shell_start/fake_hyprland.py" "$T/run/hypr/test" "$TEST_SCREEN" "$T/asked" & PIDS+=($!)
wait_for test -S "$T/run/hypr/test/.socket.sock"

# A copy, with a way to switch settings pages and dashboard tabs from outside
mkdir "$T/shell"
for f in "$SHELL_DIR"/*; do [[ "${f##*/}" == upstream ]] || cp -r "$f" "$T/shell/"; done
cat > "$T/handlers.py" <<'P'
import sys
def add(path, body):
    text = open(path, encoding="utf-8").read()
    end = text.rindex("}")
    text = "import Quickshell.Io\n" + text[:end] + body + "}\n"
    if "pragma" in text.split("import QtQuick")[0]:
        lines = text.split("\n")
        text = "\n".join(sorted(lines, key=lambda l: not l.startswith("pragma")))
    open(path, "w", encoding="utf-8").write(text)
root = sys.argv[1]
hint = root + "/components/controls/Tooltip.qml"
text = open(hint, encoding="utf-8").read()
open(hint, "w", encoding="utf-8").write(text.replace("        open();", "        open();\n        console.info('HINT', root.text);"))
add(root + "/modules/nexus/NexusState.qml", """
    property IpcHandler testPages: IpcHandler {
        target: "testPages"
        function go(page: int, sub: int): void {
            // Now, because the list of apps is read again now and then
            selectedApp = DesktopEntries.applications.values[0];
            currentPageIdx = page;
            subPageIdxStack = [];
            if (sub > 0)
                openSubPage(sub);
        }
        function find(id: string, label: string): void { gotoRow({ page: locate(id).page, subs: [], label }); }
        function link(place: string): void { visitPlace(place); }
        function at(): string { return PageRegistry.pages[currentPageIdx].id + subPageIdxStack.join(); }
    }
""")
fold = root + "/modules/nexus/common/MoreOptions.qml"
text = open(fold, encoding="utf-8").read()
open(fold, "w", encoding="utf-8").write(text.replace("        open = true;", "        open = true;\n        console.info('UNFOLDED');"))
# The heights of the utilities panel while it can be seen
add(root + "/services/UtilityCards.qml", """
    property var testHeights: []
    IpcHandler {
        target: "testUtilities"
        function reorder(): void {
            GlobalConfig.utilities.cardOrder = ["focusTimer", "recorder", "quickToggles"];
            root.testHeights = [];
        }
        function seen(): string { return root.testHeights.join(" "); }
    }
""")
add(root + "/modules/utilities/Wrapper.qml", """
    FrameAnimation {
        running: root.visible
        onTriggered: {
            const h = Math.round(root.implicitHeight);
            if (root.offsetScale < 0.99 && !UtilityCards.testHeights.includes(h))
                UtilityCards.testHeights = [...UtilityCards.testHeights, h];
        }
    }
""")
wrapper = root + "/modules/utilities/Wrapper.qml"
text = open(wrapper, encoding="utf-8").read()
open(wrapper, "w", encoding="utf-8").write(text.replace("import qs.utils\n", "import qs.utils\nimport qs.services\n", 1))
add(root + "/modules/launcher/Content.qml", """
    IpcHandler {
        target: "testSearch"
        function type(text: string): void { search.text = text; }
        function rows(): int { return list.currentList?.count ?? 0; }
    }
""")
# Every screen has its own state, so they all follow one number
add(root + "/components/DashboardState.qml", """
    property Connections testTabs: Connections {
        target: Notifs
        function onTestTabChanged(): void { currentTab = Notifs.testTab; }
    }
""")
state = root + "/components/DashboardState.qml"
text = open(state, encoding="utf-8").read()
open(state, "w", encoding="utf-8").write("import QtQuick\nimport qs.services\n" + text)
add(root + "/modules/lock/center/InputField.qml", """
    IpcHandler {
        target: "testPassword"
        // Every screen has a field; the first one answers
        enabled: false
        Component.onCompleted: enabled = Notifs.testFields++ === 0
        function start(): void { root.pam.buffer = "abcdefgh"; }
        // Deletes the last character and types the next before it has faded out
        function correct(): void {
            testTimer.leaving = charList.itemAtIndex(7).children[0];
            root.pam.buffer = "abcdefg";
            testTimer.start();
        }
        function left(): real { return testTimer.left; }
        function clear(): void { root.pam.buffer = ""; }
    }
    Timer {
        id: testTimer
        property var leaving
        property real left: -1
        interval: 5
        onTriggered: {
            root.pam.buffer = "abcdefgi";
            left = leaving?.opacity ?? 0;
        }
    }
""")
# Behind a VPN: the first service refuses, and at first nothing else answers either
weather = root + "/services/Weather.qml"
text = open(weather, encoding="utf-8").read()
open(weather, "w", encoding="utf-8").write(text.replace("Requests.get(", "testGet(").replace("interval: retryDelay", "interval: 300"))
add(weather, """
    property int testAsked
    function testGet(url: string, done: var, failed: var): void {
        testAsked++;
        const day = "2026-01-01";
        if (url.includes("ipinfo.io") || testAsked < 6)
            failed?.("429");
        else if (url.includes("bigdatacloud"))
            done(JSON.stringify({ latitude: 30, longitude: 31, city: "Cairo" }));
        else
            done(JSON.stringify({
                current: { weather_code: 0, temperature_2m: 21, apparent_temperature: 20, relative_humidity_2m: 40, wind_speed_10m: 5, is_day: 1 },
                daily: { time: [day], weather_code: [0], temperature_2m_max: [25], temperature_2m_min: [12], sunrise: [day + "T06:50"], sunset: [day + "T17:05"] },
                hourly: { time: [], temperature_2m: [], precipitation_probability: [], weather_code: [] }
            }));
    }
    IpcHandler {
        target: "testWeather"
        function get(): string { return root.city + " " + root.temp; }
    }
""")
add(root + "/services/Notifs.qml", """
    property int testTab
    property int testFields
    IpcHandler {
        target: "testTabs"
        function go(tab: int): void { root.testTab = tab; }
    }
    IpcHandler {
        target: "testBar"
        function edge(edge: int): void { GlobalConfig.bar.positioningEdge = edge; }
        function pin(id: string): void { OpenApps.togglePin(id); }
        function apps(): string { return OpenApps.list.map(a => OpenApps.nameOf(a) + (a.pinned ? "*" : "") + a.windows.length).join(", "); }
        function selected(): string { return OpenApps.selected; }
    }
    IpcHandler {
        target: "testNotifs"
        function use(): bool { return root.activate(root.list[0]); }
        function saved(): int { return root.count; }
    }
""")
P
python3 "$T/handlers.py" "$T/shell" || exit 1

export QML2_IMPORT_PATH="$DIR/build/qml" QML_IMPORT_PATH="$DIR/build/qml" NO_COLOR=1
quickshell -p "$T/shell" -n >"$T/log" 2>&1 & QS=$!; PIDS+=("$QS")
ipc() { timeout 10 quickshell -p "$T/shell" ipc call "$@" 2>&1; }

# Problems logged since the last call. What only a real computer can offer
# (graphics card, sound, system services, Hyprland's own protocols) is not one.
SEEN=0; PICTURE=0
problems() {
    local total; total=$(wc -l < "$T/log")
    sed -n "$((SEEN + 1)),${total}p" "$T/log" | sed 's/\x1b\[[0-9;]*m//g' \
        | grep -E 'ERROR|FATAL| scene: |TypeError|ReferenceError|is not a type|Unable to assign|Cannot assign' \
        | grep -vE 'wayland\.buffer|pipewire|scene: QML FileView .*File does not exist' | cut -c1-220 | sort -u
    return 0
}
picture() { # $1=name
    PICTURE=$((PICTURE + 1))
    [[ -z "${SHELL_START_KEEP:-}" ]] || grim "$SHELL_START_KEEP/$(printf '%02d' "$PICTURE")-${1//[^a-zA-Z0-9]/_}.png"
}
check() { # $1=name
    local found; found="$(problems)"; SEEN=$(wc -l < "$T/log")
    if ! kill -0 "$QS" 2>/dev/null; then
        echo "  FAIL $1: the shell stopped"; tail -n 15 "$T/log"; exit 1
    elif [[ -n "$found" ]]; then
        echo "  FAIL $1"; while IFS= read -r l; do echo "       $l"; done <<<"$found"; FAIL=1
    else
        echo "  PASS $1"
    fi
}

wait_for quickshell -p "$T/shell" ipc show || { check "the shell starts"; echo "  FAIL the shell does not answer"; tail -n 15 "$T/log"; exit 1; }
sleep 3; picture "desktop"; check "the shell starts"
ipc hypr listSpecialWorkspaces >/dev/null

# Windows keep clear of the bar, on every edge, and of the border on the others.
# Sway tells which part of each screen is left for windows.
free_area() {
    swaymsg -s "$(echo "$T"/run/sway-ipc.*)" -t get_workspaces -r | python3 -c '
import json, sys
screens = int(sys.argv[1]); spaces = [w["rect"] for w in json.load(sys.stdin)]
gaps = {(r["x"] % 1280, 1280 - r["x"] % 1280 - r["width"], r["y"], 720 - r["y"] - r["height"]) for r in spaces}
print(*gaps.pop() if len(spaces) == screens and len(gaps) == 1 else ["screens differ", spaces])' "$SCREENS"
}
bar_on() { # $1=edge number: left, right, top, bottom
    local gaps; read -ra gaps <<<"$(free_area)"; FREE="${gaps[*]}"
    [[ ${#gaps[@]} -eq 4 ]] || return 1
    local i; for i in 0 1 2 3; do
        if [[ $i == "$1" ]]; then ((gaps[i] >= 40)); else ((gaps[i] > 0 && gaps[i] < 30)); fi || return 1
    done
}
for edge in 1 2 3 0; do
    ipc testBar edge "$edge" >/dev/null
    wait_for bar_on "$edge" || { echo "  FAIL bar on edge $edge: free space left, right, top, bottom is $FREE"; FAIL=1; }
done
sleep 0.5; check "space at the screen edges"
# Before anything that shows the weather is opened, which asks again
found="$(ipc testWeather get)"
[[ "$found" == "Cairo 21°C" ]] || { echo "  FAIL no weather after the first service refused: $found"; FAIL=1; }

exec 7> >(exec python3 "$DIR/tests/shell_start/mouse.py" $((1280 * SCREENS)) 720 2>&1); PIDS+=($!)
mapfile -t drawers < <(ipc drawers list | grep -E '^[a-zA-Z]+$' | grep -v '^launcher[A-Z]')
[[ ${#drawers[@]} -ge 7 ]] || { echo "  FAIL only ${#drawers[@]} panels found"; FAIL=1; }
for d in "${drawers[@]}"; do
    ipc drawers toggle "$d" >/dev/null; sleep 0.5
    said="$(reader names)" || { echo "  FAIL screen reader, $d: $said"; FAIL=1; }
    if [[ "$d" == dashboard ]]; then for t in 0 1 2 3 4; do ipc testTabs go "$t" >/dev/null; sleep 0.4; picture "dashboard $t"; check "dashboard, tab $((t + 1))"; done; fi
    if [[ "$d" == launcher ]]; then
        for t in testing '>' '>calc 1+1' '>scheme ' '>variant '; do
            ipc testSearch type "$t" >/dev/null; sleep 0.7; rows="$(ipc testSearch rows)"
            [[ "$rows" =~ ^[1-9] || "$t" == '>scheme ' ]] || { echo "  FAIL launcher: \"$t\" finds nothing ($rows)"; FAIL=1; }
            picture "launcher $t"
            check "launcher: $t"
        done
        ipc testSearch type "" >/dev/null
    fi
    if [[ "$d" == session ]]; then
        # Log out: the first tile
        echo "1223 168" >&7; sleep 1.2; echo "600 360" >&7
        grep -q 'HINT Log out' "$T/log" || { echo "  FAIL no hint when the mouse rests on a button"; FAIL=1; }
    fi
    picture "panel $d"
    ipc drawers toggle "$d" >/dev/null; sleep 0.2; check "panel: $d"
done

# Open and pinned apps: only there when someone adds them
printf '[Desktop Entry]\nType=Application\nName=Terminal\nExec=true\nIcon=utilities-terminal\nStartupWMClass=kitty\n' > "$XDG_DATA_HOME/applications/kitty.desktop"
printf '[Desktop Entry]\nType=Application\nName=Pinned one\nExec=true\nIcon=folder\n' > "$XDG_DATA_HOME/applications/pinned.desktop"
hyprctl test open 2 >/dev/null
ipc testBar pin pinned >/dev/null; ipc testBar pin gone >/dev/null
apps_are() { said="$(ipc testBar apps)"; [[ "$said" == "$1" ]]; }
wait_for apps_are "Pinned one*0, Terminal2" || { echo "  FAIL apps in the bar: $said"; FAIL=1; }
ipc layout add apps shell end 0 >/dev/null; ipc layout edit on >/dev/null; sleep 0.8
at="$(ipc layout targets | python3 -c '
import json, sys
found = [i for t in json.load(sys.stdin) for i in t["items"] if i["type"] == "apps"]
print(*(round(v) for v in (found[0]["x"] + found[0]["w"] / 2, found[0]["y"] + found[0]["h"] * 3 / 4)) if found else "")')"
ipc layout edit off >/dev/null; sleep 0.5
if [[ -n "$at" ]]; then
    echo "$at" >&7; sleep 1; picture "apps in the bar"
    [[ "$(ipc testBar selected)" == kitty ]] || { echo "  FAIL no details of an app under the mouse at $at"; FAIL=1; }
    echo "600 360" >&7; sleep 0.5
else
    echo "  FAIL the apps are not in the bar"; FAIL=1
fi
hyprctl test close 2 >/dev/null
wait_for apps_are "Pinned one*0, Terminal1" || { echo "  FAIL a closed window stays among the apps: $said"; FAIL=1; }
check "apps in the bar"

while read -r p; do
    ipc layout popover "$p" >/dev/null; sleep 0.3; picture "popout $p"; check "popout: $p"
done < <(grep -oP '^\s+name: "\K[a-z]+' "$SHELL_DIR/modules/bar/popouts/Content.qml" | sort -u)
ipc layout popover "" >/dev/null

for w in cheatsheet displays; do ipc "$w" open >/dev/null; sleep 1; picture "window $w"; ipc "$w" close >/dev/null; check "window: $w"; done
ipc layout edit on >/dev/null; sleep 0.8; picture "arrange"; ipc layout edit off >/dev/null; check "arranging widgets"
ipc toaster error Title Text error >/dev/null
timeout 5 busctl --address="$DBUS_SESSION_BUS_ADDRESS" call org.freedesktop.Notifications /org/freedesktop/Notifications \
    org.freedesktop.Notifications Notify 'susssasa{sv}i' test 0 "" Title Text 2 ok OK 0 4000 >/dev/null || { echo "  FAIL notifications are not accepted"; FAIL=1; }
sleep 1; picture "message"; check "a message and a notification"
notif() { timeout 5 busctl --address="$DBUS_SESSION_BUS_ADDRESS" call org.freedesktop.Notifications /org/freedesktop/Notifications org.freedesktop.Notifications "$@"; }
notif Notify 'susssasa{sv}i' test 0 "" Clicked Text 2 default Open 0 9000 >/dev/null; sleep 0.4
before="$(ipc testNotifs saved)"; ipc testNotifs use >/dev/null; sleep 0.8; after="$(ipc testNotifs saved)"
[[ "$before" =~ ^[1-9] && "$after" == "$before" ]] || { echo "  FAIL a clicked notification left the history ($before, then $after)"; FAIL=1; }
id="$(notif Notify 'susssasa{sv}i' test 0 "" Withdrawn Text 0 0 9000 | cut -d' ' -f2)"; sleep 0.4
notif CloseNotification u "$id" >/dev/null; sleep 0.8
[[ "$(ipc testNotifs saved)" == "$before" ]] || { echo "  FAIL a notification that the app took back is still there"; FAIL=1; }
check "a clicked and a withdrawn notification"
# The cards stand still while the panel opens, also in an order of one's own
ipc testUtilities reorder >/dev/null; sleep 0.2
ipc drawers toggle utilities >/dev/null; sleep 1; heights="$(ipc testUtilities seen)"; picture "utilities reordered"; ipc drawers toggle utilities >/dev/null; sleep 0.4
[[ "$heights" =~ ^[0-9]+$ ]] || { echo "  FAIL the utilities panel changes its height while opening: $heights"; FAIL=1; }
check "opening reordered cards"
ipc lock lock >/dev/null; sleep 1.5; locked="$(ipc lock isLocked)"; picture "lock"
ipc testPassword start >/dev/null; sleep 0.8; ipc testPassword correct >/dev/null; sleep 0.5; left="$(ipc testPassword left)"; picture "lock password"; ipc testPassword clear >/dev/null
# A dot that is still fading takes up space, so the new one would stand apart
[[ "$left" == 0 ]] || { echo "  FAIL a deleted password dot stays while the next is typed: $left"; FAIL=1; }
ipc lock unlock >/dev/null; sleep 0.8
[[ "$locked" == true ]] || { echo "  FAIL the screen did not lock: $locked"; FAIL=1; }
check "lock screen"

# The last window of a workspace closes and the focus goes elsewhere
for ((i = 0; i < 8; i++)); do
    hyprctl test open 2 >/dev/null; hyprctl test focus "$SCREENS" >/dev/null; sleep 0.15
    ipc drawers toggle dashboard >/dev/null
    hyprctl test close 2 >/dev/null; ((i % 2)) && sleep 0.1; hyprctl test focus 1 >/dev/null; sleep 0.1
done
check "closing the last window of a workspace"

if [[ "$SCREENS" -gt 1 ]]; then
    screen() { swaymsg -s "$(echo "$T"/run/sway-ipc.*)" output HEADLESS-2 "$1" >/dev/null || { echo "  FAIL cannot switch the screen"; FAIL=1; }; }
    for first in shell screen shell screen; do # Either may notice it first
        ipc drawers toggle dashboard >/dev/null
        if [[ "$first" == shell ]]; then hyprctl test unplug 2 >/dev/null; screen disable; else screen disable; hyprctl test unplug 2 >/dev/null; fi
        sleep 0.7; check "a screen is switched off ($first first)"
        hyprctl test plug 2 >/dev/null; screen enable
        sleep 1.2; picture "screen back"; check "a screen is switched on"
        wait_for bar_on 0 || { echo "  FAIL space at the edges after a screen came back: $FREE"; FAIL=1; }
    done
fi

ipc nexus open >/dev/null; sleep 1.5; check "settings window"
# "page sub name" for every settings page, in the order of the registry
while read -r page sub name; do
    # It closes itself without a device, and there is no Bluetooth here
    [[ "$name" == BtDeviceInfo ]] && continue
    ipc testPages go "$page" "$sub" >/dev/null; sleep 0.35; picture "settings $name"; check "settings: $name"
    said="$(reader names)" || { echo "  FAIL screen reader, $name: $said"; FAIL=1; }
done < <(awk '/StackPage \{/ {p++; s = 0} p && /^ +[A-Z][A-Za-z]+ \{\}$/ && !/PlaceholderComp/ {print p - 1, s++, $1}' "$SHELL_DIR/modules/nexus/PageCompRegistry.qml")

# A result of the search that is folded away, and a link to a sub-page
ipc testPages find launcher "Vim keys" >/dev/null; sleep 1.5; picture "settings search result"
grep -q UNFOLDED "$T/log" || { echo "  FAIL a search result stays hidden under More options"; FAIL=1; }
ipc testPages link barClock >/dev/null; sleep 1; at="$(ipc testPages at)"
[[ "$at" == taskbar4 ]] || { echo "  FAIL a link between pages leads to $at"; FAIL=1; }
check "settings: search result and link"
if [[ -n "$READER" ]]; then
    reader press "Workspaces & overview" >/dev/null; sleep 0.8; at="$(ipc testPages at)"
    [[ "$at" == workspaces ]] || { echo "  FAIL a screen reader cannot press a button: $at"; FAIL=1; }
    check "pressing a button with a screen reader"
else
    echo "  SKIP screen reader: at-spi2-core or python-gobject is missing"
fi

# The shell dies while the screen is locked and dimmed. The screen stays locked,
# so the next shell has to ask for the password and bring the brightness back.
ipc lock lock >/dev/null; sleep 1; touch "$TEST_LOCKED"
kill -KILL "$QS"; wait "$QS" 2>/dev/null
echo '{"HEADLESS-1": 0.6}' > "$XDG_RUNTIME_DIR/caelestia-dim.json"; rm -f "$T/brightness"
quickshell -p "$T/shell" -n >>"$T/log" 2>&1 & QS=$!; PIDS+=("$QS")
locked_again() { [[ "$(ipc lock isLocked)" == true ]]; }
wait_for locked_again || { echo "  FAIL not locked again after a crash"; FAIL=1; }
wait_for grep -qs '^60%$' "$T/brightness" || { echo "  FAIL the brightness did not come back after a crash"; FAIL=1; }
sleep 1; picture "locked again"; check "locking again after a crash"
[[ "$(<"$XDG_RUNTIME_DIR/caelestia-dim.json")" == "{}" ]] || { echo "  FAIL the old brightness is still remembered"; FAIL=1; }

# Sway sometimes ends the connection here, over checks that Hyprland does not have (S6 in
# docs/ROADMAP.md). Only those two errors are let through, so this comes last.
if [[ "$SCREENS" -gt 1 ]]; then
    hyprctl test unplug 2 >/dev/null; screen disable; sleep 0.7; hyprctl test plug 2 >/dev/null; screen enable; sleep 1.2
    if ! kill -0 "$QS" 2>/dev/null && tail -n +"$((SEEN + 1))" "$T/log" | grep -qE ': error [23]: (committed surface dimensions do not match|session lock surface already created)'; then
        echo "  KNOWN a screen switched while locked: stopped by Sway (S6)"
    else
        check "a screen is switched off and on while locked"
        [[ "$(ipc lock isLocked)" == true ]] || { echo "  FAIL switching a screen unlocked the shell"; FAIL=1; }
        picture "screen back while locked"
    fi
fi
[[ -n "${SHELL_START_KEEP:-}" ]] && cp "$T/log" "$T/asked" "$SHELL_START_KEEP/"
exit "$FAIL"
