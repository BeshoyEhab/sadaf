#pragma once

#include <qjsonobject.h>
#include <qstringlist.h>

#include <optional>

#include "generator.hpp"

namespace sadaf {

// The colour scheme in use, saved in scheme.json
struct Scheme {
    Look look;
    Colours colours;

    [[nodiscard]] static std::optional<Scheme> read();
    [[nodiscard]] static Scheme current(); // The usual one when there is none

    void update(); // Colours that fit the look
    void save(const QJsonObject& more = {}) const;
    [[nodiscard]] QMap<QString, QString> variables() const; // For the user's own commands
};

[[nodiscard]] const QStringList& variantNames();
[[nodiscard]] QStringList schemeNames();
[[nodiscard]] QStringList flavoursOf(const QString& name);
[[nodiscard]] QStringList modesOf(const QString& name, const QString& flavour);

[[nodiscard]] Colours coloursOf(const Look& look);
[[nodiscard]] Colours coloursFrom(const QString& thumbnail, const Look& look);
[[nodiscard]] QJsonObject toJson(const Colours& colours);

} // namespace sadaf
