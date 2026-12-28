#!/usr/bin/env bash
# Make a release: ./release.sh 2.2.0
# Moves CHANGELOG.md's [Unreleased] notes under the new version, writes
# shell/VERSION, commits, and tags. Nothing is pushed.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")"
die() { echo "release: $1" >&2; exit 1; }

new="${1:-}"
new="${new#v}"
[[ "$new" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || die "usage: ./release.sh X.Y.Z"
old=$(<shell/VERSION)
[[ "$new" != "$old" && "$(printf '%s\n' "$old" "$new" | sort -V | tail -n 1)" == "$new" ]] || die "$new is not newer than $old"
[[ "$(git branch --show-current)" == master ]] || die "switch to master first"
[[ -z "$(git status --porcelain)" ]] || die "commit or remove your changes first"
! git rev-parse -q --verify "refs/tags/v$new" >/dev/null || die "tag v$new already exists"

notes=$(awk '/^## \[Unreleased\]/{on=1; next} /^## /{on=0} on' CHANGELOG.md)
[[ "$notes" == *[![:space:]]* ]] || die "CHANGELOG.md has nothing under [Unreleased]"

sed -i "s/^## \[Unreleased\].*/## [Unreleased]\n\n## [$new] - $(date +%F)/" CHANGELOG.md
echo "$new" > shell/VERSION
git commit -q -m "release: v$new" -- CHANGELOG.md shell/VERSION
# verbatim: git would drop the "### Added" headings as comments
printf 'v%s\n%s\n' "$new" "$notes" | git tag -a "v$new" --cleanup=verbatim -F -
echo "Tagged v$new. To publish it: git push origin master:dev, and when the checks have merged it: git push origin v$new"
