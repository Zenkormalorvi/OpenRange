#!/bin/sh
# Run from a clean checkout of main. A published catalog pins its matching ZIP.
# Builds publish as pre-releases. Handhelds follow the release marked Latest, which
# the owner sets by hand after a device test.
set -eu
cd "$(dirname "$0")/.."
repo=${GITHUB_REPOSITORY:-Zenkormalorvi/OpenRange}
commit=$(git rev-parse HEAD)
tag="portmaster-$commit"

# A completed release is immutable. A retry can finish an interrupted draft.
draft=$(gh release view "$tag" -R "$repo" --json isDraft --jq .isDraft 2>/dev/null || true)
if [ "$draft" = false ]; then
    exit 0
fi
sh tools/build.sh
python3 tools/check_release.py "$commit"
python3 - "$repo" "$tag" <<'PY'
import hashlib
import json
from pathlib import Path
import sys
from zipfile import ZipFile

repo, tag = sys.argv[1:]
package = Path("dist/openrange.zip")
with ZipFile(package) as archive:
    corrupt = archive.testzip()
    if corrupt:
        raise ValueError(f"Corrupt ZIP member: {corrupt}")
    manifest = json.loads(archive.read("openrange/port.json"))
manifest["source"] = {
    "url": f"https://github.com/{repo}/releases/download/{tag}/{package.name}",
    "md5": hashlib.md5(package.read_bytes()).hexdigest(),
    "size": package.stat().st_size,
}
catalog = {"ports": {package.name: manifest}, "utils": {}}
Path("dist/ports.json").write_text(json.dumps(catalog, indent=2) + "\n")
PY
(cd dist && sha256sum openrange.zip > SHA256SUMS)
if [ "$draft" != true ]; then
    gh release create "$tag" -R "$repo" --target "$commit" --draft \
        --title "Open Range for PortMaster ($(git rev-parse --short HEAD))" \
        --notes "Install the source file once to receive Open Range updates on your handheld."
fi
gh release upload "$tag" -R "$repo" dist/openrange.zip dist/SHA256SUMS dist/ports.json port/030_openrange.source.json --clobber
gh release edit "$tag" -R "$repo" --draft=false --prerelease --latest=false
