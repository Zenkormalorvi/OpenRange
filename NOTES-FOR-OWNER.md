# Notes for the owner

Work done from 0.12.0 to 0.18.0. Nothing here has run on real LÖVE, LuaJIT or
the handheld: everything was tested with the headless harness under a Lua 5.3
interpreter.

The "What I saw on the device" section of your instructions was still the
placeholder, so I treated it as "not tested" and fixed nothing on that account.

## What changed

| Version | What |
|---|---|
| 0.13.0 | Wi-Fi play refuses a different version and says so |
| 0.14.0 | Balance pass from scripted measurements: money, handload nodes, PRS wobble, duel rounds. Numbers in `BALANCE.md` |
| 0.15.0 | PRS props drawn in the view, sliding out and in when you move |
| 0.16.0 | A six-event season against five named rivals |
| 0.17.0 | Rifles as short codes you can type into another handheld |
| 0.18.0 | The weak points after 0.17.0: duel shots miss a man who got away, near duel silhouettes are small, season rivals share your help, Mojave PRS is harder |

0.18.0 came from "do the changes and update the repo", which I read as fixing
the weak points I had reported. If you meant something else, say what.

Last full run: solver check 3.475e-10, all targets visible, and all 22 headless
scripts pass. `ob/` is unchanged. The `stress` mean frame time over eight
alternating runs averaged 29.3 ms for 0.17.0 and 29.8 ms for 0.18.0, inside the
27.8 to 30.9 ms spread of single runs. `stress` shoots on the plain range, so it
does not cover drawing the props. A save written by 0.12.0 loaded in 0.17.0 with
its points, money, parts, scores, settings and both custom rifles; 0.18.0 does
not change the save format.

## Try these first on the device

**Back up `openrange.sav` before the first run.** Build with `sh tools/build.sh`.

1. Start the game. Your rifles, points, money and scores should be as before.
   A handloaded rifle's velocity may move by a few fps (0.14.0 changed the load
   curves); a rifle with a typed-in load should not move at all.
2. Workshop → New rifle → Bench test. Shoot two or three ladder passes, then
   groups at a node and away from it. Can you find the node, and is it still
   some work?
3. Match → rifle → venue → D-pad right → PRS course. Do the props read as
   different things? Do any distract? Watch the frame rate on the roof and the
   rope, and the slide when you move.
4. Title → Season. Start one and play the first event. Note any pause when the
   event opens. Then, in a later event, quit through the pause menu (the score
   should stand), and in another, switch off mid-event (it should not count).
5. Workshop: press SELECT on a handloaded rifle, then **Enter a code** and type
   it back in, on a second handheld if you can. Get one character wrong on
   purpose: it should be refused.
6. With two handhelds on 0.18.0: a whole sniper duel and a spotter round. Near
   (Prairie or Canyon), can you see and hit the small silhouette? Far, watch for
   the flash and press X: does the dive work, does the other screen say you were
   gone, and does 30 s feel right? If one handheld can run an older build, check
   the refusal message too.
7. Still unchecked from earlier: reading the mirage on Mojave, the delayed gong
   at Alpine, and Challenges → No Meter.

## What most needs checking on the device

- **That it runs at all under LuaJIT.** I checked the new code by eye and by
  search for Lua 5.3-only features, but it has never been run there.
- **Frame rate** on the PRS course (a prop adds roughly 70 draw calls or fewer)
  and with the mirage on at high zoom in heat.
- **Start of a season event.** The rivals' rounds are worked out then, using the
  solver. I have not timed it on slow hardware.
- **Text widths.** Screenshots use DejaVu, not the LÖVE font. Look at the title
  menu (now 12 entries, tightly packed), the season screen, the code screens,
  event names on the HUD, the builder's money and price tags, the bench and the
  duel's right-hand panel.
- **Sound:** volume and pitch of far impacts, the duel report and the near-miss
  crack, and whether many queued sounds cause stutter.
- **Wi-Fi over a real hotspot:** the version check, round changes staying
  together, crawling, and losing the link.
- **Controls:** whether SELECT works as expected, whether typing a code on the
  grid is bearable (A types, X deletes, Y clears, START builds, B backs out),
  L2 to hold breath on a rooftop, and crawling while in cover.

## Decisions to review

Every choice I made is listed under its version in `CHANGELOG.md`. The ones
most likely to matter to you:

### The 0.18.0 fixes

- **A dive costs 30 s of cover** (otherwise 2.5 s). Free dodging stalled long
  duels in the model. Even so, far rounds against a watchful shooter are won on
  points less often (practised, 1,600 yd: 89% to 62%) and draws go up.
- **Near silhouettes are at most 0.85 mil tall.** A practised shooter hits about
  87% and a new one about 63%. It is the same cardboard shape on its stake, only
  smaller, and the stake looks long under it.
- **Season rivals get your wobble and forgiving plates.** Turning wobble off
  now leaves a modelled practised shooter where they were, about 4th.
- **Mojave PRS has its own targets** and now sits between Prairie and Canyon.
  Its barricade stage still opens with two easy shots at the 500 yd gong.

### Balance (0.14.0)

All of it rests on a modelled shooter, so use it to compare, not to forecast.

- **$20 a career point** (was $15), in `Shop.PER_POINT`. A practised shooter
  with the .308 earns a $4,650 competition build in about 4 matches. Part prices
  and unlock levels are unchanged.
- **Nodes and seating depth show more clearly.** Group size now runs from about
  0.80x to 1.22x of rated accuracy.
- **PRS:** every prop wobbles more, though that moves hit rates only a few
  points; tilt and wind matter far more. No target past 1,350 yd is used.
  Alpine is the hardest course (a practised .308 about 6.5 of 18). Off the Props
  stays at 12, and old PRS bests are kept.
- **Duel rounds:** first to 12 when the silhouette is under 600 yd, and 180 s
  beyond 1,100 yd.

### Props (0.15.0)

- PRS only. They never come within 90 pixels of the crosshair, stay one size at
  every magnification and do not block bullets.

### Season (0.16.0)

- The rivals (Maren Voss, Dutch Calloway, Nell Hartigan, Tomas Reyes, Ike
  Sandoval) are invented.
- **Strength**, from 30 modelled seasons with a .308: a practised shooter
  averages about 4th and wins about one season in ten, an expert wins about
  three in four, a new shooter finishes near the back. The numbers are in
  `RIVALS` in `src/season.lua`.
- Rivals shoot your rifle.
- One rifle for the whole season, at least 1,800 fps (no .22). Every venue is
  open to entrants whatever their career points.
- The top three get 30, 15 and 8 career points; the winner gets the Champion
  badge.

### Rifle codes (0.17.0)

- Only handloaded rifles have codes. A rifle with a typed-in load from an old
  save says how to get one.
- A code carries the build, not bench results or wear. Career unlocks and money
  still apply when you save the rifle it builds.
- Codes are not sent over Wi-Fi.
- New parts, cartridges and so on must be added at the **end** of their lists,
  or old codes will build the wrong rifle.

### Wi-Fi (0.13.0)

- Versions must match exactly. A 0.12.0 or earlier handheld sends no version;
  the new one names it as older, but the old one can only show "Lost contact".

## Unfinished or weak

- Nothing on the list is left half done.
- Balance, rival strength and how the props look in the hand are untested by a
  person.
- The dive and the small silhouette are measured only with a model. Whether
  seeing the flash and reacting is fair on this screen needs two people.
- Over Wi-Fi the shooter's handheld decides whether the other got away. With a
  poor link, a dive made right at the limit may be judged differently from what
  the diver saw.

More ideas are at the end of `HANDOFF.md`.
