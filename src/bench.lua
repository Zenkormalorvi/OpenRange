-- src/bench.lua: the load bench. A custom rifle on a rest, 100 yd from a
-- sheet of paper, in still standard air: five-shot groups with a
-- chronograph, and ladder tests (one round per charge step) for finding a
-- load's nodes. Every round wears the barrel.
local B = require("ob.ballistics")
local U = require("src.util")
local D = require("src.data")
local S = require("src.shot")
local I = require("src.input")
local A = require("src.audio")
local Fonts = require("src.fonts")
local Load = require("src.handload")
local UI = require("src.guide")

local G = love.graphics

local Bench = {}
Bench.__index = Bench

local YD, IN, FPS = B.M_PER_YD, B.M_PER_IN, B.M_PER_FT
local RANGE = 100 * YD
local MOA_IN = 100 * 36 * math.pi / 10800 -- inches per MOA at 100 yd
Bench.GROUP_N = 5
Bench.RUNGS = Load.MAX - Load.MIN + 1
local LADDER_REF = -1 -- the charge step the ladder is zeroed with

local air
local function world()
  if not air then
    air = B.site_atmosphere { altitude = 0, pressure = 101325, temperature = 288.15, humidity = 0.5 }
  end
  return { atmosphere = air, venue = { altitude = 0, latitude = 45, azimuth = 0 }, temp = 288.15, pressure = 101325 }
end
local SETTINGS = { coriolis = false, spin = false }

-- rifle = the custom rifle being tuned. opts.back() leaves the bench;
-- opts.owner = the saved copy of a rifle open in the builder (its barrel
-- wears too, even if the edit is thrown away).
function Bench.new(app, rifle, opts)
  local self = setmetatable({}, Bench)
  self.app, self.rifle, self.opts = app, rifle, opts or {}
  self.owner = self.opts.owner
  D.finish_custom(rifle)
  self.test = "group"
  self.paper = {}          -- shots on the current sheet: x, y (in), v (fps)
  self.result = nil
  self.string = nil        -- the string being fired
  self.rung = 1 + ((rifle.hand and rifle.hand.charge or 0) - Load.MIN)
  self.msg, self.msg_t = nil, 0
  self.rng = U.rng(os.time() + math.floor((rifle.rounds or 0) * 7919) + 5)
  app.ladders = app.ladders or {}
  self.changed = false
  return self
end

function Bench:message(text, secs) self.msg, self.msg_t = text, secs or 4 end

function Bench:rimfire()
  local h = self.rifle.hand
  return h ~= nil and Load.case(h.case).rimfire == true
end

function Bench:can_ladder() return self.rifle.hand ~= nil and not self:rimfire() end

-- The ladder shot so far for this cartridge, bullet, barrel and seating depth.
function Bench:ladder(make)
  local r = self.rifle
  if not self:can_ladder() then return nil end
  local key = Load.node_key(r) .. string.format("|%.3f", r.hand.seat)
  local l = self.app.ladders[key]
  if not l and make then
    l = { passes = 0, rungs = {} }
    self.app.ladders[key] = l
  end
  return l
end

-- The rifle loaded with charge step c.
function Bench:loaded(c)
  local r = self.rifle
  local copy = {}
  for k, v in pairs(r) do copy[k] = v end
  if r.hand then
    copy.hand = Load.copy(r.hand)
    if c then copy.hand.charge = c end
  end
  copy.worn, copy.rounds = D.wear(r), r.rounds
  return D.finish_custom(copy)
end

local function zeroed(load)
  local rifle = S.make_rifle(load)
  rifle.zero_dist = RANGE
  local w = world()
  S.set_temp(rifle, w.temp)
  if not pcall(S.zero, rifle, w, SETTINGS) then return nil end
  return rifle, w
end

