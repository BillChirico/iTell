#!/bin/sh
# Build from HEAD. Send check output to stderr so callers can capture the ZIP path.
set -eu
cd "$(dirname "$0")/.."
output=${1:-${TMPDIR:-/tmp}}
tag=${2:-}
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

addon="iTell"
install="$work/$addon"
git archive --format=zip --prefix="$addon/" --output="$work/addon.zip" HEAD -- \
    "$addon.toc" Bindings.xml src media LICENSE README.md CHANGELOG.md
unzip -q "$work/addon.zip" -d "$work"

if ! grep -Fxq "## Title: $addon" "$install/$addon.toc"; then
    echo "Expected $addon/$addon.toc with title $addon." >&2
    exit 1
fi
version=$(sed -n 's/^## Version: //p' "$install/$addon.toc")
if ! printf '%s\n' "$version" | grep -Eq '^[0-9]+\.[0-9]+\.[0-9]+$' ||
    [ "$(head -n 1 "$install/README.md")" != "# $addon $version" ]; then
    echo "Expected matching X.Y.Z versions in the TOC and README." >&2
    exit 1
fi
if [ -n "$tag" ] && [ "$tag" != "v$version" ]; then
    echo "Release tag $tag does not match the add-on version v$version." >&2
    exit 1
fi

for license in LICENSE media/fonts/OpenSans-OFL.txt media/fonts/LiberationSans-OFL.txt; do
    [ -s "$install/$license" ] || { echo "Missing $license" >&2; exit 1; }
done

# Add the test harness to the temporary extraction only. Check the packaged
# Lua files, TOC and media with the tests from the same commit.
git archive --format=tar --output="$work/tests.tar" HEAD -- tests tools
tar -xf "$work/tests.tar" -C "$install"
sh "$install/tools/check.sh" >&2

mkdir -p "$output"
archive="$output/$addon-$version.zip"
mv "$work/addon.zip" "$archive"
printf '%s\n' "$archive"
