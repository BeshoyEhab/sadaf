.pragma library

// Which apps use the microphone, the camera or the screen, from what PipeWire tells:
//   nodes: [{ id, name, type: "media.class", app, binary, appId, role }]
//   links: [{ source, target }], ids of nodes
// Only a linked stream counts: an app may keep one open without using it.

var KINDS = ["microphone", "camera", "screen"];

function isCamera(node) {
    return node.role === "Camera" || /^(v4l2|libcamera)_/.test(node.name || "");
}

// What the source of a link gives away, or "" for sound that is only played
function kindOf(source, target) {
    if (target.type === "Stream/Input/Audio")
        return /^Audio\/(Source|Duplex)/.test(source.type || "") ? "microphone" : "";
    if (target.type === "Stream/Input/Video")
        return isCamera(source) ? "camera" : "screen";
    return "";
}

// The names to look an app up by, best first
function namesOf(node) {
    return [node.appId, node.binary, node.app, node.name].filter(function (n) { return !!n; });
}

function fromPipewire(nodes, links) {
    var byId = {};
    nodes.forEach(function (n) { byId[n.id] = n; });
    var uses = [];
    links.forEach(function (l) {
        var source = byId[l.source], target = byId[l.target];
        if (!source)
            return;
        var kind = target ? kindOf(source, target) : "";
        // The desktop portal offers a screen; who takes it is not always told
        if (!kind && /^xdph-/.test(source.name || ""))
            kind = "screen";
        if (!kind)
            return;
        uses.push({ kind: kind, names: target ? namesOf(target) : [], own: /^caelestia-shell/.test((target && target.name) || "") });
    });
    return uses;
}

// Programs that have a camera open, by the name of their process. PipeWire opens one for the
// apps that ask it, and those are known by their streams.
function fromCameras(processes, uses) {
    var viaPipewire = uses.some(function (u) { return u.kind === "camera"; });
    return processes.filter(function (p) { return !(viaPipewire && /^(pipewire|wireplumber)$/.test(p)); })
        .map(function (p) { return { kind: "camera", names: /^(pipewire|wireplumber)$/.test(p) ? [] : [p], own: false }; });
}

// By kind, each app once, the shell itself last. `label` gives the name people know.
function summary(uses, label) {
    return KINDS.map(function (kind) {
        var apps = [];
        var own = false;
        uses.forEach(function (u) {
            if (u.kind !== kind)
                return;
            if (u.own) {
                own = true;
                return;
            }
            var name = label(u.names);
            if (apps.indexOf(name) < 0)
                apps.push(name);
        });
        return { kind: kind, apps: apps.sort(), own: own };
    });
}
