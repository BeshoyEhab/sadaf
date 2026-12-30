#include <qdeadlinetimer.h>
#include <qjsonarray.h>
#include <qjsondocument.h>
#include <qprocess.h>
#include <qthread.h>

#include <csignal>

#include "commands.hpp"
#include "io.hpp"

namespace sadaf {

using Qt::StringLiterals::operator""_s;

namespace {

QStringList quickshell(const QStringList& arguments) {
    return QStringList{ u"qs"_s, u"-c"_s, u"caelestia"_s } + arguments;
}

// Without a harmless message that comes all the time
void printLog(const QByteArray& line) {
    if (!line.contains("Cannot open: file://" + cacheDir(u"imagecache/"_s).toUtf8()))
        say(QString::fromUtf8(line));
}

QList<pid_t> running() {
    const auto text = output({ .command = quickshell({ u"list"_s, u"-j"_s }) }).trimmed();
    if (text.startsWith("No running instances"))
        return {};
    const auto document = QJsonDocument::fromJson(text);
    if (!document.isArray())
        throw Failure(u"Cannot read the list of running shells: %1"_s.arg(QString::fromUtf8(text)));
    QList<pid_t> pids;
    const auto instances = document.array();
    for (const auto& instance : instances)
        pids << instance[u"pid"].toInt();
    return pids;
}

bool waitUntilGone(int milliseconds) {
    for (const QDeadlineTimer timer(milliseconds); !timer.hasExpired(); QThread::msleep(100)) {
        if (running().isEmpty())
            return true;
    }
    return false;
}

void stop() {
    const auto pids = running();
    if (pids.isEmpty())
        return;
    // Without a number, only one of them would end
    for (const auto pid : pids)
        run({ .command = quickshell({ u"kill"_s, u"--pid"_s, QString::number(pid) }) });
    if (waitUntilGone(5000))
        return;
    warn(u"The shell does not end by itself, so it is stopped now"_s);
    for (const auto pid : running())
        kill(pid, SIGKILL);
    if (!waitUntilGone(2000))
        throw Failure(u"A shell is still running"_s);
}

void startHere(const QString& rules) {
    auto arguments = quickshell({ u"-n"_s });
    if (!rules.isEmpty())
        arguments << u"--log-rules"_s << rules;
    QProcess process;
    process.setProcessChannelMode(QProcess::ForwardedErrorChannel);
    process.setInputChannelMode(QProcess::ForwardedInputChannel);
    process.start(arguments.first(), arguments.sliced(1));
    if (!process.waitForStarted())
        throw Failure(u"Cannot start Quickshell"_s);
    while (process.waitForReadyRead(-1)) {
        while (process.canReadLine())
            printLog(process.readLine().chopped(1));
    }
}

} // namespace

void shell(const Arguments& arguments) {
    // Undoes an update when the shell does not start any more
    const auto starter = shellDir(u"scripts/start_shell.sh"_s);
    const auto rules = arguments[u"log-rules"_s];

    if (arguments.has(u"show"_s)) {
        run({ .command = quickshell({ u"ipc"_s, u"show"_s }) });
    } else if (arguments.has(u"log"_s)) {
        const auto lines = output({ .command = quickshell(rules.isEmpty() ? QStringList{ u"log"_s }
                                                                          : QStringList{ u"log"_s, u"-r"_s, rules }) })
                               .split('\n');
        for (const auto& line : lines)
            printLog(line);
    } else if (arguments.has(u"kill"_s)) {
        stop();
    } else if (arguments.has(u"restart"_s)) {
        run({ .command = { starter, u"--restart"_s } });
    } else if (!arguments.rest.isEmpty()) {
        if (run({ .command = quickshell(QStringList{ u"ipc"_s, u"call"_s } + arguments.rest) }) != 0)
            throw Failure(u"The shell did not understand the message"_s);
    } else if (arguments.has(u"daemon"_s)) {
        run({ .command = { starter } });
    } else {
        startHere(rules);
    }
}

} // namespace sadaf
