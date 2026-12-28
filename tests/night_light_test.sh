#!/usr/bin/env bash
# Night light: the schedule (node), then the real service with a pretend
# hyprsunset. pgrep and pkill are stand-ins, so a real one is never touched.
DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
node "$DIR/tests/night_light_test.js" || exit 1
if ! command -v quickshell >/dev/null; then echo "  SKIP the service needs Quickshell"; exit 0; fi
FAIL=0
T="$(mktemp -d)"; trap 'rm -rf "$T"' EXIT
mkdir -p "$T/bin" "$T/rt" "$T/app/services" "$T/app/utils"; chmod 700 "$T/rt"
cp "$DIR"/shell/services/NightLight.{qml,js} "$T/app/services/"
printf 'pragma Singleton\nimport Quickshell\nSingleton { property var cc: null }\n' > "$T/app/services/Weather.qml"
printf 'pragma Singleton\nimport Quickshell\nSingleton { readonly property string state: Quickshell.env("T") }\n' > "$T/app/utils/Paths.qml"
fake() { printf '#!/bin/sh\n%s\n' "$2" > "$T/bin/$1"; chmod +x "$T/bin/$1"; }
fake hyprsunset 'echo "$2" > "$T/light"'
fake hyprctl '[ -e "$T/light" ] && echo "$3" > "$T/light" && echo ok'
fake pgrep '[ -e "$T/light" ]'
fake pkill '[ -e "$T/light" ] && rm -f "$T/light"'
echo '{"mode":"always","temperature":3500}' > "$T/night-light.json"
cat > "$T/app/shell.qml" <<'Q'
import QtQuick
import Quickshell
import qs.services
ShellRoot {
    id: root
    property int step: 0
    readonly property var steps: [
        () => NightLight.active,
        () => NightLight.toggle(),
        () => NightLight.toggle(),
        () => NightLight.set("temperature", 3000),
        () => { NightLight.toggle(); NightLight.toggle(); NightLight.toggle(); },
        () => NightLight.set("mode", "off"),
        () => NightLight.set("mode", "always"),
        () => { for (let i = 0; i <= 50; i++) NightLight.setStrength(i / 50); },
        () => NightLight.set("mode", "off"),
        () => {},
        () => NightLight.setStrength(0.5),
        () => {},
        () => {}
    ]
    Timer {
        interval: 900; repeat: true; running: true; triggeredOnStart: true
        onTriggered: {
            if (root.step > 0)
                Quickshell.execDetached(["sh", "-c", 'echo "$1=$(cat "$T/light" 2>/dev/null || echo off)" >> "$T/log"', "sh", root.step.toString()]);
            if (root.step < root.steps.length)
                root.steps[root.step]();
            root.step++;
        }
    }
}
Q
env -u WAYLAND_DISPLAY -u DISPLAY -u QT_QPA_PLATFORMTHEME -u HYPRLAND_INSTANCE_SIGNATURE -u DBUS_SESSION_BUS_ADDRESS T="$T" PATH="$T/bin:$PATH" \
    HOME="$T" XDG_RUNTIME_DIR="$T/rt" QT_QPA_PLATFORM=offscreen timeout 14 quickshell -p "$T/app/shell.qml" > "$T/out" 2>&1
i=0
for want in "saved as on, is on after start:3500" "toggled off:off" "toggled on:3500" "new temperature:3000" "three quick presses end off:off" "mode off:off" "mode always:3000" "dragging the slider ends at the last value:1500" "mode off after dragging:off" "  and stays off:off" "strength while off shows it:3750" "  only for a moment:off" "  and stays away:off"; do
    i=$((i+1)); got="$(sed -n "s/^$i=//p" "$T/log" 2>/dev/null)"
    if [[ "$got" == "${want##*:}" ]]; then echo "  PASS ${want%:*}"; else echo "  FAIL ${want%:*}: got '$got', want '${want##*:}'"; FAIL=1; fi
done
got="$(tr -d ' \n' < "$T/night-light.json")"
if [[ "$got" == *'"mode":"off","temperature":3750'* ]]; then echo "  PASS the last choice is saved"; else echo "  FAIL saved: $got"; FAIL=1; fi
[[ "$FAIL" -eq 0 ]] || grep -v INFO "$T/out" | head -5
exit "$FAIL"
