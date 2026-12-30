// DndMute.js unit tests — run with `node tests/dnd_mute_test.js`
const fs = require("fs");
const vm = require("vm");
const ctx = {};
vm.createContext(ctx);
vm.runInContext(fs.readFileSync(__dirname + "/../shell/services/DndMute.js", "utf8").replace(/^\.pragma library\s*$/m, ""), ctx);

let failed = 0;
function eq(name, got, want) {
  const ok = JSON.stringify(got) === JSON.stringify(want);
  console.log(`  ${ok ? "PASS" : "FAIL"} ${name}${ok ? "" : `: got ${JSON.stringify(got)}, want ${JSON.stringify(want)}`}`);
  if (!ok) failed++;
}
const play = (id, app, muted = false) => ({ id, app, memory: `${app}||x`, capture: false, muted, age: 9999 });
const mic = (id, app) => ({ id, app, memory: `${app}||mic`, capture: true, muted: false });
// A small sound system: applies what the rules say, one step after the other
function world(apps) {
  const w = { streams: [], held: {}, applied: {}, dnd: false };
  w.step = change => {
    change(w);
    const r = ctx.plan(w.dnd, apps, w.streams, w.held, w.applied);
    for (const s of r.set) w.streams.find(x => x.id === s.id).muted = s.muted;
    w.held = r.held; w.applied = r.applied;
    return w.streams.filter(s => !s.capture).map(s => s.muted ? "-" : "+").join("");
  };
  return w;
}
const run = (apps, ...steps) => { const w = world(apps); return steps.map(s => w.step(s)); };
const on = w => { w.dnd = true; }, off = w => { w.dnd = false; };
const add = (...s) => w => { w.streams = [...w.streams, ...s]; };
const drop = id => w => { w.streams = w.streams.filter(s => s.id !== id); };

eq("names", [{ "application.process.binary": "/opt/Discord", "application.name": "WEBRTC VoiceEngine" }, { "application.name": "Brave" }, { "application.process.binary": ".firefox-wrapped" }, {}, undefined].map(ctx.appOf), ["discord", "brave", "firefox", "", ""]);
eq("only the chosen app, and back again", run(["a"], add(play(1, "a"), play(2, "b")), on, off), ["++", "-+", "++"]);
eq("a sound that starts meanwhile", run(["a"], on, add(play(1, "a")), off), ["", "-", "+"]);
eq("muted by hand before: stays muted", run(["a"], add(play(1, "a", true)), on, off), ["-", "-", "-"]);
eq("unmuted by hand meanwhile: stays on", run(["a"], add(play(1, "a")), on, w => { w.streams[0].muted = false; }, off), ["+", "-", "+", "+"]);
eq("a call is heard, and silence returns after it", run(["a"], add(play(1, "a")), on, add(mic(9, "a")), drop(9), off), ["+", "-", "+", "-", "+"]);
eq("another app's microphone changes nothing", run(["a"], add(play(1, "a"), mic(9, "b")), on), ["+", "-"]);
eq("closed while muted: heard when it opens again", run(["a"], add(play(1, "a")), on, drop(1), off, add(play(2, "a", true))), ["+", "-", "", "", "+"]);
eq("then a mute by hand is respected", (() => { const w = world(["a"]); w.step(add(play(1, "a"))); w.step(on); w.step(off); w.step(drop(1)); return w.step(add(play(2, "a", true))); })(), "-");
eq("two sounds of one app", run(["a"], add(play(1, "a"), play(2, "a")), on, off), ["++", "--", "++"]);
// The sound system brings a remembered mute back just after the stream appeared
const young = s => Object.assign(s, { age: 0 });
const lateMute = w => { const s = w.streams[w.streams.length - 1]; s.muted = true; s.age = 600; };
eq("a remembered mute that arrives late", run(["a"], add(play(1, "a")), on, drop(1), off, add(young(play(2, "a"))), lateMute), ["+", "-", "", "", "+", "+"]);
eq("late mute by hand: stays muted after", run(["a"], on, add(young(play(1, "a"))), lateMute, off), ["", "+", "-", "-"]);
eq("a new sound is muted once settled", run(["a"], on, add(young(play(1, "a"))), w => { w.streams[0].age = 150; }, off), ["", "+", "-", "+"]);
eq("a mute the shell did not notice is taken back too", ctx.plan(false, ["a"], [Object.assign(play(1, "a"), { age: 600 })], { "a||x": true }, {}), { set: [{ id: 1, muted: false }], held: {}, applied: { 1: false } });
eq("not before the sound system is done", ctx.plan(false, ["a"], [young(play(1, "a"))], { "a||x": true }, {}), { set: [], held: { "a||x": true }, applied: {} });
eq("nothing left behind", (() => { const w = world(["a"]); w.step(add(play(1, "a"), play(2, "a"))); w.step(on); w.step(off); return w.held; })(), {});
eq("the shell restarted while muted", ctx.plan(false, ["a"], [play(1, "a", true)], { "a||x": true }, {}).set, [{ id: 1, muted: false }]);
eq("an app taken off the list", (() => { const r = ctx.plan(true, [], [play(1, "a", true)], { "a||x": true }, { 1: true }); return [r.set, r.held]; })(), [[{ id: 1, muted: false }], {}]);
eq("damaged file", [null, 3, { apps: "x", held: 4, seen: [1, "a", "a"] }].map(ctx.clean), [{ apps: [], seen: [], held: {}, messages: false, senders: [] }, { apps: [], seen: [], held: {}, messages: false, senders: [] }, { apps: [], seen: ["a"], held: {}, messages: false, senders: [] }]);
const st = (app, ...names) => ({ app, names, capture: false });
eq("apps that send notifications", ctx.messengers([st("discord", "WEBRTC VoiceEngine"), st("mpv"), st("telegram-desktop"), st("", "x")], ["Discord", "Telegram Desktop", "Sadaf"], []), ["discord", "telegram-desktop"]);
eq("not while they play music or a video", ctx.messengers([st("brave"), st("discord")], ["Brave", "discord"], ["Brave"]), ["discord"]);
eq("no names, no match", ctx.messengers([st("a", undefined, "")], ["", undefined], []), []);
eq("saved choice", (({ messages, senders }) => [messages, senders])(ctx.clean({ messages: true, senders: ["Brave", 3] })), [true, ["Brave"]]);
process.exit(failed ? 1 : 0);
