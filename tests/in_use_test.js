const fs = require("fs");
const vm = require("vm");
const ctx = { console };
vm.createContext(ctx);
// What Qt's JavaScript does not have
vm.runInContext("delete Array.prototype.flat; delete Array.prototype.flatMap; delete Object.fromEntries; delete String.prototype.replaceAll; delete String.prototype.matchAll;", ctx);
vm.runInContext(fs.readFileSync(__dirname + "/../shell/services/InUse.js", "utf8").replace(/^\.pragma library\s*$/m, ""), ctx);
const U = ctx;
function eq(a, b, msg) {
  if (JSON.stringify(a) !== JSON.stringify(b)) throw new Error(`FAIL: ${msg}\n  got  ${JSON.stringify(a)}\n  want ${JSON.stringify(b)}`);
  console.log("  ok " + msg);
}
const nodes = [
  { id: 1, name: "alsa_input.pci", type: "Audio/Source" },
  { id: 2, name: "alsa_output.pci", type: "Audio/Sink" },
  { id: 3, name: "WEBRTC VoiceEngine", type: "Stream/Input/Audio", app: "WEBRTC VoiceEngine", binary: "Discord" },
  { id: 4, name: "caelestia-shell", type: "Stream/Input/Audio" },
  { id: 5, name: "caelestia-shell-mic", type: "Stream/Input/Audio" },
  { id: 6, name: "xdph-streaming-1", type: "Video/Source" },
  { id: 7, name: "webrtc", type: "Stream/Input/Video", app: "Browser" },
  { id: 8, name: "v4l2_input.usb", type: "Video/Source", role: "Camera" },
  { id: 9, name: "test-mic", type: "Audio/Source/Virtual" },
  { id: 10, name: "music", type: "Stream/Output/Audio", app: "Player" },
];
const label = names => names[0] || "An app";
const look = (links, cameras) => {
  const uses = U.fromPipewire(nodes, links);
  return U.summary(uses.concat(U.fromCameras(cameras || [], uses)), label);
};
const none = kind => ({ kind, apps: [], own: false });
eq(look([]), ["microphone", "camera", "screen"].map(none), "an open stream without a source is not in use");
eq(look([{ source: 1, target: 3 }])[0], { kind: "microphone", apps: ["Discord"], own: false }, "the program's name comes before the stream's");
eq(look([{ source: 9, target: 3 }])[0].apps, ["Discord"], "a virtual microphone counts");
eq(look([{ source: 2, target: 3 }, { source: 2, target: 4 }, { source: 10, target: 2 }]), ["microphone", "camera", "screen"].map(none), "recording or playing the sound of the speakers is not the microphone");
eq(look([{ source: 1, target: 5 }])[0], { kind: "microphone", apps: [], own: true }, "the shell's own visualiser is told apart");
eq(look([{ source: 6, target: 7 }])[2].apps, ["Browser"], "a shared screen");
eq(look([{ source: 6, target: 99 }])[2].apps, ["An app"], "a shared screen without a known taker still shows");
eq(look([{ source: 8, target: 7 }], ["pipewire"])[1].apps, ["Browser"], "a camera through PipeWire has the app's name, not PipeWire's");
eq(look([], ["pipewire"])[1].apps, ["An app"], "PipeWire alone is an unknown app");
eq(look([], ["cheese", "cheese", "obs"])[1].apps, ["cheese", "obs"], "each app once");
eq(look([{ source: 99, target: 3 }])[0].apps, [], "a source that is gone is ignored");
console.log("in_use_test: all assertions passed");
