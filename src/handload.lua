-- src/handload.lua: powder charge and seating depth for custom rifles.
--
-- A handloaded rifle carries r.hand = { case, charge, seat, tests }.
--   case    cartridge id (Load.cases)
--   charge  whole steps of 1% powder from the book middle load (-8 .. +6)
--   seat    bullet jump to the lands, inches (0 .. 0.120)
--   tests   results shot at the bench (newest last)
--
-- Velocity climbs with the charge, but flattens at two "nodes": there the
-- velocity spread is small and the groups tighten. Where the nodes sit
-- follows from the cartridge, bullet and barrel; the workshop only shows the
-- smooth book velocity, so they have to be found by shooting. Seating depth
-- has a sweet spot of its own. These are game curves, not load data.
local U = require("src.util")

local Load = {}

Load.MIN, Load.MAX = -8, 6
Load.STEP = 0.01           -- powder per charge step, share of the middle load
Load.SEAT_MAX, Load.SEAT_STEP = 0.120, 0.005
Load.DEFAULT_SEAT = 0.020
Load.MAX_TESTS = 8
-- How clearly a load shows its nodes and seating depth at the bench.
Load.FLAT_V = 0.90         -- how much of the velocity slope a node takes out
Load.FLAT_Y = 0.95         -- the same for the height on paper
Load.PAPER_IN = 0.34       -- inches of height at 100 yd per charge step
Load.SEAT_BASE, Load.SEAT_GAIN = 1.11, 0.26 -- group factor: far from / at the sweet spot

-- c = middle charge (gr) with a bullet of m grains and bore d (in), which
-- leaves at v fps from a 24 in barrel; sd = velocity spread at a node.
-- The ids of the first seven match the preset rifles, so a preset's load is
-- its cartridge's middle charge.
Load.cases = {
  { id = "22lr", name = ".22 LR (rimfire)", c = 1.6, m = 40, v = 1070, d = 0.223, sd = 12, temp = 0.0028, rimfire = true },
  { id = "223", name = ".223 Rem", c = 24.5, m = 77, v = 2750, d = 0.224, sd = 6.0, temp = 0.0011 },
  { id = "6dasher", name = "6mm Dasher", c = 31.5, m = 105, v = 2950, d = 0.243, sd = 4.5, temp = 0.0011 },
  { id = "65cm", name = "6.5 Creedmoor", c = 41.5, m = 140, v = 2710, d = 0.264, sd = 5.0, temp = 0.001 },
  { id = "284", name = "7mm Rem Mag", c = 62, m = 168, v = 2900, d = 0.284, sd = 6.0, temp = 0.001 },
  { id = "308", name = ".308 Win", c = 43.5, m = 175, v = 2600, d = 0.308, sd = 6.0, temp = 0.0012 },
  { id = "300wm", name = ".300 Win Mag", c = 72, m = 215, v = 2850, d = 0.308, sd = 6.5, temp = 0.0009 },
  { id = "338lm", name = ".338 Lapua Mag", c = 91, m = 300, v = 2725, d = 0.338, sd = 6.0, temp = 0.0008 },
  { id = "50bmg", name = ".50 BMG", c = 230, m = 750, v = 2820, d = 0.510, sd = 7.5, temp = 0.001 },
}

function Load.case(id)
  for i, c in ipairs(Load.cases) do if c.id == id then return c, i end end
  return nil
end

local function clamp(v, a, b) return math.max(a, math.min(b, v)) end

-- The middle charge for this bullet: heavier bullets take less powder.
local function middle_charge(case, mass)
  if case.rimfire then return case.c end
  return case.c * clamp((case.m / mass) ^ 0.35, 0.8, 1.15)
end

function Load.grains(case, mass, step)
  return middle_charge(case, mass) * (1 + Load.STEP * step)
end

function Load.grains_text(case, mass, step)
  local g = Load.grains(case, mass, step)
  return string.format(g < 5 and "%.2f gr" or "%.1f gr", g)
end

