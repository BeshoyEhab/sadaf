#include <qjsonarray.h>
#include <qregularexpression.h>

#include <sys/socket.h>
#include <sys/un.h>
#include <unistd.h>

#include <algorithm>
#include <array>
#include <chrono>

#include "commands.hpp"
#include "io.hpp"

namespace sadaf {

using Qt::StringLiterals::operator""_s;

namespace {

struct Rule {
    QString name;
    QString match;
    QString width;
    QString height;
    QStringList actions;
};

QList<Rule> rules() {
    const auto own = config(u"resizer"_s)[u"rules"];
    if (!own.isArray())
        return { { u"(Bitwarden"_s, u"titleContains"_s, u"20%"_s, u"54%"_s, { u"float"_s, u"center"_s } },
            { u"^[Pp]icture(-| )in(-| )[Pp]icture$"_s, u"titleRegex"_s, {}, {}, { u"pip"_s } } };
    QList<Rule> answer;
    for (const auto& rule : own.toArray()) {
        QStringList actions;
        for (const auto& action : rule[u"actions"].toArray())
            actions << action.toString();
        answer << Rule{ rule[u"name"].toString(), rule[u"matchType"].toString(), rule[u"width"].toVariant().toString(),
            rule[u"height"].toVariant().toString(), actions };
    }
    return answer;
}

bool fits(const Rule& rule, const QString& title, const QString& initialTitle) {
    if (rule.match == u"initialTitle")
        return initialTitle == rule.name;
    if (rule.match == u"titleContains")
        return title.contains(rule.name);
    if (rule.match == u"titleExact")
        return title == rule.name;
    if (rule.match != u"titleRegex")
        return false;
    const QRegularExpression pattern(rule.name);
    if (!pattern.isValid())
        warn(u"\"%1\" is not a valid pattern"_s.arg(rule.name));
    return pattern.match(title).hasMatch();
}

QString resizeTo(const QString& width, const QString& height, const QString& address) {
    // Hyprland's Lua needs quotes around "20%"
    const auto value = [](const QString& size) {
        return size.contains(u'%') ? u'"' + size + u'"' : size;
    };
    return hypr::usesLua()
               ? uR"(dispatch hl.dsp.window.resize({x = %1, y = %2, exact = true, window = "address:%3"}))"_s.arg(
                     value(width), value(height), address)
               : u"dispatch resizewindowpixel exact %1 %2,address:%3"_s.arg(width, height, address);
}

void batch(const QStringList& commands) {
    hypr::ask(u"[[BATCH]]"_s + commands.join(u';'));
}

QJsonObject windowAt(const QString& address) {
    const auto windows = hypr::json(u"clients"_s).toArray();
    const auto window = std::ranges::find_if(windows, [&](const QJsonValue& one) {
        return one[u"address"].toString() == address;
    });
    return window == windows.end() ? QJsonObject() : window->toObject();
}

// Small, in the lower right corner
void pictureInPicture(const QJsonObject& window) {
    if (!window[u"floating"].toBool())
        return;
    const auto monitors = hypr::json(u"monitors"_s).toArray();
    const auto monitor = std::ranges::find_if(monitors, [&](const QJsonValue& one) {
        return one[u"id"] == window[u"monitor"];
    });
    const auto width = window[u"size"][0].toDouble();
    const auto height = window[u"size"][1].toDouble();
    if (monitor == monitors.end() || width < 1 || height < 1)
        return;

    const auto scale = std::max(0.1, (*monitor)[u"scale"].toDouble(1));
    const auto screenWidth = (*monitor)[u"width"].toDouble() / scale;
    const auto screenHeight = (*monitor)[u"height"].toDouble() / scale;
    const auto newWidth = std::max(200, static_cast<int>(width * screenHeight / 4 / height));
    const auto newHeight = std::max(150, static_cast<int>(screenHeight / 4));
    const auto margin = std::min(screenWidth, screenHeight) * 0.03;
    const auto x = static_cast<int>((*monitor)[u"x"].toDouble() + screenWidth - newWidth - margin);
    const auto y = static_cast<int>((*monitor)[u"y"].toDouble() + screenHeight - newHeight - margin);
    const auto address = window[u"address"].toString();
    batch({ resizeTo(QString::number(newWidth), QString::number(newHeight), address),
        (hypr::usesLua() ? uR"(dispatch hl.dsp.window.move({x = %1, y = %2, window = "address:%3"}))"_s
                         : u"dispatch movewindowpixel exact %1 %2,address:%3"_s)
            .arg(x)
            .arg(y)
            .arg(address) });
    info(u"Made \"%1\" small"_s.arg(window[u"title"].toString()));
}

void apply(const Rule& rule, const QJsonObject& window) {
    if (rule.actions.contains(u"pip"_s)) {
        pictureInPicture(window);
        return;
    }
    const bool lua = hypr::usesLua();
    const auto address = window[u"address"].toString();
    QStringList commands;
    if (rule.actions.contains(u"float"_s) && !window[u"floating"].toBool())
        commands << (lua ? uR"(dispatch hl.dsp.window.float({action = "toggle", window = "address:%1"}))"_s
                         : u"dispatch togglefloating address:%1"_s)
                        .arg(address);
    commands << resizeTo(rule.width, rule.height, address);
    if (rule.actions.contains(u"center"_s))
        commands << (lua ? u"dispatch hl.dsp.window.center()"_s : u"dispatch centerwindow"_s);
    batch(commands);
    info(u"Resized \"%1\" to %2 x %3"_s.arg(window[u"title"].toString(), rule.width, rule.height));
}

void watch() {
    const auto all = rules();
    const auto path = hypr::socketPath(u".socket2.sock"_s).toLocal8Bit();
    sockaddr_un address{};
    address.sun_family = AF_UNIX;
    qstrncpy(address.sun_path, path.constData(), sizeof(address.sun_path));
    const auto fd = socket(AF_UNIX, SOCK_STREAM | SOCK_CLOEXEC, 0);
    const auto done = qScopeGuard([fd] {
        close(fd);
    });
    if (fd < 0 || connect(fd, reinterpret_cast<const sockaddr*>(&address), sizeof(address)) != 0)
        throw Failure(u"Hyprland does not answer"_s);
    info(u"Watching for new windows with %1 rules"_s.arg(all.size()));

    using Clock = std::chrono::steady_clock;
    QHash<QString, Clock::time_point> lastTimes;
    QByteArray waiting;
    std::array<char, 4096> part{};
    for (ssize_t length = 0; (length = recv(fd, part.data(), part.size(), 0)) > 0;) {
        waiting.append(part.data(), length);
        for (qsizetype end = 0; (end = waiting.indexOf('\n')) >= 0; waiting.remove(0, end + 1)) {
            const auto line = QString::fromUtf8(waiting.first(end));
            if (!line.startsWith(u"windowtitle") && !line.startsWith(u"openwindow"))
                continue;
            // "openwindow>>5f3a,1,class,title"
            const auto id = line.section(u">>"_s, 1).section(u',', 0, 0).remove(u'>');
            try {
                const auto window = windowAt(u"0x"_s + id);
                const auto rule = std::ranges::find_if(all, [&](const Rule& one) {
                    return fits(one, window[u"title"].toString(), window[u"initialTitle"].toString());
                });
                // Resizing can change the title again
                if (window.isEmpty() || rule == all.cend() ||
                    (lastTimes.contains(id) && Clock::now() - lastTimes[id] < std::chrono::seconds(1)))
                    continue;
                lastTimes[id] = Clock::now();
                apply(*rule, window);
            } catch (const Failure& failure) {
                complain(failure.message);
            }
        }
    }
}

} // namespace

void resizer(const Arguments& arguments) {
    if (arguments.has(u"daemon"_s)) {
        watch();
        return;
    }

    const auto pattern = arguments.rest.value(0);
    const auto active = [] {
        const auto window = hypr::json(u"activewindow"_s).toObject();
        if (window[u"address"].toString().isEmpty())
            throw Failure(u"No window has the focus"_s);
        return window;
    };
    if (pattern == u"pip") {
        const auto window = active();
        if (!window[u"floating"].toBool())
            throw Failure(u"\"%1\" does not float, so it cannot be made small"_s.arg(window[u"title"].toString()));
        pictureInPicture(window);
        return;
    }
    if (arguments.rest.size() < 5)
        throw Failure(
            u"Give a pattern, how to match it, a width, a height and actions. See \"sadaf resizer --help\"."_s);

    const Rule rule{ pattern, arguments.rest[1], arguments.rest[2], arguments.rest[3], arguments.rest[4].split(u',') };
    if (pattern.toLower() == u"active") {
        apply(rule, active());
        return;
    }
    int count = 0;
    const auto windows = hypr::json(u"clients"_s).toArray();
    for (const auto& window : windows) {
        if (fits(rule, window[u"title"].toString(), window[u"initialTitle"].toString())) {
            apply(rule, window.toObject());
            ++count;
        }
    }
    if (count == 0)
        throw Failure(u"No window fits \"%1\""_s.arg(pattern));
}

} // namespace sadaf
