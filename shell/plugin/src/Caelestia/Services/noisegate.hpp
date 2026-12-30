#pragma once

#include <cmath>
#include <cstddef>

namespace caelestia::services {

// Lets sound through only while there is some to hear. Cava turns quiet
// input up by itself, so without this the noise of a silent room keeps the bars
// moving and the screen redrawing.
class NoiseGate {
public:
    // Loudness is the RMS of one chunk, 1.0 being the loudest possible. A quiet
    // room is around 0.001 to 0.005, speech at a laptop 0.02 and up.
    static constexpr double OPEN = 0.012;
    static constexpr double CLOSE = 0.007;
    // Chunks (about 12 ms each) it stays open after the last loud one, so that
    // pauses between words do not cut the bars off.
    static constexpr int HOLD = 60;

    // For the microphone unless told otherwise
    explicit NoiseGate(double open = OPEN, double close = CLOSE)
        : m_open(open)
        , m_close(close) {}

    [[nodiscard]] bool pass(const double* samples, std::size_t count) {
        double sum = 0.0;
        for (std::size_t i = 0; i < count; ++i)
            sum += samples[i] * samples[i];
        const double loudness = count > 0 ? std::sqrt(sum / static_cast<double>(count)) : 0.0;

        if (loudness >= (m_left > 0 ? m_close : m_open))
            m_left = HOLD;
        else if (m_left > 0)
            --m_left;
        return m_left > 0;
    }

private:
    double m_open;
    double m_close;
    int m_left = 0;
};

} // namespace caelestia::services
