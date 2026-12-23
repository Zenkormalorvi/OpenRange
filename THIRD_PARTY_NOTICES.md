# Third-party notices

## OpenBallistics

The Lua port in `ob/ballistics.lua` and generated tables in `ob/tables.lua`
and `ob/spin_tables.lua` derive from
[OpenBallistics](https://github.com/apollo-orbit-dev/openballistics) v0.13.0.
Both are distributed under the [Mozilla Public License 2.0](LICENSE).
The Lua files are included as source inside `openrange.love`, a ZIP archive.
Keep the original notices when redistributing these files.

## Separately supplied software

The desktop build runs on [LÖVE](https://love2d.org/) 11.5
([zlib license](https://github.com/love2d/love/blob/11.5/license.txt)).
Wi-Fi play uses [LuaSocket](https://github.com/lunarmodules/luasocket)
([MIT license](https://github.com/lunarmodules/luasocket/blob/master/LICENSE)).
The handheld launcher uses [PortMaster](https://portmaster.games/) to load
the runtime. These packages are supplied separately. If you bundle a runtime
or libraries with your own port, include their applicable licenses and notices.

## Source and redistribution

Open Range software is licensed under MPL-2.0.

This Source Code Form is subject to the terms of the Mozilla Public
License, v. 2.0. If a copy of the MPL was not distributed with this
file, You can obtain one at https://mozilla.org/MPL/2.0/.

See `SOURCE.txt` in the release for the source revision and [CREDITS.md](CREDITS.md)
for development tools. When distributing modified MPL-covered files, make
the corresponding source available under the MPL and tell recipients where to
get it. Update the source information for your own build.
