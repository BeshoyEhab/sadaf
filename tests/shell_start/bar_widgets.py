"""Reads "layout targets" and checks that every widget of the bar can be seen.

usage: bar_widgets.py <edge: 0 left, 1 right, 2 top, 3 bottom> <screen width> <height>
Prints what is wrong, or the middle of the last status icon.
"""
import json
import sys

edge, width, height = map(int, sys.argv[1:4])
along, size = ("y", "h") if edge < 2 else ("x", "w")
regions = [t for t in json.load(sys.stdin) if t["kind"] == "frame"]
items = [i for t in regions for i in t["items"]]
wrong = []
wanted = {"logo", "workspaces", "activeWindow", "clock", "statusIcons", "power"}
if missing := wanted - {i["type"] for i in items}:
    wrong.append(f"missing: {', '.join(sorted(missing))}")
for i in items:
    if i["type"] != "tray" and min(i["w"], i["h"]) < 8:
        wrong.append(f"{i['type']} is {i['w']} x {i['h']}")
    middle = i["x"] + i["w"] / 2, i["y"] + i["h"] / 2
    from_edge = (middle[0], width - middle[0], middle[1], height - middle[1])[edge]
    if not 10 < from_edge < 50 or i[along] < 0 or i[along] + i[size] > (height if edge < 2 else width):
        wrong.append(f"{i['type']} is not in the bar: {i['x']}, {i['y']}, {i['w']} x {i['h']}")
items.sort(key=lambda i: i[along])
for a, b in zip(items, items[1:]):
    if a[along] + a[size] > b[along] + 1:
        wrong.append(f"{a['type']} covers {b['type']}")
print("\n".join(wrong))
for i in items:
    if i["type"] == "statusIcons":
        last = i[along] + i[size] - 20
        print(*(round(v) for v in ((i["x"] + i["w"] / 2, last) if edge < 2 else (last, i["y"] + i["h"] / 2))))
sys.exit(bool(wrong))
