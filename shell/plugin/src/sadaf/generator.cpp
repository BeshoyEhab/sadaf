#include "generator.hpp"

#include <algorithm>
#include <array>
#include <cmath>
#include <vector>

#include "cpp/cam/cam.h"
#include "cpp/quantize/celebi.h"
#include "cpp/utils/utils.h"
#include "io.hpp"

namespace mcu = material_color_utilities;

namespace sadaf {

using Qt::StringLiterals::operator""_s;

namespace {

using Named = std::map<QString, Hct>;

constexpr std::array<mcu::Argb, 16> k_lightTerminal{ 0xFFFDF9F3, 0xFFFF6188, 0xFFA9DC76, 0xFFFC9867, 0xFFFFD866,
    0xFFF47FD4, 0xFF78DCE8, 0xFF333034, 0xFF121212, 0xFFFF6188, 0xFFA9DC76, 0xFFFC9867, 0xFFFFD866, 0xFFF47FD4,
    0xFF78DCE8, 0xFF333034 };

constexpr std::array<mcu::Argb, 16> k_darkTerminal{ 0xFF282828, 0xFFCC241D, 0xFF98971A, 0xFFD79921, 0xFF458588,
    0xFFB16286, 0xFF689D6A, 0xFFA89984, 0xFF928374, 0xFFFB4934, 0xFFB8BB26, 0xFFFABD2F, 0xFF83A598, 0xFFD3869B,
    0xFF8EC07C, 0xFFEBDBB2 };

struct NamedColour {
    const char16_t* name;
    mcu::Argb light;
    mcu::Argb dark;
};

constexpr std::array k_named{
    NamedColour{ u"rosewater", 0xFFDC8A78, 0xFFF5E0DC },
    NamedColour{ u"flamingo", 0xFFDD7878, 0xFFF2CDCD },
    NamedColour{ u"pink", 0xFFEA76CB, 0xFFF5C2E7 },
    NamedColour{ u"mauve", 0xFF8839EF, 0xFFCBA6F7 },
    NamedColour{ u"red", 0xFFD20F39, 0xFFF38BA8 },
    NamedColour{ u"maroon", 0xFFE64553, 0xFFEBA0AC },
    NamedColour{ u"peach", 0xFFFE640B, 0xFFFAB387 },
    NamedColour{ u"yellow", 0xFFDF8E1D, 0xFFF9E2AF },
    NamedColour{ u"green", 0xFF40A02B, 0xFFA6E3A1 },
    NamedColour{ u"teal", 0xFF179299, 0xFF94E2D5 },
    NamedColour{ u"sky", 0xFF04A5E5, 0xFF89DCEB },
    NamedColour{ u"sapphire", 0xFF209FB5, 0xFF74C7EC },
    NamedColour{ u"blue", 0xFF1E66F5, 0xFF89B4FA },
    NamedColour{ u"lavender", 0xFF7287FD, 0xFFB4BEFE },
};

// KDE's
constexpr std::array k_states{
    NamedColour{ u"klink", 0xFF2980B9, 0xFF2980B9 },
    NamedColour{ u"kvisited", 0xFF9B59B6, 0xFF9B59B6 },
    NamedColour{ u"knegative", 0xFFDA4453, 0xFFDA4453 },
    NamedColour{ u"kneutral", 0xFFF67400, 0xFFF67400 },
    NamedColour{ u"kpositive", 0xFF27AE60, 0xFF27AE60 },
};

Hct lighten(const Hct& colour, double amount) {
    const auto by = (100 - colour.get_tone()) * amount;
    return { colour.get_hue(), colour.get_chroma() + by / 5, colour.get_tone() + by };
}

Hct darken(const Hct& colour, double amount) {
    const auto by = colour.get_tone() * amount;
    return { colour.get_hue(), colour.get_chroma() - by / 5, colour.get_tone() - by };
}

Hct mix(const Hct& a, const Hct& b, double amount) {
    const auto from = mcu::CamFromInt(a.ToInt());
    const auto to = mcu::CamFromInt(b.ToInt());
    return Hct(mcu::IntFromCam(mcu::CamFromUcsAndViewingConditions(from.jstar + (to.jstar - from.jstar) * amount,
        from.astar + (to.astar - from.astar) * amount, from.bstar + (to.bstar - from.bstar) * amount,
        mcu::kDefaultViewingConditions)));
}

// Turns a colour towards another one, so that they go together
Hct harmonise(const Hct& colour, const Hct& to, double brighter) {
    const auto turn = std::min(mcu::DiffDegrees(colour.get_hue(), to.get_hue()) * 0.8, 100.0);
    return { mcu::SanitizeDegreesDouble(
                 colour.get_hue() + turn * mcu::RotationDirection(colour.get_hue(), to.get_hue())),
        colour.get_chroma(), colour.get_tone() * (1 + brighter) };
}

Material::Variant variantNamed(const QString& name) {
    using enum Material::Variant;
    static const QHash<QString, Material::Variant> k_variants{ { u"content"_s, Content },
        { u"expressive"_s, Expressive }, { u"fidelity"_s, Fidelity }, { u"fruitsalad"_s, FruitSalad },
        { u"monochrome"_s, Monochrome }, { u"neutral"_s, Neutral }, { u"rainbow"_s, Rainbow },
        { u"tonalspot"_s, TonalSpot } };
    return k_variants.value(name, Vibrant);
}

} // namespace

Colours generate(const Hct& source, const Look& look) {
    const bool light = look.mode == u"light";
    const bool mono = look.variant == u"monochrome";
    const auto away = [light](const Hct& colour, double ifLight, double ifDark) {
        return light ? lighten(colour, ifLight) : darken(colour, ifDark);
    };
    const auto grey = [light](const Hct& colour) {
        auto answer = light ? darken(colour, 0.35) : lighten(colour, 0.65);
        answer.set_chroma(0);
        return answer;
    };

    auto all = Material(source, variantNamed(look.variant), !light).colours();
    const auto set = [&all](const QString& name, const Hct& colour) {
        all.insert_or_assign(name, colour);
    };
    const auto key = all.at(u"primaryPaletteKeyColor"_s);
    const auto harmonised = [&](mcu::Argb argb, const Hct& to, double brighter) {
        const auto colour = harmonise(Hct(argb), to, brighter);
        return mono ? grey(colour) : colour;
    };

    const auto& terminal = light ? k_lightTerminal : k_darkTerminal;
    for (std::size_t i = 0; i < terminal.size(); ++i)
        set(u"term%1"_s.arg(i),
            mono ? grey(Hct(terminal[i])) : harmonise(Hct(terminal[i]), key, (i < 8 ? 0.35 : 0.2) * (light ? -1 : 1)));

    for (const auto& named : k_named) {
        const Hct colour(light ? named.light : named.dark);
        set(QString::fromUtf16(named.name), mono ? grey(colour) : harmonise(colour, key, light ? -0.2 : 0.05));
    }

    for (const auto& state : k_states) {
        const auto name = QString::fromUtf16(state.name);
        set(name, harmonised(state.dark, all.at(u"primary"_s), 0.1));
        set(name + u"Selection"_s, harmonised(state.dark, all.at(u"onPrimaryFixedVariant"_s), 0.1));
    }

    if (look.variant == u"neutral") {
        for (auto& [name, colour] : all) {
            colour.set_chroma(colour.get_chroma() - 15);
            // These five always lost twice as much
            if (name.endsWith(u"PaletteKeyColor") && name != u"errorPaletteKeyColor")
                colour.set_chroma(colour.get_chroma() - 15);
        }
    }

    const bool hard = look.flavour == u"hard";
    if (hard) {
        for (auto& [name, colour] : all) {
            if (name == u"background" || name.startsWith(u"surface"))
                colour = away(colour, 0.4, 0.8);
        }
        set(u"term0"_s, away(all.at(u"term0"_s), 0.4, 0.9));
    }

    // Old names, still used by templates
    for (const auto* name : { u"primary", u"secondary", u"tertiary", u"neutral" })
        set(QString::fromUtf16(name) + u"_paletteKeyColor"_s, all.at(QString::fromUtf16(name) + u"PaletteKeyColor"_s));
    set(u"neutral_variant_paletteKeyColor"_s, all.at(u"neutralVariantPaletteKeyColor"_s));

    const auto surface = all.at(u"surface"_s);
    const auto outline = all.at(u"outline"_s);
    set(u"text"_s, all.at(u"onBackground"_s));
    set(u"subtext1"_s, all.at(u"onSurfaceVariant"_s));
    set(u"subtext0"_s, outline);
    const auto mixed = [&](const QString& name, double amount) {
        const auto colour = mix(surface, outline, amount);
        set(name, hard ? away(colour, 0.4, 0.8) : colour);
    };
    mixed(u"overlay2"_s, 0.86);
    mixed(u"overlay1"_s, 0.71);
    mixed(u"overlay0"_s, 0.57);
    mixed(u"surface2"_s, 0.43);
    mixed(u"surface1"_s, 0.29);
    mixed(u"surface0"_s, 0.14);
    const auto base = [&](const QString& name, const Hct& colour) {
        set(name, hard ? away(colour, 0.4, 0.9) : colour);
    };
    base(u"base"_s, surface);
    base(u"mantle"_s, darken(surface, 0.03));
    base(u"crust"_s, darken(surface, 0.05));

    Colours answer;
    for (const auto& [name, colour] : all)
        answer.insert(name, u"%1"_s.arg(colour.ToInt() & 0xFFFFFF, 6, 16, u'0'));

    answer.insert(u"success"_s, light ? u"4F6354"_s : u"B5CCBA"_s);
    answer.insert(u"onSuccess"_s, light ? u"FFFFFF"_s : u"213528"_s);
    answer.insert(u"successContainer"_s, light ? u"D1E8D5"_s : u"374B3E"_s);
    answer.insert(u"onSuccessContainer"_s, light ? u"0C1F13"_s : u"D1E9D6"_s);
    return answer;
}

QImage thumbnailOf(const QImage& image) {
    constexpr int k_size = 128;
    const auto rgb = image.convertToFormat(QImage::Format_RGB32);
    if (rgb.width() <= k_size && rgb.height() <= k_size)
        return rgb;

    // The whole number that keeps the shape best
    const auto aspect = static_cast<double>(rgb.width()) / rgb.height();
    const auto fit = [](double wanted, const auto& error) {
        const auto low = std::floor(wanted);
        const auto high = std::ceil(wanted);
        return std::max(1, static_cast<int>(error(high) < error(low) ? high : low));
    };
    int width = k_size;
    int height = k_size;
    if (aspect <= 1)
        width = fit(k_size * aspect, [&](double n) {
            return std::abs(aspect - n / k_size);
        });
    else
        height = fit(k_size / aspect, [&](double n) {
            return n < 1 ? 0 : std::abs(aspect - k_size / n);
        });

    // Single pixels, not their average: mixed colours would be greyer. The positions are added up
    // as Pillow does, so that pictures keep the thumbnails and colours they had before.
    const auto positions = [](int from, int to) {
        const auto step = static_cast<double>(from) / to;
        std::vector<int> answer;
        auto position = step * 0.5;
        for (int i = 0; i < to; ++i, position += step)
            answer.push_back(static_cast<int>(position));
        return answer;
    };
    const auto columns = positions(rgb.width(), width);
    const auto rows = positions(rgb.height(), height);
    QImage answer(width, height, QImage::Format_RGB32);
    for (int y = 0; y < height; ++y) {
        const auto* from = reinterpret_cast<const QRgb*>(rgb.constScanLine(rows[static_cast<std::size_t>(y)]));
        auto* to = reinterpret_cast<QRgb*>(answer.scanLine(y));
        for (int x = 0; x < width; ++x)
            to[x] = from[columns[static_cast<std::size_t>(x)]] | 0xFF000000;
    }
    return answer;
}

Hct mainColour(const QImage& image) {
    const auto rgb = image.convertToFormat(QImage::Format_RGB32);
    std::vector<mcu::Argb> pixels;
    pixels.reserve(static_cast<std::size_t>(rgb.width()) * static_cast<std::size_t>(rgb.height()));
    for (int y = 0; y < rgb.height(); ++y) {
        const auto* line = reinterpret_cast<const QRgb*>(rgb.constScanLine(y));
        for (int x = 0; x < rgb.width(); ++x)
            pixels.push_back(line[x] | 0xFF000000);
    }

    const auto found = mcu::QuantizeCelebi(pixels, 128).color_to_count;
    if (found.empty())
        throw Failure(u"The picture has no colours"_s);

    // How much of the picture has a hue like this one
    std::array<double, 360> hues{};
    std::array<double, 360> share{};
    for (const auto& [argb, count] : found)
        hues[static_cast<std::size_t>(Hct(argb).get_hue())] += count;
    for (int hue = 0; hue < 360; ++hue) {
        for (int i = hue - 14; i < hue + 16; ++i)
            share[static_cast<std::size_t>(mcu::SanitizeDegreesInt(i))] +=
                hues[static_cast<std::size_t>(hue)] / static_cast<double>(pixels.size());
    }

    struct Scored {
        Hct colour;
        double score;
    };

    std::vector<Scored> scored;
    for (const auto& entry : found) {
        const Hct colour(entry.first);
        const auto hue = mcu::SanitizeDegreesInt(static_cast<int>(std::nearbyint(colour.get_hue())));
        const auto chroma = colour.get_chroma();
        scored.push_back({ .colour = colour,
            .score = share[static_cast<std::size_t>(hue)] * 100 * 0.7 + (chroma - 48) * (chroma < 48 ? 0.1 : 0.3) });
    }
    std::ranges::stable_sort(scored, std::greater{}, &Scored::score);

    // The best one that is neither grey nor nearly black, less strict each time
    for (int limit = 20; limit >= 0; --limit) {
        for (const auto& entry : scored) {
            if (entry.colour.get_chroma() > limit && entry.colour.get_tone() > limit * 3)
                return fixDisliked(entry.colour);
        }
    }
    return fixDisliked(scored.front().colour);
}

QString modeFor(const QImage& image) {
    const auto rgb = image.convertToFormat(QImage::Format_RGB32);
    std::array<double, 3> sum{};
    for (int y = 0; y < rgb.height(); ++y) {
        const auto* line = reinterpret_cast<const QRgb*>(rgb.constScanLine(y));
        for (int x = 0; x < rgb.width(); ++x) {
            sum[0] += qRed(line[x]);
            sum[1] += qGreen(line[x]);
            sum[2] += qBlue(line[x]);
        }
    }
    const auto count = std::max(1.0, static_cast<double>(rgb.width()) * rgb.height());
    const auto mean = [&](std::size_t i) {
        return static_cast<int>(std::lround(sum[i] / count));
    };
    return Hct(mcu::ArgbFromRgb(mean(0), mean(1), mean(2))).get_tone() > 60 ? u"light"_s : u"dark"_s;
}

QString variantFor(const QImage& image) {
    const auto rgb = image.convertToFormat(QImage::Format_RGB32);
    double sumRg = 0;
    double sumYb = 0;
    double squares = 0;
    for (int y = 0; y < rgb.height(); ++y) {
        const auto* line = reinterpret_cast<const QRgb*>(rgb.constScanLine(y));
        for (int x = 0; x < rgb.width(); ++x) {
            const double r = qRed(line[x]);
            const double g = qGreen(line[x]);
            const double b = qBlue(line[x]);
            const auto rg = std::abs(r - g);
            const auto yb = std::abs(0.5 * (r + g) - b);
            sumRg += rg;
            sumYb += yb;
            squares += rg * rg + yb * yb;
        }
    }
    const auto count = std::max(1.0, static_cast<double>(rgb.width()) * rgb.height());
    const auto means = (sumRg * sumRg + sumYb * sumYb) / (count * count);
    const auto colourfulness = std::sqrt(std::max(0.0, squares / count - means)) + 0.3 * std::sqrt(means);
    return colourfulness < 10 ? u"neutral"_s : colourfulness < 20 ? u"content"_s : u"tonalspot"_s;
}

} // namespace sadaf
