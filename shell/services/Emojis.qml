pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs.utils
import "EmojiRows.js" as EmojiRows

// The emojis for the other tab of the clipboard window. The list is read when it is first opened.
// Recent ones and the skin tone are kept in emojis.json; the rules are in EmojiRows.js.
Singleton {
    id: root

    readonly property int most: 60 // Recent ones
    property var all: []
    property var recent: [] // Emojis without a skin tone, the latest first
    property int tone // 0 is none, 1 light to 5 dark
    readonly property string path: `${Paths.state}/emojis.json`

    function start(): void {
        if (all.length > 0)
            return;
        all = EmojiRows.parse(list.text());
        try {
            const saved = JSON.parse(own.text());
            take(saved.recent, saved.tone);
        } catch (e) {
            emote.running = true; // Never used before
        }
    }

    function take(emojis: var, skin: var): void {
        recent = EmojiRows.known(all, Array.isArray(emojis) ? emojis : []).map(r => r.emoji).slice(0, most);
        tone = skin >= 0 && skin <= 5 ? Math.round(skin) : 0;
    }

    function save(): void {
        own.setText(JSON.stringify({
            recent,
            tone
        }));
    }

    function toned(row: var): string {
        return EmojiRows.toned(row, tone);
    }

    function choose(skin: int): void {
        tone = skin;
        save();
    }

    // Several that were collected, in their order
    function use(rows: var): void {
        const text = rows.map(toned).join("");
        recent = EmojiRows.used(recent, rows.map(r => r.emoji), most);
        save();
        Clipboard.pasteText(text);
    }

    FileView {
        id: list

        path: Quickshell.shellPath("assets/emojis.tsv")
        preload: false
        blockLoading: true
    }

    FileView {
        id: own

        path: root.path
        preload: false
        blockLoading: true
        printErrors: false
    }

    // Those from Emote, once
    Process {
        id: emote

        command: ["python3", `${Quickshell.shellDir}/scripts/emote_recent.py`]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const found = JSON.parse(text);
                    root.take(found.recent, found.tone);
                    root.save();
                } catch (e) {} // No Emote
            }
        }
    }
}
