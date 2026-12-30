# Open Range: handoff

## Handheld UI review

The Logbook now fits rifle names and miss values into separate columns. Records highlights the active badge and explains empty rifle records. The compact HUD separates Pause from its button, labels the range action Measure and keeps tags clear of the reticle. Distant Mojave terrain fades into the painted mountains.

All 54 LuaJIT checks, package verification and both desktop LÖVE 11.5 playtest launches passed. Review the Logbook, Records and missions 11, 12 and 16 before merging. Physical handheld performance remains untested.

Automatic PortMaster releases publish openrange.zip and SHA256SUMS from checked main builds as pre-releases. Only the owner marks one Latest. [AGENTS.md](AGENTS.md#when-a-handheld-test-is-needed) says when that needs a handheld test. Verify the first download after merge. Device testing is pending.

## Automatic play test

`python3 tests/boot.py` installs `dist/openrange.zip`, starts it with `Open Range.sh` and plays it in real LÖVE: every range preview, a Range Day shot, sleep and wake, Records, Settings and all 16 missions. It then restarts and checks that progress was kept. GitHub runs it on every pull request and before publishing, and attaches the screenshots.

It uses a system LÖVE with software graphics, not PortMaster's `love_11.5` runtime or an ARM processor. It cannot judge frame rate, sound or the feel of the buttons. When a screen or mission is added, add it to `tests/boot.lua`.

## Current build

v0.33.0 adds a read-only range preview to the title. Check the gold badge, browse all four landscapes, then return to the same row on the handheld. Physical device testing is pending. The game reads its release number from `src/version.lua`. The handheld build is `dist/openrange.zip`.

## 0.32.0 simpler menus

- `src/modes.lua` holds one switch, `all`. With it off, the title, records,
  badges, rewards, story and controls leave the older modes out. Nothing was
  deleted, so turning it on brings them back.
- The campaign text has one version, written for the simple menus. Its guide
  visits only go to Settings, Logbook, Records and Range Day.
- Mission 3 uses the new `stage` mode in `src/range.lua`. Its marks match the
  old Daily mission, because saved scores are checked against them.
- `tests/simple_menus.lua` walks every shipped screen and fails if one mentions
  a removed mode. The list of scripts in `tests/headless.lua` that run with the
  older menus is next to where the game is loaded.
- Next step if the simple game stays: delete the unused code.
- Missions 5, 10, 14 and 16 changed event or rifle. `C.migrate` runs once per
  profile (`career.campaign_v`) and resets a cleared one to its new bronze, as
  the old score means nothing on the new marks. If a mission's event changes
  again, raise `C.VERSION` and extend that function.
- Medal marks were checked by a scripted shooter playing the real game, ten runs
  at three skill levels on the final. It always gets the calculator right, so a
  beginner will do worse. Nobody has played them by hand yet.
- `src/coach.lua` is the guided first shot in mission 2. It reads the state of
  the range and never blocks a button. It shows until the mission is cleared.
- `U.fresh_seed` spreads out clock seeds for new sessions. `U.rng` itself is
  unchanged, because mission weather and Wi-Fi play depend on it.

## 0.31.1 bug fixes

`tests/regressions.lua` has a check for each fix; all of them fail on 0.31.0.

- `Solver:run` leaves the points it reached in `self.out` when it raises an
  error. `S.fire` keeps them. The error itself is unchanged.
- `R:bank` closes whatever is finished but not signed off. `R:leave` and
  `love.quit` both call it. Do not record results anywhere else on the way out.
- `career.season.open` holds the event being shot: `{ k, you, r }`. It is
  written when the clock starts, on each scoring hit and at the end of a stage,
  and `app:settle_season` turns it into a result at the next start. A crash or a
  flat battery therefore also ends the event with the score so far.
- `love.update` calls `R:run_behind` while Settings covers a Wi-Fi match.
- Still in yards on purpose: the scoring rule, build goals, badges and the
  written notes on rifles and challenges.
- Check on the device: a season hit now writes the save file. Look for a stall
  on impact with the performance overlay. Also close the game with the system
  shortcut in the middle of a season event and start it again.

## 0.31.0 OpenBallistics 0.13.0

The original port came from v0.7.0. The point-mass solver, air and G1/G7
tables give identical reference numbers at v0.13.0. What was added since is
mostly about the coefficients of a spinning bullet.

- `ob/ballistics.lua` flies a spinning bullet when a shot has `spin`. Nothing
  in the game sets it except `drift_curve` in `src/shot.lua`, which runs once in
  `S.zero` and leaves `rifle.drift_rows`. `S.spin_drift` looks the drift up by
  time of flight. Without rows it uses Litz's formula.
- `S.spin_reference` picks the measured bullet. The length limit is the
  library's own (`STUDY_SPAN_TOTAL_LENGTH_CALIBERS`), the diameter limit is ours.
- `ob/spin_tables.lua` is generated by `tests/refgen/spin_tables.rs`. Do not
  edit it by hand.
- Left out of the game: mass properties from a drawing, the Moore 1972
  estimates (below Mach 1.18 only), coefficient uncertainty bands, coefficient
  origin records and the armour-piercing and 5.56 mm data.
- Zeroing with a measured bullet takes about 25 ms longer on a desktop. Check
  on the device that editing a .308 in the Workshop still feels quick.

## 0.30.0 art and lens

The range art was redone with Gemini in Google AI Studio. Its reference
images are in `art-source/gemini/`, outside `src/`, so they stay out of the
package. `tools/range_art.py` and `tools/landscape.py` still make the 0.29
art and would overwrite the 0.30 sheets in `src/art/`.

- `src/scope_fx.lua` holds the terrain shader, the cached terrain heights and
  shadows, and the lens pass (a 432 px canvas drawn through one shader). The
  lens runs on High only. Do not add distortion to it: the reticle is drawn
  on top afterwards and must line up with the scene.
- `src/scope.lua` draws the dirt backstops (`berm_outline`). The visibility
  test checks with `Scope.target_shapes` that no backstop covers a target
  behind it.
- `src/rifle_art.lua` draws the rifle on the bench in rifle selection and the
  Workshop. `src/audio.lua` pools up to 24 voices; always set pitch on reuse.
- `preview/` is Gemini's browser mock-up of the new look (`npm run dev`,
  localhost only). It is not the game and is not packaged.
