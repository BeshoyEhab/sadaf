# shellcheck shell=bash disable=SC2034,SC2154
# The part of shell_start_test.sh for the looks, the countdown and the panels at the edges
# (SHELL_START_PART=looks, see tests/shell_looks_test.sh). On its own, because one run has a time limit.

# Shutting down after a countdown: seen on the button, pressed for now, and ended by closing the menu
if [[ -n "$READER" ]] && grep -q "$T/bin/shut-down" "$XDG_CONFIG_HOME/caelestia/shell.json"; then
    off() { cat "$T/off" 2>/dev/null | wc -l; }
    quiet() { # <what was done>: nothing counts, the menu is closed and the computer stays on
        sleep 3.6; [[ "$(ipc shutdown state) $(off)" == "off $1" && "$(ipc testBar open)" != *session* ]] \
            || { echo "  FAIL shutdown countdown, $2: $(ipc shutdown state), $(off) times off, open: $(ipc testBar open)"; FAIL=1; }
    }
    ipc shutdown toggle >/dev/null; sleep 0.8; picture "shutdown countdown"
    [[ "$(ipc shutdown state)" =~ ^[123]$ ]] || { echo "  FAIL shutdown countdown: it does not count ($(ipc shutdown state))"; FAIL=1; }
    ipc drawers toggle session >/dev/null; quiet 0 "menu closed"
    ipc shutdown toggle >/dev/null; sleep 0.5; ipc shutdown toggle >/dev/null; quiet 0 "asked for again"
    ipc shutdown toggle >/dev/null; sleep 0.5; reader press "Shut down" >/dev/null; sleep 0.3
    [[ "$(off)" == 1 ]] || { echo "  FAIL shutdown countdown: pressing it does not shut down now ($(off))"; FAIL=1; }
    quiet 1 "after pressing it"
    ipc shutdown toggle >/dev/null; quiet 2 "ran out"
    check "shutdown countdown"
fi

# The same in a panel that is part of the frame, and in one of its own at an edge
hyprctl test open 2 >/dev/null
hyprctl test bar 0 >/dev/null # The space it says the taskbar takes
for slot in bottom-center left; do
    for widget in apps statusIcons; do
        ipc layout panel "$widget" "$slot" >/dev/null; sleep 1
        window="$(ipc layout list | python3 -c 'import json, sys; print([s["id"] for s in json.load(sys.stdin)["surfaces"] if s["kind"] == "panel"][-1])')"
        ipc layout edit on >/dev/null; sleep 0.6
        read -r x y <<<"$(ipc layout targets | python3 -c 'import json, sys; print(*[round(v) for t in json.load(sys.stdin) if t["kind"] == "panel" for i in t["items"] for v in (i["x"] + i["w"] / 2, i["y"] + i["h"] / 2)][:2])')"
        ipc layout edit off >/dev/null; sleep 0.4
        echo "$x $y" >&7; sleep 1; picture "details of $widget in a panel, $slot"
        [[ "$(ipc layout popoverStateOn "$window")" == open:* ]] || { echo "  FAIL panel $slot, $widget: hovering at $x $y opens nothing ($(ipc layout popoverStateOn "$window"))"; FAIL=1; }
        echo "900 200" >&7; sleep 0.8
        [[ "$(ipc layout popoverStateOn "$window")" == closed* ]] || { echo "  FAIL panel $slot, $widget: stays when the mouse leaves"; FAIL=1; }
        ipc layout reset >/dev/null; sleep 0.5
    done
done
hyprctl test close 2 >/dev/null; sleep 0.3
check "details in a panel"

ipc nexus open >/dev/null; sleep 1.5

