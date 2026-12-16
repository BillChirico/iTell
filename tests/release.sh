#!/usr/bin/env bash
# Exercise the CI version calculation in a disposable repository.
set -euo pipefail
script="$PWD/tools/release-version.sh"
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
