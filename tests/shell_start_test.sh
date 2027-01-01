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
    if [[ "$d" == dashboard ]]; then for t in 0 1 2 3 4; do ipc testTabs go "$t" >/dev/null; sleep 0.4; picture "dashboard $t"; check "dashboard, tab $((t + 1))"; done; fi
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
    ipc layout popover inuse >/dev/null; sleep 0.8; reader press "Open settings" >/dev/null; sleep 1.5; picture "settings from a popout"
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

while read -r p; do
    ipc layout popover "$p" >/dev/null; sleep 0.3; picture "popout $p"; check "popout: $p"
done < <(grep -oP '^\s+name: "\K[a-z]+' "$SHELL_DIR/modules/bar/popouts/Content.qml" | sort -u)
ipc layout popover "" >/dev/null

for w in cheatsheet displays welcome; do
    ipc "$w" open >/dev/null; sleep 1; picture "window $w"
    if [[ "$SCREENS" -gt 1 ]]; then # Looking at another screen does not close it
        for s in 2 1; do hyprctl test focus "$s" >/dev/null; sleep 0.4; done
        [[ "$(ipc "$w" state)" =~ (^open$|open=true) ]] || { echo "  FAIL $w closes when another screen is used: $(ipc "$w" state)"; FAIL=1; }
    fi
    ipc "$w" close >/dev/null; check "window: $w"
done

# What is copied appears in the clipboard history, and a click copies it again
if command -v cliphist >/dev/null && [[ -x /usr/bin/wl-copy ]]; then
    clip_is() { said=$(ipc clipboard state); [[ "$said" == *"rows=$1 "* ]]; }
    for t in "An address to pin" "https://example.org/a-long-address-that-needs-more-than-one-line/of-the-window/to-be-shown"; do /usr/bin/wl-copy "$t"; sleep 0.6; done
    /usr/bin/wl-copy --type image/png < "$DIR/tests/shell_start/copied.png"; sleep 0.8
    ipc clipboard open >/dev/null
    wait_for clip_is 3 || { echo "  FAIL three copies, but the clipboard history says: $said"; FAIL=1; }
    sleep 1; picture "clipboard"
    # Pinning moves entries: what a row shows must move with its entry
    pinned() { # $1=how many $2=when $3=points of the picture at least
        local on; on="$(timeout 40 python3 "$DIR/tests/shell_start/screen_reader.py" on)"; picture "clipboard $2"
        [[ "$(grep -c "^Unpin" <<<"$on")" == "$1" && "$on" != *"Pin:"* ]] || { echo "  FAIL clipboard, $2: not $1 pinned, but:" $on; FAIL=1; }
        grim -t ppm - | python3 -c '
import sys
d = sys.stdin.buffer.read().split(b"\n", 3)[3]
sys.exit(sum(abs(d[i] - 240) < 25 and abs(d[i + 1] - 120) < 25 and abs(d[i + 2] - 148) < 25 for i in range(0, len(d) - 2, 3)) < int(sys.argv[1]))' "${3:-500}" ||
            { echo "  FAIL clipboard, $2: the copied picture is not to be seen"; FAIL=1; }
    }
    pin="Pin: stays at the top (Ctrl+P)"
    pinned 0 "nothing pinned"
    reader press "$pin" 1 >/dev/null; sleep 1; pinned 1 "picture pinned"
    reader press "$pin" 2 >/dev/null; sleep 1; pinned 2 "second one pinned"
    reader press "Show everything (F7)" 2 >/dev/null; sleep 0.8; reader says "17 characters" >/dev/null || { echo "  FAIL clipboard: a pinned text does not open up"; FAIL=1; }
    reader press "Show less (F7)" 1 >/dev/null; sleep 0.4
    reader press "Show everything (F7)" 1 >/dev/null; sleep 1; pinned 2 "picture opened up" 8000
    reader press "Show less (F7)" 1 >/dev/null; sleep 0.4
    reader press "Unpin (Ctrl+P)" 2 >/dev/null; sleep 1; pinned 1 "second one unpinned"
    reader press "Unpin (Ctrl+P)" 1 >/dev/null; sleep 1; pinned 0 "all unpinned"
    reader press "Show everything (F7)" >/dev/null; sleep 0.8; picture "clipboard opened up"
    reader press "New entry (Ctrl+N)" >/dev/null; sleep 0.8; picture "clipboard new entry"
    reader press "Cancel" >/dev/null; sleep 0.4
    grep -q '"preview":true' "$XDG_STATE_HOME/caelestia/clipboard-window.json" || { echo "  FAIL the clipboard window forgets how it was left"; FAIL=1; }
    # A long list: it stays where it is when something is pinned, and the selection goes along with that entry
    for i in {10..29}; do printf 'line %s' "$i" | cliphist -config-path /dev/null -db-path "$XDG_STATE_HOME/caelestia/clipboard/history" store; done
    where() { timeout 40 python3 "$DIR/tests/shell_start/screen_reader.py" where "$1" | tr '\n' ' '; }
    ipc clipboard close >/dev/null; sleep 0.3; ipc clipboard open >/dev/null; sleep 1.2
    for i in 3 4; do reader press "$pin" "$i" >/dev/null; sleep 0.8; done
    picture "clipboard two pinned in a long list"
    read -r first second third below <<<"$(where "line 27") $(where "line 25") $(where "line 29") $(where "line 22")"
    ((first < second && second < third)) || { echo "  FAIL clipboard: pinned one after the other, but they are at $first and $second, the rest from $third"; FAIL=1; }
    open="$(where "Show less (F7)")"; ((open >= second && open < third)) || { echo "  FAIL clipboard: the selection is at $open, not on what was pinned at $second"; FAIL=1; }
    # It can be on either screen, and closes when the mouse goes to the other
    read -r x y <<<"$(swaymsg -s "$(echo "$T"/run/sway-ipc.*)" -t get_tree -r | python3 -c '