- Run `sh tools/run_checks.sh` before merging. The publish workflow runs it
  too, so a failing check now stops a release.

## Where to make changes

- `src/arcade.lua` stores this week's best scores and pace samples. `src/arcade_view.lua` draws Quick Play. Shared scores stay in memory.
- `src/checkpoint.lua` validates one between-stage save. Returning from a preview preserves it. Starting the next stage consumes it with a verified profile write.
- `src/handheld_menu.lua`, `src/input.lua`, `src/handheld_hud.lua` and `src/adaptive.lua` handle calibration, controls, the compact HUD and Auto detail.
- `src/campaign_road.lua` and `src/campaign_story.lua` read mission records and the current Season. `src/gazette.lua` draws Season coverage. `src/clubroom.lua` manages decor, deals and dated milestones.
- Rebuild scenery for the new menus with `python3 tools/road_art.py` and `python3 tools/clubroom_art.py`. The theme generator `python3 tools/theme.py` needs NumPy and FFmpeg. Generated files ship with the game.

`src/menu.lua` routes the menus. The illustrated screens live in
`src/title_menu.lua`, `src/venue_menu.lua`, `src/challenge_menu.lua`,
`src/season_menu.lua`, `src/daily_view.lua`, `src/campaign_view.lua` and `src/settings_menu.lua`. They share the header,
tabs, palette and footer in `src/guide.lua`. `src/range.lua` draws event results.
`main.lua` connects the optional counters in `src/perf.lua` and the two independent
save slots in `src/storage.lua`. The plain-data reader lives in `src/util.lua`.

`src/range_art.lua` loads the shared sprite sheets and one skyline at a time.
`src/scope.lua` draws the terrain strips and scenery in depth order. Rebuild
the illustrated range assets with `python3 -B tools/range_art.py` using
Pillow and NumPy. This includes the ground tiles and sky from
`tools/landscape.py`. The generators and comparison captures in
`docs/range/` and `docs/weather/` stay off the handheld.
`src/atmosphere.lua` selects cosmetic weather using the venue, sun and
existing session seed, with no new save data. Terrain uses a single
texture sample for distance haze and falls back to vertex tint if the
shader is unavailable.

## Run, test, and package

From the repository root run `love .` for local play. Build with `sh tools/build.sh`, then run `python3 tools/check_release.py` to compare the packaged game with this checkout.

## Release checks

Run the checks in the README first. Merging game changes to `main` triggers
PortMaster publication. Check the candidate ZIP on the RG35XX Pro before merging.

