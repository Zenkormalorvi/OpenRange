# Balance measurements

The sections up to "Changes in 0.18.0" are the 0.14.0 pass. Where they differ,
the later section is current (duel silhouettes, Mojave PRS, season help).

Reproduce with:

    mkdir -p /tmp/r_balance
    BALANCE=full texlua tests/headless.lua . /tmp/r_balance balance

The tool (`tests/balance.lua`) uses the game's solver, weather, sway code,
target zones and load curves. **The shooter is a model**, so use the numbers to
compare one thing with another, not as a forecast of your score.

| Shooter | Hands trail the wobble | Stick error | Wind call error |
|---|---|---|---|
| New | 0.45 s | 0.10 mil | 3.0 mph |
| Practised | 0.30 s | 0.06 mil | 1.5 mph |
| Expert | 0.15 s | 0.03 mil | 0.8 mph |

Hit rates come from a linear shortcut (solver sensitivities plus random
errors). Against 3,000 shots each through the game's own `S.fire` in five PRS
cases it agreed within 2 points.

"Before" is 0.13.0, "after" is 0.14.0.

## Money against part prices

14 parts cost money, $15,350 in all. The reference "competition build" (heavy
26 in barrel, custom action, chassis, match trigger, 4-32x optic) is $4,650.

Points per five-stage match, mean of four venues, and what changed with the
rate going from $15 to $20 a point:

| Shooter, rifle | Points | Matches to the build, before | after |
|---|---|---|---|
| New, .308 | 35 | 8.9 | 6.7 |
| Practised, .308 | 60 | 5.2 | 3.9 |
| Expert, .308 | 84 | 3.7 | 2.8 |
| New, 6.5 CM | 53 | 5.9 | 4.4 |
| Practised, 6.5 CM | 86 | 3.6 | 2.7 |
| Expert, 6.5 CM | 114 | 2.7 | 2.0 |

| Career points | Money before | after | Price of everything then on sale |
|---|---|---|---|
| 10 | $150 | $200 | $1,350 |
| 40 | $600 | $800 | $7,550 |
| 80 | $1,200 | $1,600 | $15,350 |
| 400 (top rank) | $6,000 | $8,000 | $15,350 |

Parts still go on sale much faster than anyone can buy them all. That is left
alone: it makes buying a choice. Badges and challenges add points beyond the
match figures.

## Finding handload nodes and seating depth

Over 144 builds (8 cartridges, 6 barrels, 3 bullet weights). "Read" means taking
the flattest step in each half of the ladder, velocity and height together.

| Test | Before | After |
|---|---|---|
| 1 ladder pass (15 rounds): node within a step | 65% | 71% |
| 2 passes: within a step | 71% | 79% |
| 3 passes: within a step | 75% | 84% |
| 3 passes: exactly | 47% | 61% |
| One group at a node beats one 3 steps off: size / SD | 65% / 91% | 65% / 91% |
| Seating, 5 depths, 1 group each: within 0.010 in | 39% | 45% |
| Seating, 4 groups each (100 rounds) | 58% | 69% |

The chronograph is the best node finder. Group size alone is weak, as five-shot
groups are.

## PRS positions

Same plates for every position, .308 on Prairie, practised shooter (hit share at
a 450 yd bull plate / an 800 yd gong):

| Position | Before | After |
|---|---|---|
| Prone | 60 / 74 | 60 / 74 |
| Barricade low | 59 / 71 | 59 / 71 |
| Barricade mid | 58 / 72 | 57 / 72 |
| Barricade high | 59 / 72 | 58 / 72 |
| Tire stack | 58 / 72 | 56 / 72 |
| Slung rope | 57 / 69 | 54 / 68 |
| Rooftop | 52 / 60 | 52 / 60 |
| Tank trap | 53 / 63 | 51 / 62 |

A new shooter gets 28-33% / 38-43% from every position, an expert 64-79% /
72-94%. The wobble factors were raised by about a quarter to a half, and it
still only moves hit rates by a few points once the breath is held: wind calls
and distance matter far more. **Tilt (roof, tank trap) is what really costs.**

Hits out of 18 for the whole course with a .308:

| Shooter | Prairie | Canyon | Mojave | Alpine |
|---|---|---|---|---|
| New | 5.9 → 5.8 | 4.4 → 4.5 | 4.5 → 9.5 | 3.5 → 3.4 |
| Practised | 10.2 → 10.3 | 8.1 → 8.5 | 7.4 → 13.6 | 6.7 → 6.5 |
| Expert | 13.1 → 13.5 | 10.8 → 11.4 | 9.1 → 15.6 | 9.1 → 9.1 |

Mojave changed because targets past 1,350 yd are no longer used (its roof leg
was at 1,450 yd and its last pair at 2,000). It is now the easiest course and
Alpine the hardest. With a 6.5 Creedmoor a practised shooter gets 13.1, 11.0,
15.6 and 9.0. The Off the Props badge stays at 12.

## Duel rounds

Two equal shooters with .308s, one shot each about every 13 / 10 / 8 s (new /
practised / expert). Before: first to 8 or 120 s everywhere. After: first to 12
under 600 yd; 180 s beyond 1,100 yd.

| Silhouette | Rules after | Mean round, before (s) | after | Won on points, before | after |
|---|---|---|---|---|---|
| 300 yd | 12 in 120 s | 25 / 17 / 13 | 40 / 27 / 21 | 100 / 100 / 100% | same |
| 409 yd | 12 in 120 s | 31 / 19 / 14 | 49 / 30 / 22 | 100 / 100 / 100% | same |
| 750 yd | 8 in 120 s | 73 / 35 / 21 | same | 92 / 100 / 100% | same |
| 1,200 yd | 8 in 180 s | 112 / 73 / 39 | 150 / 76 / 39 | 23 / 90 / 100% | 49 / 100 / 100% |
| 1,600 yd | 8 in 180 s | 116 / 97 / 59 | 165 / 112 / 59 | 11 / 59 / 98% | 26 / 89 / 100% |

Under 450 yd nearly every shot still hits, so a near round is mostly a race. A
smaller silhouette would change that; it was not tried.

## Changes in 0.18.0

### Near duel silhouettes

Under 600 yd the silhouette is now at most 0.85 mil tall (.308, first to 12 in
120 s as before):

| Shooter | Hits, before → after | Mean round, before → after | Won on points, after |
|---|---|---|---|
| New | 98-100% → 60-66% | 40-49 s → 87-94 s | 78-86% |
| Practised | 100% → 85-88% | 27-30 s → 48-50 s | 100% |
| Expert | 100% → 95-96% | 21-22 s → 33-34 s | 100% |

### Dives

The model's other shooter sees a round coming 8 times in 10 and takes 0.3 to
1 s to react. Rounds won on points, with the 30 s wait after a dive:

| Silhouette (flight) | New: no dives → dives | Practised | Expert |
|---|---|---|---|
| 750 yd (1.1 s) | 92% → 85% | 100% → 100% | 100% → 100% |
| 1,200 yd (2.3 s) | 49% → 23% | 100% → 92% | 100% → 100% |
| 1,600 yd (3.3 s) | 26% → 10% | 89% → 62% | 100% → 98% |

With only the ordinary 2.5 s wait, a practised shooter's rounds against such a
man fell to 13% at 1,200 yd and 5% at 1,600 yd, which is why the wait is long.
Two new shooters far out now often finish on time with few points.

### Mojave PRS course

Hits out of 18 with a .308:

| Shooter | Mojave, before → after | Prairie | Canyon | Alpine |
|---|---|---|---|---|
| New | 9.5 → 6.4 | 5.8 | 4.5 | 3.4 |
| Practised | 13.6 → 9.9 | 10.3 | 8.5 | 6.5 |
| Expert | 15.6 → 12.2 | 13.5 | 11.4 | 9.1 |

With a 6.5 Creedmoor a practised shooter gets 12.2 (Prairie 13.1, Canyon 11.0,
Alpine 9.0). The Off the Props badge stays at 12.

### Season help

Average finishing place of the modelled shooters over 30 seasons with a .308,
and how often they win the season:

| Wobble | New | Practised | Expert |
|---|---|---|---|
| Realistic | 5.6 (0%) | 3.7 (10%) | 1.5 (73%) |
| Low | 5.7 (0%) | 3.7 (10%) | 1.4 (80%) |
| Off | 5.8 (0%) | 3.8 (10%) | 1.3 (80%) |
| Off, as it was in 0.17.0 | 5.6 (0%) | 2.8 (30%) | 1.1 (93%) |

Forgiving plates make the rivals' targets 30% bigger too.
