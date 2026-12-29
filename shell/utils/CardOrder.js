.pragma library

// Order of cards and buttons that people arrange in Settings; tested by
// tests/card_order_test.js. A saved list may be old, damaged or written by hand.

// The saved entries in their order, completed from `defaults` ([{ id, enabled }]).
// Unknown and double ids go; one that is missing goes after its usual neighbour, so
// that something new in a later version appears by itself.
function merge(saved, defaults) {
    // Lists from the config are not always real arrays
    const list = saved && typeof saved === "object" && saved.length > 0 ? Array.from(saved) : [];
    const known = defaults.map(d => d.id);
    const out = [];
    for (const entry of list) {
        const id = typeof entry === "string" ? entry : entry?.id;
        const usual = defaults[known.indexOf(id)];
        if (usual && !out.some(e => e.id === id))
            out.push({ id: id, enabled: typeof entry?.enabled === "boolean" ? entry.enabled : usual.enabled });
    }
    defaults.forEach((d, n) => {
        if (out.some(e => e.id === d.id))
            return;
        let at = 0;
        for (let k = n - 1; k >= 0 && at === 0; k--)
            at = out.findIndex(e => e.id === known[k]) + 1;
        out.splice(at, 0, { id: d.id, enabled: d.enabled });
    });
    return out;
}

function move(list, from, to) {
    const out = list.slice();
    if (from < 0 || from >= out.length || to < 0 || to >= out.length)
        return out;
    out.splice(to, 0, out.splice(from, 1)[0]);
    return out;
}

function setEnabled(list, id, on) {
    return list.map(e => ({ id: e.id, enabled: e.id === id ? on : e.enabled }));
}

function sameOrder(a, b) {
    return a.length === b.length && a.every((e, n) => e.id === b[n].id);
}

// The ids in boxes: neighbours that are both in `shared` stand in one box
function groups(ids, shared) {
    const out = [];
    ids.forEach((id, n) => {
        if (n > 0 && shared.includes(id) && shared.includes(ids[n - 1]))
            out[out.length - 1].push(id);
        else
            out.push([id]);
    });
    return out;
}

// The usual order, keeping what is switched on
function reset(list, defaults) {
    return defaults.map(d => ({ id: d.id, enabled: list.find(e => e.id === d.id)?.enabled ?? d.enabled }));
}