-- One round: from the rifle `shooter` (mv, spread, accuracy) held with the
-- zero of `zero`. lift = how far this load prints above the zero load (in).
function Bench:round(zero, shooter, w, lift)
  local g = self.rng.gauss
  local mv = shooter.mv + g() * shooter.mv_sd
  local prec = shooter.precision * (zero.stab_k or 1)
  local up, right = S.paper_shot(zero, w, SETTINGS, RANGE, mv, g() * prec, g() * prec)
  if not up then return nil end
  return { x = right / IN, y = up / IN + (lift or 0), v = mv / FPS }
end

function Bench:start()
  if self.string then return end
  local r = self.rifle
  local shots = {}
  if self.test == "group" then
    local load = self:loaded()
    local rifle, w = zeroed(load)
    if rifle then
      for i = 1, Bench.GROUP_N do
        local s = self:round(rifle, rifle, w)
        if not s then break end
        s.load = load
        shots[i] = s
      end
    end
    if #shots < Bench.GROUP_N then self:message("The solver cannot run this load.") return end
    self.paper, self.result = {}, nil
  else
    if not self:can_ladder() then
      self:message(self:rimfire() and "Rimfire ammunition has no charge to ladder." or "Handload this rifle in the workshop first.")
      return
    end
    local ref_load = self:loaded(LADDER_REF)
    local ref, w = zeroed(ref_load)
    if ref then
      for i = 1, Bench.RUNGS do
        local c = Load.MIN + i - 1
        local load = self:loaded(c)
        local shooter = S.make_rifle(load)
        local s = self:round(ref, shooter, w, Load.paper_height(load, c) - Load.paper_height(load, LADDER_REF))
        if not s then break end
        s.load, s.rung = load, i
        shots[i] = s
      end
    end
    if #shots < Bench.RUNGS then self:message("The solver cannot run this ladder.") return end
  end
  self.string = { kind = self.test, shots = shots, i = 0, t = 0.15 }
  self.msg_t = 0
end

