.pragma library

// Where the cards of the dashboard's first tab stand. Pure, tested in tests/dash_flow_test.js.

// s: sizes { weatherW, userW, dateW, resourcesW, mediaW, wideH, tallH, mediaH, gap }
// c: cards { wide: [ids], tall: [ids], media: "left" | "right" | "hidden", wideBelow }
// Returns { cards: { id: { x, y, width, height } }, width, height }.

// At the top or bottom: two rows, and the music beside them
function rows(s, c) {
    var out = {}, rowW = s.weatherW + s.userW + s.gap, full = s.wideH + s.gap + s.tallH;
    var media = c.media !== "hidden", none = !c.wide.length && !c.tall.length;
    var left = media && c.media === "left" && !none ? s.mediaW + s.gap : 0;
    var both = c.wide.length && c.tall.length;
    // A row alone is as high as the music beside it
    var wideH = media && !both ? full : s.wideH, tallH = media && !both ? full : s.tallH;
    var natural = { weather: s.weatherW, user: s.userW, dateTime: s.dateW, resources: s.resourcesW };

    function row(ids, y, height, stretch) {
        var used = s.gap * (ids.length - 1), x = left;
        ids.forEach(function (id) {
            used += natural[id] || 0;
        });
        var rest = rowW - used;
        ids.forEach(function (id) {
            var w = (natural[id] || 0) + (stretch ? (id === stretch ? rest : 0) : rest / ids.length);
            out[id] = { x: x, y: y, width: w, height: height };
            x += w + s.gap;
        });
    }

    if (c.wide.length)
        row(c.wide, both && c.wideBelow ? s.tallH + s.gap : 0, wideH, "");
    if (c.tall.length)
        row(c.tall, both && !c.wideBelow ? s.wideH + s.gap : 0, tallH, c.tall.indexOf("calendar") !== -1 ? "calendar" : "");
    if (media)
        out.media = { x: none || left ? 0 : rowW + s.gap, y: 0, width: none ? rowW : s.mediaW, height: full };
    return {
        cards: out,
        width: rowW + (media && !none ? s.gap + s.mediaW : 0),
        height: none && !media ? 0 : media || both ? full : c.wide.length ? s.wideH : s.tallH
    };
}

// At a side: one column. Small cards share a line, so that it fits on a laptop's screen.
function column(s, c, width) {
    var out = {}, y = 0, media = c.media !== "hidden";
    function has(id) {
        return c.wide.indexOf(id) !== -1 || c.tall.indexOf(id) !== -1;
    }
    // small keeps its width, big takes the rest; either may be missing
    function line(big, small, smallW, height, smallFirst) {
        if (big && small) {
            out[big] = { x: smallFirst ? smallW + s.gap : 0, y: y, width: width - smallW - s.gap, height: height };
            out[small] = { x: smallFirst ? 0 : width - smallW, y: y, width: smallW, height: height };
        } else if (big || small) {
            out[big || small] = { x: 0, y: y, width: width, height: height };
        } else {
            return;
        }
        y += height + s.gap;
    }
    function wide() {
        var date = has("dateTime") ? "dateTime" : "", first = c.wide[0], second = c.wide[1];
        // The time stands beside the weather, or beside what there is
        var partner = has("weather") ? "weather" : first;
        if (!first)
            line("", date, 0, s.wideH);
        [first, second].forEach(function (id) {
            if (id)
                line(id, id === partner ? date : "", s.dateW, s.wideH, true);
        });
    }
    if (!c.wideBelow)
        wide();
    line(has("calendar") ? "calendar" : "", "", 0, s.tallH);
    if (c.wideBelow)
        wide();
    line(media ? "media" : "", has("resources") ? "resources" : "", s.resourcesW, media ? Math.max(s.mediaH, s.tallH) : s.tallH, c.media === "right");
    return { cards: out, width: width, height: Math.max(0, y - s.gap) };
}
