# Changelog

The version number lives in `src/version.lua`.

## 0.33.0

- Browse all four landscapes from the title with Preview, including locked venues. Left and Right change the view. Back returns to the same menu row.
- A gold badge shows the installed version on the title and preview screens.

## 0.32.0

- A simpler game. The title screen now has four choices: Campaign, Range Day, Records and Settings.
- Every rifle is open in Range Day from the start. Career points still raise your rank and unlock the venues.
- Off the menus: Season, Quick Match, PRS on its own, Daily, Local Cup, Quick Play, Skill Challenges, Field Stage and Wind Drill on their own, Wi-Fi play, the Workshop, Postcards and the Trophy Room. Saves keep everything from them.
- The campaign still has 16 missions. The Daily mission is now On the Clock, a timed stage at Prairie Flats.
- Three missions are new, two of them with other rifles: Crossing Fire (a walking target, 6mm Dasher), No Meter (the wind turns and you have only the flags) and Two Miles (the 2,500 yd gong, .50 BMG). They replace First Stamp, High Valley and Sunset Circuit.
- The Desert Open is now shot with the .50 BMG. The .308 could not dial far enough for the 2,500 yd gong. Bronze, silver and gold are now 140, 190 and 225 points.
- Your campaign progress carries over. If you had cleared one of those four missions it stays cleared at bronze, with new silver and gold scores to go for.
- Ten Rounds now teaches the first long shot step by step: measure, open the calculator, set the scope, breathe, fire and correct.
- Gold takes more in four missions that were giving it away: On the Clock (30), Prairie Open (60), Canyon Classic (75) and Summit Cup (95). Your best scores are kept, so a gold below that now shows as silver.
- When a shot needs more than the scope can dial, the calculator says how much higher to aim instead of stopping silently at the limit.
- Range Day weather varies from one session to the next, even when you start them close together.
- A match saved part way through a mission that has since changed rifle is dropped, so the mission starts over with the right one.
- Records shows a trophy for each campaign chapter you clear.
- Mission tips are new, with advice on wind, distance, steep shots and props in place of tours of the old modes.
- Rifles you built in the Workshop are still in Range Day. They no longer wear out, and worn ones shoot like new. A home-built .22 now sounds like one, and a home-built .50 is as slow to reload as the standard one.
- A target keeps its last 40 bullet marks, so a long session stays smooth.
- Career news on the title screen shows even when a match is saved.
- Records lists the badges you can still earn, plus any you already have.

## 0.31.1

- The .22 LR works at Prairie Flats, the canyon and the Mojave again. Its shots used to disappear there without a hit, a splash or a call. The same went for very slow or draggy Workshop loads.
- Opening Settings during a Wi-Fi match no longer drops the other player.
- Quitting from the last scorecard of a match, PRS course, challenge or mission now keeps the result.
- A Season event counts as soon as its clock starts, even if the game is closed or the battery runs out. The score so far is saved, and the title screen shows what was recorded.
- Progress is saved when the device goes to sleep.
- Closing Settings in the middle of a stage returns to the pause menu instead of starting the clock.
- An open calculator follows a changed setting straight away.
- Pausing a Wi-Fi duel no longer stops its round clock.
- A lost Wi-Fi player is noticed even when a third device is searching nearby.
- Walking targets on a slope are scored at the height they have when the bullet arrives, up to 27 cm from where they were at the shot.
- Shots with a deleted Workshop rifle say so in the Logbook instead of showing as a 6.5 Creedmoor.
- Metric units now cover the Logbook, records, venue cards, wind calls, Workshop and load bench. In metric the DOPE card shows wind holds per 5 m/s.
- The spotter's picture is clipped correctly on screens other than 640x480.
- Both players need this version for Wi-Fi play.

## 0.31.0

