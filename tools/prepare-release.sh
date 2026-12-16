#!/usr/bin/env bash
# Prepare a local release in a clean CI checkout. The workflow tests it before pushing.
set -euo pipefail
version=${1:?Expected a version}
[[ $version =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || { echo "Invalid version: $version" >&2; exit 1; }
tag="v$version"

# A retry after the atomic push must reuse the release for this exact source.
if target=$(git rev-parse --verify --quiet "refs/tags/$tag^{commit}"); then
    source=$(git rev-parse HEAD)
    if [[ $target != "$source" && $(git rev-parse "$target^") != "$source" ]]; then
        echo "$tag belongs to another change. Refusing to move it." >&2
        exit 1
    fi
    git checkout --detach "$target"
    exit 0
fi

git diff --exit-code HEAD -- "Bill's Chat.toc" README.md
sed -i "s/^## Version: .*/## Version: $version/" "Bill's Chat.toc"
sed -i "1s/^# Bill's Chat .*/# Bill's Chat $version/" README.md
git commit -m "chore(release): $tag" -- "Bill's Chat.toc" README.md
git tag -a "$tag" -m "Bill's Chat $tag"
