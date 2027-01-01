# shellcheck shell=bash disable=SC2034,SC2154
# The second half of the whole-shell test, started by tests/shell_windows_test.sh: popouts, windows, the
# clipboard history, arranging widgets, messages, the lock screen and every settings page.
# It uses nothing that tests/shell_start_test.sh left behind.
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
                dropped() { [[ "$(place)" == "0.86 0.28 above" ]]; }; wait_for dropped # Stored a moment later on a busy computer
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
