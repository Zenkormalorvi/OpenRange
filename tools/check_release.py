"""Verify the built handheld and desktop menus against this checkout."""
from pathlib import Path
from zipfile import ZipFile

root = Path(__file__).resolve().parents[1]
files = {
    "src/version.lua": "src/version.lua",
    "src/menu.lua": "src/menu.lua",
}


def check_game(archive, prefix=""):
    for member, source in files.items():
        if archive.read(prefix + member) != (root / source).read_bytes():
            raise SystemExit(f"Stale packaged file: {prefix}{member}")

desktop = root / 'dist/openrange.love'
with ZipFile(desktop) as game:
    check_game(game)
with ZipFile(root / 'dist/openrange.zip') as handheld:
    if handheld.read('openrange/openrange.love') != desktop.read_bytes():
        raise SystemExit("Embedded game differs from the desktop build")
print("Release packages match the checkout.")
