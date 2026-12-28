#!/usr/bin/env bash
# Reloading Hyprland runs env.lua again with its own earlier result in the
# environment. No variable may grow because of that.
DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
LUA="$(command -v lua || command -v luajit)" || { echo "  SKIP needs lua"; exit 0; }
OUT="$("$LUA" - "$DIR/hyprland/.config/hypr/hyprland/env.lua" <<'L'
local env = { HOME = "/home/u", XDG_DATA_DIRS = "/opt/extra:/usr/share/:/usr/share" }
os.getenv = function(k) return env[k] end
hl = { env = function(k, v) env[k] = v end }
local function copy() local c = {} for k, v in pairs(env) do c[k] = v end return c end
local file = arg[1]
dofile(file); local first = copy()
for _ = 1, 5 do dofile(file) end
for k, v in pairs(env) do if first[k] ~= v then print("grew: " .. k) end end
print(env.XDG_DATA_DIRS)
L
)"
want="/home/u/.local/share/flatpak/exports/share:/var/lib/flatpak/exports/share:/usr/local/share:/usr/share:/opt/extra"
if [[ "$OUT" == "$want" ]]; then echo "  PASS six reloads: each folder once, your own kept"; else echo "  FAIL got: $OUT"; exit 1; fi
