#include "theme.hpp"

#include <qcolor.h>
#include <qfile.h>
#include <qfileinfo.h>
#include <qjsonarray.h>
#include <qregularexpression.h>
#include <qstandardpaths.h>
#include <qtemporarydir.h>
#include <qthread.h>

#include <fcntl.h>
#include <sys/file.h>
#include <unistd.h>

#include <algorithm>
#include <cmath>

#include "io.hpp"
#include "scheme.hpp"

namespace sadaf {

using Qt::StringLiterals::operator""_s;

namespace {

const auto k_gtkImport = u"@import \"caelestia.css\";"_s;

// Fills in "{{ $primary }}"
QString fill(const QString& text, const Colours& colours, const QString& before = {}) {
    static const QRegularExpression k_field(uR"(\{\{ \$(\w+) \}\})"_s);
    QString answer;
    qsizetype last = 0;
    for (auto it = k_field.globalMatch(text); it.hasNext();) {
        const auto match = it.next();
        const auto colour = colours.constFind(match.captured(1));
        if (colour == colours.cend())
            continue;
        answer += QStringView(text).sliced(last, match.capturedStart() - last);
        answer += before + *colour;
        last = match.capturedEnd();
    }
    return answer + QStringView(text).sliced(last);
}

std::optional<QString> written(const QString& hex, const QString& form) {
    const auto colour = QColor::fromString(u"#"_s + hex.first(6));
    const auto alpha = hex.size() >= 8 ? hex.sliced(6, 2) : u"ff"_s;
    const auto r = colour.red();
    const auto g = colour.green();
    const auto b = colour.blue();
    if (form == u"hex")
        return hex.first(6);
    if (form == u"hexalpha")
        return hex.first(6) + alpha;
    if (form == u"rgb")
        return u"rgb(%1,%2,%3)"_s.arg(r).arg(g).arg(b);
    if (form == u"rgbalpha")
        return u"rgba(%1,%2,%3,%4)"_s.arg(r).arg(g).arg(b).arg(alpha.toInt(nullptr, 16));
    if (form == u"red")
        return QString::number(r);
    if (form == u"green")
        return QString::number(g);
    if (form == u"blue")
        return QString::number(b);

    const auto high = std::max({ r, g, b }) / 255.0;
    const auto low = std::min({ r, g, b }) / 255.0;
    const auto range = high - low;
    double angle = 0;
    if (range > 0) {
        if (r >= g && r >= b)
            angle = (g - b) / 255.0 / range + (g < b ? 6 : 0);
        else if (g >= b)
            angle = (b - r) / 255.0 / range + 2;
        else
            angle = (r - g) / 255.0 / range + 4;
    }
    const auto hue = static_cast<int>(std::nearbyint(angle * 60));
    const auto lightness = static_cast<int>(std::nearbyint((high + low) * 50));
    const auto saturation =
        range > 0 ? static_cast<int>(std::nearbyint(range / (1 - std::abs(high + low - 1)) * 100)) : 0;
    if (form == u"hsl")
        return u"hsl(%1,%2%,%3%)"_s.arg(hue).arg(saturation).arg(lightness);
    if (form == u"hue")
        return QString::number(hue);
    if (form == u"saturation")
        return QString::number(saturation);
    if (form == u"lightness")
        return QString::number(lightness);
    return std::nullopt;
}

// Fills in "{{ primary.rgb }}" and "{{ mode }}"
QString fillForms(const QString& text, const Colours& colours, const QString& mode) {
    static const QRegularExpression k_field(uR"(\{\{((?:(?!\{\{|\}\}).)*)\}\})"_s);
    QString answer;
    qsizetype last = 0;
    for (auto it = k_field.globalMatch(text); it.hasNext();) {
        const auto match = it.next();
        const auto field = match.captured(1).trimmed();
        const auto colour = colours.constFind(field.section(u'.', 0, 0).trimmed());
        std::optional<QString> value;
        if (field == u"mode")
            value = mode;
        else if (field.count(u'.') == 1 && colour != colours.cend())
            value = written(*colour, field.section(u'.', 1));
        answer += QStringView(text).sliced(last, match.capturedStart() - last);
        answer += value.value_or(match.captured());
        last = match.capturedEnd();
    }
    return answer + QStringView(text).sliced(last);
}

QStringList linesOf(const QString& text) {
    auto lines = text.split(u'\n');
    if (lines.last().isEmpty())
        lines.removeLast();
    return lines;
}

QString nameIn(const QString& line) {
    const auto name = line.section(u'=', 0, 0).trimmed();
    return line.contains(u'=') && !name.startsWith(u'#') && !name.startsWith(u';') ? name : QString();
}

QStringList::const_iterator headingIn(const QStringList& lines, const QString& section) {
    return std::ranges::find_if(lines, [&section](const QString& line) {
        return line.trimmed() == section;
    });
}

// Takes the values of one section from `ours` and leaves the user's other settings alone
QString mergeSection(const QString& current, const QString& ours, const QString& section) {
    struct Parts {
        QStringList before;
        QStringList body;
        QStringList after;
    };

    const auto split = [&section](const QString& text) -> Parts {
        const auto lines = linesOf(text);
        const auto start = headingIn(lines, section);
        if (start == lines.cend())
            return { .before = lines, .body = {}, .after = {} };
        const auto end = std::find_if(start + 1, lines.cend(), [](const QString& line) {
            return line.trimmed().startsWith(u'[');
        });
        return { .before = { lines.cbegin(), start + 1 }, .body = { start + 1, end }, .after = { end, lines.cend() } };
    };

    auto [before, body, after] = split(current);
    auto values = split(ours).body;
    values.removeIf([](const QString& line) {
        return nameIn(line).isEmpty();
    });
    if (headingIn(before, section) == before.cend())
        before << QString() << section;

    for (auto& line : body) {
        const auto name = nameIn(line);
        const auto value = std::ranges::find(values, name, nameIn);
        if (!name.isEmpty() && value != values.end()) {
            line = *value;
            values.erase(value);
        }
    }
    auto end = body.size();
    while (end > 0 && body[end - 1].trimmed().isEmpty())
        --end;
    const auto merged = before + body.first(end) + values + body.sliced(end) + after;
    return merged.join(u'\n') + u'\n';
}

QString papirusColour(const QString& hex) {
    const auto colour = QColor::fromString(u"#"_s + hex);
    const auto r = colour.red();
    const auto g = colour.green();
    const auto b = colour.blue();
    const auto bright = std::max({ r, g, b });
    const auto saturation = bright == 0 ? 0 : (bright - std::min({ r, g, b })) * 100 / bright;
    if (saturation < 20)
        return bright < 85 ? u"black"_s : bright < 170 ? u"grey"_s : u"white"_s;
    const bool pale = saturation < 60 && bright > 180;

    if (b > r && b > g) {
        const auto red = r * 100 / b;
        const auto green = g * 100 / b;
        if (red > 70 && green > 70 && std::abs(r - g) < 15)
            return u"blue"_s;
        return red > 60 && r > g ? u"violet"_s : green > 60 && g > r ? u"cyan"_s : u"blue"_s;
    }
    if (r > g && r > b) {
        if (g > b + 30) {
            const bool brown = g * 100 / r > 70 && bright < (pale ? 220 : 180);
            return (pale ? u"pale"_s : QString()) + (brown ? u"brown"_s : u"orange"_s);
        }
        return pale || b > g + 20 ? u"pink"_s : u"red"_s;
    }
    if (g > r && g > b)
        return r > b + 30 ? u"yellow"_s : u"green"_s;
    return u"grey"_s;
}

class Theme {
public:
    explicit Theme(const Scheme& scheme)
        : m_scheme(scheme)
        , m_colours(scheme.colours)
        , m_mode(scheme.look.mode)
        , m_config(config(u"theme"_s)) {
        const auto own = m_config[u"iconTheme"_s + capitalMode()].toString();
        m_icons = own.isEmpty() ? m_config[u"iconTheme"].toString() : own;
    }