# Ready-made looks: what a file leaves out goes back to its default in the running shell, also right after another one
if [[ -n "$READER" ]]; then
    bar_parts() { ipc layout frame | python3 -c 'import json, sys; r = json.load(sys.stdin)["regions"]; print(*[w["type"] for n in ("start", "center", "end") for w in r[n]])'; }
    look() { # <edge> <parts of the bar> <what was done>
        local now; for _ in {1..40}; do now="$(ipc testBar barEdge) $(bar_parts)"; [[ "$now" == "$1 $2" ]] && return; sleep 0.1; done
        echo "  FAIL ready-made looks, $3: $now"; FAIL=1
    }
    usual="$(bar_parts)"
    # "find" and "link" make the page again a moment later; what was chosen on the old one would be lost
    # "reveal" says true once the card rests in its place
    choose() { for _ in {1..50}; do [[ "$(ipc testPages reveal "$1")" == true ]] && break; sleep 0.1; done; sleep 0.5; reader press "$1" >/dev/null || { echo "  FAIL looks: $1 cannot be pressed"; FAIL=1; }; sleep 0.2; }
    apply() { reader press "Apply" >/dev/null || { echo "  FAIL looks: there is no Apply to press"; FAIL=1; }; }
    ipc testPages link looks >/dev/null; sleep 1.5; picture "ready-made looks"
    choose "Windows"; sleep 0.3; picture "ready-made looks, one chosen"; look left "$usual" "before Apply"
    apply; look bottom "logo apps tray statusIcons clock power" "Windows"; picture "look windows"
    choose "Caelestia"; apply; look left "$usual" "the usual one after another"; picture "look caelestia"
    ipc testPages reveal Caelestia >/dev/null; ipc testPages find looks "" >/dev/null; sleep 0.4; reader press "Undo" >/dev/null || { echo "  FAIL looks: there is no Undo to press"; FAIL=1; }; look bottom "logo apps tray statusIcons clock power" "Undo"
    sleep 1; look bottom "logo apps tray statusIcons clock power" "a second after Undo"
    kept() { find "$XDG_CONFIG_HOME/caelestia/looks" -name '*.sadaf' 2>/dev/null | wc -l; }
    before="$(kept)"
    ipc testBar edge 1 >/dev/null; sleep 1.5; ipc testPages find looks "" >/dev/null
    choose "Minimal"; apply; look top "workspaces clock tray statusIcons" "over something of one's own"
    [[ "$(kept)" == $((before + 1)) ]] || { echo "  FAIL looks: one's own is not kept before another ($before, $(kept))"; FAIL=1; }
    choose "Windows"; apply; look bottom "logo apps tray statusIcons clock power" "a second one"
    [[ "$(kept)" == $((before + 1)) ]] || { echo "  FAIL looks: a ready-made one is kept as one's own"; FAIL=1; }
    ipc testBar edge 1 >/dev/null; sleep 1.2; ipc testSaved keep "My desk" >/dev/null; sleep 1.5; picture "looks, one's own"
    choose "Caelestia"; apply; look left "$usual" "the usual one again"
    choose "My desk"; apply; look right "logo apps tray statusIcons clock power" "one's own by its name"
    ipc testPages reveal "My desk" >/dev/null; sleep 0.5; picture "looks, the own ones"
    reader press "Delete My desk" >/dev/null; reader press "Press again to delete My desk" >/dev/null || reader press "Delete My desk" >/dev/null; sleep 0.6
    [[ ! -e "$XDG_CONFIG_HOME/caelestia/looks/My desk.sadaf" ]] || { echo "  FAIL looks: one's own cannot be deleted"; FAIL=1; }
    "$TEST_COMMAND" settings load "$SHELL_DIR/assets/looks/caelestia.sadaf"; look left "$usual" "back"; sleep 0.6; check "looks"
fi

# In every look all widgets are in the bar, a popout opens beside it, and every panel stands on the screen
if [[ "$SCREENS" == 1 ]]; then
    ipc nexus close >/dev/null 2>&1; swaymsg -s "$(echo "$T"/run/sway-ipc.*)" '[title="^Settings"] kill' >/dev/null; hyprctl test open 1 >/dev/null
    for l in ${LOOKS:-$(cd "$SHELL_DIR/assets/looks" && ls | sed 's/\.sadaf$//')}; do
        echo "600 360" >&7; "$TEST_COMMAND" settings load "$SHELL_DIR/assets/looks/$l.sadaf"; sleep 1.5; picture "look $l"
        edge="$(ipc testBar barEdge)"; case "$edge" in left) edge=0 ;; right) edge=1 ;; top) edge=2 ;; bottom) edge=3 ;; esac
        if [[ "$l" == focus ]]; then
            echo "0 360" >&7; sleep 0.9; picture "look $l, taskbar out"; [[ "$(ipc testBar hovered)" == true ]] || { echo "  FAIL look $l: the taskbar does not come"; FAIL=1; }
            echo "600 360" >&7; sleep 0.6
        else
            ipc layout edit on >/dev/null; sleep 0.7
            # shellcheck disable=SC2046 # one word for each widget
            said="$(ipc layout targets | python3 "$DIR/tests/shell_start/bar_widgets.py" "$edge" 1280 720 $(ipc layout frame | python3 -c 'import json, sys; print(*[w["type"] for r in json.load(sys.stdin)["regions"].values() for w in r])'))" || { echo "  FAIL look $l: $said"; FAIL=1; }
            ipc layout edit off >/dev/null; sleep 0.4
            read -r x y <<<"${said##*$'\n'}"; echo "$x $y" >&7; sleep 1; picture "look $l, popout"
            read -r name px py pw ph <<<"$(ipc testBar popout)"
            if ((edge < 2)); then away=$((px - x)); along=$((py - y)); size=$pw; else away=$((py - y)); along=$((px - x)); size=$ph; fi
            ((size > 50 && ${away#-} < size / 2 + 60 && ${along#-} < 260)) || { echo "  FAIL look $l: the popout $name of the icon at $x $y is at $px $py, $pw x $ph"; FAIL=1; }
            echo "600 360" >&7; sleep 0.5
        fi
        for panel in dashboard launcher sidebar utilities session osd; do
            ipc drawers toggle "$panel" >/dev/null; for _ in {1..30}; do sleep 0.1; wrong="$(ipc testBar stands "$panel")"; [[ -z "$wrong" ]] && break; done
            [[ -z "$wrong" ]] || { echo "  FAIL look $l: $panel $wrong"; FAIL=1; picture "look $l, $panel"; }
            ipc testBar close >/dev/null; sleep 0.15
        done
        check "look $l"
    done
    "$TEST_COMMAND" settings load "$SHELL_DIR/assets/looks/caelestia.sadaf"; hyprctl test close 1 >/dev/null; sleep 1
fi

