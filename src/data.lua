-- src/data.lua: rifles, venues and match stages.
--
-- Ballistic coefficients and muzzle velocities are typical published
-- figures for these loads, rounded; they are game presets, not load data.
local Load = require("src.handload")
local Modes = require("src.modes")
local D = {}

-- dia/length in inches, mass in grains, twist in inches per turn (right hand),
-- mv in ft/s, mv_sd ft/s, precision = rifle dispersion (1 sigma per axis, MOA),
-- recoil = scope kick (mrad at 1x), sight height in inches.
D.rifles = {
  {
    id = "65cm", mv_temp = 0.001, unlock = 30, name = "6.5 Creedmoor", bullet = "140 gr ELD Match", drag = "G7", bc = 0.326,
    mv = 2710, mv_sd = 9, mass = 140, dia = 0.264, length = 1.40, twist = 8,
    sight = 1.75, zero = 100, precision = 0.22, recoil = 3.2, mag = 10,
    blurb = "Mild recoil, high BC. The PRS workhorse.",
  },
  {
    id = "6dasher", mv_temp = 0.0011, unlock = 80, name = "6mm Dasher", bullet = "105 gr Hybrid", drag = "G7", bc = 0.275,
    mv = 2950, mv_sd = 7, mass = 105, dia = 0.243, length = 1.21, twist = 7.5,
    sight = 1.75, zero = 100, precision = 0.18, recoil = 2.0, mag = 10,
    blurb = "Flat and gentle. Spot your own hits.",
  },
  {
    id = "308", mv_temp = 0.0012, unlock = 0, name = ".308 Winchester", bullet = "175 gr SMK", drag = "G7", bc = 0.243,
    mv = 2600, mv_sd = 10, mass = 175, dia = 0.308, length = 1.24, twist = 10,
    sight = 1.6, zero = 100, precision = 0.28, recoil = 5.5, mag = 10,
    blurb = "Goes transonic near 1,000 yd. Respect the wind.",
  },
  {
    id = "300wm", mv_temp = 0.0009, unlock = 150, name = ".300 Win Mag", bullet = "215 gr Hybrid", drag = "G7", bc = 0.354,
    mv = 2850, mv_sd = 11, mass = 215, dia = 0.308, length = 1.63, twist = 10,
    sight = 1.9, zero = 100, precision = 0.26, recoil = 8.5, mag = 5,
    blurb = "Bucks the wind past a mile. Hard to spot through.",
  },
  {
    id = "338lm", mv_temp = 0.0008, unlock = 250, name = ".338 Lapua Mag", bullet = "300 gr OTM", drag = "G7", bc = 0.381,
    mv = 2725, mv_sd = 10, mass = 300, dia = 0.338, length = 1.70, twist = 10,
    sight = 2.0, zero = 100, precision = 0.28, recoil = 10.0, mag = 5,
    blurb = "Extreme range. Stays supersonic to 1,600 yd.",
  },
  {
    id = "50bmg", mv_temp = 0.001, unlock = 400, name = ".50 BMG", bullet = "750 gr A-MAX", drag = "G1", bc = 1.050,
    mv = 2820, mv_sd = 12, mass = 750, dia = 0.510, length = 2.30, twist = 15,
    sight = 2.5, zero = 100, precision = 0.40, recoil = 9.0, mag = 5,
    blurb = "Huge BC, slow spin. Coriolis shows at two miles.",
  },
  {
    id = "22lr", mv_temp = 0.0028, unlock = 0, name = ".22 LR", bullet = "40 gr Lead RN", drag = "G1", bc = 0.138,
    mv = 1070, mv_sd = 12, mass = 40, dia = 0.223, length = 0.47, twist = 16,
    sight = 1.5, zero = 50, precision = 0.6, recoil = 0.6, mag = 10,
    blurb = "Rimfire at 300+ yd: big drops, every puff counts.",
  },
}

-- Shooting positions: sway multiplies the wobble, cant is the 1-sigma
-- rifle tilt in degrees, recoil multiplies the kick.
D.positions = {
  { id = "prone", name = "Prone (bipod)", sway = 1.0, cant = 0.6, recoil = 1.0 },
  { id = "barricade", name = "Barricade", sway = 1.25, cant = 0.9, recoil = 1.15 },
  { id = "kneeling", name = "Kneeling", sway = 1.9, cant = 1.4, recoil = 1.3 },
  { id = "standing", name = "Standing", sway = 3.0, cant = 2.0, recoil = 1.5 },
}
-- Positions off props, used by the PRS course only. swayx / swayy shape the
-- wobble; tilt is the angle (degrees, + clockwise) the rifle wants to lie at.
D.awkward = {
  { id = "bar_high", name = "Barricade high", sway = 2.4, swayx = 1.2, swayy = 0.8, cant = 1.0, recoil = 1.35 },
  { id = "bar_mid", name = "Barricade mid", sway = 1.9, cant = 1.0, recoil = 1.25 },
  { id = "bar_low", name = "Barricade low", sway = 1.5, swayx = 0.8, swayy = 1.2, cant = 1.2, recoil = 1.2 },
  { id = "rooftop", name = "Rooftop", sway = 1.7, cant = 0.8, recoil = 1.2, tilt = 2.5 },
  { id = "tank", name = "Tank trap", sway = 2.4, cant = 2.0, recoil = 1.35, tilt = -1.5 },
  { id = "rope", name = "Slung rope", sway = 2.5, swayx = 1.9, swayy = 0.7, cant = 1.6, recoil = 1.4 },
  { id = "tires", name = "Tire stack", sway = 1.9, swayx = 0.8, swayy = 1.8, cant = 1.0, recoil = 1.15 },
}

