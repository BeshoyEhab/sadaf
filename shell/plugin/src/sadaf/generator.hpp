#pragma once

#include <qimage.h>
#include <qmap.h>
#include <qstring.h>

#include "material.hpp"

namespace sadaf {

using Colours = QMap<QString, QString>; // "primary" -> "a1b2c3"

struct Look {
    QString name;
    QString flavour;
    QString mode;
    QString variant;
};

// Every colour the shell and the programs use, from one colour
[[nodiscard]] Colours generate(const Hct& source, const Look& look);

// At most 128 pixels wide and high
[[nodiscard]] QImage thumbnailOf(const QImage& image);

// The colour of a picture that a scheme is made from
[[nodiscard]] Hct mainColour(const QImage& image);

// The mode and variant that suit a picture
[[nodiscard]] QString modeFor(const QImage& image);
[[nodiscard]] QString variantFor(const QImage& image);

} // namespace sadaf
