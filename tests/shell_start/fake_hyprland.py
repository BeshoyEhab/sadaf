"""Answers what the shell asks Hyprland: one or more screens side by side, two workspaces, one window.

usage: fake_hyprland.py <folder for the sockets> <screen names, with commas> <log of requests>
       fake_hyprland.py hyprctl [-j] <request>     the same answers on the command line
"""
import json
import os
import socket
import sys
import threading

if sys.argv[1] == "hyprctl":
    folder, screen, log = "", os.environ["TEST_SCREEN"], os.devnull
else:
    folder, screen, log = sys.argv[1:4]
SCREENS = screen.split(",")
screen = SCREENS[0]
WS = [{"id": i, "name": str(i), "monitor": SCREENS[min(i, len(SCREENS)) - 1], "monitorID": min(i, len(SCREENS)) - 1, "windows": 2 - i, "hasfullscreen": False,
       "lastwindow": "0x1" if i == 1 else "0x0", "lastwindowtitle": "", "ispersistent": False} for i in (1, 2)]
ANSWERS = {
    "version": {"branch": "test", "commit": "test", "tag": "v0.57.2", "version": "0.57.2"},
    "status": {"configProvider": "lua"},
    "monitors": [{
        "id": n, "name": name, "description": "Test", "make": "Test", "model": "Test", "serial": "", "width": 1280,
        "height": 720, "physicalWidth": 300, "physicalHeight": 170, "refreshRate": 60.0, "x": 1280 * n, "y": 0, "scale": 1.0,
        "transform": 0, "focused": n == 0, "disabled": False, "dpmsStatus": True, "mirrorOf": "none", "vrr": False,
        "activeWorkspace": {"id": n + 1, "name": str(n + 1)}, "specialWorkspace": {"id": 0, "name": ""},
        "reserved": [0, 0, 0, 0], "availableModes": ["1280x720@60.00Hz"], "currentFormat": "XRGB8888"} for n, name in enumerate(SCREENS)],
    "workspaces": WS,
    "activeworkspace": WS[0],
    "clients": [{
        "address": "0x1", "title": "A window", "class": "kitty", "initialTitle": "", "initialClass": "kitty",
        "workspace": {"id": 1, "name": "1"}, "monitor": 0, "at": [10, 10], "size": [600, 400], "floating": False,
        "fullscreen": 0, "fullscreenClient": 0, "pinned": False, "mapped": True, "hidden": False, "pid": 1,
        "focusHistoryID": 0, "grouped": [], "tags": [], "xwayland": False}],
    "binds": [{"modmask": 64, "key": "Return", "description": "App: Terminal", "dispatcher": "exec", "arg": "",
               "submap": "", "keycode": 0, "mouse": False, "release": False, "repeat": False, "locked": False}],
    "devices": {"mice": [], "tablets": [], "touch": [], "switches": [], "keyboards": [
        {"address": "0x2", "name": "test", "main": True, "layout": "us", "variant": "", "rules": "", "model": "",
         "options": "", "active_keymap": "English (US)", "capsLock": False, "numLock": False}]},
    "layers": {}, "layouts": ["dwindle"], "workspacerules": [], "configerrors": [""],
}
ANSWERS["activewindow"] = ANSWERS["clients"][0]


def answer(request):
    with open(log, "a", encoding="utf-8") as f:
        f.write(request + "\n")
    if request.startswith("[[BATCH]]"):
        return "\n\n\n".join(answer(r) for r in request[9:].split(";") if r)
    flags, slash, name = request.partition("/")
    words = (name if slash else flags).split()
    if words and words[0] == "locked":
        return json.dumps({"locked": os.path.exists(os.environ.get("TEST_LOCKED", ""))})
    if words and words[-1] == "misc:allow_session_lock_restore":
        return json.dumps({"option": words[-1], "bool": True, "set": True})
    if words and words[0] == "getoption":
        return json.dumps({"option": words[-1], "int": 0, "float": 0.0, "str": "", "set": False})
    found = ANSWERS.get(words[0]) if words else None
    return "ok" if found is None else json.dumps(found)


def listen(name):
    s = socket.socket(socket.AF_UNIX)
    s.bind(os.path.join(folder, name))
    s.listen(64)
    return s


def events(server, keep=[]):
    while True:
        keep.append(server.accept()[0])


if __name__ == "__main__":
    if not folder:
        print(answer(" ".join(a for a in sys.argv[2:] if not a.startswith("-"))))
        sys.exit()
    os.makedirs(folder, exist_ok=True)
    threading.Thread(target=events, args=(listen(".socket2.sock"),), daemon=True).start()
    requests = listen(".socket.sock")
    while True:
        c = requests.accept()[0]
        try:
            c.settimeout(2)
            c.sendall(answer(c.recv(65536).decode()).encode())
        except OSError:
            pass
        c.close()
