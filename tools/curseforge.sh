#!/usr/bin/env bash
# Run in the tagged CI checkout. The check step has no publish credentials.
set -euo pipefail
addon="Bill's Chat"
version=$(sed -n 's/^## Version: //p' "$addon.toc")
if [[ ! $version =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] ||
    [[ $(git tag --points-at HEAD --list "v$version") != "v$version" ]]; then
    echo "CurseForge requires the release tag matching the checked-out TOC." >&2
    exit 1
fi

archive=".release/Bills-Chat-$version.zip"
packager=(bash .bigwigs/release.sh -g forever -u -e -l -n "Bills-Chat-$version")
# BigWigs normally skips a tagged checkout during a branch push in anticipation
# of a tag event. Our workflow creates and packages the tag in the same run.
unset GITHUB_EVENT_NAME

case "${1:-}" in
    check)
        "${packager[@]}" -d
        work=$(mktemp -d)
        trap 'rm -rf "$work"' EXIT
        unzip -q "$archive" -d "$work/actual"
        mkdir "$work/expected"
        git archive --prefix="$addon/" HEAD -- "$addon.toc" src media LICENSE README.md |
            tar -xf - -C "$work/expected"
        # BigWigs adds a changelog to the same files tested for GitHub.
        diff -qr --exclude=CHANGELOG.md "$work/expected" "$work/actual"
        echo "Verified the WoW Forever package for v$version."
        ;;
    upload)
        if [[ -z ${CF_PROJECT_ID:-} || -z ${CF_API_TOKEN:-} ]]; then
            echo "::notice::CurseForge upload skipped. Set the CF_PROJECT_ID repository variable and CF_API_KEY secret to enable it."
            exit 0
        fi
        [[ $CF_PROJECT_ID =~ ^[1-9][0-9]*$ ]] || { echo "Invalid CurseForge project ID." >&2; exit 1; }
        test -s "$archive"
        # Reuse the checked directory. Only this invocation has an upload token.
        "${packager[@]}" -o -c -p "$CF_PROJECT_ID" | tee "$RUNNER_TEMP/curseforge.log"
        grep -q '^Success!$' "$RUNNER_TEMP/curseforge.log"
        ;;
    *) echo "Usage: $0 check|upload" >&2; exit 1 ;;
esac