- Caught up with OpenBallistics 0.13.0. Its flight solver gives the same results as the version the game was built on, so drops and wind holds stay as they were.
- Spin drift now comes from measured bullet data for the .308 Winchester, the .50 BMG and Workshop bullets close to them in diameter and length. The .308 drifts less than before: about 10 in instead of 13 in at 1,000 yd in standard air. The .50 BMG drifts about 5 in instead of 6 in.
- The other rifles keep the earlier formula, because no measured bullet is close enough to theirs.
- The DOPE card, calculator, debrief and ghost line all follow the new numbers. For a .308 or .50 BMG, read the drift again instead of holding from memory.
- Both players need this version for Wi-Fi play.

## 0.30.0

- New range art made with Gemini: photo-style ground, horizons, plants and targets at twice the resolution, with rock and scree on steep ground, drifting cloud shadows and finer hillside shading.
- Fuller skies with two cloud layers, a soft sun glow and light shafts at dawn and sunset. Valley mist pools in the hollows, rain and dust slant with the wind, and a few sunlit motes drift on breezy clear days. Hawks circle overhead except in rain, snow or fog.
- Targets stand on weathered stakes and A-frames in front of dirt backstops, with contact shadows. Wind flags became tapered windsocks.
- On High detail the scope adds a light tint, edge softening and refractive heat shimmer. The picture is never warped against the reticle. Low detail skips the lens pass, the backstops and the airborne particles.
- Rifle selection and the Workshop show the rifle on a gunsmith's bench. The bench screens share the new panel style.
- Busy scenes reuse sound voices, up to 24 at once.
- The illuminated centre dot in low light stays 2 px so it never hides a small plate.
- Fixed menu clicks staying high-pitched after the Trophy Room.
- The handheld package is 6.5 MB. Reference images stay out of it.
- Every regression check now runs before a build is published. `sh tools/run_checks.sh` runs them locally.

## 0.29.1

- In Settings, press Y or G to see About & Credits, the version and the simulation disclaimer.
- Desktop and PortMaster builds include license notices, credits and source information.
- Added contribution, security and support guides and forms for bugs, ideas and handheld tests.

## 0.29.0

- Open Controls from pause with Tab or Select to see keyboard shortcuts and your current gamepad bindings side by side.
- Quick Play launches from the title with X. Race your best pace, collect weekly cups or pass one handheld between two players.
- Campaign gained a 16-stop illustrated map, five rival hosts, medal celebrations and milestone headlines. Season results now include The Range Gazette. Unlocked postcard goals launch directly.
- The Clubhouse gained five trophies, four sponsors, eight decorations and a ten-page album. An original menu theme and medal sound accompany the new screens.
- Added a compact HUD, lighter pause screen, Auto scenery, a controller display, muOS layout check, remapping, stick calibration and optional vibration.
- Save and exit between solo Quick Match or PRS stages, including those in Campaign. Resume from the title with Y. Losing focus or returning from a long freeze pauses offline play.
- Corrected timed scoring across frame rates and impact views. First Day shows its reward and offers an immediate choice to finish or keep playing.
- Older saves retain existing records, settings and previously earned milestones. The build checks launcher permissions and includes the new regression tests.

## 0.28.0

- Added changing light between sessions, drifting clouds, haze, prairie rain, desert and canyon dust, and alpine snow. Animated foliage and smoother flags bring the scenery to life.
- Redrew the mountain layers and ground materials. Close targets have print grain, chipped paint, shaded hardware and highlights that follow the existing swing.
- Low detail keeps the same target artwork and lighter scenery workload. The handheld loads prebuilt terrain textures and skips terrain strips hidden behind hills.
- The new effects leave gameplay, scoring and save data unchanged.

## 0.27.0

- All four venues have new illustrated horizons, plants, rock formations and ground textures. Low detail keeps the new target art and uses sparser scenery.
- Target faces have stronger outlines at small sizes, more detail up close and shaded stands. Number tags use dark backings and move aside when another target is in the way.
- The renderer groups terrain strips and skips scenery outside the view. The update keeps existing saves, target positions, scoring and Campaign progression.

## 0.26.2

