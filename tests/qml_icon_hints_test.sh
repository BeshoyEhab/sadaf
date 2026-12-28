#!/usr/bin/env bash
# A button that only shows an icon must say what it does on hover, translated.
exec python3 -I - "$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/shell/modules" <<'P'
import pathlib, re, sys
root, seen, bad = pathlib.Path(sys.argv[1]), 0, []
for path in sorted(root.rglob("*.qml")):
    text = path.read_text(encoding="utf-8")
    # Components made from IconButton in this file, then every use of either
    names = {"IconButton"} | set(re.findall(r"component (\w+): IconButton \{", text))
    for m in re.finditer(r"(component \w+: )?\b(%s) \{" % "|".join(names), text):
        depth, i, own = 1, m.end(), ""
        while depth:  # only the button's own properties, not those of its children
            c = text[i]
            depth += (c == "{") - (c == "}")
            own += c if depth == 1 else ""
            i += 1
        if m[1]:
            continue
        base = re.search(r"component %s: IconButton \{(.*?)\n    \}" % m[2], text, re.S)
        seen += 1
        hint = re.search(r"^\s*tooltip:", own + (base[1] if base else ""), re.M)
        if not hint:
            bad.append(f"{path.relative_to(root)}:{text.count(chr(10), 0, m.start()) + 1}")
    for m in re.finditer(r'^\s*tooltip: "', text, re.M):
        bad.append(f"{path.relative_to(root)}:{text.count(chr(10), 0, m.start()) + 2} is not translated")
print(f"  {'FAIL' if bad else 'PASS'} {seen} icon buttons have a hint" + "".join(f"\n       without: {b}" for b in bad))
sys.exit(bool(bad) or seen < 40)
P
