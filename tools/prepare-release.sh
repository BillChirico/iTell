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

files=(iTell.toc README.md CHANGELOG.md src/Changelog.lua)
git diff --exit-code HEAD -- "${files[@]}"
previous=$(git describe --first-parent --abbrev=0 --match 'v[0-9]*.[0-9]*.[0-9]*')
git log --first-parent --reverse --format=%s "$previous..HEAD" |
    lua5.1 "$(dirname "$0")/changelog.lua" release "$version"
sed -i "s/^## Version: .*/## Version: $version/" iTell.toc
sed -i "1s/^# iTell .*/# iTell $version/" README.md
git commit -m "chore(release): $tag" -- "${files[@]}"
git tag -a "$tag" -m "iTell $tag"
