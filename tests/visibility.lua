-- Checks that every target can be seen from the firing point (the line of
-- sight to its centre clears the ground by at least 0.5 m).
package.path = "./?.lua;" .. package.path
local U = require("src.util"); U.settings = {units="yd_mil"}
local D = require("src.data"); local W = require("src.world")
love = love or { graphics = {} }
local Scope = require("src.scope")
local bad = 0
for _, v in ipairs(D.venues) do
  for seed = 1, 5 do
    local w = W.new(v, seed)
    -- Terrain clearance alone missed Prairie T10 obscuring T5. Check
    -- screen space too, including space for the number tags at 640x480.
    if v.id == "prairie" then
      local pixels = Scope.ppr(5)
      local t5 = w.targets[5]
      for _, other in ipairs(w.targets) do
        if other ~= t5 then
          local span = other.motion and math.atan(other.motion.amp / other.dist) or 0
          local gap = math.abs(t5.bearing - other.bearing) - span
          assert(gap * pixels >= 24, "Prairie T" .. other.n .. " overlaps T5 or its label")
        end
      end
    end
    for _, tg in ipairs(w.targets) do
      local worst, at = math.huge, 0
      for f = 3 / tg.dist, 0.98, 0.0005 do
        local x, y, z = tg.x * f, tg.y * f, tg.z * f
        local c = y - w:ground(x, z)
        if c < worst then worst, at = c, f end
      end
      if worst < math.min(0.5, 0.05 + at * tg.dist * 0.02) then
        bad = bad + 1
        print(string.format("%s seed %d target %d (%.0f m): clearance %.2f m at %.0f m", v.id, seed, tg.n, tg.dist, worst, at * tg.dist))
      end
    end
  end
end
-- A near target's dirt mound is drawn after the targets behind it. Its outer
-- edge must not reach any farther target's face at 10x or 25x.
local function inside(px, py, poly)
  local c, n = false, #poly / 2
  local j = n
  for i = 1, n do
    local xi, yi, xj, yj = poly[2*i-1], poly[2*i], poly[2*j-1], poly[2*j]
    if (yi > py) ~= (yj > py) and px < (xj - xi) * (py - yi) / (yj - yi) + xi then c = not c end
    j = i
  end
  return c
end
local mounds = 0
for _, v in ipairs(D.venues) do
  for seed = 1, 6 do
    local w = W.new(v, seed)
    for _, mag in ipairs({10, 25}) do
      local faces, outlines = {}, {}
      for _, tg in ipairs(w.targets) do faces[tg], outlines[tg] = Scope.target_shapes(w, tg, mag) end
      for _, near in ipairs(w.targets) do
        local poly = outlines[near]
        if poly then
          mounds = mounds + 1
          for _, far in ipairs(w.targets) do
            local f = faces[far]
            if far ~= near and f.d > faces[near].d then
              for i = 0, 4 do for j = 0, 4 do
                if inside(f.x + f.w * i / 4, f.y + f.h * j / 4, poly) then
                  bad = bad + 1
                  print(string.format("%s seed %d %dx: T%d's mound covers T%d", v.id, seed, mag, near.n, far.n))
                  goto next_far
                end
              end end
            end
            ::next_far::
          end
        end
      end
    end
  end
end
assert(mounds > 0, "no mounds were checked")
print(bad == 0 and "all targets visible" or (bad .. " blocked"))
os.exit(bad == 0 and 0 or 1)