-- The next round of the string goes down range.
function Bench:next_shot()
  local st = self.string
  st.i = st.i + 1
  local s = st.shots[st.i]
  local r = self.rifle
  D.wear_shot(r, s.load)
  if self.owner and self.owner ~= r then D.wear_shot(self.owner, s.load) end
  self.changed = true
  A.play(r.hand and r.hand.case == "22lr" and "rimfire" or "shot", r.suppressed and 0.25 or 0.6, 1.05)
  A.later(0.12, "thud", 0.25)
  if st.kind == "group" then
    self.paper[#self.paper + 1] = s
    if st.i == #st.shots then
      self.result = Bench.stats(self.paper)
      if r.hand then
        local t = { case = r.hand.case, charge = r.hand.charge, seat = r.hand.seat, moa = self.result.moa,
          v = self.result.v, sd = self.result.sd, es = self.result.es }
        Load.record_test(r.hand, t)
        local o = self.owner
        if o and o ~= r and o.hand and o.hand.case == r.hand.case then Load.record_test(o.hand, t) end
      end
    end
  else
    local l = self:ladder(true)
    local list = l.rungs[s.rung] or {}
    list[#list + 1] = { x = s.x, y = s.y, v = s.v }
    l.rungs[s.rung] = list
    if st.i == #st.shots then l.passes = l.passes + 1 end
    self.rung_flash = s.rung
  end
  if st.i == #st.shots then
    self.string = nil
    self.rung_flash = nil
  else
    st.t = (st.kind == "group") and 0.55 or 0.28
  end
end

-- Group size (centre to centre, in and MOA), mean velocity, SD and extreme
-- spread (fps) of a list of shots.
function Bench.stats(shots)
  local n = #shots
  local size, a, b = 0, 1, 1
  local mx, my, mv = 0, 0, 0
  local lo, hi = math.huge, -math.huge
  for i = 1, n do
    local p = shots[i]
    mx, my, mv = mx + p.x, my + p.y, mv + p.v
    if p.v < lo then lo = p.v end
    if p.v > hi then hi = p.v end
    for j = i + 1, n do
      local q = shots[j]
      local d = math.sqrt((p.x - q.x) ^ 2 + (p.y - q.y) ^ 2)
      if d > size then size, a, b = d, i, j end
    end
  end
  mx, my, mv = mx / n, my / n, mv / n
  local ss = 0
  for i = 1, n do ss = ss + (shots[i].v - mv) ^ 2 end
  return { n = n, size = size, moa = size / MOA_IN, a = a, b = b, x = mx, y = my, v = mv,
    sd = n > 1 and math.sqrt(ss / (n - 1)) or 0, es = hi - lo }
end

function Bench:adjust(dc, ds)
  local r = self.rifle
  if self.string then return end
  if not r.hand then self:message("This rifle has a saved load. Handload it in the workshop first.") return end
  if self:rimfire() then self:message("Rimfire ammunition comes loaded.") return end
  local h = r.hand
  local c = U.clamp(h.charge + dc, Load.MIN, Load.MAX)
  local s = U.clamp(math.floor((h.seat + ds) / Load.SEAT_STEP + 0.5) * Load.SEAT_STEP, 0, Load.SEAT_MAX)
  if c == h.charge and math.abs(s - h.seat) < 1e-9 then return end
  h.charge, h.seat = c, s
  D.finish_custom(r)
  self.rung = 1 + c - Load.MIN
  self.paper, self.result = {}, nil
  self.changed = true
  A.play("click", 0.4)
end

function Bench:leave()
  if self.opts.back then self.opts.back(self) end
end

function Bench:update(dt)
  A.update(dt)
  if self.msg_t > 0 then self.msg_t = self.msg_t - dt end
  local st = self.string
  if st then
    st.t = st.t - dt
    if st.t <= 0 then self:next_shot() end
    if I.pressed("b") and self.string then
      self.string, self.rung_flash = nil, nil
      self:message("Cease fire.", 2)
    end
    return
  end
  if I.pressed("b") or I.pressed("start") then self:leave() return end
  if I.pressed("zoomin") or I.pressed("zoomout") then
    self.test = (self.test == "group") and "ladder" or "group"
    self.msg_t = 0
    A.play("click", 0.3)
  end
  if I.pressed("left") then self:adjust(-1, 0) end
  if I.pressed("right") then self:adjust(1, 0) end
  if I.pressed("up") then self:adjust(0, Load.SEAT_STEP) end
  if I.pressed("down") then self:adjust(0, -Load.SEAT_STEP) end
  if I.pressed("x") then
    if self.test == "group" then
      self.paper, self.result = {}, nil
    else
      local l = self:ladder()
      if l then l.passes, l.rungs = 0, {} end
    end
    A.play("click", 0.3)
  end
  if I.pressed("a") or I.pressed("fire") then self:start() end
end

---------------------------------------------------------------------------
-- Drawing
---------------------------------------------------------------------------

local function panel(x, y, w, h)
  G.setColor(UI.panel[1], UI.panel[2], UI.panel[3], 0.96)
  G.rectangle("fill", x, y, w, h, 6, 6)
  G.setColor(UI.line[1], UI.line[2], UI.line[3], 0.85)
  G.rectangle("line", x + 0.5, y + 0.5, w - 1, h - 1, 6, 6)
end

local GREY, WHITE, AMBER = UI.muted, UI.ink, UI.gold

local function text(s, x, y, color, font)
  G.setFont(font or Fonts.small)
  G.setColor(color or WHITE)
  G.print(s, x, y)
end

local function vel(fps, digits) return U.velocity(fps * FPS, digits) end
local function len(inches)
  if U.metric() then return string.format("%.1f cm", inches * 2.54) end
  return string.format("%.2f in", inches)
end
local function seat_text(s) if s < 0.0025 then return "lands" end return string.format("%.3f", s) end

local function paper_sheet(x, y, w, h, ppi)
  -- Warm off-white target card stock with subtle edge shadow & staple corners.
  G.setColor(0.03, 0.07, 0.07, 0.55)
  G.rectangle("fill", x + 3, y + 3, w, h, 3, 3)
  G.setColor(0.90, 0.86, 0.76)
  G.rectangle("fill", x, y, w, h, 3, 3)
  -- Subtle horizontal fiber bands so the paper feels tactile.
  G.setColor(0.83, 0.79, 0.69, 0.35)
  for gy = y + 6, y + h - 4, 14 do
    G.rectangle("fill", x + 2, gy, w - 4, 2)
  end
  local cx, cy = x + w / 2, y + h / 2
  -- Quarter-inch minor grid + one-inch major grid.
  G.setColor(0.66, 0.63, 0.54, 0.32)
  for i = -12, 12 do
    if i % 2 ~= 0 then
      local gx, gy = cx + i * ppi * 0.5, cy + i * ppi * 0.5
      if gx > x + 2 and gx < x + w - 2 then G.rectangle("fill", gx, y + 2, 1, h - 4) end
      if gy > y + 2 and gy < y + h - 2 then G.rectangle("fill", x + 2, gy, w - 4, 1) end
    end
  end
  G.setColor(0.56, 0.53, 0.45, 0.68)
  for i = -6, 6 do
    local gx, gy = cx + i * ppi, cy + i * ppi
    if gx > x + 1 and gx < x + w - 1 then G.rectangle("fill", gx, y + 1, 1, h - 2) end
    if gy > y + 1 and gy < y + h - 1 then G.rectangle("fill", x + 1, gy, w - 2, 1) end
  end
  -- Concentric 1-MOA and 2-MOA sight-in rings.
  G.setColor(0.52, 0.48, 0.40, 0.55)
  G.circle("line", cx, cy, ppi * 0.52)
  G.circle("line", cx, cy, ppi * 1.04)
  -- High-visibility crimson aiming diamond with hollow center.
  G.setColor(0.82, 0.22, 0.14)
  G.polygon("fill", cx, cy - 10, cx + 10, cy, cx, cy + 10, cx - 10, cy)
  G.setColor(0.90, 0.86, 0.76)
  G.circle("fill", cx, cy, 2.8)
  -- Corner brass/steel staples.
  G.setColor(0.45, 0.46, 0.48, 0.75)
  G.rectangle("fill", x + 5, y + 6, 7, 1.5)
  G.rectangle("fill", x + w - 12, y + 6, 7, 1.5)
  G.rectangle("fill", x + 5, y + h - 8, 7, 1.5)
  G.rectangle("fill", x + w - 12, y + h - 8, 7, 1.5)
  G.setColor(0.62, 0.58, 0.49)
  G.rectangle("line", x + 0.5, y + 0.5, w - 1, h - 1, 3, 3)
  return cx, cy
end

local function hole(px, py, radius, last)
  -- Outer grease/carbon wipe ring + torn paper lip + crisp dark bore punch.
  G.setColor(0.32, 0.28, 0.22, 0.55)
  G.circle("fill", px, py, radius + 1.8)
  G.setColor(0.68, 0.64, 0.54, 0.75)
  G.circle("line", px, py, radius + 1.0)
  G.setColor(0.08, 0.08, 0.09)
  G.circle("fill", px, py, radius)
  if last then
    G.setColor(0.18, 0.48, 0.88)
    G.circle("line", px, py, radius + 2.6)
  end
end

function Bench:draw_load(x, y, w, h)
  local r = self.rifle
  panel(x, y, w, h)
  local tx = x + 12
  text("LOAD", tx, y + 8, GREY)
  local function row(i, name, value, color)
    text(name, tx, y + 8 + i * 16, GREY)
    text(value, tx + 84, y + 8 + i * 16, color)
  end
  if r.hand then
    local case = Load.case(r.hand.case)
    row(1, "Cartridge", case.name)
    if case.rimfire then
      row(2, "Charge", "factory")
      row(3, "Seating", "factory")
    else
      local p = Load.pressure_steps(r.hand)
      row(2, "Charge", Load.grains_text(case, r.mass, r.hand.charge) .. "  " .. Load.pressure_name(p),
        p > 4 and { 1, 0.45, 0.4 } or (p > 1 and { 1, 0.75, 0.35 } or WHITE))
      row(3, "Seating", r.hand.seat < 0.0025 and "in the lands" or string.format("%.3f in jump", r.hand.seat))
    end
    row(4, "Book speed", vel(D.book_mv(r)))
  else
    row(1, "Load", "as saved")
    row(2, "Rated speed", vel(r.mv))
    row(3, "Rated spread", vel(r.mv_sd, 1) .. " SD")
  end
  row(5, "Barrel", string.format("%.0f%% worn, %d rounds", math.min(999, D.wear(r) * 100), math.floor(r.rounds or 0)))

  G.setColor(UI.line)
  G.line(tx, y + 110, x + w - 12, y + 110)
  text("THIS SHEET", tx, y + 118, GREY)
  text(string.format("%d of %d rounds", #self.paper, Bench.GROUP_N), tx + 84, y + 118)
  local res = self.result
  if res then
    text("Group", tx, y + 140, GREY)
    text(len(res.size), tx + 84, y + 136, AMBER, Fonts.big)
    text(string.format("%.2f MOA", res.moa), tx + 84, y + 160, AMBER, Fonts.medium)
    text("Avg velocity", tx, y + 182, GREY)
    text(vel(res.v), tx + 84, y + 180, WHITE, Fonts.medium)
    text("Velocity SD", tx, y + 202, GREY)
    text(vel(res.sd, 1), tx + 84, y + 200, WHITE, Fonts.medium)
    text("Max spread", tx, y + 222, GREY)
    text(vel(res.es), tx + 84, y + 222)
  else
    text(I.prompt("Press {a} for a group."), tx, y + 140, GREY)
  end
  if #self.paper > 0 then
    -- Backlit range chronograph LCD strip.
    G.setColor(0.08, 0.16, 0.12)
    G.rectangle("fill", tx - 2, y + 242, w - 20, 44, 4, 4)
    G.setColor(0.28, 0.52, 0.38, 0.75)
    G.rectangle("line", tx - 1.5, y + 242.5, w - 21, 43, 4, 4)
    text("CHRONOGRAPH (FPS)", tx + 4, y + 246, UI.mint, Fonts.tiny)
    for i, s in ipairs(self.paper) do
      text(string.format("%.0f", s.v), tx + 4 + (i - 1) * 51, y + 263, { 0.72, 0.98, 0.74 }, Fonts.medium)
    end
  end
end

function Bench:draw_group()
  local r = self.rifle
  local PPI = 48
  local x, y, w, h = 20, 58, 300, 300
  local cx, cy = paper_sheet(x, y, w, h, PPI)
  local rad = math.max(2.5, r.dia * PPI / 2)
  local res = self.result
  if res then
    local a, b = self.paper[res.a], self.paper[res.b]
    G.setColor(0.2, 0.45, 0.9, 0.8)
    G.line(cx + a.x * PPI, cy - a.y * PPI, cx + b.x * PPI, cy - b.y * PPI)
  end
  for i, s in ipairs(self.paper) do
    local px = U.clamp(cx + s.x * PPI, x + 6, x + w - 6)
    local py = U.clamp(cy - s.y * PPI, y + 6, y + h - 6)
    hole(px, py, rad, self.string and i == #self.paper)
    text(tostring(i), px + rad + 1, py - rad - 9, { 0.25, 0.22, 0.2 }, Fonts.tiny)
  end
  text(U.metric() and "squares 2.5 cm, 91 m" or "1 in squares, 100 yd", x + 6, y + h - 15, { 0.3, 0.28, 0.24 }, Fonts.tiny)
  self:draw_load(334, 58, 286, 300)

  panel(20, 364, 600, 84)
  text("GROUPS ON RECORD", 32, 370, GREY)
  local tests = r.hand and r.hand.tests or {}
  if #tests == 0 then
    text(r.hand and "None yet. Five-shot groups are written down here." or "A saved load keeps no record.", 32, 390, GREY)
  else
    local best = Load.best_test(r.hand)
    for k = 1, math.min(Load.MAX_TESTS, #tests) do
      local t = tests[#tests - k + 1]
      local col, row = (k - 1) % 2, math.floor((k - 1) / 2)
      local case = Load.case(t.case)
      local s = string.format("%s  %s  %.2f MOA  %s  SD %.1f",
        case and Load.grains_text(case, r.mass, t.charge) or "?", seat_text(t.seat), t.moa, vel(t.v), U.metric() and t.sd * FPS or t.sd)
      text(s, 32 + col * 296, 385 + row * 15, t == best and { 0.6, 1, 0.65 } or WHITE)
    end
  end
end

-- Mean velocity and height of each rung with at least one round.
function Bench.rung_means(l)
  local out = {}
  for i = 1, Bench.RUNGS do
    local list = l and l.rungs[i]
    if list and #list > 0 then
      local v, y = 0, 0
      for _, s in ipairs(list) do v, y = v + s.v, y + s.y end
      out[i] = { v = v / #list, y = y / #list, n = #list }
    end
  end
  return out
end

local function chart(self, l, means, key, y0, h, title, fmt, dfmt)
  local x, w = 218, 402
  panel(x, y0, w, h)
  text(title, x + 10, y0 + 5, GREY)
  local px0, px1 = x + 44, x + w - 8
  local py0, py1 = y0 + 22, y0 + h - 30
  local cw = (px1 - px0) / Bench.RUNGS
  -- The rung under the cursor, and rungs over the book maximum.
  for i = 1, Bench.RUNGS do
    local cx = px0 + (i - 1) * cw
    if Load.MIN + i - 1 > 4 then
      G.setColor(0.9, 0.3, 0.25, 0.12)
      G.rectangle("fill", cx, py0, cw, py1 - py0)
    end
    if i == (self.rung_flash or self.rung) then
      G.setColor(1, 0.8, 0.3, 0.2)
      G.rectangle("fill", cx, py0, cw, py1 - py0)
    end
  end
  local lo, hi = math.huge, -math.huge
  if l then
    for i = 1, Bench.RUNGS do
      for _, s in ipairs(l.rungs[i] or {}) do lo, hi = math.min(lo, s[key]), math.max(hi, s[key]) end
    end
  end
  if lo > hi then
    text("No rounds yet.", px0 + 8, (py0 + py1) / 2 - 6, GREY)
  else
    local pad = math.max((hi - lo) * 0.08, key == "v" and 5 or 0.2)
    lo, hi = lo - pad, hi + pad
    local function py(v) return py1 - (v - lo) / (hi - lo) * (py1 - py0) end
    text(fmt(hi), x + 6, py0 - 2, GREY, Fonts.tiny)
    text(fmt(lo), x + 6, py1 - 9, GREY, Fonts.tiny)
    local prev_x, prev_y
    for i = 1, Bench.RUNGS do
      local cx = px0 + (i - 0.5) * cw
      for _, s in ipairs(l.rungs[i] or {}) do
        G.setColor(0.55, 0.65, 0.75, 0.6)
        G.circle("fill", cx, py(s[key]), 1.6)
      end
      local m = means[i]
      if m then
        local my = py(m[key])
        G.setColor(1, 0.85, 0.4)
        G.circle("fill", cx, my, 3)
        if prev_x then
          G.line(prev_x, prev_y, cx, my)
          -- The step from the rung below: small numbers mean a flat spot.
          text(dfmt(m[key] - means[i - 1][key]), cx - cw / 2 - 9, py1 + 3, WHITE, Fonts.tiny)
        end
        prev_x, prev_y = cx, my
      else
        prev_x, prev_y = nil, nil
      end
    end
  end
  text("step", x + 6, py1 + 3, GREY, Fonts.tiny)
  for i = 1, Bench.RUNGS do
    text(tostring(i), px0 + (i - 0.5) * cw - (i > 9 and 5 or 2), py1 + 16, GREY, Fonts.tiny)
  end
end

function Bench:draw_ladder()
  local r = self.rifle
  local l = self:ladder()
  local means = Bench.rung_means(l)
  -- The paper: every round, numbered by its rung.
  local PPI = 42
  local x, y, w, h = 20, 58, 192, 300
  local cx, cy = paper_sheet(x, y, w, h, PPI)
  local rad = math.max(2, r.dia * PPI / 2 * 0.8)
  if l then
    for i = 1, Bench.RUNGS do
      for k, s in ipairs(l.rungs[i] or {}) do
        local px = U.clamp(cx + s.x * PPI, x + 5, x + w - 16)
        local py = U.clamp(cy - s.y * PPI, y + 5, y + h - 20)
        local on = (i == self.rung)
        hole(px, py, rad, on)
        if k == #l.rungs[i] then
          text(tostring(i), px + rad + 2, py - 5, on and { 0.05, 0.2, 0.75 } or { 0.3, 0.26, 0.22 }, Fonts.tiny)
        end
      end
    end
  end
  text(U.metric() and "squares 2.5 cm" or "1 in squares", x + 6, y + h - 15, { 0.3, 0.28, 0.24 }, Fonts.tiny)

  chart(self, l, means, "v", 58, 162, "VELOCITY (" .. (U.metric() and "m/s" or "fps") .. ") BY CHARGE STEP",
    function(v) return string.format("%.0f", U.metric() and v * FPS or v) end,
    function(d) return U.metric() and string.format("%+.1f", d * FPS) or string.format("%+.0f", d) end)
  chart(self, l, means, "y", 224, 134, "HEIGHT ON PAPER (" .. (U.metric() and "cm" or "in") .. ")",
    function(v) return string.format("%+.1f", U.metric() and v * 2.54 or v) end,
    function(d) return (string.format("%+.1f", U.metric() and d * 2.54 or d):gsub("^([+-])0%.", "%1.")) end)

  panel(20, 364, 600, 84)
  if not self:can_ladder() then
    text(self:rimfire() and "Rimfire ammunition has no powder charge to work up." or
      "This rifle has a saved load. Edit it in the workshop and set a powder charge to ladder it.", 32, 376, GREY)
    return
  end
  local case = Load.case(r.hand.case)
  local c = Load.MIN + self.rung - 1
  local m = means[self.rung]
  local line = string.format("Step %d: %s (%s)", self.rung, Load.grains_text(case, r.mass, c),
    Load.pressure_name(Load.pressure_steps({ charge = c, seat = r.hand.seat })))
  if m then
    line = line .. string.format("   %d round%s, avg %s, height %s", m.n, m.n == 1 and "" or "s", vel(m.v), len(m.y))
  end
  text(line, 32, 371, AMBER)
  text(string.format("Seating %s   %d full pass%s on paper   D-pad left/right picks the charge you load.",
    seat_text(r.hand.seat), l and l.passes or 0, (l and l.passes == 1) and "" or "es"), 32, 389)
  text("A node is a flat spot: speed and height hardly move from one step to the next.", 32, 407, GREY)
  text(I.prompt(string.format("{a} starts a pass of %d rounds. More passes average out the noise.", Bench.RUNGS)), 32, 425, GREY)
end

function Bench:draw()
  G.setColor(UI.bg)
  G.rectangle("fill", 0, 0, 640, 480)
  text("Bench", 20, 6, AMBER, Fonts.big)
  text(self.rifle.name or "(unsaved build)", 104, 13, WHITE, Fonts.medium)
  local tabs = { { "group", "5-shot group" }, { "ladder", "Ladder test" } }
  for i, t in ipairs(tabs) do
    local x = 20 + (i - 1) * 118
    local on = self.test == t[1]
    G.setColor(on and UI.gold or UI.panel)
    G.rectangle("fill", x, 34, 110, 19, 4, 4)
    text(t[2], x + 14, 37, on and UI.dark or GREY, Fonts.medium)
  end
  if self.msg and self.msg_t > 0 then
    text(self.msg, 266, 38, UI.mint)
  elseif self.string then
    text(string.format("Firing: round %d of %d", self.string.i, #self.string.shots), 266, 38, UI.gold)
  end
  if self.test == "group" then self:draw_group() else self:draw_ladder() end
  text(I.prompt("{a} / {fire} Run    {zoomout} / {zoomin} Page    {move} Adjust    {x} Fresh paper    {b} Back"), 20, 457, GREY)
end

return Bench
