-- src/mirage.lua: heat shimmer seen through glass. Warm air climbs off the
-- ground and the wind carries it: standing up and boiling in a calm, leaning
-- downwind as the wind picks up, lying nearly flat in a strong one.
local U = require("src.util")

local G = love.graphics
local sin, cos = math.sin, math.cos
local atan2 = math.atan2 or math.atan

local M = {}
M.__index = M

M.RISE = 1.6 -- m/s the warm air climbs
M.MAX = 96

-- Where each streak starts (shares of the box), its phase and its pace.
local seeds = {}
do
  local r = U.rng(4177)
  for _ = 1, 4 do r.next() end
  for i = 1, M.MAX do seeds[i] = { r.next(), r.next(), r.range(0, 6.28), r.range(0.75, 1.25) } end
end

-- How far the shimmer leans from upright (radians, + to the right) in a
-- crosswind of `cross` m/s blowing to the right.
function M.lean(cross) return atan2(cross, M.RISE) end

-- The crosswind (m/s, + blowing to the right) in the zone at distance `dist`,
-- seen along bearing `yaw`.
function M.crosswind(world, yaw, dist)
  local zn = world:zone_at(dist)
  return -zn.wx * sin(yaw) + zn.wz * cos(yaw)
end

-- How strongly it shows, 0..about 1: more over hot ground, and a hard wind
-- tears it apart.
function M.strength(world, cross)
  local heat = (world.venue.mirage or 0.5) * U.clamp((world.temp - 263) / 35, 0.1, 1.2)
  return heat * U.clamp(1.25 - math.abs(cross) / 9, 0.2, 1)
end

-- Each view keeps its own drift, so a change of wind bends the streaks
-- without making them jump.
function M.new()
  return setmetatable({ ox = 0, oy = 0, t = nil, drawn = 0, lean_now = 0, strength_now = 0 }, M)
end

-- Draws into the box centred (cx, cy) with half sizes hw, hh; `radius` clips
-- to a circle instead. speed = screen pixels per second for 1 m/s.
function M:draw(time, cross, strength, cx, cy, hw, hh, radius, speed, count)
  local dt = self.t and U.clamp(time - self.t, 0, 0.1) or 0
  self.t = time
  local lean = M.lean(cross)
  self.ox = (self.ox + cross * speed * dt) % 100000
  self.oy = (self.oy - M.RISE * speed * dt) % 100000
  self.lean_now, self.strength_now, self.drawn = lean, strength, 0
  if strength < 0.04 then return end
  local ux, uy = sin(lean), -cos(lean)
  local calm = U.clamp(1 - math.abs(cross) / 1.2, 0, 1)
  local half = 9 + 7 * math.abs(ux)
  local amp = 2.2 + 3 * calm
  local alpha = math.min(0.46, 0.42 * strength)
  local w, h = hw * 2, hh * 2
  local r2 = radius and (radius - half) ^ 2
  count = math.min(count or M.MAX, M.MAX)
  G.setLineWidth(1)
  for shade = 1, 2 do
    if shade == 1 then G.setColor(1, 1, 1, alpha) else G.setColor(0.05, 0.07, 0.1, alpha * 0.6) end
    for i = shade, count, 2 do
      local s = seeds[i]
      local x = cx - hw + (s[1] * w + self.ox * s[4]) % w
      local y = cy - hh + (s[2] * h + self.oy * s[4]) % h
      local inside
      if radius then inside = (x - cx) ^ 2 + (y - cy) ^ 2 < r2
      else inside = x - cx > half - hw and cx - x > half - hw and y - cy > half - hh and cy - y > half - hh end
      if inside then
        -- A bent stroke: the middle wriggles across the line of travel.
        local a = amp * sin(time * (4 + 3 * calm) * s[4] + s[3])
        G.line(x - ux * half, y - uy * half, x - uy * a, y + ux * a, x + ux * half, y + uy * half)
        self.drawn = self.drawn + 1
      end
    end
  end
end

return M
