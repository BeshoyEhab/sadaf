.pragma library

// A word typed in the wrong keyboard layout: "بثقيهعة" is "ferdium" on the same keys. Used by
// Searcher.qml, tested by tests/other_layout_test.js.

// How much less such a word counts. So of two results closer than this, the one in the language
// that was typed comes first.
const COST = 0.1;
// Guesses are for what was really typed: a word in the other layout has to fit this well
const ENOUGH = 0.6;

// keys: what each key types, one list for each layout (KeyboardLayouts in the plugin)
// Returns a table for every way from one layout to another
function tables(keys) {
    const all = [];
    for (let from = 0; from < keys.length; from++) {
        for (let to = 0; to < keys.length; to++) {
            if (from === to)
                continue;
            const table = {};
            for (let i = 0; i < keys[from].length; i++) {
                const typed = keys[from][i].toLowerCase();
                const meant = keys[to][i].toLowerCase();
                // The first is the key without shift
                if (typed && meant && table[typed] === undefined)
                    table[typed] = meant;
            }
            all.push(table);
        }
    }
    return all;
}

// The text as the same keys would give it in the other layouts
function otherTexts(text, tables) {
    const found = [];
    for (const table of tables) {
        let other = "";
        for (const c of text) {
            if (c === " ") {
                other += c;
                continue;
            }
            const meant = table[c];
            if (meant === undefined) {
                other = "";
                break;
            }
            other += meant;
        }
        if (other.trim() && other !== text && !found.includes(other))
            found.push(other);
    }
    return found;
}