- [ ] Confirm both muOS face layouts, stick centering, remaps and button prompts. Test optional vibration if SDL exposes it.
- [ ] Compare Auto, High and Low in a busy scene. Check both HUDs and pause. Record frame pacing with the performance overlay.
- [ ] Suspend during a solo stage, then wake. Check for a pause without lost time. Save after a stage, relaunch, preview with Y, back out, resume, then finish. Verify exactly one payout.
- [ ] Check X Quick Play, pace, rematch, alternate starts and weekly wins. Check the clock and date before playing.
- [ ] Open the Campaign map with Select. Check invitations, postcards, the Gazette, sponsorships, album dates and decor after restarting.
- [ ] Record the commit, release number, package filename, runtime or device, and result.
- [ ] Start the package with a fresh profile. Read the lower-right version and use the focused primary action.
- [ ] Check that Prairie T5 is clear of T10 on both detail settings. Continue from First Day into Ten Rounds and confirm the first three calls are T2, T3 and T4.
- [ ] Confirm Campaign is first. Check all six rows and cancel the quit prompt. Open Campaign with A and try the controls guide with X. In First Day confirm the bronze prompt offers Finish or Keep playing, then check the payout.
- [ ] In Ten Rounds check that T2 stays highlighted until a scoring hit. Confirm T3 is next. Repeat on a timed stage and verify the clock continues during retries.
- [ ] Restart between missions. Check the current mission and the last medal, including with swapped buttons. Try a locked preview and an optional guide visit.
- [ ] Try each chapter's closing match with career locks on. Check that the two rival exhibitions leave a running Season unchanged. Compare difficulty across chapters with a new player.
- [ ] Open Settings, change a preference, back out and relaunch. Verify the preference and active input prompts.
- [ ] Cycle through all four venue headers and read the lock text. Try left/right in Season, then L1/R1 in Settings. Verify that repeated up/down still wraps.
- [ ] Start play, open the in-game menu, resume, then use the labeled exit action.
- [ ] Update over a copy of the previous installation and verify prior progress and settings where supported.
- [ ] Open Clubhouse → Postcard Collection and check stamps against existing records. Replay a completed challenge, check its badge reward stays paid only once, then choose an earned postcard with X and relaunch.
- [ ] Inspect a locked postcard goal. Use Back to return to the same Clubhouse row. Check the button prompts with Swap A/B on.
- [ ] On Season results, compare the scorecard and standings. Press Y for the next event, then back out before it starts. Check that viewing a rival and returning to results leaves points unchanged.
- [ ] Open Records after a final. Start another season, relaunch and verify the previous finish, titles and points. Check all five portraits and the win, loss and tie indicators.
- [ ] On a disposable copy, verify that a damaged primary loads its backup, displays a notice and survives a second restart.
- [ ] Enable Performance. Record FPS, longest frame and counts over 34 and 50 ms during a minute each on the title, in a busy venue and on results. Check both scenery settings. Aim for sustained 30 FPS or better in play and flag repeated stalls over 50 ms. Repeat with the display off to check input feel.
- [ ] Read the five-stage scorecard and the bottom of a full Logbook at 640×480. Check for clipped prompts with Swap A/B enabled.
- [ ] Open Wi-Fi Play on both devices and compare the lobby versions.
- [ ] Open Challenges → Today’s Challenge and start with A. Retry with Y, relaunch and check History, the payout and streak. Repeat with Swap A/B on.
- [ ] Share a Daily and a Local Cup. Check the handoff hides the first score, player two opens round two, and a rematch uses the same dates. Leave a Cup in progress and check the career, Daily scores and Logbook.

## Known issues and next priorities

Physical RG35XX Pro and two-device verification for v0.29.1, v0.30.0,
v0.31.0 to v0.32.0 are pending. For 0.30.0, nobody has measured the new art on the device yet,
and the shaders have not been compiled outside LÖVE. Check that the game starts and the scope
draws, then record FPS and the longest frame with the performance overlay
at all four venues on High and Low, in rain, dust and snow. Texture memory
for the art roughly doubled (about 15 MiB uncompressed, from 7.4).
In Ten Rounds, check that the gold T2 arrows on the right change to
brackets when T2 enters the view. Repeat with regular labels off.
Headless drawing operation counts measure scripted rendering work. Use the
device for frame pacing and actual draw call measurements.

A long range shooting sim for the Anbernic RG35XX Pro (muOS, 640x480), written
in LÖVE 11. Ballistics come from a Lua port of the OpenBallistics point-mass
solver. The release number lives in `src/version.lua`.

## Menu navigation in 0.26.0

`src/title_menu.lua` defines the six choices and their submenus. Use
`app:back_menu()` to restore a parent menu or guide and `app:go_title()`
for the default Campaign selection after play. The postcard view in
`src/postcard_menu.lua` reads existing profile data through `src/tour.lua`.
The `tour_flow` test covers the collection and the `guide` test covers
the new navigation. Screens in `docs/title/` come from desktop LÖVE.

