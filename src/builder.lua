-- src/builder.lua: the rifle workshop's fields and its live preview.
-- A custom rifle is a table like the presets in data.lua; the workshop
-- edits one and D.finish_custom() fills in what follows from it.
local B = require("ob.ballistics")
local U = require("src.util")
local D = require("src.data")
local S = require("src.shot")
local Load = require("src.handload")

local Builder = {}
local YD = B.M_PER_YD

local function clamp(v, a, b) return math.max(a, math.min(b, v)) end

local function caliber_index(dia)
  local best, bi = math.huge, 1
  for i, c in ipairs(D.calibers) do
    if math.abs(c[1] - dia) < best then best, bi = math.abs(c[1] - dia), i end
  end
  return bi
end

local function relength(r)
  if not r.len_manual then r.length = D.auto_length(r.mass, r.dia) end
end

local function cycle(list, i, dir) return (i - 1 + dir) % #list + 1 end

-- Load a preset's numbers into the rifle (keeping the scope and build).
local function load_preset(r, p, st)
  for _, k in ipairs({ "mv_sd", "mass", "dia", "length", "twist", "sight", "zero", "bc", "drag", "mv_temp" }) do r[k] = p[k] end
  r.load_mv = p.mv
  r.len_manual = true
  -- The preset's cartridge at its middle charge (keeping any test results).
  r.hand = Load.copy(r.hand) or Load.new(p.id)
  r.hand.case, r.hand.charge = p.id, 0
  -- The action nearest the preset's accuracy.
  local best, bd = r.parts.action, math.huge
  for _, a in ipairs(D.parts.action) do
    -- Under a budget only an action the player has will do.
    if (not (st and st.usable) or st.usable("action", a.id)) and math.abs(a.moa - p.precision) < bd then
      best, bd = a.id, math.abs(a.moa - p.precision)
    end
  end
  r.parts.action = best
end