import json, sys
def walk(n):
    yield n
    for c in n["nodes"] + n["floating_nodes"]: yield from walk(c)
print(*[v for n in walk(json.load(sys.stdin)) if n["name"] == "Clipboard" for v in (n["rect"]["x"] + n["rect"]["width"] // 2, n["rect"]["y"])][:2])')"
    echo "$x $((y + below + 5))" >&7; sleep 0.2; for i in 1 2; do echo "wheel 1" >&7; sleep 0.3; done; sleep 0.6
    for i in {10..29}; do before="$(where "line $i")"; [[ -z "$before" ]] || break; done # The lowest that is seen
    reader press "$pin" 3 >/dev/null; sleep 1; picture "clipboard scrolled and pinned"
    [[ -n "$before" && "$(where "line $i")" == "$before" ]] || { echo "  FAIL clipboard: the list moved, line $i was at $before and is at $(where "line $i")"; FAIL=1; }
    /usr/bin/wl-copy "An address to pin"; sleep 0.6; ipc clipboard close >/dev/null; sleep 0.3; ipc clipboard open >/dev/null; sleep 1
    printf '#!/bin/sh\ncat > "%s/copied"\n' "$T" > "$T/bin/wl-copy"
    reader press "An address to pin" >/dev/null; sleep 1
    [[ "$(cat "$T/copied" 2>/dev/null)" == "An address to pin" ]] || { echo "  FAIL a click in the clipboard history copies: $(cat "$T/copied" 2>&1 | head -c 80)"; FAIL=1; }
    [[ "$(ipc clipboard state)" == open=false* ]] || { echo "  FAIL the clipboard history stays open after a click"; FAIL=1; }
    check "clipboard history"
fi
ipc layout edit on >/dev/null; sleep 0.8; picture "arrange"; ipc layout edit off >/dev/null; check "arranging widgets"

# With the mouse: the widgets move, nothing is made again on the way, and only the bar takes them
regions() { ipc layout frame | python3 -c '
import json, sys
print(*[",".join(i["type"] for i in l if i.get("enabled", True)) for l in json.load(sys.stdin)["regions"].values()])'; }
middle() { ipc layout targets | python3 -c '
import json, sys
print(*[round(v) for t in json.load(sys.stdin) for i in t["items"] if i["type"] == sys.argv[1] for v in (i["x"] + i["w"] / 2, i["y"] + i["h"] / 2)])' "$1"; }
mouse_drag() { # x y to x y
    echo "$1 $2" >&7; sleep 0.15; echo press >&7; sleep 0.05
    local i; for ((i = 1; i <= 12; i++)); do echo "$(($1 + ($3 - $1) * i / 12)) $(($2 + ($4 - $2) * i / 12))" >&7; sleep 0.02; done; sleep 0.3
    [[ -z "${5:-}" ]] || picture "$5"
    echo release >&7; sleep 0.7
}
expect() { [[ "$2" == "$3" ]] || { echo "  FAIL arranging, $1: $2 instead of $3"; FAIL=1; }; }
made() { grep -c "WIDGET MADE" "$T/log"; }
for edge in 0 2; do
    ipc testBar edge "$edge" >/dev/null; wait_for bar_on "$edge"; sleep 0.5
    "$T/bin/hyprctl" test bar "$edge" >/dev/null; ipc layout reset >/dev/null; ipc layout edit on >/dev/null; sleep 0.8
    usual="$(regions)"; read -r x y <<<"$(middle clock)"; read -r tx ty <<<"$(middle tray)"; read -r lx ly <<<"$(middle logo)"; before="$(made)"
    mouse_drag "$x" "$y" 250 200 "arranging held $edge"
    expect "let go over the desktop" "$(regions)" "$usual"
    # To the front of its part, past the tray
    if ((edge)); then mouse_drag "$x" "$y" "$((tx + 5))" "$y"; else mouse_drag "$x" "$y" "$x" "$((ty + 5))"; fi
    expect "one place earlier" "$(regions)" "${usual/tray,clock/clock,tray}"
    expect "widgets made again" "$(($(made) - before))" 0
    ipc layout undo >/dev/null; sleep 0.4; expect "undone" "$(regions)" "$usual"
    mouse_drag "$x" "$y" "$((edge ? 4 : lx))" "$((edge ? ly : 4))" "arranging to the other end $edge"
    expect "to the other end" "$(regions)" "$(sed 's/clock,//; s/^/clock,/' <<<"$usual")"
    read -r x y <<<"$(middle clock)"; mouse_drag "$x" "$y" 640 360 "arranging remove $edge"
    expect "dropped on the panel" "$(regions)" "$(sed 's/clock,//' <<<"$usual")"
    read -r x y <<<"$(middle power)"; echo "$x $y" >&7; sleep 0.15; echo press >&7; sleep 0.05; echo release >&7; sleep 0.4; picture "arranging selected $edge"
    expect "clicked" "$(ipc layout editState | grep -o '"selected":"[a-z]*"')" '"selected":"power"'
    if [[ -n "$READER" ]]; then
        reader press "Add Clock" >/dev/null; sleep 0.5; expect "added in the panel" "$(regions)" "$(sed 's/clock,//; s/tray/clock,tray/' <<<"$usual")"
        # The card of the power button, selected above
        ipc layout reset >/dev/null; sleep 0.5; expect "the usual layout" "$(regions)" "$usual"
        read -r x y <<<"$(middle power)"; echo "$x $y" >&7; sleep 0.15; echo press >&7; sleep 0.05; echo release >&7; sleep 0.4
        reader press "Move $( ((edge)) && echo left || echo up)" >/dev/null; sleep 0.5; expect "moved in the card" "$(regions)" "${usual/statusIcons,power/power,statusIcons}"
        for kind in Window Panel; do
            ipc layout edit off >/dev/null; ipc layout reset >/dev/null; ipc layout edit on >/dev/null; sleep 0.6
            read -r x y <<<"$(middle power)"; echo "$x $y" >&7; sleep 0.15; echo press >&7; sleep 0.05; echo release >&7; sleep 0.4
            reader press "$kind" >/dev/null; sleep 0.8; picture "arranging own $kind $edge"
            expect "in its own $kind" "$(regions)" "${usual/,power/}"
            if [[ $kind == Window ]]; then # It goes where it is dropped, and lies above or below the others
                place() { ipc layout list | python3 -c '
import json, sys
for s in json.load(sys.stdin)["surfaces"]:
    if s["kind"] == "window": print(round(s["place"]["x"], 2), round(s["place"]["y"], 2), s["level"])'; }
                read -r x y <<<"$(middle power)"; before="$(made)"; mouse_drag "$x" "$y" 1100 200 "arranging window held $edge"
                expect "a window dropped" "$(place)" "0.86 0.28 above"
                expect "its widget" "$(middle power)" "1100 200"; expect "window made again" "$(($(made) - before))" 0
                echo "1100 200" >&7; sleep 0.15; echo press >&7; sleep 0.05; echo release >&7; sleep 0.4
                reader press "Below windows" >/dev/null; sleep 0.5; picture "arranging window below $edge"; expect "below" "$(place)" "0.86 0.28 below"
                reader press "Back to the taskbar" >/dev/null; sleep 0.6; expect "back in the bar" "$(regions) $(place)" "$usual "
                for _ in 1 2 3; do ipc layout undo >/dev/null; sleep 0.2; done
            fi
            if [[ $kind == Panel ]]; then # The button works there too
                read -r x y <<<"$(middle power)"; ipc layout edit off >/dev/null; sleep 0.3
                echo "$x $y" >&7; sleep 0.15; echo press >&7; sleep 0.05; echo release >&7; sleep 0.6
                picture "arranging power in a panel $edge"; expect "power in a panel" "$(ipc testBar open | grep -o session)" session
                ipc drawers toggle session >/dev/null; sleep 0.3; ipc layout edit on >/dev/null; sleep 0.4
            fi
            expect "undone $kind" "$(ipc layout undo >/dev/null; sleep 0.4; regions)" "$usual"
        done
    fi
    ipc layout edit off >/dev/null; sleep 0.3; check "arranging widgets with the mouse, edge $edge"
done
ipc layout reset >/dev/null; ipc testBar edge 0 >/dev/null; wait_for bar_on 0

# A camera that is plugged in and opened, by a program that only stands in for one
in_use() { SEEN="$(ipc testInUse seen)"; [[ "$SEEN" == "$1" ]]; }
wait_for in_use nothing || { echo "  FAIL in use before anything is: $SEEN"; FAIL=1; }
touch "$T/cameras/video0"; tail -f "$T/cameras/video0" & camera=$!; PIDS+=("$camera")
wait_for in_use "camera=Tail" || { echo "  FAIL an open camera is not shown: $SEEN"; FAIL=1; }
ipc layout popover inuse >/dev/null; sleep 0.8; picture "camera in use"; ipc testBar close >/dev/null
kill "$camera"; wait_for in_use nothing || { echo "  FAIL a closed camera is still shown: $SEEN"; FAIL=1; }
check "camera in use"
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
slid_in() { [[ -n "$(ipc testUtilities seen)" ]]; }
ipc drawers toggle utilities >/dev/null; wait_for slid_in; sleep 1; heights="$(ipc testUtilities seen)"; picture "utilities reordered"; ipc drawers toggle utilities >/dev/null; sleep 0.4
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
    # It closes itself without a device, which none is chosen as here
    [[ "$name" == BtDeviceInfo ]] && continue
    ipc testPages go "$page" "$sub" >/dev/null; sleep 0.35; picture "settings $name"; check "settings: $name"
    said="$(reader names)" || { echo "  FAIL screen reader, $name: $said"; FAIL=1; }
done < <(awk '/StackPage \{/ {p++; s = 0} p && /^ +[A-Z][A-Za-z]+ \{\}$/ && !/PlaceholderComp/ {print p - 1, s++, $1}' "$SHELL_DIR/modules/nexus/PageCompRegistry.qml")

# Bluetooth that works and that does not (fake_bluez.py)
if [[ -n "$READER" ]]; then
    PAIR="$(awk '/StackPage \{/ {p++} /BluetoothPairing/ {print p - 1}' "$SHELL_DIR/modules/nexus/PageCompRegistry.qml")"
    bt() { busctl call org.bluez / org.sadaf.Test Do s "$1" >/dev/null; }
    says() { reader says "$2" >/dev/null || { echo "  FAIL bluetooth, $1: does not say \"$2\""; FAIL=1; }; }
    press() { reader press "$2" >/dev/null || { echo "  FAIL bluetooth, $1: no button \"$2\""; FAIL=1; }; }
    ipc testPages go "$PAIR" 0 >/dev/null; sleep 0.5
    bt "connect fail"; press "connecting" "Test headphones"; says "no connection" "Could not connect"; picture "bluetooth no connection"
    bt "connect ok"; press "trying again" "Test headphones"; says "trying again" "Connected"
    ipc testPages go "$PAIR" 2 >/dev/null; says "searching" "Test speaker"; picture "bluetooth found"
    bt "pair fail"; press "pairing" "Test speaker"; says "no pairing" "Could not pair"; picture "bluetooth no pairing"
    bt "search stops"; bt "scan fail"; press "searching again" "Search again"; says "no search" "Search again"; says "no search" "switch Bluetooth off and on"
    picture "bluetooth no search"
    bt "scan ok"; bt "pair ok"; press "searching again" "Search again"; press "pairing again" "Test speaker"; says "paired" "Saved devices"
    bt "adapter gone"; says "no adapter" "No Bluetooth adapter found"; picture "bluetooth no adapter"; bt "adapter back"
    check "bluetooth: failures and trying again"
fi

# The taskbar and the panels are dragged on one map, and nothing changes before "Apply"
if [[ -n "$READER" ]]; then
    now() { echo "$(ipc testBar placeOf launcher) $(ipc testBar placeOf dashboard) $(ipc testBar barEdge)"; }
    map_drag() { # <what> <x> <y>, the place as shares of the map
        local wx wy ax ay bx by i
        read -r wx wy <<<"$(swaymsg -s "$(echo "$T"/run/sway-ipc.*)" -t get_tree -r | python3 -c '
import json, sys
def walk(n):
    yield n
    for c in n["nodes"] + n["floating_nodes"]: yield from walk(c)
print(*[n["rect"][a] + n["window_rect"][a] for n in walk(json.load(sys.stdin)) if (n["name"] or "").startswith("Settings") for a in "xy"][:2])')"
        read -r ax ay <<<"$(ipc testMap middle "$1")"; read -r bx by <<<"$(ipc testMap spot "$2" "$3")"
        ((ax += wx, ay += wy, bx += wx, by += wy))
        echo "$ax $ay" >&7; sleep 0.15; echo press >&7; sleep 0.05
        for ((i = 1; i <= 10; i++)); do echo "$((ax + (bx - ax) * i / 10)) $((ay + (by - ay) * i / 10))" >&7; sleep 0.03; done
        sleep 0.5; picture "screen layout, holding $1"; echo release >&7; sleep 0.6
    }
    ipc testPages link places >/dev/null; sleep 1.5; picture "screen layout"
    was="$(now)"
    map_drag launcher 0.5 0.02
    reader says "Dashboard: Bottom." >/dev/null || { echo "  FAIL screen layout: does not say that the dashboard moves"; FAIL=1; }
    reader press "Cancel" >/dev/null; reader says "This is how it is now." >/dev/null || { echo "  FAIL screen layout: Cancel"; FAIL=1; }
    map_drag launcher 0.5 0.02; map_drag bar 0.5 0.98; picture "screen layout before Apply"
    reader says "Taskbar: Bottom." >/dev/null || { echo "  FAIL screen layout: does not say that the taskbar moves"; FAIL=1; }
    [[ "$(now)" == "$was" ]] || { echo "  FAIL screen layout: changed before Apply, $was to $(now)"; FAIL=1; }
    reader press "Apply" >/dev/null; sleep 1.5; picture "screen layout after Apply"
    [[ "$(now)" == "top-center bottom-center bottom" ]] || { echo "  FAIL screen layout: Apply gives $(now)"; FAIL=1; }
    ipc testBar restore >/dev/null; ipc testBar edge 0 >/dev/null; echo "600 360" >&7; sleep 1; check "the map of the panels"
fi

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

# A file with settings. None of them has colours, which would reach open terminals.
SETTINGS="$XDG_CONFIG_HOME/caelestia/shell.json"; cp "$SETTINGS" "$T/before.json"
python3 - "$T" "$SETTINGS" <<'P'
import json, sys
now = json.load(open(sys.argv[2]))
look = {"border": {"rounding": 7}}
clock = {"desktopClock": {"enabled": True, "position": "top-left"}}
files = {"shell.json": json.dumps(now | {"background": clock}), "clock/HEADLESS-1.json": '{"dx": 40, "dy": 30, "from": "top-left"}'}
for kind, more in ("look", {}), ("backup", {"files": files}):
    saved = {"format": "sadaf", "version": 1, "kind": kind, "made": "2026-01-02", "look": {"settings": look}} | more
    json.dump(saved, open(f"{sys.argv[1]}/{kind}.sadaf", "w"))
P
saved() { # $1=what the page then shows, a pattern; the rest is what to do
    local state; ipc testSaved "${@:2}" >/dev/null
    for _ in {1..40}; do sleep 0.1; state="$(ipc testSaved state)"; [[ "$state" != busy ]] && break; done
    # shellcheck disable=SC2053
    [[ "$state" == $1 ]] || { echo "  FAIL saved settings, ${*:2}: $state"; FAIL=1; }
}
holds() { # $1=file, $2=what is true of it, $3=name
    python3 -c 'import json, sys; sys.exit(not eval(sys.argv[2], {"d": json.load(open(sys.argv[1]))}))' "$1" "$2" \
        || { echo "  FAIL saved settings, $3: $(tr -d '\n ' < "$1" | cut -c1-300)"; FAIL=1; }
}
ipc testPages link backup >/dev/null; sleep 0.8
saved "*/look-*.sadaf" save; picture "saved a look"
saved "Cannot open*" open "$T/none.sadaf"; picture "a file that is not there"
saved look open "$T/look.sadaf"; picture "opened a look"
saved nothing load false; sleep 0.5; holds "$SETTINGS" 'd["border"] == {"rounding": 7} and "anim" in d["appearance"]' "a look"
saved nothing undo; sleep 0.5; holds "$SETTINGS" '"border" not in d' "undo"
saved backup open "$T/backup.sadaf"; picture "opened a backup"
saved nothing load true; sleep 2; MOVED="$(ipc testClock-HEADLESS-1 moved)"
[[ "$MOVED" == "true 40 30" ]] || { echo "  FAIL saved settings, the clock is not where it was moved: $MOVED"; FAIL=1; }
picture "restored a backup"
saved nothing undo; sleep 1; cmp -s "$SETTINGS" "$T/before.json" || { echo "  FAIL undo left other settings"; FAIL=1; }
check "settings: save, load and undo"

# The shell dies while the screen is locked and dimmed. The screen stays locked,
# so the next shell has to ask for the password and bring the brightness back.
ipc lock lock >/dev/null; sleep 1; touch "$TEST_LOCKED"
kill -KILL "$QS"; wait "$QS" 2>/dev/null
echo '{"HEADLESS-1": 0.6}' > "$XDG_RUNTIME_DIR/caelestia-dim.json"; rm -f "$T/brightness" "$WELCOME"
quickshell -p "$T/shell" -n >>"$T/log" 2>&1 & QS=$!; PIDS+=("$QS")
locked_again() { [[ "$(ipc lock isLocked)" == true ]]; }
wait_for locked_again || { echo "  FAIL not locked again after a crash"; FAIL=1; }
wait_for grep -qs '^60%$' "$T/brightness" || { echo "  FAIL the brightness did not come back after a crash"; FAIL=1; }
welcome "closed yes" "someone who used the shell before"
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
