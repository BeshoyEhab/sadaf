#pragma once

#include <qhash.h>
#include <qstring.h>

#include <array>
#include <map>
#include <optional>

#include "cpp/cam/hct.h"

namespace sadaf {

using Hct = material_color_utilities::Hct;

// The Material colours of one source colour: Google's rules from 2025, or from 2021 for the
// variants that the newer ones do not cover. Only what a computer screen at normal contrast needs.
class Material {
public:
    enum class Variant {
        Content,
        Expressive,
        Fidelity,
        FruitSalad,
        Monochrome,
        Neutral,
        Rainbow,
        TonalSpot,
        Vibrant
    };

    Material(const Hct& source, Variant variant, bool dark);

    [[nodiscard]] std::map<QString, Hct> colours();

private:
    enum Family {
        Primary,
        Secondary,
        Tertiary,
        Error,
        Neutral,
        NeutralVariant,
        FamilyCount
    };

    // clang-format off
    enum Kind {
        Surface, SurfaceDim, SurfaceBright, ContainerLowest, ContainerLow, SurfaceContainer, ContainerHigh,
        ContainerHighest, SurfaceVariant, OnBackground, OnSurface, OnSurfaceVariant, Outline, OutlineVariant,
        InverseSurface, InverseOnSurface, InversePrimary, Tint, Black, KeyColour,
        Base, Dim, On, Container, OnContainer, Fixed, FixedDim, OnFixed, OnFixedVariant
    };
    // clang-format on

    struct Palette {
        double hue;
        double chroma;
        double keyTone;
    };

    struct Role {
        Kind kind;
        Family family = Neutral;

        bool operator==(const Role&) const = default;
    };

    // Two colours that keep a distance in tone
    struct Pair {
        Role a;
        Role b;
        double delta;

        enum {
            Nearer,
            Lighter,
            Darker,
            LighterThanSurface
        } polarity;

        bool exact = false;
        bool together = true;
    };

    struct Rule {
        double tone;
        bool isBackground = false;
        std::optional<Role> on = std::nullopt; // What it is read against
        double contrast = 0;
        std::optional<Role> alsoOn = std::nullopt;
        std::optional<Pair> pair = std::nullopt;
        double chroma = 1;
    };

    [[nodiscard]] static Palette palette(double hue, double chroma);
    [[nodiscard]] double rotated(std::initializer_list<double> from, std::initializer_list<double> by) const;
    void choosePalettes2021();
    void choosePalettes2025();

    [[nodiscard]] Role highestSurface() const { return { m_dark ? SurfaceBright : SurfaceDim }; }

    [[nodiscard]] double most(Family family, double low = 0, double high = 100, double chroma = 1) const;
    [[nodiscard]] double least(Family family, double low = 0, double high = 100) const;
    [[nodiscard]] double containerTone2025(Family family, bool dark) const;

    [[nodiscard]] Rule rule(Role role);
    [[nodiscard]] Rule rule2021(Role role);
    [[nodiscard]] Rule rule2025(Role role);
    [[nodiscard]] double tone(Role role);
    [[nodiscard]] double tone2021(Role role);
    [[nodiscard]] double tone2025(Role role);
    [[nodiscard]] Hct colour(Role role);

    Hct m_source;
    Variant m_variant;
    bool m_dark;
    bool m_2025;
    std::array<Palette, FamilyCount> m_palettes{};
    QHash<int, double> m_tones;
};

// A colour that most people find ugly (dark yellow-green) made lighter
[[nodiscard]] Hct fixDisliked(const Hct& colour);

} // namespace sadaf
