#include "scheme.hpp"

#include <qfile.h>
#include <qfileinfo.h>
#include <qjsondocument.h>

#include "io.hpp"

namespace sadaf {

using Qt::StringLiterals::operator""_s;

namespace {

QStringList foldersIn(const QString& name) {
    return QDir(shellDir(u"cli/data/schemes/"_s + name)).entryList(QDir::Dirs | QDir::NoDotAndDotDot, QDir::Name);
}

Colours fromJson(const QJsonObject& object) {
    Colours colours;
    for (auto it = object.constBegin(); it != object.constEnd(); ++it)
        colours.insert(it.key(), it.value().toString());
    return colours;
}

} // namespace

const QStringList& variantNames() {
    static const QStringList k_names{ u"tonalspot"_s, u"vibrant"_s, u"expressive"_s, u"fidelity"_s, u"fruitsalad"_s,
        u"monochrome"_s, u"neutral"_s, u"rainbow"_s, u"content"_s };
    return k_names;
}

QStringList schemeNames() {
    return foldersIn({}) << u"dynamic"_s;
}

QStringList flavoursOf(const QString& name) {
    return name == u"dynamic" ? QStringList{ u"default"_s, u"hard"_s } : foldersIn(name);
}

QStringList modesOf(const QString& name, const QString& flavour) {
    if (name == u"dynamic")
        return { u"light"_s, u"dark"_s };
    auto files = QDir(shellDir(u"cli/data/schemes/%1/%2"_s.arg(name, flavour)))
                     .entryList({ u"*.txt"_s }, QDir::Files, QDir::Name);
    for (auto& file : files)
        file.chop(4);
    return files;
}

QJsonObject toJson(const Colours& colours) {
    QJsonObject object;
    for (const auto& [name, colour] : colours.asKeyValueRange())
        object.insert(name, colour);
    return object;
}

Colours coloursFrom(const QString& thumbnail, const Look& look) {
    const auto folder = cacheDir(u"schemes/"_s + hashOf(thumbnail));
    const auto cache = u"%1/%2/%3/%4.json"_s.arg(folder, look.variant, look.flavour, look.mode);
    if (const auto text = readFile(cache)) {
        if (const auto object = QJsonDocument::fromJson(text->toUtf8()).object(); !object.isEmpty())
            return fromJson(object);
    }

    // Finding the main colour takes the longest, and all variants share it
    const auto scoreCache = folder + u"/score.json"_s;
    bool valid = false;
    auto argb = readFile(scoreCache).value_or(QString()).trimmed().toUInt(&valid);
    if (!valid) {
        argb = mainColour(QImage(thumbnail)).ToInt();
        writeFile(scoreCache, QByteArray::number(argb));
    }

    const auto colours = generate(Hct(argb), look);
    writeFile(cache, compact(toJson(colours)).toUtf8());
    return colours;
}

Colours coloursOf(const Look& look) {
    if (look.name == u"dynamic") {
        const auto thumbnail = stateDir(u"wallpaper/thumbnail.jpg"_s);
        if (!QFileInfo::exists(thumbnail))
            throw Failure(u"No wallpaper is set. Set one before choosing the dynamic scheme."_s);
        return coloursFrom(thumbnail, look);
    }

    Colours colours;
    const auto lines =
        readData(u"schemes/%1/%2/%3.txt"_s.arg(look.name, look.flavour, look.mode)).split(u'\n', Qt::SkipEmptyParts);
    for (const auto& line : lines) {
        const auto name = line.section(u' ', 0, 0);
        const auto colour = line.section(u' ', 1).trimmed();
        colours.insert(name, colour.startsWith(u'#') ? colour.sliced(1) : colour);
    }
    return colours;
}

std::optional<Scheme> Scheme::read() {
    const auto text = readFile(stateDir(u"scheme.json"_s));
    if (!text)
        return std::nullopt;
    const auto object = QJsonDocument::fromJson(text->toUtf8()).object();
    Scheme scheme{ .look = { .name = object[u"name"].toString(),
                       .flavour = object[u"flavour"].toString(),
                       .mode = object[u"mode"].toString(),
                       .variant = object[u"variant"].toString() },
        .colours = fromJson(object[u"colours"].toObject()) };
    if (scheme.look.name.isEmpty() || scheme.look.flavour.isEmpty() || scheme.look.mode.isEmpty() ||
        scheme.colours.isEmpty())
        return std::nullopt;
    if (scheme.look.variant.isEmpty())
        scheme.look.variant = variantNames().first();
    return scheme;
}

Scheme Scheme::current() {
    if (auto saved = read())
        return *std::move(saved);
    Scheme scheme{
        .look = { .name = u"catppuccin"_s, .flavour = u"mocha"_s, .mode = u"dark"_s, .variant = u"tonalspot"_s },
        .colours = {}
    };
    scheme.update();
    scheme.save();
    return scheme;
}

void Scheme::update() {
    colours = coloursOf(look);
}

void Scheme::save(const QJsonObject& more) const {
    auto object = more;
    object.insert(u"name"_s, look.name);
    object.insert(u"flavour"_s, look.flavour);
    object.insert(u"mode"_s, look.mode);
    object.insert(u"variant"_s, look.variant);
    object.insert(u"colours"_s, toJson(colours));
    writeFile(stateDir(u"scheme.json"_s), compact(object).toUtf8());
}

QMap<QString, QString> Scheme::variables() const {
    return { { u"SCHEME_NAME"_s, look.name }, { u"SCHEME_FLAVOUR"_s, look.flavour }, { u"SCHEME_MODE"_s, look.mode },
        { u"SCHEME_VARIANT"_s, look.variant }, { u"SCHEME_COLOURS"_s, compact(toJson(colours)) } };
}

} // namespace sadaf
