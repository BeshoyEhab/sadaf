"""Reads "layout targets" and checks that every widget of the bar can be seen.

usage: bar_widgets.py <edge: 0 left, 1 right, 2 top, 3 bottom> <screen width> <height> [<widget>...]
The widgets are those that must be there, usually the ones of the default bar.
Prints what is wrong, or the middle of the last status icon.
"""
import json
import sys

edge, width, height = map(int, sys.argv[1:4])
along, size = ("y", "h") if edge < 2 else ("x", "w")
regions = [t for t in json.load(sys.stdin) if t["kind"] == "frame"]
items = [i for t in regions for i in t["items"]]
wrong = []
wanted = set(sys.argv[4:]) or {"logo", "workspaces", "activeWindow", "clock", "statusIcons", "power"}
if missing := wanted - {i["type"] for i in items}:
    wrong.append(f"missing: {', '.join(sorted(missing))}")
for i in items:
    if i["type"] not in ("tray", "media") and min(i["w"], i["h"]) < 8:
        wrong.append(f"{i['type']} is {i['w']} x {i['h']}")
    middle = i["x"] + i["w"] / 2, i["y"] + i["h"] / 2
    from_edge = (middle[0], width - middle[0], middle[1], height - middle[1])[edge]
    if not 10 < from_edge < 50 or i[along] < 0 or i[along] + i[size] > (height if edge < 2 else width):
        wrong.append(f"{i['type']} is not in the bar: {i['x']}, {i['y']}, {i['w']} x {i['h']}")
# What people see at once: uneven gaps, also on the two sides of the title
for t in regions:
    seen = sorted((i for i in t["items"] if min(i["w"], i["h"]) > 0), key=lambda i: i[along])
    gaps = [b[along] - a[along] - a[size] for a, b in zip(seen, seen[1:])]
    if gaps and max(gaps) - min(gaps) > 1:
        wrong.append(f"uneven gaps between {', '.join(i['type'] for i in seen)}: {gaps}")
    for i in seen:
        across = i["x"] + i["w"] / 2 if edge < 2 else i["y"] + i["h"] / 2
        bar = t["x"] + t["w"] / 2 if edge < 2 else t["y"] + t["h"] / 2
        if abs(across - bar) > 1:
            wrong.append(f"{i['type']} is {across - bar} beside the middle of the bar")
    if t["region"] == "center" and seen:
        middle = (seen[0][along] + seen[-1][along] + seen[-1][size]) / 2
        screen = (height if edge < 2 else width) / 2
        room = [i for r in regions if r["region"] != "center" for i in r["items"] if i[size] > 0]
        before = max([i[along] + i[size] for i in room if i[along] < middle], default=0)
        after = min([i[along] for i in room if i[along] > middle], default=screen * 2)
        gaps = seen[0][along] - before, after - seen[-1][along] - seen[-1][size]
        if before and after < screen * 2 and abs(gaps[0] - gaps[1]) > 2:
            wrong.append(f"uneven gaps beside the center: {gaps}")
items.sort(key=lambda i: i[along])
seen = [i for i in items if min(i["w"], i["h"]) > 0]  # An empty one covers nothing
for a, b in zip(seen, seen[1:]):
    if a[along] + a[size] > b[along] + 1:
        wrong.append(f"{a['type']} covers {b['type']}")
print("\n".join(wrong))
for i in items:
    if i["type"] == "statusIcons":
        last = i[along] + i[size] - 20
        print(*(round(v) for v in ((i["x"] + i["w"] / 2, last) if edge < 2 else (last, i["y"] + i["h"] / 2))))
sys.exit(bool(wrong))