function D.position_by_id(id)
  for i, p in ipairs(D.positions) do if p.id == id then return p, i end end
  for _, p in ipairs(D.awkward) do if p.id == id then return p, 1 end end
  return D.positions[1], 1
end

-- Career: points earned in matches unlock rifles and venues (Settings can
-- unlock everything).
D.ranks = {
  { 0, "Rookie" }, { 30, "Marksman" }, { 80, "Sharpshooter" }, { 150, "Designated Marksman" },
  { 250, "Sniper" }, { 400, "Master Sniper" },
}
function D.rank_for(points)
  local name = D.ranks[1][2]
  for _, r in ipairs(D.ranks) do if points >= r[1] then name = r[2] end end
  return name
end

-- Target: d = distance in yards, a = bearing offset in degrees (+ right),
-- size = width in inches, h = height in inches (circle if h == nil),
-- y = extra height above the local ground in m (default 1.0).
--
-- profile: horizontal distance (m) -> ground height (m) relative to the
-- shooter's eye; interpolated smoothly. undulate = amplitude of small
-- lateral hills (m).
--
-- wind: base speed range (mph), base direction range (clock hours the wind
-- blows FROM), gust = relative gustiness, switch = how much zones differ.
D.venues = {
  {
    id = "prairie", unlock = 0, name = "Prairie Flats", region = "Dakota grasslands",
    altitude = 600, latitude = 44.2, azimuth = 270,
    temp = { 8, 26 }, humidity = { 0.30, 0.70 },
    wind = { speed = { 3, 11 }, from = { 8, 10.5 }, gust = 0.25, switch = 0.15 },
    sky = { 0.55, 0.72, 0.92 }, grass = { 0.55, 0.60, 0.32 }, far = { 0.55, 0.62, 0.70 },
    profile = { { 0, -0.35 }, { 150, -1 }, { 500, 2 }, { 900, -2 }, { 1300, 4 }, { 1700, 8 }, { 2200, 15 }, { 4000, 40 } },
    undulate = 1.5,
    mirage = 0.6,
    targets = {
      { d = 300, a = -3.0, size = 18, h = 30, kind = "ipsc" },
      { d = 450, a = 1.5, size = 14, kind = "bull" },
      { d = 600, a = -1.0, size = 18, h = 24, kind = "popper" },
      { d = 800, a = 2.5, size = 24, kind = "gong" },
      { d = 1000, a = -2.0, size = 20, h = 20 },
      { d = 1200, a = 0.5, size = 30, h = 44, kind = "ipsc" },
      { d = 1500, a = 3.0, size = 30, h = 36 },
      { d = 1760, a = -0.5, size = 40, kind = "gong" },
      { d = 700, a = 0.0, size = 18, h = 30, speed = 1.2, amp = 6 },
      { d = 500, a = -2.5, size = 6 },
    },
  },
  {
    id = "canyon", unlock = 40, echo = { 0.9, 1.7 }, name = "Red Canyon", region = "Utah high desert",
    altitude = 1450, latitude = 37.6, azimuth = 45,
    temp = { 5, 30 }, humidity = { 0.10, 0.35 },
    wind = { speed = { 2, 12 }, from = { 1, 11 }, gust = 0.45, switch = 0.8 },
    sky = { 0.50, 0.70, 0.95 }, grass = { 0.66, 0.42, 0.28 }, far = { 0.78, 0.56, 0.45 },
    profile = { { 0, -0.35 }, { 5, -0.5 }, { 40, -3 }, { 120, -8 }, { 300, -25 }, { 420, -32 }, { 600, -10 }, { 800, 40 },
      { 1000, 90 }, { 1250, 130 }, { 1500, 160 }, { 2200, 260 }, { 4000, 420 } },
    undulate = 6,
    strata = true,
    mirage = 0.5,
    targets = {
      { d = 350, a = -4.0, size = 18, h = 30, kind = "ipsc" },
      { d = 520, a = 2.0, size = 16, kind = "bull" },
      { d = 700, a = -1.5, size = 18, h = 26, kind = "popper" },
      { d = 900, a = 3.5, size = 20, h = 20 },
      { d = 1100, a = 0.0, size = 28, kind = "gong" },
      { d = 1350, a = -3.0, size = 30, h = 30 },
      { d = 1650, a = 1.5, size = 36, h = 58, kind = "ipsc" },
      { d = 800, a = 1.0, size = 20, h = 32, speed = 1.0, amp = 6 },
      { d = 600, a = -1.0, size = 8 },
    },
  },
  {
    id = "desert", unlock = 200, name = "Mojave Range", region = "California desert",
    altitude = 900, latitude = 35.1, azimuth = 180,
    temp = { 28, 42 }, humidity = { 0.05, 0.20 },
    wind = { speed = { 7, 18 }, from = { 2, 4 }, gust = 0.35, switch = 0.25 },
    sky = { 0.62, 0.76, 0.93 }, grass = { 0.78, 0.68, 0.50 }, far = { 0.80, 0.74, 0.70 },
    profile = { { 0, -0.35 }, { 300, -1 }, { 800, 1 }, { 1400, 3 }, { 2000, 6 }, { 2800, 12 }, { 4500, 60 } },
    undulate = 0.8,
    mirage = 1.0,
    targets = {
      { d = 500, a = 1.0, size = 16, kind = "gong" },
      { d = 750, a = -2.5, size = 20, h = 34, kind = "ipsc" },
      { d = 1000, a = 2.0, size = 20, h = 28, kind = "popper" },
      { d = 1300, a = -1.0, size = 26, h = 26 },
      { d = 1600, a = 3.0, size = 36, h = 58, kind = "ipsc" },
      { d = 2000, a = -2.0, size = 40, h = 40 },
      { d = 2500, a = 0.5, size = 60, kind = "gong" },
      { d = 900, a = -0.5, size = 24, h = 40, speed = 1.4, amp = 8 },
      { d = 800, a = 2.5, size = 10 },
    },
  },
  {
    id = "alpine", unlock = 120, echo = { 1.5, 2.9 }, name = "Alpine Ridge", region = "Swiss Alps",
    altitude = 2750, latitude = 46.6, azimuth = 0,
    temp = { -8, 12 }, humidity = { 0.40, 0.85 },
    wind = { speed = { 2, 14 }, from = { 5, 7 }, gust = 0.4, switch = 0.5 },
    sky = { 0.45, 0.62, 0.92 }, grass = { 0.42, 0.52, 0.36 }, far = { 0.70, 0.76, 0.86 },
    profile = { { 0, -0.35 }, { 5, -0.6 }, { 20, -4 }, { 60, -12 }, { 250, -50 }, { 500, -110 }, { 750, -150 }, { 1000, -170 },
      { 1250, -150 }, { 1500, -90 }, { 2000, 20 }, { 3000, 250 }, { 5000, 900 } },
    undulate = 8,
    mirage = 0.2,
    snowline = 150,
    targets = {
      { d = 400, a = -3.0, size = 18, h = 30, kind = "ipsc" },
      { d = 650, a = 2.0, size = 18, kind = "bull" },
      { d = 850, a = -1.0, size = 20, h = 28, kind = "popper" },
      { d = 1050, a = 3.0, size = 24, h = 24 },
      { d = 1300, a = -2.0, size = 32, kind = "gong" },
      { d = 1650, a = 0.5, size = 36, h = 36 },
      { d = 700, a = 1.0, size = 22, h = 36, speed = 1.0, amp = 6 },
      { d = 750, a = -3.0, size = 10 },
    },
  },
}