## Test history

The 0.28.0 `atmosphere` test covers all eight conditions, deterministic
motion, particle clearance, Low detail and independence from game state.
The 800-frame desktop pan and zoom check across all venues at both settings
averaged 63.8 draw calls per frame with seed 7567, compared with 65.9 for
0.27.0. Peak reported texture memory rose from 3.56 to 4.06 MiB.
These desktop counts do not establish frame rate on the RG35XX Pro.
Check rain, dust and snow on device as well as clear skies.

The 0.27.0 `range_art` scenario checks 144 views covering every target,
both detail settings and two zoom levels. It checks artwork reuse, terrain
batch bounds, decoration clearance and label placement. On device, pan
across all four venues on both settings. Check Alpine T1 and T8 together
and watch for frame spikes on the first visit to a venue.

The 0.26.2 `campaign_marker` scenario checks eight directions, badge
placement, label settings, camera transitions, pause and standalone play.
Desktop LÖVE captures are in `docs/campaign/marker-*.png`.

The 0.26.1 `campaign_targets` scenario simulates delayed results, misses,
incorrect plates, non-scoring edges and successful retries. It checks
Campaign progression, PRS changes, timing and standalone behavior.

For 0.26.0 a desktop walkthrough used synthetic results for all 16 missions.
An isolated 0.25.0 save with two completed missions, a running Season and
a pinned landscape survived upgrade, restart and backup recovery.

For 0.25.1 all 30 headless scenarios passed. The packaged 16-mission
walkthrough used synthetic results. Desktop LÖVE renders at 640×480
showed T5 clear of T10 at four zoom levels on both detail settings.
Run `lua tests/visibility.lua .` for spacing and `campaign_flow` for ordering.

For 0.25.0 the scripted walkthrough completed all 16 missions with synthetic
results, visited every guide destination and checked chapter saves, failed
attempts, retries across midnight and a separate active Season. Desktop
LÖVE 11.5 at 640×480 checked 1,343 screens including 447 save warnings.
Campaign peaked at 31 draw calls. The fresh title stayed at 15 draw calls
per frame and 399,360 bytes of texture memory after warmup. The packaged
game upgraded a 0.24.0 career and reopened recovered saves and Logbook.

For 0.24.0 all 29 scripted scenarios passed. Desktop LÖVE 11.5 at 640×480
rendered 1,755 Daily frames across 297 configurations. All 72 pairs of
handoff screens matched pixel for pixel below the diagnostics strip when
the hidden scores and hit counts changed. History peaked at 44 draw calls
with diagnostics and a save warning. The fresh title stayed at 15 draw
calls per frame and 399,360 bytes of texture memory. The packaged game
preserved Daily scores, Tour progress, Season records and the Logbook
across a 0.23.0 upgrade, a restart and recovery from damaged primary files.

For 0.23.0 all 28 scripted scenarios passed. On desktop LÖVE 11.5 at
640×480, 117 configurations covered 2,097 Season menu and result frames.
The peak was 44 draw calls with diagnostics and a save warning enabled.
The fresh title stayed at 15 draw calls per frame and 399,360 bytes of
texture memory. The package loaded a 0.22.0 profile, preserved Tour progress
and a completed season, opened a new season, restored a damaged profile and
Logbook from backups, and reopened the recovered files.

For 0.22.0, all 27 scripted scenarios passed, including a Tour run with
synthetic results. Desktop LÖVE 11.5 at 640×480 loaded a packaged 0.21.0
profile, credited a badge and a personal best, and kept the chosen postcard
and Logbook across a restart. In 60 measured frames the fresh title still
used 15 draw calls per frame and 399,360 bytes of texture memory. Offscreen
checks covered 1,440 menu frames across 60 configurations.

For 0.21.0, the 26 headless scenarios include `guide` and `season_menu`.
Desktop LÖVE 11.5 reported 15 draw calls per frame for a fresh title,
compared with 18 in 0.20.0. Both samples used 640×480, diagnostics off,
10 warm-up frames and 60 measured frames with the final batch flushed.
The menu image uses 399,360 bytes of texture memory. The packaged game
opened a 0.20.0 profile and Logbook, restored both after simulated damage
and reopened the repaired files. Offscreen checks covered the bounds of
57 menu states with both keyboard and gamepad prompts.

For 0.20.0, all 24 headless scenarios, visibility, reference and package
checks passed. The storage and performance tests ran under Lua 5.3 and
LuaJIT. Desktop LÖVE 11.5 loaded the packaged game at 640×480, upgraded a
0.19.1 profile and Logbook, recovered both after truncation, and reopened
the repaired files. The desktop test used synthetic frame intervals.

