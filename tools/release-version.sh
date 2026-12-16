#!/usr/bin/env bash
set -euo pipefail
last_old_tag=v2.2.2

case "${1:-}" in
    seed)
        # Git Semantic Version chooses the highest matching tag. Give it only
        # the nearest release on main, using a prefix local to the build job.
        tag=$(git describe --first-parent --abbrev=0 --match 'v[0-9]*.[0-9]*.[0-9]*')
        if [[ $tag == "$last_old_tag" ]]; then
            git tag ci-v1.0.0 HEAD
        else
            git tag "ci-$tag" "$tag^{commit}"
        fi
        ;;
    next)
        # Reserve only pre-reset numbers. A retry must reuse its own tag.
        version=${2:?Expected a version}
        [[ $version =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || exit 1
        reserved=$(git tag --merged "$last_old_tag" --list 'v*')
        while grep -Fxq "v$version" <<< "$reserved"; do
            version="${version%.*}.$((${version##*.} + 1))"
        done
        echo "$version"
        ;;
    *) echo "Usage: $0 seed | next X.Y.Z" >&2; exit 1 ;;
esac
