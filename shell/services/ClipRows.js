.pragma library

// The rows of the clipboard history, from the output of scripts/clipboard.sh. Tested in tests/clip_rows_test.js.

var PICTURE = /^\[\[ binary data (.*) \]\]$/;

function parse(text) {
    var rows = [];
    String(text || "").split("\n").forEach(function (line) {
        var tab = line.indexOf("\t");
        if (tab < 1)
            return;
        var id = line.slice(0, tab), content = line.slice(tab + 1);
        var picture = PICTURE.exec(content);
        rows.push({
            id: id,
            pinned: id.indexOf("pin:") === 0,
            picture: picture !== null,
            // "1920x1080", when it is known
            text: picture ? (/\d+x\d+/.exec(picture[1]) || [""])[0] : content.replace(/\s+/g, " ").trim()
        });
    });
    // Only spaces cannot be recognised in a list
    return rows.filter(function (r) { return r.picture || r.text !== ""; });
}

// Where an entry is after a change, which gives it a new id. at: its place before.
function after(rows, action, at) {
    var pins = rows.filter(function (r) { return r.pinned; }).length;
    var place = action === "pin" ? pins - 1 : action === "newest" ? pins : at;
    return Math.max(0, Math.min(place, rows.length - 1));
}

// Every word must appear, in any order. "picture" (in the user's language) finds the pictures.
function filter(rows, query, pictureWord) {
    var words = String(query || "").toLowerCase().split(/\s+/).filter(function (w) { return w; });
    return words.length === 0 ? rows : rows.filter(function (r) {
        var text = ((r.picture ? pictureWord + " " : "") + r.text).toLowerCase();
        return words.every(function (w) { return text.indexOf(w) >= 0; });
    });
}
