.pragma library

// What the search in Settings finds. Tests: tests/settings_search_test.js

function words(text) {
    return String(text).toLowerCase().split(/\s+/).filter(w => w);
}

function hasAll(text, terms) {
    const t = text.toLowerCase();
    return terms.every(w => t.includes(w));
}

function key(row) {
    return [row.page, (row.subs || []).join("."), row.label].join("|");
}

// pages: [{label, description, keywords}]
// rows:  [{page, subs, title, label, sub}] of every page
// live:  the same, for rows on the open page; adds names known only there
// Result: {page, subs, title, label, sub, occurrence, isPage}, best first
function find(query, pages, rows, live, limit) {
    const terms = words(query);
    if (!terms.length)
        return [];

    const known = {};
    for (const r of rows)
        known[key(r)] = true;
    const all = rows.concat(live.filter(r => r.label && !known[key(r)]));

    const counts = {};
    const found = [];
    const add = (rank, result) => found.push({ rank: rank, order: found.length, result: result });

    pages.forEach((p, i) => {
        const inLabel = hasAll(p.label || "", terms);
        if (inLabel || hasAll([p.label, p.description, p.keywords].join(" "), terms))
            add(inLabel ? 0 : 2, { page: i, subs: [], title: "", label: p.label, sub: p.description || "", occurrence: 0, isPage: true });
    });

    for (const r of all) {
        // The same label can be on a page twice: say which one it is
        const k = key(r);
        const occurrence = counts[k] || 0;
        counts[k] = occurrence + 1;

        const page = pages[r.page] ? pages[r.page].label : "";
        let rank;
        if (hasAll(r.label, terms))
            rank = r.label.toLowerCase().startsWith(terms[0]) ? 0 : 1;
        else if (hasAll([r.label, r.sub].join(" "), terms))
            rank = 3;
        else if (terms.some(w => r.label.toLowerCase().includes(w)) && hasAll([r.label, r.sub, r.title, page].join(" "), terms))
            rank = 1; // "clock seconds": one word is the page, the other the row
        else
            continue;
        add(rank, { page: r.page, subs: r.subs || [], title: r.title || "", label: r.label, sub: r.sub || "", occurrence: occurrence, isPage: false });
    }

    return found.sort((a, b) => a.rank - b.rank || a.order - b.order).slice(0, limit || 30).map(f => f.result);
}
