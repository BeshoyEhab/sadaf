#!/usr/bin/env bash
# Clicking a Wi-Fi network: ask for the password when it is needed, and keep the
# current connection until there is something to connect with. Runs the shell's
# real code against a pretend nmcli; the real network is never touched.
DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
if ! command -v quickshell >/dev/null || [[ ! -d "$DIR/build/qml/Caelestia" ]]; then
    echo "  SKIP needs Quickshell and the built plugin"; exit 0
fi
PASS=0; FAIL=0
check() { if eval "$2"; then echo "  PASS $1"; PASS=$((PASS+1)); else echo "  FAIL $1: $RESULT | $(paste -sd';' "$S/log")"; FAIL=$((FAIL+1)); fi; }
T="${KEEP_T:-$(mktemp -d)}"; mkdir -p "$T"; [[ -n "${KEEP_T:-}" ]] || trap 'rm -rf "$T"' EXIT
mkdir -p "$T/bin" "$T/app/services" "$T/app/utils"
cp "$DIR/shell/services/Nmcli.qml" "$T/app/services/"; cp "$DIR/shell/utils/NetworkConnection.qml" "$T/app/utils/"

cat > "$T/app/shell.qml" <<'Q'
import QtQuick
import Quickshell
import qs.services
import qs.utils

ShellRoot {
    id: root

    readonly property var net: ({ ssid: Quickshell.env("T_SSID"), bssid: "AA:BB:CC:DD:EE:FF", isSecure: true, security: Quickshell.env("T_SEC") })
    property int asked: 0
    property int polls: 0

    Component.onCompleted: Nmcli.getNetworks(() => {})
    Timer {
        interval: 100
        repeat: true
        running: true
        onTriggered: {
            root.polls++;
            if (Nmcli.active && !click.done && Nmcli.savedConnectionSsids.length >= 3)
                click.start();
            if (root.polls % 5 === 0)
                Nmcli.getNetworks(() => {});
        }
    }
    Timer {
        id: click

        property bool done: false

        interval: 50
        onTriggered: {
            done = true;
            NetworkConnection.handleConnect(root.net, null, n => {
                root.asked++;
                console.log("RESULT asked", n.ssid);
                const pw = Quickshell.env("T_PW");
                if (!pw || root.asked > 1)
                    return;
                const report = r => console.log("RESULT password", r.success);
                if (Quickshell.env("T_VIA") === "settings")
                    Nmcli.addHiddenNetwork(n.ssid, pw, "wpa", false, report);
                else
                    NetworkConnection.connectWithPassword(n, pw, report);
            });
            end.start();
        }
    }
    Timer {
        id: end

        interval: 2500
        onTriggered: console.log("RESULT end asked=" + root.asked + " active=" + (Nmcli.active?.ssid ?? "none"))
    }
}
Q

cat > "$T/bin/nmcli" <<'N'
#!/usr/bin/env bash
# profiles: uuid|name|ssid|timestamp|password state (good, bad, none)
S="$FAKE_NM"; a="$*"
find_ssid() { awk -F'|' -v s="$1" '$3==s || $2==s {l=$0} END{print l}' "$S/profiles"; }
up() { # ssid, password state
    if [[ "$2" == good ]]; then echo "$1" > "$S/active"; echo "successfully activated"; exit 0; fi
    echo Home > "$S/active"   # NetworkManager falls back to a known network
    echo "Error: Connection activation failed: (7) Secrets were required, but not provided." >&2; exit 4
}
case "$a" in
    *"-g ACTIVE,SIGNAL,FREQ,SSID,BSSID,SECURITY"*)
        for n in Home Empty Office Stale New Corp; do
            [[ "$(<"$S/active")" == "$n" ]] && y=yes || y=no
            echo "$y:80:2412 MHz:$n:AA\:BB\:CC\:DD\:EE\:FF:WPA2"
        done ;;
    *"UUID,TYPE,TIMESTAMP"*) awk -F'|' '{print $1":802-11-wireless:"$4}' "$S/profiles" ;;
    *"-f NAME,TYPE"*) awk -F'|' '{print $2":802-11-wireless"}' "$S/profiles" ;;
    *"-g 802-11-wireless.ssid"*) shift 4; for u in "$@"; do awk -F'|' -v u="$u" '$1==u{print $3"\n"}' "$S/profiles"; done ;;
    *"802-11-wireless.ssid,"*" show "*) l=$(find_ssid "${@: -1}"); IFS='|' read -r _ _ s _ <<<"$l"; echo "802-11-wireless.ssid:$s"; echo "802-11-wireless-security.key-mgmt:wpa-psk" ;;
    "connection show "*) [[ -n "$(find_ssid "$3")" ]] || exit 10 ;;
    "connection delete "*) echo "$a" >> "$S/log"; grep -v "|$3|" "$S/profiles" > "$S/p"; mv "$S/p" "$S/profiles" ;;
    "connection add "*) echo "add" >> "$S/log"; [[ "$a" == *"psk right-password"* ]] && p=good || p=bad; echo "u9|$6|$6|0|$p" >> "$S/profiles" ;;
    "connection up "*) echo "$a" >> "$S/log"; IFS='|' read -r _ _ s _ p <<<"$(find_ssid "$3")"; up "$s" "$p" ;;
    "connection down "*) echo "$a" >> "$S/log"; : > "$S/active" ;;
    "device wifi connect "*) echo "$a" >> "$S/log"; IFS='|' read -r _ _ _ _ p <<<"$(find_ssid "$4")"; up "$4" "${p:-none}" ;;
    *) ;;