-- Match stages per venue: seq = target numbers in firing order (one shot
-- each), time in seconds.
D.matches = {
  prairie = {
    { name = "Ladder", pos = "prone", time = 120, seq = { 1, 3, 4, 5, 6 }, info = "One round per plate, near to far." },
    { name = "Wind Call", pos = "prone", time = 90, seq = { 5, 5, 6, 6 }, front = true,
      info = "Two rounds each at 1,000 and 1,200 yd. A front is due." },
    { name = "The Mile", pos = "prone", time = 120, seq = { 7, 8, 8, 8 }, info = "One at 1,500, then three at the mile." },
    { name = "Zone Control", pos = "prone", time = 100, seq = { 1, 1, 6, 6 }, info = "Silhouettes: A zone pays most, D least." },
    { name = "Walk the Line", pos = "prone", time = 90, seq = { 9, 9, 9 }, info = "Lead the walker." },
  },
  canyon = {
    { name = "Up and Down", pos = "barricade", time = 120, seq = { 1, 3, 2, 4 }, info = "Angles change every shot." },
    { name = "Switch", pos = "prone", time = 90, seq = { 5, 5, 5 }, front = true,
      info = "Three rounds across a wind that will not hold." },
    { name = "Far Wall", pos = "prone", time = 120, seq = { 6, 7, 7 }, info = "Uphill to the canyon rim." },
    { name = "Crossing", pos = "prone", time = 90, seq = { 8, 8, 8 }, info = "A walker crosses the wash." },
    { name = "Small Stuff", pos = "prone", time = 100, seq = { 9, 9, 2 }, info = "An 8 in plate, then the bull." },
  },
  desert = {
    { name = "Heat Wave", pos = "kneeling", time = 120, seq = { 1, 2, 3, 4 }, info = "Read the mirage." },
    { name = "Full Value", pos = "prone", time = 120, seq = { 4, 5, 5 }, front = true,
      info = "Strong crosswind, long flight. Watch for a gust front." },
    { name = "Two Miles", pos = "prone", time = 150, seq = { 6, 7, 7, 7 }, info = "Hold on. Coriolis matters out here." },
    { name = "Gong Show", pos = "prone", time = 100, seq = { 1, 7, 7 }, info = "Ring them." },
    { name = "Heat Walker", pos = "prone", time = 100, seq = { 8, 8, 8 }, info = "A walker in the mirage." },
  },
  alpine = {
    { name = "Valley Floor", pos = "barricade", time = 120, seq = { 1, 2, 3 }, info = "Steep downhill: watch the cosine." },
    { name = "Thin Air", pos = "prone", time = 120, seq = { 4, 5, 5 }, info = "Low density, long reach." },
    { name = "Glacier Plate", pos = "prone", time = 120, seq = { 6, 6, 6 }, front = true,
      info = "Three rounds at the far plate. The weather is on the move." },
    { name = "Ridge Walker", pos = "prone", time = 90, seq = { 7, 7, 7 }, info = "Lead the walker on the slope." },
    { name = "Needle", pos = "prone", time = 100, seq = { 8, 8, 5 }, info = "A 10 in plate, then the gong." },
  },
}

