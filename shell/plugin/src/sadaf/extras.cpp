#include <qdatetime.h>
#include <qfile.h>
#include <qfileinfo.h>
#include <qjsonarray.h>
#include <qjsondocument.h>
#include <qregularexpression.h>
#include <qstandardpaths.h>

#include <algorithm>

#include "commands.hpp"
#include "io.hpp"

namespace sadaf {

using Qt::StringLiterals::operator""_s;

namespace {

// Special workspaces and the programs that belong there; cli.json can change them
const QByteArray k_toggles = R"({
    "communication": {
        "discord": { "enable": true, "match": [{ "class": "discord" }], "command": ["discord"], "move": true },
        "whatsapp": { "enable": true, "match": [{ "class": "whatsapp" }], "move": true }
    },
    "music": {
        "spotify": {
            "enable": true, "command": ["spicetify", "watch", "-s"], "move": true,
            "match": [{ "class": "Spotify" }, { "initialTitle": "Spotify" }, { "initialTitle": "Spotify Free" }]
        },
        "feishin": { "enable": true, "match": [{ "class": "feishin" }], "move": true }
    },
    "sysmon": {
        "btop": {
            "enable": true, "command": ["foot", "-a", "btop", "-T", "btop", "fish", "-C", "exec btop"],
            "match": [{ "class": "btop", "title": "btop", "workspace": { "name": "special:sysmon" } }]
        }
    },
    "todo": {
        "todoist": { "enable": true, "match": [{ "class": "Todoist" }], "command": ["todoist"], "move": true }
    }
})";

QJsonObject merged(QJsonObject base, const QJsonObject& changes) {
    for (auto it = changes.constBegin(); it != changes.constEnd(); ++it) {
        const auto old = base[it.key()];
        base[it.key()] = old.isObject() && it->isObject() ? QJsonValue(merged(old.toObject(), it->toObject())) : *it;
    }
    return base;
}

// Whether a window has all of these; a text only has to contain the other one
bool fits(const QJsonValue& window, const QJsonValue& wanted) {
    if (wanted.isString())
        return window.toString().contains(wanted.toString());
    if (wanted.isArray()) {
        const auto all = wanted.toArray();
        return std::ranges::all_of(all, [has = window.toArray()](const QJsonValue& one) {
            return has.contains(one);
        });
    }
    if (!wanted.isObject())
        return window == wanted;
    const auto object = wanted.toObject();
    for (auto it = object.constBegin(); it != object.constEnd(); ++it) {
        if (!window.toObject().contains(it.key()) || !fits(window[it.key()], *it))
            return false;
    }
    return true;
}

QString quoted(QString word) {
    static const QRegularExpression k_plain(uR"(^[\w@%+=:,./-]+$)"_s);
    return k_plain.match(word).hasMatch() ? word : u'\'' + word.replace(u'\'', u"'\"'\"'"_s) + u'\'';
}

// The list that is installed, or a newer one that was fetched
QString emojiFile() {
    return dataDir(u"emojis.txt"_s);
}

QJsonDocument download(const QString& address) {
    const auto document = QJsonDocument::fromJson(output({ .command = { u"curl"_s, u"-fsSL"_s, address } }));
    if (document.isNull())
        throw Failure(u"%1 does not send a list any more"_s.arg(address));
    return document;
}

void fetchEmojis() {
    // Signs that are in neither list come first in ours
    QStringList lines;
    const auto installed = readData(u"emojis.txt"_s).split(u'\n');
    for (const auto& line : installed) {
        lines << line;
        if (line.contains(u"windows super key"))
            break;
    }

    const auto emojis = download(
        u"https://raw.githubusercontent.com/milesj/emojibase/refs/heads/master/packages/data/en/compact.raw.json"_s)
                            .array();
    for (const auto& one : emojis) {
        QStringList words{ one[u"unicode"].toString() };
        if (const auto emoticon = one[u"emoticon"]; emoticon.isString())
            words << emoticon.toString();
        else
            words << emoticon.toVariant().toStringList();
        words << one[u"label"].toString() << one[u"tags"].toVariant().toStringList();
        lines << words.join(u' ');
    }

    // The signs of the Nerd Fonts, each once with all of its names
    const auto glyphs =
        download(u"https://raw.githubusercontent.com/ryanoasis/nerd-fonts/refs/heads/master/glyphnames.json"_s)
            .object();
    QMap<QString, QStringList> names;
    for (auto it = glyphs.constBegin(); it != glyphs.constEnd(); ++it) {
        if (it.key() != u"METADATA")
            names[(*it)[u"char"].toString()] << u"nf-"_s + it.key();
    }
    for (const auto& [sign, own] : names.asKeyValueRange())
        lines << sign + u"  "_s + own.join(u' ');
    writeFile(emojiFile(), lines.join(u'\n').toUtf8() + '\n');
}

} // namespace

