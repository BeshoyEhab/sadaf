#!/usr/bin/env bash
# Starts the whole shell on an invisible screen and fails when anything logs a QML error.
# A run may take 7 minutes, so there are three, each with a shell of its own:
#   shell_start_test.sh    the first start, the taskbar, its icons and every panel
#   shell_windows_test.sh  popouts, windows, arranging widgets, the lock screen, settings
#   shell_looks_test.sh    emojis, sizes, hovering, looks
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
for c in sway quickshell dbus-daemon busctl python3 unshare grim; do command -v "$c" >/dev/null || missing+=("$c"); done
[[ -d "$DIR/build/qml/Caelestia" ]] || missing+=("the built plugin")
if [[ ${#missing[@]} -gt 0 ]]; then
    [[ -n "${SHELL_START_REQUIRED:-}" ]] && { echo "  FAIL missing: ${missing[*]}"; exit 1; }
    echo "  SKIP missing: ${missing[*]}"; exit 0
fi

# The real desktop comes first: several of these at once made it slow
renice -n 10 $$ >/dev/null 2>&1

# Second round, without network where the system allows it
if [[ -z "${SHELL_START_INSIDE:-}" ]]; then
    T="$(mktemp -d "${TMPDIR:-/tmp}/shell-start-XXXXXX")"; trap 'rm -rf "$T"' EXIT
    net=(); unshare -rn true 2>/dev/null && net=(unshare -rn)
    SHELL_START_INSIDE="$T" timeout -k 5 420 "${net[@]}" bash "${BASH_SOURCE[0]}"
    exit $?
fi

T="$SHELL_START_INSIDE"; FAIL=0; PIDS=()
# shellcheck disable=SC2329 # called by the trap
stop() { local i; for ((i = ${#PIDS[@]} - 1; i >= 0; i--)); do kill "${PIDS[i]}" 2>/dev/null; done; wait 2>/dev/null; }
trap stop EXIT
wait_for() { local i; for ((i = 0; i < 100; i++)); do "$@" >/dev/null 2>&1 && return 0; sleep 0.1; done; return 1; }

mkdir -p "$T/bin" "$T/run" "$T/home" "$T/cameras"; chmod 700 "$T/run"
unset DISPLAY WAYLAND_DISPLAY HYPRLAND_INSTANCE_SIGNATURE SWAYSOCK DBUS_SESSION_BUS_ADDRESS
SCREENS="${SHELL_START_SCREENS:-1}"
export HOME="$T/home" XDG_RUNTIME_DIR="$T/run" XDG_CONFIG_HOME="$T/home/.config" XDG_STATE_HOME="$T/home/.local/state" \
    XDG_CACHE_HOME="$T/home/.cache" XDG_DATA_HOME="$T/home/.local/share" XDG_CURRENT_DESKTOP=Hyprland LC_ALL=C.UTF-8 \
    TEST_LOCKED="$T/locked" TEST_SCREEN="$(seq -s, -f HEADLESS-%g "$SCREENS")" DBUS_SYSTEM_BUS_ADDRESS="unix:path=$T/run/system-bus"
for c in systemctl loginctl nmcli bluetoothctl sudo pkexec ddcutil gsettings dconf pkill killall app2unit \
    xdg-open wpctl pactl powerprofilesctl hyprsunset hyprpicker checkupdates yay paru reboot poweroff asdbctl rfkill mpvpaper swappy wl-copy wtype notify-send; do
    printf '#!/bin/sh\nexit 0\n' > "$T/bin/$c"
done
# A backlight at 20%
printf '#!/bin/sh\ncase "$1" in g) echo 20;; m) echo 100;; s) echo "$2" >> "%s/brightness";; esac\n' "$T" > "$T/bin/brightnessctl"
cat > "$T/sadaf" <<'X' # Stands in for scripts/sadaf
#!/bin/sh
case "$*" in
    "scheme get"*) printf 'test\nplain\ntonalspot\n' ;;
    "scheme list"*) echo '{"test": {"plain": {"primary": "aabbcc", "surface": "112233"}}}' ;;
    settings*) exec "$TEST_COMMAND" "$@" ;; # Only files in this HOME
esac
X
export TEST_COMMAND="$DIR/shell/scripts/sadaf"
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
# Whatever a test presses, this is all that shutting down does here
printf '#!/bin/sh\necho "$(date +%%s)" >> "%s/off"\n' "$T" > "$T/bin/shut-down"; chmod +x "$T/bin/shut-down"
echo '{"session": {"commands": {"shutdown": ["'"$T"'/bin/shut-down"]}, "shutdownDelay": 3}, "appearance": {"anim": {"durations": {"scale": 0.1}}, "highContrast": '"${SHELL_START_CONTRAST:-false}"', "font": {"scale": '"${SHELL_START_TEXT:-1}"'}}}' > "$XDG_CONFIG_HOME/caelestia/shell.json"
printf '[Desktop Entry]\nType=Application\nName=Testing App\nExec=true\n' > "$XDG_DATA_HOME/applications/testing.desktop"

cat > "$T/bus.conf" <<X
<busconfig><type>session</type><listen>unix:path=$T/run/bus</listen>
<policy context="default"><allow send_destination="*" eavesdrop="true"/><allow eavesdrop="true"/><allow own="*"/></policy></busconfig>
X
dbus-daemon --config-file="$T/bus.conf" --nofork >"$T/bus.log" 2>&1 & PIDS+=($!)
export DBUS_SESSION_BUS_ADDRESS="unix:path=$T/run/bus"
# A system bus of our own, with nothing but Bluetooth on it
if python3 -c 'import gi' 2>/dev/null; then
    sed "s|$T/run/bus|$T/run/system-bus|" "$T/bus.conf" > "$T/system.conf"
    dbus-daemon --config-file="$T/system.conf" --nofork >"$T/system.log" 2>&1 & PIDS+=($!)
    wait_for test -S "$T/run/system-bus"
    python3 "$DIR/tests/shell_start/fake_bluez.py" >"$T/bluez.log" 2>&1 & PIDS+=($!)
fi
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
    echo 'for_window [title="^Welcome$"] floating enable' # As rules.lua does, so that its own size counts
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
install -m 755 "$T/sadaf" "$T/shell/scripts/sadaf"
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
    property var testCards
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
        function find(id: string, label: string): void { testCards = null; gotoRow({ page: locate(id).page, subs: [], label }); }
        function reveal(title: string): bool { return testCards?.(title) ?? false; } // Not before the page is made again
        function link(place: string): void { testCards = null; visitPlace(place); }
        function at(): string { return PageRegistry.pages[currentPageIdx].id + subPageIdxStack.join(); }
    }
""")
add(root + "/services/SavedSettings.qml", """
    IpcHandler {
        target: "testSaved"
        function save(): void { root.save(true); }
        function keep(name: string): void { root.keepLook(name); }
        function open(path: string): void { root.open(path); }
        function load(everything: bool): void { root.load(everything); }
        function undo(): void { root.undo(); }
        function state(): string { return root.busy ? "busy" : root.error || root.savedTo || root.opened?.kind || "nothing"; }
    }
""")
desktop = root + "/modules/background/Background.qml"
text = open(desktop, encoding="utf-8").read()
open(desktop, "w", encoding="utf-8").write(text.replace("        FileView {\n            id: clockPosFile", """        IpcHandler {
            target: "testClock-" + win.modelData?.name
            function moved(): string { return clockPos.custom + " " + clockPos.dx + " " + clockPos.dy; }
        }

        FileView {
            id: clockPosFile"""))
card = root + "/modules/welcome/WelcomeCard.qml"
text = open(card, encoding="utf-8").read()
open(card, "w", encoding="utf-8").write(text.replace("    StyledFlickable {\n", "    StyledFlickable {\n        onHiddenChanged: Welcome.hidden = hidden\n        readonly property real hidden: Math.max(0, Math.round(contentHeight - height))\n"))
add(root + "/services/Welcome.qml", "    property real hidden: -1\n")
window = root + "/modules/welcome/WelcomeWindow.qml"
text = open(window, encoding="utf-8").read()
open(window, "w", encoding="utf-8").write(text.replace("    IpcHandler {\n", "    IpcHandler {\n        function hidden(): real { return Welcome.hidden; }\n"))
add(root + "/services/InUse.qml", """
    IpcHandler {
        target: "testInUse"
        function seen(): string { return root.active.map(u => u.kind + "=" + u.apps.join("+")).join(" ") || "nothing"; }
    }
""")
used = root + "/services/InUse.qml"
text = open(used, encoding="utf-8").read()
open(used, "w", encoding="utf-8").write(text.replace("        id: cameras\n", "        id: cameras\n        folder: '" + root.rsplit("/", 1)[0] + "/cameras'\n"))
core = root + "/modules/widgets/WidgetHostCore.qml"
text = open(core, encoding="utf-8").read()
open(core, "w", encoding="utf-8").write(text.replace("        const widget = component", "        console.info('WIDGET MADE', item.type);\n        const widget = component"))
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
add(root + "/modules/nexus/pages/wallandstyle/LooksPage.qml", """
    Component.onCompleted: nState.testCards = title => showCard(root, title)
    property string lastPlace
    function showCard(item: var, title: string): bool {
        if (item.title === title && item !== root && item.visible) {
            let view = item;
            while (view && view.contentY === undefined)
                view = view.parent;
            const y = item.mapToItem(view.contentItem, 0, 0).y;
            view.contentY = Math.max(0, Math.min(view.contentHeight - view.height, y - 20));
            // A new page has no size at first, and scrolling then leads past the card
            const place = `${title} ${y} ${view.height} ${view.contentHeight}`, rests = place === lastPlace;
            lastPlace = place;
            return rests;
        }
        return [...item.children].some(c => showCard(c, title));
    }
""")
add(root + "/modules/nexus/common/PlaceMap.qml", """
    IpcHandler {
        target: "testMap"
        // The middle of something on the map, and where a place is, in the window
        function middle(name: string): string {
            const a = root.areaOf(name), p = root.mapToItem(null, a.x + a.width / 2, a.y + a.height / 2);
            return Math.round(p.x) + " " + Math.round(p.y);
        }
        function spot(x: real, y: real): string {
            const p = root.mapToItem(null, x * root.width, y * root.height);
            return Math.round(p.x) + " " + Math.round(p.y);
        }
    }
""")
add(root + "/modules/surfaces/SurfaceLayout.qml", """
    IpcHandler {
        target: "testWindows"
        function moveWindows(x: real, y: real): void {
            GlobalConfig.layout.surfaces = SurfaceLayout.layout.surfaces.map(s => s.kind === "window" ? Object.assign({}, s, { place: { x, y } }) : s);
        }
        function at(x: real, y: real): string {
            const w = root.windowAreas.find(({ area: a }) => x > a.x && y > a.y && x < a.x + a.width && y < a.y + a.height);
            return w ? root.itemsFor(w.owner.surface, "")[0].type : "nothing";
        }
    }
""")
add(root + "/modules/bar/popouts/ClipWrapper.qml", """
    property real testGap
    FrameAnimation {
        running: root.visible && !root.content.isDetached
        onTriggered: root.testGap = Math.max(root.testGap, Math.abs(root.edge === "left" ? root.x : root.edge === "top" ? root.y : root.edge === "right" ? root.parent.width - root.x - root.width : root.parent.height - root.y - root.height))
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
add(root + "/modules/dashboard/Tabs.qml", """
    IpcHandler {
        target: "testLine"
        // How far the line is from the middle of the open tab
        function off(): int {
            const tab = bar.itemAt(root.dashState.currentTab);
            return Math.round(Math.abs(indicator.x + indicator.width / 2 - tab.x - tab.width / 2)) + (indicator.width > 10 ? 0 : 1000);
        }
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
        function open(): string {
            const v = Visibilities.screens.get("HEADLESS-1");
            return ["bar", "dashboard", "launcher", "osd", "session", "sidebar", "utilities"].filter(n => v[n]).join(" ") || "nothing";
        }
        function set(panel: string, option: string, value: string): void {
            GlobalConfig[panel][option] = value === "true" ? true : value === "false" ? false : /^\\d+(\\.\\d+)?$/.test(value) ? +value : value;
        }
        // Name, middle and size of the open popout
        function popout(): string {
            const panels = shellWindow().interactionWrapper.panels, p = panels.popoutsWrapper;
            return [panels.popouts.currentName || "none", panels.x + p.x + p.width / 2, panels.y + p.y + p.height / 2, p.width, p.height].map(v => v > 0 ? Math.round(v) : v).join(" ");
        }
        // Opens a panel as Settings does while its size is changed
        function resize(panel: string, knob: string, value: real): void { PanelSizes.set(panel, knob, value); }
        function usualSize(panel: string): void { PanelSizes.reset(panel); PanelSizes.show(panel); }
        function resized(): void { PanelSizes.stop(); }
        function sizeAll(size: string): void { PanelSizes.setAll(size); }
        function tab(): int { return shellWindow().interactionWrapper.panels.dashboard.dashState.currentTab; }
        // How long a popout stays once the mouse has left the bar
        function watch(): void {
            const i = shellWindow().interactionWrapper;
            let left = 0;
            i.hoveredChanged.connect(() => { if (!i.containsMouse) left = Date.now(); });
            i.popouts.hasCurrentChanged.connect(() => { if (!i.popouts.hasCurrent) console.log("STAYED", Date.now() - left); });
        }
        function extent(panel: string): string {
            PanelSizes.show(panel); // Or a slow computer measures it while it closes
            const p = shellWindow().interactionWrapper.panels, f = p.item(panel);
            return [f.width, f.height, p.x + f.x, p.y + f.y, shellWindow().width, shellWindow().height].map(Math.round).join(" ");
        }
        function barEdge(): string { return PanelPlaces.barEdge; }
        function placeOf(panel: string): string { return PanelPlaces.places[panel]; }
        function hovered(): bool { return shellWindow().interactionWrapper.bar.isHovered; }
        // The furthest the popout was from the bar, or under it, since the last call
        function gap(): real {
            const p = shellWindow().interactionWrapper.panels.popoutsWrapper, worst = p.testGap;
            p.testGap = 0;
            return Math.round(worst);
        }
        function restore(): void {
            for (const n of PanelPlaces.names)
                GlobalConfig[n].hoverEdge = "";
        }
        function shared(panel: string): bool {
            return PanelPlaces.names.some(n => n !== panel && n !== "session" && PanelPlaces.places[n] === PanelPlaces.places[panel]);
        }
        function places(panel: string): string {
            return PanelPlaces.placesFor(panel).join(" ");
        }
        // Puts a panel somewhere; returns a point in its hover area
        function place(panel: string, where: string): string {
            GlobalConfig[panel].showOnHover = true;
            PanelPlaces.move(panel, where);
            const w = shellWindow();
            const a = w.interactionWrapper.area(panel), W = w.width, H = w.height;
            const edge = PanelPlaces.edge(panel);
            const x = edge === "left" ? a.x + 2 : edge === "right" ? a.x + a.width - 3 : a.x + a.width / 2;
            const y = edge === "top" ? a.y + 2 : edge === "bottom" ? a.y + a.height - 3 : a.y + a.height / 2;
            return `${Math.round(x)} ${Math.round(y)}`;
        }
        // A point over the windows that no panel covers
        function away(): string {
            const w = shellWindow(), i = w.interactionWrapper;
            for (const x of [640, 150, 1130])
                for (const y of [360, 50, 670])
                    if (!PanelPlaces.names.some(n => i.near(n, x, y) || i.onPanel(n, x, y, 30)))
                        return `${x} ${y}`;
            // A large panel leaves little room
            for (let x = 1270; x > 80; x -= 10)
                for (let y = 10; y < 720; y += 50)
                    if (!PanelPlaces.names.some(n => i.near(n, x, y) || i.onPanel(n, x, y, 30)))
                        return `${x} ${y}`;
            return "none";
        }
        // Whether it stands open on the screen, against its edge
        function stands(panel: string): string {
            const panels = shellWindow().interactionWrapper.panels, f = panels.frame(panel), edge = PanelPlaces.edge(panel);
            if (panels.shown(panel) < 0.98)
{
                // Everything that decides about it, for the failures that only GitHub sees
                const i = shellWindow().interactionWrapper, v = Visibilities.screens.get("HEADLESS-1"), p = panels.item(panel);
                return `is not open (${panels.shown(panel)}; asked for: ${v[panel]}, active: ${p.shouldBeActive}, laid out: ${p.laidOut}, by key: ${i.isByKey(panel)}, latest: ${panels.latest}, covered: ${panels.covered}, mouse: ${i.containsMouse} ${Math.round(i.mouseX)},${Math.round(i.mouseY)}, same screen: ${Visibilities.getForActive() === v}, open: ${open()})`;
            }
            if (f.width < 40 || f.height < 40)
                return `is only ${f.width}x${f.height}`;
            // Large text can make one larger than this small screen, wherever it is
            const side = PanelPlaces.isSide(panel), W = panels.width + 6, H = panels.height + 6;
            if (f.x + f.width > W && (f.width < W || (!side && f.x > 0)) || f.y + f.height > H && (f.height < H || (side && f.y > 0)) || f.x < -6 && f.width < W || f.y < -6 && f.height < H)
                return `leaves the screen: ${f.x},${f.y} ${f.width}x${f.height}`;
            const gap = edge === "left" ? f.x : edge === "right" ? panels.width - f.x - f.width : edge === "top" ? f.y : panels.height - f.y - f.height;
            return Math.abs(gap - panels.push(panel)) < 6 ? "" : `is ${gap} away from the edge`;
        }
        function shellWindow(): var {
            return [...Visibilities.bars].find(b => b[0].name === "HEADLESS-1")[1].QsWindow.window;
        }
        function close(): void {
            const v = Visibilities.screens.get("HEADLESS-1");
            for (const n of ["dashboard", "launcher", "osd", "session", "sidebar", "utilities"])
                v[n] = false;
        }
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
# The first start: a welcome that stays away once it was closed
WELCOME="$XDG_STATE_HOME/caelestia/welcome"
welcome() { [[ "$(ipc welcome state) $(cat "$WELCOME")" == "$1" ]] || { echo "  FAIL welcome, $2: $(ipc welcome state), $(cat "$WELCOME")"; FAIL=1; }; }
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
if [[ "${SHELL_START_PART:-}" == looks ]]; then
    exec 7> >(exec python3 "$DIR/tests/shell_start/mouse.py" $((1280 * SCREENS)) 720 2>&1); PIDS+=($!)
    ipc welcome close >/dev/null; sleep 0.5
    # shellcheck source=tests/shell_start/emojis.sh
    . "$DIR/tests/shell_start/emojis.sh"
    # shellcheck source=tests/shell_start/sizes.sh
    . "$DIR/tests/shell_start/sizes.sh"
    # shellcheck source=tests/shell_start/popouts.sh
    . "$DIR/tests/shell_start/popouts.sh"
    # shellcheck source=tests/shell_start/looks.sh
    . "$DIR/tests/shell_start/looks.sh"
    [[ -n "${SHELL_START_KEEP:-}" ]] && cp "$T/log" "$SHELL_START_KEEP/"
    exit "$FAIL"
fi
if [[ "${SHELL_START_PART:-}" == windows ]]; then
    exec 7> >(exec python3 "$DIR/tests/shell_start/mouse.py" $((1280 * SCREENS)) 720 2>&1); PIDS+=($!)
    ipc welcome close >/dev/null; sleep 0.5
    # shellcheck source=tests/shell_start/windows.sh
    . "$DIR/tests/shell_start/windows.sh"
    [[ -n "${SHELL_START_KEEP:-}" ]] && cp "$T/log" "$T/asked" "$SHELL_START_KEEP/"
    exit "$FAIL"
fi
welcome "open no" "first start"; picture "welcome"
HIDDEN="$(ipc welcome hidden)"; [[ "${SHELL_START_TEXT:-1}" != 1 || "$HIDDEN" == 0 ]] || { echo "  FAIL welcome: $HIDDEN pixels do not fit in the window"; FAIL=1; }
if [[ -n "$READER" ]]; then
    PRESSED="$(reader press "Top")" # Saved a moment later, more on a busy computer
    wait_for grep -q '"positioningEdge": 2' "$XDG_CONFIG_HOME/caelestia/shell.json" || { echo "  FAIL welcome: the taskbar does not move ($PRESSED)"; FAIL=1; }
    sleep 0.5; picture "welcome, taskbar at the top"
    reader press "Left" >/dev/null; sleep 0.5
fi
ipc welcome close >/dev/null; sleep 0.3; welcome "closed yes" "after closing it"
check "welcome on the first start"
ipc hypr listSpecialWorkspaces >/dev/null

for edge in 1 2 3 0; do
    ipc testBar edge "$edge" >/dev/null
    wait_for bar_on "$edge" || { echo "  FAIL bar on edge $edge: free space left, right, top, bottom is $FREE"; FAIL=1; }
done
sleep 0.5; check "space at the screen edges"
# Before anything that shows the weather is opened, which asks again
found="$(ipc testWeather get)"
[[ "$found" == "Cairo 21°C" ]] || { echo "  FAIL no weather after the first service refused: $found"; FAIL=1; }

exec 7> >(exec python3 "$DIR/tests/shell_start/mouse.py" $((1280 * SCREENS)) 720 2>&1); PIDS+=($!)
# Which panels the mouse opens and closes, compared with a recording
if [[ "$SCREENS" == 1 && -z "${SHELL_START_TEXT:-}" ]]; then
    while read -r line; do
        [[ -z "$line" || "$line" == "#"* ]] && { [[ -n "${HOVER_RECORD:-}" ]] && echo "$line" >> "$HOVER_RECORD"; continue; }
        step="${line%% => *}"
        case "$step" in
            toggle*) ipc drawers toggle "${step#* }" >/dev/null ;;
            close) echo "640 361" >&7; sleep 0.2; ipc testBar close >/dev/null ;;
            set*) read -r _ panel option value <<<"$step"; ipc testBar set "$panel" "$option" "$value" >/dev/null ;;
            *) echo "$step" >&7 ;;
        esac
        sleep 0.35; now="$(ipc testBar open)"
        # A panel may still be on its way; a drag also needs the mouse to move
        for _ in {1..8}; do
            [[ -n "${HOVER_RECORD:-}" || "$step => $now" == "$line" ]] && break
            [[ "$step" =~ ^[0-9] ]] && echo "$step" >&7
            sleep 0.25; now="$(ipc testBar open)"
        done
        if [[ -n "${HOVER_RECORD:-}" ]]; then echo "$step => $now" >> "$HOVER_RECORD"
        elif [[ "$step => $now" != "$line" ]]; then echo "  FAIL mouse: \"$step\" leaves $now open, not ${line#* => }"; FAIL=1; fi
    done < "$DIR/tests/shell_start/hover_steps.txt"
    check "panels follow the mouse"
fi

mapfile -t drawers < <(ipc drawers list | grep -E '^[a-zA-Z]+$' | grep -v '^launcher[A-Z]')
[[ ${#drawers[@]} -ge 7 ]] || { echo "  FAIL only ${#drawers[@]} panels found"; FAIL=1; }
for d in "${drawers[@]}"; do
    ipc drawers toggle "$d" >/dev/null; sleep 0.5
    said="$(reader names)" || { echo "  FAIL screen reader, $d: $said"; FAIL=1; }
    if [[ "$d" == dashboard ]]; then for t in 0 1 2 3 4; do ipc testTabs go "$t" >/dev/null; sleep 0.4; picture "dashboard $t"; check "dashboard, tab $((t + 1))"; done
        # The line under the tabs, also when the dashboard opens again at another tab than the first
        ipc testTabs go 2 >/dev/null; sleep 0.5; line="$(ipc testLine off)"
        ipc drawers toggle dashboard >/dev/null; sleep 1; ipc drawers toggle dashboard >/dev/null; sleep 1; line+=" $(ipc testLine off)"
        [[ "$line" =~ ^[0-2]\ [0-2]$ ]] || { echo "  FAIL dashboard: the line is this far from its tab, before and after opening again: $line"; FAIL=1; }
    fi
    if [[ "$d" == launcher ]]; then
        for t in testing 'فثسفهىل' '>' '>calc 1+1' '>scheme ' '>variant '; do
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

# Every panel opens, stands on the screen and closes wherever it is put. Every fifth
# place, or a third of them (PLACES_PART=0, 1 or 2), or all (PLACES_ALL=1).
# With large text on two screens, so that this and the mouse steps are not in one run
if [[ "$SCREENS" != 1 || -n "${PLACES_ALL:-}${PLACES_PART:-}" ]]; then
nth=0; every=5; [[ -n "${PLACES_PART:-}" ]] && every=3; [[ -n "${PLACES_ALL:-}" ]] && every=1
for panel in dashboard launcher sidebar utilities session osd; do
    ipc testBar close >/dev/null
    for where in $(ipc testBar places "$panel"); do
        nth=$((nth + 1)); [[ $((nth % every)) == "${PLACES_PART:-0}" ]] || continue
        ipc testBar restore >/dev/null
        at="$(ipc testBar place "$panel" "$where")"
        # The popup leaves the hover area to a big panel at the same place
        [[ "$panel" == osd && "$(ipc testBar shared osd)" == true ]] && continue
        spot="$(ipc testBar away)"; [[ "$spot" == none ]] && spot="640 361"
        echo "$spot" >&7; sleep 0.25
        echo "$at" >&7
        for _ in {1..90}; do sleep 0.1; wrong="$(ipc testBar stands "$panel")"; [[ -z "$wrong" ]] && break; done
        [[ -n "${PLACES_PICTURES:-}" ]] && { sleep 0.6; grim "$PLACES_PICTURES/$panel-$where.png"; }
        [[ -z "$wrong" ]] || { echo "  FAIL $panel at $where $wrong"; FAIL=1; }
        spot="$(ipc testBar away)"
        [[ "$spot" == none ]] && { ipc testBar close >/dev/null; continue; } # It fills the screen
        echo "$spot" >&7
        for _ in {1..12}; do # Those two stay until a click elsewhere
            sleep 0.15; now="$(ipc testBar open)"; [[ "$now" == nothing || "$panel" =~ sidebar|launcher ]] && break
        done
        [[ "$panel" =~ sidebar|launcher || "$now" == nothing ]] || { echo "  FAIL $panel at $where leaves $now open"; FAIL=1; }
        ipc testBar close >/dev/null
    done
    ipc testBar restore >/dev/null
    [[ "$panel" =~ launcher|session ]] && ipc testBar set "$panel" showOnHover false >/dev/null
done
check "panels open at every place"
fi

# On every edge the whole bar is there, and the popouts open beside it
for edge in 1 2 3 0; do
    ipc testBar edge "$edge" >/dev/null; wait_for bar_on "$edge"; sleep 0.6
    ipc layout edit on >/dev/null; sleep 0.8; picture "arrange on edge $edge"
    said="$(ipc layout targets | python3 "$DIR/tests/shell_start/bar_widgets.py" "$edge" 1280 720)" || { echo "  FAIL bar on edge $edge: $said"; FAIL=1; }
    ipc layout edit off >/dev/null; sleep 0.4
    read -r x y <<<"${said##*$'\n'}"
    echo "$x $y" >&7; sleep 1.2; picture "bar on edge $edge"
    read -r name px py pw ph <<<"$(ipc testBar popout)"
    # Beside the bar, and in front of the icon as far as the screen allows
    if ((edge < 2)); then away=$((px - x)); along=$((py - y)); size=$pw; else away=$((py - y)); along=$((px - x)); size=$ph; fi
    ((size > 50 && ${away#-} < size / 2 + 60 && ${along#-} < 260)) || { echo "  FAIL bar on edge $edge: the popout $name of the icon at $x $y is at $px $py, $pw x $ph"; FAIL=1; }
    echo "600 360" >&7; sleep 0.7
    [[ "$(ipc testBar popout)" == none* ]] || { echo "  FAIL bar on edge $edge: the popout stays open"; FAIL=1; }
    check "bar on edge $edge"
done

# From a status icon into its popout, slowly, with a taskbar that hides: the popout stays until the mouse leaves it
ipc testBar set bar persistent false >/dev/null; sleep 0.6; echo "2 $y" >&7; sleep 0.8; echo "$x $y" >&7; sleep 1.2
read -r name px py pw ph <<<"$(ipc testBar popout)"; picture "popout of a hiding taskbar"
for ((i = 1; i <= 12; i++)); do echo "$((x + (px - x) * i / 12)) $((y + (py - y) * i / 12))" >&7; sleep 0.04; done
sleep 0.6
[[ "$name" != none && "$(ipc testBar popout)" == "$name "* ]] || { echo "  FAIL into a popout: $name became $(ipc testBar popout)"; FAIL=1; }
echo "900 200" >&7; sleep 0.8
[[ "$(ipc testBar popout)" == none* ]] || { echo "  FAIL into a popout: it stays open"; FAIL=1; }
ipc testBar set bar persistent true >/dev/null; sleep 0.6; check "the mouse can go into a popout"

# The menus of tray icons, at every edge: always right at the bar, also while they open and change
if python3 -c 'import gi' 2>/dev/null; then
    python3 "$DIR/tests/shell_start/fake_tray.py" >"$T/tray.log" 2>&1 & tray=$!; PIDS+=("$tray")
    for edge in 0 1 2 3; do
        ipc testBar edge "$edge" >/dev/null; sleep 1.2; ipc testBar gap >/dev/null
        ipc layout edit on >/dev/null; sleep 0.6
        read -r x y w h <<<"$(ipc layout targets | python3 -c 'import json, sys; print(*[round(i[k]) for t in json.load(sys.stdin) for i in t["items"] if i["type"] == "tray" for k in "xywh"][:4])')"
        ipc layout edit off >/dev/null; sleep 0.4
        for part in 1 3 1; do
            if ((edge < 2)); then echo "$((x + w / 2)) $((y + h * part / 4))" >&7; else echo "$((x + w * part / 4)) $((y + h / 2))" >&7; fi
            sleep 0.9; picture "tray menu $part on edge $edge"
            [[ "$(ipc testBar popout)" == traymenu* ]] || { echo "  FAIL tray, edge $edge: no menu at part $part: $(ipc testBar popout)"; FAIL=1; }
        done
        echo "600 360" >&7; sleep 0.9
        gap="$(ipc testBar gap)"; ((gap < 3)) || { echo "  FAIL tray, edge $edge: the menu was $gap away from the bar"; FAIL=1; }
        read -r name _ _ pw ph <<<"$(ipc testBar popout)"
        [[ "$name" == none && ("${pw%.*}" -le 0 || "${ph%.*}" -le 0) ]] || { echo "  FAIL tray, edge $edge: the menu stays, $name $pw x $ph"; FAIL=1; }
    done
    ipc testBar edge 0 >/dev/null; sleep 1; check "tray menus"
else
    tray=""
fi

# A widget in its own window at the edge where the taskbar hides: it gets the click, and the taskbar still opens beside it
ipc layout window clock >/dev/null; ipc testBar set bar positioningEdge 3 >/dev/null; ipc testBar set bar persistent false >/dev/null; sleep 1
ipc testWindows moveWindows 0.5 1 >/dev/null
sleep 1
[[ "$(ipc testWindows at 640 700)" == clock ]] || { echo "  FAIL own window: it is not at the bottom edge"; FAIL=1; }
echo "640 500" >&7; sleep 0.5; echo "640 718" >&7; sleep 0.8; picture "widget at the edge"
[[ "$(ipc testBar hovered)" == false ]] || { echo "  FAIL own window: the taskbar opens over the widget"; FAIL=1; }
echo "640 500" >&7; sleep 0.5; echo "200 718" >&7; sleep 0.8; picture "taskbar beside the widget"
[[ "$(ipc testBar hovered)" == true ]] || { echo "  FAIL own window: the taskbar does not open beside the widget"; FAIL=1; }
echo "640 400" >&7; sleep 0.5; ipc testBar set bar persistent true >/dev/null; ipc testBar edge 0 >/dev/null; ipc layout reset >/dev/null; sleep 1
check "a widget at the edge of the taskbar"

# Resting the mouse on something in a widget window opens its details, leaving closes them
hyprctl test open 2 >/dev/null
for widget in apps statusIcons ${tray:+tray}; do
    ipc layout window "$widget" >/dev/null; sleep 1
    window="$(ipc layout list | python3 -c 'import json, sys; print([s["id"] for s in json.load(sys.stdin)["surfaces"] if s["kind"] == "window"][-1])')"
    state() { ipc layout popoverStateOn "$window"; }
    echo "632 360" >&7; sleep 1; picture "details of $widget"
    [[ "$(state)" == open:* ]] || { echo "  FAIL widget window, $widget: hovering opens nothing ($(state))"; FAIL=1; }
    echo "640 420" >&7; sleep 0.5
    [[ "$(state)" == open:* ]] || { echo "  FAIL widget window, $widget: closes when the mouse goes into it"; FAIL=1; }
    if [[ "$widget" == apps ]]; then
        hyprctl test open 1 >/dev/null; sleep 0.6; picture "details of $widget, one more"
        [[ "$(state)" == open:* ]] || { echo "  FAIL widget window, $widget: closes when it grows"; FAIL=1; }
    fi
    echo "200 200" >&7; sleep 0.6
    [[ "$(state)" == closed* ]] || { echo "  FAIL widget window, $widget: stays when the mouse leaves"; FAIL=1; }
    ipc layout reset >/dev/null; sleep 0.6
done
[[ -z "$tray" ]] || kill "$tray"
hyprctl test close 1 >/dev/null; hyprctl test close 2 >/dev/null; sleep 0.3
check "details in a widget window"

# "Open settings" in a popout opens a real window, which SUPER+Q closes
if [[ -n "$READER" ]]; then
    settings_windows() { swaymsg -s "$(echo "$T"/run/sway-ipc.*)" -t get_tree -r | grep -c '"name": "Settings — '; }
    ipc layout popover inuse >/dev/null; sleep 0.8; reader press "Open settings" >/dev/null
    # The pages are compiled now, which takes a slow computer longer
    for i in {1..16}; do sleep 0.5; [[ "$(settings_windows)" == 1 && "$(ipc layout popoverState)" == closed* ]] && break; done
    picture "settings from a popout"
    [[ "$(settings_windows)" == 1 && "$(ipc layout popoverState)" == closed* ]] || { echo "  FAIL settings from a popout: $(settings_windows) windows, popout $(ipc layout popoverState)"; FAIL=1; }
    swaymsg -s "$(echo "$T"/run/sway-ipc.*)" '[title="^Settings"] kill' >/dev/null; sleep 0.6
    [[ "$(settings_windows)" == 0 ]] || { echo "  FAIL settings from a popout: the window does not close"; FAIL=1; }
    check "settings from a popout"
fi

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

[[ -n "${SHELL_START_KEEP:-}" ]] && cp "$T/log" "$T/asked" "$SHELL_START_KEEP/"
exit "$FAIL"