### Previous release checks

All 22 headless scenarios passed for 0.19.0, alongside visibility and the
Rust reference comparison. A Linux offscreen smoke test in real LÖVE 11.5
exercised keyboard prompts on a fresh save, Quick start, Customize, Daily
handoff, hidden scores and the final tie screen. RG35XX Pro checks still
require a device, especially
frame rate (mesh terrain, movers, impact camera), texture generation time at
start-up, exact text widths (`render.py` wraps `printf` and measures with
DejaVu, which is close to but not the LÖVE font), controller mapping through
PortMaster, and the Wi-Fi code
(LuaSocket UDP; tested only through an in-memory transport). Since 0.7.0 also:
the cost of drawing the mirage, how loud and well timed the delayed sounds are,
and the new duel messages between two real handhelds. Since 0.13.0 also: the
version check between two real handhelds, the cost of drawing the PRS props
(`stress` does not cover it), the pause while a season event works out the
rivals' scores, and typing a rifle code on the D-pad. Since 0.18.0 also: dives
between two real handhelds, and how visible a small duel silhouette is on the
real screen.

## Continuing from 0.25.0

- `src/campaign.lua` defines four chapters and their medal goals. The optional `career.campaign` array holds the best value for each mission in order, including a failed attempt at the current mission. Keep indices stable across versions. Exhibition values run from six for first to one for last, with zero for a scoreless attempt.
- `src/campaign_menu.lua` launches ordinary events and saves a result when the event finishes. Its two exhibitions use temporary Season tables. Each mission uses the existing event rewards. The guide sets a return address for the next exit to the title. Regular play has no mission number.
- `src/campaign_view.lua` loads the 200×40 chapter pins on demand. Rebuild the sheet with `python3 tools/campaign_art.py` and Pillow. Screens under `docs/campaign/` use synthetic scores.
- Run `tests/campaign.lua` for save validation and medal thresholds. Run the `campaign_flow` scenario for navigation and the full route, including exits and replays.

## Continuing from 0.24.0

- `src/daily_history.lua` retains eight scores per date in `career.daily.runs` for the 14 latest dates played. The older `best` and `attempts` fields still hold the best and latest. Only a recorded attempt enters the chart. Calendar arithmetic works across leap days and daylight saving changes.
- `src/daily_menu.lua` keeps the launch date through retries and handoffs. `src/local_cup.lua` holds the first score privately until the other player finishes. Only the original one-round handoff records an owner result. Cup state stays in memory.
- `src/daily_view.lua` loads the 160×40 icon sheet on demand. Run `python3 tools/daily_art.py` with Pillow to recreate it. The screenshots under `docs/daily/` use synthetic scores.
- Run `tests/daily_history.lua`, `tests/local_cup.lua` and the `daily_flow` scenario to check save migration, score limits, all 27 win and tie sequences, swapped controls, rematches and mid-Cup exits.

## Continuing from 0.23.0

- `src/season_story.lua` reads standings and results without changing either. `src/season_result.lua` keeps the scorecard while the next brief is open. Starting the event releases the previous card.
- `src/season_book.lua` shows the completed table directly and saves its summary when a replacement season is confirmed. The optional `career.season_book` holds at most five entries. Archive keys combine season number and seed. Missing history leaves lifetime titles alone.
- `src/season_cards.lua` loads the 200×40 portrait sheet only when a portrait appears. `python3 tools/rival_art.py` regenerates it with Pillow. Only the PNG goes into the game. The 640×480 examples under `docs/season/` use synthetic scores.
- Run `tests/season_story.lua`, `tests/season_book.lua` and the `season_flow` scenario alongside `season_menu`. These cover dialogue, tiebreaks, repeat visits to results, interrupted events, history, archive limits and old profiles.

## Continuing from 0.22.0

- `src/tour.lua` builds each snapshot from the existing profile. The only new saved value is `settings.postcard`, an earned venue ID or the empty string for automatic title art.
- `src/tour_menu.lua` handles browsing. `src/tour_play.lua` opens regular events and reads the updated profile after the normal award path runs. `src/tour_result.lua` draws the result. The captures in `docs/tour/` stay outside the handheld package.
- Run `texlua tests/tour_model.lua` for saved records, lock boundaries and route order. The `tour_flow` scenario exercises navigation, rewards, exits, retries and postcard persistence. The older `tour` scenario remains a general game walkthrough.

## Continuing from 0.21.0

