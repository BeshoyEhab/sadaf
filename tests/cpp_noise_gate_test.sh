#!/usr/bin/env bash
# The microphone gate of the visualiser: a silent room must leave the bars still
# (then nothing is redrawn), real sound must get through. Where libcava is
# installed, also through cava itself, which turns quiet sound up.
DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
command -v g++ >/dev/null || { echo "  SKIP needs g++"; exit 0; }
T="$(mktemp -d)"; trap 'rm -rf "$T"' EXIT
CAVA=(); pkg-config --exists libcava 2>/dev/null && read -ra CAVA <<<"-DWITH_CAVA $(pkg-config --cflags --libs libcava)"
cat > "$T/t.cpp" <<'C'
#include "noisegate.hpp"
#include <cstdio>
#include <random>
#include <vector>
#ifdef WITH_CAVA
#include <cava/cavacore.h>
#endif
using caelestia::services::NoiseGate;
static int failed = 0;
static void check(const char* name, bool ok) { std::printf("  %s %s\n", ok ? "PASS" : "FAIL", name); failed += !ok; }
static std::mt19937 rng(1);
static std::vector<double> noise(double rms) { std::normal_distribution<double> d(0, rms); std::vector<double> v(512); for (auto& x : v) x = d(rng); return v; }
static bool ever(NoiseGate& g, double rms, int n) { bool any = false; for (int i = 0; i < n; ++i) { auto v = noise(rms); any |= g.pass(v.data(), v.size()); } return any; }
int main() {
    { NoiseGate g; check("a quiet room stays shut", !ever(g, 0.005, 2000)); }
    { NoiseGate g; auto v = noise(0.03); check("speech opens it at once", g.pass(v.data(), v.size())); 
      auto q = noise(0.001); bool all = true; for (int i = 0; i < NoiseGate::HOLD - 1; ++i) all &= g.pass(q.data(), q.size());
      check("a pause between words does not close it", all); check("silence does", !g.pass(q.data(), q.size())); }
    { NoiseGate g(0.002, 0.001); check("speakers: what nobody hears stays out", !ever(g, 0.0008, 2000)); check("quiet music gets through", ever(g, 0.004, 1)); }
    { NoiseGate g; check("no samples, no sound", !g.pass(nullptr, 0)); }
#ifdef WITH_CAVA
    const auto moves = [](bool gated) {
        auto* plan = cava_init(30, 44100, 1, 1, 0.85, 50, 10000); NoiseGate g; std::vector<double> out(30); double peak = 0;
        for (int i = 0; i < 1500; ++i) { auto v = noise(0.003); if (gated && !g.pass(v.data(), v.size())) v.assign(512, 0.0);
            cava_execute(v.data(), 512, out.data(), plan); if (i > 1000) for (double o : out) peak = std::max(peak, o); }
        cava_destroy(plan); return peak; };
    const double before = moves(false), after = moves(true);
    std::printf("  highest bar in a quiet room: %.0f%% before, %.0f%% now\n", before * 100, after * 100);
    check("cava blows quiet noise up (the reason for the gate)", before > 0.2);
    check("with the gate the bars stay flat", after == 0.0);
#endif
    return failed != 0;
}
C
g++ -std=c++20 -Wall -I "$DIR/shell/plugin/src/Caelestia/Services" "$T/t.cpp" -o "$T/t" "${CAVA[@]}" && "$T/t"
