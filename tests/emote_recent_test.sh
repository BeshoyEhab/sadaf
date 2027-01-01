#!/usr/bin/env bash
# Taking over the recent emojis of Emote: values only, whatever such a file says
DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
T="$(mktemp -d)"; trap 'rm -rf "$T"' EXIT; export T XDG_DATA_HOME="$T"; FAIL=0
ok() { if [[ "$2" == "$3" ]]; then echo "  PASS $1"; else echo "  FAIL $1: got '$2', want '$3'"; FAIL=1; fi; }
get() { python3 "$DIR/shell/scripts/emote_recent.py" 2>&1; echo "=$?"; }
make() { mkdir -p "$T/Emote"; rm -f "$T/Emote/user_data"; python3 - "$1" <<'P'
import os, pickle, sqlite3, sys
class Bad:
    def __reduce__(self): return os.system, (f"touch {os.environ['T']}/ran",)
recent = Bad() if sys.argv[1] == "bad" else ["👋🏿", "😀", 5]
with sqlite3.connect(os.environ["T"] + "/Emote/user_data") as f:
    f.execute("CREATE TABLE Dict (key BLOB UNIQUE NOT NULL, value BLOB NOT NULL)")
    for k, v in {"recent_emojis": recent, "skintone_index": 5}.items(): f.execute("INSERT INTO Dict VALUES (?, ?)", (k.encode(), pickle.dumps(v)))
P
}
ok "no Emote" "$(get)" "=1"
make good; ok "recent ones and the skin tone" "$(get)" '{"recent": ["\ud83d\udc4b\ud83c\udfff", "\ud83d\ude00"], "tone": 5}'$'\n=0'
make bad; ok "a file that wants to run something" "$(get) $(ls "$T/ran" 2>/dev/null)" "=1 "
echo nonsense > "$T/Emote/user_data"; ok "a broken file" "$(get)" "=1"
exit $FAIL
