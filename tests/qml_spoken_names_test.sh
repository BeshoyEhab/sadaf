#!/usr/bin/env bash
# Everything that can be clicked or filled in needs a name for screen readers:
# accessibleName on StateLayer and the shared controls, Accessible.name on the
# others. IconButton uses its tooltip, buttons and text fields their text.
exec python3 -I - "$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/shell" <<'P'
import pathlib, re, sys
root, seen, bad = pathlib.Path(sys.argv[1]), 0, []
KINDS = "StateLayer|StyledSwitch|StyledSlider|FilledSlider|CustomSpinBox|SplitButton"
# These sit inside a control that already has the name
INSIDE = {"components/controls/StyledRadioButton.qml", "modules/nexus/common/ToggleRow.qml", "modules/dashboard/Tabs.qml"}
for folder in ("modules", "components"):
    for path in sorted((root / folder).rglob("*.qml")):
        name = str(path.relative_to(root))
        text = path.read_text(encoding="utf-8")
        for m in re.finditer(r"^(.*)\b(%s) \{" % KINDS, text, re.M):
            if name in INSIDE or m[1].strip().startswith("//"):
                continue
            depth, i, own = 1, m.end(), ""
            while depth:
                c = text[i]
                depth += (c == "{") - (c == "}")
                own += c if depth == 1 else ""
                i += 1
            seen += 1
            if not re.search(r"^\s*(accessibleName|Accessible\.name):", own, re.M):
                if m[2] == "SplitButton":  # says the choice
                    continue
                bad.append(f"{name}:{text.count(chr(10), 0, m.start()) + 1} {m[2]}")
print(f"  {'FAIL' if bad else 'PASS'} {seen} controls have a name for screen readers" + "".join(f"\n       without: {b}" for b in bad))
sys.exit(bool(bad) or seen < 60)
P
