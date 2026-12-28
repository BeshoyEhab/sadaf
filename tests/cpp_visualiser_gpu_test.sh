#!/usr/bin/env bash
# The desktop visualiser repaints up to 30 times a second. As a
# QQuickPaintedItem it was rasterised on the CPU and uploaded every time
# (16% of a core at 1920 px, against 4% as a mesh), so keep it on the GPU.
set -uo pipefail
DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/shell/plugin/src/Caelestia/Internal"
FAIL=0
check() { if eval "$2"; then echo "  PASS $1"; else echo "  FAIL $1"; FAIL=1; fi; }

check "visualiser is not CPU painted" '! grep -qE "QQuickPaintedItem|QPainter" "$DIR"/visualiserbars.{hpp,cpp}'
check "visualiser builds a scene-graph mesh" 'grep -q "VisualiserBars::updatePaintNode" "$DIR/visualiserbars.cpp"'
check "a resize redraws the mesh" 'grep -A4 "VisualiserBars::geometryChange" "$DIR/visualiserbars.cpp" | grep -q "update()"'
# Blurring the bars behind the clock plate redrew the desktop twice per step.
BG="$DIR/../../../../modules/background/Background.qml"
check "the clock blurs the wallpaper, not the moving bars" '[[ -f "$BG" ]] && ! grep -q "wallpaper: behindClock" "$BG"'
exit "$FAIL"
