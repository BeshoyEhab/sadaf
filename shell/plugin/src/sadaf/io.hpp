#pragma once

#include <qbytearray.h>
#include <qdir.h>
#include <qjsonobject.h>
#include <qjsonvalue.h>
#include <qmap.h>
#include <qstring.h>
#include <qstringlist.h>

#include <optional>

namespace sadaf {

// Ends the command with this message
struct Failure {
    QString message;
};

// On the terminal
void say(const QString& text);
void info(const QString& text);
void log(const QString& text);
void warn(const QString& text);
void complain(const QString& text);

// Places
[[nodiscard]] QString configDir(const QString& path = {}); // ~/.config
[[nodiscard]] QString dataDir(const QString& path = {});   // ~/.local/share
[[nodiscard]] QString stateDir(const QString& path = {});  // ~/.local/state/caelestia
[[nodiscard]] QString cacheDir(const QString& path = {});  // ~/.cache/caelestia
[[nodiscard]] QString shellDir(const QString& path = {});  // The installed shell
[[nodiscard]] QString ownDir(
    const char* variable, const char* parentVariable, const QString& parent, const QString& name);

// Files
[[nodiscard]] std::optional<QString> readFile(const QString& path);
[[nodiscard]] QString readData(const QString& name);            // From cli/data
void writeFile(const QString& path, const QByteArray& content); // All of it or nothing
void makeDir(const QString& path);
void linkTo(const QString& link, const QString& target);
[[nodiscard]] QString hashOf(const QString& path);
[[nodiscard]] QString compact(const QJsonObject& object);
[[nodiscard]] QJsonObject config(const QString& section); // From cli.json

// Programs
struct Run {
    QStringList command;
    std::optional<QByteArray> input = std::nullopt;
    bool quiet = false; // Without its error messages
    QMap<QString, QString> variables = {};
};

// The exit code, or -1 when it did not start
int run(const Run& what);
// What it printed. Fails when the program does.
[[nodiscard]] QByteArray output(const Run& what);
// Runs on when this command ends
void start(const QStringList& command, const std::optional<QByteArray>& input = std::nullopt);

QString notify(const QStringList& arguments);
void closeNotification(const QString& id);

// Hyprland
namespace hypr {

[[nodiscard]] QString socketPath(const QString& name);
QByteArray ask(const QString& message);
[[nodiscard]] QJsonValue json(const QString& message);
[[nodiscard]] bool usesLua();
void toggleSpecial(const QString& workspace);
void moveTo(const QString& workspace, const QString& address);
void execute(const QString& command);
[[nodiscard]] QJsonObject focusedMonitor();

} // namespace hypr

} // namespace sadaf
