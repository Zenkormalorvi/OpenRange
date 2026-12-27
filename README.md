# Open Range

[Download openrange.zip for PortMaster](https://github.com/Zenkormalorvi/OpenRange/releases/latest/download/openrange.zip)

Back up your saves. Copy the unopened ZIP into PortMaster’s `autoinstall` folder and start PortMaster. Each successful main build publishes the ZIP and SHA256SUMS as a pre-release. After a build passes on a real handheld, open it under Releases, choose Edit, clear **Set as a pre-release** and tick **Set as the latest release**. The download link above always serves the Latest build.

[![Code license: MPL-2.0](https://img.shields.io/badge/code-MPL--2.0-blue)](LICENSE)
[![Latest release](https://img.shields.io/github/v/release/Zenkormalorvi/OpenRange?label=release&display_name=release)](https://github.com/Zenkormalorvi/OpenRange/releases/latest)
[![PortMaster build](https://github.com/Zenkormalorvi/OpenRange/actions/workflows/portmaster.yml/badge.svg?branch=main)](https://github.com/Zenkormalorvi/OpenRange/actions/workflows/portmaster.yml)
[![Platforms](https://img.shields.io/badge/platforms-muOS%20%7C%20desktop-276653)](https://github.com/Zenkormalorvi/OpenRange/blob/main/SUPPORT.md)

A long range shooting sim for the Anbernic RG35XX Pro (muOS, 640×480), written
in LÖVE 11. You lie behind a rifle with a 5–25× first-focal-plane scope, lase
steel plates, dial elevation and windage, read flags and mirage, and ring steel
out past a mile. Every shot is flown by a Lua port of the
[OpenBallistics](https://github.com/apollo-orbit-dev/openballistics) point-mass
solver, checked against its version 0.13.0. Current version: see `src/version.lua` (shown at the upper right of the
title screen). See `HANDOFF.md` for how the project is organised and `CHANGELOG.md`
for what changed.

> **For entertainment only.** The simulation may be inaccurate. Do not use
> it for real-world training or safety decisions. See the [disclaimer](DISCLAIMER.md).

[Support](https://github.com/Zenkormalorvi/OpenRange/blob/main/SUPPORT.md) · [Contributing](https://github.com/Zenkormalorvi/OpenRange/blob/main/CONTRIBUTING.md) · [Roadmap](https://github.com/Zenkormalorvi/OpenRange/blob/main/ROADMAP.md) ·
[Code of conduct](https://github.com/Zenkormalorvi/OpenRange/blob/main/CODE_OF_CONDUCT.md) · [Security](https://github.com/Zenkormalorvi/OpenRange/blob/main/SECURITY.md)

## On the RG35XX Pro

Choose **Campaign** for 16 short missions, or **Range Day** to shoot with no
clock. Every rifle is open in Range Day from the start. In **Settings**, press
**Select** to check the controller and center the sticks.

| Campaign road map | First Day |
| --- | --- |
| ![Campaign map](docs/handheld/road.png) | ![Medal ceremony](docs/handheld/medal.png) |
| **Handheld settings** | **Game controls** |
| ![Controller settings](docs/handheld/settings.png) | ![Game controls](docs/handheld/controls.png) |

Screens captured in desktop LÖVE at 640×480 using test careers, dates and results.

## Range preview

Look for the gold version badge on the title screen. Choose **Preview** (X by default, F on keyboard), then press Left or Right to browse all four landscapes. B or Backspace returns to the menu. Previewing a locked venue keeps your career and range selection unchanged.

## Install or update

For a pull request build, download **OpenRange-handheld-test** from the
**Check handheld build** workflow while signed in to GitHub. Extract it once
to get `openrange.zip`, then follow the manual steps below. The Wi-Fi catalog
only carries published builds. Back up `ports/openrange/save/` before testing.

Update through the PortMaster catalog or extract openrange.zip using the manual install instructions below. Keep your career data and settings. Verify the version in the gold badge at the upper right of the title screen.

## Install or update over Wi-Fi on muOS

1. Download [030_openrange.source.json](https://github.com/Zenkormalorvi/OpenRange/releases/latest/download/030_openrange.source.json) and copy it once to `MUOS/PortMaster/config/` on SD1. A network file transfer to `/mnt/mmc/MUOS/PortMaster/config/` works too.
2. Connect the handheld to Wi-Fi. Open PortMaster, choose **Options → Update Ports**, then **All Ports → Open Range → Install**. If it is already installed, choose **Reinstall**.
3. For later builds, refresh with **Options → Update Ports** and reinstall Open Range. Launch it from **Explore Content → Ports**.

The publish workflow builds from changes on `main` and publishes the ZIP and matching catalog together in [GitHub Releases](https://github.com/Zenkormalorvi/OpenRange/releases). The handheld uses the latest release.

## Manual install on muOS

1. Build the package (or use the prebuilt `dist/openrange.zip`, which is the
   PortMaster package):
   `sh tools/build.sh` → `dist/openrange.zip` and `dist/openrange.love`.
2. Unzip it. Copy `Open Range.sh` to `ROMS/Ports/` and the `openrange/` folder
   to `ports/` on the SD card. (On muOS the port folders live in
   `/mnt/mmc/ports/` and the scripts in `/mnt/mmc/ROMS/Ports/`.)
3. The game needs PortMaster's `love_11.5` runtime. Current PortMaster includes it. Update PortMaster if the runtime is missing.
4. If your other LÖVE games use a different launcher that already works on
   your device, you can copy that script and point it at
   `ports/openrange/openrange.love` instead.

On a desktop, download **OpenRange-desktop-test** from the same workflow,
extract the ZIP and open `openrange.love` with [LÖVE 11.5](https://love2d.org/).
From a checkout, run `love .` or `love dist/openrange.love`.

## Saves and recovery

The included launcher keeps your data under `ports/openrange/save/`. Keep that
folder when updating. The profile (`openrange.sav`) and Logbook (`openrange.log`)
each have a separate `.bak` file. The game checks the backup before replacing
the main file, then reads back the new data to verify it.

If a file is missing or damaged, the game loads its last valid backup when
available. The most recent change may be lost. Check the title screen for
recovery and save messages. If saving is disabled, copy the whole save folder
before checking the SD card, free space and file permissions. Restart after
resolving the issue. A file with two unreadable copies stays untouched.

### Save a match between stages

After a stage of a campaign match or PRS course, press **Start → Save and
exit** on the scorecard or next briefing. You get one slot. Confirm before
replacing an earlier match.

Press **Y** (**G** on keyboard) on the title screen to preview the next
stage. **B** keeps the save and backs out. **A** consumes it and starts the
clock. The checkpoint keeps your setup ID, course seed and completed scores.
Live stages and single-stage missions cannot be saved part way. Sleep or focus loss pauses offline range play when the system
reports it. A gap of five seconds or more also pauses it. Save before quitting.

## Main menu

Use **up and down** to choose, **A** to select and **B** to go back.
On a keyboard use the arrows, **Enter** and **Backspace**. On the title
screen **B** opens a quit prompt. Confirm with **A** or cancel with **B**.

| Choice | Inside |
| --- | --- |
| Campaign | Start, continue or replay the 16 missions |
| Range Day | Quick Start, or choose any rifle and an open venue |
| Records | Logbook, Records and Badges |
| Settings | Feedback, Play rules, System |

In Settings, press **Y** or **G** for **About & Credits**.
Use **L1 / R1** or **Q / E** to jump between Feedback, Play
rules and System. Left and right change the highlighted value. Up and down
still move through the full list. Press **Select** or **X** for Handheld
settings. Check the printed face buttons against the muOS layout, remap
eight buttons, or set a separate dead zone for each stick. For **Center
sticks**, rest the handheld on a table and release both sticks. Vibration
starts off and requires controller support. The same page switches between
Compact and Detailed HUDs and toggles menu music.

## Campaign

Campaign is selected on startup. Press **A** to open the current mission.
Once you finish the campaign the first row changes to **Replay Campaign**.

Campaign has four chapters of four missions. In **First Day**, hit T1.
When you earn bronze, press **A** to finish or **B** to keep playing for
silver or gold. You can finish later from the **Start** menu.

Press **Select** (**Tab** on keyboard) from the mission list or results to
see the road map. Use **left and right** for stops, **up and down** for
chapters, **Y** for your current mission and **A** to play. Each of the five
hosts counts silver or better at their stops. Bronze still opens the next one.

Follow the **gold marker**. If the target is off-screen, a pair of arrows
at the edge points toward it. When it comes into view, gold brackets frame
it. The target number stays visible even with regular labels turned off.

The highlighted target stays the same until a hit counts. A miss, a
different plate or a non-scoring edge leaves that step open. Look for
**Retry T2** or the current target number. Timed stages still end at zero.

**Ten Rounds** walks you through your first long shot: measure the distance,
open the calculator, set the scope, hold your breath, fire and correct. Then
it carries on with T3 and T4. Clear all ten steps
to finish. Each first-try hit earns one point, plus the usual drill bonus
when eligible. Retries count toward completion. Some steps repeat the same
target before moving farther out. **On the Clock**, Field Stages and the two
head-to-head events also progress by distance.

| Chapter | What to expect |
| --- | --- |
| First Steps | Start in Range Day. Finish a Wind Drill and your first timed stage, then earn 10 points in a five-stage match. |
| Canyon | Lead a walking target with the 6mm Dasher, try a Field Stage with fewer assists and a badge challenge. Qualify in the Canyon Classic with 20 points. |
| High Country | Shoot two three-stage PRS courses, read the wind without a meter and earn 30 points in the Summit Cup. |
| Finals | Place in the top four against five rivals, ring the 2,500 yd gong with the .50 BMG, reach the podium and earn 140 points in the Desert Open. |

- Use **up and down** to browse missions, **left and right** to change
  chapters, and **Y** to jump to your current mission. **A** starts an
  open mission. On a locked preview it returns to your current mission.
- Press **X** on a mission to see the three medal goals and a short tip.
  **A** takes you to the Logbook, Records, Settings or Range Day. Back out to
  return to that mission.
- Bronze opens the next mission. A completed mission shows **B**, **S**
  or **G** for your best medal. After a first clear, **A** shows the next
  mission and **X** replays the event. After a miss, **A** retries it.
- The game saves your best result between missions. Progress from older
  versions carries over. Campaign provides each rifle and venue, so locked
  venues cannot stop your run.
- In the two events against rivals, earn at least one point and reach the
  required place. Ties share a place.

## Performance on the handheld

New profiles use **Auto** scenery. Two consecutive one-second samples with
at least one in five frames longer than 34 ms switch that session to Low.
A new session tries High again. Older profiles retain their chosen detail.
Choose **Settings → Play rules → Scenery detail** to change it.

Turn on **Settings → System → Performance** to see FPS, the longest frame and counts of
frames over 34 and 50 ms in the last sample. The display refreshes about once a
second. The 50 ms count is included in the 34 ms count. **Lua** measures the
Lua heap in MiB. **Draws** samples one frame when supported by the runtime.
The display starts off and saves your choice. Try **Scenery detail → Low** if
you see frequent slow frames during play.

## Controls

Press **Esc** or **P** to pause, then **Tab** to open Controls. On a
gamepad, press **Start**, then **Select**. You can also choose **Controls**
from the pause menu. Use **left and right** to switch between gameplay
and menu shortcuts. **Backspace** or **B** takes you back to pause.

| Device | Keyboard | Action |
| --- | --- | --- |
| Left stick | W A S D | Aim |
| Right stick | I J K L | Fine aim |
| D-pad ↑ ↓ | Arrows ↑ ↓ | Elevation turret, one click per press |
| D-pad ← → | Arrows ← → | Windage turret |
| R2 | Space | Fire |
| L2 (hold) | Shift | Hold your breath |
| L1 / R1 | Q / E | Zoom out / in |
| A | Enter or R | Rangefinder (lase what's under the crosshair) |
| B | Backspace or Z | Turrets back to zero (press twice) |
| X | F | Weather meter (Kestrel-style) |
| Y | G | Ballistic calculator (or the DOPE card, or nothing: Settings → Ballistic help) |
| Select | Tab | Shot debrief, then target list, then close |
| Start | Esc or P | Pause |

Menu and result prompts follow the device you use. If the printed buttons
do not match, open **Settings → Select → Face buttons** to check the layout.

## How a shot works

1. Pick a plate, put the crosshair on it and press **A**: the rangefinder
   gives the line-of-sight distance and angle.
2. Open the **ballistic calculator** (Y). It starts from what you lased and
   solves for any range, angle and wind you enter, in the air as it is now
   (temperature changes the muzzle velocity too). A applies the answer to the
   turrets. Settings → Ballistic help swaps it for the older **DOPE card**
   (come-ups and a 10 mph hold printed at the start, rows in orange are close
   to transonic) or for nothing at all. The wind you enter is also your wind
   call: the debrief compares it with what the wind did.
3. Dial the come-up with the D-pad. The turret stops at 35 mil. If a shot
   needs more, the calculator says how much higher to aim. Check the flags
   downrange, the mirage at high power, and the weather meter (it only knows the wind where you lie).
4. Hold a wind correction with the reticle, or dial it.
5. Hold your breath (L2), let the wobble settle, press R2.
6. Watch for the splash or listen for the steel. Every sound from downrange
   arrives late, by the time it takes to travel back to you at the day's speed
   of sound. For hits beyond about 300 m the screen notes how long it took
   ("gong 2.2 s"): count it and you have a rough range. With spotter calls on, the miss is
   called in your angle unit.
7. Press **Select** for the debrief: the bullet's path from the side and from
   above, the miss split into hold, wind, spin drift, Coriolis, rifle and
   load, and your dialed solution, and (on Range Day) the wind in each zone
   at the break against what the bullet actually met. D-pad left/right pages
   through earlier shots. In a match the wind detail is held back until the
   stage ends.

Steep shots are real: the rangefinder gives the slant distance. Use the
cosine of the angle, or just watch your first round.

## Range Day

**Quick Start** opens Prairie Flats with the .308. **Choose your setup** lets
you take any of the seven rifles to any venue you have unlocked. There is no
clock and no score. A .22 only reaches the nearest plates: past those, the
drop is more than the scope can dial.

Rifles built in an older version stay in the list. They no longer wear out,
as there is no Workshop to fit a new barrel.

## Campaign events

- **Wind Drill** has ten steps, with a wind call before each shot.
- **Timed stage** is one stage of six targets against the clock.
- **Match** is five timed stages. Hits score 1 point per 100 yd of distance
  (scaled by zone, below).
- **PRS course** is three timed stages shot off props: a barricade at three
  heights, a pitched roof, a tank trap, a tire stack, a slung rope and finally
  prone. You can see what you are resting on at the edges of the scope
  picture. Moving to the next prop takes five seconds of the clock; you can
  dial on the way but not shoot. The rifle is unsettled for a few seconds when
  you arrive. The rope swings sideways, the tires bounce, and the roof and tank
  trap tip the rifle over: watch the bubble level and hold your breath (L2) to
  bring it back. One point a hit.
- **Field Stage** has five targets at unknown ranges. The DOPE card is yours,
  the calculator is not, and the rangefinder has three lases. Mil-range off the
  target sizes. Four hits earn the Hunter badge.
- **Challenge** missions are one short stage with a badge of their own.
  Crossing Fire hands you the 6mm Dasher and Two Miles the .50 BMG, which you
  keep for the Desert Open. Other missions use the .308.
- **Head to head** is one stage against five named rivals. They shoot your
  rifle at your targets in your weather, and get your wobble setting and
  forgiving plates too.

## Targets

Each venue mixes target kinds:

- **Plates** (some very small), which ring on a hit.
- **Gongs** ring with a pitch that follows the size, and swing.
- **Bull plates** count only the centre; an edge hit rings but does not count.
- **Poppers** fall over on a hit and stand up again a few seconds later.
- **Silhouettes** (IPSC style) with scoring zones: **A** (centre, full
  points), **C** (60%) and **D** (20%), at least one point for any hit.
- **Walkers** move along a rail at a constant speed. Lead them: the debrief
  has a "Target moved" row so the miss still adds up.

Settings → Forgiving plates makes targets 30% larger.

## Feel and feedback

- **Impact view** (Settings): the last half second of a long flight slows
  down, or the camera follows the bullet to the target. Any stick movement
  cancels it.
- Bullet crack, near-miss splash and "close!" calls, dust from a muzzle brake,
  score popups at the target.
- **Ghost line** (Settings): the debrief shows the path your bullet would have
  needed to hit the centre (dashed green).
- **Spotter** (Settings: standard, terse, chatty, coach). The spotter gets
  better with the number of shots: after 30 he reads the wind within about
  1 mph, after 100 within 0.4 mph and notes gusts. He keeps quiet about the
  wind in matches and drills.
- **Records and badges** (Records → Records and Badges): longest hit per
  rifle, best streak, wind-call accuracy, your badges
  and a trophy for each campaign chapter you clear.

## Realism you have to manage

- **Mirage.** From about 10x on warm ground, shimmer streams across the
  scope. Upright and boiling means calm; leaning about 45 degrees is roughly
  3-4 mph of crosswind; nearly flat is 10 mph or more. It leans the way the
  wind blows, and it shows the wind at the distance you are focused on (the
  lased range, or the called target), so lase near and far to compare.
- **Gust fronts.** The wind can turn mid-stage: a surge, then a new strength
  and direction that stay. A front sweeps the range zone by zone, from the far
  end or from the firing line, so the flags and mirage may change before the
  wind where you lie does. One match stage per venue has one, as do
  about half of field stages, and Range Day every few minutes
  (there the spotter says so, if spotter calls are on).
- **Cant.** The rifle tilts a little and wanders; the bubble level under the
  scope shows it. Tilt moves the shot sideways, more at long range. Holding
  your breath calms it.
- **Barrel heat.** Each shot warms the barrel (bar on the left): hot barrels
  spread the groups and the velocities. It cools in about a minute and a half.
- **Ammo temperature.** Muzzle velocity follows the temperature, and the day
  warms or cools while you shoot. The calculator uses today's numbers; the
  printed card does not.
- **Rangefinder.** Readings carry a metre or so of error and a little angle
  error, and sway can put the beam on the ground behind a small plate.
- **Positions.** Prone, barricade, kneeling, standing: they change wobble,
  tilt and recoil. Pick one in the pause menu; match stages set their own.

## Career and logbook

- **Career points** come from campaign events and badges. They raise your rank
  and unlock the Range Day venues. Settings → Career locks opens every venue.
- **Wind Drill:** call the wind in the calculator before each shot. The debrief
  and session summary show whether you tend to call it too light or too strong.
- **Logbook** (Records): every shot is saved (the last 300) with range, miss,
  effective wind and your call, plus hit rates by range and rifle.
- **Session summary** (pause menu): what moved your bullets on average.

## Rifles and venues

Seven presets from .22 LR to .50 BMG (G1 or G7 ballistic coefficients,
typical published figures for those loads) and four venues: Prairie Flats
(600 m), Red Canyon (1,450 m, steep angles, switching wind), Mojave Range
(heat, mirage, plates to 2,500 yd) and Alpine Ridge (2,750 m, steep downhill).
Each session draws its own weather and its own sun: the light colour,
shadows and relief shading follow its height and direction. Venues with
canyon walls (Red Canyon, Alpine Ridge) echo the shot. The sound of the wind
rises and falls with the gusts. The terrain uses prebuilt grass, sandstone,
sand and alpine textures. Each venue has its own horizon and vegetation.
Look for open grassland under distant mountains at Prairie Flats, red
sandstone at Red Canyon, yucca in the Mojave and pine stands on Alpine
Ridge. Steel and paper targets stand in front of dirt backstops.

The light changes between sessions. You may see dawn, sunset, bright
daylight, cloud cover or fog. Rain falls on the prairie, dust drifts
through the canyon and desert, and snow falls in the mountains. On a
breezy clear day a few sunlit motes drift across the glass. These effects
are cosmetic. On High, the clouds drift and plants sway, and the scope adds
a slight tint and edge softening. Heat shimmer wavers the picture a little,
as real mirage does, but the glass itself never warps it.

Targets use bold edges at a distance and more detailed artwork up close.
The number tags move aside if they would cover another target. If the
handheld struggles, **Settings → Scenery detail → Low** thins the vegetation
and reduces terrain detail while keeping the same target artwork.
Low also skips airborne particles, cloud drift, foliage movement, dirt
backstops and the scope lens pass.

Each session also draws its own temperature, station pressure, humidity
and a wind that wanders, gusts, and differs between four zones downrange.
Terrain matters too: a zone on a crest runs faster, one in a hollow is slower
and swirls, and wind across a slope is pushed up or down it (a vertical wind
component the solver feels). Gusts keep changing while the bullet is in
flight, so a lull at the break may not be a lull when it crosses the zone.
The weather meter shows the wind at the shooter with its 20 s average, gust
and lull.

## The physics

`ob/ballistics.lua` ports the parts of the library's point-mass solver that
the game needs (the `crates/openballistics` crate in the OpenBallistics repository),
following the Rust code closely:

- G1 (1924 Ordnance table) and G7 (BRL) drag with the library's
  shape-preserving cubic interpolation; the tables in `ob/tables.lua` are
  generated from the Rust source.
- Site atmosphere from station pressure, temperature and humidity
  (CIPM-2007 moist air, standard lapse with height).
- McCoy's point-mass equations in the earth frame with gravity, drag, wind
  piecewise constant in range, and Coriolis from latitude and heading.
- Inclined line of sight, cant, sight height and bore angles.
- Spin drift from the library's modified point-mass model (McCoy's classical
  yaw of repose), for bullets close to one the library has measurements of.
  `ob/spin_tables.lua` holds that data, from published spark-range firings.
- RK4 with step-doubling error control; requested ranges and wind boundaries
  are landed on exactly.

`tests/compare.lua` runs six reference shots through the port.
`tests/reference_rust.txt` holds the same shots computed by the Rust library
(generated by `tests/refgen/main.rs`, which needs the OpenBallistics Rust crates to build). The two agree to 1.4 × 10⁻⁹.
In the game the solver runs at a relative tolerance of 1e-8, and the air is
read from a 4 m table of the exact model (3 × 10⁻⁸ relative error).

Added on top, and not from the library:

- Which bullets use the measured spin data: those within 0.33 calibres of
  length and 10% of diameter of a measured one. That covers the .308 (168 gr
  Sierra International) and the .50 BMG (M33 ball). It is still another
  bullet's data. Outside the measured speeds the nearest value is held, which
  the library itself refuses to do.
- Spin drift for every other bullet: Litz's empirical formula with Miller's
  stability factor. Miller's factor also sets the stability verdict and group
  size for all rifles.
- The drift is worked out once per session for a level shot in still air, then
  looked up by time of flight. On a 15° slope at 1,000 yd that is about half an
  inch off flying the full model.
- Wind that varies with time as well as range: each zone's wind is sampled
  for the moment the bullet crosses it (using the time of flight from the
  DOPE card), then handed to the solver as range segments.
- The debrief: the miss at the plate is split by running the same shot again
  with one cause removed (no wind, no Coriolis, no dispersion); whatever is
  left is the dialed solution. The library's height-varying wind is not
  ported, so there is no wind-shear model.
- Rifle and shooter dispersion: muzzle velocity spread, rifle precision,
  wobble and breathing.

## Development

The menus leave out the older modes: Season, Quick Match, PRS on its own,
Daily, Local Cup, Quick Play, Skill Challenges, Wi-Fi, the Workshop, Postcards
and the Trophy Room. Their code and tests are still here, and old saves keep
their data. Set `all = true` in `src/modes.lua` to bring the old menus back.

Run every check from the root of this repository with
`sh tools/run_checks.sh` (about 90 seconds; `QUICK=1` skips the long
gameplay scenarios). It exits non-zero on any failure, and both the pull
request check and the publish workflow run it. The individual commands
follow.

```sh
mkdir -p /tmp/shots
texlua tests/storage.lua
texlua tests/perf.lua .
texlua tests/tour_model.lua
texlua tests/season_story.lua
texlua tests/season_book.lua
texlua tests/daily_history.lua
texlua tests/spin_drift.lua
texlua tests/local_cup.lua
texlua tests/controller.lua
texlua tests/headless.lua . /tmp/shots score_flow
texlua tests/headless.lua . /tmp/shots simple_menus
texlua tests/headless.lua . /tmp/shots coach
texlua tests/headless.lua . /tmp/shots regressions
texlua tests/headless.lua . /tmp/shots handheld_hud
texlua tests/headless.lua . /tmp/shots controls
texlua tests/headless.lua . /tmp/shots checkpoints
texlua tests/headless.lua . /tmp/shots arcade_flow
texlua tests/headless.lua . /tmp/shots clubroom
texlua tests/headless.lua . /tmp/shots road
texlua tests/campaign.lua
texlua tests/headless.lua . /tmp/shots handheld
texlua tests/headless.lua . /tmp/shots results
texlua tests/headless.lua . /tmp/shots guide
texlua tests/headless.lua . /tmp/shots season_menu
texlua tests/headless.lua . /tmp/shots season_flow
texlua tests/headless.lua . /tmp/shots daily_flow
texlua tests/headless.lua . /tmp/shots campaign_flow
texlua tests/headless.lua . /tmp/shots campaign_targets
texlua tests/headless.lua . /tmp/shots campaign_marker
texlua tests/headless.lua . /tmp/shots range_art
texlua tests/headless.lua . /tmp/shots atmosphere
texlua tests/headless.lua . /tmp/shots tour_flow
sh tools/build.sh
python3 tools/check_release.py
```

`check_release.py` also rejects a package over 10 MB or one holding
anything but Lua, PNG, OGG and text files. Keep source and reference art
outside `src/` (see `art-source/`).

Other regression checks and captures follow.

```sh
texlua tests/compare.lua . > /tmp/lua.txt && python3 tests/check.py /tmp/lua.txt   # solver vs Rust
texlua tests/visibility.lua                                                         # plates in view
texlua tests/headless.lua . /tmp/shots tour && python3 tests/render.py /tmp/shots   # scripted play + screenshots
texlua tests/headless.lua . /tmp/shots stress                                       # every rifle at every venue
texlua tests/headless.lua . /tmp/shots debrief                                      # miss breakdown adds up, wind sign
texlua tests/headless.lua . /tmp/shots features                                     # calculator, realism, drill, career, logbook
texlua tests/headless.lua . /tmp/shots workshop                                     # rifle builder, custom rifles, save/load
texlua tests/headless.lua . /tmp/shots targets                                      # close-ups of every target kind
texlua tests/headless.lua . /tmp/shots modes                                        # zones, movers, poppers, gongs, slow motion, ghost line
texlua tests/headless.lua . /tmp/shots goals                                        # challenges, daily, field stage, build goals, wear
texlua tests/headless.lua . /tmp/shots parts                                        # workshop parts, tracking error, locks, old rifles
texlua tests/headless.lua . /tmp/shots shop                                         # money, buying parts, old careers, bad save data
texlua tests/headless.lua . /tmp/shots handload                                     # powder charge, nodes, bench, wear, old saves
texlua tests/headless.lua . /tmp/shots wind                                         # gust fronts, mirage, spotter view, No Meter
texlua tests/headless.lua . /tmp/shots delay                                        # sound travel time, duel reports, spotter audio
texlua tests/headless.lua . /tmp/shots versus                                       # Wi-Fi protocol (with packet loss), lobby, three modes
texlua tests/headless.lua . /tmp/shots duel                                         # crawling between spots, best of three, dives, near targets, lost link
texlua tests/headless.lua . /tmp/shots netver                                       # Wi-Fi version check, old builds, lobby messages
texlua tests/headless.lua . /tmp/shots balance                                      # money pace, node finding, PRS and duel difficulty
texlua tests/headless.lua . /tmp/shots prs                                          # PRS course: props, moving, scoring, records
texlua tests/headless.lua . /tmp/shots props                                        # PRS props in the view, moving between them
texlua tests/headless.lua . /tmp/shots season                                       # season: standings, events, saving, rival strength
texlua tests/headless.lua . /tmp/shots share                                        # rifle codes: round trips, typos, screens, careers
```

`texlua` is the plain Lua interpreter that ships with TeX Live. Any
Lua 5.1–5.4 or LuaJIT works. The headless harness mocks LÖVE, drives the game
with scripted button presses, and writes its draw calls. `render.py` (Pillow)
turns those into PNG screenshots. `BALANCE=full` with the `balance` script
prints the full measurement report (see `BALANCE.md`).

Layout: `main.lua`, `conf.lua`, `ob/` (solver and tables), `src/` (game),
`port/` (muOS launcher), `tools/build.sh`, `tests/`.

## Licence

Open Range is free and open source. The game code, including the Lua port of
OpenBallistics, tests, launcher, build tools and asset generators are covered
by the [Mozilla Public License 2.0](LICENSE) (MPL-2.0).

This Source Code Form is subject to the terms of the Mozilla Public
License, v. 2.0. If a copy of the MPL was not distributed with this
file, You can obtain one at https://mozilla.org/MPL/2.0/.

- Original artwork and music use **CC BY-SA 4.0**.
- Original documentation and screenshots use **CC BY 4.0**.
- See [asset licenses and attribution](ASSETS-LICENSE.md), [credits](CREDITS.md)
  and [third-party notices](THIRD_PARTY_NOTICES.md) for details.
- The project reserves trademark rights in the [name and logo](TRADEMARKS.md).
  Avoid implying official endorsement of modified builds.

Published packages include `SOURCE.txt` with the corresponding source link.
The desktop `.love` file is a ZIP archive containing the Lua sources and notices.