-- The smooth "load manual" velocity (fps, 24 in barrel).
function Load.book(case, mass, dia, step)
  if case.rimfire then return clamp(case.v * math.sqrt(case.m / mass), 500, 4000) end
  local cn = middle_charge(case, mass)
  local v = case.v * math.sqrt((case.m + case.c / 3) / (mass + cn / 3)) * math.sqrt(cn / case.c) * (dia / case.d) ^ 0.45
  return clamp(v * (1 + Load.STEP * step) ^ 0.9, 500, 4000)
end

-- Where this combination's nodes are: two charge steps and a jump.
local function key_hash(s)
  local h = 7
  for i = 1, #s do h = (h * 131 + s:byte(i)) % 2147483647 end
  return h
end

function Load.node_key(r)
  local barrel = r.parts and r.parts.barrel or "m24"
  return string.format("%s|%d|%.3f|%s", r.hand.case, math.floor(r.mass + 0.5), r.dia, barrel)
end

local node_cache, cached = {}, 0
function Load.nodes(r)
  local key = Load.node_key(r)
  local n = node_cache[key]
  if n then return n end
  local g = U.rng(key_hash(key))
  g.next(); g.next(); g.next()
  n = {
    -6 + math.floor(g.next() * 4) % 4,   -- mild node: -6 .. -3
    1 + math.floor(g.next() * 4) % 4,    -- upper node: +1 .. +4
    seat = 0.015 + 0.005 * (math.floor(g.next() * 15) % 15), -- 0.015 .. 0.085
  }
  if cached > 200 then node_cache, cached = {}, 0 end
  node_cache[key], cached = n, cached + 1
  return n
end

-- How close a charge step is to a node, 0..1.
function Load.node_closeness(nodes, step)
  local a = math.exp(-((step - nodes[1]) / 1.1) ^ 2)
  local b = math.exp(-((step - nodes[2]) / 1.1) ^ 2)
  return math.max(a, b)
end

function Load.seat_closeness(nodes, seat)
  return math.exp(-((seat - nodes.seat) / 0.018) ^ 2)
end

-- Pressure in charge steps: a bullet jammed into the lands raises it.
function Load.pressure_steps(hand)
  return hand.charge + ((hand.seat < 0.0025) and 1 or 0)
end

function Load.pressure_name(p)
  if p <= -5 then return "Mild" elseif p <= 1 then return "Normal" elseif p <= 3 then return "Warm"
  elseif p <= 4 then return "Hot" end
  return "Over max"
end

