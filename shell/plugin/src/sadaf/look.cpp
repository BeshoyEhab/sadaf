#include "look.hpp"

#include <qjsonarray.h>
#include <qlist.h>
#include <qregularexpression.h>

#include <algorithm>
#include <cmath>
#include <functional>

namespace sadaf {

using Qt::StringLiterals::operator""_s;

namespace {

// Gives the value back when it is harmless, else Undefined
using Rule = std::function<QJsonValue(const QJsonValue&)>;

struct Setting {
    QString path;
    Rule rule;
};

QJsonValue flag(const QJsonValue& value) {
    return value.isBool() ? value : QJsonValue(QJsonValue::Undefined);
}

Rule number(double least, double most) {
    return [=](const QJsonValue& value) -> QJsonValue {
        if (!value.isDouble() || !std::isfinite(value.toDouble()))
            return QJsonValue::Undefined;
        return std::clamp(value.toDouble(), least, most);
    };
}

// A name, a choice or a sign: no path, link, markup or anything a program would run
QJsonValue word(const QJsonValue& value) {
    static const QRegularExpression harmful(uR"([<>&"'`$\\/;|{}\x{0}-\x{1f}\x{7f}])"_s);
    const auto text = value.toString();
    return value.isString() && text.size() <= 40 && !text.contains(harmful) ? value : QJsonValue(QJsonValue::Undefined);
}

QJsonValue listOf(const QJsonValue& value, const Rule& rule, qsizetype most) {
    if (!value.isArray())
        return QJsonValue::Undefined;
    QJsonArray kept;
    const auto entries = value.toArray();
    for (const auto& entry : entries) {
        if (const auto good = rule(entry); !good.isUndefined() && kept.size() < most)
            kept.append(good);
    }
    return kept;
}

QJsonValue words(const QJsonValue& value) {
    return listOf(value, word, 50);
}

// { id, enabled }, in the order the user gave them
QJsonValue switches(const QJsonValue& value) {
    return listOf(
        value,
        [](const QJsonValue& entry) -> QJsonValue {
            const auto id = word(entry[u"id"]);
            if (id.isUndefined())
                return QJsonValue::Undefined;
            return QJsonObject{ { u"id"_s, id }, { u"enabled"_s, entry[u"enabled"].toBool(true) } };
        },
        50);
}

void keep(QJsonObject& to, const QJsonValue& from, const QString& name, const Rule& rule) {
    if (const auto good = rule(from[name]); !good.isUndefined())
        to.insert(name, good);
}

QJsonValue widgets(const QJsonValue& value, int depth = 0) {
    return listOf(
        value,
        [=](const QJsonValue& item) -> QJsonValue {
            static const QRegularExpression type(u"^[A-Za-z]{1,30}$"_s);
            if (!type.match(item[u"type"].toString()).hasMatch())
                return QJsonValue::Undefined;
            QJsonObject options;
            const auto given = item[u"options"].toObject();
            for (auto it = given.begin(); it != given.end() && options.size() < 10; ++it) {
                if (word(it.key()).isUndefined())
                    continue;
                if (it->isBool())
                    options.insert(it.key(), *it);
                else if (it->isDouble())
                    options.insert(it.key(), number(0, 400)(*it));
            }
            QJsonObject kept{ { u"type"_s, item[u"type"] }, { u"options"_s, options } };
            keep(kept, item, u"instance"_s, word);
            keep(kept, item, u"enabled"_s, flag);
            keep(kept, item, u"region"_s, word);
            keep(kept, item, u"index"_s, number(0, 100));
            if (depth < 3)
                keep(kept, item, u"children"_s, [=](const QJsonValue& v) {
                    return widgets(v, depth + 1);
                });
            return kept;
        },
        60);
}

// The taskbar, panels and windows with their widgets. On every screen: the names of someone's
// screens mean nothing elsewhere.
QJsonValue surfaces(const QJsonValue& value) {
    const auto kept = listOf(
        value,
        [](const QJsonValue& surface) -> QJsonValue {
            QJsonObject to{ { u"screen"_s, u"*"_s } };
            for (const auto& name : { u"id"_s, u"kind"_s, u"mount"_s, u"slot"_s, u"orientation"_s, u"level"_s })
                keep(to, surface, name, word);
            keep(to, surface, u"enabled"_s, flag);
            keep(to, surface, u"items"_s, [](const QJsonValue& v) {
                return widgets(v);
            });
            QJsonObject place;
            keep(place, surface[u"place"], u"x"_s, number(0, 1));
            keep(place, surface[u"place"], u"y"_s, number(0, 1));
            to.insert(u"place"_s, place);
            QJsonObject regions;
            for (const auto& name : { u"start"_s, u"center"_s, u"end"_s })
                keep(regions, surface[u"regions"], name, [](const QJsonValue& v) {
                    return widgets(v);
                });
            to.insert(u"regions"_s, regions);
            return to;
        },
        30);
    // Without the taskbar there would be no way back
    const auto list = kept.toArray();
    const bool bar = std::ranges::any_of(list, [](const QJsonValue& s) {
        return s[u"kind"] == u"frame"_s;
    });
    return bar ? kept : QJsonValue(QJsonValue::Undefined);
}

// Not here on purpose: text size, contrast and motion, which belong to the person and not to the
// look; the visualiser's microphone; apps, commands and texts.
const QList<Setting>& settingsOfLook() {
    static const auto all = [] {
        QList<Setting> list;
        const auto add = [&](const QString& group, const QStringList& names, const Rule& rule) {
            for (const auto& name : names)
                list.append({ group.isEmpty() ? name : group + u'.' + name, rule });
        };
        add(u"appearance"_s, { u"rounding.scale"_s, u"spacing.scale"_s, u"padding.scale"_s }, number(0.3, 2.5));
        add(u"appearance.transparency"_s, { u"enabled"_s }, flag);
        add(u"appearance.transparency"_s, { u"base"_s, u"layers"_s }, number(0.1, 1));
        add(u"appearance.font"_s,
            { u"clock"_s, u"workspaces"_s, u"headline.family"_s, u"title.family"_s, u"body.family"_s, u"label.family"_s,
                u"mono.family"_s },
            word);

        add(u"background"_s, { u"wallpaperMode"_s }, word);
        const auto clock = u"background.desktopClock"_s;
        add(clock,
            { u"enabled"_s, u"invertColors"_s, u"animatePosition"_s, u"background.enabled"_s, u"background.blur"_s,
                u"shadow.enabled"_s, u"digital.showDate"_s, u"digital.showSeconds"_s, u"digital.animateChange"_s,
                u"digital.adaptiveAlignment"_s, u"cookie.timeIndicators"_s, u"cookie.hourMarks"_s,
                u"cookie.dateInClock"_s, u"cookie.useSineCookie"_s, u"cookie.constantlyRotate"_s,
                u"cookie.smoothHands"_s },
            flag);
        add(clock,
            { u"position"_s, u"clockStyle"_s, u"digital.orientation"_s, u"digital.font.family"_s,
                u"cookie.dialNumberStyle"_s, u"cookie.hourHandStyle"_s, u"cookie.minuteHandStyle"_s,
                u"cookie.secondHandStyle"_s, u"cookie.dateStyle"_s },
            word);
        add(clock, { u"background.opacity"_s, u"shadow.opacity"_s, u"shadow.blur"_s }, number(0, 1));
        add(clock, { u"scale"_s, u"digital.font.size"_s }, number(0.2, 4));
        add(clock, { u"digital.font.weight"_s }, number(100, 1000));
        add(clock, { u"digital.font.width"_s }, number(25, 151));
        add(clock, { u"digital.font.roundness"_s }, number(0, 100));
        add(clock, { u"cookie.sides"_s }, number(3, 40));
        add(u"background.visualiser"_s, { u"enabled"_s, u"autoHide"_s, u"blur"_s }, flag);
        add(u"background.visualiser"_s, { u"rounding"_s, u"spacing"_s, u"centerGap"_s }, number(0, 3));

        add(u"bar"_s, { u"persistent"_s, u"showOnHover"_s }, flag);
        add(u"bar"_s, { u"positioningEdge"_s }, number(0, 3));
        add(u"bar"_s, { u"entries"_s, u"status.statusIcons"_s }, switches);
        add(u"bar.workspaces"_s,
            { u"showUnoccupied"_s, u"activeIndicator"_s, u"occupiedBg"_s, u"showAppIcon"_s,
                u"showAppIconOnSpecialWorkspaces"_s, u"showAppIconOnActive"_s, u"showWindows"_s,
                u"showWindowsOnSpecialWorkspaces"_s, u"activeTrail"_s },
            flag);
        add(u"bar.workspaces"_s, { u"label"_s, u"occupiedLabel"_s, u"activeLabel"_s, u"capitalisation"_s }, word);
        add(u"bar.workspaces"_s, { u"shown"_s, u"maxWindowIcons"_s }, number(1, 20));
        add(u"bar.workspaces"_s, { u"displayType"_s, u"specialDisplayType"_s }, number(0, 5));
        add(u"bar.activeWindow"_s, { u"compact"_s, u"inverted"_s, u"showOnHover"_s }, flag);
        add(u"bar.tray"_s, { u"background"_s, u"recolour"_s, u"compact"_s }, flag);
        add(u"bar.clock"_s, { u"background"_s, u"showDate"_s, u"showIcon"_s, u"showSeconds"_s }, flag);
        add(u"bar.apps"_s, { u"maxShown"_s }, number(1, 30));
        add(u"border"_s, { u"thickness"_s }, number(1, 40));
        add(u"border"_s, { u"rounding"_s, u"smoothing"_s }, number(0, 80));
        add(u"layout"_s, { u"surfaces"_s }, surfaces);

        add(QString(),
            { u"dashboard.hoverEdge"_s, u"launcher.hoverEdge"_s, u"osd.hoverEdge"_s, u"session.hoverEdge"_s,
                u"sidebar.hoverEdge"_s, u"utilities.hoverEdge"_s, u"dashboard.mediaSide"_s, u"dashboard.wideRow"_s },
            word);
        add(u"dashboard"_s, { u"showClockSeconds"_s }, flag);
        add(u"dashboard.performance"_s,
            { u"showBattery"_s, u"showGpu"_s, u"showCpu"_s, u"showMemory"_s, u"showStorage"_s, u"showNetwork"_s },
            flag);
        add(QString(), { u"dashboard.cards"_s, u"utilities.quickToggles"_s }, switches);
        add(u"utilities.cards"_s, { u"keepAwake"_s, u"recorder"_s, u"quickToggles"_s }, flag);
        add(u"utilities"_s, { u"cardOrder"_s }, words);
        return list;
    }();
    return all;
}

QJsonValue valueAt(const QJsonObject& from, const QStringList& path) {
    QJsonValue at = from;
    for (const auto& name : path)
        at = at[name];
    return at;
}

// Undefined takes it out, and with it every group that has nothing else
void put(QJsonObject& to, const QStringList& path, const QJsonValue& value) {
    const auto& name = path.first();
    if (path.size() == 1) {
        if (value.isUndefined())
            to.remove(name);
        else
            to.insert(name, value);
        return;
    }
    auto group = to[name].toObject();
    put(group, path.sliced(1), value);
    if (group.isEmpty())
        to.remove(name);
    else
        to.insert(name, group);
}

} // namespace

QJsonObject lookOf(const QJsonObject& settings) {
    QJsonObject look;
    for (const auto& [name, rule] : settingsOfLook()) {
        const auto path = name.split(u'.');
        if (const auto good = rule(valueAt(settings, path)); !good.isUndefined())
            put(look, path, good);
    }
    return look;
}

QJsonObject withLook(const QJsonObject& settings, const QJsonObject& look) {
    auto result = settings;
    const auto good = lookOf(look);
    for (const auto& setting : settingsOfLook()) {
        const auto path = setting.path.split(u'.');
        put(result, path, valueAt(good, path));
    }
    return result;
}

} // namespace sadaf
