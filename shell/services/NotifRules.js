.pragma library

// Pure rules for notifications; tested by tests/notif_rules_test.js.
// Bodies come from any app or website, so nothing here trusts them.

const TAG = /<\/?[a-zA-Z][^<>]*>/g;
const URL_IN_TEXT = /\b(?:https?:\/\/|www\.)[^\s<>"]+/gi;
const MEETING = /^https:\/\/(?:meet\.google\.com\/[a-z]|(?:[\w-]+\.)*zoom\.us\/(?:j|my|w)\/|teams\.microsoft\.com\/(?:l\/meetup-join|meet)\/|teams\.live\.com\/meet\/|(?:[\w-]+\.)+webex\.com\/)/i;
const CODE_WORDS = /\b(?:otp|2fa|passcode|one[- ]time (?:code|password|pin)|(?:verification|security|login|log-in|sign-in|signin|authentication|confirmation|access) (?:code|pin)|code is|is your [\w ]{0,30}code)\b|رمز|كود/i;
const ENTITIES = { amp: "&", lt: "<", gt: ">", quot: "\"", apos: "'", nbsp: " " };

// Qt's JavaScript has no String.matchAll
function findAll(text, regex) {
    const found = [];
    regex.lastIndex = 0;
    for (let m = regex.exec(text); m; m = regex.exec(text))
        found.push(m);
    return found;
}

function decode(text) {
    return text.replace(/&(#x[0-9a-f]{1,6}|#\d{1,7}|[a-z]+);/gi, (all, name) => {
        if (name[0] !== "#")
            return ENTITIES[name.toLowerCase()] ?? all;
        const n = /^#x/i.test(name) ? parseInt(name.slice(2), 16) : parseInt(name.slice(1), 10);
        return n >= 32 && n <= 0x10ffff ? String.fromCodePoint(n) : "";
    });
}

function escape(text) {
    return text.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;").replace(/"/g, "&quot;");
}

// What may be opened, and with what: "web", "mail" or "" (never open it)
function linkKind(url) {
    if (/\s/.test(url))
        return "";
    return /^https?:\/\/[^\/]/i.test(url) ? "web" : /^mailto:[^\/]/i.test(url) ? "mail" : "";
}

function shorten(url) {
    const text = url.replace(/^https?:\/\/(www\.)?/i, "").replace(/\/$/, "");
    return text.length > 40 ? text.slice(0, 39) + "…" : text;
}

