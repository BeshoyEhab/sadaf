#include "arguments.hpp"

#include <algorithm>

#include "io.hpp"

namespace sadaf {

using Qt::StringLiterals::operator""_s;

namespace {

constexpr int k_wrongUse = 2;

struct WrongUse {
    QString message;
};

QString describe(const Command& command) {
    auto text = u"Usage: sadaf %1"_s.arg(command.name);
    if (!command.options.isEmpty())
        text += u" [options]"_s;
    for (const auto& name : command.rest)
        text += u' ' + name;
    text += u"\n\n%1\n"_s.arg(command.help);
    for (const auto& option : command.options) {
        auto left = (option.letter ? u"-%1, "_s.arg(QChar(option.letter)) : u"    "_s) + u"--"_s + option.name;
        if (option.kind == Option::Value)
            left += u" VALUE"_s;
        else if (option.kind == Option::MaybeValue)
            left += u" [VALUE]"_s;
        text += u"\n  %1  %2"_s.arg(left, -26).arg(option.help);
        if (!option.choices.isEmpty())
            text += u" (%1)"_s.arg(option.choices.join(u", "_s));
    }
    return text;
}

QString overview(const QList<Command>& commands, const QString& group = {}) {
    auto text = u"Usage: sadaf %1COMMAND [options]\n"_s.arg(group);
    if (group.isEmpty())
        text += u"\nWallpapers, colours, recording and more for the Sadaf desktop\n"_s;
    for (const auto& command : commands) {
        if (command.name.startsWith(group))
            text += u"\n  %1  %2"_s.arg(command.name, -16).arg(command.help);
    }
    return text + u"\n\n\"sadaf COMMAND --help\" shows the options of a command, \"sadaf --version\" the version."_s;
}

Arguments parse(const Command& command, const QStringList& given) {
    Arguments answer;
    const auto isValue = [](const QString& text) {
        return !text.startsWith(u'-') || text == u"-";
    };
    const auto take = [&](const Option& option, qsizetype& i, std::optional<QString> attached) {
        if (option.kind != Option::Switch && !attached && i + 1 < given.size() && isValue(given[i + 1]))
            attached = given[++i];
        if (option.kind == Option::Value && !attached)
            throw WrongUse(u"--%1 needs a value"_s.arg(option.name));
        if (attached && !option.choices.isEmpty() && !option.choices.contains(*attached))
            throw WrongUse(u"\"%1\" is not possible for --%2. Possible: %3"_s.arg(
                *attached, option.name, option.choices.join(u", "_s)));
        answer.options.insert(option.name, attached.value_or(QString()));
    };

    bool onlyRest = false;
    for (qsizetype i = 0; i < given.size(); ++i) {
        const auto& text = given[i];
        if (onlyRest || isValue(text)) {
            answer.rest << text;
        } else if (text == u"--") {
            onlyRest = true;
        } else if (text.startsWith(u"--")) {
            const auto name = text.sliced(2).section(u'=', 0, 0);
            const auto option = std::ranges::find(command.options, name, &Option::name);
            if (option == command.options.cend())
                throw WrongUse(u"Unknown option: %1"_s.arg(text));
            const bool attached = text.contains(u'=');
            if (attached && option->kind == Option::Switch)
                throw WrongUse(u"--%1 takes no value"_s.arg(name));
            take(*option, i, attached ? std::optional(text.section(u'=', 1)) : std::nullopt);
        } else {
            for (qsizetype at = 1; at < text.size(); ++at) { // -nfv
                const auto option = std::ranges::find(command.options, text[at].unicode(), &Option::letter);
                if (option == command.options.cend())
                    throw WrongUse(u"Unknown option: -%1"_s.arg(text[at]));
                const bool attached = option->kind != Option::Switch && at + 1 < text.size();
                take(*option, i, attached ? std::optional(text.sliced(at + 1)) : std::nullopt);
                if (attached)
                    break;
            }
        }
    }

    const bool any = !command.rest.isEmpty() && command.rest.last().endsWith(u"...]");
    const auto needed = std::ranges::count_if(command.rest, [](const QString& name) {
        return !name.startsWith(u'[');
    });
    if (!any && answer.rest.size() > command.rest.size())
        throw WrongUse(u"Too much: %1"_s.arg(answer.rest[command.rest.size()]));
    if (answer.rest.size() < needed)
        throw WrongUse(u"Missing: %1"_s.arg(command.rest[answer.rest.size()]));
    return answer;
}

} // namespace

int runCommand(const QList<Command>& commands, const QStringList& arguments) {
    const auto first = arguments.value(0);
    if (first.isEmpty() || first == u"-h" || first == u"--help") {
        say(overview(commands));
        return 0;
    }

    const auto wants = [&](const Command& command) {
        const auto words = command.name.split(u' ');
        return arguments.first(std::min(words.size(), arguments.size())) == words;
    };
    const auto command = std::ranges::find_if(commands, wants);
    if (command == commands.cend()) {
        const auto group = first + u' ';
        const bool known = std::ranges::any_of(commands, [&](const Command& other) {
            return other.name.startsWith(group);
        });
        const auto second = arguments.value(1);
        if (known && (second.isEmpty() || second == u"-h" || second == u"--help")) {
            say(overview(commands, group));
            return 0;
        }
        complain(u"Unknown command: %1. \"sadaf --help\" lists them."_s.arg(known ? group + second : first));
        return k_wrongUse;
    }

    const auto given = arguments.sliced(command->name.count(u' ') + 1);
    if (given.contains(u"--help"_s) || given.contains(u"-h"_s)) {
        say(describe(*command));
        return 0;
    }
    try {
        command->run(parse(*command, given));
        return 0;
    } catch (const WrongUse& wrong) {
        complain(wrong.message);
        return k_wrongUse;
    } catch (const Failure& failure) {
        complain(failure.message);
        return 1;
    }
}

} // namespace sadaf
