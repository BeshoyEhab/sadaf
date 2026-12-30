# What a screen reader is told about the running shell, over the test's own bus.
#   screen_reader.py names           fails on a visible control without a name
#   screen_reader.py press <name>    presses the button with that name
#   screen_reader.py says <text>     fails when no visible text has this in it
import sys

import gi

gi.require_version("Atspi", "2.0")
from gi.repository import Atspi  # noqa: E402

CONTROLS = {"button", "push button", "check box", "toggle button", "radio button", "slider", "text", "entry", "password text"}


def walk(item, depth=0):
    if item is None or depth > 60:
        return
    yield item
    for i in range(item.get_child_count()):
        yield from walk(item.get_child_at_index(i), depth + 1)


Atspi.init()
Atspi.set_timeout(12000, 12000)
found, unnamed = 0, []
for item in walk(Atspi.get_desktop(0)):
    try:
        role, name = item.get_role_name(), item.get_name() or ""
        if not item.get_state_set().contains(Atspi.StateType.SHOWING):
            continue
        if sys.argv[1] == "says" and sys.argv[2] in name + "\n" + (item.get_description() or ""):
            sys.exit()
        if role not in CONTROLS:
            continue
    except gi.repository.GLib.Error:  # Closed in the meantime
        continue
    found += 1
    if sys.argv[1] == "press" and name == sys.argv[2]:
        sys.exit(not item.get_action_iface().do_action(0))
    if role == "password text":  # Qt sends no name for these, only the description
        name = item.get_description() or ""
    if not name.strip():
        parent = item.get_parent()
        near = [c.get_name() for c in walk(parent) if c.get_name()][:3] if parent else []
        unnamed.append(f"{role} near {near}")
if sys.argv[1] == "press":
    sys.exit(f"no button {sys.argv[2]}")
if sys.argv[1] == "says":
    sys.exit(f"nothing says {sys.argv[2]}")
if not found or unnamed:
    sys.exit(f"{found} controls, without a name: {unnamed}")