---------------------------------------------------------------------------
-- Badges and challenges
---------------------------------------------------------------------------

D.badges = {
  { id = "first_hit", name = "First Blood", info = "Land a scoring hit.", points = 2 },
  { id = "century", name = "Century", info = "100 scoring hits.", points = 10 },
  { id = "mile", name = "Mile Club", info = "Hit a target at 1,760 yd or more.", points = 10 },
  { id = "far", name = "Beyond the Mile", info = "Hit a target at 2,000 yd or more.", points = 15 },
  { id = "streak10", name = "Ten Straight", info = "Ten scoring hits in a row.", points = 10 },
  { id = "gongs10", name = "Gong Show", info = "Ring 10 gongs.", points = 6 },
  { id = "poppers10", name = "Pop Pop", info = "Drop 10 poppers.", points = 6 },
  { id = "spotter_team", name = "Good Team", info = "Hit four targets together in a Wi-Fi spotter round.", points = 8 },
  { id = "duelist", name = "Duelist", info = "Win a Wi-Fi versus round.", points = 8 },
  { id = "walker1", name = "Lead Pipe", info = "Hit a moving target.", points = 5 },
  { id = "zone25", name = "A-Zone Ace", info = "25 A-zone hits on silhouettes.", points = 10 },
  { id = "windreader", name = "Wind Reader", info = "Finish a Wind Drill with calls off by under 1 mph.", points = 10 },
  { id = "daily7", name = "Seven Days", info = "A daily seed finished seven days in a row.", points = 10 },
  { id = "hunter", name = "Hunter", info = "Four hits in a Field Stage.", points = 8 },
  { id = "gunsmith", name = "Gunsmith", info = "Build and save your first rifle.", points = 3 },
  { id = "positional", name = "Off the Props", info = "Twelve hits in a PRS course.", points = 10 },
  { id = "champion", name = "Champion", info = "Finish first in a season.", points = 10 },
}

function D.badge_by_id(id)
  for _, b in ipairs(D.badges) do if b.id == id then return b end end
  for _, c in ipairs(D.challenges or {}) do if "ch_" .. c.id == id then return { id = id, name = c.name, info = c.info, points = c.reward } end end
  for _, g in ipairs(D.build_goals or {}) do if "wb_" .. g.id == id then return { id = id, name = g.name, info = g.info, points = g.reward } end end
  return nil
end

-- Named challenges. seq = target numbers in firing order (one round each).
-- goal: hits = n | a_zone = n | gongs = n | first = true | points = n.
D.challenges = {
  { id = "coldbore", name = "Cold Bore", venue = "prairie", rifle = "308", pos = "prone", time = 60, seq = { 5 },
    goal = { first = true }, reward = 6, info = "One round at 1,000 yd. It has to hit." },
  { id = "gongs", name = "Ring the Gongs", venue = "prairie", rifle = "308", pos = "prone", time = 90, seq = { 4, 4, 4 },
    goal = { gongs = 3 }, reward = 6, info = "Three rounds at the 800 yd gong. Ring it every time." },
  { id = "zones", name = "Zone Control", venue = "canyon", rifle = "308", pos = "prone", time = 100, seq = { 1, 1, 1, 1, 1 },
    goal = { a_zone = 3 }, reward = 8, info = "Five rounds at the 350 yd silhouette. Three in the A zone." },
  { id = "walk", name = "Walk the Line", venue = "prairie", rifle = "308", pos = "prone", time = 90, seq = { 9, 9, 9 },
    goal = { hits = 2 }, reward = 10, info = "Lead the walker at 700 yd. Two hits." },
  { id = "needle", name = "Needle", venue = "prairie", rifle = "308", pos = "prone", time = 90, seq = { 10, 10, 10 },
    goal = { hits = 1 }, reward = 8, info = "A 6 in plate at 500 yd. One hit in three." },
  { id = "patience", name = "Patience", venue = "prairie", rifle = "308", pos = "prone", time = 60, seq = { 3, 3 },
    goal = { hits = 2 }, reward = 6, info = "Drop the popper twice. Wait for it to reset." },
  { id = "sweep", name = "Silhouette Sweep", venue = "prairie", rifle = "308", pos = "prone", time = 120, seq = { 1, 6, 1, 6 },
    goal = { points = 12 }, reward = 10, info = "Silhouettes at 300 and 1,200 yd. Score 12 points: the A zone pays most." },
  { id = "crossing", name = "Crossing Fire", venue = "canyon", rifle = "6dasher", pos = "prone", time = 100, seq = { 8, 8, 8, 8 },
    goal = { hits = 3 }, reward = 12, info = "Four rounds at the walker at 800 yd. Three hits." },
  { id = "thinair", name = "Thin Air Ace", venue = "alpine", rifle = "308", pos = "prone", time = 110, seq = { 4, 5, 6 },
    goal = { hits = 3 }, reward = 10, info = "Three plates, three hits, at altitude." },
  { id = "twomiles", name = "Two Miles", venue = "desert", rifle = "50bmg", pos = "prone", time = 120, seq = { 7, 7 },
    goal = { hits = 1 }, reward = 12, info = "Two rounds at 2,500 yd. One has to ring." },
  { id = "nometer", name = "No Meter", venue = "prairie", rifle = "308", pos = "prone", time = 150, seq = { 2, 2, 4, 4, 5 },
    goal = { hits = 3 }, reward = 14, no_meter = true, front = true, heat = 1.4,
    info = "No weather meter, and the wind will turn. Read the flags and the mirage. Three hits of five." },
}