    void apply() {
        struct Target {
            const char16_t* name;
            void (Theme::*write)() const;
        };

        // The settings are called enableTerm, enableHypr, ...
        static constexpr std::array k_targets{ Target{ u"Term", &Theme::terminals },
            Target{ u"Hypr", &Theme::hyprland }, Target{ u"Discord", &Theme::discord },
            Target{ u"Spicetify", &Theme::spicetify }, Target{ u"Pandora", &Theme::pandora },
            Target{ u"Fuzzel", &Theme::fuzzel }, Target{ u"Btop", &Theme::btop }, Target{ u"Nvtop", &Theme::nvtop },
            Target{ u"Htop", &Theme::htop }, Target{ u"Gtk", &Theme::gtk }, Target{ u"Qt", &Theme::qt },
            Target{ u"Warp", &Theme::warp }, Target{ u"Chromium", &Theme::chromium }, Target{ u"Zed", &Theme::zed },
            Target{ u"Cava", &Theme::cava }, Target{ u"", &Theme::ownTemplates } };

        for (const auto& target : k_targets) {
            const auto name = QString::fromUtf16(target.name);
            if (!name.isEmpty() && !m_config[u"enable"_s + name].toBool(true))
                continue;
            try {
                (this->*target.write)();
            } catch (const Failure& failure) { // The others still get their colours
                complain(u"%1 keeps its old colours: %2"_s.arg(
                    name.isEmpty() ? u"One of your templates"_s : name, failure.message));
            }
        }

        if (const auto hook = m_config[u"postHook"].toString(); !hook.isEmpty())
            run({ .command = { u"sh"_s, u"-c"_s, hook }, .quiet = true, .variables = m_scheme.variables() });
    }

private:
    [[nodiscard]] QString capitalMode() const { return m_mode == u"light" ? u"Light"_s : u"Dark"_s; }

