#!/usr/bin/env bash
# Exercise the CI version calculation in a disposable repository.
set -euo pipefail
tools="$PWD/tools"
script="$tools/release-version.sh"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
cd "$work"
git init -q
git config user.name Fixture
git config user.email fixture@example.invalid

for tag in v1.3.0 v2.0.0 v2.0.1 v2.2.2; do
    git commit -q --allow-empty -m "Release $tag"
    git tag -a "$tag" -m "$tag"
done
git commit -q --allow-empty -m "Restart versioning"
bash "$script" seed
[[ $(git tag --points-at HEAD) == ci-v1.0.0 ]]
[[ $(bash "$script" next 1.0.0) == 1.0.0 ]]

# The next build should count from the latest release even with higher old tags.
git commit -q --allow-empty -m "Release after reset"
git tag -a v1.0.1 -m v1.0.1
git commit -q --allow-empty -m "fix: follow-up"
bash "$script" seed
[[ $(git rev-parse ci-v1.0.1) == $(git rev-parse HEAD^) ]]
[[ $(bash "$script" next 1.0.2) == 1.0.2 ]]
[[ $(bash "$script" next 1.3.0) == 1.3.1 ]]
[[ $(bash "$script" next 2.0.0) == 2.0.2 ]]
git tag -a v1.0.2 -m "Retry this release"
[[ $(bash "$script" next 1.0.2) == 1.0.2 ]]
echo "release: version reset, subsequent release, reserved tags and retry passed"

# Release a real set of notes at the final version after skipping a reserved tag.
mkdir src
echo '## Version: 1.0.2' > iTell.toc
echo '# iTell 1.0.2' > README.md
cat > CHANGELOG.md <<'EOF'
# iTell changelog

## Unreleased

- Type /itell changelog to read "What's new".
- Keep 100% of your settings.

## v1.0.2 - 2026-01-02

- Fixed the sidebar.
EOF
lua5.1 "$tools/changelog.lua" generate
notes=$(lua5.1 "$tools/changelog.lua" latest)
[[ $notes == *"sidebar"* && $notes != *"100%"* ]]
git add iTell.toc README.md CHANGELOG.md src/Changelog.lua
git commit -q -m "feat: show changes"
source_commit=$(git rev-parse HEAD)
version=$(bash "$script" next 1.3.0)
today=$(date -u +%F)
bash "$tools/prepare-release.sh" "$version"
grep -Fxq "## v1.3.1 - $today" CHANGELOG.md || { echo "Missing dated release notes" >&2; exit 1; }
[[ $(git rev-parse 'v1.3.1^{commit}') == "$(git rev-parse HEAD)" && -z $(git status --porcelain) ]]
lua5.1 "$tools/changelog.lua" check
lua5.1 - <<'EOF'
local ns = {}
assert(loadfile("src/Changelog.lua"))("iTell", ns)
local current, previous = unpack(ns.changelog)
assert(#ns.changelog == 2 and current.version == "1.3.1")
assert(current.changes[1] == [[Type /itell changelog to read "What's new".]])
assert(current.changes[2] == "Keep 100% of your settings.")
assert(previous.version == "1.0.2" and previous.date == "2026-01-02")
assert(previous.changes[1] == "Fixed the sidebar.")
EOF
notes=$(lua5.1 "$tools/changelog.lua" latest)
[[ $notes == *"100%"* && $notes != *"sidebar"* && $notes != *"Unreleased"* && $notes != *"show changes"* ]]

# A retry must reuse the tagged notes. With no authored bullets, use only
# first-parent subjects since the previous release, treated as literal data.
git checkout -q --detach "$source_commit"
bash "$tools/prepare-release.sh" "$version"
[[ $(git rev-parse HEAD) == "$(git rev-parse 'v1.3.1^{commit}')" ]]
git checkout -q -b topic
git commit -q --allow-empty -m "topic detail"
git checkout -q --detach v1.3.1
git merge -q --no-ff -m 'Update "quote" handling and $(touch unexpected)' topic
git commit -q --allow-empty -m "  docs: update listing"
tags=$(git tag)
bash "$tools/prepare-release.sh" 1.3.2
lua5.1 "$tools/changelog.lua" check
notes=$(lua5.1 "$tools/changelog.lua" latest)
[[ $notes == *"update listing"* && $notes == *'$(touch unexpected)'* && ! -e unexpected ]]
[[ $notes != *"topic detail"* && $notes != *"100%"* && $notes != *"chore(release)"* ]]
[[ $(git tag | grep -Fvx v1.3.2) == "$tags" ]]

git commit -q --allow-empty --allow-empty-message -m ""
bash "$tools/prepare-release.sh" 1.3.3
notes=$(lua5.1 "$tools/changelog.lua" latest)
[[ $notes == *"Maintenance"* && $notes != *"update listing"* ]]
echo '-- stale' >> src/Changelog.lua
if lua5.1 "$tools/changelog.lua" check 2>/dev/null; then
    echo "Stale in-game notes passed checks" >&2
    exit 1
fi
lua5.1 "$tools/changelog.lua" generate
git diff --exit-code
echo "release: dated notes, in-game history, latest release text, retries and fallback subjects passed"