function D.challenge_by_id(id)
  for _, c in ipairs(D.challenges) do if c.id == id then return c end end
end

-- The goal as text, and whether a finished stage met it.
function D.goal_text(g)
  if g.first then return "Hit with the first round" end
  if g.hits then return g.hits .. " hits" end
  if g.a_zone then return g.a_zone .. " A-zone hits" end
  if g.gongs then return g.gongs .. " gong rings" end
  if g.points then return g.points .. " points" end
  return ""
end

function D.goal_met(g, m)
  if g.first then return m.first_hit == true end
  if g.hits then return m.stage_hits >= g.hits end
  if g.a_zone then return (m.stage_a or 0) >= g.a_zone end
  if g.gongs then return (m.stage_gongs or 0) >= g.gongs end
  if g.points then return m.stage_points >= g.points end
  return false
end

---------------------------------------------------------------------------
-- Rifle workshop
---------------------------------------------------------------------------

-- Common bullet diameters (in).
D.calibers = {
  { 0.172, ".17 (4.4 mm)" }, { 0.204, ".204 (5.2 mm)" }, { 0.224, ".224 (5.7 mm)" }, { 0.243, ".243 (6 mm)" },
  { 0.264, ".264 (6.5 mm)" }, { 0.277, ".277 (6.8 mm)" }, { 0.284, ".284 (7 mm)" }, { 0.308, ".308 (7.62 mm)" },
  { 0.338, ".338 (8.6 mm)" }, { 0.375, ".375" }, { 0.408, ".408" }, { 0.510, ".510 (12.7 mm)" },
}

-- Scope reticles. All are first focal plane.
D.reticles = {
  { id = "tree", name = "Christmas tree", info = "Hash marks plus a wind-hold tree below the crosshair." },
  { id = "hash", name = "Mil hash", info = "Hash marks on both axes. No tree." },
  { id = "mildot", name = "Mil-dot", info = "Dots on the crosshair at every unit." },
  { id = "duplex", name = "Duplex", info = "Plain crosshair: thick posts, thin centre, no scale." },
}

D.scopes = {
  { "3-18x", 3, 18 }, { "5-25x", 5, 25 }, { "4-32x", 4, 32 }, { "8-40x", 8, 40 }, { "1-6x", 1.5, 6 },
}

function D.reticle_by_id(id)
  for i, r in ipairs(D.reticles) do if r.id == id then return r, i end end
  return D.reticles[1], 1
end

-- Bullet length (in) of a typical match bullet of this weight and diameter.
function D.auto_length(weight, dia) return weight / (1430 * dia * dia) end