    [[nodiscard]] QString filled(const QString& name, const QString& before = u"#"_s) const {
        return fill(readData(u"templates/"_s + name), m_colours, before);
    }

    static void write(const QString& path, const QString& content) { writeFile(path, content.toUtf8()); }

    // For a config file that also holds the user's own settings
    static void writeSection(const QString& path, const QString& ours, const QString& section) {
        const auto current = readFile(path);
        write(path, current ? mergeSection(*current, ours, section) : ours);
    }

    void terminals() const {
        QString sequences;
        const auto add = [&](const QString& code, const QString& name) {
            const auto c = m_colours[name];
            sequences += u"\x1b]%1;rgb:%2/%3/%4\x1b\\"_s.arg(code, c.sliced(0, 2), c.sliced(2, 2), c.sliced(4, 2));
        };
        add(u"10"_s, u"onSurface"_s); // Text
        add(u"11"_s, u"surface"_s);   // Background
        add(u"12"_s, u"secondary"_s); // Cursor
        add(u"17"_s, u"secondary"_s); // Selection
        for (int i = 0; i < 16; ++i)
            add(u"4;%1"_s.arg(i), u"term%1"_s.arg(i));
        add(u"4;16"_s, u"primary"_s);
        add(u"4;17"_s, u"secondary"_s);
        add(u"4;18"_s, u"tertiary"_s);
        write(stateDir(u"sequences.txt"_s), sequences);

        const auto bytes = sequences.toUtf8();
        const auto terminals = QDir(u"/dev/pts"_s).entryList(QDir::System | QDir::Files);
        for (const auto& terminal : terminals) {
            if (!terminal.at(0).isDigit())
                continue;
            // Never waits for a terminal that is busy or belongs to someone else
            const auto fd = open(
                QFile::encodeName(u"/dev/pts/"_s + terminal).constData(), O_WRONLY | O_NONBLOCK | O_NOCTTY | O_CLOEXEC);
            if (fd < 0)
                continue;
            [[maybe_unused]] const auto length = ::write(fd, bytes.constData(), static_cast<std::size_t>(bytes.size()));
            close(fd);
        }
    }

    void hyprland() const {
        const bool lua = hypr::usesLua();
        QString content = lua ? u"return {\n"_s : QString();
        for (const auto& [name, colour] : m_colours.asKeyValueRange())
            content += lua ? u"  %1 = \"%2\",\n"_s.arg(name, colour) : u"$%1 = %2\n"_s.arg(name, colour);
        write(configDir(lua ? u"hypr/scheme/current.lua"_s : u"hypr/scheme/current.conf"_s),
            lua ? content + u'}' : content);
    }