- The four 320×72 landscapes and the wordmark are packed into `src/art/venues.png`. The game draws the selected strip at 2× using nearest filtering. The sheet and all five quads are shared by every screen. The handheld needs only the checked-in PNG.
- Run `python3 tools/venue_art.py` with Pillow to regenerate the sheet after an art change. Keep its order and dimensions in sync with `src/guide.lua`. Build and check the ZIP afterward.
- `guide` covers keyboard and controller page jumps, preserved focus, both unit systems, venue and challenge locks, and atlas reuse. `season_menu` covers page navigation, tied results, missing entries and cancellation. The illustration generator and the desktop captures under `docs/menus/` stay outside both game archives.

## Continuing from 0.20.0

- `handheld` checks menu navigation, progress, warning text, settings persistence and a 300-entry Logbook. `results` covers stage spacing, multiple rewards, retries and guest isolation.
- `tests/perf.lua` checks raw elapsed time, slow-frame thresholds, the disabled path and runtimes without graphics stats.
- `tests/storage.lua` simulates legacy data, damaged copies, interrupted writes and SD card failures. Each save has one backup generation. A read error blocks writes to the affected pair until a clean restart.

## Continuing from 0.19.0

- The Range Day title row takes confirm for Prairie Flats and X for Customize.
  Quick start leaves the saved custom selection intact. Completing the optional
  hit-and-debrief objective sets `career.range_intro_done`.
- Challenge results replay the same seed or reopen the challenge list at the
  attempted entry. Daily stores the latest owner attempt per date in
  `career.daily.attempts`, pruned alongside the 14 best scores. Older saves
  have no previous-attempt value until a new result is recorded.
- Daily handoff records player one, then starts a fresh range from the
  original date. Time stands still on the Daily brief. The first score stays
  in memory during the guest run. Guest shots draw normal in-session feedback
  and leave career records, rewards, streaks and the logbook to the owner.
- `Season.rival_story` derives the nearby rival and the last event's change
  from saved results, using the usual standings tie-breaks. `I.prompt`
  resolves marked action names for the current input device.
- `love.update` passes bounded simulation time and elapsed frame time into
  the scene. Live stage countdowns consume elapsed time while playing. The
  pause menu and settings freeze the single-player clock.
- The `goals` regression scenario covers the new Range Day, Challenge and
  Daily paths, guest isolation and clock expiry at 10 and 60 FPS. The
  `season` scenario checks changing rivals. On handheld, check the title
  shortcuts with swapped buttons and pass the device between two players.

## Layout