-- Each field: name, label(r, st) -> text, adjust(r, st, dir, big) (dir = +-1,
-- big = true for the coarse step). st holds editor state (the preset index).
Builder.fields = {
  { name = "Start from", help = "Load a preset's numbers, then change what you like.",
    label = function(r, st) return st.picked and D.rifles[st.base].name or "(your numbers)" end,
    adjust = function(r, st, dir)
      st.base = cycle(D.rifles, st.base, st.picked and dir or 0)
      st.picked = true
      load_preset(r, D.rifles[st.base], st)
    end },
  { name = "Caliber", help = "Bullet diameter.",
    label = function(r) return D.calibers[caliber_index(r.dia)][2] end,
    adjust = function(r, st, dir)
      r.dia = D.calibers[cycle(D.calibers, caliber_index(r.dia), dir)][1]
      relength(r)
    end },
  { name = "Bullet weight", help = "Heavier bullets carry the wind and the drag better, and recoil harder.",
    label = function(r) return string.format("%d gr", r.mass) end,
    adjust = function(r, st, dir, big)
      r.mass = clamp(r.mass + dir * (big and 10 or 1), 15, 900)
      relength(r)
    end },
  { name = "Bullet length", help = "Longer bullets need a faster twist to stay stable.",
    label = function(r) return string.format("%.3f in%s", r.length, r.len_manual and "" or "  (auto)") end,
    adjust = function(r, st, dir, big)
      r.length = clamp(r.length + dir * (big and 0.1 or 0.01), 0.3, 3.5)
      r.len_manual = true
    end },
  { name = "Drag model", help = "G7 suits long boat-tail bullets; G1 flat-base and round-nose ones.",
    label = function(r) return r.drag end,
    adjust = function(r)
      if r.drag == "G7" then r.drag, r.bc = "G1", r.bc / 0.52 else r.drag, r.bc = "G7", r.bc * 0.52 end
      r.bc = math.floor(r.bc * 1000 + 0.5) / 1000
    end },
  { name = "Ballistic coefficient", help = "How well the bullet holds its speed. Higher is better.",
    label = function(r) return string.format("%.3f", r.bc) end,
    adjust = function(r, st, dir, big)
      local lo, hi = 0.05, (r.drag == "G7") and 0.7 or 1.4
      r.bc = clamp(math.floor((r.bc + dir * (big and 0.05 or 0.005)) * 1000 + 0.5) / 1000, lo, hi)
    end },
  { name = "Cartridge", help = function(r)
      if not r.hand then return "This rifle keeps the velocity and spread it was saved with. Change this to handload it instead." end
      return "The case sets how much powder there is room for, and so how fast this bullet can go."
    end,
    label = function(r) return r.hand and Load.case(r.hand.case).name or "(as saved)" end,
    adjust = function(r, st, dir)
      if not r.hand then Load.convert(r) return end
      local _, i = Load.case(r.hand.case)
      r.hand.case = Load.cases[cycle(Load.cases, i, dir)].id
      if Load.case(r.hand.case).rimfire then r.hand.charge = 0 end
    end },
  { name = "Powder charge", help = function(r)
      if not r.hand then return "Saved load: " .. U.velocity((r.load_mv or r.mv) * B.M_PER_FT) .. ", " .. U.velocity(r.mv_sd * B.M_PER_FT, 1) .. " SD." .. " Change this to handload it instead." end
      if Load.case(r.hand.case).rimfire then return "Rimfire ammunition comes loaded: there is nothing to adjust." end
      return "Book velocity " .. U.velocity(D.book_mv(r) * B.M_PER_FT) .. ". Hot loads wear the barrel faster. The speed spread and the nodes only show at the bench."
    end,
    label = function(r)
      if not r.hand then return "(as saved)" end
      local case = Load.case(r.hand.case)
      if case.rimfire then return "factory" end
      return Load.grains_text(case, r.mass, r.hand.charge) .. ", " .. Load.pressure_name(Load.pressure_steps(r.hand))
    end,
    adjust = function(r, st, dir, big)
      local h = Load.convert(r)
      if Load.case(h.case).rimfire then return end
      h.charge = clamp(h.charge + dir * (big and 3 or 1), Load.MIN, Load.MAX)
    end },
  { name = "Seating depth", help = function(r)
      if not r.hand then return "Change this to handload the rifle instead of keeping its saved load." end
      if Load.case(r.hand.case).rimfire then return "Rimfire ammunition comes loaded: there is nothing to adjust." end
      return "How far the bullet jumps to the rifling. One depth shoots tightest: find it at the bench. Touching the lands raises pressure."
    end,
    label = function(r)
      if not r.hand then return "(as saved)" end
      if Load.case(r.hand.case).rimfire then return "factory" end
      if r.hand.seat < 0.0025 then return "in the lands" end
      return string.format("%.3f in jump", r.hand.seat)
    end,
    adjust = function(r, st, dir, big)
      local h = Load.convert(r)
      if Load.case(h.case).rimfire then return end
      local v = h.seat + dir * (big and 0.02 or Load.SEAT_STEP)
      h.seat = clamp(math.floor(v / Load.SEAT_STEP + 0.5) * Load.SEAT_STEP, 0, Load.SEAT_MAX)
    end },
  { name = "Twist rate", help = "One turn in this many inches. Too slow and the bullet tumbles.",
    label = function(r) return string.format("1 in %g in", r.twist) end,
    adjust = function(r, st, dir, big) r.twist = clamp(r.twist + dir * (big and 2 or 0.25), 5, 24) end },
  { name = "Twist direction", help = "Right-hand twist pushes spin drift right; left-hand, left.",
    label = function(r) return (r.twist_dir or 1) > 0 and "Right" or "Left" end,
    adjust = function(r) r.twist_dir = -(r.twist_dir or 1) end },
  { name = "Scope height", help = "Centre of the bore to the centre of the scope. Higher mounts drop more near the muzzle.",
    label = function(r) return string.format("%.2f in", r.sight) end,
    adjust = function(r, st, dir, big) r.sight = clamp(math.floor((r.sight + dir * (big and 0.25 or 0.05)) * 100 + 0.5) / 100, 0.8, 3.6) end },
  { name = "Zero distance", help = "Where the bullet crosses the line of sight.",
    label = function(r) return U.dist(r.zero * YD) end,
    adjust = function(r, st, dir, big)
      local step = (U.metric() and 25 / YD or 25) * (big and 4 or 1)
      r.zero = clamp(r.zero + dir * step, 20, 600)
    end },
  { name = "Scope reticle", help = nil,
    label = function(r) return D.reticle_by_id(r.reticle).name end,
    adjust = function(r, st, dir)
      local _, i = D.reticle_by_id(r.reticle)
      r.reticle = D.reticles[cycle(D.reticles, i, dir)].id
    end },
}

