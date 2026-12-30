#pragma once

#include <qjsonobject.h>

namespace sadaf {

// The settings that say how the desktop looks, and nothing else. This is a list of what is
// allowed: a setting that is not on it is left out, so paths, commands, app names, places and
// the user's own texts stay out both when a look is shared and when one is loaded.
[[nodiscard]] QJsonObject lookOf(const QJsonObject& settings);

// `settings` with this look in place of its own. What the look does not mention goes back to usual.
[[nodiscard]] QJsonObject withLook(const QJsonObject& settings, const QJsonObject& look);

} // namespace sadaf
