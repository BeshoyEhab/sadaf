#!/usr/bin/env bash
# shell/scripts/sadaf, with exactly the arguments the shell uses, in a scratch
# HOME. Nothing reaches the real desktop: no terminals, browsers or sudo.
DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PASS=0; FAIL=0
ok()  { echo "  PASS $1"; PASS=$((PASS+1)); }
bad() { echo "  FAIL $1"; FAIL=$((FAIL+1)); }
check() { if [[ "$2" == "$3" ]]; then ok "$1"; else bad "$1 (want '$3', got '$2')"; fi; }

# The caelestia-cli package may be any version, or missing
calls="$(grep -rnE "[\"'\`]caelestia[\"'\`], *\"|caelestia (scheme|wallpaper|record|shell) |precompute_variants" \
    "$DIR"/shell/{components,modules,services,utils,scripts} "$DIR/hyprland" | grep -v '"-c", "caelestia"')"
[[ -z "$calls" ]] && ok "nothing calls the caelestia-cli package" || bad "calls the caelestia-cli package: $calls"

export QML_IMPORT_PATH="$DIR/build/qml"
if [[ ! -x "$QML_IMPORT_PATH/Caelestia/bin/sadaf" ]]; then
    [[ -n "${COMMAND_TEST_REQUIRED:-}" ]] && bad "the command is not built here"
    echo "  SKIP the rest: the command is not built here"
    echo "RESULT: $PASS passed, $FAIL failed"; [[ "$FAIL" -eq 0 ]]; exit
fi

