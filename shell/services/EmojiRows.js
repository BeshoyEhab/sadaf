.pragma library

// The emoji picker: searching, recent ones and the rows of its list. Tested in tests/emoji_rows_test.js.

// The groups of emojibase, in their order. 2 is skin tones and hair, which are nothing by themselves
var GROUPS = ["0", "1", "3", "4", "5", "6", "7", "8", "9"];

function parse(text) {
    var rows = [];
    String(text || "").split("\n").forEach(function (line) {
        var parts = line.split("\t");
        if (parts.length < 5)
            return;
        var name = parts[2].toLowerCase();
        rows.push({
            group: parts[0],
            emoji: parts[1],
            name: parts[2],
            tones: parts[4] ? parts[4].split(" ") : [],
            inName: name.split(/[\s:,]+/),
            others: parts[3].toLowerCase().split(" ")
        });
    });
    return rows;
}

function toned(row, tone) {
    return row.tones[tone - 1] || row.emoji;
}

// How well one word fits, 0 is best, -1 not at all
function fit(row, word) {
    var starts = function (w) { return w.indexOf(word) === 0; };
    if (row.inName.indexOf(word) >= 0)
        return 0;
    if (row.others.indexOf(word) >= 0)
        return 2;
    if (row.inName.some(starts))
        return 3;
    return row.others.some(starts) ? 5 : -1;
}

// Every word must fit. The best first, then in the usual order
function find(all, query) {
    var words = String(query || "").toLowerCase().split(/\s+/).filter(function (w) { return w; });
    if (words.length === 0)
        return all;
    var found = [];
    all.forEach(function (row, i) {
        var sum = 0;
        for (var n = 0; n < words.length; n++) {
            var one = fit(row, words[n]);
            if (one < 0)
                return;
            sum += one;
        }
        // "dog" is the dog before it is the dog face
        found.push({ row: row, i: i, score: sum + Math.min(0.9, (row.inName.length - words.length) / 10) });
    });
    return found.sort(function (a, b) { return a.score - b.score || a.i - b.i; }).map(function (f) { return f.row; });
}

// recent: emojis, the latest first. picked: in the order they were picked; the first of these leads
function used(recent, picked, most) {
    return picked.concat(recent).filter(function (e, i, list) { return list.indexOf(e) === i; }).slice(0, most);
}

// The rows of these emojis, also when they have a skin tone or lack the sign for "as a picture"
function known(all, emojis) {
    var plain = function (e) { return e.split("\ufe0f").join(""); };
    var byEmoji = {};
    all.forEach(function (row) {
        [row.emoji].concat(row.tones).forEach(function (e) { byEmoji[plain(e)] = row; });
    });
    return emojis.map(function (e) { return byEmoji[plain(String(e))]; }).filter(function (row, i, list) {
        return row && list.indexOf(row) === i;
    });
}

// The lines of the list: a title, then rows of emojis. from: the number of the first one in it.
// sections: [{ id, items }], without an id there is no title
function lines(sections, columns) {
    var out = [], from = 0;
    sections.forEach(function (s) {
        if (s.items.length === 0)
            return;
        if (s.id)
            out.push({ section: s.id, header: true, from: from, items: [] });
        for (var i = 0; i < s.items.length; i += columns) {
            var items = s.items.slice(i, i + columns);
            out.push({ section: s.id, header: false, from: from, items: items });
            from += items.length;
        }
    });
    return out;
}

// The line that holds an emoji, by its number
function lineOf(lines, index) {
    for (var i = 0; i < lines.length; i++) {
        if (!lines[i].header && index < lines[i].from + lines[i].items.length)
            return i;
    }
    return -1;
}

function at(lines, index) {
    var line = lines[lineOf(lines, index)];
    return line ? line.items[index - line.from] : null;
}

function step(lines, index, x, y) {
    var line = lineOf(lines, index);
    if (line < 0)
        return 0;
    if (y === 0)
        return lineOf(lines, index + x) < 0 ? index : Math.max(0, index + x);
    var next = line + y;
    while (lines[next] && lines[next].header)
        next += y;
    if (!lines[next])
        return index;
    return lines[next].from + Math.min(index - lines[line].from, lines[next].items.length - 1);
}
