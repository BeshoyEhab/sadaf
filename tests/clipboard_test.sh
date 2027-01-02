#!/usr/bin/env bash
# scripts/clipboard.sh with the real cliphist and stand-ins for the clipboard, the window and the keys.
DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
command -v cliphist >/dev/null || { echo "  SKIP cliphist is not installed"; exit 0; }
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
mkdir -p "$T/bin" "$T/run"
export HOME="$T" XDG_STATE_HOME="$T/state" XDG_RUNTIME_DIR="$T/run" T PATH="$T/bin:$PATH"
cat > "$T/bin/wl-paste" <<'E'
#!/bin/sh
[ "$1" = --list-types ] && exec cat "$T/types"
cat "$T/clip"
E
printf '#!/bin/sh\necho "$1" > "$T/copied.how"; echo "$2" > "$T/copied.type"; cat > "$T/copied"\n' > "$T/bin/wl-copy"
cat > "$T/bin/hyprctl" <<'E'
#!/bin/sh
[ "$1" = activewindow ] && exec cat "$T/window"
[ "$1" = devices ] && exec cat "$T/devices"
# Noted only once the keys are out: before them it would undo nothing
[ "$1" = switchxkblayout ] && { [ -e "$T/keys" ] && echo "$2 $3" >> "$T/layout"; echo ok; exit; }
case "$OLD$2" in old*hl.dsp*) echo "Invalid dispatcher"; exit ;; esac
shift; echo "$@" > "$T/keys"; echo ok
E
# Nothing may use it: its keys trigger shortcuts
printf '#!/bin/sh\necho wtype > "$T/keys"\n' > "$T/bin/wtype"
chmod +x "$T/bin/"*
FAIL=0
ok() { if [[ "$2" == "$3" ]]; then echo "  PASS $1"; else echo "  FAIL $1: got '$2', want '$3'"; FAIL=1; fi; }
clip() { bash "$DIR/shell/scripts/clipboard.sh" "$@"; }
copied() { printf '%b' "$2" > "$T/types"; cat > "$T/clip" <<< "$1"; truncate -s -1 "$T/clip"; clip keep < /dev/null; }
texts() { clip list | cut -f2- | tr '\n' '|'; }
id() { clip list | grep -F -m1 -- "$1" | cut -f1; }

copied "first" "text/plain\n"; copied "second" "text/html\ntext/plain;charset=utf-8\n"; copied "first" "text/plain\n"
ok "newest first, the same text once" "$(texts)" "first|second|"
copied "hunter2" "text/plain\nx-kde-passwordManagerHint\n"
CLIPBOARD_STATE=sensitive copied "hunter2" "text/plain\n"
ok "passwords are not kept" "$(texts)" "first|second|"
copied "x" "application/x-something\n"
ok "nor what is neither text nor a picture" "$(texts)" "first|second|"
base64 -d <<< "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=" > "$T/dot.png"
printf 'text/html\nimage/png\n' > "$T/types"; cp "$T/dot.png" "$T/clip"; clip keep < /dev/null
ok "a picture from a browser" "$(texts)" "[[ binary data 68 B png 1x1 ]]|first|second|"
cmp -s "$(clip picture "$(id png)")" "$T/dot.png"; ok "is shown as it was" $? 0
clip copy "$(id png)"; cmp -s "$T/copied" "$T/dot.png"; ok "and copied as it was" "$? $(cat "$T/copied.type")" "0 image/png"
clip tidy
# A window that closes or moves its rows stops this halfway
printf '#!/bin/sh\ncase "$*" in *decode*) head -c 20 "$T/dot.png"; sleep 5 ;; esac\n' > "$T/bin/cliphist"; chmod +x "$T/bin/cliphist"
picture_id=$(PATH="${PATH#*:}" clip list | grep -m1 png | cut -f1)
setsid bash "$DIR/shell/scripts/clipboard.sh" picture "$picture_id" >/dev/null 2>&1 & sleep 0.5; kill -- -$!; wait $! 2>/dev/null; rm "$T/bin/cliphist"; hash -r
cmp -s "$(clip picture "$picture_id")" "$T/dot.png"; ok "a picture that was interrupted is whole the next time" $? 0
clip tidy; ok "no pictures stay behind" "$(ls "$T/run/caelestia")" ""

clip pin "$(id second)"
ok "a pinned entry comes first" "$(clip list | sed 's/pin:[0-9]*/pin/' | head -1)" "$(printf 'pin\tsecond')"
copied "second" "text/plain\n"
ok "and is not listed twice" "$(clip list | grep -c second)" 1
copied "later" "text/plain\n"; clip pin "$(id later)"
ok "the next one pinned comes after it" "$(texts | cut -d'|' -f1,2)" "second|later"; clip delete "$(id later)"
clip clear; ok "clearing keeps it" "$(texts)" "second|"
copied "third" "text/plain\n"; clip unpin "$(id second)"
ok "unpinned it is an ordinary entry" "$(clip list | grep -c pin:) $(texts)" "0 second|third|"
clip delete "$(id third)"; ok "delete" "$(texts)" "second|"
for i in 1 2 3 4; do CLIPBOARD_ITEMS=3 copied "n$i" "text/plain\n"; done
ok "only so many are kept" "$(texts)" "n4|n3|n2|"

