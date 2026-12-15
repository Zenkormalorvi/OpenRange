#!/bin/sh
# Builds dist/openrange.love and dist/openrange.zip (the PortMaster / muOS port) from the game folder.
# Usage: sh tools/build.sh   (run from game/)
set -e
cd "$(dirname "$0")/.."
rm -rf dist && mkdir -p dist/stage/openrange
stage=dist/stage/openrange
cp LICENSE ASSETS-LICENSE.md CREDITS.md DISCLAIMER.md THIRD_PARTY_NOTICES.md TRADEMARKS.md "$stage/"
repo=https://github.com/Zenkormalorvi/OpenRange
# Source exports and local edits must not claim to match an official release.
if [ -e .git ] && revision=$(git rev-parse --verify HEAD 2>/dev/null) &&
    [ -z "$(git status --porcelain --untracked-files=all)" ]; then
    echo "$repo/tree/$revision" > "$stage/SOURCE.txt"
else
    echo "Local build. Upstream project: $repo" > "$stage/SOURCE.txt"
fi
echo "Open openrange.love as a ZIP archive for the Lua source and licenses." >> "$stage/SOURCE.txt"
zip -q -9 -r dist/openrange.love main.lua conf.lua ob src -x '*.DS_Store'
zip -q -9 -j dist/openrange.love "$stage"/*
cp dist/openrange.love dist/stage/openrange/
cp port/port.json README.md dist/stage/openrange/
cp "port/Open Range.sh" dist/stage/
chmod 755 "dist/stage/Open Range.sh" dist/stage/openrange
chmod 644 dist/stage/openrange/*
(cd dist/stage && zip -q -9 -r ../openrange.zip "Open Range.sh" openrange)
rm -rf dist/stage
ls -l dist
