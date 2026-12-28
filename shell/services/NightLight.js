.pragma library

// Pure schedule logic for NightLight.qml; tested by tests/night_light_test.js.

// "18:30" or "2026-12-28 18:30" -> minutes since midnight, or -1.
function minutes(text) {
    const m = /(?:^|[ T])(\d{1,2}):(\d{2})/.exec(text || "");
    if (!m)
        return -1;
    const h = Number(m[1]), min = Number(m[2]);
    return h < 24 && min < 60 ? h * 60 + min : -1;
}

// Between start and end, which may lie on either side of midnight.
function inRange(now, start, end) {
    if (start < 0 || end < 0 || start === end)
        return false;
    return start < end ? now >= start && now < end : now >= start || now < end;
}

// mode: "off", "always", "sun" or "hours". Without sun times (no weather yet),
// "sun" uses the chosen hours.
function scheduled(mode, now, sun, hours) {
    if (mode === "always")
        return true;
    if (mode !== "sun" && mode !== "hours")
        return false;
    const start = minutes(sun.sunset), end = minutes(sun.sunrise);
    const useSun = mode === "sun" && start >= 0 && end >= 0;
    return useSun ? inRange(now, start, end) : inRange(now, minutes(hours.from), minutes(hours.to));
}

// Strength 0-1 <-> temperature: 0 is the weakest (6000 K), 1 the warmest.
const COOL = 6000, WARM = 1500;

function strength(temperature) {
    return (COOL - temperature) / (COOL - WARM);
}

function temperatureFor(level) {
    return Math.round((COOL - Math.min(1, Math.max(0, level)) * (COOL - WARM)) / 50) * 50;
}

// Saved settings, with anything missing or odd replaced by the default.
function clean(raw) {
    const s = raw && typeof raw === "object" ? raw : {};
    const temp = Math.round(Number(s.temperature));
    return {
        mode: ["off", "always", "sun", "hours"].includes(s.mode) ? s.mode : "off",
        temperature: temp >= WARM && temp <= COOL ? temp : 4500,
        from: minutes(s.from) >= 0 ? s.from : "20:00",
        to: minutes(s.to) >= 0 ? s.to : "07:00"
    };
}