-- Part pickers: Barrel, Action, Stock, Trigger, Muzzle device and Optic.
local PART_NAMES = { barrel = "Barrel", action = "Action", stock = "Stock", trigger = "Trigger", muzzle = "Muzzle device", optic = "Optic" }

local function part_help(kind, r, st)
  local p = D.part(kind, r.parts[kind])
  local bits = { p.info }
  local extra = {}
  if p.w and p.w > 0 then extra[#extra + 1] = string.format("%.1f lb", p.w) end
  extra[#extra + 1] = string.format("$%d", p.price)
  bits[#bits + 1] = table.concat(extra, ", ") .. "."
  if st.price then
    bits[#bits + 1] = st.price(kind, p.id) and "Not yet yours: bought when you save." or "Yours: nothing to pay."
  end
  if st.locked then
    local n = 0
    for _, q in ipairs(D.parts[kind]) do if st.locked(q, kind) then n = n + 1 end end
    if n > 0 then bits[#bits + 1] = string.format("%d more unlock with career points.", n) end
  end
  return table.concat(bits, " ")
end

local function part_field(kind)
  return {
    name = PART_NAMES[kind], part = kind,
    label = function(r, st)
      local p = D.part(kind, r.parts[kind])
      local price = st and st.price and st.price(kind, p.id)
      return price and (p.name .. "  $" .. price) or p.name
    end,
    help = function(r, st) return part_help(kind, r, st) end,
    adjust = function(r, st, dir)
      local list = D.parts[kind]
      local _, i = D.part(kind, r.parts[kind])
      for _ = 1, #list do
        i = cycle(list, i, dir)
        if not (st.locked and st.locked(list[i], kind)) then break end
      end
      r.parts[kind] = list[i].id
    end,
  }
end

do
  local at
  for i, f in ipairs(Builder.fields) do if f.name == "Twist direction" then at = i end end
  for k, kind in ipairs({ "barrel", "action", "stock", "trigger", "muzzle", "optic" }) do
    table.insert(Builder.fields, at + k, part_field(kind))
  end
end
Builder.N = #Builder.fields

-- Bring an older saved rifle (no parts) up to date before editing it.
function Builder.upgrade(r)
  D.upgrade_custom(r)
  return D.finish_custom(r)
end

-- A name for the saved rifle.
function Builder.auto_name(r)
  local cal = D.calibers[caliber_index(r.dia)][2]:match("^(%S+)")
  if r.hand and not Load.case(r.hand.case).rimfire then
    return string.format("%s %dgr, %s", cal, r.mass, Load.grains_text(Load.case(r.hand.case), r.mass, r.hand.charge))
  end
  return string.format("%s %dgr %.0f fps", cal, r.mass, r.mv)
end

-- A rifle ready to be edited.
function Builder.new_rifle(base)
  local r = D.new_custom(base)
  r.len_manual = true
  return r
end

-- What the rifle does in standard air (15 C, sea level, 50% humidity):
-- stability, muzzle energy, drops and the range where the bullet slows to
-- the speed of sound. Returns nil if the solver cannot run.
local atmo
function Builder.preview(r)
  local ok, res = pcall(function()
    atmo = atmo or B.site_atmosphere { altitude = 0, pressure = 101325, temperature = 288.15, humidity = 0.5 }
    local world = { atmosphere = atmo, venue = { altitude = 0, latitude = 45, azimuth = 0 }, temp = 288.15, pressure = 101325 }
    local settings = { coriolis = false, spin = true }
    D.finish_custom(r)
    -- A fresh barrel: goals and the table do not depend on wear. A handload
    -- is shown by its book velocity; its nodes are for the bench to find.
    local fresh = {}
    for k, v in pairs(r) do fresh[k] = v end
    fresh.rounds, fresh.worn = 0, nil
    if r.hand then
      fresh.hand, fresh.load_mv = nil, Load.book(Load.case(r.hand.case), r.mass, r.dia, r.hand.charge)
      D.finish_custom(fresh)
      fresh.hand = r.hand
    end
    local rifle = S.make_rifle(fresh)
    S.set_temp(rifle, 288.15)
    S.zero(rifle, world, settings)
    local unit = U.metric() and 1 or YD
    local rows = S.dope(rifle, world, settings, 1500 * unit)
    local supersonic_to
    for _, row in ipairs(rows) do
      if row.mach and row.mach < 1.0 then break end
      supersonic_to = row.range
    end
    -- Fixed-distance figures for the goals (always yards).
    local function at(yd, cross)
      return S.solve(rifle, world, settings, yd * YD, 0, 0, cross or 0, 0)
    end
    local s600, s1000, s1000w, s1500 = at(600), at(1000), at(1000, 10 * B.MPS_PER_MPH), at(1500)
    local energy = 0.5 * rifle.mass * (fresh.mv * B.M_PER_FT) ^ 2 * 0.737562
    local life = D.barrel_life(fresh)
    return {
      sg = rifle.sg, stab_k = rifle.stab_k, bc_k = rifle.bc_k, rows = rows,
      supersonic_to = supersonic_to,
      full = rows[#rows] and rows[#rows].mach and rows[#rows].mach >= 1.0,
      energy = energy, life = life, mv = fresh.mv, precision = r.precision, weight = r.weight, cost = r.cost,
      recoil = fresh.recoil,
      m = {
        weight = r.weight or 0, cost = r.cost or 0, mv = fresh.mv,
        recoil = fresh.recoil, sg = rifle.sg, energy = energy, life = life, precision = r.precision,
        left = (r.twist_dir or 1) < 0 and 1 or 0,
        elev600 = s600 and s600.elev or 99,
        wind1000 = (s1000 and s1000w) and math.abs(s1000w.drift - s1000.drift) or 99,
        mach1500 = s1500 and s1500.mach or 0,
      },
    }
  end)
  if ok then return res end
  return nil
end

-- Does the rifle meet each condition of a build goal? Returns the list of
-- { label, text, ok } and whether all are met.
function Builder.eval_goal(goal, pv)
  local out, all = {}, pv ~= nil
  for _, c in ipairs(goal.conds) do
    local v = pv and pv.m[c.m]
    local ok = v ~= nil and ((c.op == ">=" and v >= c.v) or (c.op == "<=" and v <= c.v))
    if not ok then all = false end
    local txt
    if v == nil then txt = "-"
    elseif c.m == "left" then txt = v >= 1 and "yes" or "no"
    elseif c.v >= 100 then txt = string.format("%.0f", v)
    else txt = string.format("%.2f", v) end
    out[#out + 1] = { label = c.label, want = string.format("%s %s", c.op, c.m == "left" and "yes" or tostring(c.v)), have = txt, ok = ok }
  end
  return out, all
end

return Builder
