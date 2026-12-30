#!/usr/bin/env bash
# Scrolling changes a volume or brightness only where the user wants it, one step per notch.
M="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/shell/modules"; FAIL=0
check() { if [[ -z "$2" ]]; then echo "  PASS $1"; else echo "  FAIL $1:"; echo "$2"; FAIL=1; fi; }
# A handler beside the function of CustomMouseArea gets every tiny movement of a touchpad
check "no mouse area takes the wheel past the counting" \
    "$(grep -rlE '^\s*CustomMouseArea \{|: CustomMouseArea \{' "$M" --include=*.qml | xargs grep -nE 'onWheel: ')"
sliders="$(python3 - "$M" <<'P'
import re, sys, pathlib
for f in sorted(pathlib.Path(sys.argv[1]).rglob("*.qml")):
    if f.name == "Bar.qml": continue  # Has switches of its own
    text = f.read_text()
    wheels = len(re.findall(r"function onWheel\(.*?\n\s*\}\n", text, re.S)) if re.search(r"function onWheel[\s\S]{0,400}?(Volume\(|Increment|Brightness\()", text) else 0
    if wheels > text.count("scrolls: GlobalConfig.services.scrollSliders"): print(f"{f.name}: {wheels} react to the wheel")
P
)"
check "every slider that scrolling changes has the switch" "$sliders"
exit "$FAIL"
