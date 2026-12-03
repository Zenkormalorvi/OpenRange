-- src/groundtex.lua: a seamless ground texture for each venue, made from
-- noise when the venue loads (no image files). It multiplies the terrain's
-- own colour, so it holds only the detail: patches, grass streaks, grit,
-- strata, ripples. The terrain mesh maps it onto the ground in world
-- metres, so it foreshortens with perspective and mipmaps smooth it out
-- into the distance.
local U = require("src.util")

local T = {}
local cache = {}
local floor, sin, cos, pi = math.floor, math.sin, math.cos, math.pi

T.SIZE = 256

-- World metres covered by one repeat of the texture.
T.TILE = { prairie = 18, canyon = 26, desert = 26, alpine = 18 }

-- Seamless value noise on a px-by-py lattice, x and y in [0, 1).
local function make_noise(px, py, seed)
  local rng = U.rng(seed)
  local lat = {}
  for i = 0, px * py - 1 do lat[i] = rng.next() * 2 - 1 end
  return function(x, y)
    local fx, fy = x * px, y * py
    local ix, iy = floor(fx), floor(fy)
    local tx, ty = fx - ix, fy - iy
    tx = tx * tx * (3 - 2 * tx)
    ty = ty * ty * (3 - 2 * ty)
    local x0, x1 = ix % px, (ix + 1) % px
    local y0, y1 = iy % py, (iy + 1) % py
    local a, b = lat[y0 * px + x0], lat[y0 * px + x1]
    local c, d = lat[y1 * px + x0], lat[y1 * px + x1]
    return (a + (b - a) * tx) * (1 - ty) + (c + (d - c) * tx) * ty
  end
end

-- What each venue's ground is made of. patch/fine: size of the broad and
-- fine variation; streak: grass blades (lattice cells across, along);
-- fleck: share of texels that are grit; ripple: sand ripples; tint: how far
-- the colour wanders between two hues (a, b are RGB multipliers).
local STYLES = {
  prairie = { patch = 0.11, fine = 0.07, streak = 0.13, streak_p = { 112, 14 }, fleck = 0.012, fleck_dark = 0.78,
    tint = 0.10, hue_a = { 0.94, 1.04, 0.92 }, hue_b = { 1.10, 1.0, 0.82 } },
  canyon = { patch = 0.14, fine = 0.12, streak = 0.0, streak_p = { 40, 40 }, fleck = 0.05, fleck_dark = 0.72,
    tint = 0.09, hue_a = { 1.05, 0.98, 0.93 }, hue_b = { 0.92, 0.96, 1.02 }, strata = 0.02 },
  desert = { patch = 0.08, fine = 0.09, streak = 0.0, streak_p = { 96, 16 }, fleck = 0.035, fleck_dark = 0.8,
    tint = 0.06, hue_a = { 1.04, 1.0, 0.94 }, hue_b = { 0.96, 0.98, 1.04 }, ripple = 0.03 },
  alpine = { patch = 0.14, fine = 0.10, streak = 0.09, streak_p = { 96, 14 }, fleck = 0.03, fleck_dark = 0.7,
    fleck_light = 0.02, tint = 0.10, hue_a = { 0.92, 1.04, 0.92 }, hue_b = { 1.04, 1.0, 0.94 } },
}

-- Returns an Image (repeat wrap, mipmapped) or nil if graphics cannot make
-- one (the terrain then falls back to flat colour).
function T.get(venue)
  if cache[venue.id] ~= nil then return cache[venue.id] or nil end
  local ok, img = pcall(function()
    local style = STYLES[venue.id] or STYLES.prairie
    local N = T.SIZE
    local seed = 1000 + #venue.id * 17
    local n_patch = make_noise(4, 4, seed + 1)
    local n_patch2 = make_noise(8, 8, seed + 2)
    local n_mid = make_noise(16, 16, seed + 3)
    local n_fine = make_noise(48, 48, seed + 4)
    local n_grit = make_noise(96, 96, seed + 5)
    local n_streak = make_noise(style.streak_p[1], style.streak_p[2], seed + 6)
    local n_tint = make_noise(5, 5, seed + 7)
    local n_warp = make_noise(6, 6, seed + 8)
    local rng = U.rng(seed + 9)
    local data = love.image.newImageData(N, N)
    for py = 0, N - 1 do
      local y = py / N
      for px = 0, N - 1 do
        local x = px / N
        -- Everything fine is sampled through a warp so no pattern repeats
        -- in straight lines.
        local wx = (x + 0.04 * n_warp(x, y)) % 1
        local wy = (y + 0.04 * n_warp(x + 0.37, y + 0.61)) % 1
        local broad = 0.6 * n_patch(x, y) + 0.4 * n_patch2(x, y)
        local fine = 0.5 * n_mid(wx, wy) + 0.3 * n_fine(wx, wy) + 0.2 * n_grit(x, y)
        local v = 0.86 + style.patch * broad + style.fine * fine + style.streak * n_streak(wx, wy)
        if style.strata then
          v = v + style.strata * sin((y + 0.16 * n_warp(x, y) + 0.1 * n_patch(x, y)) * 2 * pi * 7)
        end
        if style.ripple then
          v = v + style.ripple * sin((y + 0.14 * n_warp(x, y) + 0.06 * n_mid(x, y)) * 2 * pi * 14)
        end
        local r = rng.next()
        if r < style.fleck then
          v = v * style.fleck_dark
        elseif style.fleck_light and r > 1 - style.fleck_light then
          v = v * 1.35
        end
        -- Hue wander between two tints.
        local m = U.clamp(0.5 + 0.5 * n_tint(x, y) * 1.6, 0, 1) * style.tint * 3.3
        local a, b = style.hue_a, style.hue_b
        local tr = 1 + ((a[1] + (b[1] - a[1]) * m) - 1) * 1
        local tg = 1 + ((a[2] + (b[2] - a[2]) * m) - 1) * 1
        local tb = 1 + ((a[3] + (b[3] - a[3]) * m) - 1) * 1
        data:setPixel(px, py, U.clamp(v * tr, 0, 1), U.clamp(v * tg, 0, 1), U.clamp(v * tb, 0, 1), 1)
      end
    end
    local im = love.graphics.newImage(data, { mipmaps = true })
    im:setWrap("repeat", "repeat")
    im:setFilter("linear", "linear")
    if im.setMipmapFilter then pcall(im.setMipmapFilter, im, "linear") end
    return im
  end)
  cache[venue.id] = ok and img or false
  return ok and img or nil
end

-- The texture averages about 0.86 (so detail can brighten a little as well
-- as darken); the mesh colours are scaled by this to compensate.
T.GAIN = 1 / 0.86

return T
