"""A mouse for the invisible screen: reads "x y" lines and moves there, "press" and "release".

usage: mouse.py <width> <height>     speaks zwlr_virtual_pointer_v1 to $WAYLAND_DISPLAY
"""
import os
import socket
import struct
import sys
import time

REGISTRY, CALLBACK, MANAGER, POINTER = 2, 3, 4, 5
size = [int(a) for a in sys.argv[1:3]]
wayland = socket.socket(socket.AF_UNIX)
wayland.connect(os.path.join(os.environ["XDG_RUNTIME_DIR"], os.environ["WAYLAND_DISPLAY"]))


def send(target, opcode, *values):
    body = b"".join(struct.pack("<I", v) if isinstance(v, int) else v for v in values)
    wayland.sendall(struct.pack("<II", target, (len(body) + 8) << 16 | opcode) + body)


def string(text):
    raw = text.encode() + b"\0"
    return struct.pack("<I", len(raw)) + raw + b"\0" * (-len(raw) % 4)


def exactly(count):
    data = b""
    while len(data) < count:
        part = wayland.recv(count - len(data))
        if not part:
            sys.exit("the screen is gone")
        data += part
    return data


send(1, 1, REGISTRY)
send(1, 0, CALLBACK)
found = None
while True:
    source, head = struct.unpack("<II", exactly(8))
    data = exactly((head >> 16) - 8)
    if source == REGISTRY and b"zwlr_virtual_pointer_manager_v1\0" in data:
        found = struct.unpack("<I", data[:4])[0]
    if source == CALLBACK:
        break
if found is None:
    sys.exit("no virtual mouse here")
send(REGISTRY, 0, found, string("zwlr_virtual_pointer_manager_v1"), 1, MANAGER)
send(MANAGER, 0, 0, POINTER)
for line in sys.stdin:
    if line.strip() in ("press", "release"):
        send(POINTER, 2, int(time.monotonic() * 1000) & 0xFFFFFFFF, 0x110, int(line.strip() == "press"))
        send(POINTER, 4)
        continue
    if line.startswith("wheel"):
        step = int(line.split()[1])
        now = int(time.monotonic() * 1000) & 0xFFFFFFFF
        send(POINTER, 5, 0)
        send(POINTER, 7, now, 0, (step * 15 * 256) & 0xFFFFFFFF, step & 0xFFFFFFFF)
        send(POINTER, 4)
        continue
    x, y = (int(v) for v in line.split())
    # Twice: the first one only enters the window
    for dx in (1, 0):
        send(POINTER, 1, int(time.monotonic() * 1000) & 0xFFFFFFFF, x + dx, y, *size)
        send(POINTER, 4)
        time.sleep(0.05)
