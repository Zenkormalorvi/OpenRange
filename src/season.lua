-- src/season.lua: a season of six events against five named rivals.
--
-- The rivals shoot your rifle, your targets, in your weather. What sets them
-- apart is how steady they hold, how well they call the wind and how they
-- cope off a prop. Their scores come from the same solver you shoot with:
-- every round is aimed with their errors and tested against the target.
local B = require("ob.ballistics")
local U = require("src.util")
local D = require("src.data")
local S = require("src.shot")
local Targets = require("src.targets")
local Prs = require("src.prs")

local Season = {}
local MPH = B.MPS_PER_MPH

Season.POINTS = { 10, 7, 5, 3, 2, 1 } -- championship points by finishing place
Season.BONUS = { 30, 15, 8 }          -- career points for a season's top three
Season.MIN_FPS = 1800                 -- slower rifles are not allowed in
-- The rivals get the same help you do. For each wobble setting: k is the
-- share of the wobble and tilt that is left, hold what it does to a hold.
Season.WOBBLE = { real = { k = 1, hold = 1 }, low = { k = 0.5, hold = 0.95 }, off = { k = 0, hold = 0.8 } }

-- hold: how far (mil, per axis) a shot strays from where they meant it, lying
-- down; wind: their wind call error (mph); props: how much a bad position adds
-- (1 = ordinary); tilt: the share of a prop's tilt they fail to take out;
-- swing: how much they vary from day to day; grow: how much of their wind
-- error is gone by the last event.
Season.RIVALS = {
  { id = "voss", name = "Maren Voss", note = "Reads wind like print. Less happy off the props.",
    hold = 0.12, wind = 0.8, props = 1.2, tilt = 0.30, swing = 0.10 },
  { id = "calloway", name = "Dutch Calloway", note = "Forty seasons of steady hands. Guesses at the wind.",
    hold = 0.08, wind = 1.5, props = 0.8, tilt = 0.30, swing = 0.10 },
  { id = "hartigan", name = "Nell Hartigan", note = "Lives on the barricades. Level on any roof.",
    hold = 0.12, wind = 1.2, props = 0.2, tilt = 0.08, swing = 0.15 },
  { id = "reyes", name = "Tomas Reyes", note = "Brilliant one day, nowhere the next.",
    hold = 0.11, wind = 1.1, props = 0.8, tilt = 0.30, swing = 0.55 },
  { id = "sandoval", name = "Ike Sandoval", note = "First season out, and learning fast.",
    hold = 0.18, wind = 2.5, props = 1.0, tilt = 0.50, swing = 0.20, grow = 0.6 },
}

Season.EVENTS = {
  { name = "Prairie Opener", short = "Opener", venue = "prairie", pos = "prone", rounds = 8, time = 200,
    info = "Eight rounds, lying down. A gentle start." },
  { name = "Canyon Switch", short = "Switch", venue = "canyon", pos = "prone", rounds = 8, time = 200, front = true,
    info = "Eight rounds in a wind that will not hold. A front is due." },
  { name = "Prairie Props", venue = "prairie", prs = true },
  { name = "Thin Air", short = "Thin Air", venue = "alpine", pos = "barricade", rounds = 8, time = 200,
    info = "Eight rounds off the barricade, across the high valley." },
  { name = "Mojave Heat", short = "Heat", venue = "desert", pos = "prone", rounds = 8, time = 220, front = true,
    movers = true, heat = 1.3, info = "Eight rounds in the mirage. One target may be walking." },
  { name = "Canyon Final", venue = "canyon", prs = true },
}

function Season.format(ev)
  if ev.prs then return "PRS course, " .. Prs.rounds() .. " rounds" end
  return ev.rounds .. " rounds, " .. D.position_by_id(ev.pos).name:lower()
end

function Season.new(rifle_id, seed, n)
  return { n = n or 1, rifle = rifle_id, seed = math.floor(seed or 1) % 2147483646, results = {} }
end

local function whole(v, lo, hi) return type(v) == "number" and v == math.floor(v) and v >= lo and v <= hi end

