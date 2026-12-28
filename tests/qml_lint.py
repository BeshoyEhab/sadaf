#!/usr/bin/env python3
"""Lint the shell's QML with qmllint and fail on problems that break at runtime.

qmllint does not know Quickshell's `qs.*` modules, so the files are copied to a
scratch folder with a generated qmldir in each directory. Style warnings are
ignored. Known problems live in qml_lint_known.txt; anything not listed fails.

  tests/qml_lint.py            check
  tests/qml_lint.py --update   rewrite the known list (review the diff!)
"""
import collections, json, os, re, shutil, subprocess, sys, tempfile
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

REPO = Path(__file__).resolve().parent.parent
SHELL = Path(os.environ.get("QML_LINT_SHELL", REPO / "shell"))
KNOWN = Path(os.environ.get("QML_LINT_KNOWN", REPO / "tests/qml_lint_known.txt"))
PLUGIN = Path(os.environ.get("QML_LINT_PLUGIN", REPO / "build/qml"))
SKIP_DIRS = {"upstream", "plugin", "nix", "extras", "scripts", ".github"}
# Matters of taste. Every other category fails, including ones Qt adds later.
STYLE = {
    "id-shadows-member", "block-scope-var-declaration", "confusing-expression-statement",
    "redundant-optional-chaining", "equality-type-coercion", "unused-imports",
    "property-override", "signal-handler-name-clash", "renamed-type",
}
# Quickshell registers these in ways qmllint cannot see.
NOT_REAL = re.compile(r"PostReloadHook was not found|not declared as singleton in qmldir but using pragma Singleton")


def qmllint():
    for path in ("/usr/lib/qt6/bin/qmllint", shutil.which("qmllint6"), shutil.which("qmllint")):
        if path and os.path.exists(path):
            return path
    sys.exit("qmllint not found (Arch: qt6-declarative)")


# --bare plus this order: otherwise an installed Caelestia plugin wins over the
# one just built, and the check describes last week's plugin.
QT_QML = os.environ.get("QT_QML_DIR", "/usr/lib/qt6/qml")


def make_tree(out):
    root = out / "qs"
    dirs = collections.defaultdict(list)
    for src in SHELL.rglob("*"):
        rel = src.relative_to(SHELL)
        if src.suffix not in (".qml", ".js", ".mjs") or rel.parts[0] in SKIP_DIRS:
            continue
        dst = root / rel
        dst.parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(src, dst)
        if src.suffix == ".qml" and src.stem[0].isupper():
            dirs[dst.parent].append(dst)
    for folder, files in dirs.items():
        lines = ["module " + ".".join(("qs",) + folder.relative_to(root).parts)]
        for f in sorted(files):
            single = re.search(r"^pragma Singleton", f.read_text(), re.M)
            lines.append(f"{'singleton ' if single else ''}{f.stem} 1.0 {f.name}")
        (folder / "qmldir").write_text("\n".join(lines) + "\n")
    return root


def lint(files, out):
    cmd = [qmllint(), "--ignore-settings", "--json", "-", "--bare",
           "-I", str(out), "-I", str(PLUGIN), "-I", QT_QML, *map(str, files)]
    run = subprocess.run(cmd, capture_output=True, text=True)
    try:
        return json.loads(run.stdout)["files"]
    except ValueError:
        sys.exit(f"qmllint failed ({run.returncode}): {run.stderr[-2000:]}")


def undefined_name(w, text):
    """An unqualified name is only a real problem if nothing in the file declares it."""
    if w.get("suggestions"):
        return None
    line = text.split("\n")[w["line"] - 1]
    name = re.match(r"\w+", line[w["column"] - 1:])
    if not name or re.search(rf"\b(function|signal|id:|property\s+[\w<>.]+)\s*{name[0]}\b", text):
        return None
    return name[0]


def problems(root, out):
    files = sorted(root.rglob("*.qml"))
    n = min(4, os.cpu_count() or 1, len(files))
    with ThreadPoolExecutor(n) as pool:
        results = [f for part in pool.map(lambda i: lint(files[i::n], out), range(n)) for f in part]
    if len(results) != len(files):
        sys.exit(f"qmllint reported {len(results)} of {len(files)} files")
    for f in results:
        path = Path(f["filename"])
        rel, text = path.relative_to(root), path.read_text()
        for w in f["warnings"]:
            kind = w.get("id") or w["type"]
            message = w["message"].strip().split("\n")[0]
            if kind in STYLE or NOT_REAL.search(message):
                continue
            if kind == "unqualified":
                name = undefined_name(w, text)
                if not name:
                    continue
                message = f'"{name}" is not defined (missing import?)'
            yield f"{rel}\t{kind}\t{message}", w.get("line", 0)


def main():
    if not (PLUGIN / "Caelestia").is_dir():
        sys.exit(f"The built plugin is needed first: {PLUGIN}/Caelestia (run ./install.sh --build)")
    with tempfile.TemporaryDirectory() as tmp:
        out = Path(tmp).resolve()
        root = make_tree(out)
        found = sorted(problems(root, out))
    if "--update" in sys.argv:
        old = [l for l in KNOWN.read_text().splitlines() if l.startswith("#")] if KNOWN.exists() else []
        KNOWN.write_text("\n".join(old + [k for k, _ in found]) + "\n")
        print(f"{len(found)} known problems written to {KNOWN}")
        return 0
    known = collections.Counter(l for l in KNOWN.read_text().splitlines() if l and not l.startswith("#"))
    new = []
    for key, line in found:
        if known[key] > 0:
            known[key] -= 1
        else:
            new.append((key, line))
    for key, line in new:
        rel, kind, message = key.split("\t")
        print(f"shell/{rel}:{line}: {message} [{kind}]")
        if os.environ.get("GITHUB_ACTIONS"):
            print(f"::error file=shell/{rel},line={line}::{message} [{kind}]")
    fixed = sum(known.values())
    if fixed:
        print(f"{fixed} known problems are gone; run tests/qml_lint.py --update to drop them from the list")
    print(f"{len(new)} new problems, {len(found) - len(new)} known")
    return 1 if new else 0


if __name__ == "__main__":
    sys.exit(main())
