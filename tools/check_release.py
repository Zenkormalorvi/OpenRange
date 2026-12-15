"""Verify that PortMaster includes this checkout's game and launcher."""
from pathlib import Path
from zipfile import ZipFile

root = Path(__file__).resolve().parents[1]
sources = [root / "main.lua", root / "conf.lua"]
sources.append(root / "src/art/venues.png")
sources.append(root / "src/art/rivals.png")
sources.append(root / "src/art/daily.png")
sources.append(root / "src/art/campaign.png")
sources.append(root / "src/music/trail.ogg")
for art in ("road", "clubroom", "faces", "flora", "atmosphere", "prairie", "canyon", "alpine", "desert",
            "ground-prairie", "ground-canyon", "ground-alpine", "ground-desert"):
    sources.append(root / "src/art" / (art + ".png"))
for directory in ("ob", "src"):
    sources.extend((root / directory).rglob("*.lua"))

desktop = root / 'dist/openrange.love'
with ZipFile(desktop) as game:
    for source in sources:
        name = source.relative_to(root).as_posix()
        if game.read(name) != source.read_bytes():
            raise SystemExit(f"Stale packaged file: {name}")
with ZipFile(root / 'dist/openrange.zip') as handheld:
    if not (handheld.getinfo("Open Range.sh").external_attr >> 16) & 0o100:
        raise SystemExit("PortMaster launcher is not executable")
    if handheld.read('openrange/openrange.love') != desktop.read_bytes():
        raise SystemExit("Embedded game differs from the desktop build")
    for name, source in (("Open Range.sh", "port/Open Range.sh"),
                         ("openrange/port.json", "port/port.json"),
                         ("openrange/README.md", "README.md")):
        if handheld.read(name) != (root / source).read_bytes():
            raise SystemExit(f"Stale packaged file: {name}")
print("Release packages match the checkout.")
