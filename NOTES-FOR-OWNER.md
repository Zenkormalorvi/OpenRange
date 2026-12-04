# Notes for the owner

Work done from 0.6.0 to 0.12.0. Nothing here has run on real LÖVE, LuaJIT or
the handheld: everything was tested with the headless harness under a Lua 5.3
interpreter.

## The push did not happen

I could not push to GitHub. The request for push access to
`Zenkormalorvi/OpenRange` was refused by the session's permission check
("Unauthorized Access"), and I did not try to get around it. I read the public
repo anonymously and made the commits locally. No tags or releases were made.

You have a git bundle with the commits, made on top of `42ccb26` (0.6.0):

```sh
cd OpenRange
git checkout main
git fetch /path/to/openrange-0.12.0.bundle main:claude-work
git merge --ff-only claude-work     # if main has moved on, use: git merge claude-work
git push origin main
```

`openrange.zip` and `openrange.love` are builds of 0.12.0, so you can try it on
the device before merging.

## What was built

| Version | What |
|---|---|
| 0.7.0 | Handloading (cartridge, charge, seating; velocity and SD with nodes), a 100 yd bench with 5-shot groups and ladder tests, wear from hot loads |
| 0.8.0 | Mirage that leans with the crosswind, gust fronts mid-stage, the No Meter challenge, mirage only for the Wi-Fi spotter |
| 0.9.0 | Sound delay for distant impacts; the duel opponent's report arrives late; the spotter hears the strike late |
| 0.10.0 | Parts budget: career points also pay $15 each, parts are bought once |
| 0.11.0 | Duel: crawl sideways while in cover, best of three rounds; fixed shooting from behind cover |
| 0.12.0 | PRS course: three timed stages off awkward props (Match venue screen, D-pad left or right) |

All five items on your list are done, including both optional ones.

Last full run: solver check 3.475e-10, all targets visible, and all 17 headless
scripts pass. `ob/` is unchanged. The `stress` mean frame time was 43 to 48 ms
for 0.6.0 and 44 to 51 ms for the new code over repeated runs here, which I
read as noise. A save written by 0.6.0 loads in 0.12.0 with its rifles, points,
best score and parts.

## Try these first on the device

**Back up `openrange.sav` before the first run.**

1. Start the game and open your existing rifles. Velocities should be as
   before, parts you used should still be yours, and money should read $0.
2. Workshop → New rifle → Bench test. Shoot a ladder, then groups at a node and
   between nodes. Is the difference clear enough to find, without being obvious?
3. Mojave, Range Day: watch the mirage while the wind changes. Check both that
   you can read it and that the frame rate holds. Then try Scenery detail → Low.
4. Challenges → No Meter.
5. A long shot at Alpine: does the delayed gong sound right?
6. Match → rifle → venue → D-pad right → PRS course.
7. With two handhelds: a whole sniper duel (crawl, three rounds, summary on
   both) and a spotter round.

## What most needs checking on the device

- **That it runs at all under LuaJIT.** I checked the new code by eye and by
  search for Lua 5.3-only features, but it has never been run there.
- **Frame rate** with the mirage on, especially at high zoom in heat. The
  `stress` script measures game logic in a desktop interpreter, not drawing on
  the handheld.
- **Text widths.** Screenshots use DejaVu, not the LÖVE font. Look at the
  builder (money and price tags, which are tight), the bench, the right-hand
  panel in a duel, and the briefing panels.
- **Sound:** volume and pitch of far impacts, the duel report and the near-miss
  crack, and whether many queued sounds cause stutter.
- **Wi-Fi over a real hotspot:** round changes staying together, crawling, and
  losing the link. Both handhelds must have 0.12.0; nothing checks this.
- **Controls:** L2 to hold breath on a rooftop, left/right crawling while in
  cover, and whether either is triggered by accident.

## Decisions to review

Every choice I made is listed under its version in `CHANGELOG.md`. The ones
most likely to matter to you:

- **Untuned handloads shoot a little looser** than the old typed rifles: tuning
  ranges from about 0.83x to 1.2x of rated accuracy. Old rifles keep their
  typed numbers until you touch the cartridge, charge or seating.
- **Velocity now comes from the load, and hot loads shorten barrel life**, so
  build goals that need speed are harder than when you could type it in. The
  test's old Flat Shooter solution no longer passed and I found another.
- **Money is a new total** (not spent career points) and starts at $0 even for
  an old career. $15 per point is a first guess; `Shop.PER_POINT` in
  `src/shop.lua`. The paid parts cost far more than a new career earns early on.
- **Career locks off also turns the budget off.**
- **A build goal met with parts you cannot pay for** gives the badge, but the
  rifle is not kept.
- **Gust fronts** turn up in some match stages, half of field, daily and Wi-Fi
  rounds, and now and then on Range Day. The mirage lean is exaggerated so it
  reads on a small screen.
- **Duel rounds** are first to 8 or two minutes (was one game to 12 in three).
  The host decides every round.
- **PRS** is one course for all venues, moves you on automatically, takes 5 s a
  move, scores one point a hit and pays two career points a hit. The props are
  not drawn.

## Unfinished or weak

- Nothing on the list is left half done.
- No version check between Wi-Fi players.
- In the duel, a bullet already fired still counts if the target ducks or
  crawls while it is in the air (ducking worked this way before).
- PRS has no pictures of the props, so rooftop, rope and tires differ only in
  wobble, tilt and name.
- Balance (nodes, prices, wobble on props, duel timing) is untested by a person.

More ideas are at the end of `HANDOFF.md`.