printf '#!/bin/sh\nsleep 20\n' > "$T/kitty"; chmod +x "$T/kitty"; "$T/kitty" & TERMINAL=$!
window() { printf '{"address":"%s","pid":%s}' "$1" "$2" > "$T/window"; }
window 0xa $$; clip paste 0xa "$(id n3)"
ok "pasting into an app" "$(cat "$T/copied") $(cat "$T/keys")" 'n3 hl.dsp.send_shortcut({ mods = "CTRL", key = "code:55", window = "address:0xa" })'
window 0xb "$TERMINAL"; clip paste 0xb "$(id n4)"
ok "pasting into a terminal" "$(cat "$T/copied") $(cat "$T/keys")" 'n4 hl.dsp.send_shortcut({ mods = "CTRL SHIFT", key = "code:55", window = "address:0xb" })'
OLD=old clip paste 0xb "$(id n4)"; ok "also where Hyprland has no Lua" "$(cat "$T/keys")" "sendshortcut CTRL SHIFT, code:55, address:0xb"
# Hyprland's send_shortcut leaves the window on the first layout; setting the current one again sends it the real one
echo '{"keyboards":[{"main":false,"active_layout_index":0},{"main":true,"active_layout_index":1}]}' > "$T/devices"
window 0xa $$; rm -f "$T/keys" "$T/layout"; clip paste 0xa "$(id n3)"
ok "the window is told the layout again after the keys" "$(cat "$T/layout" 2>/dev/null)" "all 1"
window 0xb "$TERMINAL"; rm -f "$T/keys" "$T/layout"; clip paste-text 0xb "👋"
ok "after an emoji too" "$(cat "$T/layout" 2>/dev/null)" "all 1"
echo '{"keyboards":[]}' > "$T/devices"; rm -f "$T/keys" "$T/layout"; clip paste 0xb "$(id n3)"
ok "with no main keyboard no layout is set" "$? $(ls "$T/layout" 2>/dev/null)" "0 "
rm "$T/keys"; clip paste 0xa "$(id n2)"
ok "never into another window" "$? $(cat "$T/copied") $(ls "$T/keys" "$T/layout" 2>/dev/null)" "3 n2 "
clip paste "" "$(id n2)"; ok "without a window it is only copied" "$? $(ls "$T/keys" 2>/dev/null)" "0 "
before="$(texts)"; window 0xb "$TERMINAL"; clip paste-text 0xb "👋🏿❤️"
ok "pasting emojis" "$(cat "$T/copied") $(cat "$T/keys")" '👋🏿❤️ hl.dsp.send_shortcut({ mods = "CTRL SHIFT", key = "code:55", window = "address:0xb" })'
ok "they are marked so that the history does not keep them" "$(cat "$T/copied.how") $(texts)" "--sensitive $before"
rm "$T/keys"; clip paste-text 0xa "👋"; ok "nor do they go into another window" "$? $(ls "$T/keys" 2>/dev/null)" "3 "
clip paste-text 0xb ""; ok "no text, nothing happens" "$? $(cat "$T/copied")" "1 👋"
clip clear
copied "$(printf 'line one\n\n  line two')" "text/plain\n"; copied "newest" "text/plain\n"
ok "all of a text, with its lines" "$(clip text "$(id 'line one')")" "$(printf 'line one\n\n  line two')"
rm -f "$T/copied"; printf 'changed\nhere' | clip edit "$(id 'line one')"
ok "an older entry is replaced, the clipboard stays" "$(texts) $(ls "$T/copied" 2>/dev/null)" "changed here|newest| "
printf 'better' | clip edit "$(id 'changed')"
ok "changing the last one changes the clipboard" "$(texts) $(cat "$T/copied")" "better|newest| better"
printf ' \n ' | clip edit "$(id 'better')"; ok "nothing written: nothing changes" "$(texts)" "better|newest|"
clip pin "$(id better)"; printf 'pinned text' | clip edit "$(id better)"
ok "a pinned one stays in its place" "$(texts) $(clip list | grep -c pin:)" "pinned text|newest| 1"
printf 'mine' | clip new; ok "a new entry is the clipboard too" "$(texts) $(cat "$T/copied")" "pinned text|mine|newest| mine"
printf 'x' | clip edit "pin:../../../../copied"; ok "editing an odd id reaches no other file" "$(cat "$T/copied")" "mine"
clip pin "../../nothing" 2>/dev/null; clip delete "pin:../../../copied"
ok "an odd id reaches no other file" "$(ls "$T/copied")" "$T/copied"
ok "nobody else can read it" "$(stat -c %a "$T/state/caelestia/clipboard" "$T/state/caelestia/clipboard/history" | tr '\n' ' ')" "700 600 "
ok "no leftovers" "$(find "$T/state" -name '.new.*')" ""
{ pkill -P "$TERMINAL"; kill "$TERMINAL"; wait "$TERMINAL"; } 2>/dev/null
exit $FAIL
