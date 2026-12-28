#!/usr/bin/env bash
# The battery charge limit, against a pretend battery and a scratch folder for
# the services. pkexec and systemctl are stand-ins: nothing here is root.
DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PASS=0; FAIL=0
check() { if [[ "$2" == "$3" ]]; then echo "  PASS $1"; PASS=$((PASS+1)); else echo "  FAIL $1: got '$2', want '$3'"; FAIL=$((FAIL+1)); fi; }
T="$(mktemp -d)"; trap 'rm -rf "$T"' EXIT
export T POWER_DIR="$T/power" UNIT_DIR="$T/units"; mkdir -p "$T/bin" "$POWER_DIR/BAT0" "$POWER_DIR/AC0" "$UNIT_DIR"
printf '#!/bin/bash\n[[ -e "$T/deny" ]] && { echo "Error executing command as another user: Request dismissed"; exit 126; }\necho asked >> "$T/asked"; exec "$@"\n' > "$T/bin/pkexec"
printf '#!/bin/bash\necho "$*" >> "$T/systemctl"\n' > "$T/bin/systemctl"; chmod +x "$T/bin/"*
b() { PATH="$T/bin:$PATH" bash "$DIR/shell/scripts/battery_limit.sh" "$@"; }
LEVEL="$POWER_DIR/BAT0/charge_control_end_threshold"; U="$UNIT_DIR/caelestia-battery-limit.service"

check "a laptop without a limit"     "$(b get | paste -sd,)" "LIMIT=,OTHER="
check "  cannot set one"             "$(b set 80; echo $?)" $'This laptop cannot limit charging\n1'
echo 100 > "$LEVEL"
check "reads the level"              "$(b get | paste -sd,)" "LIMIT=100,OTHER="
b set 80; check "sets it now"        "$? $(<"$LEVEL")" "0 80"
check "  and at every start"         "$(grep -c 'echo 80 >' "$U") $(tail -n 1 "$T/systemctl")" "1 enable --quiet caelestia-battery-limit.service"
check "  with one password"          "$(wc -l < "$T/asked")" "1"
for bad in 5 101 abc '80; rm -rf /' ''; do check "refuses '$bad'" "$(b set "$bad" >/dev/null; echo $?) $(<"$LEVEL")" "1 80"; done
touch "$T/deny"; check "cancelled password: says so, changes nothing" "$(b set 60; echo $?) $(<"$LEVEL")" $'Error executing command as another user: Request dismissed\n1 80'; rm "$T/deny"
b set 100; check "no limit removes the service" "$(<"$LEVEL") $([[ -e "$U" ]] && echo left)" "100 "

printf '[Unit]\nAfter=multi-user.target\n[Service]\nType=oneshot\nExecStart=/bin/sh -c "echo 60 > /sys/class/power_supply/BAT0/charge_control_end_threshold"\n[Install]\nWantedBy=multi-user.target\n' > "$UNIT_DIR/bat-multi-user.service"
cp "$UNIT_DIR/bat-multi-user.service" "$T/before"
check "sees another program's service" "$(b get | tail -n 1)" "OTHER=bat-multi-user.service"
b set 80; check "  and runs after it"  "$(grep -c '^After=.*bat-multi-user.service' "$U")" "1"
cmp -s "$T/before" "$UNIT_DIR/bat-multi-user.service"; check "  without changing it" "$?" "0"
if command -v systemd-analyze >/dev/null; then
    mkdir -p "$UNIT_DIR/multi-user.target.wants"; ln -s ../bat-multi-user.service ../caelestia-battery-limit.service "$UNIT_DIR/multi-user.target.wants/"
    check "  and systemd finds no loop"  "$(SYSTEMD_UNIT_PATH="$UNIT_DIR:/usr/lib/systemd/system" systemd-analyze verify --man=no "$U" multi-user.target 2>&1 | grep -iE 'cycle|caelestia-battery' | head -n 2)" ""
fi
b set 100; check "  no limit still wins over it" "$(<"$LEVEL") $(grep -c 'echo 100 >' "$U")" "100 1"
echo "RESULT: $PASS passed, $FAIL failed"; [[ "$FAIL" -eq 0 ]]
