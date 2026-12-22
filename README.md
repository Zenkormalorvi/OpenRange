# Open Range

[![Code license: MPL-2.0](https://img.shields.io/badge/code-MPL--2.0-blue)](LICENSE)
[![Latest release](https://img.shields.io/github/v/release/Zenkormalorvi/OpenRange?label=release&display_name=release)](https://github.com/Zenkormalorvi/OpenRange/releases/latest)
[![PortMaster build](https://github.com/Zenkormalorvi/OpenRange/actions/workflows/portmaster.yml/badge.svg?branch=main)](https://github.com/Zenkormalorvi/OpenRange/actions/workflows/portmaster.yml)
[![Platforms](https://img.shields.io/badge/platforms-muOS%20%7C%20desktop-276653)](https://github.com/Zenkormalorvi/OpenRange/blob/main/SUPPORT.md)

A long range shooting sim for the Anbernic RG35XX Pro (muOS, 640×480), written
in LÖVE 11. You lie behind a rifle with a 5–25× first-focal-plane scope, lase
steel plates, dial elevation and windage, read flags and mirage, and ring steel
out past a mile. Every shot is flown by a Lua port of the
[OpenBallistics](https://github.com/apollo-orbit-dev/openballistics) point-mass
solver, checked against its version 0.13.0. Current version: see `src/version.lua` (shown at the bottom right of the
title screen). See `HANDOFF.md` for how the project is organised and `CHANGELOG.md`
for what changed.

> **For entertainment only.** The simulation may be inaccurate. Do not use
> it for real-world training or safety decisions. See the [disclaimer](DISCLAIMER.md).

[Support](https://github.com/Zenkormalorvi/OpenRange/blob/main/SUPPORT.md) · [Contributing](https://github.com/Zenkormalorvi/OpenRange/blob/main/CONTRIBUTING.md) · [Roadmap](https://github.com/Zenkormalorvi/OpenRange/blob/main/ROADMAP.md) ·
[Code of conduct](https://github.com/Zenkormalorvi/OpenRange/blob/main/CODE_OF_CONDUCT.md) · [Security](https://github.com/Zenkormalorvi/OpenRange/blob/main/SECURITY.md)

## On the RG35XX Pro

Press **X** on the title screen for a one-minute to 90-second round.
For a longer trip, choose **Campaign** and press **Select** for the road map.
In **Settings**, press **Select** to check the controller and center the sticks.

| Campaign road map | Weekly cup |
| --- | --- |
| ![Campaign map](docs/handheld/road.png) | ![Quick Play results](docs/handheld/cup.png) |
| **First Day** | **Trophy Room** |
| ![Medal ceremony](docs/handheld/medal.png) | ![Trophy Room](docs/handheld/trophies.png) |
| **The Range Gazette** | **Handheld settings** |
| ![Season newspaper](docs/handheld/gazette.png) | ![Controller settings](docs/handheld/settings.png) |

Screens captured in desktop LÖVE at 640×480 using test careers, dates and results.

## Install or update

For a pull request build, download **OpenRange-handheld-test** from the
**Check handheld build** workflow while signed in to GitHub. Extract it once
to get `openrange.zip`, then follow the manual steps below. The Wi-Fi catalog
only carries published builds. Back up `ports/openrange/save/` before testing.

Update through the PortMaster catalog or extract openrange.zip using the manual install instructions below. Keep your career data and settings. Verify the version at the lower right of the title screen.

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

After a stage in solo Quick Match or PRS, press **Start → Save and exit**
on the scorecard or next briefing. These formats also support saving during
Campaign. You get one slot. Confirm before replacing an earlier match.

Press **Y** (**G** on keyboard) on the title screen to preview the next
stage. **B** keeps the save and backs out. **A** consumes it and starts the
clock. The checkpoint keeps your setup ID, course seed and completed scores.
Live stages, Season, shared play, Wi-Fi, guide visits and postcard trips
are excluded. Sleep or focus loss pauses offline range play when the system
reports it. A gap of five seconds or more also pauses it. Save before quitting.

## Main menu

![Open Range title screen](docs/title/fresh.png)

Use **up and down** to choose, **A** to select and **B** to go back.
On a keyboard use the arrows, **Enter** and **Backspace**. On the title
screen **B** opens a quit prompt. Confirm with **A** or cancel with **B**.

| Choice | Inside |
| --- | --- |
| Campaign | Start, continue or replay the 16 missions |
| Range Day | Quick Start, Customize, Wind Drill |
| Competition | Season, Quick Match, PRS, Multiplayer |
| Challenges | Today's Challenge, Skill Challenges, Field Stage, Local Cup |
| Clubhouse | Workshop, Logbook, Records and Badges, Postcard Collection, Trophy Room |
| Settings | Feedback, Play rules, System |

**Competition → Multiplayer** offers Quick Play for two and Local Cup on
one handheld, plus Wi-Fi Play on two. Local Cup is also under Challenges.

In Settings, press **Y** or **G** for **About & Credits**.
Use **L1 / R1** or **Q / E** to jump between Feedback, Play
rules and System. Left and right change the highlighted value. Up and down
still move through the full list. Press **Select** or **X** for Handheld
settings. Check the printed face buttons against the muOS layout, remap
eight buttons, or set a separate dead zone for each stick. For **Center
sticks**, rest the handheld on a table and release both sticks. Vibration
starts off and requires controller support. The same page switches between
Compact and Detailed HUDs and toggles menu music. Wi-Fi uses the detailed HUD.

## Quick Play

From the title, press **X** (**F** on keyboard) to play today's course
offline. The handheld's date selects the rival, venue and time limit.
Beat that rival for two career points. Win on three different dates in the
same Monday-to-Sunday week for a cup and eight more points. Each prize
pays once. The course is separate from Today's Challenge.

On the result screen, use **left and right** for earlier days this week.
Press **A** to replay and compare your score with your best pace at the same
elapsed time. Press **X** to share that course. Each player takes a turn,
then both scores appear together. Rematches alternate the starter. Shared
turns leave career records and prizes alone.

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

**Ten Rounds** picks up after T1 with T2, T3 and T4. Clear all ten steps
to finish. Each first-try hit earns one point, plus the usual drill bonus
when eligible. Retries count toward completion. Some steps repeat the same
target before moving farther out. Campaign Field Stages and rival
exhibitions also progress by distance. Daily Debut uses the shared Daily course.

| Chapter | What to expect |
| --- | --- |
| First Steps | Start in Range Day. Finish Wind Drill and a solo Daily, then earn 10 points in a five-stage match. |
| Canyon | Try two badge challenges and a Field Stage with fewer assists. Qualify in the Canyon Classic with 20 points. |
| High Country | Learn the three-stage PRS format, double the Field Stage goal and earn 30 points in the Summit Cup. |
| Finals | Place in the top four against five rivals, score six in a PRS course, reach the podium and earn 60 points in the Desert Open. |

- Use **up and down** to browse missions, **left and right** to change
  chapters, and **Y** to jump to your current mission. **A** starts an
  open mission. On a locked preview it returns to your current mission.
- Press **X** on a mission to see the three medal goals and a guide to
  another part of the game. **A** takes you there. Back out to return to
  that mission. These visits use the regular modes and their normal saves.
  Workshop spending, multiplayer and network access are all optional.
- Bronze opens the next mission. A completed mission shows **B**, **S**
  or **G** for your best medal. After a first clear, **A** shows the next
  mission and **X** replays the event. After a miss, **A** retries it.
- The game saves your best result between missions. Older careers start
  at First Day and keep their existing progress in the other modes.
  Campaign provides each event, so regular venue locks cannot stop your run.
- Daily and postcard credit follow the regular rules. The two rival events are
  exhibitions. Earn at least one point and reach the required place. Ties
  share a place and your active Season standings stay intact.

## Postcard Collection

Open **Clubhouse → Postcard Collection**. The collection keeps all 12
stamps from the former Tour. Each venue has three goals. Challenge badges
and personal bests automatically count, including those in older saves.

- Press **A** on a venue to see its goals. Switch venues with left and
  right and move between goals with up and down. Each goal shows where
  to play it in Challenges or Competition. Press **A** on an unlocked goal
  to start there. Finish to return to that same postcard and check your stamp.
- Collect all three stamps at a venue to earn its landscape. In the
  collection list, press **X** on an earned postcard to pin it to the
  title screen. Press **X** again to follow the campaign scenery.

## Trophy Room

In **Clubhouse → Trophy Room** use **left and right** for tabs, **up and
down** for items and **A** to act. The shelf holds four chapter trophies
and the season championship. Spend game cash on furnishings in **Decor**.
In **Sponsors**, sign a deal, meet the goal, then return to claim the gift
and cash. Pine Ridge Rescue can bring Ginger the cat to your cabin.
The ten-page **Album** marks new milestones with a date and labels older
achievements *Earlier career*.

## Season rivals and records

Open **Competition → Season** and use **left and right** to turn pages. Before
entering, meet the five rivals on the Rivals page. After the first event,
use **up and down** there to compare yourself with each rival. The six boxes
show your wins, losses and ties against that person in event order.

The result screen compares you with the person just ahead in the standings,
or the runner-up when you lead. Equal event scores share a place. Equal
season points go to the player with more wins, then the higher total score.
If both are still equal, you place ahead of a rival.

- Press **Y** (**G** on keyboard) to go straight to the next brief. Back out
  before the clock starts to return to the result. Once it starts, your score
  counts even if you leave.
- Press **A** for standings or **B** for the schedule. Use **left or right**
  on the result to see the scorecard, payout and season bonus. The third
  tab opens **The Range Gazette** with standings and a rival reaction.
- After the final, **Y** opens **Records**. Use **up and down** to browse
  your five most recent finishes. The book includes a completed season still
  present in an older save. Earlier seasons that have already been replaced
  have no scorecards to import. Your existing title count stays intact.

## Daily challenges and Local Cup

Open **Challenges → Today's Challenge** and use **left and right** to switch pages.
The challenge changes with the handheld's local date.

- **Today** shows your best score, latest attempt and streak. Press **A**
  to play. When you finish, choose **A** for solo results or **X** to give
  a guest the same challenge. The handoff keeps both scores hidden until
  the reveal. Only player one earns career credit. The first finish of the
  day pays points. On solo results, press **Y** to retry that date even if
  midnight has passed.
- **History** keeps the 14 most recent dates you played. Use **up and down**
  to compare dates. Each date shows up to eight recent scores, oldest first.
  The day's best stays visible even after it leaves the list. Older saves
  keep their best and any recorded last attempt.
- **Local Cup** is a friendly tournament for two players on one handheld.
  Press **X** on Today or a Daily result, then **A** to begin. Play today's
  challenge, yesterday's and the day before, alternating who goes first.
  The higher score wins each round. Tied rounds give neither player a win.
  Two wins clinch the cup early. Otherwise the player with more wins after
  three rounds takes the cup, with equal wins sharing it. On results, **A**
  continues or starts a rematch on the same dates. **B** leaves the cup.
  Leaving ends the tournament. Cup games leave both players' career progress,
  Daily scores and Logbook untouched.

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

| Game controls | Menu shortcuts |
| --- | --- |
| ![Game controls](docs/handheld/controls.png) | ![Menu shortcuts](docs/handheld/shortcuts.png) |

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
3. Dial the come-up with the D-pad. Check the flags downrange, the mirage at
   high power, and the weather meter (it only knows the wind where you lie).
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

## Modes

- **[Campaign](#campaign)** guides you through 16 missions with optional
  visits to the other modes. Each chapter ends with a qualifying match.
- **Range Day** offers unlimited practice. Choose **Quick Start** for
  Prairie Flats or **Customize** to pick a setup and venue.
- **Quick Match** offers five timed stages per venue, one round per called target.
  Hits score 1 point per 100 yd of distance (scaled by zone, below). Best
  scores are saved per rifle and venue.
- **Competition → PRS** offers three
  timed stages of six rounds shot off awkward props: a barricade at three
  heights, a pitched roof, a tank trap, a tire stack, a slung rope and finally
  prone. You can see what you are resting on at the edges of the scope
  picture. After the last round at a prop you move to the next, which takes five
  seconds of the clock; you can dial on the way but not shoot. The rifle is
  unsettled for a few seconds when you arrive. The rope swings sideways, the
  tires bounce, and the roof and tank trap tip the rifle over: watch the
  bubble level and hold your breath (L2) to bring it back. No target is
  farther than 1,350 yd. Mojave has few near plates, so its course picks its
  own and takes in the 10 in plate at 800 yd. One point a hit,
  two career points each; twelve hits earn the Off the Props badge.
- **Season**: six events against five named rivals with one rifle you pick at
  the start (1,800 fps or faster): four single stages of eight rounds and two
  PRS courses, across all four venues, locked or not. The rivals shoot your
  rifle at your targets in your weather; they differ in how steady they hold,
  how they read wind and how they cope off a prop. They also get your wobble
  setting and forgiving plates; switching part way through an event gives them
  whichever helps more. Places score 10, 7, 5, 3, 2
  and 1. Once an event's clock starts it counts: quitting from the pause menu
  keeps the points you had. The standings track the rival one place ahead, or
  the runner-up when you lead. After each subsequent event you can see how
  the gap changed. The season is saved between sessions. The top three earn 30, 15 and 8 career points, and the winner the Champion badge.
- **Range Day → Wind Drill** has ten rounds at far plates, with a wind call before each.
- **Challenges → Field Stage** has five targets at unknown ranges. The DOPE card is yours, the
  calculator is not, and the rangefinder has three lases. Mil-range off the
  target sizes. Four hits earn the Hunter badge.
- **Skill Challenges** has eleven named stages with a goal (first-round hit, A-zone
  hits, gong rings, a moving target, a small plate at 500 yd, and so on).
  Meeting the goal earns a badge and career points. **No Meter** takes the
  weather meter away and sends a gust front through: read the flags and the
  mirage. From the result, **Try again** restarts the same stage and **Challenges**
  returns to that entry in the list.
- **[Daily](#daily-challenges-and-local-cup)** gives everyone the same
  challenge for the date. Try for a personal best, share one round with a
  guest or play a Local Cup.

## Wi-Fi play

Open **Competition → Multiplayer → Wi-Fi Play**. Two handhelds on the same Wi-Fi network (a phone
hotspot works). One hosts and shows a four-digit code; the other types the
code to join. The host picks the rifle, venue and mode (career locks do not
apply). Game data goes over UDP port 47810, so a firewall must allow it.

Both handhelds need the **same version** of the game (shown at the bottom right
of the title screen). A different one is refused when it tries to join, and
both screens say so. A build older than 0.13.0 cannot name the reason itself:
it shows "Lost contact".

- **Score duel**: both shoot the same six targets in the same weather, and
  you see each other's score live. The higher score wins (Duelist badge).
- **Spotter and shooter**: the shooter has only the DOPE card, no calculator
  and no weather meter. The spotter's screen shows a mil grid with where
  each round landed, the called target and range, and a wind reading. The
  spotter dials a correction (D-pad, L1/R1 change the step) and sends it
  with A; X sends a wind call. Only the spotter's glass shows the mirage, so
  the wind reading is his job. The spotter hears the rifle beside him and the
  steel only when its sound gets back. The shooter sees the calls on screen. Team
  score is the shooter's. Spotting counts towards the spotter's experience,
  which sharpens the wind reading. Four hits earn the Good Team badge.
- **Sniper duel**: each of you is the other's target, one silhouette at a
  range both rifles reach. A hit scores 4, C 2, D 1. First to 8 points takes
  the round, or 12 when the silhouette is closer than 600 yd; otherwise the
  most points in two minutes (three beyond 1,100 yd). Best of three rounds, and if
  rounds are level the total points decide (Duelist badge). Seven seconds
  separate rounds. A silhouette closer than 600 yd is a small one. X puts you
  behind cover for two seconds, ready again 2.5 s after. A round already fired
  misses if you get down at least 0.7 s before it lands: a **dive**. You stay
  down until it has passed, and cover then takes 30 s to be ready again. Only
  long shots give much time for it: with a .308, about 1,000 yd and beyond. A duel has no
  slow motion. While you are down, D-pad left or right **crawls** you to the next
  spot (left, centre, right), one move each time, and the other shooter has to
  find you again. You cannot shoot from behind cover. A hit forces you into
  cover for three seconds. When the other shooter fires you see the flash at
  once (unless the rifle is suppressed) and hear the report only after it has
  crossed the ground. A near miss cracks past first, and a hit lands before you
  hear the shot.

If the LÖVE build has no `socket` library the screen says so instead of
crashing.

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
- **Records and badges** (Clubhouse → Records and Badges): longest hit per
  rifle, best streak, wind-call accuracy, and fifteen badges.

## Realism you have to manage

- **Mirage.** From about 10x on warm ground, shimmer streams across the
  scope. Upright and boiling means calm; leaning about 45 degrees is roughly
  3-4 mph of crosswind; nearly flat is 10 mph or more. It leans the way the
  wind blows, and it shows the wind at the distance you are focused on (the
  lased range, or the called target), so lase near and far to compare.
- **Gust fronts.** The wind can turn mid-stage: a surge, then a new strength
  and direction that stay. A front sweeps the range zone by zone, from the far
  end or from the firing line, so the flags and mirage may change before the
  wind where you lie does. One match stage per venue has one, as do No Meter,
  about half of field, daily and Wi-Fi rounds, and Range Day every few minutes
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

## Career, drill and logbook

- **Career points** come from matches (your score), Wind Drills, challenges
  and badges. Each also pays $20 for parts (see Rifle Workshop). Points
  unlock rifles and venues and raise your rank. Settings → Career locks turns
  the locks off.
- **Wind Drill:** ten rounds at far plates. Call the wind in the calculator
  before each shot. You are scored on hits and on how close your calls were;
  the debrief and session summary show whether you tend to call the wind too
  light or too strong.
- **Logbook** (Clubhouse): every shot is saved (the last 300) with range,
  miss, effective wind and your call, plus hit rates by range and rifle.
- **Session summary** (pause menu): what moved your bullets on average.

## Rifle Workshop

Clubhouse → Workshop builds your own rifle (up to six, saved with
your settings). Start from any preset, then set:

- caliber, bullet weight and length, drag model (G1/G7) and ballistic
  coefficient;
- the **handload**: cartridge, powder charge and seating depth (see below);
- twist rate and twist direction. Left-hand twist pushes spin drift left;
- scope height and zero distance, and the reticle;
- **parts**, each with a price and the career points that put it on sale
  (see "Money and parts"):
  - **Barrel** (20-30 in; length sets velocity, stiffness sets accuracy and
    heat, stainless lasts longer; carbon is light and expensive);
  - **Action** (budget to benchrest: the basic accuracy, 0.85 to 0.15 MOA);
  - **Stock or chassis** (weight, recoil, how steady the rifle holds, bedding);
  - **Trigger** (how much the shot is disturbed);
  - **Muzzle device** (brake: -40% recoil, loud and dusty; suppressor: quiet,
    -25% recoil, a little slower);
  - **Optic** (zoom range and how true the turrets are. A budget scope tracks
    3% short, so a long shot lands low; the debrief shows "Scope tracking" as
    a cause).

Accuracy follows from action, barrel, stock and trigger together. Weight is
summed from the parts, and a heavier rifle kicks less. Rifles saved before
parts existed keep their numbers and get a matching set of parts when you
edit them (the accuracy snaps to the nearest action).

The right-hand panel updates as you change things: Miller stability with a
verdict, muzzle energy, recoil, how far the bullet stays supersonic, and a
drop and spin-drift table in standard air. A twist too slow for the bullet
leaves it under-stabilised: groups open up, and below 1.0 it tumbles and
loses drag as well, so the range warns you. Custom rifles show up in the
rifle list for every mode. L1/R1 take big steps; X deletes in the workshop and
Start takes the selected rifle to the bench.

### Money and parts

Every career point you earn also pays $20. Points still decide what is on
sale; money buys it. In the builder a part you do not have shows its price,
and the **Save rifle** row shows what saving will cost. Nothing is spent
while you browse or bench test.

- Starter parts (on sale from the start) are free.
- A part is bought once and then fits any rifle you build, even after the
  rifle it came on is deleted.
- Parts already on a saved rifle stay on it at no charge.
- A career from before this keeps every part its points had unlocked and
  every part on its saved rifles. It starts with $0 and earns from there.
- Settings → Career locks off removes the budget: everything is free, and
  rifles built that way give you nothing to keep for later.
- Re-barrelling a worn rifle is free.

### Handloading

A new build is loaded by hand instead of having a velocity typed in:

- **Cartridge** sets how much powder fits behind the bullet (.223 to .50 BMG;
  .22 LR is factory ammunition with nothing to adjust).
- **Powder charge** runs from 8% under the middle load to 6% over it. More
  powder is faster, with more recoil, a shorter barrel life and a pressure
  note (Mild, Normal, Warm, Hot, Over max).
- **Seating depth** is the bullet's jump to the rifling. Seated into the lands
  it also raises pressure.

Velocity does not climb in a straight line. Each combination of cartridge,
bullet and barrel has two **nodes**: charge steps where the velocity flattens,
its spread (SD) is small and the groups tighten. It also has one seating depth
that shoots best. The workshop shows only the smooth "book" velocity, so you
find the rest by shooting. Rifles saved before handloading keep the velocity
and SD they had ("as saved") until you change the cartridge, charge or seating.

### The bench

**Bench test** (last rows of the builder, or Start on a saved rifle) is a rest
and a sheet of paper at 100 yd in still, standard air. L1/R1 switch between:

- **5-shot group**: group size (in and MOA), average velocity, SD, extreme
  spread and the chronograph string. The last eight groups are written down
  with the rifle, and the best one is shown in the workshop.
- **Ladder test**: one round at each of the 15 charge steps, plotted as
  velocity and height on paper with the change from step to step under each.
  A node is where both flatten. One pass is noisy; more passes add up on the
  same sheet. X takes fresh paper.

D-pad left/right changes the charge and up/down the seating depth. A or R2
shoots, B stops a string or leaves. Every round wears the barrel.

Building is a small game of its own:

- **Barrel life** follows the load. Hot, small-bore loads wear out in a few
  hundred rounds, mild ones last thousands. Each round wears the barrel by
  what its own load costs, so backing off later does not undo it. A worn barrel
  loses up to 3% velocity and gets less accurate; Y in the workshop re-barrels.
- **Build goals** (workshop list): nine briefs such as "Long Reach" or "Soft
  Touch", "Featherweight" or "Bargain Hunter" with requirements on recoil, weight,
  cost, accuracy, wind drift, drop and so on. Goal builds ignore the unlock levels.
  The builder shows a live checklist; saving a rifle that meets it earns a
  badge and career points. If
  you cannot pay for the parts, the badge is still yours but the rifle is not
  kept.

### Rifle codes

SELECT on a saved rifle in the workshop shows it as a code: about 8
characters for a fresh build, around 13 for a tuned competition rifle, never
more than 28. Someone else types it in with **Enter a code** in their
workshop (D-pad over a grid; A types, X deletes, Y clears, START builds).
The rifle appears as soon as the code checks out, and any single wrong
character or swapped pair is caught. The code carries the bullet, handload,
parts, twist, scope height, zero and reticle, so both players have the same
nodes to find; bench results and barrel wear stay behind. A career still
applies: the parts must be unlocked and paid for before the rifle can be
saved. Only handloaded rifles have codes (an old rifle with a saved load
needs its Cartridge changed first).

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
