#!/usr/bin/env bash
# Stop charging the battery at a level, to make it last more years.
#
#   battery_limit.sh get        LIMIT=80 (empty: not supported), OTHER=<unit>
#   battery_limit.sh set <n>    20-100; asks for the password
#
# Many laptops forget the level when they restart, so a small systemd service
# sets it again. 100 removes that service. If another program's service sets a
# level too (OTHER), it is left alone and ours runs after it.
POWER="${POWER_DIR:-/sys/class/power_supply}"
UNITS="${UNIT_DIR:-/etc/systemd/system}"
UNIT=caelestia-battery-limit.service

files() { local f; for f in "$POWER"/BAT*/charge_control_end_threshold; do [[ -e "$f" ]] && echo "$f"; done; }
others() { grep -ls charge_control_end_threshold "$UNITS"/*.service 2>/dev/null | sed 's|.*/||' | grep -vxF "$UNIT"; }

unit_text() { # $1=level
    # Also after sleep: some laptops forget the level then. The direct
    # After=multi-user.target avoids an ordering loop with services that have it.
    cat <<EOF
[Unit]
Description=Stop charging the battery at $1%
After=multi-user.target suspend.target hibernate.target $(others | paste -sd' ')

[Service]
Type=oneshot
ExecStart=/bin/sh -c 'for f in /sys/class/power_supply/BAT*/charge_control_end_threshold; do echo $1 > "\$f"; done'

[Install]
WantedBy=multi-user.target suspend.target hibernate.target
EOF
}

case "${1:-}" in
    get)
        first="$(files | head -n 1)"
        echo "LIMIT=$([[ -n "$first" ]] && cat "$first" 2>/dev/null)"
        echo "OTHER=$(others | head -n 1)"
        ;;
    set)
        [[ "${2:-}" =~ ^[0-9]{2,3}$ && "$2" -ge 20 && "$2" -le 100 ]] || { echo "Choose a level from 20 to 100"; exit 1; }
        mapfile -t targets < <(files)
        [[ "${#targets[@]}" -gt 0 ]] || { echo "This laptop cannot limit charging"; exit 1; }
        text=""
        # With another service around, 100 has to be set again as well
        [[ "$2" == 100 && -z "$(others)" ]] || text="$(unit_text "$2")"
        # shellcheck disable=SC2016 # expanded by the root shell
        out="$(pkexec sh -c '
            level=$1; dir=$2; unit=$3; text=$4; shift 4
            for f in "$@"; do echo "$level" > "$f" || exit 1; done
            if [ -n "$text" ]; then
                printf "%s\n" "$text" > "$dir/$unit" && chmod 644 "$dir/$unit" && systemctl daemon-reload && systemctl enable --quiet "$unit"
            elif [ -e "$dir/$unit" ]; then
                systemctl disable --quiet "$unit"; rm -f "$dir/$unit"; systemctl daemon-reload
            fi' sh "$2" "$UNITS" "$UNIT" "$text" "${targets[@]}" 2>&1)" \
            || { grep . <<<"$out" | tail -n 1 | grep . || echo "The level was not changed"; exit 1; }
        ;;
    *) echo "Use: battery_limit.sh get | set <20-100>"; exit 1 ;;
esac
