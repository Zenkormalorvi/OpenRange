#!/bin/sh
# Builds dist/openrange.love and dist/openrange.zip (the PortMaster / muOS port) from the game folder.
# Usage: sh tools/build.sh   (run from game/)
set -e
cd "$(dirname "$0")/.."
rm -rf dist && mkdir -p dist/stage/openrange
zip -q -9 -r dist/openrange.love main.lua conf.lua ob src -x '*.DS_Store'
cp dist/openrange.love dist/stage/openrange/
cp port/port.json README.md dist/stage/openrange/
cp "port/Open Range.sh" dist/stage/
chmod 755 "dist/stage/Open Range.sh" dist/stage/openrange
chmod 644 dist/stage/openrange/*
(cd dist/stage && zip -q -9 -r ../openrange.zip "Open Range.sh" openrange)
rm -rf dist/stage
ls -l dist
