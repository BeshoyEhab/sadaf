#include <qrandom.h>

#include "commands.hpp"
#include "io.hpp"
#include "scheme.hpp"
#include "theme.hpp"

namespace sadaf {

using Qt::StringLiterals::operator""_s;

namespace {

// Keeps the mode when there is a choice, and the flavour too
void makePossible(Look& look) {
    if (const auto flavours = flavoursOf(look.name); !flavours.contains(look.flavour))
        look.flavour = flavours.value(0);
    if (const auto modes = modesOf(look.name, look.flavour); !modes.contains(look.mode))
        look.mode = modes.value(0);
}

void check(const QStringList& possible, const QString& value, const QString& what) {
    if (!possible.contains(value))
        throw Failure(u"\"%1\" is not a %2. Possible: %3"_s.arg(value, what, possible.join(u", "_s)));
}

QString oneOf(const QStringList& list) {
    return list.value(QRandomGenerator::global()->bounded(static_cast<int>(list.size())));
}

} // namespace

void schemeList(const Arguments& arguments) {
    const auto scheme = Scheme::current();
    const QList<std::pair<QString, QStringList>> lists{ { u"names"_s, schemeNames() },
        { u"flavours"_s, flavoursOf(scheme.look.name) }, { u"modes"_s, modesOf(scheme.look.name, scheme.look.flavour) },
        { u"variants"_s, variantNames() } };
    for (const auto& [name, values] : lists) {
        if (!arguments.has(name))
            continue;
        if (arguments.options.size() > 1)
            say(u"%1: %2"_s.arg(name.at(0).toUpper() + name.sliced(1), values.join(u' ')));
        else
            say(values.join(u'\n'));
    }
    if (!arguments.options.isEmpty())
        return;

    QJsonObject all;
    for (const auto& name : schemeNames()) {
        QJsonObject flavours;
        for (const auto& flavour : flavoursOf(name)) {
            Look look{ .name = name, .flavour = flavour, .mode = scheme.look.mode, .variant = scheme.look.variant };
            makePossible(look);
            try {
                flavours.insert(flavour, toJson(coloursOf(look)));
            } catch (const Failure&) { // No wallpaper yet
            }
        }
        all.insert(name, flavours);
    }
    say(compact(all));
}

void schemeGet(const Arguments& arguments) {
    const auto [look, colours] = Scheme::current();
    const QList<std::pair<QString, QString>> values{ { u"name"_s, look.name }, { u"flavour"_s, look.flavour },
        { u"mode"_s, look.mode }, { u"variant"_s, look.variant } };
    for (const auto& [name, value] : values) {
        if (arguments.has(name))
            say(value);
    }
    if (!arguments.options.isEmpty())
        return;

    auto text = u"Current scheme:\n    Name: %1\n    Flavour: %2\n    Mode: %3\n    Variant: %4\n    Colours:"_s.arg(
        look.name, look.flavour, look.mode, look.variant);
    for (const auto& [name, colour] : colours.asKeyValueRange()) {
        const auto rgb = colour.toUInt(nullptr, 16);
        text += u"\n        %1: \x1b[38;2;%2;%3;%4m%5\x1b[0m"_s.arg(name)
                    .arg(rgb >> 16 & 0xFF)
                    .arg(rgb >> 8 & 0xFF)
                    .arg(rgb & 0xFF)
                    .arg(colour);
    }
    say(text);
}

void schemeSet(const Arguments& arguments) {
    if (arguments.options.isEmpty() || (arguments.has(u"notify"_s) && arguments.options.size() == 1)) {
        say(u"Nothing to change. Use --name, --flavour, --mode, --variant or --random."_s);
        return;
    }

    try {
        auto scheme = Scheme::current();
        auto& look = scheme.look;
        if (arguments.has(u"random"_s)) {
            look.name = oneOf(schemeNames());
            look.flavour = oneOf(flavoursOf(look.name));
            look.mode = oneOf(modesOf(look.name, look.flavour));
        }
        if (const auto name = arguments[u"name"_s]; !name.isEmpty()) {
            check(schemeNames(), name, u"scheme"_s);
            look.name = name;
        }
        if (const auto flavour = arguments[u"flavour"_s]; !flavour.isEmpty()) {
            check(flavoursOf(look.name), flavour, u"flavour of \"%1\""_s.arg(look.name));
            look.flavour = flavour;
        }
        makePossible(look);
        if (const auto mode = arguments[u"mode"_s]; !mode.isEmpty()) {
            check(modesOf(look.name, look.flavour), mode, u"mode of \"%1 %2\""_s.arg(look.name, look.flavour));
            look.mode = mode;
        }
        if (const auto variant = arguments[u"variant"_s]; !variant.isEmpty())
            look.variant = variant;
        scheme.update();
        scheme.save();
    } catch (const Failure& failure) {
        if (arguments.has(u"notify"_s))
            notify({ u"-u"_s, u"critical"_s, u"Unable to change the colour scheme"_s, failure.message });
        throw;
    }
    applyColours();
}

void schemePreviews(const Arguments& /*arguments*/) {
    const auto scheme = Scheme::current();
    const bool dynamic = scheme.look.name == u"dynamic";
    QJsonObject found;
    for (const auto& name : dynamic ? variantNames() : flavoursOf(scheme.look.name)) {
        auto look = scheme.look;
        (dynamic ? look.variant : look.flavour) = name;
        makePossible(look);
        found.insert(name, toJson(coloursOf(look)));
    }
    scheme.save({ { dynamic ? u"variantColours"_s : u"flavourColours"_s, found } });
}

} // namespace sadaf
