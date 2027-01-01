#!/usr/bin/env python3
"""Makes assets/emojis.tsv for the emoji picker, from the data.json of emojibase-data (MIT):
    curl -fsSLO https://cdn.jsdelivr.net/npm/emojibase-data@16.0.3/en/data.json
    curl -fsSLO https://www.unicode.org/Public/emoji/16.0/emoji-test.txt
    make_emojis.py data.json emoji-test.txt > ../assets/emojis.tsv
The second one has the right way to write each; emojibase adds the sign for "as a picture" where none belongs.
One line each: group, emoji, name, other words, the five skin tones (light to dark)."""
import json
import sys



def plain(emoji):
    return emoji.replace("\ufe0f", "")


right = {}
for line in open(sys.argv[2], encoding="utf-8"):
    if "; fully-qualified" in line:
        emoji = "".join(chr(int(c, 16)) for c in line.split(";")[0].split())
        right[plain(emoji)] = emoji

rows = []
for one in json.load(open(sys.argv[1], encoding="utf-8")):
    if one.get("group") in (None, 2):  # Letters of flags, and skin tones and hair by themselves
        continue
    tones = {s["tone"]: right[plain(s["emoji"])] for s in one.get("skins", []) if isinstance(s["tone"], int)}
    tones = [tones[n] for n in range(1, 6)] if len(tones) == 5 else []
    words = [w for w in " ".join(one.get("tags", [])).split() if w not in one["label"].split()]
    rows.append((one["order"], [str(one["group"]), right[plain(one["emoji"])], one["label"], " ".join(dict.fromkeys(words)), " ".join(tones)]))
print("# Made by scripts/make_emojis.py from emojibase-data 16.0.3, (c) 2017-2019 Miles Johnson, MIT license")
for _, row in sorted(rows, key=lambda r: r[0]):
    print("\t".join(row))
