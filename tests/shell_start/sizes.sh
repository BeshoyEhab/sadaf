# The size of each panel: it follows, stays on the screen, opens while it is changed and goes again. Part of looks.sh
# Once it has come to rest
extent() {
    local now last=""
    for _ in {1..20}; do now="$(ipc testBar extent "$1")"; [[ "$now" == "$last" ]] && break; last="$now"; sleep 0.2; done; echo "$now"
}
bad() { echo "  FAIL size: $1"; FAIL=1; }
for p in dashboard launcher sidebar session osd; do
    ipc testBar resize "$p" scale 1 >/dev/null
    for _ in {1..20}; do [[ " $(ipc testBar open) " == *" $p "* ]] && break; sleep 0.05; ipc testBar resize "$p" scale 1 >/dev/null; done # A slow computer looks when it has closed again
    [[ " $(ipc testBar open) " == *" $p "* ]] || bad "$p does not open while it is changed ($(ipc testBar open))"
    sleep 0.5; read -r w h _ <<<"$(extent "$p")"
    ipc testBar resize "$p" scale 0.8 >/dev/null; sleep 0.7; read -r w2 h2 _ <<<"$(extent "$p")"
    ((w2 * 100 > w * 70 && w2 * 100 < w * 86)) || bad "$p at 80 % is $w2 wide, usually $w"
    ipc testBar resize "$p" scale 2 >/dev/null; sleep 0.9; read -r w3 h3 x y W H <<<"$(extent "$p")"
    ((w3 >= w && x >= -2 && y >= -2 && x + w3 <= W + 2 && y + h3 <= H + 2)) || bad "$p as large as it gets leaves the screen: $w3 x $h3 at $x $y of $W x $H"
    picture "size $p"; check "size of $p"
    ipc testBar usualSize "$p" >/dev/null; sleep 0.7; read -r w4 _ <<<"$(extent "$p")"
    ((w4 - w <= 1 && w - w4 <= 1)) || bad "$p is $w4 wide after going back, not $w"
    ipc testBar resized >/dev/null; sleep 0.6
done
ipc testBar resize sidebar widthScale 1.3 >/dev/null; sleep 0.7
[[ "$(ipc testBar open)" == *sidebar* ]] || bad "the sidebar is not shown"
sleep 2; [[ "$(ipc testBar open)" == nothing ]] || bad "$(ipc testBar open) stays open afterwards"
ipc testBar usualSize sidebar >/dev/null; sleep 0.3; ipc testBar resized >/dev/null; sleep 0.5; check "sizes of the panels"
