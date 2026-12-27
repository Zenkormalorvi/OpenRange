"""Install the PortMaster ZIP in a temporary folder, start it with its own
launcher and play it in real LÖVE, twice. Needs bash, love 11 and sh tools/build.sh.

This finds crashes, blank screens, lost saves and a broken launcher. It cannot
judge frame rate, sound, or how the real buttons and screen feel."""
import os
from pathlib import Path
import subprocess
from tempfile import TemporaryDirectory
from zipfile import ZipFile, ZIP_DEFLATED

ROOT = Path(__file__).resolve().parents[1]
SHOTS = ROOT / "dist/screens"

# Only what the launcher reads from PortMaster. It then uses the system LÖVE.
CONTROL = """directory="{folder}"
ESUDO=""
GPTOKEYB="true"
CFW_NAME="test"
sdl_controllerconfig=""
get_controls() {{ :; }}
"""


def instrument(package):
    with ZipFile(package) as source:
        files = {name: source.read(name) for name in source.namelist()}
    files["openrange_main.lua"] = files["main.lua"]
    files["main.lua"] = (ROOT / "tests/boot.lua").read_bytes()
    with ZipFile(package, "w", ZIP_DEFLATED) as target:
        for name, data in files.items():
            target.writestr(name, data)


def main():
    SHOTS.mkdir(parents=True, exist_ok=True)
    with TemporaryDirectory(prefix="openrange-sd-") as temp:
        card = Path(temp)
        ports = card / "ports"
        with ZipFile(ROOT / "dist/openrange.zip") as release:
            release.extractall(ports)
        game = ports / "openrange"
        instrument(game / "openrange.love")
        control = card / "data/PortMaster/control.txt"
        control.parent.mkdir(parents=True)
        control.write_text(CONTROL.format(folder=str(card).lstrip("/")))

        result = card / "result"
        env = dict(os.environ, HOME=str(card), XDG_DATA_HOME=str(card / "data"),
                   BOOT_RESULT=str(result), BOOT_SHOTS=str(SHOTS),
                   SDL_VIDEODRIVER="offscreen", LOVE_GRAPHICS_USE_OPENGLES="1",
                   LIBGL_ALWAYS_SOFTWARE="1", ALSOFT_DRIVERS="null")
        for phase in ("first", "second"):
            result.unlink(missing_ok=True)
            run = subprocess.run(["bash", str(ports / "Open Range.sh")], cwd=card,
                                 env=dict(env, BOOT_PHASE=phase), timeout=300,
                                 stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
            if not result.exists():
                raise SystemExit(f"FAIL {phase} run did not finish\n{run.stdout}")
            print("Passed", result.read_text(), flush=True)
        save = game / "save/love/openrange/openrange.sav"
        if not save.exists():
            raise SystemExit("FAIL progress was not saved beside the game")
    print(f"Played every mission and kept progress. {len(list(SHOTS.glob('*.png')))} screenshots in {SHOTS}")


if __name__ == "__main__":
    main()
