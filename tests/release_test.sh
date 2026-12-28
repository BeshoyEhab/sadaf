#!/usr/bin/env bash
# release.sh keeps the version file, the changelog and the tag in step, and
# refuses instead of making half a release. Works on a scratch repo.
DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PASS=0; FAIL=0
check() { if eval "$2"; then echo "  PASS $1"; PASS=$((PASS+1)); else echo "  FAIL $1"; FAIL=$((FAIL+1)); fi; }
T="$(mktemp -d)"; trap 'rm -rf "$T"' EXIT
export GIT_CONFIG_GLOBAL="$T/gitconfig" GIT_CONFIG_SYSTEM=/dev/null HOME="$T"
git config --global user.name t; git config --global user.email t@example.com; git config --global init.defaultBranch master
R="$T/repo"; mkdir -p "$R/shell"; cd "$R" || exit 1
cp "$DIR/release.sh" "$DIR/install.sh" .; echo 1.9.0 > shell/VERSION
printf '# Changelog\n\n## [Unreleased]\n\n### Added\n- New thing\n\n## [1.9.0] - 2026-01-01\n- Old thing\n' > CHANGELOG.md
git init -q; git add -A; git commit -qm start; start=$(git rev-parse HEAD)
refuses() { local out; out=$(./release.sh "$2" 2>&1) && return 1; [[ "$out" == *"$1"* && "$(git rev-parse HEAD)" == "$start" && -z "$(git tag)" ]]; }

check "refuses a malformed version" 'refuses usage 2.0'
check "refuses an older version" 'refuses "not newer" 1.8.9'
check "refuses the same version" 'refuses "not newer" 1.9.0'
touch stray; check "refuses with uncommitted changes" 'refuses "commit or remove" 1.10.0'; rm stray
git switch -qc other; check "refuses off master" 'refuses "switch to master" 1.10.0'; git switch -q master

./release.sh v1.10.0 >/dev/null; rc=$?
check "makes the release (1.10 is newer than 1.9)" '[[ $rc -eq 0 && "$(<shell/VERSION)" == 1.10.0 && -z "$(git status --porcelain)" ]]'
check "the tag is on the release commit" '[[ "$(git rev-parse "v1.10.0^{commit}")" == "$(git rev-parse HEAD)" ]]'
check "the tag carries the notes with headings, and only the new ones" 'n=$(git tag -l --format="%(contents)" v1.10.0); [[ "$n" == *"### Added"*"New thing"* && "$n" != *"Old thing"* ]]'
check "the notes moved under the version" '[[ "$(grep "^## " CHANGELOG.md | paste -sd"|")" == "## [Unreleased]|## [1.10.0] - $(date +%F)|## [1.9.0] - 2026-01-01" ]]'
check "install.sh --version on a release" '[[ "$(./install.sh --version)" == "custom-caelestia 1.10.0" ]]'
echo x > x; git add x; git commit -qm x
check "install.sh --version after a release" '[[ "$(./install.sh --version)" =~ ^custom-caelestia\ 1\.10\.0\ \(\+1\ changes,\ [0-9a-f]+\)$ ]]'
check "refuses an empty changelog" '! ./release.sh 1.11.0 >/dev/null 2>&1 && [[ "$(<shell/VERSION)" == 1.10.0 ]]'
V=$(<"$DIR/shell/VERSION")
check "this repo: the version is in the changelog" '[[ "$V" == 2.0.3 ]] || grep -qF "## [$V]" "$DIR/CHANGELOG.md"'
echo "RESULT: $PASS passed, $FAIL failed"; [[ "$FAIL" -eq 0 ]]
