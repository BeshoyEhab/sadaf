.pragma library

// Pure rules for the open windows and files in the launcher (Extras.qml);
// tested by tests/launcher_found_test.js.

const MAX_APPS = 3;
const MAX_WINDOWS = 3;
const MAX_FILES = 5;

function words(text) {
    return (text || "").toLowerCase().split(/\s+/).filter(w => w);
}

// windows: [{ address, title, appClass, workspace }]
// others: the text as typed in another keyboard layout; what fits those comes after
function matchWindows(windows, text, others) {
    if (words(text).join("").length < 2)
        return [];
    const found = [];
    for (const t of [text, ...(others || [])]) {
        const w = words(t);
        for (const x of windows) {
            const hay = `${x.title} ${x.appClass}`.toLowerCase();
            if (!found.includes(x) && w.every(word => hay.includes(word)))
                found.push(x);
        }
    }
    return found.slice(0, MAX_WINDOWS);
}

// What to run for these words, or null when it is too short to be useful.
// fd skips hidden files and what .gitignore lists.
function fileCommand(text, home) {
    const w = words(text);
    if (w.join("").length < 3)
        return null;
    const more = [];
    for (const word of w.slice(1))
        more.push("--and", word);
    return ["timeout", "3", "fd", "--color=never", "--absolute-path", "--ignore-case", "--fixed-strings", "--one-file-system",
        "--type=f", "--type=d", "--exclude=node_modules", "--max-results=300", ...more, "--", w[0], home];
}

// Best first: names that start with the text, then the least deep, then short.
function rankFiles(output, text) {
    const first = words(text)[0] || "";
    const depth = p => p.split("/").length;
    return output.split("\n").filter(l => l.startsWith("/")).map(line => {
        const folder = line.endsWith("/");
        const path = folder ? line.slice(0, -1) : line;
        const cut = path.lastIndexOf("/");
        return { path: path, folder: folder, name: path.slice(cut + 1), parent: path.slice(0, cut) || "/" };
    }).sort((a, b) => b.name.toLowerCase().startsWith(first) - a.name.toLowerCase().startsWith(first)
        || depth(a.path) - depth(b.path) || a.name.length - b.name.length || (a.path < b.path ? -1 : 1)).slice(0, MAX_FILES);
}

const ICONS = {
    "image-x-generic": "png jpg jpeg gif webp svg bmp avif heic",
    "video-x-generic": "mp4 mkv webm mov avi",
    "audio-x-generic": "mp3 flac ogg opus wav m4a",
    "package-x-generic": "zip tar gz xz zst 7z rar",
    "application-pdf": "pdf",
    "x-office-document": "doc docx odt rtf",
    "x-office-spreadsheet": "xls xlsx ods csv",
    "x-office-presentation": "ppt pptx odp"
};

function iconFor(file) {
    if (file.folder)
        return "folder";
    const ext = file.name.includes(".") ? file.name.split(".").pop().toLowerCase() : "";
    for (const icon in ICONS)
        if (ICONS[icon].split(" ").includes(ext))
            return icon;
    return "text-x-generic";
}

// The app search is fuzzy and nearly always returns something. An app belongs on
// top when its texts have every word, or when it was picked for this text before.
function belongs(app, texts, picked) {
    if (picked && picked[app.id] > 0)
        return true;
    const hay = [app.name, app.genericName, ...Array.from(app.keywords || [])].join(" ").toLowerCase();
    return texts.some(text => words(text).every(w => hay.includes(w)));
}

// Real app matches, open windows, files, then the app search's guesses.
function mix(apps, windows, files, text, picked, others) {
    if (!windows.length && !files.length)
        return apps;
    const sure = apps.filter(a => belongs(a, [text, ...(others || [])], picked)).slice(0, MAX_APPS);
    return [...sure, ...windows, ...files, ...apps.filter(a => !sure.includes(a))];
}