T="$(mktemp -d)"; trap 'kill "$HYPR" 2>/dev/null; rm -rf "$T"' EXIT
mkdir -p "$T/bin" "$T/run" "$T/home/.config/caelestia/templates" "$T/home/Pictures/Wallpapers"
for c in sudo dconf sass killall gdbus wl-copy dbus-send xdg-open papirus-folders; do printf '#!/bin/sh\nexit 0\n' > "$T/bin/$c"; done
printf '#!/bin/sh\necho "$*" >> "%s/told"; echo 7\n' "$T" > "$T/bin/notify-send"
# A recorder that writes a file until it is stopped
printf '#!/bin/sh\necho "$*" > "%s/recorder"; for f; do :; done; echo film > "$f"; touch "%s/recording"\nwhile [ -e "%s/recording" ]; do sleep 0.1; done\n' "$T" "$T" "$T" > "$T/bin/gpu-screen-recorder"
printf '#!/bin/sh\n[ -e "%s/recording" ]\n' "$T" > "$T/bin/pidof"
printf '#!/bin/sh\necho "$*" >> "%s/signals"; case "$1" in -USR2) ;; *) rm -f "%s/recording";; esac\n' "$T" "$T" > "$T/bin/pkill"
chmod +x "$T/bin"/*
unset DISPLAY WAYLAND_DISPLAY DBUS_SESSION_BUS_ADDRESS XDG_PICTURES_DIR XDG_VIDEOS_DIR XDG_DATA_HOME XDG_CONFIG_HOME XDG_STATE_HOME XDG_CACHE_HOME \
    CAELESTIA_WALLPAPERS_DIR CAELESTIA_RECORDINGS_DIR
export HOME="$T/home" XDG_RUNTIME_DIR="$T/run" HYPRLAND_INSTANCE_SIGNATURE=test PATH="$T/bin:$PATH"
python3 "$DIR/tests/shell_start/fake_hyprland.py" "$T/run/hypr/test" HEADLESS-1 "$T/asked" & HYPR=$!
for _ in {1..50}; do [[ -S "$T/run/hypr/test/.socket.sock" ]] && break; sleep 0.1; done
# These two would reach open terminals and browsers
cat > "$HOME/.config/caelestia/cli.json" <<X2
{"theme": {"enableTerm": false, "enableChromium": false}, "wallpaper": {"postHook": "echo \$WALLPAPER_PATH > $T/hook"}, "record": {"extraArgs": ["-extra"]}}
X2
echo 'p={{ primary.hex }}' > "$HOME/.config/caelestia/templates/mine.txt"
python3 -B - "$HOME/Pictures/Wallpapers" "$DIR/tests" <<'P'
import sys
sys.path.insert(0, sys.argv[2])
from command_colours import png
for name, a, b in ("blue.png", (20, 60, 200), (10, 20, 60)), ("red.png", (220, 40, 30), (250, 210, 200)):
    png(f"{sys.argv[1]}/{name}", 1920, 1080, lambda x: a if x < 1300 else b)
P
STATE="$HOME/.local/state/caelestia"; W="$HOME/Pictures/Wallpapers"
run() { OUT="$("$DIR/shell/scripts/sadaf" "$@" 2>"$T/err")"; RC=$?; [[ $RC == 0 && ! -s "$T/err" ]] || bad "sadaf $* (rc=$RC): $(tail -n 2 "$T/err")"; }
json() { python3 -c 'import json, sys; d = json.load(open(sys.argv[1]) if sys.argv[1] != "-" else sys.stdin); print(eval(sys.argv[2]))' "$@"; }

run --version; check "version" "$OUT" "sadaf $(cat "$DIR/shell/VERSION")"
run scheme list; check "the list of schemes has colours" "$(json - 'len(d) > 10 and len(d["dracula"]["medium"]["primary"])' <<<"$OUT")" 6
run scheme set -n gruvbox -f hard; run scheme set --notify -m light; run scheme get -nfv
check "scheme, flavour and variant" "$OUT" $'gruvbox\nhard\ntonalspot'
check "light mode" "$(json "$STATE/scheme.json" 'd["mode"]')" light
run scheme previews; check "previews of the flavours" "$(json "$STATE/scheme.json" 'sorted(d["flavourColours"])')" "['hard', 'medium', 'soft']"

run wallpaper -f "$W/blue.png" --no-smart
check "wallpaper" "$(cat "$STATE/wallpaper/path.txt")" "$W/blue.png"
check "a wallpaper keeps a fixed scheme" "$(json "$STATE/scheme.json" 'd["name"]')" gruvbox
check "the command after a wallpaper" "$(cat "$T/hook")" "$W/blue.png"
run scheme set -n dynamic --notify; run scheme set -v vibrant --notify; run scheme previews
check "previews of the variants" "$(json "$STATE/scheme.json" 'd["variant"], len(d["variantColours"]), len({c["primary"] for c in d["variantColours"].values()}) > 4')" "('vibrant', 9, True)"
check "own templates are filled in" "$(cat "$STATE/theme/mine.txt")" "p=$(json "$STATE/scheme.json" 'd["colours"]["primary"]')"
before="$(sha256sum "$STATE/scheme.json")"
run wallpaper -p "$W/red.png" --no-smart
check "colours while looking at another one" "$(json - 'd["name"], len(d["colours"]) > 50' <<<"$OUT")" "('dynamic', True)"
check "looking changes nothing" "$(sha256sum "$STATE/scheme.json")" "$before"
run wallpaper -r; check "a random one is another one" "$(cat "$STATE/wallpaper/path.txt")" "$W/red.png"

run record -r 640x480+10+20 -s
check "recording an area with sound" "$(cat "$T/recorder")" "-w region -region 640x480+10+20 -f 60 -a default_output -extra -o $STATE/record/recording.mp4"
run record -p; check "pause" "$(tail -n 1 "$T/signals")" "-USR2 -f gpu-screen-recorder"
run record; check "the recording is saved" "$(cat "$HOME"/Videos/Recordings/recording_*.mp4)" film
grep -q -- '-a Sadaf .*Recording started' "$T/told" && ok "notifications come from Sadaf" || bad "notifications come from Sadaf: $(cat "$T/told")"

# Config files that also hold the user's own settings
C="$HOME/.config"; rm -rf "$C/htop"; mkdir -p "$C/htop"
printf '# mine\n[general]\nframerate = 30\n\n[color]\nbackground = default\ngradient_color_1 = '"'#000000'"'\n\n[eq]\n1 = 5\n' > "$C/cava/config"
printf 'font=Mine:size=9\n' > "$C/fuzzel/fuzzel.ini"; chmod 604 "$C/fuzzel/fuzzel.ini"; echo 'fields=1' > "$C/htop/htoprc"
printf '@define-color accent_color #123456;\n@define-color theme_selected_fg_color @primary;\n@import "thunar.css";\nwindow { margin: 1px; }\n' > "$C/gtk-3.0/gtk.css"
printf '#!/bin/sh\necho "$*" >> "%s/dconf"\n' "$T" > "$T/bin/dconf"
run scheme set -m light; run scheme set -m dark; run scheme set -m light
check "cava keeps its other settings" "$(sed -E "s/'#[0-9a-f]{6}'/X/" "$C/cava/config" | paste -sd' ')" \
    "# mine [general] framerate = 30  [color] background = default gradient_color_1 = X gradient = 1 gradient_count = 8 gradient_color_2 = X gradient_color_3 = X gradient_color_4 = X gradient_color_5 = X gradient_color_6 = X gradient_color_7 = X gradient_color_8 = X  [eq] 1 = 5"
grep -q "'#000000'" "$C/cava/config" && bad "cava gets the new colours" || ok "cava gets the new colours"
check "fuzzel keeps its font" "$(grep -c '^font=Mine:size=9$\|^\[colors\]$\|^border=' "$C/fuzzel/fuzzel.ini")" 3
check "a file keeps its permissions" "$(stat -c %a "$C/fuzzel/fuzzel.ini")" 604
check "htop's settings stay" "$(cat "$C/htop/htoprc")" "fields=1"
check "own GTK rules stay, old colours go" "$(cat "$C/gtk-3.0/gtk.css")" $'@import "caelestia.css";\nwindow { margin: 1px; }'
grep -q "accent_color #$(json "$STATE/scheme.json" 'd["colours"]["primary"]')" "$C/gtk-3.0/caelestia.css" && ok "GTK gets the new colours" || bad "GTK gets the new colours"
check "a light GTK theme in light mode" "$(grep gtk-theme "$T/dconf" | tail -n 1)" "write /org/gnome/desktop/interface/gtk-theme 'adw-gtk3'"

# One theme that fails does not stop the ones after it
rm -rf "$C/zed" "$STATE/theme"; mkdir -p "$C/zed"; touch "$C/zed/themes"
"$DIR/shell/scripts/sadaf" scheme set -m dark >/dev/null 2>"$T/err"; rm "$C/zed/themes"
grep -q 'Zed keeps its old colours' "$T/err" && [[ -s "$STATE/theme/mine.txt" ]] && ok "one failing theme does not stop the others" || bad "one failing theme does not stop the others: $(tail -n 1 "$T/err")"

# Two changes at once: the second must not be skipped
printf '#!/bin/sh\nsleep 1\n' > "$T/bin/sass"
"$DIR/shell/scripts/sadaf" scheme set -n gruvbox & first=$!
sleep 0.5; run scheme set -n dracula; wait "$first"
check "the newest of two quick changes wins" "$(cat "$STATE/theme/mine.txt")" "p=$(json "$STATE/scheme.json" 'd["colours"]["primary"]')"
check "and it is the second one" "$(json "$STATE/scheme.json" 'd["name"]')" dracula

# The settings page and scripts need to notice when something went wrong
fails() { # <exit code> <words of the message> <arguments>
    local want="$1" words="$2" err; shift 2
    err="$("$DIR/shell/scripts/sadaf" "$@" 2>&1 >/dev/null)"; local rc=$?
    [[ $rc == "$want" && "$err" == *"$words"* ]] && ok "says what is wrong: sadaf $*" || bad "says what is wrong: sadaf $* ($rc: $err)"
}
before="$(sha256sum "$STATE/scheme.json")"
fails 1 "is not a scheme" scheme set -n nope
fails 1 "is not a flavour" scheme set -m light -f nope
fails 2 "Possible: dark, light" scheme set -m grey
fails 1 "is not a picture" wallpaper -f /nope.png
fails 2 "Unknown option" wallpaper --nope
fails 2 "Unknown command" nope
check "a mistake changes nothing" "$(sha256sum "$STATE/scheme.json")" "$before"
"$DIR/shell/scripts/sadaf" scheme set --notify -n nope 2>/dev/null; grep -q 'critical.*nope' "$T/told" && ok "errors as a notification" || bad "errors as a notification"

# A click shortcut and the picture-in-picture watcher talk to Hyprland
run toggle mine; check "a special workspace" "$(tail -n 1 "$T/asked")" 'dispatch hl.dsp.workspace.toggle_special("mine")'
run resizer 'A window' titleExact 50% 300 float,center
check "resizing a window" "$(grep -c 'BATCH.*float.*x = "50%", y = 300.*center' "$T/asked")" 1

# Newest emojis, without asking the internet here
cat > "$T/bin/curl" <<'X4'
#!/bin/sh
case "$*" in
    *emojibase*) echo '[{"unicode": "😀", "emoticon": ":D", "label": "grinning face", "tags": ["happy"]}]' ;;
    *) echo '{"METADATA": {}, "x-b": {"char": "B"}, "x-a": {"char": "B"}}' ;;
esac
X4
chmod +x "$T/bin/curl"
run emoji --fetch; run emoji
check "emojis are fetched" "$(tail -n 2 <<<"$OUT")" $'😀 :D grinning face happy\nB  nf-x-a nf-x-b'
check "with our own signs first" "$(head -n 1 <<<"$OUT")" "$(head -n 1 "$DIR/shell/cli/data/emojis.txt")"

mkdir "$T/colours"; OUT="$(HOME="$T/colours" python3 "$DIR/tests/command_colours.py" "$DIR/shell/scripts/sadaf" 2>&1)" \
    && ok "the same colours as ever" || bad "the same colours as ever: $OUT"
echo "RESULT: $PASS passed, $FAIL failed"; [[ "$FAIL" -eq 0 ]]