-- Derived fields of a custom rifle: label, recoil, blurb.
-- Real parts for the workshop. Every part has a price and the career points
-- that unlock it. Barrel: length (velocity), stiffness (accuracy), heat and
-- life. Action: the basic accuracy of the rifle. Stock: weight, recoil, how
-- steady it holds, bedding. Trigger: how much the shot is disturbed. Muzzle
-- device: recoil, noise. Optic: zoom range and how true the turrets are.
D.parts = {
  barrel = {
    { id = "lt20", name = "Light 20 in chrome-moly", len = 20, w = 2.6, life = 1.0, prec = 1.25, heat = 1.4, price = 300, unlock = 0,
      info = "Short and light. Slower, heats fast and flexes: wider groups." },
    { id = "sp22", name = "Sporter 22 in chrome-moly", len = 22, w = 3.1, life = 1.0, prec = 1.1, heat = 1.2, price = 350, unlock = 0,
      info = "A hunter's barrel. A good all-rounder, a little slower than a match barrel." },
    { id = "m24", name = "Match 24 in stainless", len = 24, w = 3.8, life = 1.25, prec = 1.0, heat = 1.0, price = 550, unlock = 0,
      info = "The reference barrel. Stainless lasts longer." },
    { id = "hv26", name = "Heavy 26 in stainless", len = 26, w = 5.0, life = 1.25, prec = 0.9, heat = 0.8, price = 700, unlock = 20,
      info = "Stiff and slow to heat, and a little faster. Heavy to carry." },
    { id = "hv30", name = "Heavy 30 in stainless", len = 30, w = 6.3, life = 1.3, prec = 0.92, heat = 0.75, price = 900, unlock = 40,
      info = "Maximum velocity from the length. Long and heavy." },
    { id = "cf24", name = "Carbon-wrapped 24 in", len = 24, w = 2.4, life = 1.1, prec = 0.95, heat = 0.9, price = 1100, unlock = 60,
      info = "A match barrel at a hunter's weight. Expensive." },
  },
  action = {
    { id = "bud", name = "Budget action", moa = 0.85, w = 3.0, price = 200, unlock = 0,
      info = "Sound but loose. Around 0.85 MOA before the other parts." },
    { id = "std", name = "Match action", moa = 0.5, w = 3.2, price = 500, unlock = 0,
      info = "A good production action. Around 0.5 MOA." },
    { id = "cus", name = "Custom action", moa = 0.3, w = 3.4, price = 1200, unlock = 25,
      info = "Trued and lapped. Around 0.3 MOA." },
    { id = "bnc", name = "Benchrest action", moa = 0.15, w = 3.8, price = 2400, unlock = 80,
      info = "The tightest there is. Around 0.15 MOA." },
  },
  stock = {
    { id = "hunt", name = "Hunting stock", w = 2.2, recoil = 1.0, sway = 1.1, prec = 1.1, price = 150, unlock = 0,
      info = "Light and cheap. Not very steady, loose bedding." },
    { id = "sport", name = "Sporter stock", w = 2.8, recoil = 1.0, sway = 1.0, prec = 1.0, price = 300, unlock = 0,
      info = "The usual composite stock." },
    { id = "chas", name = "Precision chassis", w = 3.6, recoil = 0.95, sway = 0.9, prec = 0.92, price = 700, unlock = 15,
      info = "Rigid, adjustable, a steadier hold." },
    { id = "bench", name = "Heavy bench stock", w = 5.2, recoil = 0.8, sway = 0.85, prec = 0.9, price = 500, unlock = 30,
      info = "Soaks up recoil and holds steady. Very heavy." },
    { id = "light", name = "Carbon lightweight", w = 1.6, recoil = 1.05, sway = 1.15, prec = 1.0, price = 900, unlock = 50,
      info = "The lightest stock. A twitchier rifle." },
  },
  trigger = {
    { id = "fac", name = "Factory trigger (4.5 lb)", jerk = 1.25, prec = 1.05, price = 0, unlock = 0,
      info = "Heavy pull, disturbs the shot." },
    { id = "tun", name = "Tuned trigger (3 lb)", jerk = 1.0, prec = 1.0, price = 100, unlock = 0,
      info = "A cleaner break." },
    { id = "mat", name = "Match trigger (1.5 lb)", jerk = 0.7, prec = 0.97, price = 250, unlock = 10,
      info = "Light and crisp." },
    { id = "two", name = "Two-stage match (2 lb)", jerk = 0.55, prec = 0.95, price = 400, unlock = 35,
      info = "The best break: a light second stage." },
  },
  muzzle = {
    { id = "none", name = "Bare muzzle", w = 0, recoil = 1.0, mv = 1.0, price = 0, unlock = 0, info = "Nothing on the end." },
    { id = "flash", name = "Flash hider", w = 0.3, recoil = 1.0, mv = 1.0, price = 60, unlock = 0, info = "A little weight and no flash." },
    { id = "brake", name = "Muzzle brake", w = 0.5, recoil = 0.6, mv = 1.0, price = 200, unlock = 0,
      info = "About 40% less recoil. Loud, and it throws dust." },
    { id = "supp", name = "Suppressor", w = 1.1, recoil = 0.75, mv = 0.99, price = 800, unlock = 45,
      info = "Quiet, 25% less recoil, slightly slower." },
  },
  optic = {
    { id = "bud39", name = "Budget 3-9x", min = 3, max = 9, track = -0.03, w = 0.9, price = 150, unlock = 0,
      info = "Turrets track 3% short. Learn it or miss." },
    { id = "hun318", name = "Hunter 3-18x", min = 3, max = 18, track = -0.01, w = 1.4, price = 450, unlock = 0,
      info = "Turrets track about 1% short." },
    { id = "sh16", name = "Short-range 1-6x", min = 1.5, max = 6, track = -0.005, w = 1.1, price = 700, unlock = 0,
      info = "Wide field, little zoom." },
    { id = "tac525", name = "Tactical 5-25x", min = 5, max = 25, track = 0.003, w = 1.9, price = 1100, unlock = 10,
      info = "Good turrets, good zoom." },
    { id = "cmp432", name = "Competition 4-32x", min = 4, max = 32, track = 0.001, w = 2.3, price = 1800, unlock = 40,
      info = "Very true turrets and a big zoom." },
    { id = "hi840", name = "High-end 8-40x", min = 8, max = 40, track = 0.0, w = 2.6, price = 2600, unlock = 70,
      info = "Perfect tracking and the most zoom." },
  },
}
D.part_kinds = { "barrel", "action", "stock", "trigger", "muzzle", "optic" }
D.default_parts = { barrel = "m24", action = "std", stock = "sport", trigger = "tun", muzzle = "none", optic = "tac525" }

function D.part(kind, id)
  local list = D.parts[kind]
  for i, p in ipairs(list) do if p.id == id then return p, i end end
  return list[1], 1
end

-- The velocity the workshop shows: for a handload the book figure through
-- this barrel (the true one has to be measured), else the rifle's own.
function D.book_mv(r)
  if not (r.hand and r.parts) then return r.mv end
  local case = Load.case(r.hand.case)
  local v = Load.book(case, r.mass, r.dia, r.hand.charge)
  return math.max(300, v * (1 + 0.008 * (D.part("barrel", r.parts.barrel).len - 24)) * D.part("muzzle", r.parts.muzzle).mv)
