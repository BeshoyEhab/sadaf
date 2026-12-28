#!/usr/bin/env bash
# Saved notifications: the rules (node), then clearing pictures nobody uses.
DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"; FAIL=0
node "$DIR/tests/notif_history_test.js" || FAIL=1
T="$(mktemp -d)"; trap 'rm -rf "$T"' EXIT; mkdir "$T/c"
a=00000000000000aa b=00000000000000bb c=00000000000000cc
touch -d '2 hours ago' "$T/c/$a.png" "$T/c/$b.png" "$T/c/mine.png"; touch "$T/c/$c.png"
prune() { bash "$DIR/shell/scripts/prune_notif_images.sh" "$@"; (cd "$T/c" && echo *); }
is() { if [[ "$2" == "$3" ]]; then echo "  PASS $1"; else echo "  FAIL $1: got '$2', want '$3'"; FAIL=1; fi; }
is "no saved file: nothing is deleted" "$(prune "$T/c" "$T/none")" "$a.png $b.png $c.png mine.png"
echo "[{\"image\":\"/x/$a.png\"}]" > "$T/n.json"
is "only the old unused picture goes" "$(prune "$T/c" "$T/n.json")" "$a.png $c.png mine.png"
echo "[]" > "$T/n.json"
is "none used" "$(prune "$T/c" "$T/n.json")" "$c.png mine.png"
# Scrolled-away groups lay over the header: a click on Do not disturb cleared one
is "the list does not take clicks outside its frame" \
    "$(awk '/StyledFlickable \{/{f=1} f&&/^            clip: true$/{print "clipped"; exit}' "$DIR/shell/modules/sidebar/NotifDock.qml")" clipped
exit "$FAIL"
