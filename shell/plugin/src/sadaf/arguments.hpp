#pragma once

#include <qlist.h>
#include <qmap.h>
#include <qstringlist.h>

namespace sadaf {

struct Option {
    enum Kind {
        Switch,
        Value,
        MaybeValue
    };

    char16_t letter; // 0 for none
    QString name;
    QString help;
    Kind kind = Switch;
    QStringList choices = {};
};

struct Arguments {
    QMap<QString, QString> options;
    QStringList rest;

    [[nodiscard]] bool has(const QString& name) const { return options.contains(name); }

    [[nodiscard]] QString operator[](const QString& name) const { return options.value(name); }
};

struct Command {
    QString name; // "scheme set"
    QString help;
    QList<Option> options;
    QStringList rest; // Names of what follows the options; "message..." for any number, "[width]" may be left out
    void (*run)(const Arguments& arguments);
};

// Runs the command that was asked for and returns the exit code
int runCommand(const QList<Command>& commands, const QStringList& arguments);

} // namespace sadaf
