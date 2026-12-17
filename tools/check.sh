#!/bin/sh
set -eu
cd "$(dirname "$0")/.."

set -- src/*.lua src/ui/*.lua
luac5.1 -p "$@" tests/*.lua tools/*.lua
lua5.1 tools/changelog.lua check
lua5.1 tests/layout.lua "$@"
for suite in tests/*.lua; do
    case "$suite" in
        tests/client.lua|tests/layout.lua) continue ;;
    esac
    lua5.1 "$suite"
done
