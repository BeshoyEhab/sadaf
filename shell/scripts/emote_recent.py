#!/usr/bin/env python3
"""The recent emojis and the skin tone of Emote, as JSON. Only reads; prints nothing when there is no Emote."""
import io
import json
import os
import pickle
import sqlite3
import sys


class OnlyValues(pickle.Unpickler):
    """Lists, texts and numbers. Anything else in such a file could run commands."""

    def find_class(self, module, name):
        raise pickle.UnpicklingError(name)


path = os.path.join(os.environ.get("XDG_DATA_HOME") or os.path.expanduser("~/.local/share"), "Emote", "user_data")
try:
    with sqlite3.connect(f"file:{path}?mode=ro", uri=True) as file:
        saved = {bytes(k).decode(): OnlyValues(io.BytesIO(v)).load() for k, v in file.execute("SELECT key, value FROM Dict")}
    recent = [e for e in saved.get("recent_emojis", []) if isinstance(e, str)]
    tone = saved.get("skintone_index", 0)
    print(json.dumps({"recent": recent, "tone": tone if isinstance(tone, int) else 0}))
except (sqlite3.Error, pickle.UnpicklingError, ValueError, TypeError, AttributeError, EOFError, IndexError, KeyError):
    sys.exit(1)