// Splits text into { text } and { text, url } pieces
function splitAddresses(text) {
    const out = [];
    let last = 0;
    for (const m of findAll(text, URL_IN_TEXT)) {
        let raw = m[0].replace(/[.,;:!?'*_\]]+$/, "");
        // "(see https://a.b/c)" ends before the bracket, "https://a.b/c_(d)" does not
        while (raw.endsWith(")") && raw.split(")").length > raw.split("(").length)
            raw = raw.slice(0, -1).replace(/[.,;:!?]+$/, "");
        const url = /^www\./i.test(raw) ? `https://${raw}` : raw;
        if (linkKind(url) === "")
            continue;
        out.push({ text: text.slice(last, m.index) }, { text: shorten(raw), url: url });
        last = m.index + raw.length;
    }
    out.push({ text: text.slice(last) });
    return out.filter(p => p.text !== "");
}

// The body as pieces: { text, url?, style? } or { br: true }
function parse(body) {
    const pieces = [];
    const open = { b: 0, i: 0, u: 0 };
    let url = "";
    const add = raw => {
        decode(raw).split(/\r?\n/).forEach((line, n) => {
            if (n > 0)
                pieces.push({ br: true });
            for (const part of url ? [{ text: line, url: url }] : splitAddresses(line)) {
                if (part.text !== "")
                    pieces.push({ text: part.text, url: part.url ?? "", style: ["b", "i", "u"].filter(t => open[t] > 0) });
            }
        });
    };
    // An app that cut its own text may leave half a tag at the end
    const src = String(body ?? "").replace(/<\/?(?:a|b|i|u|p|br|img)(?:\s[^<>]*)?$/i, "");
    let last = 0;
    for (const m of findAll(src, TAG)) {
        add(src.slice(last, m.index));
        last = m.index + m[0].length;
        const closing = m[0][1] === "/";
        let name = m[0].match(/[a-zA-Z][a-zA-Z0-9]*/)[0].toLowerCase();
        name = { strong: "b", em: "i" }[name] ?? name;
        if (name in open) {
            open[name] = Math.max(0, open[name] + (closing ? -1 : 1));
        } else if (name === "a") {
            const href = m[0].match(/\shref\s*=\s*(?:"([^"]*)"|'([^']*)'|([^\s>]+))/i);
            const target = closing || !href ? "" : decode(href[1] ?? href[2] ?? href[3]).trim();
            url = linkKind(target) ? target : "";
        } else if (name === "br" || (closing && ["p", "div", "li"].includes(name))) {
            pieces.push({ br: true });
        }
    }
    add(src.slice(last));
    while (pieces.length && pieces[pieces.length - 1].br)
        pieces.pop();
    while (pieces.length && pieces[0].br)
        pieces.shift();
    return pieces;
}

function plain(body) {
    return parse(body).map(p => p.br ? "\n" : p.text).join("").trim();
}

// Safe markup for a Text with textFormat: Text.StyledText
function render(body) {
    return parse(body).map(p => {
        if (p.br)
            return "<br>";
        let out = escape(p.text);
        for (const tag of p.style)
            out = `<${tag}>${out}</${tag}>`;
        return p.url ? `<a href="${escape(p.url)}">${out}</a>` : out;
    }).join("");
}

function links(body) {
    return [...new Set(parse(body).filter(p => p.url).map(p => p.url))];
}

function findCode(text) {
    if (!CODE_WORDS.test(text))
        return "";
    const clean = text.replace(/[٠-٩]/g, d => d.charCodeAt(0) - 0x660).replace(URL_IN_TEXT, " ");
    const found = [];
    // Not part of a phone number, price, date or longer number, nor "error code 1234"
    for (const m of findAll(clean, /(^|[^\w+$€£.,:\/-]|\b[A-Z]-)(\d{3}[ -]\d{3}|\d{4,8})(?![\w\/:-]|[.,]\d| ?\d)/g)) {
        if (!/(?:error|status|exit|ending in|call|since|in)(?: code)?[ :#]*$/i.test(clean.slice(0, m.index + m[1].length)))
            found.push(m[2].replace(/\D/g, ""));
    }
    const all = [...new Set(found)];
    const six = all.filter(c => c.length === 6);
    return six.length === 1 ? six[0] : all.length === 1 ? all[0] : "";
}

function findFile(text) {
    const m = text.match(/(?:^|[\s:'"(])(?:file:\/\/)?(\/(?:home|tmp|run\/media|mnt|media)\/[^\n'"<>]*?\.[a-z0-9]{2,5})(?=$|[\s'").,])/i);
    return m && !/(?:^|\/)\.\.(?:\/|$)/.test(m[1]) ? m[1] : "";
}

// n: { appName, summary, body, hints, critical }
// kind: call | code | progress | meeting | file | music | mail | chat | ""
function classify(n) {
    const hints = n.hints ?? {};
    const category = String(hints.category ?? "").toLowerCase();
    const app = `${n.appName ?? ""} ${hints["desktop-entry"] ?? ""}`.toLowerCase();
    const body = plain(n.body);
    const text = `${n.summary ?? ""}\n${body}`;
    const urls = links(n.body);
    const rule = { kind: "", icon: "", sticky: !!n.critical, minTime: 0, transient: hints.transient === true || hints.transient === 1, progress: -1, extra: null };
    const is = (kind, icon, more) => Object.assign(rule, { kind: kind, icon: icon }, more ?? {});

    const value = Number(hints.value);
    if (hints.value !== undefined && hints.value !== null && value >= 0)
        rule.progress = Math.min(100, value);
    if (urls.length === 1)
        rule.extra = { kind: "link", value: urls[0] };

    if (/^call(?:\.incoming)?$/.test(category) || /^(?:incoming (?:\w+ )?call|مكالمة واردة)/i.test(n.summary ?? "") || /^incoming (?:\w+ )?call/i.test(body))
        return is("call", "call", { sticky: true });
    const code = findCode(text);
    if (code)
        return is("code", "password", { minTime: 15000, extra: { kind: "code", value: code } });
    if (rule.progress >= 0)
        return is("progress", "downloading");
    const meeting = urls.find(u => MEETING.test(u));
    if (meeting)
        return is("meeting", "video_call", { minTime: 20000, extra: { kind: "meeting", value: meeting } });
    if (/screenshot|screen ?cast|recording|download|saved|لقطة شاشة|تنزيل/i.test(text) || category === "transfer.complete") {
        const file = findFile(text);
        if (file)
            return is("file", "", { extra: { kind: "folder", value: file } });
    }
    if (category === "x-gnome.music" || /\b(?:spotify|rhythmbox|elisa|strawberry|amberol)\b/.test(app))
        return is("music", "music_note");
    if (/^email/.test(category) || /\b(?:thunderbird|geary|evolution|kmail)\b/.test(app))
        return is("mail", "mail");
    if (/^im\b/.test(category) || /\b(?:telegram|whatsapp|signal|discord|vesktop|slack|element)\b/.test(app))
        return is("chat", "chat");
    return rule;
}

// The buttons to show. Actions restored after a restart have nothing to invoke,
// and "default" is what a click on the card does.
function buttons(rule, actions) {
    const own = (actions ?? []).filter(a => typeof a.invoke === "function" && a.identifier !== "default" && a.text)
        .map(a => ({ kind: "action", value: a.identifier, text: a.text }));
    const extra = rule.extra;
    if (!extra || (own.length > 0 && extra.kind !== "code"))
        return own;
    return [{ kind: extra.kind, value: extra.value, text: "" }, ...own];
}
