.pragma library

// The saved notifications as plain data; tested by tests/notif_history_test.js.
// Only those on screen become objects (NotifData), the rest stay records:
// { time (ms), id, summary, body, appIcon, appName, image, expireTimeout, urgency }

const MAX = 500; // Older ones are forgotten

function newestFirst(a, b) {
    return b.time - a.time;
}

function parse(text) {
    let data;
    try {
        data = JSON.parse(text);
    } catch (e) {
        return [];
    }
    if (!Array.isArray(data))
        return [];
    return data.filter(r => r && typeof r === "object").map(r => toRecord(r)).filter(r => !isNaN(r.time)).sort(newestFirst).slice(0, MAX);
}

// From a NotifData or a saved record. Buttons are left out: after a restart
// there is nobody left to press them for.
function toRecord(n) {
    const record = { time: new Date(n.time).getTime() };
    for (const key of ["id", "summary", "appIcon", "appName", "image"]) {
        if (n[key])
            record[key] = String(n[key]);
    }
    if (n.body)
        record.body = String(n.body).slice(0, 500);
    if (n.expireTimeout > 0)
        record.expireTimeout = n.expireTimeout;
    if (n.urgency !== undefined && n.urgency !== 1)
        record.urgency = n.urgency;
    return record;
}

function stringify(loaded, older) {
    return JSON.stringify([...loaded.map(toRecord), ...older].sort(newestFirst).slice(0, MAX));
}

// The newest `count` records, of one app when `app` is given, and the others
function take(older, count, app) {
    const taken = [];
    const rest = [];
    for (const r of older) {
        if (taken.length < count && (app === undefined || (r.appName ?? "") === app))
            taken.push(r);
        else
            rest.push(r);
    }
    return { taken: taken, rest: rest };
}

function merge(a, b) {
    return [...a, ...b].sort(newestFirst);
}

// Per app, most recent first: [{ app, time, older }], `older` being how many are not loaded.
// `seen` (a Map, changed here) remembers each app's newest time, so that a group
// stays where it is when its newest notification is removed.
function groups(open, older, seen) {
    const map = new Map();
    const see = (n, unloaded) => {
        const app = n.appName ?? "";
        const time = new Date(n.time).getTime();
        const group = map.get(app) ?? { app: app, time: 0, older: 0 };
        group.time = Math.max(group.time, time);
        group.older += unloaded;
        map.set(app, group);
    };
    open.forEach(n => see(n, 0));
    older.forEach(n => see(n, 1));
    if (seen) {
        for (const group of map.values()) {
            group.time = Math.max(group.time, seen.get(group.app) ?? 0);
            seen.set(group.app, group.time);
        }
    }
    return [...map.values()].sort(newestFirst);
}
