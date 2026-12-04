-- src/prs.lua: PRS-style courses: short timed stages shot from awkward
-- positions, moving between them against the clock. One point a hit.
local D = require("src.data")

local Prs = {}
Prs.MOVE = 5       -- seconds to get from one position to the next
Prs.SETTLE = 4     -- seconds for the extra wobble of arriving to die away
Prs.BADGE_HITS = 12
Prs.MAX_YD = 1350  -- nobody shoots a prop stage much farther than this

-- Each leg: a position and, round by round, how far out the target is as a
-- share of the targets this rifle can reach (0 nearest, 1 farthest).
Prs.course = {
  { name = "Barricade", time = 105, where = "Barricade: high, mid, low",
    info = "Three heights on one barricade, two rounds at each.",
    legs = { { pos = "bar_high", at = { 0.15, 0.15 } }, { pos = "bar_mid", at = { 0.15, 0.15 } }, { pos = "bar_low", at = { 0.45, 0.45 } } } },
  { name = "Rooftop", time = 105, where = "Rooftop, then tank trap",
    info = "A pitched roof tips the rifle over. Watch the bubble.",
    legs = { { pos = "rooftop", at = { 0.3, 0.3, 0.55, 0.55 } }, { pos = "tank", at = { 0.35, 0.35 } } } },
  { name = "Rope and Tires", time = 120, where = "Tires, rope, then prone",
    info = "A bouncy rest, a swinging one, then a long pair lying down.",
    legs = { { pos = "tires", at = { 0.4, 0.4 } }, { pos = "rope", at = { 0.2, 0.2 } }, { pos = "prone", at = { 0.8, 0.8 } } } },
}

-- Mojave has few plates near enough to shoot off a prop, and its nearest is a
-- big one, so spread over the course as above it was far the easiest. It gets
-- its own targets: leg by leg as above, and a smaller plate let in.
Prs.venues = {
  desert = {
    min_mil = 0.34, -- lets in the 10 in plate at 800 yd
    at = {
      { { 0, 0 }, { 0.33, 0.33 }, { 0.67, 0.67 } },
      { { 0.33, 0.33, 0.67, 0.67 }, { 0.33, 0.33 } },
      { { 0.67, 0.67 }, { 0.33, 0.33 }, { 1, 1 } },
    },
  },
}

-- Targets fit for shooting off a prop: still, in reach, not too small.
function Prs.pool(world, reach)
  local own = Prs.venues[world.venue.id]
  local function collect(min_mil)
    local pool = {}
    for i, tg in ipairs(world.targets) do
      if tg.dist <= reach * 0.97 and tg.dist <= Prs.MAX_YD * 0.9144 and not tg.motion and tg.kind ~= "popper"
        and math.min(tg.w, tg.h) / tg.dist * 1000 >= min_mil then pool[#pool + 1] = i end
    end
    table.sort(pool, function(a, b) return world.targets[a].dist < world.targets[b].dist end)
    return pool
  end
  local pool = collect(own and own.min_mil or 0.35)
  if #pool < 3 then pool = collect(0) end
  if #pool == 0 then pool = { 1 } end
  return pool
end

-- The course laid out on a venue, as match stages. seq = target numbers in
-- firing order; legs = { { pos =, from = first round } }.
function Prs.stages(world, reach)
  local pool = Prs.pool(world, reach)
  local own = Prs.venues[world.venue.id]
  local out = {}
  for ci, c in ipairs(Prs.course) do
    local st = { name = c.name, time = c.time, info = c.info, where = c.where, pos = c.legs[1].pos, seq = {}, legs = {} }
    for li, leg in ipairs(c.legs) do
      st.legs[#st.legs + 1] = { pos = leg.pos, from = #st.seq + 1 }
      for _, at in ipairs(own and own.at[ci][li] or leg.at) do st.seq[#st.seq + 1] = pool[1 + math.floor(at * (#pool - 1) + 0.5)] end
    end
    out[#out + 1] = st
  end
  return out
end

function Prs.rounds()
  local n = 0
  for _, c in ipairs(Prs.course) do for _, leg in ipairs(c.legs) do n = n + #leg.at end end
  return n
end

-- Which leg round number i of a stage belongs to.
function Prs.leg_of(st, i)
  local k = 1
  for n, leg in ipairs(st.legs) do if i >= leg.from then k = n end end
  return k
end

-- Rounds still to fire from the leg that round i is in.
function Prs.left_here(st, i)
  local k = Prs.leg_of(st, i)
  local stop = st.legs[k + 1] and st.legs[k + 1].from or (#st.seq + 1)
  return math.max(0, stop - i)
end

function Prs.pos_name(id) return D.position_by_id(id).name end

return Prs
