# Open Range credits

[Zenkormalorvi](https://github.com/Zenkormalorvi) maintains Open Range.
Thanks to the [contributors](https://github.com/Zenkormalorvi/OpenRange/graphs/contributors)
and everyone who tests handheld builds and reports device compatibility.

- **Game and tools** — Open Range contributors, building on
  [OpenBallistics](https://github.com/Zenkormalorvi/openballisticsgame).
- **Artwork** — Open Range contributors. The Python scripts in `tools/`
  generate the landscapes, portraits, menu illustrations and sprite sheets
  using [Pillow](https://python-pillow.org/) and [NumPy](https://numpy.org/).
  From 0.30.0 the range ground, horizons, plants, targets, atmosphere and
  workbench sheets in `src/art/` were made with Google Gemini in AI Studio;
  the reference images are in `art-source/gemini/`.
- **Music** — Open Range contributors. `tools/theme.py` renders the original
  menu loop in `src/music/trail.ogg` with NumPy and [FFmpeg](https://ffmpeg.org/).
- **Runtime and ports** — Thanks to [LÖVE](https://love2d.org/),
  [LuaSocket](https://github.com/lunarmodules/luasocket),
  [PortMaster](https://portmaster.games/) and [muOS](https://muos.dev/).

See [asset attribution](ASSETS-LICENSE.md) and [third-party notices](THIRD_PARTY_NOTICES.md).