-- The true numbers of a load: velocity (fps, 24 in barrel), velocity spread
-- (fps SD) and a group size factor (1 = the rifle's rated accuracy).
function Load.curve(r)
  local h = r.hand
  local case = Load.case(h.case)
  if case.rimfire then
    return Load.book(case, r.mass, r.dia, 0), case.sd, 1
  end
  local nodes = Load.nodes(r)
  local c = h.charge
  local v = Load.book(case, r.mass, r.dia, c)
  local slope = Load.book(case, r.mass, r.dia, c + 0.5) - Load.book(case, r.mass, r.dia, c - 0.5)
  for i = 1, 2 do
    local x = c - nodes[i]
    v = v - Load.FLAT_V * slope * x * math.exp(-(x / 1.3) ^ 2)
  end
  local node, seat = Load.node_closeness(nodes, c), Load.seat_closeness(nodes, h.seat)
  local p = Load.pressure_steps(h)
  local over = math.max(0, p - 4)
  local sd = case.sd * (1 + 1.1 * (1 - node)) * (1 + 0.15 * (1 - seat)) + 2 * over
  local k = (1.10 - 0.16 * node) * (Load.SEAT_BASE - Load.SEAT_GAIN * seat) * (1 + 0.1 * over)
  return clamp(v, 500, 4000), sd, k
end

-- Where a load prints on paper at 100 yd (inches, + up), from the way the
-- barrel is moving when the bullet leaves: nearly still at a node.
function Load.paper_height(r, step)
  local nodes = Load.nodes(r)
  local y = step
  for i = 1, 2 do
    local x = step - nodes[i]
    y = y - Load.FLAT_Y * x * math.exp(-(x / 1.3) ^ 2)
  end
  return Load.PAPER_IN * y
end

-- Hot loads burn the throat: multiplies barrel life.
function Load.life_factor(r)
  if not r.hand then return 1 end
  local p = Load.pressure_steps(r.hand)
  if p > 0 then return 1 / (1 + 0.2 * p) end
  return 1 - 0.03 * p
end

-- Fills in what a handload decides: load_mv, mv_sd and load_k.
function Load.apply(r)
  local v, sd, k = Load.curve(r)
  r.load_mv = v
  r.mv_sd = math.floor(sd * 10 + 0.5) / 10
  r.load_k = k
  r.mv_temp = Load.case(r.hand.case).temp
end

-- The cartridge whose middle load comes nearest a rifle's bullet and speed
-- (for turning a typed-in load into a handload, and for presets).
function Load.nearest_case(dia, mass, mv)
  local best, bs = Load.cases[1], math.huge
  for _, c in ipairs(Load.cases) do
    local rim = c.rimfire and true or false
    local s = math.abs(c.d - dia) * 40000 + math.abs(Load.book(c, mass, dia, 0) - mv)
    if rim and mv > 1400 then s = s + 1e6 end
    if s < bs then best, bs = c, s end
  end
  return best
end

-- The charge step whose book velocity is nearest `mv`.
function Load.nearest_step(case, mass, dia, mv)
  local best, bd = 0, math.huge
  for s = Load.MIN, Load.MAX do
    local d = math.abs(Load.book(case, mass, dia, s) - mv)
    if d < bd then best, bd = s, d end
  end
  return best
end

function Load.new(case_id)
  return { case = case_id, charge = 0, seat = Load.DEFAULT_SEAT, tests = {} }
end

-- Gives a rifle with a typed-in load a handload close to it.
function Load.convert(r)
  if r.hand then return r.hand end
  local case = Load.nearest_case(r.dia, r.mass, r.load_mv or r.mv)
  r.hand = Load.new(case.id)
  r.hand.charge = case.rimfire and 0 or Load.nearest_step(case, r.mass, r.dia, r.load_mv or r.mv)
  return r.hand
end

local function num(v) return type(v) == "number" and v == v and v > -1e9 and v < 1e9 end

-- A clean copy of a saved handload, or nil if it cannot be trusted.
function Load.sanitize(h)
  if type(h) ~= "table" or type(h.case) ~= "string" or not Load.case(h.case) then return nil end
  if not (num(h.charge) and num(h.seat)) then return nil end
  local out = {
    case = h.case,
    charge = clamp(math.floor(h.charge + 0.5), Load.MIN, Load.MAX),
    seat = clamp(math.floor(h.seat / Load.SEAT_STEP + 0.5) * Load.SEAT_STEP, 0, Load.SEAT_MAX),
    tests = {},
  }
  if type(h.tests) == "table" then
    for _, t in ipairs(h.tests) do
      if type(t) == "table" and num(t.charge) and num(t.seat) and num(t.moa) and num(t.v) and num(t.sd) and num(t.es)
        and t.charge >= Load.MIN and t.charge <= Load.MAX and #out.tests < Load.MAX_TESTS then
        out.tests[#out.tests + 1] = { case = type(t.case) == "string" and t.case or h.case, charge = math.floor(t.charge + 0.5),
          seat = t.seat, moa = t.moa, v = t.v, sd = t.sd, es = t.es }
      end
    end
  end
  return out
end

function Load.copy(h)
  if not h then return nil end
  local out = { case = h.case, charge = h.charge, seat = h.seat, tests = {} }
  for i, t in ipairs(h.tests or {}) do out.tests[i] = t end
  return out
end

function Load.record_test(h, t)
  h.tests = h.tests or {}
  h.tests[#h.tests + 1] = t
  while #h.tests > Load.MAX_TESTS do table.remove(h.tests, 1) end
end

-- The tightest group on record for this cartridge, or nil.
function Load.best_test(h)
  local best
  for _, t in ipairs(h and h.tests or {}) do
    if t.case == h.case and (not best or t.moa < best.moa) then best = t end
  end
  return best
end

return Load
