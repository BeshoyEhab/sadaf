const fs = require("fs");
const vm = require("vm");
function eq(a, b, msg) {
  if (JSON.stringify(a) !== JSON.stringify(b)) throw new Error(`FAIL: ${msg}\n  got  ${JSON.stringify(a)}\n  want ${JSON.stringify(b)}`);
  console.log("  ok " + msg);
}
const c = {};
vm.createContext(c);
vm.runInContext(fs.readFileSync(__dirname + "/../shell/services/AppStreams.js", "utf8").replace(/^\.pragma library\s*$/m, ""), c);
const out = p => ({ "media.class": "Stream/Output/Audio", ...p }), mic = p => ({ "media.class": "Stream/Input/Audio", ...p });

eq([c.kind(out({})), c.kind(mic({})), c.kind({ "media.class": "Audio/Sink" }), c.kind(undefined)], ["playing", "recording", "", ""], "apps that play and record");
eq([c.kind(mic({ "node.virtual": true })), c.kind(mic({ "stream.monitor": "true" })), c.kind(out({ "node.link-group": "filter-1" }))], ["", "", ""], "no helpers, level meters or effect chains");
eq([c.kind(mic({ "node.name": "caelestia-shell-mic" })), c.kind(mic({ "application.id": "org.PulseAudio.pavucontrol" }))], ["", ""], "not the shell itself, nor the meters of pavucontrol");
eq(c.kind(mic({ "stream.capture.sink": "true" })), "", "recording the speakers is not the microphone");
eq(c.names({ "application.name": "WEBRTC VoiceEngine", "application.process.binary": "Discord", "node.name": "WEBRTC VoiceEngine" }), ["Discord"], "Discord by its program");
eq(c.names({ "application.name": "Chromium", "application.process.binary": "ferdium" }), ["ferdium"], "an Electron app that says Chromium");
eq(c.names({ "application.name": "Firefox", "application.process.binary": "firefox" }), ["Firefox", "firefox"], "one with a good name");
eq([c.names({ "application.name": "Chromium" }), c.names({})], [["Chromium"], []], "nothing better, and nothing at all");
eq([c.title({ "media.name": "A song - YouTube" }, "Firefox"), c.title({ "media.name": "AudioStream" }, "Firefox"), c.title({ "media.name": "firefox" }, "Firefox"), c.title({}, "x")], ["A song - YouTube", "", "", ""], "a title only when it says something");