esac
exit 0
N
chmod +x "$T/bin/nmcli"

start() { # case, ssid, security, password, where it is typed
    local s="$T/$1"; mkdir -p "$s/rt"; chmod 700 "$s/rt"; : > "$s/log"; echo Home > "$s/active"
    printf '%s\n' 'u1|Home 1|Home|100|good' 'u2|Empty|Empty|0|none' 'u3|Office|Office|100|good' 'u4|Stale|Stale|100|bad' > "$s/profiles"
    env -u WAYLAND_DISPLAY -u DISPLAY -u QT_QPA_PLATFORMTHEME -u HYPRLAND_INSTANCE_SIGNATURE -u DBUS_SESSION_BUS_ADDRESS \
        FAKE_NM="$s" T_SSID="$2" T_SEC="$3" T_PW="${4:-}" T_VIA="${5:-bar}" PATH="$T/bin:$PATH" QT_QPA_PLATFORM=offscreen \
        HOME="$s" XDG_RUNTIME_DIR="$s/rt" XDG_CACHE_HOME="$s/c" XDG_STATE_HOME="$s/s" XDG_CONFIG_HOME="$s/cfg" \
        QML2_IMPORT_PATH="$DIR/build/qml" QML_IMPORT_PATH="$DIR/build/qml" \
        timeout 12 quickshell -p "$T/app/shell.qml" > "$s/out" 2>&1 &
    local pid=$!
    ( for _ in $(seq 110); do grep -q 'RESULT end' "$s/out" 2>/dev/null && break; sleep 0.1; done; kill "$pid" 2>/dev/null ) &
}
result() { S="$T/$1"; RESULT=$(grep -o 'RESULT.*' "$S/out" | sed 's/RESULT //' | paste -sd,); }

start empty Empty WPA2; start new New WPA2; start office Office WPA2; start stale Stale WPA2
start corp Corp "WPA2 802.1X"; start right Empty WPA2 right-password; start wrong Empty WPA2 wrong-password
start sright Empty WPA2 right-password settings; start swrong Empty WPA2 wrong-password settings
wait

result empty;  check "saved without a password: asks" '[[ "$RESULT" == *"end asked=1"* ]]'
check "  and keeps the current connection" '[[ "$RESULT" == *"active=Home" && ! -s "$S/log" ]]'
result new;    check "unknown network: asks, connection kept" '[[ "$RESULT" == *"end asked=1 active=Home" && ! -s "$S/log" ]]'
result office; check "known network: connects without asking" '[[ "$RESULT" == *"end asked=0 active=Office" ]]'
check "  without dropping the old one first" '! grep -q down "$S/log"'
result stale;  check "saved password no longer right: asks" '[[ "$RESULT" == *"end asked=1"* ]]'
result corp;   check "company login network: no pointless password box" '[[ "$RESULT" == *"end asked=0"* ]]'
result right;  check "right password: connects" '[[ "$RESULT" == *"password true"*"active=Empty" ]]'
result wrong;  check "wrong password: reports it" '[[ "$RESULT" == *"password false"* && "$RESULT" != *"password true"* ]]'
result sright; check "Settings, right password: connects" '[[ "$RESULT" == *"password true"*"active=Empty" ]]'
result swrong; check "Settings, wrong password: reports it" '[[ "$RESULT" == *"password false"* && "$RESULT" != *"password true"* ]]'
echo "RESULT: $PASS passed, $FAIL failed"; [[ "$FAIL" -eq 0 ]]