-- A season read from a save file, or nil if it cannot be trusted. Results
-- after the first bad one are dropped.
function Season.sanitize(s)
  if type(s) ~= "table" or type(s.rifle) ~= "string" or not whole(s.seed, 0, 2147483646) then return nil end
  local out = { n = whole(s.n, 1, 100000) and s.n or 1, rifle = s.rifle, seed = s.seed, results = {} }
  local o = s.open
  if type(o) == "table" and whole(o.k, 1, #Season.EVENTS) and whole(o.you, 0, 100000) and type(o.r) == "table" then
    local field = {}
    for i = 1, #Season.RIVALS do field[i] = whole(o.r[i], 0, 100000) and o.r[i] or 0 end
    out.open = { k = o.k, you = o.you, r = field }
  end
  if type(s.results) ~= "table" then return out end
  for k = 1, #Season.EVENTS do
    local r = s.results[k]
    if type(r) ~= "table" or not whole(r.you, 0, 100000) or type(r.r) ~= "table" then break end
    local scores = {}
    for i = 1, #Season.RIVALS do
      if not whole(r.r[i], 0, 100000) then return out end
      scores[i] = r.r[i]
    end
    out.results[k] = { you = r.you, r = scores }
  end
  return out
end

function Season.over(s) return #s.results >= #Season.EVENTS end
function Season.next_event(s) if not Season.over(s) then return #s.results + 1 end end
function Season.event_seed(s, k) return (s.seed + k * 7919) % 2147483646 end

-- The season's rifle among those the player has, or nil if it is gone.
function Season.rifle(app, s)
  for _, r in ipairs(app:all_rifles()) do if r.id == s.rifle then return r end end
end

function Season.fits(rifle) return D.book_mv(rifle) >= Season.MIN_FPS end

-- Everybody's finishing place in one event. Entry 0 is the player, 1.. the
-- rivals; equal scores share the better place.
function Season.places(res)
  local all = { [0] = res.you }
  for i, v in ipairs(res.r) do all[i] = v end
  local out = {}
  for i = 0, #res.r do
    local p = 1
    for j = 0, #res.r do if all[j] > all[i] then p = p + 1 end end
    out[i] = p
  end
  return out
end

-- The table: best first. Level on points, more wins is ahead, then more
-- points scored, then you.
function Season.standings(s, through)
  local rows = { [1] = { i = 0, name = "You", you = true, pts = 0, wins = 0, total = 0 } }
  for i, rv in ipairs(Season.RIVALS) do rows[i + 1] = { i = i, name = rv.name, pts = 0, wins = 0, total = 0 } end
  for k = 1, through or #s.results do
    local res = s.results[k]
    local places = Season.places(res)
    for _, row in ipairs(rows) do
      local p = places[row.i]
      row.pts = row.pts + Season.POINTS[p]
      if p == 1 then row.wins = row.wins + 1 end
      row.total = row.total + (row.i == 0 and res.you or res.r[row.i])
    end
  end
  table.sort(rows, function(a, b)
    if a.pts ~= b.pts then return a.pts > b.pts end
    if a.wins ~= b.wins then return a.wins > b.wins end
    if a.total ~= b.total then return a.total > b.total end
    return a.i < b.i
  end)
  return rows
end

function Season.place(s)
  for p, row in ipairs(Season.standings(s)) do if row.you then return p end end
end

-- Adds event k's result. False if the season has moved on (nothing changes).
function Season.add(s, k, you, rivals)
  if k ~= #s.results + 1 or k > #Season.EVENTS then return false end
  local r = {}
  for i = 1, #Season.RIVALS do r[i] = rivals[i] or 0 end
  s.results[k] = { you = math.max(0, math.floor(you)), r = r }
  s.open = nil
  return true
end

local ORDINAL = { "1st", "2nd", "3rd", "4th", "5th", "6th" }
function Season.ordinal(p) return ORDINAL[p] or (tostring(p) .. "th") end

---------------------------------------------------------------------------
-- Follow the next competitor up the table. The leader follows second place.
local function rival_gap(rows, rival_id)
  local place
  for i, row in ipairs(rows) do if row.you then place = i; break end end
  local rival_place = place == 1 and 2 or place - 1
  if rival_id then
    for i, row in ipairs(rows) do if row.i == rival_id then rival_place = i; break end end
  end
  local rival = rows[rival_place]
  return rival, rows[place].pts - rival.pts, rival_place, place
end

function Season.rival_story(s, rows)
  local n = #s.results
  if n == 0 then return end
  local rival, gap, p = rival_gap(rows)
  local next_up
  if gap == 0 then
    next_up = string.format("Level with %s (%s) on points.", rival.name, Season.ordinal(p))
  elseif gap < 0 then
    next_up = string.format("%d pts behind %s in %s.", -gap, rival.name, Season.ordinal(p))
  else
    next_up = string.format("Leading %s by %d pts.", rival.name, gap)
  end
  if n == 1 then return next_up end
  local old, before, rival_before, you_before = rival_gap(Season.standings(s, n - 1))
  local _, after, rival_now, you_now = rival_gap(rows, old.i)
  local change = after - before
  local progress
  if you_before > rival_before and you_now < rival_now then
    progress = "You passed " .. old.name .. "."
  elseif you_before < rival_before and you_now > rival_now then
    progress = old.name .. " passed you."
  elseif change == 0 then
    progress = "Gap to " .. old.name .. " unchanged."
  else
    progress = string.format("You %s %d pts %s %s.", change > 0 and "gained" or "lost", math.abs(change),
      change > 0 and "on" or "to", old.name)
  end
  return next_up, progress
end

-- The rivals' shooting.
---------------------------------------------------------------------------

-- The help in the settings, as { wobble =, forgiving = }. Given what an event
-- has already had, keeps whichever helps more, so switching part way through
-- gains nothing.
function Season.help(settings, had)
  local w = Season.WOBBLE[settings.sway] and settings.sway or "real"
  local f = settings.forgiving == true
  if had then
    if Season.WOBBLE[had.wobble].k < Season.WOBBLE[w].k then w = had.wobble end
    f = f or had.forgiving
  end
  return { wobble = w, forgiving = f }
end

-- What each error does at one target (all angles in mil).
local function sensitivity(range, tg)
  local rifle, world, settings = range.rifle, range.world, range.settings
  local pitch = math.atan(tg.y / math.sqrt(tg.x ^ 2 + tg.z ^ 2))
  local base = S.solve(rifle, world, settings, tg.dist, pitch, 0, 0, tg.bearing)
  local windy = S.solve(rifle, world, settings, tg.dist, pitch, 0, 10 * MPH, tg.bearing)
  local mv = rifle.mv
  rifle.mv = mv + 5
  local fast = S.solve(rifle, world, settings, tg.dist, pitch, 0, 0, tg.bearing)
  rifle.mv = mv
  if not (base and windy and fast) then return false end
  return {
    elev = base.elev + rifle.zero_e * 1000,
    wind10 = math.abs(windy.drift - base.drift),
    mv = math.abs(fast.elev - base.elev) / 5,
  }
end

-- Each rival's score in event k, shot on this range's targets: points (one a
-- hit on a PRS course). The same season, rifle and help give the same scores.
function Season.field(range, k, help)
  help = help or Season.help(range.settings)
  local wob = Season.WOBBLE[help.wobble]
  local grow = help.forgiving and 1.3 or 1
  local st_list = range.match.stages
  local prs = range.mode == "prs"
  local rifle = range.rifle
  local prec = rifle.precision * (rifle.stab_k or 1) * 1000
  local seen = {}
  local out = {}
  local seed = Season.event_seed(range.season, k)
  for i, rv in ipairs(Season.RIVALS) do
    local rng = U.rng(seed * 31 + i * 977)
    for _ = 1, 8 do rng.next() end
    local g = rng.gauss
    local day = math.exp(g() * rv.swing)
    local wind = rv.wind * (1 - (rv.grow or 0) * (k - 1) / (#Season.EVENTS - 1)) * day
    local score = 0
    for _, st in ipairs(st_list) do
      for n, t in ipairs(st.seq) do
        local tg = range.world.targets[t]
        if seen[t] == nil then seen[t] = sensitivity(range, tg) end
        local s = seen[t]
        local pos = D.position_by_id(st.legs and st.legs[Prs.leg_of(st, n)].pos or st.pos)
        local hold = rv.hold * wob.hold * day * (1 + (pos.sway - 1) * 0.35 * rv.props * wob.k)
        local up = g() * hold + g() * prec
        local right = g() * hold + g() * prec
        local lean = math.rad((pos.tilt or 0) * rv.tilt + g() * 0.25 * pos.cant) * wob.k
        local gust = g()
        if s then
          up = up + g() * rifle.mv_sd * s.mv
          right = right + gust * wind / 10 * s.wind10 + s.elev * math.sin(lean)
          if tg.motion then right = right + g() * tg.motion.speed * 0.2 / tg.dist * 1000 end
          local hit = Targets.test(tg, right * tg.dist / 1000, up * tg.dist / 1000, grow)
          if hit and hit.counts ~= false then
            score = score + (prs and 1 or Targets.points(tg.dist, hit.zone))
          end
        end
      end
    end
    out[i] = score
  end
  return out
end

return Season
