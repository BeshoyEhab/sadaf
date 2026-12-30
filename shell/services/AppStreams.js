.pragma library

// Which sound streams belong to apps, and what to call them. The same choice as "Applications" in
// pavucontrol: no helpers, level meters or parts of an effect chain. Tested in tests/app_streams_test.js.

// What says nothing about the app
var NO_NAME = /^(webrtc voiceengine|electron|python[\d.]*|java|node|pw-cat|gst-launch.*|wine.*|chromium( input)?|pipewire.*)$/i;
var NO_TITLE = /^(audio ?stream|playback( stream)?|play ?stream|rec ?stream|record(ing)?( stream)?|audio-?src|audio|input|output|pulse|-)$/i;

function yes(value) {
    return value === true || value === "true" || value === "1";
}

// "playing", "recording" or "" for what is not shown
function kind(props) {
    if (!props || yes(props["node.virtual"]) || yes(props["stream.monitor"]) || props["node.link-group"])
        return "";
    if (/pavucontrol/i.test(props["application.id"] || "") || /^caelestia-shell/.test(props["node.name"] || ""))
        return "";
    if (props["media.class"] === "Stream/Output/Audio")
        return "playing";
    // One that records the speakers does not use the microphone
    return props["media.class"] === "Stream/Input/Audio" && !yes(props["stream.capture.sink"]) ? "recording" : "";
}

// Names to look the app up by, the best to show first
function names(props) {
    var all = [props["application.name"], props["application.process.binary"], props["pipewire.access.portal.app_id"], props["application.id"], props["node.name"]]
        .filter(function (n) { return !!n; });
    var good = all.filter(function (n) { return !NO_NAME.test(n); });
    return good.length > 0 ? good : all.slice(0, 1);
}

// The song, page or call, when the stream tells
function title(props, name) {
    var text = String(props["media.name"] || "").trim();
    return !text || NO_TITLE.test(text) || text.toLowerCase() === String(name || "").toLowerCase() || text === props["application.name"] ? "" : text;
}
