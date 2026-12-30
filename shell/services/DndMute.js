.pragma library

// Pure rules for DndMute.qml; tested by tests/dnd_mute_test.js.

// One name per program. Discord calls itself "WEBRTC VoiceEngine", so the file
// that runs comes first.
function appOf(props) {
    const p = props ?? {};
    const name = p["application.process.binary"] || p["application.id"] || p["application.name"] || "";
    return String(name).replace(/^.*\//, "").replace(/^\.(.+)-wrapped$/, "$1").toLowerCase();
}

function isCapture(props) {
    return String(props?.["media.class"] ?? "").startsWith("Stream/Input");
}

// What the sound system remembers a mute under. It outlives the stream, so an app
// that closes while muted would be silent the next time it opens.
function memoryOf(props) {
    const p = props ?? {};
    return [appOf(p), p["media.role"], p["application.name"] || p["media.name"] || p["node.name"]].map(v => v ?? "").join("|");
}

// A remembered mute arrives a few ms after its stream does, so a new stream is left
// alone for this long (ms): before muting it, and before taking a mute of ours back.
const SETTLE = 100;
const RETURN = 500;

// streams: [{ id, app, memory, capture, muted, age }], age in ms
// held:    { memory: true } muted by us and not given back yet
// applied: { id: bool } what was last decided for a stream, so that a change made by
//          hand in between is left alone
// Returns { set: [{ id, muted }], held, applied }
function plan(dnd, apps, streams, held, applied) {
    const calling = new Set(streams.filter(s => s.capture).map(s => s.app));
    const result = { set: [], held: Object.assign({}, held), applied: {} };
    const released = [];
    for (const s of streams) {
        if (s.capture || !s.app)
            continue;
        const quiet = dnd && apps.includes(s.app) && !calling.has(s.app);
        const known = applied[s.id];
        if (known === undefined && s.age < (quiet ? SETTLE : held[s.memory] ? RETURN : 0))
            continue;
        result.applied[s.id] = quiet;
        if (known === quiet)
            continue;
        if (quiet && !s.muted) {
            result.set.push({ id: s.id, muted: true });
            result.held[s.memory] = true;
        } else if (!quiet && held[s.memory]) {
            // Even if it looks unmuted: Quickshell misses some changes made by others
            result.set.push({ id: s.id, muted: false });
            released.push(s.memory);
        }
    }
    // Two streams can share a memory: give back all of them first
    for (const memory of released) {
        if (!streams.some(s => s.memory === memory && result.applied[s.id]))
            delete result.held[memory];
    }
    return result;
}

// "Telegram Desktop" and "telegram-desktop" are the same app
function plain(name) {
    return String(name ?? "").toLowerCase().replace(/[^\p{L}\p{N}]/gu, "");
}

// The apps among the streams that send notifications and are not playing music or a video now.
// streams: [{ app, names }], senders and players: names in any spelling
function messengers(streams, senders, players) {
    const sends = new Set(senders.map(plain)), plays = new Set(players.map(plain));
    const has = (set, s) => [s.app, ...(s.names ?? [])].map(plain).some(n => n !== "" && set.has(n));
    return [...new Set(streams.filter(s => !s.capture && s.app && has(sends, s) && !has(plays, s)).map(s => s.app))];
}

function clean(raw) {
    const d = raw && typeof raw === "object" ? raw : {};
    const names = list => Array.isArray(list) ? [...new Set(list.filter(n => typeof n === "string" && n !== ""))] : [];
    const held = {};
    for (const key of Object.keys(d.held && typeof d.held === "object" ? d.held : {}))
        held[key] = true;
    return { apps: names(d.apps), seen: names(d.seen).slice(-30), held: held, messages: d.messages === true, senders: names(d.senders).slice(-60) };
}