- Campaign shows a numbered gold arrow at the edge of the view when the current target is off-screen. When it comes into view, gold brackets and the same number mark the target.
- The Campaign marker stays visible with ordinary labels turned off. It clears during pauses, overlays and camera transitions.

## 0.26.1

- Campaign waits for a scoring hit before advancing the highlighted target. Misses, other plates and non-scoring edges keep the same call. The retry message shows the target number.
- First Day opens free practice and the finish action after a hit on T1. Ten Rounds allows retries on all ten steps and awards base points for first-try hits.
- Campaign PRS transitions wait for the required hit. Stage timers and standalone event rules stay the same. Existing saves keep their scores and medals.

## 0.26.0

- The title opens on Start Campaign, Continue Campaign or Replay Campaign. Six choices fit on one page. Back opens a quit confirmation.
- Range Day includes Quick Start, Customize and Wind Drill. Competition groups Season, Quick Match, PRS and Multiplayer.
- Challenges holds today's event, Skill Challenges, Field Stage and Local Cup. Multiplayer also offers Local Cup alongside Wi-Fi Play.
- Check your rank, points, balance, records and postcards in Clubhouse. The Postcard Collection replaces the separate Tour. Existing stamps, badges and pinned scenery carry over.
- Back returns to the previous menu row. Campaign guides still return to the mission you were viewing.

## 0.25.1

- Moved T10 to the left on Prairie Flats so its post no longer covers T5. Both targets keep their original distances.
- Campaign now goes from T1 in First Day to T2 in Ten Rounds. Field Stages, rival exhibitions and the opening stages of Prairie Open and Canyon Classic also start close and progress by distance. Standalone events and the shared Daily keep their original sequences.

## 0.25.0

- Campaign is the first choice on the title screen. Press A to start or continue, X for Range Day or Y for Tour.
- Play 16 missions across four chapters. Start with an untimed visit and finish with two rival exhibitions, a PRS course and the Desert Open.
- Open a mission guide with X to check medal goals and visit a related feature. You can finish the entire campaign alone and offline.
- Bronze opens the next mission. Replay for silver or gold and keep your best result. Exhibition results leave an existing Season intact.

## 0.24.0

- Daily now has Today, History and Local Cup pages. Press X with Daily highlighted on the title screen for a quick start.
- Review the best and last eight scores for each of the 14 most recent dates played. Older saves keep their existing best and latest scores. Press Y on solo results to retry the same date.
- Pass one handheld between two players in a Local Cup. The starting player alternates and scores stay hidden through the handoff. Two wins clinch the cup early. A rematch reuses the same dates.
- Cup games leave the saved career, Daily streak and Logbook untouched. The original one-round handoff still records player one's result.

## 0.23.0

- Five Season rivals have original pixel portraits and react to lead changes, ties, streaks and the final standings. Browse the Rivals page to see your record against each one.
- The new event result compares two scores and explains the championship gap. Press Y for the next event, A for standings or B for the schedule. Left and right switch to the full scorecard.
- Records shows the five latest completed seasons and keeps the last finished table from a previous save. Viewing records leaves career rewards unchanged.
- Save errors remain visible across Season pages and results.

## 0.22.0

- Press Y on the title screen to open a 12-stop Tour. Existing challenge badges and qualifying scores count toward the four venue postcards.
- Select a collected postcard to make it the title landscape. The game remembers the choice between sessions.
- Tour results show the event payout, stamps and progress toward the next unlock. Retry, move to the next stop or earn points in a Prairie Flats match.
- Invalid personal bests and badge entries no longer block a new valid result.

## 0.21.0

- Four original pixel landscapes and a hand-lettered title share one small texture. Venue selection shows each location, its lock status and the correct maximum distance even when the list is out of order.
- The title groups all 12 choices under Play, Clubhouse and System. Left and right jump between groups. Up and down keep the same order and wraparound.
- Season separates the schedule, standings and last event into pages. Challenges shows first-clear rewards, completed badges and the points still needed for locked entries.
- Settings groups six rows per page. L1 and R1 jump between pages, and keyboard users can use Q and E.