- `main.lua`, `conf.lua`: app, settings, career/save, scene switching.
- `ob/`: the solver port (`ballistics.lua`) and drag tables (`tables.lua`).
- `src/`: `data.lua` (rifles, venues, matches, challenges, badges, parts, build
  goals), `world.lua` (venue, targets, wind zones, terrain), `shot.lua` (firing,
  hit test, miss analysis), `range.lua` (the range scene: modes, HUD, debrief),
  `scope.lua` (scene drawing), `menu.lua` (title, settings, workshop, builder,
  challenges, Wi-Fi lobby), `builder.lua` (rifle builder fields and preview),
  `targets.lua` (target kinds, zones, scoring), `spotter.lua` (spotter styles),
  `net.lua` (Wi-Fi session), `spot.lua` (spotter's screen), `handload.lua`
  (cartridges, nodes, pressure, wear factor, saved-load checks), `bench.lua`
  (the load bench: groups and ladders), `mirage.lua` (heat shimmer for the
  scope and the spotter screen), `shop.lua` (the parts budget), `duel.lua` (sniper duel
  spots and rounds), `prs.lua` (PRS course, picking its targets), `props.lua`
  (the PRS props seen in the scope), `season.lua` (the season, its rivals and
  their shooting), `share.lua` (rifle codes), `audio.lua`,
  `input.lua`, `fonts.lua`, `util.lua`, `version.lua`.
- `tests/`: headless harness and checks (see below); `balance.lua` holds the
  balance measurements, reported in `BALANCE.md`.
- `port/`: PortMaster `port.json` and launcher `Open Range.sh`.
- `tools/build.sh`: builds `dist/openrange.love` and `dist/openrange.zip`.
- `dist/`: the latest builds, written by `tools/build.sh` (ignored by git).

## Build, run, test

- Desktop: `love .` (or `love dist/openrange.love`). Build: `sh tools/build.sh`.
- Install on muOS: unzip `dist/openrange.zip`; `Open Range.sh` goes in
  `ROMS/Ports/`, the `openrange/` folder in `ports/`. It needs PortMaster's
  `love_11.5` runtime.
- Tests (need `texlua` or any Lua 5.3; create the output folder first):
  - `texlua tests/compare.lua . > /tmp/lua_out.txt; python3 tests/check.py /tmp/lua_out.txt tests/reference_rust.txt`
    (solver against the Rust reference; expect about 1.4e-9)
  - `texlua tests/visibility.lua .`
  - `mkdir -p /tmp/r_X; texlua tests/headless.lua . /tmp/r_X X` for X in
    `tour stress debrief features workshop gallery targets modes goals versus parts
    handload wind delay shop duel prs netver balance props season share`.
    Some tests walk the title menu with D-pad presses; adding a title entry
    means updating those counts.
    A failed check prints `FAIL:` and `N checks FAILED` but the exit code is
    still 0, so search the output; do not rely on the exit code.
    `BALANCE=full` with `balance` prints the measurement report.
    Each prints `... checks passed` (tour, gallery, targets and stress just run and
    capture). Draw calls go to JSONL; `python3 tests/render.py /tmp/r_X` turns them
    into PNGs (needs Pillow).
- The harness selects with `"back"` for Select and `rightshoulder` / `leftshoulder`
  for zoom. `os.time` is mocked.

## Things worth knowing

- LÖVE runs LuaJIT (Lua 5.1 semantics): use `unpack = table.unpack or unpack`,
  no `//`, `math.atan2` may be absent (the harness defines `atan2`).
- World frame: x downrange, y up, z right. Miss analysis (`S.analyze`) splits a
  miss into cause rows (hold, wind, spin, Coriolis, cant, target move, scope
  tracking, rifle and load, dialled residual) that sum exactly to the miss; keep
  that invariant when adding a cause.
- Targets: `src/targets.lua` has kinds plate, gong, bull, popper, ipsc, walker.
  Scoring: round(distance in yards / 100) x zone share (A 100%, C 60%, D 20%,
  at least 1). Movers are hit-tested at bullet arrival time.
- Custom rifles: saved in the save file with a `parts` table (barrel, action,
  stock, trigger, muzzle, optic) and `load_mv`. `D.finish_custom` derives mv,
  precision, recoil, weight and cost. Rifles saved before parts existed have no
  `parts`, keep their numbers, and get parts via `D.upgrade_custom` when edited.
  Loading drops unknown parts back to an old-style rifle rather than crashing.
- Handloads: a custom rifle may have `hand = { case, charge, seat, tests }`.
  `D.finish_custom` then derives `load_mv`, `mv_sd`, `load_k` (group size
  factor) and `mv_temp` from `Load.curve`; without `hand` the saved numbers
  are used. Nodes come from a hash of cartridge, bullet weight, calibre and
  barrel (`Load.nodes`), so they are fixed for a build and not saved. The
  workshop must only show `D.book_mv` (smooth), never the nodes or the SD.
  Wear is stored as `worn` (share of barrel life used) and added per round by
  `D.wear_shot`; old saves with only `rounds` are converted by `D.wear`.
- Wind: `W:zone_state(i, t)` is a pure function of time, which the solver
  (wind during flight) and the Wi-Fi spotter (own copy of the weather) rely
  on. Gust fronts are entries in `world.fronts`; add them with `W:add_front`
  using a generator of your own (never `world.rng`), and only in the future
  (Range Day books them 8 s ahead). `W:session_front(seed)` gives both Wi-Fi
  devices the same one. Stages ask for one with `front = true`; the timer
  starts through `R:go_live`.
- Sound: anything heard from downrange goes through `A.later(distance /
  world.sound_speed, ...)`; the queue only advances while the scene calls
  `A.update` (not while paused) and `A.clear` drops it. In the duel the
  shooter sends `fired` at the shot and `near` for a close miss; the receiver
  does the waiting.
- Wi-Fi play (`src/net.lua`): UDP port 47810, discovery by broadcast and a
  four-digit code, ordered reliable events with acks, shared scores and weather
  clock. Modes: score duel, spotter and shooter (`src/spot.lua` is the
  spotter's screen), sniper duel (one silhouette, cover button). The transport is
  a table (`send`, `recv`, `close`) so tests use `Net.hub()`.
- Versions: `find` and `here` carry `Version.number` as their fifth field and
  must match exactly (`Net.VERSION`; a session's `version` can be changed in
  tests). The host turns others away with `here` then `bye` without taking
  them as the peer; a guest that meets another version goes to `refused`.
  Keep `N.TAG` and the first four fields as they are, so old builds still
  understand the goodbye.
- Balance knobs: `Shop.PER_POINT`; `Load.FLAT_V`, `FLAT_Y`, `PAPER_IN`,
  `SEAT_BASE`, `SEAT_GAIN`; the sway numbers in `D.awkward`; `Prs.MAX_YD`;
  `Duel.NEAR_YD`, `NEAR_TARGET`, `FAR_YD`, `FAR_TIME`, `NEAR_MIL`, `DROP`,
  `DIVE_REST`; `Prs.venues`; `Season.WOBBLE`. Re-run `balance` after
  changing any. A duel's own target and time are `duel.target` / `duel.time`.
- Sniper duel (`src/duel.lua`): each shooter has a spot -1/0/1; the single
  silhouette stands at `places[-(mine + theirs)]`, with a shooting lane cut
  to each. The host decides rounds from its own points and the `hit` events,
  and sends `round`; the guest never ends one on its own unless the link is
  lost. Flights and `hit` events carry the round number, so leftovers are
  ignored. Events: `pos`, `round`.
- Duel timing: `duel_t` runs through the pause menu, unlike `self.time`. The
  shooter's device decides: `Duel.gone` turns a hit into `R:resolve_gone`
  (the debrief rows are unchanged; `db.gone` relabels it). The other device
  only works out whether its own cover was a dive (`Duel.beats`, using its own
  rifle's flight time, since both use the same rifle) and so how long the wait
  is. `Duel.trim` shrinks a near silhouette before the places are laid out.
- PRS (`mode = "prs"`): match stages with `legs`; `self.moving` runs between
  them. Prop positions are `D.awkward` (not in the pause menu's cycle) with
  `swayx`, `swayy` and `tilt`. `Prs.venues` overrides which targets a venue's
  legs use (Mojave). Best hits are stored in `scores` under
  `"prs:venue:rifle"`.
- Props in view (`src/props.lua`): shape lists in screen pixels, built once at
  load, drawn by `Scope.draw` before the reticle and the mask. `above = true`
  marks shapes that leave upward during a move. Keep everything at least 90
  pixels from the crosshair at full wobble (the `props` test checks it), and
  add a prop for any new position.
- Season (`src/season.lua`): `career.season = { n, rifle, seed, results }`,
  one at a time; `career.seasons` counts them and `career.titles` the wins.
  Single events use `mode = "season"`, PRS events `mode = "prs"`; both carry
  `range.season` and `range.event`. The rivals' scores are worked out when
  the event is set up (`Season.field`) and stored with the result, so tuning
  them never rewrites old results. `R:season_open()` says whether leaving
  now records the event. `Season.help` is the wobble and forgiving-plate help
  the rivals get; `R:settings_changed` works them out again if it changes.
  `Season.sanitize` guards loading. After changing
  `Season.RIVALS` or `EVENTS`, run `season`: it checks where modelled
  shooters finish.
- Rifle codes (`src/share.lua`): bit fields against the nearest preset, then
  base 32 with two check characters (mod 1021). Codes store positions in
  `D.rifles` (at most 8), `D.calibers` (16), `D.parts` (8 of each),
  `D.reticles` (4, full) and `Load.cases` (16): **only append to those
  lists**, and widen the field and raise `VERSION` if one outgrows it. The
  `share` test decodes two fixed codes to catch reordering. `M:save_rifle`
  refuses parts the builder would not let you pick (`M:locked_part`).
- Career locks (`settings.career_locks`): rifles, venues and parts unlock with
  career points; build-goal builds ignore the part locks.
- Parts budget (`src/shop.lua`): `career.shop = { cash, owned }`. `add_points`
  pays `Shop.PER_POINT` per point. A part is free if its `unlock` is 0, else
  it must be owned (keys `"kind:id"`) or already on the rifle being edited
  (`st.had`). Only `M:save_rifle` spends. A loaded career without `shop` is
  from before the budget and is granted what it could already use
  (`Shop.ensure`). A new default career must carry an empty `shop`.
- Layout rule of thumb: 640x480, `Fonts.small` rows about 16-20 px. The right panel
  of the builder is dense; check it with the `parts` and `goals` screenshots.

## Ideas not built yet

- Bench: compare two builds side by side, bullet and primer choices, a
  temperature test.
- Season difficulty options and custom courses.
- More PRS: more venues with courses of their own, choosing the order of targets,
  skipping ahead to the next prop.
- Duel: swapping ends, cover at different heights, a bank of earth drawn
  under a small near silhouette.
- Rifle codes for old saved loads; sending a code over Wi-Fi.

## Origin

Built with Claude in a long session. The solver is a port of the OpenBallistics
Rust crate (https://github.com/apollo-orbit-dev/openballistics); `tests/refgen/main.rs`
is the generator for the reference numbers and needs that crate and `openballistics-data` to build.