end

-- The numbers that follow from a rifle's parts: velocity from the barrel,
-- accuracy from action, barrel, stock and trigger, recoil from weight.
function D.apply_parts(r)
  local P = r.parts
  local b, ac, st = D.part("barrel", P.barrel), D.part("action", P.action), D.part("stock", P.stock)
  local tr, mz, op = D.part("trigger", P.trigger), D.part("muzzle", P.muzzle), D.part("optic", P.optic)
  r.weight = 0.4 + b.w + ac.w + st.w + mz.w + op.w
  r.cost = b.price + ac.price + st.price + tr.price + mz.price + op.price
  r.mv = math.max(300, r.load_mv * (1 + 0.008 * (b.len - 24)) * mz.mv)
  r.precision = math.max(0.08, math.min(2, ac.moa * b.prec * st.prec * tr.prec))
  r.sway_k, r.trigger_k, r.heat_k, r.life_k = st.sway, tr.jerk, b.heat, b.life
  r.track = op.track
  r.mag_min, r.mag_max = op.min, op.max
  r.brake = (P.muzzle == "brake")
  r.suppressed = (P.muzzle == "supp")
  r.part_recoil = st.recoil * mz.recoil
end

function D.finish_custom(r)
  r.custom = true
  r.unlock = 0
  r.mv_temp = r.mv_temp or 0.001
  r.twist_dir = r.twist_dir or 1
  r.reticle = r.reticle or "tree"
  r.mag_min, r.mag_max = r.mag_min or 5, r.mag_max or 25
  r.mag = 10
  -- A handload decides the velocity, its spread and the load's accuracy; it
  -- needs a set of parts (the barrel has a say in where the nodes are).
  if r.hand and not r.parts then r.hand = nil end
  r.load_k = nil
  if r.hand then Load.apply(r) end
  if r.parts then D.apply_parts(r) end
  r.bullet = string.format("%d gr, %.3f in", r.mass, r.dia)
  local recoil = 3.2 * ((r.mass * r.mv) / 379400) ^ 1.3
  if r.parts then
    -- Heavier rifles kick less (a 12 lb rifle is the reference).
    recoil = recoil * (12 / r.weight) ^ 0.6 * r.part_recoil
  elseif r.brake then
    recoil = recoil * 0.6
  end
  r.recoil = math.max(0.4, math.min(14, recoil))
  local rt = r.twist_dir > 0 and "right" or "left"
  if r.parts then
    r.blurb = string.format("%s, %s, %s. 1 in %g %s twist.", D.part("barrel", r.parts.barrel).name, D.part("action", r.parts.action).name,
      D.part("optic", r.parts.optic).name, r.twist, rt)
  else
    r.blurb = string.format("Custom build: 1 in %g %s twist, %s, %s.", r.twist, rt, D.reticle_by_id(r.reticle).name,
      r.brake and "muzzle brake" or "no brake")
  end
  return r
end

-- Rimfire rifles sound small, whoever built them.
function D.rimfire(r)
  local case = r.hand and Load.case(r.hand.case)
  if case then return case.rimfire == true end
  return r.id == "22lr" or (r.custom == true and r.dia < 0.23 and r.mv < 1400)
end

-- Rounds a barrel lasts: hot loads burn the throat faster. Custom rifles
-- wear as they are shot; a worn barrel loses velocity and accuracy.
function D.barrel_life(r)
  local life = 600 * (2700 / r.mv) ^ 5 * (0.264 / r.dia) ^ 0.5 * (r.life_k or 1) * Load.life_factor(r)
  return math.max(150, math.min(8000, life))
end

-- How much of the barrel's life is used (1 = worn out). Saves from before
-- handloading only count rounds, so those are measured against the load.
function D.wear(r)
  -- Without the Workshop nobody can fit a new barrel, so none is worn.
  if not Modes.all then return 0 end
  if r.worn then return r.worn end
  if not r.rounds or r.rounds <= 0 then return 0 end
  return r.rounds / D.barrel_life(r)
end

-- One round through a custom rifle: each wears the barrel by what the load
-- it was fired with costs, so changing the load later does not undo wear.
-- (load = the rifle as loaded for this round, when that is not r itself.)
function D.wear_shot(r, load)
  local w = D.wear(r)
  r.worn = w + 1 / D.barrel_life(load or r)
  r.rounds = (r.rounds or 0) + 1
end

function D.rebarrel(r)
  r.rounds, r.worn = 0, nil
end

