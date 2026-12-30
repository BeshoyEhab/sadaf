#!/usr/bin/env bash
# Icons from the icon theme must not load in the background. That uses a thread
# that ends when the shell reloads, and KDE's icon loader is broken from then on:
# every icon is blank although its status is Ready.
DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
python3 - "${1:-$DIR/shell}" <<'P'
import pathlib, re, sys
root, bad, seen = pathlib.Path(sys.argv[1]), [], 0
for f in sorted(root.rglob("*.qml")):
    if "upstream" in f.relative_to(root).parts:
        continue
    text = f.read_text(encoding="utf-8")
    for m in re.finditer(r"\b(\w*Icon(?:Image)?|Image)\s*\{", text):
        # The object's own lines, without the objects inside it
        depth, own, i = 1, "", m.end()
        while depth and i < len(text):
            c = text[i]
            if c == "}": depth -= 1
            if depth == 1: own += c
            if c == "{": depth += 1
            i += 1
        icon = m[1] in ("IconImage", "ColouredIcon", "CachingIconImage") or "iconPath(" in own
        seen += icon
        if icon and re.search(r"\basynchronous:\s*(?!false\b)", own):
            bad.append(f"{f.relative_to(root)}:{text.count(chr(10), 0, m.start()) + 1}")
for b in bad:
    print(f"  FAIL {b}: remove 'asynchronous', icons break after a reload")
if seen < 10:
    sys.exit(f"  FAIL found only {seen} icons, is the pattern still right?")
if bad:
    sys.exit(1)
print(f"  PASS none of {seen} icons load in the background")
P
