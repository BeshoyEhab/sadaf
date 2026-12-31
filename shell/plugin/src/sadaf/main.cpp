#include <qcoreapplication.h>

#include "commands.hpp"
#include "io.hpp"
#include "scheme.hpp"

using Qt::StringLiterals::operator""_s;
using namespace sadaf;

int main(int argc, char* argv[]) {
    const QCoreApplication app(argc, argv);
    const auto arguments = QCoreApplication::arguments().sliced(1);

    if (arguments == QStringList{ u"--version"_s } || arguments == QStringList{ u"-v"_s }) {
        say(u"sadaf "_s + readFile(shellDir(u"VERSION"_s)).value_or(u"unknown"_s).trimmed());
        return 0;
    }

    using enum Option::Kind;
    const QStringList modes{ u"dark"_s, u"light"_s };
    const QStringList matches{ u"titleContains"_s, u"titleExact"_s, u"titleRegex"_s, u"initialTitle"_s };
    return runCommand(
        {
            { .name = u"shell"_s,
                .help = u"Start the shell, or send it a message"_s,
                .options = { { u'd', u"daemon"_s, u"start it in the background"_s },
                    { u'r', u"restart"_s, u"stop it and start it again"_s }, { u'k', u"kill"_s, u"stop it"_s },
                    { u's', u"show"_s, u"list the messages it understands"_s }, { u'l', u"log"_s, u"print its log"_s },
                    { 0, u"log-rules"_s, u"what to log"_s, Value } },
                .rest = { u"[message...]"_s },
                .run = shell },
            { .name = u"wallpaper"_s,
                .help = u"Show or change the wallpaper"_s,
                .options = { { u'f', u"file"_s, u"use this picture or video"_s, Value },
                    { u'r', u"random"_s, u"use a random one, from this folder"_s, MaybeValue },
                    { u'p', u"print"_s, u"print the colours of a wallpaper"_s, MaybeValue },
                    { u'n', u"no-filter"_s, u"random: also small ones"_s },
                    { u't', u"threshold"_s, u"random: smallest size, as a part of the screen (0.8)"_s, Value },
                    { u'N', u"no-smart"_s, u"keep light or dark mode and the variant"_s } },
                .rest = {},
                .run = wallpaper },
            { .name = u"scheme list"_s,
                .help = u"List the colour schemes"_s,
                .options = { { u'n', u"names"_s, u"only the names"_s },
                    { u'f', u"flavours"_s, u"flavours of the current one"_s },
                    { u'm', u"modes"_s, u"modes of the current one"_s }, { u'v', u"variants"_s, u"variants"_s } },
                .rest = {},
                .run = schemeList },
            { .name = u"scheme get"_s,
                .help = u"Show the colour scheme"_s,
                .options = { { u'n', u"name"_s, u"only the name"_s }, { u'f', u"flavour"_s, u"only the flavour"_s },
                    { u'm', u"mode"_s, u"only the mode"_s }, { u'v', u"variant"_s, u"only the variant"_s } },
                .rest = {},
                .run = schemeGet },
            { .name = u"scheme set"_s,
                .help = u"Change the colour scheme"_s,
                .options = { { u'n', u"name"_s, u"scheme"_s, Value }, { u'f', u"flavour"_s, u"flavour"_s, Value },
                    { u'm', u"mode"_s, u"mode"_s, Value, modes },
                    { u'v', u"variant"_s, u"variant"_s, Value, variantNames() }, { u'r', u"random"_s, u"any scheme"_s },
                    { 0, u"notify"_s, u"show errors as notifications"_s } },
                .rest = {},
                .run = schemeSet },
            { .name = u"scheme previews"_s,
                .help = u"Save the colours of every variant or flavour, for Settings"_s,
                .options = {},
                .rest = {},
                .run = schemePreviews },
            { .name = u"record"_s,
                .help = u"Start or stop recording the screen"_s,
                .options = { { u'r', u"region"_s, u"a part of the screen, like 640x480+10+20"_s, MaybeValue },
                    { u's', u"sound"_s, u"with sound"_s }, { u'p', u"pause"_s, u"pause or go on"_s },
                    { u'c', u"clipboard"_s, u"copy the finished file"_s } },
                .rest = {},
                .run = record },
            { .name = u"screenshot"_s,
                .help = u"Take a screenshot"_s,
                .options = { { u'r', u"region"_s, u"a part of the screen"_s, MaybeValue },
                    { u'f', u"freeze"_s, u"freeze the screen while choosing it"_s } },
                .rest = {},
                .run = screenshot },
            { .name = u"clipboard"_s,
                .help = u"Choose from what was copied"_s,
                .options = { { u'd', u"delete"_s, u"delete it instead"_s } },
                .rest = {},
                .run = clipboard },
            { .name = u"emoji"_s,
                .help = u"List emojis"_s,
                .options = { { u'p', u"picker"_s, u"choose one and copy it"_s },
                    { u'f', u"fetch"_s, u"download the newest list"_s } },
                .rest = {},
                .run = emoji },
            { .name = u"toggle"_s,
                .help = u"Show or hide a special workspace"_s,
                .options = {},
                .rest = { u"workspace"_s },
                .run = toggle },
            { .name = u"resizer"_s,
                .help = u"Resize windows: \"pip\", or a pattern with a size, or as they open"_s,
                .options = { { u'd', u"daemon"_s, u"watch for new windows"_s } },
                .rest = { u"[pattern]"_s, u"[%1]"_s.arg(matches.join(u'|')), u"[width]"_s, u"[height]"_s,
                    u"[actions]"_s },
                .run = resizer },
            { .name = u"settings save"_s,
                .help = u"Save all settings in one file, or only the look to share it. Prints where."_s,
                .options = { { u'l', u"look"_s, u"only the look: no commands, paths or app names"_s } },
                .rest = { u"[file]"_s },
                .run = settingsSave },
            { .name = u"settings show"_s,
                .help = u"Say what is in such a file"_s,
                .options = {},
                .rest = { u"file"_s },
                .run = settingsShow },
            { .name = u"settings load"_s,
                .help = u"Use the look from such a file"_s,
                .options = { { u'e', u"everything"_s,
                    u"also commands and Hyprland files. Only for a backup you made yourself"_s },
                    { u'k', u"keep"_s, u"first save the look of now in this folder, unless it is there already"_s, Value } },
                .rest = { u"file"_s },
                .run = settingsLoad },
            { .name = u"settings undo"_s,
                .help = u"Go back to before the last load"_s,
                .options = {},
                .rest = {},
                .run = settingsUndo },
        },
        arguments);
}
