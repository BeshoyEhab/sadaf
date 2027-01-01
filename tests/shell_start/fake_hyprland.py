"""Answers what the shell asks Hyprland: one or more screens side by side, two workspaces, one window.

usage: fake_hyprland.py <folder for the sockets> <screen names, with commas> <log of requests>
       fake_hyprland.py hyprctl [-j] <request>     the same answers on the command line

"hyprctl test open|close <workspace>", "test focus <screen number>" and "test unplug|plug <screen number>"
and "test bar <edge>" make something happen: the answers change and the shell gets the events that Hyprland 0.57 sends.
"""
import json
import os
import socket
import sys
import threading

if sys.argv[1] == "hyprctl":
    # Asked from the one that runs, which knows what happened since the start
    with socket.socket(socket.AF_UNIX) as s:
        s.connect(os.path.join(os.environ["XDG_RUNTIME_DIR"], "hypr/test/.socket.sock"))
        s.sendall(" ".join(a for a in sys.argv[2:] if not a.startswith("-")).encode())
        s.shutdown(socket.SHUT_WR)
        while part := s.recv(65536):
            sys.stdout.write(part.decode())
    print()
    sys.exit()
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
    "binds": [{"modmask": 64, "key": key, "description": does, "dispatcher": "exec", "arg": "",
               "submap": "", "keycode": 0, "mouse": False, "release": False, "repeat": False, "locked": False}
              for key, does in (("Return", "App: Terminal"), ("SUPER_L", "Shell: Toggle launcher"),
                                ("I", "Shell: Toggle nexus/settings"), ("TAB", "Workspace: Toggle overview"), ("Slash", "Shell: Toggle cheat sheet"))],
    "devices": {"mice": [], "tablets": [], "touch": [], "switches": [], "keyboards": [
        {"address": "0x2", "name": "test", "main": True, "layout": "us,ara", "variant": ",", "rules": "", "model": "",
         "options": "", "active_keymap": "English (US)", "capsLock": False, "numLock": False}]},
    "layers": {}, "layouts": ["dwindle"], "workspacerules": [], "configerrors": [""],
}
ANSWERS["activewindow"] = ANSWERS["clients"][0]
WINDOW = ANSWERS["clients"][0]
MONITORS = list(ANSWERS["monitors"])
LISTENERS = []


def tell(*lines):
    for line in lines:
        for s in LISTENERS:
            try:
                s.sendall((line + "\n").encode())
            except OSError:
                pass


def happen(what, number):
    if what == "open":
        ws = WS[number - 1]
        window = dict(WINDOW, address=f"0x{number + 1}", workspace={"id": number, "name": str(number)}, monitor=ws["monitorID"])
        ANSWERS["clients"].append(window)
        ANSWERS["activewindow"] = window
        ws["windows"] += 1
        tell(f"openwindow>>{number + 1},{number},kitty,A window", "activewindow>>kitty,A window", f"activewindowv2>>{number + 1}")
    elif what == "close":
        ANSWERS["clients"][:] = [c for c in ANSWERS["clients"] if c["address"] != f"0x{number + 1}"]
        ANSWERS["activewindow"] = {}
        WS[number - 1]["windows"] -= 1
        tell(f"closewindow>>{number + 1}", "activewindow>>,", "activewindowv2>>")
    elif what == "focus":
        for m in MONITORS:
            m["focused"] = m["id"] == number - 1
        ANSWERS["activeworkspace"] = WS[number - 1]
        tell(f"focusedmon>>{SCREENS[number - 1]},{number}", f"focusedmonv2>>{SCREENS[number - 1]},{number}")
    elif what == "bar": # On this edge: left, right, top, bottom
        for m in MONITORS:
            m["reserved"] = [60 if edge == number else 10 for edge in (0, 2, 1, 3)]
    elif what in ("unplug", "plug"):
        m = MONITORS[number - 1]
        there = what == "plug"
        ANSWERS["monitors"] = [x for x in MONITORS if there or x is not m]
        WS[number - 1].update(monitor=SCREENS[number - 1] if there else SCREENS[0], monitorID=number - 1 if there else 0)
        name = "monitoradded" if there else "monitorremoved"
        tell(f"{name}>>{m['name']}", f"{name}v2>>{m['id']},{m['name']},Test",
             f"moveworkspacev2>>{number},{number},{WS[number - 1]['monitor']}")


def answer(request):
    with open(log, "a", encoding="utf-8") as f:
        f.write(request + "\n")
    if request.startswith("[[BATCH]]"):
        return "\n\n\n".join(answer(r) for r in request[9:].split(";") if r)
    flags, slash, name = request.partition("/")
    words = (name if slash else flags).split()
    if words and words[0] == "test":
        happen(words[1], int(words[2]))
        return "ok"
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


def events(server):
    while True:
        LISTENERS.append(server.accept()[0])


if __name__ == "__main__":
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