-- Workshop build goals. conds: metric, op (">=" or "<="), value.
D.build_goals = {
  { id = "reach", name = "Long Reach", reward = 8, start = "300wm",
    info = "Still well supersonic at 1,500 yd, without a punishing kick. Faster, slipperier bullet; tame the recoil.",
    conds = { { m = "mach1500", op = ">=", v = 1.25, label = "Mach at 1,500 yd" }, { m = "recoil", op = "<=", v = 5, label = "Recoil" } } },
  { id = "soft", name = "Soft Touch", reward = 6, start = "6dasher",
    info = "Gentle on the shoulder and still flat. Speed raises the kick; something has to give.",
    conds = { { m = "recoil", op = "<=", v = 1.8, label = "Recoil" }, { m = "elev600", op = "<=", v = 3.0, label = "Come-up at 600 yd (mil)" } } },
  { id = "wind", name = "Wind Beater", reward = 8, start = "308",
    info = "Little drift in a 10 mph wind at 1,000 yd, from a bullet that stays stable. Think BC, speed and twist.",
    conds = { { m = "wind1000", op = "<=", v = 1.3, label = "10 mph drift at 1,000 yd (mil)" }, { m = "sg", op = ">=", v = 1.4, label = "Stability" } } },
  { id = "southpaw", name = "Southpaw", reward = 5, start = "308",
    info = "A left-hand twist that is stable and shoots tight groups.",
    conds = { { m = "left", op = ">=", v = 1, label = "Left-hand twist" }, { m = "sg", op = ">=", v = 1.5, label = "Stability" },
      { m = "precision", op = "<=", v = 0.2, label = "Accuracy (MOA)" } } },
  { id = "saver", name = "Barrel Saver", reward = 8, start = "65cm",
    info = "A barrel that lasts, with real energy. Slower loads burn less; heavier bullets keep the punch.",
    conds = { { m = "life", op = ">=", v = 1500, label = "Barrel life (rounds)" }, { m = "energy", op = ">=", v = 1600, label = "Muzzle energy (ft-lb)" } } },
  { id = "flat", name = "Flat Shooter", reward = 6, start = "6dasher",
    info = "A trajectory that barely drops, with a barrel that is not burnt out in a month.",
    conds = { { m = "elev600", op = "<=", v = 2.8, label = "Come-up at 600 yd (mil)" }, { m = "recoil", op = "<=", v = 3.5, label = "Recoil" },
      { m = "life", op = ">=", v = 250, label = "Barrel life (rounds)" } } },
  { id = "feather", name = "Featherweight", reward = 8, start = "308",
    info = "A rifle you can carry all day that still shoots. Light barrel, stock and optic; a brake helps the kick.",
    conds = { { m = "weight", op = "<=", v = 9.5, label = "Weight (lb)" }, { m = "precision", op = "<=", v = 0.7, label = "Accuracy (MOA)" },
      { m = "recoil", op = "<=", v = 3.5, label = "Recoil" } } },
  { id = "bargain", name = "Bargain Hunter", reward = 6, start = "308",
    info = "A real hunting rifle on a budget: plenty of energy, decent accuracy, cheap parts.",
    conds = { { m = "cost", op = "<=", v = 1600, label = "Cost ($)" }, { m = "precision", op = "<=", v = 0.65, label = "Accuracy (MOA)" },
      { m = "energy", op = ">=", v = 2000, label = "Muzzle energy (ft-lb)" } } },
  { id = "tack", name = "Tack Driver", reward = 10, start = "308",
    info = "The tightest rifle you can build: action, barrel, stock and trigger all working together.",
    conds = { { m = "precision", op = "<=", v = 0.13, label = "Accuracy (MOA)" }, { m = "sg", op = ">=", v = 1.5, label = "Stability" } } },
}

-- Gives a rifle a set of parts (an older saved rifle, or a fresh one): the
-- load keeps its velocity at 24 in, and the action is the one nearest the
-- rifle's old accuracy.
function D.upgrade_custom(r, base)
  if r.parts then return r end
  r.load_mv = r.mv
  r.parts = {}
  for k, v in pairs(D.default_parts) do r.parts[k] = v end
  local prec = (base or r).precision or 0.5
  local best, bd = nil, math.huge
  for _, a in ipairs(D.parts.action) do
    if math.abs(a.moa - prec) < bd then best, bd = a.id, math.abs(a.moa - prec) end
  end
  r.parts.action = best
  if r.brake then r.parts.muzzle = "brake" end
  -- The optic nearest the old zoom range.
  local mn, mx = r.mag_min or 5, r.mag_max or 25
  local ob, od = nil, math.huge
  for _, o in ipairs(D.parts.optic) do
    local d = math.abs(o.max - mx) + math.abs(o.min - mn)
    if d < od then ob, od = o.id, d end
  end
  r.parts.optic = ob
  return r
end

function D.new_custom(base)
  local r = {}
  for k, v in pairs(base or D.rifles[1]) do r[k] = v end
  r.id, r.name = nil, nil
  if r.parts then
    local own = {}
    for k, v in pairs(r.parts) do own[k] = v end
    r.parts = own
  end
  r.hand = Load.copy(r.hand)
  if not r.hand then
    -- A new build is handloaded, starting from the base rifle's cartridge.
    local case = Load.case((base or D.rifles[1]).id) or Load.nearest_case(r.dia, r.mass, r.mv)
    r.hand = Load.new(case.id)
  end
  r.rounds, r.worn = nil, nil
  r.twist_dir = 1
  r.reticle = "tree"
  r.brake = false
  r.len_manual = false
  D.upgrade_custom(r, base)
  return D.finish_custom(r)
end

function D.rifle_by_id(id)
  for i, r in ipairs(D.rifles) do if r.id == id then return r, i end end
  return D.rifles[1], 1
end
function D.venue_by_id(id)
  for i, v in ipairs(D.venues) do if v.id == id then return v, i end end
  return D.venues[1], 1
end

return D