## 0.20.0

- The title shows your rank, funds and next venue unlock. Menus and scorecards skip live scenery. Settings uses larger labels, and the Logbook calculates totals once per visit.
- Results give each stage its own row and keep career rewards, rank changes and unlocks visible until you leave. The title's career notice waits until you get back.
- Settings → Performance adds an optional one-second view of frame times, FPS, Lua memory and draw calls. It starts off.
- The profile and Logbook keep separate verified backups and skip unchanged writes. The title reports recovery and save errors. Saves load as plain data using the existing file format.

## 0.19.1

- The title footer reserves space for the release number. Wi-Fi menus show the installed version so players can compare devices before joining.

## 0.19.0

- Range Day opens Prairie Flats in one press. Customize opens the rifle and venue pickers. The optional first visit objective ends in the debrief.
- Challenge results offer an immediate retry with the same seed and a shortcut back to the selected challenge.
- Daily results include the previous attempt. Pass-and-play gives a guest the same course and reveals both scores together.
- Season standings identify a nearby rival and report changes after each event.
- Menu and results prompts follow keyboard or gamepad input and the A/B swap setting.
- Stage clocks use elapsed play time, including frames longer than 50 ms.

## 0.18.0
Fixes for the weak points listed after 0.17.0. Measurements are in
`BALANCE.md`.
- Sniper duel: a round already fired now misses if the other shooter gets down
  at least 0.7 s before it lands, or crawls away. Taking cover against such a
  round is a **dive**: you stay down until it has passed, and cover then takes
  30 s to be ready again. The shooter is told he was gone, and the debrief
  says so.
- Sniper duel: a silhouette closer than 600 yd is now small (0.85 mil tall at
  most). A practised shooter went from hitting it nearly every time to about
  87%.
- Sniper duel: no slow motion, since the other shooter moves in real time.
- Season: the rivals now get the wobble setting and forgiving plates you do,
  so turning wobble down no longer makes a season much easier.
- PRS: the Mojave course has its own targets (500, 750, 800 and 1,300 yd,
  including the 10 in plate) and is no longer the easiest.
- Tests: `duel`, `season` and `balance` extended.
- Choices made while building this:
  - "Do the changes" was read as: fix the weak points reported after 0.17.0.
    Judgement calls such as $20 a career point and how strong the rivals are
    were left as they were.
  - The 30 s wait is there because dodging for free stalled long duels in the
    model: against a man who watches for the flash, a practised shooter's
    1,600 yd round was won on points 5% of the time with the ordinary 2.5 s,
    and 62% with 30 s.
  - Getting hit still puts you down for three seconds, and does not cut short a
    wait left from a dive.
  - Duels under 600 yd are still first to 12.
  - Switching wobble or forgiving plates during a season event gives the rivals
    whichever of the old and new settings helps more. Before the clock starts
    they simply follow.
  - Events already shot keep their rival scores.
  - Mojave PRS best scores from earlier versions are kept, though the course is
    harder now.

## 0.17.0
- Rifle codes. SELECT on a rifle in the workshop shows it as a short code
  (about 8 characters for a fresh build, 13 for a tuned one); **Enter a code**
  builds it on another handheld, typed on a grid with the D-pad. Typing
  mistakes are caught.
- Test: `share`.
- Choices made while building this:
  - Only handloaded rifles have codes. A rifle that still carries a typed-in
    load from an old save says what to do.
  - A code carries the build, not its history: no bench results, no wear.
  - Careers still count. A rifle from a code opens in the builder, and saving
    it needs its parts unlocked and paid for, like any other.
  - The code is shown and typed; it is not sent over Wi-Fi.
  - A draft code is kept while the game is running, not saved.

## 0.16.0
- Season: a new entry on the title screen. Six events against five rivals
  (Maren Voss, Dutch Calloway, Nell Hartigan, Tomas Reyes and Ike Sandoval),
  with a standings table, saved between sessions. The top three get bonus
  career points; the winner gets the new Champion badge.
