// NotifRules.js unit tests — run with `node tests/notif_rules_test.js`
const fs = require("fs");
const vm = require("vm");
const ctx = {};
vm.createContext(ctx);
// Not in Qt's JavaScript
vm.runInContext("delete String.prototype.matchAll; delete String.prototype.replaceAll; delete Object.fromEntries; delete Array.prototype.flat; delete Array.prototype.flatMap; delete Array.prototype.at;", ctx);
vm.runInContext(fs.readFileSync(__dirname + "/../shell/services/NotifRules.js", "utf8").replace(/^\.pragma library\s*$/m, ""), ctx);

let failed = 0;
function eq(name, got, want) {
  const ok = JSON.stringify(got) === JSON.stringify(want);
  console.log(`  ${ok ? "PASS" : "FAIL"} ${name}${ok ? "" : `: got ${JSON.stringify(got)}, want ${JSON.stringify(want)}`}`);
  if (!ok) failed++;
}
const { render, plain, links, linkKind } = ctx;
const rule = (summary, body = "", more = {}) => ctx.classify({ appName: "App", summary, body, ...more });
const code = (s, b) => (r => r.kind === "code" ? r.extra.value : "")(rule(s, b));

eq("plain text is left alone", render("5 < 6 & a * b_c_d"), "5 &lt; 6 &amp; a * b_c_d");
eq("a link shows its name", render('See <a href="https://x.org/a?b=1&amp;c=2">the log</a>.'), 'See <a href="https://x.org/a?b=1&amp;c=2">the log</a>.');
eq("single quotes, other attributes", links("<A class=x HREF='https://x.org'>go</A>"), ["https://x.org"]);
for (const bad of ["javascript:alert(1)", "file:///etc/passwd", "steam://run/1", "data:text/html,x", "/bin/sh", "https://", "https://a b"])
  eq(`never a link: ${bad}`, [linkKind(bad), render(`<a href="${bad}">x</a>`)], ["", "x"]);
eq("mail", linkKind("mailto:a@b.c"), "mail");
eq("a link cannot break out of its quotes", render(`<a href='https://x.org/"><img src=y'>k</a>`).includes("<img"), false);
eq("other tags go, their text stays", render("<img src='x'/><b>Hi</b> <font color=red>you</font><script>z</script>"), "<b>Hi</b> youz");
eq("unclosed tags are closed", render("<b>Hi"), "<b>Hi</b>");
eq("half a tag at the end is not shown", render('Read <a href="https://exam'), "Read ");
eq("lines", render("a\nb<br/>c<p>d</p>"), "a<br>b<br>cd");
eq("a bare address, not its full stop", render("Go to https://x.org/a."), 'Go to <a href="https://x.org/a">x.org/a</a>.');
eq("brackets", [links("(see https://x.org/a)"), links("https://x.org/a_(b)")], [["https://x.org/a"], ["https://x.org/a_(b)"]]);
eq("www", links("www.x.org"), ["https://www.x.org"]);
eq("long addresses are cut on screen only", [plain("https://x.org/" + "a".repeat(80)).length, links("https://x.org/" + "a".repeat(80))[0].length], [40, 94]);
eq("an address inside a link stays one link", links('<a href="https://x.org">https://y.org</a>'), ["https://x.org"]);
eq("empty", [render(""), render(undefined), plain(null), links("")], ["", "", "", []]);
eq("entities", plain("&lt;b&gt; &#39;x&#x27; &unknown; &#0;"), "<b> 'x' &unknown;");

eq("code", code("Google", "G-482913 is your Google verification code."), "482913");
eq("code: split", code("Bank", "Your one-time code: 482 913"), "482913");
eq("code: four digits, arabic", [code("Bank", "رمز التحقق 4829"), code("Bank", "رمز التحقق الخاص بك هو ٤٨٢٩١٣")], ["4829", "482913"]);
eq("code: next to other numbers", code("Shop", "Your login code is 123456. Valid for 10 minutes. Order 9912"), "123456");
eq("not a code", ["Error code 1234", "Meeting moved to 2027", "Call +201234567890", "Use code SAVE2024", "Your verification code expires in 1440 minutes", "Verification code sent to number ending in 4821", "Your code is ready at 12:3045"].map(b => code("App", b)), ["", "", "", "", "", "", ""]);

const kind = (...a) => (r => [r.kind, r.sticky, r.minTime])(rule(...a));
eq("call", [kind("Sara", "", { hints: { category: "call.incoming" } }), kind("Incoming video call", "Sara"), kind("Missed call", "Sara")], [["call", true, 0], ["call", true, 0], ["", false, 0]]);
eq("urgent stays", rule("Battery low", "", { critical: true }).sticky, true);
eq("progress", [rule("x", "", { hints: { value: 0 } }).progress, rule("x", "", { hints: { value: 140 } }).progress, rule("x").progress], [0, 100, -1]);
eq("meeting", [kind("Standup", "Starts now https://meet.google.com/abc-defg-hij")[0], kind("Standup", "https://us02web.zoom.us/j/123?pwd=x")[0], kind("x", "https://zoom.us.evil.org/j/1")[0]], ["meeting", "meeting", ""]);
eq("file", [rule("Screenshot saved", "Saved to /home/me/My Pics/a b.png").extra, rule("Download", "/home/me/../x.png").extra, rule("Look", "/home/me/a.png").extra], [{ kind: "folder", value: "/home/me/My Pics/a b.png" }, null, null]);
eq("song, mail, chat", [kind("Song", "", { appName: "Spotify" })[0], kind("Hi", "", { hints: { category: "email.arrived" } })[0], kind("Sara", "Hi", { hints: { "desktop-entry": "org.telegram.desktop" } })[0]], ["music", "mail", "chat"]);
eq("transient", [rule("x", "", { hints: { transient: true } }).transient, rule("x").transient], [true, false]);

const act = (identifier, text) => ({ identifier, text, invoke() {} });
const labels = (r, a) => ctx.buttons(r, a).map(b => `${b.kind}:${b.value}`);
eq("one link, no buttons: open link", labels(rule("x", "https://x.org"), []), ["link:https://x.org"]);
eq("the default action is the card itself", labels(rule("x", "https://x.org"), [act("default", "Open")]), ["link:https://x.org"]);
eq("the app's buttons win", labels(rule("x", "https://x.org"), [act("reply", "Reply")]), ["action:reply"]);
eq("two links: none", labels(rule("x", "https://x.org https://y.org"), []), []);
eq("a code is always offered", labels(rule("x", "Your code is 482913"), [act("read", "Mark as read")]), ["code:482913", "action:read"]);
eq("restored buttons do nothing, so none", labels(rule("x"), [{ identifier: "reply", text: "Reply" }]), []);
const t = Date.now(); render("<a ".repeat(20000)); plain("www." + ".".repeat(50000)); rule("saved", "/home/" + "a ".repeat(20000));
eq("a huge body is quick", Date.now() - t < 1000, true);
process.exit(failed ? 1 : 0);
