"""Verify that PortMaster includes this checkout's game and launcher."""
import re
import sys
from pathlib import Path
from zipfile import ZipFile

root = Path(__file__).resolve().parents[1]
notices = ("LICENSE", "ASSETS-LICENSE.md", "CREDITS.md", "DISCLAIMER.md",
           "THIRD_PARTY_NOTICES.md", "TRADEMARKS.md")
sources = [root / name for name in ("main.lua", "conf.lua", *notices)]
sources.append(root / "src/art/venues.png")
sources.append(root / "src/art/rivals.png")
sources.append(root / "src/art/daily.png")
sources.append(root / "src/art/campaign.png")
sources.append(root / "src/music/trail.ogg")
for art in ("road", "clubroom", "workbench", "faces", "flora", "atmosphere", "prairie", "canyon", "alpine", "desert",
            "ground-prairie", "ground-canyon", "ground-alpine", "ground-desert"):
    sources.append(root / "src/art" / (art + ".png"))
for directory in ("ob", "src"):
    sources.extend((root / directory).rglob("*.lua"))

desktop = root / 'dist/openrange.love'
# The handheld downloads this over Wi-Fi. Keep reference art outside src/.
MAX_PACKAGE_MB = 10
for package in (desktop, root / 'dist/openrange.zip'):
    size_mb = package.stat().st_size / 2**20
    if size_mb > MAX_PACKAGE_MB:
        raise SystemExit(f"{package.name} is {size_mb:.1f} MB, over the {MAX_PACKAGE_MB} MB limit")
with ZipFile(desktop) as game:
    source_info = game.read("SOURCE.txt")
    repo = "https://github.com/Zenkormalorvi/OpenRange"
    first_line = source_info.decode().partition("\n")[0]
    if len(sys.argv) > 1:
        if first_line != f"{repo}/tree/{sys.argv[1]}":
            raise SystemExit("Source URL does not match the release commit")
    elif first_line != f"Local build. Upstream project: {repo}" and not re.fullmatch(
            re.escape(repo) + r"/tree/[0-9a-f]{40}", first_line):
        raise SystemExit("Missing or incorrect source URL")
    allowed = {".lua", ".png", ".ogg", ".md", ".txt", ""}
    for info in game.infolist():
        if Path(info.filename).suffix.lower() not in allowed:
            raise SystemExit(f"Unexpected file in the game package: {info.filename}")
    for source in sources:
        name = source.relative_to(root).as_posix()
        if game.read(name) != source.read_bytes():
            raise SystemExit(f"Stale packaged file: {name}")
with ZipFile(root / 'dist/openrange.zip') as handheld:
    if not (handheld.getinfo("Open Range.sh").external_attr >> 16) & 0o100:
        raise SystemExit("PortMaster launcher is not executable")
    if handheld.read('openrange/openrange.love') != desktop.read_bytes():
        raise SystemExit("Embedded game differs from the desktop build")
    if handheld.read("openrange/SOURCE.txt") != source_info:
        raise SystemExit("Source information differs between packages")
    for name in notices:
        if handheld.read("openrange/" + name) != (root / name).read_bytes():
            raise SystemExit(f"Stale packaged notice: {name}")
    for name, source in (("Open Range.sh", "port/Open Range.sh"),
                         ("openrange/port.json", "port/port.json"),
                         ("openrange/README.md", "README.md")):
        if handheld.read(name) != (root / source).read_bytes():
            raise SystemExit(f"Stale packaged file: {name}")
print("Release packages match the checkout.")
