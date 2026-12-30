#include "material.hpp"

#include <algorithm>
#include <cmath>
#include <numbers>
#include <vector>

#include "cpp/cam/cam.h"
#include "cpp/palettes/tones.h"
#include "cpp/quantize/lab.h"
#include "cpp/utils/utils.h"

namespace mcu = material_color_utilities;

namespace sadaf {

using Qt::StringLiterals::operator""_s;

namespace {

bool isBlue(double hue) {
    return hue >= 250 && hue < 270;
}

bool isYellow(double hue) {
    return hue >= 105 && hue < 125;
}

bool isCyan(double hue) {
    return hue >= 170 && hue < 207;
}

double contrastOf(double toneA, double toneB) {
    const auto a = mcu::YFromLstar(std::clamp(toneA, 0.0, 100.0));
    const auto b = mcu::YFromLstar(std::clamp(toneB, 0.0, 100.0));
    return (std::max(a, b) + 5) / (std::min(a, b) + 5);
}

// The nearest lighter or darker tone with that contrast, or -1
double lighter(double tone, double ratio) {
    if (tone < 0 || tone > 100)
        return -1;
    const auto dark = mcu::YFromLstar(tone);
    const auto light = ratio * (dark + 5) - 5;
    const auto real = (std::max(light, dark) + 5) / (std::min(light, dark) + 5);
    if (real < ratio && std::abs(real - ratio) > 0.04)
        return -1;
    const auto answer = mcu::LstarFromY(light) + 0.4;
    return answer < 0 || answer > 100 ? -1 : answer;
}

double darker(double tone, double ratio) {
    if (tone < 0 || tone > 100)
        return -1;
    const auto light = mcu::YFromLstar(tone);
    const auto dark = (light + 5) / ratio - 5;
    const auto real = (std::max(light, dark) + 5) / (std::min(light, dark) + 5);
    if (real < ratio && std::abs(real - ratio) > 0.04)
        return -1;
    const auto answer = mcu::LstarFromY(dark) - 0.4;
    return answer < 0 || answer > 100 ? -1 : answer;
}

bool prefersLightText(double tone) {
    return std::nearbyint(tone) < 60;
}

double textTone(double background, double ratio) {
    const auto lightSafe = lighter(background, ratio);
    const auto darkSafe = darker(background, ratio);
    const auto light = lightSafe < 0 ? 100 : lightSafe;
    const auto dark = darkSafe < 0 ? 0 : darkSafe;
    const auto lightRatio = contrastOf(light, background);
    const auto darkRatio = contrastOf(dark, background);

    if (prefersLightText(background)) {
        const bool hardlyDiffer = std::abs(lightRatio - darkRatio) < 0.1 && lightRatio < ratio && darkRatio < ratio;
        return lightRatio >= ratio || lightRatio >= darkRatio || hardlyDiffer ? light : dark;
    }
    return darkRatio >= ratio || darkRatio >= lightRatio ? dark : light;
}

// For text that must be readable on two backgrounds
double textToneOnBoth(double tone, double first, double second, double ratio) {
    const auto upper = std::max(first, second);
    const auto lower = std::min(first, second);
    if (contrastOf(upper, tone) >= ratio && contrastOf(lower, tone) >= ratio)
        return tone;

    const auto light = lighter(upper, ratio);
    const auto dark = darker(lower, ratio);
    if (prefersLightText(first) || prefersLightText(second))
        return light < 0 ? 100 : light;
    if (light >= 0 && dark < 0)
        return light;
    return dark < 0 ? 0 : dark;
}

double toneForChroma(double hue, double chroma, double tone, double step) {
    auto answer = tone;
    auto best = Hct(hue, chroma, tone).get_chroma();
    while (best < chroma && tone >= 0 && tone <= 100) {
        tone += step;
        const auto found = Hct(hue, chroma, tone).get_chroma();
        if (best < found) {
            best = found;
            answer = tone;
        }
    }
    return answer;
}

double desiredChromaTone(double hue, double chroma, double tone, double step) {
    auto closest = Hct(hue, chroma, tone).get_chroma();
    auto peak = closest;
    while (closest < chroma) {
        tone += step;
        const auto found = Hct(hue, chroma, tone).get_chroma();
        if (peak > found || std::abs(found - chroma) < 0.4)
            break;
        if (std::abs(found - chroma) < std::abs(closest - chroma))
            closest = found;
        peak = std::max(peak, found);
    }
    return tone;
}

// Warm and cold colours around the hue circle, to find ones that go together
class Temperatures {
public:
    explicit Temperatures(const Hct& input)
        : m_input(input) {
        m_hues.reserve(361);
        for (int hue = 0; hue <= 360; ++hue)
            m_hues.emplace_back(hue, input.get_chroma(), input.get_tone());

        for (const auto& hct : m_hues)
            m_temps.push_back(temperature(hct));
        m_temps.push_back(temperature(input));
        for (std::size_t i = 0; i < m_temps.size(); ++i) {
            if (m_temps[i] < m_temps[m_coldest])
                m_coldest = i;
            if (m_temps[i] >= m_temps[m_warmest])
                m_warmest = i;
        }
    }

