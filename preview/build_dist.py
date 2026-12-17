#!/usr/bin/env python3
"""Build dist/openrange.love and dist/openrange.zip (PortMaster / RG35XX Pro)
using Python zipfile, matching tools/build.sh and verified by tools/check_release.py."""
import subprocess
import sys
from pathlib import Path
from zipfile import ZIP_DEFLATED, ZipFile, ZipInfo

ROOT = Path(__file__).resolve().parents[1]
DIST = ROOT / "dist"
NOTICES = (
    "LICENSE",
    "ASSETS-LICENSE.md",
    "CREDITS.md",
    "DISCLAIMER.md",
    "THIRD_PARTY_NOTICES.md",
    "TRADEMARKS.md",
)
REPO_URL = "https://github.com/Zenkormalorvi/OpenRange"


def source_txt_bytes() -> bytes:
    return (
        f"Local build. Upstream project: {REPO_URL}\n"
        "Open openrange.love as a ZIP archive for the Lua source and licenses.\n"
    ).encode("utf-8")


def write_zip_file(zf: ZipFile, arcname: str, data: bytes, mode: int = 0o644) -> None:
    info = ZipInfo(arcname)
    info.compress_type = ZIP_DEFLATED
    info.external_attr = (0o100000 | mode) << 16
    zf.writestr(info, data, compress_type=ZIP_DEFLATED, compresslevel=9)


def build() -> None:
    DIST.mkdir(parents=True, exist_ok=True)
    love_path = DIST / "openrange.love"
    zip_path = DIST / "openrange.zip"
    source_bytes = source_txt_bytes()

    with ZipFile(love_path, "w", compression=ZIP_DEFLATED, compresslevel=9) as zf:
        for top in ("main.lua", "conf.lua", *NOTICES):
            p = ROOT / top
            write_zip_file(zf, top, p.read_bytes(), 0o644)
        write_zip_file(zf, "SOURCE.txt", source_bytes, 0o644)
        for directory in ("ob", "src"):
            for p in sorted((ROOT / directory).rglob("*")):
                if p.is_file() and p.name != ".DS_Store" and "assets" not in p.parts:
                    rel = p.relative_to(ROOT).as_posix()
                    write_zip_file(zf, rel, p.read_bytes(), 0o644)

    love_bytes = love_path.read_bytes()
    with ZipFile(zip_path, "w", compression=ZIP_DEFLATED, compresslevel=9) as zf:
        write_zip_file(zf, "Open Range.sh", (ROOT / "port/Open Range.sh").read_bytes(), 0o755)
        write_zip_file(zf, "openrange/openrange.love", love_bytes, 0o644)
        write_zip_file(zf, "openrange/SOURCE.txt", source_bytes, 0o644)
        write_zip_file(zf, "openrange/port.json", (ROOT / "port/port.json").read_bytes(), 0o644)
        write_zip_file(zf, "openrange/README.md", (ROOT / "README.md").read_bytes(), 0o644)
        for notice in NOTICES:
            write_zip_file(zf, f"openrange/{notice}", (ROOT / notice).read_bytes(), 0o644)

    print(f"Built {love_path.relative_to(ROOT)} ({len(love_bytes):,} bytes)")
    print(f"Built {zip_path.relative_to(ROOT)} ({zip_path.stat().st_size:,} bytes)")

    res = subprocess.run([sys.executable, str(ROOT / "tools/check_release.py")], cwd=ROOT)
    if res.returncode != 0:
        raise SystemExit(res.returncode)


if __name__ == "__main__":
    build()