- Test: `season`.
- Choices made while building this:
  - The rivals are invented. They shoot the rifle you picked, at your targets,
    in your weather, and each of their rounds is tested against the target like
    yours.
  - Strength, from 30 modelled seasons with a .308: a practised shooter
    averages about 4th and wins about one season in ten, an expert wins about
    three in four, a new shooter finishes near the back. Faster rifles help you
    a little more than they help them.
  - You pick one rifle for the whole season. Rifles under 1,800 fps (the .22)
    cannot enter. Every venue is open to season entrants, whatever your career
    points.
  - An event's targets, weather and rival scores are fixed for the season, so
    leaving before the clock starts and coming back changes nothing.
  - Once the clock has started, leaving through the game counts the event with
    the points you had. Switching the handheld off mid-event does not.
  - Career locks, wobble and other settings apply as you have them; the rivals
    do not change with them, so turning wobble down makes a season easier.
  - Only one season runs at a time. Abandoning it takes two presses of X.
  - Titles are shown on the season screen.

## 0.15.0
- PRS: you can now see what you are resting on, at the edges of the scope
  picture. Three barricade heights, a tiled roof with a chimney, a rusty tank
  trap, a stack of tires, a slung rope and the grass in front when prone all
  look different.
- The prop shifts a little as the rifle wobbles (the rope mostly sideways, the
  tires up and down). When you move, it slides out of the picture and the next
  one slides in.
- The "Moving to" message has a dark backing so the reticle does not cross it
  out.
- Test: `props`.
- Choices made while building this:
  - Props are drawn on the PRS course only, not for the plain barricade,
    kneeling and standing positions elsewhere.
  - They are drawn slightly see-through and never come within 90 pixels of the
    crosshair, so they do not hide a target you are aiming at. They are
    scenery: they do not block bullets.
  - They stay the same size at every magnification.
  - A prop adds roughly 70 draw calls or fewer to a PRS frame; other modes are
    unchanged.

## 0.14.0
- Balance pass, from scripted measurements. The numbers, before and after, are
  in `BALANCE.md`.
- Money: $20 a career point (was $15). A practised shooter now earns a good
  competition build in about 4 matches with the .308 (was 5).
- Handloading: nodes and seating depth show more clearly at the bench. Height
  on paper climbs 0.34 in a step (was 0.26), nodes are flatter, and seating
  depth changes group size more. Three ladder passes now find a node within a
  step 84% of the time (was 75%).
- PRS: every prop wobbles more, and no target past 1,350 yd is used.
- Sniper duel: first to 12 when the silhouette is under 600 yd; rounds last
  180 s beyond 1,100 yd.
- Test: `balance`.
- Choices made while building this:
  - Part prices and unlock levels are unchanged, so build goals are too. Money
    already earned stays as it is.
  - Saved handloads keep their settings; their true velocity moves by a few
    fps at most, and group size now runs from about 0.80x to 1.22x of rated
    accuracy (was 0.83x to 1.19x).
  - PRS best scores from earlier versions are kept, though some courses
    (Mojave most of all) are easier now.
  - The 12-hit badge is unchanged. With a .308 the measurements give it to a
    practised shooter only at Mojave, and to an expert also at Prairie.
  - The shooter in the measurements is a model, so treat the exact figures with
    care.

## 0.13.0
- Wi-Fi play now checks versions. Both handhelds send theirs when they meet.
  A different one is refused: the joining screen names both versions, and the
  host says it turned a handheld away and stays open for a matching one.
- Test: `netver`.
- Choices made while building this:
  - No notes from the device came with this work (the section was left as the
    placeholder), so it was treated as "not tested" and nothing was changed on
    that account.
  - The version must match exactly, since stages, weather and messages all
    follow the code.
  - 0.12.0 and earlier send no version. A new build calls that "an older
    version (0.12.0 or earlier)". The old build can only show "Lost contact".