    // The second of three neighbours, on the side of the higher hues
    [[nodiscard]] Hct analogous() const {
        constexpr std::size_t k_divisions = 6;
        const auto start = static_cast<int>(std::nearbyint(m_input.get_hue()));

        double total = 0;
        auto last = relative(at(start));
        for (int i = 0; i < 360; ++i) {
            const auto temp = relative(at(start + i));
            total += std::abs(temp - last);
            last = temp;
        }

        const auto step = total / k_divisions;
        std::vector found{ at(start) };
        double sum = 0;
        last = relative(at(start));
        for (int add = 1; found.size() < k_divisions; ++add) {
            const auto index = at(start + add);
            const auto temp = relative(index);
            sum += std::abs(temp - last);
            last = temp;

            bool enough = sum >= static_cast<double>(found.size()) * step;
            for (std::size_t extra = 1; enough && found.size() < k_divisions; ++extra) {
                found.push_back(index);
                enough = sum >= static_cast<double>(found.size() + extra) * step;
            }
            if (add >= 360)
                found.resize(k_divisions, index);
        }
        return m_hues[found[1]];
    }

    [[nodiscard]] Hct complement() const {
        const auto coldest = hue(m_coldest);
        const auto warmest = hue(m_warmest);
        const bool fromWarmest = between(m_input.get_hue(), coldest, warmest);
        const auto start = fromWarmest ? warmest : coldest;
        const auto end = fromWarmest ? coldest : warmest;
        const auto wanted = 1 - relative(m_temps.size() - 1);

        double smallest = 1000;
        auto answer = static_cast<std::size_t>(std::nearbyint(m_input.get_hue()));
        for (int add = 0; add <= 360; ++add) {
            const auto candidate = mcu::SanitizeDegreesDouble(start + add);
            if (!between(candidate, start, end))
                continue;
            const auto index = static_cast<std::size_t>(std::nearbyint(candidate));
            const auto error = std::abs(wanted - relative(index));
            if (error < smallest) {
                smallest = error;
                answer = index;
            }
        }
        return m_hues[answer];
    }

private:
    [[nodiscard]] static double temperature(const Hct& colour) {
        const auto lab = mcu::LabFromInt(colour.ToInt());
        const auto hue = mcu::SanitizeDegreesDouble(std::atan2(lab.b, lab.a) * 180 / std::numbers::pi);
        const auto chroma = std::sqrt(lab.a * lab.a + lab.b * lab.b);
        return -0.5 +
               0.02 * std::pow(chroma, 1.07) * std::cos(mcu::SanitizeDegreesDouble(hue - 50) * std::numbers::pi / 180);
    }

    [[nodiscard]] static bool between(double angle, double a, double b) {
        return a < b ? a <= angle && angle <= b : a <= angle || angle <= b;
    }

    [[nodiscard]] static std::size_t at(int degrees) { return static_cast<std::size_t>(degrees % 360); }

    [[nodiscard]] double hue(std::size_t index) const {
        return index < m_hues.size() ? m_hues[index].get_hue() : m_input.get_hue();
    }

    [[nodiscard]] double relative(std::size_t index) const {
        const auto range = m_temps[m_warmest] - m_temps[m_coldest];
        return range > 0 ? (m_temps[index] - m_temps[m_coldest]) / range : 0.5;
    }

