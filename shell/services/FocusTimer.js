.pragma library

// Pure rules for FocusTimer.qml; tested by tests/focus_timer_test.js.
// Times are milliseconds, "now" is the wall clock, so sleep and a restarted
// shell do not stretch a period.

const MINUTE = 60000;
// Later than this after a period ended (asleep, switched off): stop, instead
// of starting a break nobody is there for.
const AWAY = 5 * MINUTE;

function number(value, min, max, fallback) {
    const n = Math.round(Number(value));
    return value !== null && value !== undefined && value !== "" && n >= min && n <= max ? n : fallback;
}

function cleanSettings(raw) {
    const s = raw && typeof raw === "object" ? raw : {};
    const on = key => typeof s[key] === "boolean" ? s[key] : true;
    return {
        work: number(s.work, 1, 180, 25),
        shortBreak: number(s.shortBreak, 1, 60, 5),
        longBreak: number(s.longBreak, 1, 120, 15),
        rounds: number(s.rounds, 2, 12, 4),
        silence: on("silence"),
        sound: on("sound"),
        auto: on("auto"),
        card: on("card")
    };
}

function idle() {
    return { phase: "idle", round: 0, paused: false, endsAt: 0, left: 0 };
}

function cleanState(raw) {
    const s = raw && typeof raw === "object" ? raw : {};
    if (!["work", "shortBreak", "longBreak"].includes(s.phase) || !(s.endsAt >= 0) || !(s.left >= 0))
        return idle();
    return {
        phase: s.phase,
        round: number(s.round, 1, 12, 1),
        paused: s.paused === true,
        endsAt: s.endsAt,
        left: s.left
    };
}

function length(phase, settings) {
    return phase === "idle" ? 0 : settings[phase] * MINUTE;
}

function begin(phase, round, settings, now, waiting) {
    const full = length(phase, settings);
    return { phase: phase, round: round, paused: waiting, endsAt: now + full, left: full };
}

function start(settings, now) {
    return begin("work", 1, settings, now, false);
}

// What follows this period. waiting: ready, but not counting yet.
function next(state, settings, now, waiting) {
    if (state.phase !== "work") {
        const round = state.phase === "longBreak" || state.round >= settings.rounds ? 1 : state.round + 1;
        return begin("work", round, settings, now, waiting);
    }
    return begin(state.round >= settings.rounds ? "longBreak" : "shortBreak", state.round, settings, now, waiting);
}

function remaining(state, now) {
    return state.phase === "idle" ? 0 : state.paused ? state.left : Math.max(0, state.endsAt - now);
}

function pause(state, now) {
    return Object.assign({}, state, { paused: true, left: remaining(state, now) });
}

function resume(state, now) {
    return Object.assign({}, state, { paused: false, endsAt: now + state.left });
}

// { state, event }: event is "" (nothing happened), "ended" or "away".
function tick(state, settings, now) {
    if (state.phase === "idle" || state.paused || now < state.endsAt)
        return { state: state, event: "" };
    if (now - state.endsAt > AWAY)
        return { state: idle(), event: "away" };
    return { state: next(state, settings, now, !settings.auto), event: "ended" };
}

// "Do not disturb" during work. hold: "" (not ours), "ours" (we switched it
// on) or "theirs" (it was on already, or was switched by hand meanwhile).
// Returns the new hold, and what to set it to (undefined: leave it).
function silence(hold, wanted, dnd) {
    if (wanted) {
        if (hold === "")
            return dnd ? { hold: "theirs" } : { hold: "ours", set: true };
        // The shell restarted in between and forgot it
        return hold === "ours" && !dnd ? { hold: "ours", set: true } : { hold: hold };
    }
    return hold === "ours" ? { hold: "", set: false } : { hold: "" };
}