## 0.12.0
- PRS course: three timed stages shot off awkward props, moving between them
  against the clock. Pick it with left or right on the Match venue screen.
- Seven new positions, each with its own wobble; the roof and the tank trap
  tip the rifle.
- New badge, Off the Props.
- Test: `prs`.
- Choices made while building this:
  - It sits on the Match venue screen: the title menu has no room.
  - One course for every venue; targets are picked from what the rifle can
    reach there (no movers or poppers, nothing under about 0.35 mil).
  - You move on automatically after the last round at a prop; there is no
    skipping ahead. The move takes 5 s and the clock runs.
  - One point a hit, as in PRS. Career points are twice the hits, so a good
    course pays about as much as a middling match.
  - Holding your breath takes out most of a prop's tilt; there is no separate
    control for levelling.
  - The props themselves are not drawn: position, wobble and bubble level
    carry them.

## 0.11.0
- Sniper duel: while in cover, D-pad left or right crawls to another firing
  spot. The silhouette appears in the new place on the other handheld.
- Sniper duel is now best of three rounds: first to 8 points or the most in
  two minutes takes a round.
- Fixed: you could shoot from behind cover.
- Test: `duel`.
- Choices made while building this:
  - Three spots each, a hundredth of the range apart (4 to 12 m). Both
    shooters' moves add up, so there are five places to look.
  - One move each time you take cover, and you stay down at least 1.5 s after
    it. Left and right crawl only while down; elevation still dials.
  - The host keeps score and decides every round, so the two can't disagree.
    If rounds are level after three, total points decide, else it is a tie.
  - Both come back up in the middle spot at the start of a round. The next
    round starts by itself after 7 s.
  - A lost link ends the duel with no winner.
  - Both handhelds need 0.11.0 or later (nothing checks this).

## 0.10.0
- Parts budget: every career point also pays $15, and parts on the workshop's
  price list now have to be bought. Starter parts are free.
- The builder shows your money, the price of anything you do not own and what
  saving will cost. Nothing is spent until you save.
- Careers from earlier versions keep every part they had unlocked and every
  part on their saved rifles.
- Test: `shop`.
- Choices made while building this:
  - A new money total rather than spending career points, so points, ranks and
    rifle and venue unlocks work as before. Money starts at $0, also for old
    careers: past points are not paid out a second time.
  - Unlock levels still decide what is on sale.
  - Starter parts are the ones on sale at 0 points. Their listed prices still
    count toward a rifle's cost (the Bargain Hunter goal).
  - A part is bought once for all rifles. Nothing can be sold.
  - With career locks off there is no budget, and nothing built that way
    becomes owned (rifles keep what they carry).
  - Build goals still allow any part. Meeting one with a rifle you cannot pay
    for gives the badge but does not keep the rifle.
  - A new rifle copied from a preset swaps parts you do not have for the
    nearest ones you do.
  - Ammunition, bench shooting and re-barrelling stay free.

## 0.9.0
- Sound delay: every sound from downrange arrives after its travel time at the
  day's speed of sound, a little duller with distance. Hits past about 300 m
  note the time on screen.
- Sniper duel: the other shooter's muzzle flash shows at once and the report
  arrives late; a near miss cracks past before it.
- Wi-Fi spotter: hears the rifle beside him and the strike only when its sound
  is back.
- Test: `delay`.
- Choices made while building this:
  - Impacts were already delayed; the new parts are the on-screen note, the
    duller far sound, the spotter's audio and the duel report.
  - Echoes at canyon venues follow the duel report too.
  - A suppressed rifle shows no flash and its report is much quieter.
  - Sounds on their way wait while the game is paused.
  - Network delay between the two handhelds is not corrected for (a few
    milliseconds on a hotspot).
  - Wi-Fi play expects both handhelds on the same version (nothing checks it):
    an older one would ignore the new messages and not share the fronts.

## 0.8.0
- Mirage redrawn: streaks of shimmer that stand up and boil in a calm and lean
  further downwind as the crosswind builds, read at the distance in focus.
