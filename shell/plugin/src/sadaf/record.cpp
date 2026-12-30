#include <qdatetime.h>
#include <qfile.h>
#include <qfileinfo.h>
#include <qjsonarray.h>
#include <qprocess.h>
#include <qrect.h>
#include <qregularexpression.h>
#include <qthread.h>
#include <qurl.h>

#include <cmath>

#include "commands.hpp"
#include "io.hpp"

namespace sadaf {

using Qt::StringLiterals::operator""_s;

namespace {

const auto k_recorder = u"gpu-screen-recorder"_s;

// Waits for a click on the notification, long after this command has ended
const auto k_savedNotification = uR"(
path=$1
uri=$2
folder=$3
action=$(notify-send -a Sadaf --action=watch=Watch --action=open=Open --action=delete=Delete \
    "Recording stopped" "Recording saved in $path") || exit 0
case "$action" in
    watch) exec xdg-open "$path" ;;
    open)
        dbus-send --session --dest=org.freedesktop.FileManager1 --type=method_call \
            /org/freedesktop/FileManager1 org.freedesktop.FileManager1.ShowItems \
            "array:string:$uri" "string:" || exec xdg-open "$folder"
        ;;
    delete) rm -f -- "$path" ;;
esac
)"_s;

QString recordingFile() {
    return stateDir(u"record/recording.mp4"_s);
}

QString notificationFile() {
    return stateDir(u"record/notifid.txt"_s);
}

bool isRecording() {
    return run({ .command = { u"sh"_s, u"-c"_s, u"exec pidof \"$1\" >/dev/null"_s, u"sh"_s, k_recorder } }) == 0;
}

QStringList source(const Arguments& arguments) {
    const auto rateOf = [](const QJsonValue& monitor) {
        return static_cast<int>(std::nearbyint(monitor[u"refreshRate"].toDouble()));
    };
    if (!arguments.has(u"region"_s)) {
        const auto monitor = hypr::focusedMonitor();
        return { monitor[u"name"].toString(), u"-f"_s, QString::number(rateOf(monitor)) };
    }

    auto region = arguments[u"region"_s].trimmed();
    if (region.isEmpty() || region == u"slurp")
        region = QString::fromUtf8(output({ .command = { u"slurp"_s, u"-f"_s, u"%wx%h+%x+%y"_s } })).trimmed();
    static const QRegularExpression k_region(uR"(^(\d+)x(\d+)\+(-?\d+)\+(-?\d+)$)"_s);
    const auto match = k_region.match(region);
    if (!match.hasMatch())
        throw Failure(u"\"%1\" is not an area like 640x480+10+20"_s.arg(region));
    const QRect area(
        match.captured(3).toInt(), match.captured(4).toInt(), match.captured(1).toInt(), match.captured(2).toInt());

    int rate = 0;
    const auto monitors = hypr::json(u"monitors"_s).toArray();
    for (const auto& monitor : monitors) {
        const QRect screen(
            monitor[u"x"].toInt(), monitor[u"y"].toInt(), monitor[u"width"].toInt(), monitor[u"height"].toInt());
        if (screen.intersects(area))
            rate = std::max(rate, rateOf(monitor));
    }
    return { u"region"_s, u"-region"_s, region, u"-f"_s, QString::number(rate) };
}

void begin(const Arguments& arguments) {
    auto command = QStringList{ u"-w"_s } + source(arguments);
    if (arguments.has(u"sound"_s))
        command << u"-a"_s << u"default_output"_s;
    const auto extra = config(u"record"_s)[u"extraArgs"].toArray();
    for (const auto& argument : extra)
        command << argument.toString();
    command << u"-o"_s << recordingFile();
    makeDir(QFileInfo(recordingFile()).absolutePath());

    // The recorder runs on when this command ends. Deleting the object would stop it.
    auto* const recorder = new QProcess; // NOLINT(cppcoreguidelines-owning-memory)
    recorder->setStandardInputFile(QProcess::nullDevice());
    recorder->setStandardOutputFile(QProcess::nullDevice());
    recorder->setStandardErrorFile(QProcess::nullDevice());
    recorder->setUnixProcessParameters(QProcess::UnixProcessFlag::CreateNewSession);
    recorder->start(k_recorder, command);
    if (!recorder->waitForStarted()) {
        notify({ u"Recording failed"_s, u"%1 is not installed"_s.arg(k_recorder) });
        throw Failure(u"Cannot start %1"_s.arg(k_recorder));
    }

    const auto notification = notify({ u"-p"_s, u"Recording started"_s, u"Recording..."_s });
    writeFile(notificationFile(), notification.toUtf8());
    if (recorder->waitForFinished(1000) && recorder->exitCode() != 0) {
        closeNotification(notification);
        notify({ u"Recording failed"_s,
            u"`%1 %2` ended with code %3"_s.arg(k_recorder, command.join(u' ')).arg(recorder->exitCode()) });
    }
}

void end(const Arguments& arguments) {
    run({ .command = { u"pkill"_s, u"-f"_s, k_recorder } });
    while (isRecording()) // Until the file is complete
        QThread::msleep(100);

    const auto folder = ownDir("CAELESTIA_RECORDINGS_DIR", "XDG_VIDEOS_DIR", u"Videos"_s, u"Recordings"_s);
    makeDir(folder);
    const auto path = QDir(folder).absoluteFilePath(
        u"recording_%1.mp4"_s.arg(QDateTime::currentDateTime().toString(u"yyyyMMdd_HH-mm-ss"_s)));
    if (QFile recording(recordingFile()); !recording.rename(path)) // Copies when it is another disk
        throw Failure(u"Cannot save the recording in %1: %2"_s.arg(path, recording.errorString()));
    closeNotification(readFile(notificationFile()).value_or(QString()).trimmed());

    const auto saved = QFileInfo(path).canonicalFilePath();
    const auto uri = QString::fromLatin1(QUrl::fromLocalFile(saved).toEncoded());
    if (arguments.has(u"clipboard"_s))
        start({ u"wl-copy"_s, u"--type"_s, u"text/uri-list"_s }, uri.toUtf8() + '\n');
    start({ u"sh"_s, u"-c"_s, k_savedNotification, u"sh"_s, saved, uri, QFileInfo(saved).path() });
}

} // namespace

void record(const Arguments& arguments) {
    if (arguments.has(u"pause"_s))
        run({ .command = { u"pkill"_s, u"-USR2"_s, u"-f"_s, k_recorder } });
    else if (isRecording())
        end(arguments);
    else
        begin(arguments);
}

} // namespace sadaf