    void discord() const {
        const QTemporaryDir folder;
        QString colours;
        for (const auto& [name, colour] : m_colours.asKeyValueRange())
            colours += u"$%1: #%2;\n"_s.arg(name, colour);
        write(folder.filePath(u"_colours.scss"_s), colours);
        const auto css = output(
            { .command = { u"sass"_s, u"-I"_s, folder.path(), shellDir(u"cli/data/templates/discord.scss"_s) } });
        for (const auto& client :
            { u"Equicord"_s, u"Vencord"_s, u"BetterDiscord"_s, u"equibop"_s, u"vesktop"_s, u"legcord"_s })
            writeFile(configDir(client + u"/themes/caelestia.theme.css"_s), css);
    }

    void spicetify() const {
        write(configDir(u"spicetify/Themes/caelestia/color.ini"_s), filled(u"spicetify-%1.ini"_s.arg(m_mode), {}));
    }

    void pandora() const {
        write(dataDir(u"PandoraLauncher/themes/caelestia.json"_s),
            filled(u"pandora.json"_s).replace(u"{{ $mode }}"_s, m_mode));
    }

    void fuzzel() const { writeSection(configDir(u"fuzzel/fuzzel.ini"_s), filled(u"fuzzel.ini"_s, {}), u"[colors]"_s); }

    void btop() const {
        write(configDir(u"btop/themes/caelestia.theme"_s), filled(u"btop.theme"_s));
        run({ .command = { u"killall"_s, u"-USR2"_s, u"btop"_s }, .quiet = true });
    }

    void nvtop() const { write(configDir(u"nvtop/nvtop.colors"_s), filled(u"nvtop.colors"_s)); }

    void htop() const {
        // htop only has its own colour schemes, so existing settings are left alone
        const auto path = configDir(u"htop/htoprc"_s);
        if (!QFileInfo::exists(path))
            write(path, filled(u"htop.theme"_s));
    }

    // gtk.css belongs to the user and loads our colours
    static void importInto(const QString& path) {
        const auto lines = linesOf(readFile(path).value_or(QString()));

        // Earlier versions wrote the colours into this file, where they would win
        QStringList ours;
        for (const auto& line : linesOf(readData(u"templates/gtk.css"_s))) {
            if (!line.isEmpty())
                ours << QRegularExpression::escape(line).replace(
                    QRegularExpression(uR"(\\\{\\\{.*?\\\}\\\})"_s), u"#[0-9a-fA-F]{6}"_s);
        }
        const QRegularExpression pattern(u"^(?:%1)$"_s.arg(ours.join(u'|')));
        QStringList kept{ k_gtkImport };
        for (const auto& line : lines) {
            if (line != k_gtkImport && !pattern.match(line).hasMatch())
                kept << line;
        }
        while (kept.last().trimmed().isEmpty())
            kept.removeLast();
        if (kept != lines)
            write(path, kept.join(u'\n') + u'\n');
    }

    void gtk() const {
        for (const auto& version : { u"gtk-3.0"_s, u"gtk-4.0"_s }) {
            write(configDir(version + u"/caelestia.css"_s), filled(u"gtk.css"_s));
            importInto(configDir(version + u"/gtk.css"_s));
            write(configDir(version + u"/thunar.css"_s), filled(u"thunar.css"_s));
        }

        const auto set = [](const QString& key, const QString& value) {
            run({ .command = {
                      u"dconf"_s, u"write"_s, u"/org/gnome/desktop/interface/"_s + key, u"'%1'"_s.arg(value) } });
        };
        set(u"gtk-theme"_s, m_mode == u"light" ? u"adw-gtk3"_s : u"adw-gtk3-dark"_s);
        set(u"color-scheme"_s, u"prefer-"_s + m_mode);
        set(u"icon-theme"_s, m_icons.isEmpty() ? u"Papirus-"_s + capitalMode() : m_icons);

        const QStringList papirus{ u"/usr/share/icons/Papirus"_s, u"/usr/share/icons/Papirus-Dark"_s,
            QDir::homePath() + u"/.local/share/icons/Papirus"_s, QDir::homePath() + u"/.icons/Papirus"_s };
        if (!QStandardPaths::findExecutable(u"papirus-folders"_s).isEmpty() &&
            std::ranges::any_of(papirus, [](const QString& path) {
                return QFileInfo::exists(path);
            }))
            start(
                { u"sudo"_s, u"-n"_s, u"papirus-folders"_s, u"-C"_s, papirusColour(m_colours[u"primary"_s]), u"-u"_s });
    }

