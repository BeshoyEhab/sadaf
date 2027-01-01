# shellcheck shell=bash disable=SC2034,SC2154
# The emoji tab of the clipboard window. Part of shell_looks_test.sh; wl-copy writes to $T/copied here.
printf '#!/bin/sh\ncat > "%s/copied"\n' "$T" > "$T/bin/wl-copy"; chmod +x "$T/bin/wl-copy"
picked() { # <what was copied> <what was done>
    local i; for i in {1..30}; do [[ "$(cat "$T/copied" 2>/dev/null)" == "$1" && "$(ipc clipboard state)" == open=false* ]] && break; sleep 0.1; done
    [[ "$(cat "$T/copied" 2>/dev/null)" == "$1" && "$(ipc clipboard state)" == open=false* ]] ||
        { echo "  FAIL emojis, $2: $(cat "$T/copied" 2>&1), not $1 ($(ipc clipboard state))"; FAIL=1; }
    rm -f "$T/copied"
}
emojis() { ipc clipboard emojis >/dev/null; for _ in {1..30}; do [[ "$(ipc clipboard state)" == "open=true tab=emojis"* ]] && break; sleep 0.1; done; sleep 0.8; }
mine="$XDG_STATE_HOME/caelestia/emojis.json"
emojis; picture "emojis"
if [[ -n "$READER" ]]; then
    reader press "grinning face" >/dev/null; picked "😀" "a click"
    grep -q '"recent":\["😀"\]' "$mine" || { echo "  FAIL emojis: the recent one is not kept: $(cat "$mine" 2>&1)"; FAIL=1; }
    emojis; reader press "Skin tone" >/dev/null; sleep 0.4; picture "emojis, skin tones"; reader press "Dark skin" >/dev/null; sleep 0.3
    reader press "People and hands" >/dev/null; sleep 0.6; picture "emojis, people"
    reader press "waving hand" >/dev/null; picked "👋🏿" "a skin tone"
    emojis; reader press "Clipboard" >/dev/null; sleep 0.6; picture "emojis, other tab"
    [[ "$(ipc clipboard state)" == "open=true tab=clips"* ]] || { echo "  FAIL emojis: the other tab does not come: $(ipc clipboard state)"; FAIL=1; }
    ipc clipboard close >/dev/null; sleep 0.3
fi
# With the keys. One keyboard for each round, there before the window: a new one takes the focus for a moment
if [[ -x /usr/bin/wtype ]]; then
    shift_enter=(-M shift -k Return -m shift)
    keys() { /usr/bin/wtype -s 2200 "$@" & sleep 0.3; emojis; sleep 1; } # Until about half a second after the first keys
    keys "pizza" -s 1200 -k Return; picture "emojis, searched"; wait $!; picked "🍕" "search and Enter"
    keys "dog face" -s 200 "${shift_enter[@]}" -s 200 -k Escape -s 200 "red heart" -s 200 "${shift_enter[@]}" -s 1500 -k Return
    sleep 1; picture "emojis, collected"; wait $!; picked "🐶❤️" "two collected"
    # The recent ones come first, the dog before the heart
    keys -k Right -s 200 -k Return; wait $!; picked "❤️" "an arrow and Enter"
    keys "xyzzy" -s 1200 -k Escape -s 3000 -k Escape -s 4000; picture "emojis, nothing found"; sleep 2.3
    [[ "$(ipc clipboard state)" == open=true* ]] || { echo "  FAIL emojis: Escape closes instead of clearing the search"; FAIL=1; }
    # A busy computer types late; the keyboard is there until after this, because the window also closes without it
    for _ in {1..40}; do [[ "$(ipc clipboard state)" == open=false* ]] && break; sleep 0.05; done
    [[ "$(ipc clipboard state)" == open=false* ]] || { echo "  FAIL emojis: Escape does not close"; FAIL=1; }
    wait $!; ipc clipboard close >/dev/null
fi
check "emojis"
