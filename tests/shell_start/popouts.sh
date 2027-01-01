# shellcheck shell=bash disable=SC2034,SC2154
# The details of the taskbar icons: nobody has to aim, and they do not vanish at once. Part of looks.sh
worse() { echo "  FAIL popouts: $1"; FAIL=1; }
place() { # <widget>: x y width height
    ipc layout targets | python3 -c 'import json, sys
print(*[round(i[k]) for t in json.load(sys.stdin) for i in t["items"] if i["type"] == sys.argv[1] for k in "xywh"][:4])' "$1"
}
shown() { local p; p="$(ipc testBar popout)"; echo "${p%% *}"; }
ipc layout edit on >/dev/null; sleep 0.7; read -r x y w h <<<"$(place statusIcons)"; read -r cx cy cw ch <<<"$(place clock)"; ipc layout edit off >/dev/null; sleep 0.5
across=$((x + w / 2))
for ((p = y + 1; p < y + h; p += 7)); do
    echo "700 360" >&7; for _ in {1..20}; do [[ "$(shown)" == none ]] && break; sleep 0.05; done
    echo "$across $p" >&7; for _ in {1..20}; do [[ "$(shown)" != none ]] && break; sleep 0.05; done
    [[ "$(shown)" != none ]] || worse "nothing opens at $p, between $y and $((y + h))"
done
# The command is slower than the wait, so the shell tells when it closed
ipc testBar watch >/dev/null; echo "700 360" >&7; sleep 1; stayed="$(grep -o 'STAYED [0-9]*' "$T/log" | tail -n 1)"; stayed="${stayed#STAYED }"; stayed="${stayed:-0}"
((stayed >= 250 && stayed < 700)) || worse "it closes $stayed ms after the mouse left"
echo "$across $((y + h / 2))" >&7; sleep 0.5; echo "$((cx + cw / 2)) $((cy + ch / 2))" >&7; sleep 0.8
[[ "$(shown)" == none ]] || worse "$(shown) stays while the mouse is on the clock"
echo "700 360" >&7; sleep 0.3
ipc testBar sizeAll large >/dev/null; sleep 0.4; echo "$across $((y + h / 2))" >&7; sleep 0.8; read -r _ _ _ large _ <<<"$(ipc testBar popout)"; echo "700 360" >&7
ipc testBar sizeAll normal >/dev/null; sleep 0.6; echo "$across $((y + h / 2))" >&7; sleep 0.8; read -r _ _ _ normal _ <<<"$(ipc testBar popout)"; echo "700 360" >&7; sleep 0.5
((large * 100 > normal * 112)) || worse "large is $large wide, normal $normal"
check "details of the taskbar icons"

# The widgets for the load and the music: the first in both directions, and it opens its tab
"$TEST_COMMAND" settings load "$SHELL_DIR/assets/looks/end4.sadaf"; sleep 1.5; ipc layout edit on >/dev/null; sleep 0.7; read -r x y w h <<<"$(place resources)"; ipc layout edit off >/dev/null; sleep 0.5
echo "$((x + w / 2)) $((y + h / 2))" >&7; sleep 0.3; echo press >&7; echo release >&7; sleep 1; picture "system load"
[[ "$(ipc testBar open) $(ipc testBar tab)" == "dashboard 2" ]] || worse "the system load opens $(ipc testBar open), tab $(ipc testBar tab)"
ipc testBar close >/dev/null; echo "700 500" >&7; sleep 0.3; "$TEST_COMMAND" settings load "$SHELL_DIR/assets/looks/caelestia.sadaf"; sleep 1.5; check "system load"