    Hct m_input;
    std::vector<Hct> m_hues;
    std::vector<double> m_temps; // One for each hue, then the input's
    std::size_t m_coldest = 0;
    std::size_t m_warmest = 0;
};

} // namespace

Hct fixDisliked(const Hct& colour) {
    const auto hue = std::nearbyint(colour.get_hue());
    const bool disliked =
        hue >= 90 && hue <= 111 && std::nearbyint(colour.get_chroma()) > 16 && std::nearbyint(colour.get_tone()) < 65;
    return disliked ? Hct(colour.get_hue(), colour.get_chroma(), 70) : colour;
}

Material::Material(const Hct& source, Variant variant, bool dark)
    : m_source(source)
    , m_variant(variant)
    , m_dark(dark)
    , m_2025(variant == Variant::Expressive || variant == Variant::Vibrant || variant == Variant::TonalSpot ||
             variant == Variant::Neutral) {
    if (m_2025)
        choosePalettes2025();
    else
        choosePalettes2021();
}

Material::Palette Material::palette(double hue, double chroma) {
    return { .hue = hue, .chroma = chroma, .keyTone = mcu::KeyColor(hue, chroma).create().get_tone() };
}

double Material::rotated(std::initializer_list<double> from, std::initializer_list<double> by) const {
    const auto hue = m_source.get_hue();
    const auto next = std::ranges::upper_bound(from, hue);
    const auto index = std::clamp<std::ptrdiff_t>(next - from.begin() - 1, 0, std::ssize(by) - 1);
    return mcu::SanitizeDegreesDouble(hue + mcu::SanitizeDegreesDouble(by.begin()[index]));
}

void Material::choosePalettes2021() {
    const auto hue = m_source.get_hue();
    const auto chroma = m_source.get_chroma();
    const auto turned = [hue](double by) {
        return mcu::SanitizeDegreesDouble(hue + by);
    };

    m_palettes[Error] = palette(25, 84);
    switch (m_variant) {
    case Variant::Content:
    case Variant::Fidelity: {
        const Temperatures temperatures(m_source);
        const auto third =
            fixDisliked(m_variant == Variant::Content ? temperatures.analogous() : temperatures.complement());
        m_palettes[Primary] = palette(hue, chroma);
        m_palettes[Secondary] = palette(hue, std::max(chroma - 32, chroma * 0.5));
        m_palettes[Tertiary] = { .hue = third.get_hue(), .chroma = third.get_chroma(), .keyTone = third.get_tone() };
        m_palettes[Neutral] = palette(hue, chroma / 8);
        m_palettes[NeutralVariant] = palette(hue, chroma / 8 + 4);
        break;
    }
    case Variant::FruitSalad:
        m_palettes[Primary] = palette(turned(-50), 48);
        m_palettes[Secondary] = palette(turned(-50), 36);
        m_palettes[Tertiary] = palette(hue, 36);
        m_palettes[Neutral] = palette(hue, 10);
        m_palettes[NeutralVariant] = palette(hue, 16);
        break;
    case Variant::Rainbow:
        m_palettes[Primary] = palette(hue, 48);
        m_palettes[Secondary] = palette(hue, 16);
        m_palettes[Tertiary] = palette(turned(60), 24);
        m_palettes[Neutral] = m_palettes[NeutralVariant] = palette(hue, 0);
        break;
    default: // Monochrome
        m_palettes[Primary] = m_palettes[Secondary] = m_palettes[Tertiary] = palette(hue, 0);
        m_palettes[Neutral] = m_palettes[NeutralVariant] = m_palettes[Primary];
        break;
    }
}

void Material::choosePalettes2025() {
    const auto hue = m_source.get_hue();
    double errorChroma = 0;

    switch (m_variant) {
    case Variant::Neutral:
        m_palettes[Primary] = palette(hue, isBlue(hue) ? 12 : 8);
        m_palettes[Secondary] = palette(hue, isBlue(hue) ? 6 : 4);
        m_palettes[Tertiary] =
            palette(rotated({ 0, 38, 105, 161, 204, 278, 333, 360 }, { -32, 26, 10, -39, 24, -15, -32 }), 20);
        m_palettes[Neutral] = palette(hue, 1.4);
        m_palettes[NeutralVariant] = palette(hue, 1.4 * 2.2);
        errorChroma = 50;
        break;
    case Variant::TonalSpot:
        m_palettes[Primary] = palette(hue, m_dark ? 26 : 32);
        m_palettes[Secondary] = palette(hue, 16);
        m_palettes[Tertiary] = palette(rotated({ 0, 20, 71, 161, 333, 360 }, { -40, 48, -32, 40, -32 }), 28);
        m_palettes[Neutral] = palette(hue, 5);
        m_palettes[NeutralVariant] = palette(hue, 5 * 1.7);
        errorChroma = 60;
        break;
    case Variant::Expressive: {
        const auto neutral = rotated({ 0, 71, 124, 253, 278, 300, 360 }, { 10, 0, 10, 0, 10, 0 });
        const double chroma = m_dark ? (isYellow(neutral) ? 6 : 14) : 18;
        m_palettes[Primary] = palette(hue, m_dark ? 36 : 48);
        m_palettes[Secondary] = palette(
            rotated({ 0, 105, 140, 204, 253, 278, 300, 333, 360 }, { -160, 155, -100, 96, -96, -156, -165, -160 }),
            m_dark ? 16 : 24);
        m_palettes[Tertiary] = palette(
            rotated({ 0, 105, 140, 204, 253, 278, 300, 333, 360 }, { -165, 160, -105, 101, -101, -160, -170, -165 }),
            48);
        m_palettes[Neutral] = palette(neutral, chroma);
        m_palettes[NeutralVariant] = palette(neutral, chroma * (isYellow(neutral) ? 1.6 : 2.3));
        errorChroma = 64;
        break;
    }
    default: { // Vibrant
        const auto neutral = rotated({ 0, 38, 105, 140, 333, 360 }, { -14, 10, -14, 10, -14 });
        m_palettes[Primary] = palette(hue, 74);
        m_palettes[Secondary] = palette(neutral, 56);
        m_palettes[Tertiary] =
            palette(rotated({ 0, 38, 71, 105, 140, 161, 253, 333, 360 }, { -72, 35, 24, -24, 62, 50, 62, -72 }), 56);
        m_palettes[Neutral] = palette(neutral, 28);
        m_palettes[NeutralVariant] = palette(neutral, 28 * 1.29);
        errorChroma = 80;
        break;
    }
    }

    constexpr std::array k_from{ 0, 3, 13, 23, 33, 43, 153, 273 };
    constexpr std::array k_errorHues{ 12, 22, 32, 12, 22, 32, 22, 12 };
    std::size_t index = 0;
    while (index + 1 < k_from.size() && hue >= k_from[index + 1])
        ++index;
    m_palettes[Error] = palette(k_errorHues[index], errorChroma);
}

// The lightest and the darkest tone that can still hold the palette's chroma
double Material::most(Family family, double low, double high, double chroma) const {
    const auto& from = m_palettes[family];
    return std::clamp(toneForChroma(from.hue, from.chroma * chroma, 100, -1), low, high);
}

double Material::least(Family family, double low, double high) const {
    const auto& from = m_palettes[family];
    return std::clamp(toneForChroma(from.hue, from.chroma, 0, 1), low, high);
}

Material::Rule Material::rule2021(Role role) {
    const auto family = role.family;
    const bool mono = m_variant == Variant::Monochrome;
    const bool faithful = m_variant == Variant::Content || m_variant == Variant::Fidelity;
    // Which of the monochrome values: primary, secondary, tertiary, error
    const auto pick = [this, family](std::array<double, 4> dark, std::array<double, 4> light) {
        return (m_dark ? dark : light)[family];
    };
    const auto tone = [this](double dark, double light) {
        return m_dark ? dark : light;
    };
    const Pair nearer{
        .a = { Container, family }, .b = { Base, family }, .delta = 10, .polarity = Pair::Nearer, .together = false
    };
    const Pair fixedPair{ .a = { Fixed, family }, .b = { FixedDim, family }, .delta = 10, .polarity = Pair::Lighter };

    switch (role.kind) {
    case Surface:
        return { .tone = tone(6, 98), .isBackground = true };
    case SurfaceDim:
        return { .tone = tone(6, 87), .isBackground = true };
    case SurfaceBright:
        return { .tone = tone(24, 98), .isBackground = true };
    case ContainerLowest:
        return { .tone = tone(4, 100), .isBackground = true };
    case ContainerLow:
        return { .tone = tone(10, 96), .isBackground = true };
    case SurfaceContainer:
        return { .tone = tone(12, 94), .isBackground = true };
    case ContainerHigh:
        return { .tone = tone(17, 92), .isBackground = true };
    case ContainerHighest:
        return { .tone = tone(22, 90), .isBackground = true };
    case SurfaceVariant:
        return { .tone = tone(30, 90), .isBackground = true };
    case InverseSurface:
        return { .tone = tone(90, 20), .isBackground = true };
    case Tint:
        return { .tone = tone(80, 40), .isBackground = true };
    case OnBackground:
        return { .tone = tone(90, 10), .on = Role{ Surface }, .contrast = 3 };
    case OnSurface:
        return { .tone = tone(90, 10), .on = highestSurface(), .contrast = 7 };
    case OnSurfaceVariant:
        return { .tone = tone(80, 30), .on = highestSurface(), .contrast = 4.5 };
    case Outline:
        return { .tone = tone(60, 50), .on = highestSurface(), .contrast = 3 };
    case OutlineVariant:
        return { .tone = tone(30, 80), .on = highestSurface(), .contrast = 1 };
    case InverseOnSurface:
        return { .tone = tone(20, 95), .on = Role{ InverseSurface }, .contrast = 7 };
    case InversePrimary:
        return { .tone = tone(40, 80), .on = Role{ InverseSurface }, .contrast = 4.5 };
    case Base:
        return { .tone = mono ? pick({ 100, 80, 90, 80 }, { 0, 40, 25, 40 }) : tone(80, 40),
            .isBackground = true,
            .on = highestSurface(),
            .contrast = 4.5,
            .pair = nearer };
    case On:
        return { .tone = mono ? pick({ 10, 10, 10, 20 }, { 90, 100, 90, 100 }) : tone(20, 100),
            .on = Role{ Base, family },
            .contrast = 7 };
    case Container: {
        auto value = mono ? pick({ 85, 30, 60, 30 }, { 25, 85, 49, 90 }) : tone(30, 90);
        if (faithful && family == Primary) {
            value = m_source.get_tone();
        } else if (faithful && family == Secondary) {
            const auto& from = m_palettes[Secondary];
            value = desiredChromaTone(from.hue, from.chroma, value, m_dark ? 1 : -1);
        } else if (faithful && family == Tertiary) {
            const auto& from = m_palettes[Tertiary];
            value = fixDisliked(Hct(from.hue, from.chroma, m_source.get_tone())).get_tone();
        }
        return { .tone = value, .isBackground = true, .on = highestSurface(), .contrast = 1, .pair = nearer };
    }
    case OnContainer: {
        auto value = mono ? pick({ 0, 90, 0, 90 }, { 100, 10, 100, 10 }) : tone(90, 30);
        if (faithful && family != Error)
            value = textTone(rule2021({ Container, family }).tone, 4.5);
        return { .tone = value, .on = Role{ Container, family }, .contrast = 4.5 };
    }
    case Fixed:
    case FixedDim: {
        const double bright = mono ? (family == Secondary ? 80 : 40) : 90;
        return { .tone = role.kind == Fixed ? bright : bright - 10,
            .isBackground = true,
            .on = highestSurface(),
            .contrast = 1,
            .pair = fixedPair };
    }
    case OnFixed:
        return { .tone = mono && family != Secondary ? 100.0 : 10.0,
            .on = Role{ FixedDim, family },
            .contrast = 7,
            .alsoOn = Role{ Fixed, family } };
    case OnFixedVariant:
        return { .tone = mono ? (family == Secondary ? 25.0 : 90.0) : 30.0,
            .on = Role{ FixedDim, family },
            .contrast = 4.5,
            .alsoOn = Role{ Fixed, family } };
    default:
        return { .tone = 0 };
    }
}

double Material::containerTone2025(Family family, bool dark) const {
    const auto hue = m_palettes[family].hue;
    const bool vibrant = m_variant == Variant::Vibrant;
    const bool expressive = m_variant == Variant::Expressive;

    switch (family) {
    case Primary:
        if (m_variant == Variant::Neutral)
            return dark ? 30 : 90;
        if (m_variant == Variant::TonalSpot)
            return dark ? least(family, 35, 93) : most(family, 0, 90);
        if (expressive)
            return dark ? most(family, 30, 93) : most(family, 78, isCyan(hue) ? 88 : 90);
        return dark ? least(family, 66, 93) : most(family, 66, isCyan(hue) ? 88 : 93);
    case Secondary:
        if (vibrant)
            return dark ? least(family, 30, 40) : most(family, 84, 90);
        if (expressive)
            return dark ? 15 : most(family, 90, 95);
        return dark ? 25 : 90;
    case Tertiary:
        if (expressive)
            return most(family, 75, isCyan(hue) ? 88 : dark ? 93 : 100);
        if (vibrant)
            return dark ? most(family, 0, 93) : most(family, 72, 100);
        return most(family, 0, dark ? 93 : m_variant == Variant::Neutral ? 96 : 100);
    default:
        return dark ? least(family, 30, 93) : most(family, 0, 90);
    }
}

Material::Rule Material::rule2025(Role role) {
    const auto family = role.family;
    const bool neutral = m_variant == Variant::Neutral;
    const bool tonalSpot = m_variant == Variant::TonalSpot;
    const bool expressive = m_variant == Variant::Expressive;
    const bool vibrant = m_variant == Variant::Vibrant;
    const bool yellow = isYellow(m_palettes[Neutral].hue);
    const auto hue = m_palettes[family].hue;

    const auto light = [&](double ofYellow, double ofVibrant, double other) {
        return yellow ? ofYellow : vibrant ? ofVibrant : other;
    };
    const auto chroma = [&](double ofNeutral, double ofTonalSpot, double ofYellow, double ofExpressive,
                            double ofVibrant) {
        return neutral ? ofNeutral : tonalSpot ? ofTonalSpot : vibrant ? ofVibrant : yellow ? ofYellow : ofExpressive;
    };
    const auto text = [&](Role on, double contrast, double strength) {
        return Rule{ .tone = this->tone(on), .on = on, .contrast = contrast, .chroma = strength };
    };
    const auto surfaceText = chroma(2.2, 1.7, m_dark ? 3.0 : 2.3, 1.6, 1);

    switch (role.kind) {
    case Surface:
        return { .tone = m_dark ? 4 : light(99, 97, 98), .isBackground = true };
    case SurfaceDim:
        return { .tone = m_dark ? 4 : light(90, 85, 87),
            .isBackground = true,
            .chroma = m_dark ? 1 : chroma(2.5, 1.7, 2.7, 1.75, 1.36) };
    case SurfaceBright:
        return { .tone = m_dark ? 18 : light(99, 97, 98),
            .isBackground = true,
            .chroma = m_dark ? chroma(2.5, 1.7, 2.7, 1.75, 1.36) : 1 };
    case ContainerLowest:
        return { .tone = m_dark ? 0.0 : 100.0, .isBackground = true };
    case ContainerLow:
        return {
            .tone = m_dark ? 6 : light(98, 95, 96), .isBackground = true, .chroma = chroma(1.3, 1.25, 1.3, 1.15, 1.08)
        };
    case SurfaceContainer:
        return {
            .tone = m_dark ? 9 : light(96, 92, 94), .isBackground = true, .chroma = chroma(1.6, 1.4, 1.6, 1.3, 1.15)
        };
    case ContainerHigh:
        return {
            .tone = m_dark ? 12 : light(94, 90, 92), .isBackground = true, .chroma = chroma(1.9, 1.5, 1.95, 1.45, 1.22)
        };
    case ContainerHighest:
    case SurfaceVariant:
        return {
            .tone = m_dark ? 15 : light(92, 88, 90), .isBackground = true, .chroma = chroma(2.2, 1.7, 2.3, 1.6, 1.29)
        };
    case OnBackground:
    case OnSurface: {
        auto answer = text(highestSurface(), m_dark ? 11 : 9, surfaceText);
        if (role.kind == OnBackground)
            answer.tone = this->tone({ OnSurface });
        else if (vibrant)
            answer.tone = most(Neutral, 0, 100, 1.1);
        return answer;
    }
    case OnSurfaceVariant:
        return text(highestSurface(), m_dark ? 6 : 4.5, surfaceText);
    case Outline:
        return text(highestSurface(), 3, surfaceText);
    case OutlineVariant:
        return text(highestSurface(), 1.5, surfaceText);
    case InverseSurface:
        return { .tone = m_dark ? 98.0 : 4.0, .isBackground = true };
    case InverseOnSurface:
        return text({ InverseSurface }, 7, 1);
    case InversePrimary:
        return { .tone = most(Primary), .on = Role{ InverseSurface }, .contrast = 6 };
    case Tint:
    case Base: {
        double value = 0;
        if (family == Primary)
            value = neutral     ? (m_dark ? 80 : 40)
                    : tonalSpot ? (m_dark ? 80 : most(family))
                                : most(family, 0,
                                      isCyan(hue)                   ? 88
                                      : expressive && isYellow(hue) ? 25
                                                                    : 98);
        else if (family == Secondary && neutral)
            value = m_dark ? least(family, 0, 98) : most(family);
        else if (family == Secondary)
            value = vibrant ? most(family, 0, m_dark ? 90 : 98) : m_dark ? 80 : most(family);
        else if (family == Tertiary)
            value = most(family, 0, (expressive || vibrant) && isCyan(hue) ? 88 : m_dark ? 98 : 100);
        else
            value = m_dark ? least(family, 0, 98) : most(family);
        return { .tone = value,
            .isBackground = true,
            .on = highestSurface(),
            .contrast = 4.5,
            .pair = Pair{
                .a = { Container, family }, .b = { Base, family }, .delta = 5, .polarity = Pair::LighterThanSurface } };
    }
    case On:
        return text({ Base, family }, 6, 1);
    case Container:
        return { .tone = containerTone2025(family, m_dark), .isBackground = true };
    case OnContainer:
        return text({ Container, family }, family == Error ? 4.5 : 6, 1);
    case Fixed:
        return { .tone = containerTone2025(family, false), .isBackground = true };
    case FixedDim:
        return { .tone = this->tone({ Fixed, family }),
            .isBackground = true,
            .pair = Pair{ .a = role, .b = { Fixed, family }, .delta = 5, .polarity = Pair::Darker, .exact = true } };
    case OnFixed:
        return text({ FixedDim, family }, 7, 1);
    case OnFixedVariant:
        return text({ FixedDim, family }, 4.5, 1);
    default:
        return { .tone = 0 };
    }
}

Material::Rule Material::rule(Role role) {
    if (role.kind == KeyColour)
        return { .tone = m_palettes[role.family].keyTone };
    if (role.kind == Dim) { // The same rule for both years
        const auto family = role.family;
        double value = 0;
        if (family == Error)
            value = least(family);
        else if (family != Tertiary && m_variant == Variant::Neutral)
            value = 85;
        else
            value = most(family, 0, family == Secondary || m_variant == Variant::TonalSpot ? 90 : 100);
        return { .tone = value,
            .isBackground = true,
            .on = Role{ ContainerHigh },
            .contrast = 4.5,
            .pair = Pair{ .a = role, .b = { Base, family }, .delta = 5, .polarity = Pair::Darker } };
    }
    return m_2025 ? rule2025(role) : rule2021(role);
}

double Material::tone(Role role) {
    const auto key = static_cast<int>(role.kind) * static_cast<int>(FamilyCount) + static_cast<int>(role.family);
    if (const auto it = m_tones.constFind(key); it != m_tones.cend())
        return *it;
    const auto value = m_2025 ? tone2025(role) : tone2021(role);
    m_tones.insert(key, value);
    return value;
}

double Material::tone2021(Role role) {
    const auto mine = rule(role);

    if (!mine.pair) {
        auto answer = mine.tone;
        if (!mine.on)
            return answer;
        const auto background = tone(*mine.on);
        if (contrastOf(background, answer) < mine.contrast)
            answer = textTone(background, mine.contrast);
        if (mine.isBackground && answer >= 50 && answer < 60)
            answer = contrastOf(49, background) >= mine.contrast ? 49 : 60;
        return mine.alsoOn ? textToneOnBoth(answer, background, tone(*mine.alsoOn), mine.contrast) : answer;
    }

    const auto& pair = *mine.pair;
    const bool aIsNearer = pair.polarity == Pair::Nearer || (pair.polarity == Pair::Lighter && !m_dark) ||
                           (pair.polarity == Pair::Darker && m_dark);
    const auto nearRole = aIsNearer ? pair.a : pair.b;
    const auto nearRule = rule(nearRole);
    const auto farRule = rule(aIsNearer ? pair.b : pair.a);
    const double away = m_dark ? 1 : -1;
    const auto step = pair.delta * away;
    auto near = nearRule.tone;
    auto far = farRule.tone;

    const auto background = tone(*mine.on);
    if (contrastOf(background, near) < nearRule.contrast)
        near = textTone(background, nearRule.contrast);
    if (contrastOf(background, far) < farRule.contrast)
        far = textTone(background, farRule.contrast);

    if ((far - near) * away < pair.delta) {
        far = std::clamp(near + step, 0.0, 100.0);
        if ((far - near) * away < pair.delta)
            near = std::clamp(far - step, 0.0, 100.0);
    }

    // Tones from 50 to 59 look neither light nor dark
    const auto leaveMiddle = [&] {
        near = m_dark ? 60 : 49;
        far = m_dark ? std::max(far, near + step) : std::min(far, near + step);
    };
    if (near >= 50 && near < 60)
        leaveMiddle();
    else if (far >= 50 && far < 60) {
        if (pair.together)
            leaveMiddle();
        else
            far = m_dark ? 60 : 49;
    }
    return role == nearRole ? near : far;
}

double Material::tone2025(Role role) {
    const auto mine = rule(role);
    auto answer = mine.tone;

    if (mine.pair) {
        const auto& pair = *mine.pair;
        const bool isA = role == pair.a;
        const bool down = pair.polarity == Pair::Darker || (pair.polarity == Pair::LighterThanSurface && m_dark);
        const auto delta = (down ? -pair.delta : pair.delta) * (isA ? 1 : -1);
        const auto limit = tone(isA ? pair.b : pair.a) + delta;
        if (pair.exact)
            answer = std::clamp(limit, 0.0, 100.0);
        else if (delta > 0)
            answer = answer < limit ? limit : std::min(answer, 100.0);
        else
            answer = answer < 0 ? 0 : std::min(answer, limit);
    }

    if (mine.on) {
        const auto background = tone(*mine.on);
        if (contrastOf(background, answer) < mine.contrast)
            answer = textTone(background, mine.contrast);
        if (mine.isBackground)
            answer = answer >= 57 ? std::clamp(answer, 65.0, 100.0) : std::clamp(answer, 0.0, 49.0);
    }
    return answer;
}

Hct Material::colour(Role role) {
    auto family = role.family;
    if (!m_2025 && (role.kind == SurfaceVariant || role.kind == OnSurfaceVariant || role.kind == Outline ||
                       role.kind == OutlineVariant))
        family = NeutralVariant;
    const auto& from = m_palettes[family];
    return { from.hue, from.chroma * rule(role).chroma, tone(role) };
}

std::map<QString, Hct> Material::colours() {
    std::map<QString, Hct> found;
    const auto add = [&](const QString& name, Role role) {
        found.insert_or_assign(name, colour(role));
    };

    add(u"background"_s, { Surface });
    add(u"onBackground"_s, { OnBackground });
    add(u"surface"_s, { Surface });
    add(u"surfaceDim"_s, { SurfaceDim });
    add(u"surfaceBright"_s, { SurfaceBright });
    add(u"surfaceContainerLowest"_s, { ContainerLowest });
    add(u"surfaceContainerLow"_s, { ContainerLow });
    add(u"surfaceContainer"_s, { SurfaceContainer });
    add(u"surfaceContainerHigh"_s, { ContainerHigh });
    add(u"surfaceContainerHighest"_s, { ContainerHighest });
    add(u"onSurface"_s, { OnSurface });
    add(u"surfaceVariant"_s, { SurfaceVariant });
    add(u"onSurfaceVariant"_s, { OnSurfaceVariant });
    add(u"outline"_s, { Outline });
    add(u"outlineVariant"_s, { OutlineVariant });
    add(u"inverseSurface"_s, { InverseSurface });
    add(u"inverseOnSurface"_s, { InverseOnSurface });
    add(u"shadow"_s, { Black });
    add(u"scrim"_s, { Black });
    add(u"surfaceTint"_s, { Tint, Primary });
    add(u"inversePrimary"_s, { InversePrimary, Primary });
    add(u"neutralPaletteKeyColor"_s, { KeyColour, Neutral });
    add(u"neutralVariantPaletteKeyColor"_s, { KeyColour, NeutralVariant });

    const std::array families{ std::pair{ Primary, u"primary"_s }, std::pair{ Secondary, u"secondary"_s },
        std::pair{ Tertiary, u"tertiary"_s }, std::pair{ Error, u"error"_s } };
    for (const auto& [family, name] : families) {
        const auto on = u"on"_s + name.at(0).toUpper() + name.sliced(1);
        add(name, { Base, family });
        add(name + u"Dim"_s, { Dim, family });
        add(on, { On, family });
        add(name + u"Container"_s, { Container, family });
        add(on + u"Container"_s, { OnContainer, family });
        add(name + u"PaletteKeyColor"_s, { KeyColour, family });
        if (family != Error) {
            add(name + u"Fixed"_s, { Fixed, family });
            add(name + u"FixedDim"_s, { FixedDim, family });
            add(on + u"Fixed"_s, { OnFixed, family });
            add(on + u"FixedVariant"_s, { OnFixedVariant, family });
        }
    }
    return found;
}

} // namespace sadaf
