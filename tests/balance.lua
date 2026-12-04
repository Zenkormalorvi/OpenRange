-- Scripted balance measurements, run through tests/headless.lua:
--   texlua tests/headless.lua . /tmp/r_balance balance          (quick checks)
--   BALANCE=full texlua tests/headless.lua . /tmp/r_balance balance
--
-- The game's own solver, sway code, target zones and load curves are used.
-- The shooter is modelled: how far he lags behind the wobble, how well he
-- places the stick and how well he calls the wind. The numbers are for
-- comparing one thing with another, not a promise of anybody's score.
local B = require("ob.ballistics")
local U = require("src.util")
local D = require("src.data")
local W = require("src.world")
local S = require("src.shot")
local I = require("src.input")
local Range = require("src.range")
local Targets = require("src.targets")
local Load = require("src.handload")
local Shop = require("src.shop")
local Prs = require("src.prs")
local Duel = require("src.duel")

local Bal = {}

local MPH = B.MPS_PER_MPH
local DT = 1 / 30

-- lag = seconds the hands trail the wobble; stick = placing error (mil, per
-- axis); wind = error of the wind call (mph); hold = breath held before the
-- shot (s, from..to); aim = seconds from arriving on a prop to holding.
Bal.SKILLS = {
  { id = "new", name = "New", lag = 0.45, stick = 0.10, wind = 3.0, hold = { 0.5, 3.0 }, aim = 2.0, cycle = 13 },
  { id = "ok", name = "Practised", lag = 0.30, stick = 0.06, wind = 1.5, hold = { 1.0, 2.5 }, aim = 2.5, cycle = 10 },
  { id = "good", name = "Expert", lag = 0.15, stick = 0.03, wind = 0.8, hold = { 1.2, 2.2 }, aim = 3.0, cycle = 8 },
}
local SETTINGS = { sway = "real", coriolis = true, spin = true, units = "yd_mil" }

---------------------------------------------------------------------------
-- The hold: where the wobble leaves the shot, from the range scene's own
-- sway code. Returns a list of samples { x, y (mil), cant (rad) }.
---------------------------------------------------------------------------