    void qt() const {
        write(configDir(u"qtengine/caelestia.colors"_s), filled(u"qt%1.colors"_s.arg(m_mode)));
        auto content = readData(u"templates/qtengine.json"_s).replace(u"{{ $mode }}"_s, capitalMode());
        if (!m_icons.isEmpty())
            content.replace(
                u"\"iconTheme\": \"Papirus-%1\""_s.arg(capitalMode()), u"\"iconTheme\": \"%1\""_s.arg(m_icons));
        write(configDir(u"qtengine/config.json"_s), content);
    }

    void warp() const {
        write(dataDir(u"warp-terminal/themes/caelestia.yaml"_s),
            filled(u"warp.yaml"_s).replace(u"{{ $warp_mode }}"_s, m_mode == u"dark" ? u"darker"_s : u"lighter"_s));
    }

    void chromium() const {
        const QList<std::pair<QString, QString>> browsers{ { u"chromium"_s, u"/etc/chromium/policies/managed"_s },
            { u"brave"_s, u"/etc/brave/policies/managed"_s },
            { u"google-chrome-stable"_s, u"/etc/opt/chrome/policies/managed"_s } };
        const auto policy = compact(
            { { u"BrowserThemeColor"_s, u"#"_s + m_colours[u"surface"_s] }, { u"BrowserColorScheme"_s, u"device"_s } });
        for (const auto& [browser, folder] : browsers) {
            if (QStandardPaths::findExecutable(browser).isEmpty())
                continue;
            if (!QFileInfo(folder).isDir())
                run({ .command = { u"sudo"_s, u"-n"_s, u"mkdir"_s, u"-p"_s, folder }, .quiet = true });
            if (!QFileInfo(folder).isDir()) {
                say(u"Unable to create %1 directory"_s.arg(folder));
                continue;
            }
            const auto silent = u"exec \"$@\" >/dev/null 2>&1"_s;
            run({ .command = { u"sh"_s, u"-c"_s, silent, u"sh"_s, u"sudo"_s, u"-n"_s, u"tee"_s,
                      folder + u"/caelestia.json"_s },
                .input = policy.toUtf8() });
            run({ .command = { u"sh"_s, u"-c"_s, silent, u"sh"_s, browser, u"--refresh-platform-policy"_s,
                      u"--no-startup-window"_s } });
        }
    }

    void zed() const {
        // Zed does not notice changes behind a link; writing replaces it
        write(
            configDir(u"zed/themes/caelestia.json"_s), fillForms(readData(u"templates/zed.json"_s), m_colours, m_mode));
    }

    void cava() const {
        writeSection(configDir(u"cava/config"_s), filled(u"cava.conf"_s), u"[color]"_s);
        run({ .command = { u"killall"_s, u"-USR2"_s, u"cava"_s }, .quiet = true });
    }

    void ownTemplates() const {
        const QDir folder(configDir(u"caelestia/templates"_s));
        const auto files = folder.entryList(QDir::Files | QDir::Hidden);
        for (const auto& file : files)
            write(stateDir(u"theme/"_s + file),
                fillForms(readFile(folder.filePath(file)).value_or(QString()), m_colours, m_mode));
    }

    const Scheme& m_scheme;
    const Colours& m_colours;
    QString m_mode;
    QJsonObject m_config;
    QString m_icons;
};

} // namespace

void applyColours() {
    // One change after the other. The lock file stays: deleting it would let two in at once.
    makeDir(stateDir());
    const auto lock =
        open(QFile::encodeName(stateDir(u"theme.lock"_s)).constData(), O_WRONLY | O_CREAT | O_CLOEXEC, 0644);
    const auto done = qScopeGuard([lock] {
        close(lock);
    });
    for (int tries = 0; flock(lock, LOCK_EX | LOCK_NB) != 0; ++tries) {
        if (tries > 400)
            throw Failure(u"Another colour change does not finish"_s);
        QThread::msleep(50);
    }

    // Another change may have come in while waiting: the newest one counts
    const auto scheme = Scheme::current();
    Theme(scheme).apply();
}

} // namespace sadaf
