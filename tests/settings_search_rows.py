#!/usr/bin/env python3
"""Lists every settings row for the search in Settings, from the pages' own source.

Pages exist only while they are open, so the search cannot ask them.
  python3 tests/settings_search_rows.py            check that the list is current
  python3 tests/settings_search_rows.py --update   write it again after changing a page
"""
import json, pathlib, re, sys

NEXUS = pathlib.Path(__file__).resolve().parent.parent / "shell/modules/nexus"
OUT = NEXUS / "navpane/SearchRows.qml"
ROWS = {"NavRow", "SelectRow", "StepperRow", "InfoRow", "PopupRow", "ToggleRow", "SliderRow", "TextFieldRow"}
# These show one chosen thing (a network, an app...), so a search cannot open them
NEEDS_CHOICE = {"WallpaperCategory", "NetworkDetailPage", "EthernetDetailPage", "BtDeviceInfo", "AppInfo"}
STRING = r'qsTr\("((?:[^"\\]|\\.)*)"\)'

files = {p.stem: p for p in NEXUS.rglob("*.qml")}


def blocks(text):
    """Every `Name {` with its own text, without the text of nested blocks."""
    text = re.sub(r"^\s*//.*$", "", text, flags=re.M)
    for m in re.finditer(r"(?<![\w.])([A-Z]\w*) \{", text):
        depth, i, own = 1, m.end(), []
        while depth:
            c = text[i]
            if c == '"':  # braces inside a string do not count
                j = i + 1
                while text[j] != '"':
                    j += 2 if text[j] == "\\" else 1
                if depth == 1:
                    own.append(text[i:j + 1])
                i = j + 1
                continue
            depth += (c == "{") - (c == "}")
            if depth == 1:
                own.append(c)
            i += 1
        yield m[1], "".join(own)


def literal(own, names):
    m = re.search(r"^\s*(?:%s): %s\s*$" % ("|".join(names), STRING), own, re.M)
    return m[1] if m else ""


def listed(service):
    """Rows of a list that is made from a service, such as the quick toggles."""
    service, _, part = service.partition(".")
    text = (NEXUS.parent.parent / f"services/{service}.qml").read_text(encoding="utf-8")
    if part:  # one of several lists, such as DashboardCards.wide
        text = text[re.search(rf"property \w+ {part}:", text).end():]
    found = (re.search(prop + r": \(\{(.*?)\}\)", text, re.S) for prop in ("names", "hints"))
    names, hints = (dict(re.findall(r"^\s*(\w+): " + STRING, m[1], re.M)) if m else {} for m in found)
    for key, label in names.items():
        yield service, label, hints.get(key, "")


def rows(name, seen=()):
    text = files[name].read_text(encoding="utf-8")
    kinds = ROWS | {made for made, base in re.findall(r"component (\w+): (\w+) \{", text) if base in ROWS}
    for kind, own in blocks(text):
        service = re.search(r"^\s*source: ([\w.]+)\s*$", own, re.M) if kind == "OrderEditor" else None
        if service:
            yield from listed(service[1])
        elif kind in kinds:
            label = literal(own, ["label", "text"])
            if label:
                yield name, label, literal(own, ["subtext", "status"])
        elif kind in files and kind not in seen and kind not in NEEDS_CHOICE and kind != name:
            yield from rows(kind, (*seen, name))


def title(name):
    text = files[name].read_text(encoding="utf-8")
    return literal(next(own for kind, own in blocks(text) if kind == "PageBase"), ["title"])


def generate():
    registry = (NEXUS / "PageCompRegistry.qml").read_text(encoding="utf-8")
    registry = registry[:registry.index("placeholderComp")]
    pages = [re.findall(r"^\s*(\w+) \{\}", part, re.M) for part in registry.split("StackPage {")[1:]]
    labels = re.findall(r'^            label: qsTr\("(.*)"\)', (NEXUS / "PageRegistry.qml").read_text(encoding="utf-8"), re.M)
    titles = [title(names[0]) for names in pages]
    if titles != labels:  # another order would open the wrong page
        sys.exit(f"  FAIL PageRegistry lists {labels}\n       PageCompRegistry has {titles}")

    out = ["// Made by tests/settings_search_rows.py --update from the settings pages. Do not edit.",
           "import QtQuick", "", "QtObject {", "    readonly property var rows: ["]
    count = 0
    for page, names in enumerate(pages):
        for sub, name in enumerate(names):
            if name in NEEDS_CHOICE:
                continue
            shown = title(name) if sub else ""
            shown = f'qsTranslate("{name}", "{shown}")' if shown else '""'
            for source, label, hint in rows(name):
                count += 1
                hint = f'qsTranslate("{source}", "{hint}")' if hint else '""'
                out += ["        {", f"            page: {page},", f"            subs: {json.dumps([sub] if sub else [])},",
                        f"            title: {shown},", f'            label: qsTranslate("{source}", "{label}"),',
                        f"            sub: {hint}", "        },"]
    out[-1] = "        }"
    return "\n".join(out + ["    ]", "}", ""]), count


text, count = generate()
if "--update" in sys.argv:
    OUT.write_text(text, encoding="utf-8")
    print(f"  wrote {count} rows")
elif count < 100 or not OUT.exists() or OUT.read_text(encoding="utf-8") != text:
    sys.exit("  FAIL the settings search list is out of date: run python3 tests/settings_search_rows.py --update")
else:
    print(f"  PASS the settings search knows all {count} rows")
