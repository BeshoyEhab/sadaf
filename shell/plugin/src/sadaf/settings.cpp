#include <qdatetime.h>
#include <qdiriterator.h>
#include <qfileinfo.h>
#include <qjsonarray.h>
#include <qjsondocument.h>
#include <qstandardpaths.h>
#include <qstringconverter.h>

#include <sys/stat.h>

#include "commands.hpp"
#include "io.hpp"
#include "look.hpp"
#include "scheme.hpp"
#include "theme.hpp"

// Settings in one file: a backup of everything, or only the look, to share.
//   { format, version, kind: "backup"|"look", made, look: { settings, scheme }, files? }
// `files` is only in a backup, and only `load --everything` reads it.
namespace sadaf {

using Qt::StringLiterals::operator""_s;

namespace {

constexpr int formatVersion = 1;
constexpr qint64 largestFile = 8 * 1024 * 1024;
constexpr qint64 largestPart = 512 * 1024;

QString undoFile() {
    return stateDir(u"settings-undo.json"_s);
}

QJsonObject parse(const QByteArray& text, const QString& name) {
    QJsonParseError error{};
    const auto document = QJsonDocument::fromJson(text, &error);
    if (!document.isObject())
        throw Failure(u"%1 cannot be read: %2"_s.arg(name, error.errorString()));
    return document.object();
}

QJsonObject currentSettings() {
    const auto text = readFile(configDir(u"caelestia/shell.json"_s));
    return !text || text->trimmed().isEmpty() ? QJsonObject() : parse(text->toUtf8(), u"shell.json"_s);
}

// Where a file of a backup belongs, or nothing when it has no business there
std::optional<QString> placeOf(const QString& name) {
    const auto parts = name.split(u'/');
    for (const auto& part : parts) {
        if (part.isEmpty() || part == u"."_s || part == u".."_s || part.contains(QChar::Null))
            return std::nullopt;
    }
    if (name == u"shell.json"_s || name == u"cli.json"_s)
        return configDir(u"caelestia/"_s + name);
    if (parts.first() == u"monitors"_s && parts.last() == u"shell.json"_s && parts.size() <= 3)
        return configDir(u"caelestia/"_s + name);
    if (parts.first() == u"clock"_s && parts.size() == 2)
        return stateDir(u"desktopClockPos-"_s + parts.last());
    if (parts.first() == u"custom"_s && parts.size() > 1)
        return configDir(u"hypr/"_s + name);
    return std::nullopt;
}

// Writes to where a link leads, for those who keep their settings in another folder
void put(const QString& name, const QByteArray& content) {
    const auto path = placeOf(name).value();
    const auto real = QFileInfo(path).canonicalFilePath();
    writeFile(real.isEmpty() ? path : real, content);
}

// Every file a backup holds, by the name it has there
QMap<QString, QString> filesToSave() {
    QMap<QString, QString> found;
    const auto add = [&](const QString& name) {
        if (const auto path = placeOf(name); path && QFileInfo(*path).isFile())
            found.insert(name, *path);
    };
    add(u"shell.json"_s);
    add(u"cli.json"_s);
    add(u"monitors/shell.json"_s);
    const auto screens = QDir(configDir(u"caelestia/monitors"_s)).entryList(QDir::Dirs | QDir::NoDotAndDotDot);
    for (const auto& screen : screens)
        add(u"monitors/%1/shell.json"_s.arg(screen));
    const auto clocks = QDir(stateDir()).entryList({ u"desktopClockPos-*.json"_s }, QDir::Files);
    for (const auto& clock : clocks)
        add(u"clock/"_s + clock.sliced(16));
    const QDir custom(configDir(u"hypr/custom"_s));
    for (QDirIterator it(custom.path(), QDir::Files | QDir::Hidden, QDirIterator::Subdirectories); it.hasNext();)
        add(u"custom/"_s + custom.relativeFilePath(it.next()));
    return found;
}

QJsonObject schemeNow() {
    const auto look = Scheme::current().look;
    return { { u"name"_s, look.name }, { u"flavour"_s, look.flavour }, { u"mode"_s, look.mode },
        { u"variant"_s, look.variant } };
}

// Only schemes that are known here
void useScheme(const QJsonValue& wanted) {
    if (!wanted.isObject())
        return;
    auto scheme = Scheme::current();
    auto look = scheme.look;
    const auto pick = [&](QStringView name, const QStringList& possible, QString& value) {
        if (const auto text = wanted[name].toString(); possible.contains(text))
            value = text;
        else if (!possible.contains(value))
            value = possible.value(0);
    };
    pick(u"name", schemeNames(), look.name);
    pick(u"flavour", flavoursOf(look.name), look.flavour);
    pick(u"mode", modesOf(look.name, look.flavour), look.mode);
    pick(u"variant", variantNames(), look.variant);
    const auto& now = scheme.look;
    if (now.name == look.name && now.flavour == look.flavour && now.mode == look.mode && now.variant == look.variant)
        return;
    scheme.look = look;
    scheme.update();
    scheme.save();
    applyColours();
}

QJsonObject readSaved(const QString& path) {
    QFile file(path);
    if (!file.open(QIODevice::ReadOnly))
        throw Failure(u"Cannot open %1: %2"_s.arg(path, file.errorString()));
    if (file.size() > largestFile)
        throw Failure(u"%1 is too large for a file with settings"_s.arg(path));
    const auto saved = parse(file.readAll(), QFileInfo(path).fileName());
    if (saved[u"format"] != u"sadaf"_s || !saved[u"look"].isObject())
        throw Failure(u"%1 has no Sadaf settings in it"_s.arg(QFileInfo(path).fileName()));
    if (saved[u"version"].toInt() > formatVersion)
        throw Failure(u"This file was made by a newer version of Sadaf. Update first."_s);
    return saved;
}

QString freeName(const QString& kind) {
    const auto folder = QStandardPaths::writableLocation(QStandardPaths::DocumentsLocation) + u"/Sadaf"_s;
    const auto start = u"%1/%2-%3"_s.arg(folder, kind, QDate::currentDate().toString(Qt::ISODate));
    auto path = start + u".sadaf"_s;
    for (int n = 2; QFileInfo::exists(path); n++)
        path = u"%1-%2.sadaf"_s.arg(start).arg(n);
    return path;
}

// What is there now, so that `undo` can bring it back
void rememberFor(const QStringList& names) {
    QJsonObject before;
    for (const auto& name : names) {
        const auto text = readFile(placeOf(name).value());
        before.insert(name, text ? QJsonValue(*text) : QJsonValue(QJsonValue::Null)); // Null: it was not there
    }
    writeFile(undoFile(), QJsonDocument(QJsonObject{ { u"files"_s, before }, { u"scheme"_s, schemeNow() } }).toJson());
    chmod(QFile::encodeName(undoFile()).constData(), 0600);
}

QJsonObject onlyLookNow() {
    return { { u"format"_s, u"sadaf"_s }, { u"version"_s, formatVersion }, { u"kind"_s, u"look"_s },
        { u"made"_s, QDate::currentDate().toString(Qt::ISODate) },
        { u"look"_s, QJsonObject{ { u"settings"_s, lookOf(currentSettings()) }, { u"scheme"_s, schemeNow() } } } };
}

// Trying looks one after another must not lose the arrangement someone made
void keepLook(const QString& folder) {
    const auto now = lookOf(currentSettings());
    for (const auto& place : { folder, shellDir(u"assets/looks"_s) }) {
        const QDir dir(place);
        const auto names = dir.entryList({ u"*.sadaf"_s }, QDir::Files);
        for (const auto& name : names) {
            const auto text = readFile(dir.filePath(name));
            const auto saved = QJsonDocument::fromJson(text.value_or(QString()).toUtf8()).object();
            if (saved[u"look"].isObject() && lookOf(saved[u"look"][u"settings"].toObject()) == now)
                return;
        }
    }
    const auto start = u"%1/%2"_s.arg(folder, QDateTime::currentDateTime().toString(u"yyyy-MM-dd HH.mm"_s));
    auto path = start + u".sadaf"_s;
    for (int n = 2; QFileInfo::exists(path); n++)
        path = u"%1 (%2).sadaf"_s.arg(start).arg(n);
    writeFile(path, QJsonDocument(onlyLookNow()).toJson());
}

} // namespace

void settingsSave(const Arguments& arguments) {
    const bool onlyLook = arguments.has(u"look"_s);
    const auto kind = onlyLook ? u"look"_s : u"backup"_s;
    const auto path = arguments.rest.isEmpty() ? freeName(kind) : QFileInfo(arguments.rest.first()).absoluteFilePath();
    auto saved = onlyLookNow();
    saved.insert(u"kind"_s, kind);

    if (!onlyLook) {
        QJsonObject files;
        const auto all = filesToSave();
        for (auto it = all.begin(); it != all.end(); ++it) {
            QFile file(it.value());
            QStringDecoder decoder(QStringDecoder::Utf8);
            const QString text = file.size() <= largestPart && file.open(QIODevice::ReadOnly)
                                     ? QString(decoder(file.readAll()))
                                     : QString();
            if (!file.isOpen() || decoder.hasError())
                warn(u"Left out, because it is large or not a text: %1"_s.arg(it.value()));
            else
                files.insert(it.key(), text);
        }
        saved.insert(u"files"_s, files);
    }
    writeFile(path, QJsonDocument(saved).toJson());
    if (!onlyLook) // Commands and paths of the user
        chmod(QFile::encodeName(path).constData(), 0600);
    say(path);
}

void settingsShow(const Arguments& arguments) {
    const auto saved = readSaved(arguments.rest.first());
    const auto look = lookOf(saved[u"look"][u"settings"].toObject());
    QStringList files;
    for (const auto names = saved[u"files"].toObject().keys(); const auto& name : names) {
        if (placeOf(name))
            files << name;
    }
    const auto scheme = saved[u"look"][u"scheme"];
    const auto name = scheme[u"name"].toString();
    say(compact({ { u"kind"_s, files.isEmpty() ? u"look"_s : u"backup"_s },
        { u"made"_s, QDate::fromString(saved[u"made"].toString(), Qt::ISODate).toString(Qt::ISODate) },
        { u"parts"_s, QJsonArray::fromStringList(look.keys()) },
        { u"scheme"_s, schemeNames().contains(name) ? name : QString() },
        { u"files"_s, QJsonArray::fromStringList(files) } }));
}

void settingsLoad(const Arguments& arguments) {
    const auto saved = readSaved(arguments.rest.first());
    if (arguments.has(u"keep"_s))
        keepLook(QFileInfo(arguments[u"keep"_s]).absoluteFilePath());
    QMap<QString, QByteArray> files;
    if (arguments.has(u"everything"_s)) {
        const auto given = saved[u"files"].toObject();
        if (given.isEmpty())
            throw Failure(u"This file has only a look in it"_s);
        for (auto it = given.begin(); it != given.end(); ++it) {
            if (!placeOf(it.key()) || !it->isString())
                throw Failure(u"This backup is damaged: \"%1\" does not belong in it"_s.arg(it.key()));
            const auto text = it->toString().toUtf8();
            if (it.key().endsWith(u"shell.json"_s) && !text.trimmed().isEmpty())
                (void)parse(text, it.key()); // Before anything is changed
            files.insert(it.key(), text);
        }
    } else {
        const auto look = saved[u"look"][u"settings"].toObject();
        files.insert(u"shell.json"_s, QJsonDocument(withLook(currentSettings(), look)).toJson());
        // What a screen has of its own would hide the new look there
        const auto all = filesToSave();
        for (auto it = all.begin(); it != all.end(); ++it) {
            if (!it.key().startsWith(u"monitors/"_s))
                continue;
            const auto text = readFile(it.value()).value_or(QString());
            if (text.trimmed().isEmpty())
                continue;
            const auto own = parse(text.toUtf8(), it.key());
            if (const auto rest = withLook(own, {}); rest != own)
                files.insert(it.key(), QJsonDocument(rest).toJson());
        }
    }

    rememberFor(files.keys());
    for (auto it = files.begin(); it != files.end(); ++it)
        put(it.key(), it.value());
    useScheme(saved[u"look"][u"scheme"]);
}

void settingsUndo(const Arguments&) {
    const auto text = readFile(undoFile());
    if (!text)
        throw Failure(u"There is nothing to undo"_s);
    const auto before = parse(text->toUtf8(), u"settings-undo.json"_s);
    const auto files = before[u"files"].toObject();
    for (auto it = files.begin(); it != files.end(); ++it) {
        const auto path = placeOf(it.key());
        if (!path)
            continue;
        if (it->isNull())
            QFile::remove(*path);
        else
            put(it.key(), it->toString().toUtf8());
    }
    useScheme(before[u"scheme"]);
    QFile::remove(undoFile());
}

} // namespace sadaf
