#!/usr/bin/env bash
# Which parts of the screen give the mouse to the shell. An entry of that list must not store values of
# its own: after a live reload Qt can throw them away, and an open popout then closes as soon as the mouse is on it.
FILE="${1:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/shell/modules/drawers/Regions.qml}"
python3 - "$FILE" <<'P'
import re, sys
text = open(sys.argv[1]).read()
fail = 0
def check(name, bad):
    global fail
    print(f"  {'FAIL' if bad else 'PASS'} {name}" + "".join(f"\n    {b}" for b in bad))
    fail |= bool(bad)
entries = re.split(r"\n    (?=(?:component \w+: )?[A-Z]\w* \{)", text)[1:]
check("entries were found", [] if len(entries) > 30 else [f"only {len(entries)}"])
check("no entry stores values of its own", [e.splitlines()[0] for e in entries if re.search(r"^\s+(required |readonly |default )*property ", e, re.M)])
names = set(re.findall(r'objectName: "([^"]+)"', text))
want = ["bar", "popout", "notifications"] + [f"{k} {n}" for k in ("hover", "strip") for n in ("dashboard", "launcher", "session", "sidebar", "osd", "utilities")]
want += [f"slot {e}-{s}" for e in ("top", "bottom", "left", "right") for s in ("start", "center", "end")]
check("every panel has its entry", [w for w in want if w not in names])
sys.exit(fail)
P
