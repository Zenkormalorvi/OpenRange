# Open Range support

The handheld target is the Anbernic RG35XX Pro with muOS, PortMaster and
LÖVE 11.5 at 640×480. Desktop players can open `openrange.love` with LÖVE 11.5.
Reports from other devices help establish compatibility.

## Before opening an issue

- **Game won't launch** — Check the [installation instructions](README.md#manual-install-on-muos),
  update PortMaster and confirm the LÖVE 11.5 runtime is available. Check
  `ports/openrange/log.txt` after a failed launch.
- **Missing progress** — Copy the entire `ports/openrange/save/` folder,
  including backups, before reinstalling. See [save recovery](README.md#saves-and-recovery).
- **Controls feel wrong** — Open Settings and press Select or Tab to check
  the controller layout, bindings and stick calibration.
- **Unexpected version** — Compare the title screen with the build you
  installed. Use [published releases](https://github.com/Zenkormalorvi/OpenRange/releases/latest)
  for catalog updates.

[Search existing issues](https://github.com/Zenkormalorvi/OpenRange/issues)
or [choose a report form](https://github.com/Zenkormalorvi/OpenRange/issues/new/choose).
Include the version, device, OS and steps you tried. Remove private paths,
addresses and personal information from logs. For sensitive bugs, follow
[SECURITY.md](SECURITY.md).
