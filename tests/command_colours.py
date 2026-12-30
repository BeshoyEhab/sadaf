"""Colours of three plain pictures in every variant, flavour and mode, compared with command_colours.json.

usage: command_colours.py <sadaf command> [--write]    HOME must be a scratch folder

The list was made with the Python library that the command used before 2026-12-30,
so a difference means that everybody's colours change.
"""
import json
import os
import struct
import subprocess
import sys
import zlib
from concurrent.futures import ThreadPoolExecutor

NAMES = ["primary", "secondaryContainer", "tertiary", "surface", "surfaceContainerHigh", "onSurfaceVariant", "error", "term1", "term4", "klink"]
VARIANTS = ["tonalspot", "vibrant", "expressive", "fidelity", "fruitsalad", "monochrome", "neutral", "rainbow", "content"]
PICTURES = {"blue": (20, 60, 200), "red": (220, 40, 30), "olive": (120, 130, 60)}


def png(path, width, height, colour_at):
    rows = b"".join(b"\0" + b"".join(bytes(colour_at(x)) for x in range(width)) for _ in range(height))
    parts = (b"IHDR", struct.pack(">IIBBBBB", width, height, 8, 2, 0, 0, 0)), (b"IDAT", zlib.compress(rows)), (b"IEND", b"")
    with open(path, "wb") as f:
        f.write(b"\x89PNG\r\n\x1a\n")
        for kind, data in parts:
            f.write(struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data)))


def main():
    command, home = sys.argv[1], os.environ["HOME"]
    for name, colour in PICTURES.items():
        png(f"{home}/{name}.png", 160, 90, lambda _, c=colour: c)

    def colours(look):
        # Each with a home of its own, as the current scheme decides the look
        picture, variant, flavour, mode = look
        own = f"{home}/{'-'.join(look)}"
        os.makedirs(f"{own}/.local/state/caelestia")
        with open(f"{own}/.local/state/caelestia/scheme.json", "w", encoding="utf-8") as f:
            json.dump({"name": "dynamic", "flavour": flavour, "mode": mode, "variant": variant, "colours": {"primary": "000000"}}, f)
        out = subprocess.run([command, "wallpaper", "-p", f"{home}/{picture}.png", "--no-smart"], env=dict(os.environ, HOME=own),
                             capture_output=True, text=True, check=True).stdout
        found = json.loads(out)["colours"]
        return " ".join(look), " ".join(found[n].lower() for n in NAMES)

    looks = [(p, v, f, m) for p in PICTURES for v in VARIANTS for f in ("default", "hard") for m in ("dark", "light")]
    with ThreadPoolExecutor(4) as pool:
        found = dict(pool.map(colours, looks))
    path = os.path.splitext(os.path.abspath(__file__))[0] + ".json"
    if "--write" in sys.argv:
        with open(path, "w", encoding="utf-8") as f:
            json.dump(found, f, indent=1)
            f.write("\n")
    with open(path, encoding="utf-8") as f:
        expected = json.load(f)
    different = [f"{k}: want {expected.get(k)}, got {v}" for k, v in found.items() if expected.get(k) != v]
    print("\n".join(different[:3]))
    return bool(different) or len(found) != len(expected)


if __name__ == "__main__":
    sys.exit(main())