void toggle(const Arguments& arguments) {
    const auto& workspace = arguments.rest.first();
    if (workspace == u"specialws") {
        const auto name = hypr::focusedMonitor()[u"specialWorkspace"][u"name"].toString();
        hypr::toggleSpecial(name.size() > 8 ? name.sliced(8) : u"special"_s); // Without "special:"
        return;
    }

    const auto programs =
        merged(QJsonDocument::fromJson(k_toggles).object(), config(u"toggles"_s))[workspace].toObject();
    const auto windows = programs.isEmpty() ? QJsonArray() : hypr::json(u"clients"_s).toArray();
    bool started = false;
    for (const auto& program : programs) {
        if (!program[u"enable"].toBool())
            continue;
        QJsonArray own;
        const auto matches = program[u"match"].toArray();
        for (const auto& window : windows) {
            if (std::ranges::any_of(matches, [&](const QJsonValue& match) {
                    return fits(window, match);
                }))
                own << window;
        }

        QStringList command;
        for (const auto& word : program[u"command"].toArray())
            command << word.toString();
        if (own.isEmpty() && !command.isEmpty() &&
            (command.first().endsWith(u".desktop") || !QStandardPaths::findExecutable(command.first()).isEmpty())) {
            std::ranges::transform(command, command.begin(), quoted);
            hypr::execute(u"[workspace special:%1] %2"_s.arg(workspace, command.join(u' ')));
            started = true;
        }
        if (program[u"move"].toBool()) {
            const auto special = u"special:"_s + workspace;
            for (const auto& window : std::as_const(own)) {
                if (window[u"workspace"][u"name"].toString() != special)
                    hypr::moveTo(special, window[u"address"].toString());
            }
        }
    }
    if (!started)
        hypr::toggleSpecial(workspace);
}

void clipboard(const Arguments& arguments) {
    const bool deletes = arguments.has(u"delete"_s);
    const auto list = output({ .command = { u"cliphist"_s, u"list"_s } });
    const auto chosen = output(
        { .command = deletes ? QStringList{ u"fuzzel"_s, u"--dmenu"_s, u"--prompt=del > "_s,
                                   u"--placeholder=Delete from clipboard"_s }
                             : QStringList{ u"fuzzel"_s, u"--dmenu"_s, u"--placeholder=Type to search clipboard"_s },
            .input = list });
    if (deletes)
        run({ .command = { u"cliphist"_s, u"delete"_s }, .input = chosen });
    else
        start({ u"wl-copy"_s }, output({ .command = { u"cliphist"_s, u"decode"_s }, .input = chosen }));
}

void emoji(const Arguments& arguments) {
    if (arguments.has(u"fetch"_s) && !arguments.has(u"picker"_s)) {
        fetchEmojis();
        return;
    }
    const auto all = readFile(emojiFile()).value_or(readData(u"emojis.txt"_s));
    if (!arguments.has(u"picker"_s)) {
        say(all.trimmed());
        return;
    }
    const auto chosen = QString::fromUtf8(output(
        { .command = { u"fuzzel"_s, u"--dmenu"_s, u"--placeholder=Type to search emojis"_s }, .input = all.toUtf8() }));
    start({ u"wl-copy"_s }, chosen.section(u' ', 0, 0).trimmed().toUtf8());
}

void screenshot(const Arguments& arguments) {
    if (arguments.has(u"region"_s)) {
        const auto region = arguments[u"region"_s].trimmed();
        if (region.isEmpty() || region == u"slurp")
            run({ .command = { u"qs"_s, u"-c"_s, u"caelestia"_s, u"ipc"_s, u"call"_s, u"picker"_s,
                      arguments.has(u"freeze"_s) ? u"openFreeze"_s : u"open"_s } });
        else
            start({ u"swappy"_s, u"-f"_s, u"-"_s },
                output({ .command = { u"grim"_s, u"-l"_s, u"0"_s, u"-g"_s, region, u"-"_s } }));
        return;
    }

    const auto picture =
        output({ .command = { u"grim"_s, u"-o"_s, hypr::focusedMonitor()[u"name"].toString(), u"-"_s } });
    start({ u"wl-copy"_s }, picture);
    const auto name = QDateTime::currentDateTime().toString(u"yyyyMMddHHmmss"_s);
    const auto path = cacheDir(u"screenshots/"_s + name);
    writeFile(path, picture);

    const auto action = notify({ u"-i"_s, u"image-x-generic-symbolic"_s, u"-h"_s, u"STRING:image-path:"_s + path,
        u"--action=open=Open"_s, u"--action=save=Save"_s, u"Screenshot taken"_s,
        u"Screenshot stored in %1 and copied to clipboard"_s.arg(path) });
    if (action == u"open") {
        start({ u"swappy"_s, u"-f"_s, path });
    } else if (action == u"save") {
        const auto folder = ownDir("CAELESTIA_SCREENSHOTS_DIR", "XDG_PICTURES_DIR", u"Pictures"_s, u"Screenshots"_s);
        const auto saved = u"%1/%2.png"_s.arg(folder, name);
        makeDir(folder);
        if (!QFile::rename(path, saved))
            throw Failure(u"Cannot save the screenshot in %1"_s.arg(saved));
        notify({ u"Screenshot saved"_s, u"Saved to "_s + saved });
    }
}

} // namespace sadaf
