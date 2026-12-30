pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import "DndMute.js" as Rules
import qs.services
import qs.utils

// Mutes the apps chosen in Settings → Notifications while "do not disturb" is on.
// The shell cannot tell a message sound from an app's other sound, so all of the
// app goes quiet, except while it uses the microphone (a call).
Singleton {
    id: root

    property var apps: [] // Names from Rules.appOf()
    property var seen: [] // Every app that played something, to choose from
    property var held: ({})
    property var applied: ({})
    property var born: ({}) // When each stream appeared, by id
    property bool loaded
    property bool messages // Also every app that sends notifications
    property var senders: [] // Those that ever did

    readonly property var heard: [...new Set([...Notifs.older, ...Notifs.list].map(n => n?.appName ?? "").filter(n => n))]
    // Whoever plays music or a video now
    readonly property var players: Players.list.filter(p => p?.isPlaying).reduce((names, p) => [...names, p.identity, p.desktopEntry], [])
    readonly property var quiet: messages ? [...new Set([...apps, ...Rules.messengers(streams, senders, players)])] : apps

    readonly property var choices: [...new Set([...seen, ...apps])].sort()

    readonly property var streams: Audio.streams.filter(n => n?.ready && n.audio).map(n => ({
                id: n.id,
                app: Rules.appOf(n.properties),
                names: [n.properties["application.name"], n.properties["application.id"], n.properties["pipewire.access.portal.app_id"]].filter(v => v),
                memory: Rules.memoryOf(n.properties),
                capture: Rules.isCapture(n.properties),
                muted: n.audio.muted
            }))

    function nameOf(app: string): string {
        return DesktopEntries.heuristicLookup(app)?.name || app.charAt(0).toUpperCase() + app.slice(1);
    }

    function setMuted(app: string, on: bool): void {
        apps = on ? [...apps.filter(a => a !== app), app] : apps.filter(a => a !== app);
        save();
        apply();
    }

    function setMessages(on: bool): void {
        messages = on;
        save();
        apply();
    }

    function learn(): void {
        const news = heard.filter(n => !senders.includes(n));
        if (!loaded || news.length === 0)
            return;
        senders = [...senders, ...news].slice(-60);
        save();
    }

    function apply(): void {
        if (!loaded)
            return;
        const now = Date.now();
        const current = streams.map(s => Object.assign({
                age: now - (born[s.id] ?? now)
            }, s));
        const births = {};
        for (const s of current)
            births[s.id] = now - s.age;
        born = births;
        const news = streams.filter(s => !s.capture && s.app && s.app !== "quickshell" && !seen.includes(s.app)).map(s => s.app);
        const result = Rules.plan(Notifs.dnd, quiet, current, held, applied);
        // Look again at the sounds that are too new to decide about
        if (current.some(s => !s.capture && s.app && result.applied[s.id] === undefined))
            young.restart();
        const changed = news.length > 0 || JSON.stringify(result.held) !== JSON.stringify(held);
        applied = result.applied;
        held = result.held;
        // Before muting: if the shell stops now, the next start gives the sound back
        if (changed) {
            seen = [...new Set([...seen, ...news])];
            save();
        }
        for (const change of result.set) {
            const stream = Audio.streams.find(n => n?.id === change.id) ?? null;
            // Quickshell sends nothing when it believes the value is already right
            if (Audio.getStreamMuted(stream) === change.muted)
                Audio.setStreamMuted(stream, !change.muted);
            Audio.setStreamMuted(stream, change.muted);
        }
    }

    function save(): void {
        file.setText(JSON.stringify({
            apps: apps,
            seen: seen,
            held: held,
            messages: messages,
            senders: senders
        }, null, 4));
    }

    onStreamsChanged: Qt.callLater(apply)
    onQuietChanged: Qt.callLater(apply)
    onHeardChanged: Qt.callLater(learn)

    Timer {
        id: young

        interval: Rules.SETTLE + 10
        onTriggered: root.apply()
    }

    Connections {
        function onDndChanged(): void {
            root.apply();
        }

        target: Notifs
    }

    FileView {
        id: file

        path: `${Paths.state}/dnd-mute.json`
        printErrors: false
        // Once: later changes of the file are our own
        onLoaded: {
            if (root.loaded)
                return;
            let data = null;
            try {
                data = JSON.parse(text());
            } catch (e) {}
            const d = Rules.clean(data);
            root.apps = d.apps;
            root.seen = d.seen;
            root.held = d.held;
            root.messages = d.messages;
            root.senders = d.senders;
            root.loaded = true;
            root.learn();
            root.apply();
        }
        onLoadFailed: {
            root.loaded = true;
            root.learn();
            root.apply();
        }
    }
}