-- wobble: the setting ("real" unless given).
function Bal.holds(pos_id, preset, skill, n, settle_at, seed, wobble)
  local settings = SETTINGS
  if wobble then settings = { sway = wobble, coriolis = true, spin = true, units = "yd_mil" } end
  local rng = U.rng(seed or 4242)
  local pos = D.position_by_id(pos_id)
  local holding = false
  local real_down = I.down
  I.down = function(k) if k == "breath" then return holding end return false end
  local out = {}
  for k = 1, n do
    local me = setmetatable({
      settings = settings, preset = preset, pos = pos, time = rng.range(0, 900), cant = math.rad(pos.tilt or 0),
      cant_rng = U.rng(seed and (seed + k * 17) or (k * 131 + 7)),
      breath = { state = "breathe", t = 0, held = 0, recover = 0, meter = 1, phase = rng.range(0, 6.28) },
      message = function() end,
    }, Range)
    local hold = rng.range(skill.hold[1], skill.hold[2])
    local breathe = skill.aim
    -- settle_at = seconds since arriving on the prop when the shot breaks
    -- (nil for a position nobody just moved to).
    if settle_at then me.settle = math.max(0, settle_at - hold - breathe) end
    holding = false
    local trail = {}
    local function tick()
      me.time = me.time + DT
      local x, y = me:sway(DT)
      trail[#trail + 1] = { x, y }
    end
    for _ = 1, math.floor(breathe / DT + 0.5) do tick() end
    holding = true
    for _ = 1, math.max(1, math.floor(hold / DT + 0.5)) do tick() end
    local now = trail[#trail]
    local was = trail[math.max(1, #trail - math.floor(skill.lag / DT + 0.5))]
    out[k] = { x = now[1] - was[1], y = now[2] - was[2], cant = me.cant }
  end
  I.down = real_down
  return out
end

---------------------------------------------------------------------------
-- A rifle on a venue: what each source of error does at one target.
---------------------------------------------------------------------------

function Bal.setup(preset, venue, seed)
  local world = W.new(venue, seed)
  local rifle = S.make_rifle(preset)
  S.set_temp(rifle, world.temp)
  S.zero(rifle, world, SETTINGS)
  local dope = S.dope(rifle, world, SETTINGS, world.far * 1.05)
  return { world = world, rifle = rifle, preset = preset, reach = dope[#dope] and dope[#dope].range or 0, sens = {} }
end

-- Angles (mil) at target n: the come-up, what a 10 mph crosswind does, and
-- what 1 m/s of muzzle velocity does.
function Bal.sens(c, n)
  local s = c.sens[n]
  if s then return s end
  local tg = c.world.targets[n]
  local horiz = math.sqrt(tg.x ^ 2 + tg.z ^ 2)
  local pitch = math.atan(tg.y / horiz)
  local base = S.solve(c.rifle, c.world, SETTINGS, tg.dist, pitch, 0, 0, tg.bearing)
  local windy = S.solve(c.rifle, c.world, SETTINGS, tg.dist, pitch, 0, 10 * MPH, tg.bearing)
  local mv = c.rifle.mv
  c.rifle.mv = mv + 5
  local fast = S.solve(c.rifle, c.world, SETTINGS, tg.dist, pitch, 0, 0, tg.bearing)
  c.rifle.mv = mv
  if not (base and windy and fast) then return nil end
  s = { elev = base.elev + c.rifle.zero_e * 1000, wind10 = math.abs(windy.drift - base.drift),
    mv = math.abs(fast.elev - base.elev) / 5, tof = base.tof }
  c.sens[n] = s
  return s
end

-- Shots at target n from the given holds. Returns hit share, share of each
-- zone, and the mean of `score(zone)` over all shots.
function Bal.shoot(c, n, skill, holds, rounds, rng, score, wobble)
  local tg = c.world.targets[n]
  local s = Bal.sens(c, n)
  if not s then return 0, {}, 0 end
  local r = c.rifle
  local prec = r.precision * (r.stab_k or 1) * (1 + 0.7 * 0.15) * 1000 -- mil, a warm barrel
  local jerk = (wobble == "off") and 0 or 0.04 * (c.preset.trigger_k or 1)
  local hits, total, zones = 0, 0, {}
  for i = 1, rounds do
    local h = holds[1 + (i - 1) % #holds]
    local g = rng.gauss
    local up = h.y + g() * skill.stick + g() * jerk + g() * prec + g() * r.mv_sd * s.mv
    local right = h.x + g() * skill.stick + g() * jerk + g() * prec + g() * skill.wind / 10 * s.wind10
    right = right + s.elev * math.sin(h.cant)
    up = up - s.elev * (1 - math.cos(h.cant))
    -- A walker adds the error of timing the lead.
    if tg.motion then right = right + g() * tg.motion.speed * 0.15 / tg.dist * 1000 end
    local hit = Targets.test(tg, right * tg.dist / 1000, up * tg.dist / 1000, 1)
    if hit and hit.counts ~= false then
      hits = hits + 1
      local z = hit.zone or "-"
      zones[z] = (zones[z] or 0) + 1
      if score then total = total + score(tg, hit.zone) end
    end
  end
  for z, v in pairs(zones) do zones[z] = v / rounds end
  return hits / rounds, zones, total / rounds
end

---------------------------------------------------------------------------
-- 1. Money against prices.
---------------------------------------------------------------------------

function Bal.catalogue()
  local list, total = {}, 0
  for _, kind in ipairs(D.part_kinds) do
    for _, p in ipairs(D.parts[kind]) do
      if not Shop.free(p) then
        list[#list + 1] = { kind = kind, id = p.id, price = p.price, unlock = p.unlock }
        total = total + p.price
      end
    end
  end
  table.sort(list, function(a, b) if a.unlock ~= b.unlock then return a.unlock < b.unlock end return a.price < b.price end)
  return list, total
end

-- A good all-round competition build: what it costs above the starter parts.
Bal.BUILD = { { "barrel", "hv26" }, { "action", "cus" }, { "stock", "chas" }, { "trigger", "mat" }, { "optic", "cmp432" } }
function Bal.build_price()
  local n = 0
  for _, p in ipairs(Bal.BUILD) do n = n + D.part(p[1], p[2]).price end
  return n
end

-- Mean points of one match (five stages, one round per called target).
function Bal.match_points(rifle_id, venue, skill, seeds, rounds)
  local preset = D.rifle_by_id(rifle_id)
  local rng = U.rng(77)
  local total, hits, shots = 0, 0, 0
  local holds = {}
  for seed = 1, seeds do
    local c = Bal.setup(preset, venue, seed * 101)
    for _, st in ipairs(D.matches[venue.id]) do
      holds[st.pos] = holds[st.pos] or Bal.holds(st.pos, preset, skill, 200, nil, 900)
      for _, n in ipairs(st.seq) do
        if c.world.targets[n].dist <= c.reach then
          local p, _, mean = Bal.shoot(c, n, skill, holds[st.pos], rounds, rng,
            function(tg, zone) return Targets.points(tg.dist, zone) end)
          total, hits = total + mean, hits + p
        end
        shots = shots + 1
      end
    end
  end
  return total / seeds, hits / seeds, shots / seeds
end

---------------------------------------------------------------------------
-- 2. Handload nodes.
---------------------------------------------------------------------------

local IN_PER_MOA = 1.047

function Bal.builds()
  local out = {}
  local barrels = { "lt20", "sp22", "m24", "hv26", "hv30", "cf24" }
  for _, case in ipairs(Load.cases) do
    if not case.rimfire then
      for _, b in ipairs(barrels) do
        for _, dm in ipairs({ -0.08, 0, 0.08 }) do
          out[#out + 1] = D.finish_custom({ name = "t", id = "t", drag = "G7", bc = 0.3, mass = math.floor(case.m * (1 + dm) + 0.5),
            dia = case.d, length = 1.3, twist = 8, sight = 1.75, zero = 100, load_mv = case.v, mv = case.v, mv_sd = 8, precision = 0.3,
            parts = { barrel = b, action = "std", stock = "sport", trigger = "tun", muzzle = "none", optic = "tac525" },
            hand = Load.new(case.id) })
        end
      end
    end
  end
  return out
end

-- The true velocity, spread and group factor of build r at a charge step.
local function at(r, c, seat)
  local copy = { mass = r.mass, dia = r.dia, parts = r.parts, hand = { case = r.hand.case, charge = c, seat = seat or r.hand.seat } }
  local v, sd, k = Load.curve(copy)
  return v, sd, k, copy
end

-- A ladder of `passes` rounds per step: mean velocity and height per step.
local function ladder(r, passes, rng)
  local v, y = {}, {}
  local base = Load.paper_height(r, -1)
  for c = Load.MIN, Load.MAX do
    local tv, sd, k = at(r, c)
    local moa = D.part("action", r.parts.action).moa * D.part("barrel", r.parts.barrel).prec * k
    local sv, sy = 0, 0
    for _ = 1, passes do
      sv = sv + tv + rng.gauss() * sd
      sy = sy + Load.paper_height(r, c) - base + rng.gauss() * moa * IN_PER_MOA
    end
    v[c], y[c] = sv / passes, sy / passes
  end
  return v, y
end

-- Reading the ladder the way the sheet invites: the flattest place in each
-- half, taking velocity and height together.
local function read(v, y, lo, hi)
  local slope_v = (v[Load.MAX] - v[Load.MIN]) / (Load.MAX - Load.MIN)
  local slope_y = (y[Load.MAX] - y[Load.MIN]) / (Load.MAX - Load.MIN)
  local best, bs
  for c = lo, hi do
    local a, b = math.max(Load.MIN, c - 1), math.min(Load.MAX, c + 1)
    local s = math.abs(v[b] - v[a]) / ((b - a) * math.abs(slope_v) + 1e-9)
      + math.abs(y[b] - y[a]) / ((b - a) * math.abs(slope_y) + 1e-9)
    if not bs or s < bs then best, bs = c, s end
  end
  return best
end

-- Share of builds whose two nodes are read exactly, or within a step.
function Bal.find_nodes(builds, passes, tries)
  local rng = U.rng(31 + passes)
  local exact, near, n = 0, 0, 0
  for _, r in ipairs(builds) do
    local nodes = Load.nodes(r)
    for _ = 1, tries do
      local v, y = ladder(r, passes, rng)
      for i, half in ipairs({ { -7, -1 }, { 0, 5 } }) do
        local c = read(v, y, half[1], half[2])
        n = n + 1
        if c == nodes[i] then exact = exact + 1 end
        if math.abs(c - nodes[i]) <= 1 then near = near + 1 end
      end
    end
  end
  return exact / n, near / n
end

-- What one five-shot group tells at charge c and seating depth `seat`: its
-- size (in) and velocity SD.
local function group(r, c, seat, rng)
  local tv, sd, k = at(r, c, seat)
  local moa = D.part("action", r.parts.action).moa * D.part("barrel", r.parts.barrel).prec * k
  local px, py, pv = {}, {}, {}
  for i = 1, 5 do px[i], py[i], pv[i] = rng.gauss() * moa * IN_PER_MOA, rng.gauss() * moa * IN_PER_MOA, tv + rng.gauss() * sd end
  local size, mv, ss = 0, 0, 0
  for i = 1, 5 do
    mv = mv + pv[i] / 5
    for j = i + 1, 5 do size = math.max(size, math.sqrt((px[i] - px[j]) ^ 2 + (py[i] - py[j]) ^ 2)) end
  end
  for i = 1, 5 do ss = ss + (pv[i] - mv) ^ 2 end
  return size, math.sqrt(ss / 4)
end

-- Is the node's group (and chronograph) better than one three steps away?
function Bal.node_contrast(builds, tries)
  local rng = U.rng(77)
  local g, s, n = 0, 0, 0
  for _, r in ipairs(builds) do
    local nodes = Load.nodes(r)
    local on = nodes[2]
    local off = (on - 3 >= Load.MIN) and on - 3 or on + 3
    for _ = 1, tries do
      local a, asd = group(r, on, nodes.seat, rng)
      local b, bsd = group(r, off, nodes.seat, rng)
      n = n + 1
      if a < b then g = g + 1 end
      if asd < bsd then s = s + 1 end
    end
  end
  return g / n, s / n
end

-- Seating depth: five-shot groups at five depths 0.020 in apart (`each` at
-- every depth, averaged). How often does the best one lie within 0.010 in
-- of the sweet spot, and how often is it the nearest of the five?
function Bal.find_seat(builds, each, tries)
  local rng = U.rng(91)
  local near, nearest, n = 0, 0, 0
  for _, r in ipairs(builds) do
    local nodes = Load.nodes(r)
    for _ = 1, tries do
      local best, bs, true_i, td
      for i = 0, 4 do
        local seat = 0.010 + 0.020 * i
        local sum = 0
        for _ = 1, each do local size = group(r, nodes[2], seat, rng); sum = sum + size end
        if not bs or sum < bs then best, bs = seat, sum end
        local d = math.abs(seat - nodes.seat)
        if not td or d < td then true_i, td = seat, d end
      end
      n = n + 1
      if math.abs(best - nodes.seat) <= 0.0101 then near = near + 1 end
      if best == true_i then nearest = nearest + 1 end
    end
  end
  return near / n, nearest / n
end

---------------------------------------------------------------------------
-- 3. PRS positions.
---------------------------------------------------------------------------

-- Hit share of every leg of the course on a venue.
function Bal.prs_legs(rifle_id, venue, skill, seeds, rounds)
  local preset = D.rifle_by_id(rifle_id)
  local rng = U.rng(5)
  local legs, order = {}, {}
  local holds = {}
  for seed = 1, seeds do
    local c = Bal.setup(preset, venue, seed * 211)
    for si, st in ipairs(Prs.stages(c.world, c.reach)) do
      for li, leg in ipairs(st.legs) do
        local stop = st.legs[li + 1] and st.legs[li + 1].from or (#st.seq + 1)
        local key = si .. ":" .. li
        if not legs[key] then
          legs[key] = { pos = leg.pos, p = 0, shots = 0, yd = 0, rounds = stop - leg.from }
          order[#order + 1] = key
        end
        local l = legs[key]
        for i = leg.from, stop - 1 do
          local k = i - leg.from + 1
          -- Seconds on the prop when this round breaks.
          local on_prop = 4 + (k - 1) * 7
          local hk = leg.pos .. k
          holds[hk] = holds[hk] or Bal.holds(leg.pos, preset, skill, 200, on_prop, 300 + k)
          local p = Bal.shoot(c, st.seq[i], skill, holds[hk], rounds, rng)
          l.p, l.shots = l.p + p, l.shots + 1
          l.yd = l.yd + c.world.targets[st.seq[i]].dist / B.M_PER_YD
        end
      end
    end
  end
  local out, total = {}, 0
  for _, key in ipairs(order) do
    local l = legs[key]
    out[#out + 1] = { pos = l.pos, p = l.p / l.shots, yd = l.yd / l.shots, rounds = l.rounds }
    total = total + l.p / l.shots * l.rounds
  end
  return out, total
end

-- Every position against the same plate, to compare the props themselves.
function Bal.position_table(rifle_id, skill, n_holds, rounds)
  local preset = D.rifle_by_id(rifle_id)
  local c = Bal.setup(preset, D.venues[1], 211)
  local rng = U.rng(9)
  local out = {}
  local list = { D.positions[1] }
  for _, p in ipairs(D.awkward) do list[#list + 1] = p end
  for _, pos in ipairs(list) do
    local holds = Bal.holds(pos.id, preset, skill, n_holds, 12, 700)
    local x, y, cant = 0, 0, 0
    for _, h in ipairs(holds) do x, y, cant = x + h.x ^ 2, y + h.y ^ 2, cant + h.cant end
    out[#out + 1] = {
      pos = pos.id, x = math.sqrt(x / #holds), y = math.sqrt(y / #holds), cant = math.deg(cant / #holds),
      near = Bal.shoot(c, 2, skill, holds, rounds, rng), -- 450 yd bull plate
      mid = Bal.shoot(c, 4, skill, holds, rounds, rng),  -- 800 yd gong
    }
  end
  return out
end

---------------------------------------------------------------------------
-- 4. Duel rounds.
---------------------------------------------------------------------------

-- The silhouettes a duel on this venue can pick, as the range scene does.
function Bal.duel_targets(c)
  local pool = {}
  for i, tg in ipairs(c.world.targets) do
    if tg.kind == "ipsc" and tg.dist <= c.reach * 0.95 then pool[#pool + 1] = i end
  end
  return pool
end

local DUEL_POINTS = { A = 4, C = 2, D = 1 }

-- Two equal shooters, one silhouette each. A shot comes every cycle seconds
-- (give or take a third). Returns the share of rounds somebody wins by
-- reaching the target score, the mean length (s), the share of rounds
-- without a hit, the share drawn, the mean points per shot and the share of
-- rounds dived from.
-- dive = { tof =, notice =, rest = }: the other man sees a shot with that
-- chance, takes 0.3 to 1 s to react, and dives if cover is ready.
function Bal.duel_rounds(zones, skill, n, rules, seed, dive)
  rules = rules or Duel
  local rng = U.rng(seed or 3)
  local pa, pc, pd = zones.A or 0, zones.C or 0, zones.D or 0
  local function shot()
    local u = rng.next()
    if u < pa then return DUEL_POINTS.A elseif u < pa + pc then return DUEL_POINTS.C
    elseif u < pa + pc + pd then return DUEL_POINTS.D end
    return 0
  end
  local decided, length, blank, drawn, shots, dived = 0, 0, 0, 0, 0, 0
  for _ = 1, n do
    local ready = { 0, 0 }
    local score = { 0, 0 }
    local next_at = { skill.cycle * rng.range(0.4, 1.2), skill.cycle * rng.range(0.4, 1.2) }
    local t, won = 0, false
    while true do
      local who = (next_at[1] <= next_at[2]) and 1 or 2
      t = next_at[who]
      if t > rules.TIME then t = rules.TIME; break end
      shots = shots + 1
      local other, gone = 3 - who, false
      if dive and rng.next() < dive.notice then
        local react = rng.range(0.3, 1.0)
        if ready[other] <= t + react and Duel.beats(react, dive.tof) then
          gone, dived = true, dived + 1
          local up = t + dive.tof + 0.4
          ready[other] = up + (dive.rest or Duel.DIVE_REST)
          next_at[other] = math.max(next_at[other], up + 2) -- and has to find his aim again
        end
      end
      if not gone then score[who] = score[who] + shot() end
      if score[who] >= rules.TARGET then won = true; break end
      next_at[who] = t + skill.cycle * rng.range(0.67, 1.33)
    end
    if won then decided = decided + 1 end
    length = length + t
    if score[1] == 0 and score[2] == 0 then blank = blank + 1 end
    if score[1] == score[2] then drawn = drawn + 1 end
  end
  return decided / n, length / n, blank / n, drawn / n, pa * 4 + pc * 2 + pd, dived / math.max(1, shots)
end

-- flat = true measures the old rule everywhere: first to 8 in 120 s.
-- whole = true leaves near silhouettes full size, as they were before 0.18.0.
function Bal.duel_table(rifle_id, skill, seeds, rounds, flat, whole)
  local preset = D.rifle_by_id(rifle_id)
  local rng = U.rng(13)
  local out = {}
  local holds = {}
  for _, venue in ipairs(D.venues) do
    local rows = {}
    for seed = 1, seeds do
      local c = Bal.setup(preset, venue, seed * 307)
      for k, n in ipairs(Bal.duel_targets(c)) do
        local row = rows[k] or { venue = venue.id, yd = 0, zones = {}, p = 0, n = 0, tof = 0 }
        rows[k] = row
        -- Duels are shot prone, off a barricade or kneeling, in turn.
        local pos = D.positions[1 + (seed - 1) % 3].id
        holds[pos] = holds[pos] or Bal.holds(pos, preset, skill, 200, nil, 500)
        if not whole then Duel.trim(c.world.targets[n]) end
        local p, zones = Bal.shoot(c, n, skill, holds[pos], rounds, rng)
        row.p, row.n, row.yd = row.p + p, row.n + 1, row.yd + c.world.targets[n].dist / B.M_PER_YD
        row.tof = row.tof + Bal.sens(c, n).tof
        for z, v in pairs(zones) do row.zones[z] = (row.zones[z] or 0) + v end
      end
    end
    for _, row in ipairs(rows) do
      row.p, row.yd, row.tof = row.p / row.n, row.yd / row.n, row.tof / row.n
      for z, v in pairs(row.zones) do row.zones[z] = v / row.n end
      local target, time = Duel.TARGET, Duel.TIME
      if not flat then target, time = Duel.rules(row.yd * B.M_PER_YD) end
      row.target, row.time = target, time
      local rules = { TARGET = target, TIME = time }
      row.decided, row.length, row.blank, row.drawn, row.per_shot = Bal.duel_rounds(row.zones, skill, 4000, rules)
      -- The same round against a man who watches for the shot and dives.
      local d = { Bal.duel_rounds(row.zones, skill, 4000, rules, nil, { tof = row.tof, notice = 0.8 }) }
      row.dive = { decided = d[1], length = d[2], drawn = d[4], dived = d[6] }
      out[#out + 1] = row
    end
  end
  return out
end

---------------------------------------------------------------------------
-- The report.
---------------------------------------------------------------------------

local function pct(x) return string.format("%3.0f%%", x * 100) end

function Bal.report(full)
  local seeds, rounds = full and 6 or 2, full and 2000 or 400
  local list, total = Bal.catalogue()
  print("== Money and parts")
  print(string.format("$%d a career point. %d paid parts, %s in all. Competition build %s.",
    Shop.PER_POINT, #list, Shop.money(total), Shop.money(Bal.build_price())))
  print("points  earned   on sale (price sum)   share of it affordable")
  for _, pts in ipairs({ 10, 25, 40, 80, 150, 250, 400 }) do
    local sale = 0
    for _, p in ipairs(list) do if p.unlock <= pts then sale = sale + p.price end end
    print(string.format("%5d  %7s  %10s            %s", pts, Shop.money(pts * Shop.PER_POINT), Shop.money(sale),
      pct(math.min(1, pts * Shop.PER_POINT / math.max(1, sale)))))
  end
  print("points per match (five stages), and matches to afford the competition build")
  for _, sk in ipairs(Bal.SKILLS) do
    for _, id in ipairs({ "308", "65cm" }) do
      local line, sum = {}, 0
      for _, v in ipairs(D.venues) do
        local pts, hits, shots = Bal.match_points(id, v, sk, seeds, rounds)
        line[#line + 1] = string.format("%s %.0f (%.0f/%.0f)", v.id, pts, hits, shots)
        sum = sum + pts
      end
      local mean = sum / #D.venues
      print(string.format("  %-9s %-5s %s  mean %.0f = %s; build after %.1f matches", sk.name, id, table.concat(line, "  "), mean,
        Shop.money(mean * Shop.PER_POINT), Bal.build_price() / (mean * Shop.PER_POINT)))
    end
  end

  print("== Handload nodes")
  local builds = Bal.builds()
  local tries = full and 40 or 8
  for _, passes in ipairs({ 1, 2, 3 }) do
    local exact, near = Bal.find_nodes(builds, passes, tries)
    print(string.format("  ladder, %d pass%s (%2d rounds): node read exactly %s, within a step %s", passes, passes > 1 and "es" or "  ",
      passes * 15, pct(exact), pct(near)))
  end
  local g, s = Bal.node_contrast(builds, tries)
  print(string.format("  one group at a node against one 3 steps off: smaller group %s, lower SD %s", pct(g), pct(s)))
  for _, each in ipairs({ 1, 2, 4 }) do
    local near, nearest = Bal.find_seat(builds, each, tries)
    print(string.format("  seating, %d group(s) at each of 5 depths (%3d rounds): within 0.010 in %s, best of the five %s", each, each * 25,
      pct(near), pct(nearest)))
  end

  print("== PRS positions: same plates, shot 12 s after arriving (.308, Prairie)")
  for _, sk in ipairs(Bal.SKILLS) do
    print("  " .. sk.name .. ": position    wobble x/y (mil)  tilt   450 yd  800 yd")
    for _, r in ipairs(Bal.position_table("308", sk, full and 600 or 200, rounds * 4)) do
      print(string.format("    %-10s  %.3f / %.3f  %+5.1f   %s    %s", r.pos, r.x, r.y, r.cant, pct(r.near), pct(r.mid)))
    end
  end
  print("== PRS course: hit share by leg, and hits of 18")
  for _, sk in ipairs(Bal.SKILLS) do
    for _, v in ipairs(D.venues) do
      local legs, sum = Bal.prs_legs("308", v, sk, seeds, rounds)
      local line = {}
      for _, l in ipairs(legs) do line[#line + 1] = string.format("%s@%.0f %s", l.pos, l.yd, pct(l.p)) end
      print(string.format("  %-9s %-8s %4.1f hits: %s", sk.name, v.id, sum, table.concat(line, ", ")))
    end
  end

  print("== Duel rounds (.308), each distance under its own rules")
  for _, sk in ipairs(Bal.SKILLS) do
    for _, r in ipairs(Bal.duel_table("308", sk, full and 9 or 3, rounds)) do
      print(string.format("  %-9s %-8s %5.0f yd to %2d/%3ds: hit %s (A %s) %.2f pts/shot; won on points %s, %3.0f s, no hits %s, drawn %s",
        sk.name, r.venue, r.yd, r.target, r.time, pct(r.p), pct(r.zones.A or 0), r.per_shot,
        pct(r.decided), r.length, pct(r.blank), pct(r.drawn)))
      if r.dive.dived > 0 then
        print(string.format("            against dives (%.1f s of flight): dived %s, won on points %s, %3.0f s, drawn %s",
          r.tof, pct(r.dive.dived), pct(r.dive.decided), r.dive.length, pct(r.dive.drawn)))
      end
    end
  end
end

return Bal