- Gust fronts: the wind surges and then changes for good, sweeping the range
  zone by zone. Bullets in flight meet it, and debriefs still add up.
- New challenge, No Meter: no weather meter, a front, three hits of five.
- Wi-Fi spotter and shooter: only the spotter sees the mirage (on the mil grid,
  for the called target).
- Test: `wind`.
- Choices made while building this:
  - Fronts: one match stage per venue (Wind Call, Switch, Full Value, Glacier
    Plate), No Meter, half of field stages and daily stages, half of Wi-Fi
    rounds, and every 2.5 to 5 minutes on Range Day. In stages they arrive 12
    to 30 s after the timer starts.
  - The spotter only announces fronts on Range Day; in stages you have to see
    them. The briefing says when one is likely.
  - No Meter keeps the calculator and the DOPE card (they know no wind you do
    not type in) and silences the spotter's wind talk.
  - The mirage lean is exaggerated enough to read on a small screen: 45
    degrees is about 3.6 mph.
  - In Wi-Fi rounds the front comes at a time on the shared weather clock, 30
    to 80 s after the round starts, not after the stage timer.

## 0.7.0
- Handloading in the Rifle Workshop: cartridge, powder charge and seating depth
  replace the typed velocity and SD. Velocity follows a curve with two nodes
  (flat spots with a small SD and tighter groups), set by cartridge, bullet and
  barrel, and each build has one best seating depth.
- Bench mode at 100 yd: five-shot groups (size, average velocity, SD, extreme
  spread, a record of the last eight) and a ladder test of one round per charge
  step, with velocity and height charts; passes add up.
- Hot loads wear the barrel faster, and wear is now kept round by round.
- Fixed: a rifle built from a saved rifle shared its parts table with it; the
  rifle list could fail on a fractional velocity under stricter Lua versions.
- Test: `handload`. `render.py` now wraps `printf` text.
- Choices made while building this (change them if you disagree):
  - Rifles saved before this keep their typed velocity and SD until the
    cartridge, charge or seating is touched; then they become the nearest
    handload.
  - .22 LR is factory ammunition: nothing to load or ladder.
  - The workshop and its preview show the smooth book velocity only, so the
    nodes have to be found at the bench. Build goals use the book velocity and
    the parts' rated accuracy, so they do not depend on finding a node.
  - Load tuning scales the rifle's rated accuracy from about 0.83x (node and
    seating both right) to 1.2x (neither); over-pressure makes it worse. A new
    untuned build therefore shoots a little looser than before.
  - One charge step is 1% of powder, so a ladder is 15 rounds.
  - Bench rounds wear the barrel, including the saved rifle when you shoot
    from the builder and then cancel the edit.
  - The bench is air at 15 C, sea level, no wind, so it measures the load only.

## 0.6.0
- Version number on the title screen and in the window title.
- Workshop parts: barrel, action, stock, trigger, muzzle device, optic, each
  with a price and a career-point unlock. Scope tracking error appears in the
  debrief. Three new build goals (nine in all).
- Wi-Fi play: score duel, spotter and shooter, sniper duel (UDP, four-digit code).

## 0.5.0
- IPSC silhouette targets with A, C and D scoring zones, plus gongs, bull
  plates, poppers and walkers. Slow-motion and bullet-follow impact views,
  ghost line, near-miss feedback.
- Challenges, daily seed, field stage, records and badges, spotter styles that
  improve with use.
- Workshop: barrel wear, re-barrel, build goals.

## 0.4.0
- Double press to zero the turrets.

## 0.3.0
- Rifle Workshop: build custom rifles (caliber, bullet, BC, twist, scope, etc.).
- Textured terrain mesh.

## 0.2.0
- Calculator, wind call, wind drill, career, logbook and realism systems.

## 0.1.0
- Shot debrief and deeper wind modelling.
- First version: scope, dialling, plates, Lua port of the OpenBallistics solver.
