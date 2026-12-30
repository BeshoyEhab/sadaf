#include "io.hpp"

#include <qcryptographichash.h>
#include <qfile.h>
#include <qfileinfo.h>
#include <qjsonarray.h>
#include <qjsondocument.h>
#include <qprocess.h>
#include <qtemporaryfile.h>

#include <sys/socket.h>
#include <sys/stat.h>
#include <sys/un.h>
#include <unistd.h>

#include <cerrno>
#include <cstdio>
#include <cstring>

namespace sadaf {

using Qt::StringLiterals::operator""_s;

namespace {

void print(FILE* to, const QString& text) {
    const auto bytes = text.toUtf8();
    std::fwrite(bytes.constData(), 1, static_cast<std::size_t>(bytes.size()), to);
    std::fputc('\n', to);
    std::fflush(to);
}

void print(FILE* to, int colour, const QString& text) {
    print(to, u"\x1b[%1m:: %2\x1b[0m"_s.arg(colour).arg(text));
}

QString under(const char* variable, const QString& fallback, const QString& path) {
    const auto base =
        qEnvironmentVariableIsEmpty(variable) ? QDir::homePath() + u'/' + fallback : qEnvironmentVariable(variable);
    return path.isEmpty() ? base : base + u'/' + path;
}

void prepare(QProcess& process, const Run& what) {
    process.setProgram(what.command.first());
    process.setArguments(what.command.sliced(1));
    if (!what.input)
        process.setStandardInputFile(QProcess::nullDevice());
    if (what.quiet)
        process.setStandardErrorFile(QProcess::nullDevice());
    if (!what.variables.isEmpty()) {
        auto environment = QProcessEnvironment::systemEnvironment();
        for (const auto& [name, value] : what.variables.asKeyValueRange())
            environment.insert(name, value);
        process.setProcessEnvironment(environment);
    }
}

bool finish(QProcess& process, const Run& what) {
    process.start();
    if (!process.waitForStarted(-1))
        return false;
    if (what.input) {
        process.write(*what.input);
        process.closeWriteChannel();
    }
    process.waitForFinished(-1);
    return true;
}

} // namespace

void say(const QString& text) {
    print(stdout, text);
}

void info(const QString& text) {
    print(stdout, 0, text);
}

void log(const QString& text) {
    print(stdout, 2, text);
}

void warn(const QString& text) {
    print(stdout, 33, u"Warning: "_s + text);
}

void complain(const QString& text) {
    print(stderr, 31, u"Error: "_s + text);
}

QString configDir(const QString& path) {
    return under("XDG_CONFIG_HOME", u".config"_s, path);
}

QString dataDir(const QString& path) {
    return under("XDG_DATA_HOME", u".local/share"_s, path);
}

QString stateDir(const QString& path) {
    return under("XDG_STATE_HOME", u".local/state"_s, path.isEmpty() ? u"caelestia"_s : u"caelestia/"_s + path);
}

QString cacheDir(const QString& path) {
    return under("XDG_CACHE_HOME", u".cache"_s, path.isEmpty() ? u"caelestia"_s : u"caelestia/"_s + path);
}

QString shellDir(const QString& path) {
    // Set by scripts/sadaf
    static const auto k_dir = qEnvironmentVariable("SADAF_SHELL_DIR", configDir(u"quickshell/caelestia"_s));
    return k_dir + u'/' + path;
}

QString ownDir(const char* variable, const char* parentVariable, const QString& parent, const QString& name) {
    return qEnvironmentVariableIsEmpty(variable) ? under(parentVariable, parent, name) : qEnvironmentVariable(variable);
}

std::optional<QString> readFile(const QString& path) {
    QFile file(path);
    if (!file.open(QIODevice::ReadOnly))
        return std::nullopt;
    return QString::fromUtf8(file.readAll());
}

QString readData(const QString& name) {
    const auto path = shellDir(u"cli/data/"_s + name);
    auto content = readFile(path);
    if (!content)
        throw Failure(u"Cannot read %1"_s.arg(path));
    return *std::move(content);
}

void makeDir(const QString& path) {
    if (!QDir().mkpath(path))
        throw Failure(u"Cannot create %1"_s.arg(path));
}

void writeFile(const QString& path, const QByteArray& content) {
    const auto folder = QFileInfo(path).absolutePath();
    makeDir(folder);
    // Replaces a link instead of writing to where it leads
    QTemporaryFile file(folder + u"/.sadaf-XXXXXX"_s);
    if (!file.open() || file.write(content) != content.size() || !file.flush() || fsync(file.handle()) != 0)
        throw Failure(u"Cannot write %1: %2"_s.arg(path, file.errorString()));
    // A temporary file is private. Keep what the old file had, else what new files normally get.
    struct stat old{};
    const auto mask = umask(0);
    umask(mask);
    fchmod(file.handle(), stat(QFile::encodeName(path).constData(), &old) == 0 ? old.st_mode & 0777 : 0666 & ~mask);
    if (std::rename(QFile::encodeName(file.fileName()).constData(), QFile::encodeName(path).constData()) != 0)
        throw Failure(u"Cannot write %1: %2"_s.arg(path, QString::fromLocal8Bit(std::strerror(errno))));
    file.setAutoRemove(false);
}

void linkTo(const QString& link, const QString& target) {
    makeDir(QFileInfo(link).absolutePath());
    QFile::remove(link);
    if (!QFile::link(target, link))
        throw Failure(u"Cannot create the link %1"_s.arg(link));
}

QString hashOf(const QString& path) {
    QFile file(path);
    QCryptographicHash hash(QCryptographicHash::Sha256);
    if (!file.open(QIODevice::ReadOnly) || !hash.addData(&file))
        throw Failure(u"Cannot read %1"_s.arg(path));
    return QString::fromLatin1(hash.result().toHex());
}

QString compact(const QJsonObject& object) {
    return QString::fromUtf8(QJsonDocument(object).toJson(QJsonDocument::Compact));
}

QJsonObject config(const QString& section) {
    static const auto k_config = [] {
        const auto text = readFile(configDir(u"caelestia/cli.json"_s));
        if (!text)
            return QJsonObject();
        const auto document = QJsonDocument::fromJson(text->toUtf8());
        if (document.isNull())
            warn(u"cli.json is not valid JSON, so its settings are not used"_s);
        return document.object();
    }();
    return k_config[section].toObject();
}

int run(const Run& what) {
    QProcess process;
    process.setProcessChannelMode(QProcess::ForwardedChannels);
    prepare(process, what);
    if (!finish(process, what) || process.exitStatus() != QProcess::NormalExit)
        return -1;
    return process.exitCode();
}

QByteArray output(const Run& what) {
    QProcess process;
    process.setProcessChannelMode(QProcess::ForwardedErrorChannel);
    prepare(process, what);
    if (!finish(process, what))
        throw Failure(u"Cannot start %1"_s.arg(what.command.first()));
    if (process.exitStatus() != QProcess::NormalExit || process.exitCode() != 0)
        throw Failure(u"%1 failed"_s.arg(what.command.first()));
    return process.readAllStandardOutput();
}

void start(const QStringList& command, const std::optional<QByteArray>& input) {
    QProcess process;
    process.setProgram(command.first());
    process.setArguments(command.sliced(1));
    process.setStandardOutputFile(QProcess::nullDevice());
    process.setStandardErrorFile(QProcess::nullDevice());
    process.setStandardInputFile(QProcess::nullDevice());
    process.setWorkingDirectory(u"/"_s);

    QTemporaryFile file;
    if (input && file.open()) { // Open files stay readable after they are deleted
        file.write(*input);
        file.flush();
        process.setStandardInputFile(file.fileName());
    }
    if (!process.startDetached())
        throw Failure(u"Cannot start %1"_s.arg(command.first()));
}

QString notify(const QStringList& arguments) {
    try {
        return QString::fromUtf8(
            output({ .command = QStringList{ u"notify-send"_s, u"-a"_s, u"Sadaf"_s } + arguments }))
            .trimmed();
    } catch (const Failure&) { // Nobody shows notifications
        return {};
    }
}

void closeNotification(const QString& id) {
    if (id.isEmpty())
        return;
    run({ .command = { u"dbus-send"_s, u"--session"_s, u"--dest=org.freedesktop.Notifications"_s,
              u"--type=method_call"_s, u"/org/freedesktop/Notifications"_s,
              u"org.freedesktop.Notifications.CloseNotification"_s, u"uint32:"_s + id },
        .quiet = true });
}

namespace hypr {

QString socketPath(const QString& name) {
    return u"%1/hypr/%2/%3"_s.arg(
        qEnvironmentVariable("XDG_RUNTIME_DIR"), qEnvironmentVariable("HYPRLAND_INSTANCE_SIGNATURE"), name);
}

QByteArray ask(const QString& message) {
    const auto path = QFile::encodeName(socketPath(u".socket.sock"_s));
    sockaddr_un address{};
    address.sun_family = AF_UNIX;
    qstrncpy(address.sun_path, path.constData(), sizeof(address.sun_path));

    const auto fd = socket(AF_UNIX, SOCK_STREAM | SOCK_CLOEXEC, 0);
    const auto done = qScopeGuard([fd] {
        close(fd);
    });
    const auto bytes = message.toUtf8();
    if (fd < 0 || connect(fd, reinterpret_cast<const sockaddr*>(&address), sizeof(address)) != 0 ||
        send(fd, bytes.constData(), static_cast<std::size_t>(bytes.size()), MSG_NOSIGNAL) != bytes.size())
        throw Failure(u"Hyprland does not answer"_s);

    QByteArray answer;
    std::array<char, 8192> part{};
    for (ssize_t length = 0; (length = recv(fd, part.data(), part.size(), 0)) > 0;)
        answer.append(part.data(), length);
    return answer;
}

QJsonValue json(const QString& message) {
    const auto document = QJsonDocument::fromJson(ask(u"j/"_s + message));
    return document.isArray() ? QJsonValue(document.array()) : QJsonValue(document.object());
}

bool usesLua() {
    static const bool k_lua = [] {
        try {
            return json(u"status"_s)[u"configProvider"].toString() == u"lua";
        } catch (const Failure&) {
            return false;
        }
    }();
    return k_lua;
}

void toggleSpecial(const QString& workspace) {
    ask(usesLua() ? uR"(dispatch hl.dsp.workspace.toggle_special("%1"))"_s.arg(workspace)
                  : u"dispatch togglespecialworkspace %1"_s.arg(workspace));
}

void moveTo(const QString& workspace, const QString& address) {
    ask(usesLua() ? uR"(dispatch hl.dsp.window.move({window = "address:%1", workspace = "%2", follow = false}))"_s.arg(
                        address, workspace)
                  : u"dispatch movetoworkspacesilent %2,address:%1"_s.arg(address, workspace));
}

void execute(const QString& command) {
    auto quoted = command;
    quoted.replace(u'\\', u"\\\\"_s).replace(u'"', u"\\\""_s);
    ask(usesLua() ? uR"(dispatch hl.dsp.exec_cmd("%1"))"_s.arg(quoted) : u"dispatch exec "_s + command);
}

QJsonObject focusedMonitor() {
    const auto monitors = json(u"monitors"_s).toArray();
    for (const auto& monitor : monitors) {
        if (monitor[u"focused"].toBool())
            return monitor.toObject();
    }
    throw Failure(u"No monitor has the focus"_s);
}

} // namespace hypr

} // namespace sadaf
