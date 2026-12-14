-- src/scope.lua: the view through a first-focal-plane riflescope.
--
-- Projection: a world point's bearing and elevation relative to the
-- crosshair, times pixels per radian (fine for a field of view of a few
-- degrees). Field of view ~ 370 mil / magnification, a typical 5-25x.
local U = require("src.util")
local Mirage = require("src.mirage")
local Props = require("src.props")
local GroundTex = require("src.groundtex")
local Marker = require("src.campaign_marker")
local G = love.graphics

local atan2 = math.atan2 or math.atan
local sqrt, sin, cos, exp, floor = math.sqrt, math.sin, math.cos, math.exp, math.floor

local Scope = { cx = 320, cy = 244, r = 216 }

function Scope.half_fov(mag) return (185 / mag) / 1000 end
function Scope.ppr(mag) return Scope.r / Scope.half_fov(mag) end

local cam = { yaw = 0, pitch = 0, ppr = 1, light = { 1, 1, 1 }, warm = 0, low = false }

local function proj(x, y, z)
  local hd = sqrt(x * x + z * z)
  local az = atan2(z, x)
  local el = atan2(y, hd)
  return Scope.cx + (az - cam.yaw) * cam.ppr, Scope.cy - (el - cam.pitch) * cam.ppr, hd
end
Scope.proj = proj

local function mix(a, b, t)
  return a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t, a[3] + (b[3] - a[3]) * t
end

local function in_view(sx, sy, margin)
  local dx, dy = sx - Scope.cx, sy - Scope.cy
  local m = Scope.r + (margin or 0)
  return dx * dx + dy * dy < m * m
end

---------------------------------------------------------------------------
-- Scenery
---------------------------------------------------------------------------

local function draw_clouds(world, time)
  local clouds = world.clouds
  if not clouds then return end
  local hf = Scope.half_fov(cam.mag) * 1.2
  local L = cam.light
  for _, c in ipairs(clouds) do
    local az = c.az + time * c.speed
    local span = c.span
    if math.abs(az - cam.yaw) < hf + span then
      local sx = Scope.cx + (az - cam.yaw) * cam.ppr
      local sy = Scope.cy - (c.el - cam.pitch) * cam.ppr
      local rx = span * cam.ppr
      if sy > Scope.cy - Scope.r - rx and sy < Scope.cy + Scope.r then
        -- Grey underside, then bright lumps on top.
        G.setColor(0.72 * L[1], 0.76 * L[2], 0.82 * L[3], 0.5)
        G.ellipse("fill", sx, sy + rx * 0.07, rx * 0.95, rx * 0.17)
        for k, lump in ipairs(c.lumps) do
          G.setColor(math.min(1, 0.97 * L[1]), math.min(1, 0.97 * L[2]), math.min(1, 0.98 * L[3]), 0.55)
          G.ellipse("fill", sx + lump[1] * rx, sy - lump[2] * rx, rx * lump[3], rx * lump[3] * 0.34)
        end
      end
    end
  end
end

local function draw_sky(world)
  local v = world.venue
  local top = { v.sky[1] * 0.75, v.sky[2] * 0.8, v.sky[3] * 0.95 }
  local w = cam.warm
  local hor = { 0.85 + 0.12 * w, 0.88 - 0.03 * w, 0.92 - 0.22 * w }
  local y0, y1 = Scope.cy - Scope.r, Scope.cy + Scope.r
  for y = y0, y1, 8 do
    local el = cam.pitch + (Scope.cy - (y + 4)) / cam.ppr
    local t = U.clamp(el / 0.25, 0, 1)
    local r, g, b = mix(hor, top, t ^ 0.6)
    G.setColor(r, g, b)
    G.rectangle("fill", Scope.cx - Scope.r, y, Scope.r * 2, 8)
  end
end

local function draw_ridges(world)
  local v = world.venue
  local hf = Scope.half_fov(cam.mag) * 1.1
  local layers = {
    { d = 22000, amp = 0.05, base = 0.016, k = 6, col = 0.7 },
    { d = 14000, amp = 0.035, base = 0.012, k = 9, col = 0.55 },
    { d = 8000, amp = 0.025, base = 0.004, k = 15, col = 0.4 },
  }
  local bottom = Scope.cy + Scope.r + 2
  for li, L in ipairs(layers) do
    local r, g, b = mix(v.far, { 0.86, 0.89, 0.93 }, L.col)
    G.setColor(r * 0.92 * cam.light[1], g * 0.92 * cam.light[2], b * 0.95 * cam.light[3])
    local n = 20
    local px, py
    for i = 0, n do
      local az = cam.yaw - hf + 2 * hf * i / n
      local h = L.base + L.amp * (0.5 + 0.5 * U.fbm(az * L.k + world.ridge_seed + li * 50, li))
      -- Height of the terrain profile far out also lifts the ridge.
      local el = h + atan2(world:ground(L.d * 0.4, 0), L.d * 0.4) * 0.5
      local sx = Scope.cx + (az - cam.yaw) * cam.ppr
      local sy = Scope.cy - (el - cam.pitch) * cam.ppr
      if px and not (sy > bottom and py > bottom) then
        G.polygon("fill", px, py, sx, sy, sx, bottom, px, bottom)
      end
      px, py = sx, sy
    end
  end
end

local function make_bands(ratio)
  local t, d = {}, 2.5
  while d < 6000 do t[#t + 1] = d; d = d * ratio end
  return t
end
local BANDS_HIGH, BANDS_LOW = make_bands(1.075), make_bands(1.12)
local BANDS = BANDS_HIGH

-- Heights of the band drawn just before (farther away), for shading by
-- slope: ground rising away from the shooter faces the light.
local far_h, far_d = {}, nil

local function draw_band(world, d, idx)
  local v = world.venue
  local hf = Scope.half_fov(cam.mag) * 1.08
  local n = cam.low and 8 or 14
  local bottom = Scope.cy + Scope.r + 2
  local haze = 1 - exp(-d / 5500)
  local sun = world.sun
  local K = 0.9 * (1.35 - sun.el)
  local L = cam.light
  local stripe = (idx % 2 == 0) and 1 or 0.96
  local snow = v.snowline
  local px, py, ph
  local any = false
  local hs = {}
  for i = 0, n do
    local az = cam.yaw - hf + 2 * hf * i / n
    local x, z = d * cos(az), d * sin(az)
    local h = world:ground(x, z)
    hs[i] = h
    local sx = Scope.cx + (az - cam.yaw) * cam.ppr
    local sy = Scope.cy - (atan2(h, d) - cam.pitch) * cam.ppr
    if px and not (sy > bottom and py > bottom) then
      local base = v.grass
      local hh = (h + ph) / 2
      -- Relief: radial slope (towards the light behind the shooter) and
      -- lateral slope (light from the left).
      local gx = 0
      if far_d and far_h[i] then gx = ((far_h[i] + far_h[i - 1]) / 2 - hh) / (far_d - d) end
      local dz = d * 2 * hf / n
      local gz = (h - ph) / dz
      -- Light from the sun: a slope faces it when it falls towards it.
      local lit = -gx * sun.sx - gz * sun.sz
      local shade = stripe * (1 + U.clamp(lit * K, -0.26, 0.3))
      -- Patchy ground: fine variation near the shooter, broad far away.
      local patch = U.noise(az * 120 + idx * 7.3, 5)
      if d < 500 then patch = patch * 0.6 + 0.4 * U.noise(az * 900 + idx * 3.1, 8) end
      shade = shade * (1 + (d < 500 and 0.07 or 0.03) * patch)
      local r, g, b
      if snow and hh > snow + 12 * U.noise(az * 40 + idx, 2) then
        r, g, b = 0.92 * shade, 0.94 * shade, 0.97 * shade
      elseif v.strata then
        local k = 0.9 + 0.1 * sin(hh / 7) + 0.05 * sin(hh / 2.3)
        r, g, b = base[1] * shade * k, base[2] * shade * (k * 0.98), base[3] * shade * k
      else
        r, g, b = base[1] * shade, base[2] * shade, base[3] * shade
      end
      if d < 900 and not snow and not v.strata then
        -- Dry patches among the green.
        local dry = U.clamp(0.5 + 0.8 * U.noise(az * 60 + idx * 1.7, 14), 0, 1) * 0.35
        local lum = (r + g + b) / 3
        r, g, b = r + (lum * 1.15 - r) * dry, g + (lum * 1.0 - g) * dry, b + (lum * 0.7 - b) * dry
      end
      r, g, b = r * L[1], g * L[2], b * L[3]
      local fr, fg, fb = v.far[1] * (1 + 0.1 * cam.warm), v.far[2], v.far[3] * (1 - 0.15 * cam.warm)
      G.setColor(r + (fr - r) * haze, g + (fg - g) * haze, b + (fb - b) * haze)
      G.polygon("fill", px, py, sx, sy, sx, bottom, px, bottom)
      any = true
    end
    px, py, ph = sx, sy, h
  end
  far_h, far_d = hs, d
  return any
end


---------------------------------------------------------------------------
-- Ground as a textured, smoothly shaded mesh. One vertex row per distance
-- band (far edge of that band's ground strip); a strip is drawn between
-- two rows, far to near, interleaved with the scenery. Falls back to the
-- flat polygon bands if the graphics cannot make one.
---------------------------------------------------------------------------

local Ground = { ok = nil }

local function ground_setup(low)
  local key = low and "low" or "high"
  if Ground.key == key and Ground.mesh then return true end
  if Ground.ok == false then return false end
  if not (love.graphics.newMesh and love.graphics.newImage and love.image and love.image.newImageData) then
    Ground.ok = false
    return false
  end
  local ok = pcall(function()
    local bands = low and BANDS_LOW or BANDS_HIGH
    local n = low and 8 or 14
    local nrows = #bands + 1
    local verts = {}
    for i = 1, nrows * (n + 1) do verts[i] = { 0, 0, 0, 0, 1, 1, 1, 1 } end
    local map = {}
    for b = 1, #bands do
      for i = 1, n do
        local far0 = b * (n + 1) + i
        local near0 = (b - 1) * (n + 1) + i
        map[#map + 1] = far0; map[#map + 1] = far0 + 1; map[#map + 1] = near0
        map[#map + 1] = far0 + 1; map[#map + 1] = near0 + 1; map[#map + 1] = near0
      end
    end
    local mesh = love.graphics.newMesh(verts, "triangles", "stream")
    mesh:setVertexMap(map)
    Ground.mesh, Ground.verts, Ground.n, Ground.bands, Ground.key = mesh, verts, n, bands, key
    Ground.h, Ground.miny, Ground.maxy, Ground.dist = {}, {}, {}, {}
    for r = 0, #bands do Ground.h[r] = {} end
    Ground.tex = nil
  end)
  Ground.ok = ok
  return ok
end

local function ground_prepare(world)
  local n, bands, H = Ground.n, Ground.bands, Ground.h
  local nb = #bands
  local ratio = bands[2] / bands[1]
  local hf = Scope.half_fov(cam.mag) * 1.08
  local v = world.venue
  local tex = GroundTex.get(v)
  if tex ~= Ground.tex then
    Ground.mesh:setTexture(tex)
    Ground.tex = tex
  end
  local gain = tex and GroundTex.GAIN or 1
  local S = GroundTex.TILE[v.id] or 20
  local snow = v.snowline
  local sun = world.sun
  local K = 0.9 * (1.35 - sun.el)
  local L = cam.light
  local grass, far = v.grass, v.far
  local dist, az, cz, sz = Ground.dist, {}, {}, {}
  dist[0] = bands[1] / ratio
  for r = 1, nb do dist[r] = bands[r] end
  for i = 0, n do
    az[i] = cam.yaw - hf + 2 * hf * i / n
    cz[i], sz[i] = cos(az[i]), sin(az[i])
  end
  for r = 0, nb do
    local d, row = dist[r], H[r]
    for i = 0, n do row[i] = world:ground(d * cz[i], d * sz[i]) end
  end
  local verts = Ground.verts
  for r = 0, nb do
    local d = dist[r]
    local row, near, farr = H[r], H[r > 0 and r - 1 or r], H[r < nb and r + 1 or r]
    local dn, df = dist[r > 0 and r - 1 or r], dist[r < nb and r + 1 or r]
    local haze = 1 - exp(-d / 5500)
    local miny, maxy = 1e9, -1e9
    for i = 0, n do
      local x, z, h = d * cz[i], d * sz[i], row[i]
      local sx = Scope.cx + (az[i] - cam.yaw) * cam.ppr
      local sy = Scope.cy - (atan2(h, d) - cam.pitch) * cam.ppr
      if sy < miny then miny = sy end
      if sy > maxy then maxy = sy end
      local vt = verts[r * (n + 1) + i + 1]
      vt[1], vt[2], vt[3], vt[4] = sx, sy, z / S, x / S
      -- Slope of the ground in each direction, for the sun's light.
      local gx = (df ~= dn) and (farr[i] - near[i]) / (df - dn) or 0
      local i0, i1 = (i > 0) and i - 1 or i, (i < n) and i + 1 or i
      local gz = (row[i1] - row[i0]) / math.max(0.01, d * (az[i1] - az[i0]))
      local shade = 1 + U.clamp((-gx * sun.sx - gz * sun.sz) * K, -0.26, 0.3)
      local n1 = U.noise(x / 140 + z / 55, 5)
      local n2 = U.noise(z / 90 - x / 230, 9)
      shade = shade * (1 + 0.05 * n1)
      local cr, cg, cb
      if snow and h > snow + 12 * U.noise(x / 50 + z / 30, 2) then
        cr, cg, cb = 0.92, 0.94, 0.97
      elseif v.strata then
        local k = 0.9 + 0.1 * sin(h / 7) + 0.05 * sin(h / 2.3)
        cr, cg, cb = grass[1] * k, grass[2] * k * 0.98, grass[3] * k
      else
        cr, cg, cb = grass[1], grass[2], grass[3]
        if d < 1400 then
          local dry = U.clamp(0.5 + 0.8 * n2, 0, 1) * 0.35
          local lum = (cr + cg + cb) / 3
          cr, cg, cb = cr + (lum * 1.15 - cr) * dry, cg + (lum - cg) * dry, cb + (lum * 0.7 - cb) * dry
        end
      end
      cr, cg, cb = cr * shade * L[1], cg * shade * L[2], cb * shade * L[3]
      local fr, fg, fb = far[1] * (1 + 0.1 * cam.warm), far[2], far[3] * (1 - 0.15 * cam.warm)
      cr, cg, cb = cr + (fr - cr) * haze, cg + (fg - cg) * haze, cb + (fb - cb) * haze
      vt[5], vt[6], vt[7] = math.min(1, cr * gain), math.min(1, cg * gain), math.min(1, cb * gain)
    end
    Ground.miny[r], Ground.maxy[r] = miny, maxy
  end
  Ground.mesh:setVertices(verts)
end

local function ground_draw(b)
  local lo = math.min(Ground.miny[b], Ground.miny[b - 1])
  local hi = math.max(Ground.maxy[b], Ground.maxy[b - 1])
  if lo > Scope.cy + Scope.r + 4 or hi < Scope.cy - Scope.r - 4 then return end
  local n = Ground.n
  Ground.mesh:setDrawRange((b - 1) * 6 * n + 1, 6 * n)
  G.setColor(1, 1, 1, 1)
  G.draw(Ground.mesh)
end

local function draw_scrub(world, s)
  local sx, sy, d = proj(s.x, s.y, s.z)
  if not in_view(sx, sy, 30) then return end
  local px = s.s / d * cam.ppr
  -- Too small to see, or so close it would be a blur at this power.
  if px < 0.6 or px > 28 then return end
  local haze = 1 - exp(-d / 7000)
  local v = world.venue
  if not cam.low and px > 1.5 then
    -- Shadow thrown away from the sun (sideways on screen).
    local sun = world.sun
    local len = sun.shadow * (0.5 + 0.5 * s.s)
    G.setColor(0, 0, 0, 0.2 * (1 - haze))
    G.ellipse("fill", sx - sun.sz * len * px * 0.9, sy + px * 0.02 - sun.sx * px * 0.12, px * (0.6 + 0.7 * math.abs(sun.sz) * len), px * 0.16)
  end
  if s.rock then
    local c = 0.55 * s.shade
    G.setColor(c + (v.far[1] - c) * haze, c + (v.far[2] - c) * haze, c * 0.95 + (v.far[3] - c) * haze)
    G.ellipse("fill", sx, sy - px * 0.25, px * 0.7, px * 0.35)
    if px > 3 then
      local sun = world.sun
      G.setColor(math.min(1, (c + 0.12) * 1.0), math.min(1, c + 0.12), math.min(1, c + 0.1), 0.55 * (1 - haze))
      G.ellipse("fill", sx + sun.sz * px * 0.2, sy - px * 0.42, px * 0.4, px * 0.18)
    end
  else
    local g = v.grass
    local r, gg, b = g[1] * 0.55 * s.shade, g[2] * 0.62 * s.shade, g[3] * 0.45 * s.shade
    G.setColor(r + (v.far[1] - r) * haze, gg + (v.far[2] - gg) * haze, b + (v.far[3] - b) * haze)
    G.ellipse("fill", sx, sy - px * 0.4, px * 0.6, px * 0.45)
    if px > 3 then
      local sun = world.sun
      G.setColor(math.min(1, r * 1.35 + 0.05), math.min(1, gg * 1.35 + 0.05), math.min(1, b * 1.25), 0.55 * (1 - haze))
      G.ellipse("fill", sx + sun.sz * px * 0.22, sy - px * 0.58, px * 0.38, px * 0.24)
    end
  end
end

-- Cardboard silhouette: body plus head, with the scoring zones inked on.
local function draw_silhouette(px, py, w, h, tg)
  local hw, hh = w / 2, h / 2
  G.setColor(0.80, 0.68, 0.46)
  G.polygon("fill", px - hw, py + hh, px + hw, py + hh, px + hw, py - hh * 0.3,
    px + hw * 0.616, py - hh * 0.62, px - hw * 0.616, py - hh * 0.62, px - hw, py - hh * 0.3)
  G.rectangle("fill", px - hw * 0.3, py - hh, hw * 0.6, hh * 0.38 + 0.5)
  if w > 9 then
    G.setColor(0.45, 0.32, 0.18, 0.85)
    G.setLineWidth(1)
    -- C zone and A zones.
    G.rectangle("line", px - hw * 0.62, py - hh * 0.6, hw * 1.24, hh * 1.3)
    G.rectangle("line", px - hw * 0.33, py - hh * 0.55, hw * 0.66, hh * 0.8)
    G.rectangle("line", px - hw * 0.2, py - hh * 0.93, hw * 0.4, hh * 0.31)
  end
end

local function draw_target(world, tg, time, called)
  local cx, cy, d = proj(tg.x, tg.y, tg.z)
  if not in_view(cx, cy, 60) then return end
  local k = cam.ppr / d
  local gx, gy = proj(tg.x, world:ground(tg.x, tg.z), tg.z)
  local kind = tg.kind
  local w, h = math.max(1, tg.w * k), math.max(1, tg.h * k)
  local post = math.max(1, 0.08 * k)
  local px, py = cx, cy
  local paper = (kind == "ipsc" or kind == "walker")
  if paper then
    -- A stake (or, for a walker, a trolley on a rail).
    G.setColor(0.28, 0.22, 0.16)
    if kind == "walker" then
      local m = tg.motion
      local ax, ay = proj(tg.x0 - m.amp * 1.15 * math.sin(tg.bearing), world:ground(tg.x0, tg.z0), tg.z0 + m.amp * 1.15 * math.cos(tg.bearing))
      local bx, by = proj(tg.x0 + m.amp * 1.15 * math.sin(tg.bearing), world:ground(tg.x0, tg.z0), tg.z0 - m.amp * 1.15 * math.cos(tg.bearing))
      G.setLineWidth(math.max(1, 0.05 * k))
      G.line(ax, ay, bx, by)
      G.setLineWidth(1)
      G.setColor(0.2, 0.2, 0.22)
      local ch = math.max(1, (tg.yoff + 0.05) * k)
      G.rectangle("fill", gx - w * 0.3, py + h / 2, w * 0.6, math.min(ch, gy - (py + h / 2) + 2))
    else
      G.rectangle("fill", gx - post / 2, py + h / 2 - 1, post, math.max(1, gy - py - h / 2 + 1))
    end
    draw_silhouette(px, py, w, h, tg)
  elseif kind == "popper" then
    -- A body that tips back on its hinge: seen from the front it shortens.
    local f = tg.fall
    local hinge = py + h / 2
    local hh = math.max(1.5, h * (1 - f * 0.92))
    G.setColor(0.25, 0.2, 0.15)
    G.rectangle("fill", gx - w * 0.35, hinge, w * 0.7, math.max(1, gy - hinge))
    local sw = tg.swing * tg.h * k * 0.6
    local flash = tg.flash > 0 and 1 or 0
    G.setColor(0.78 + 0.2 * flash, 0.18 + 0.4 * flash, 0.12 + 0.3 * flash)
    G.rectangle("fill", px + sw - w / 2, hinge - hh, w, hh)
    G.circle("fill", px + sw, hinge - hh, w * 0.34)
    py = hinge - hh * 0.5
  else
    -- Post and hanger (plates, gongs, bull plates).
    G.setColor(0.25, 0.2, 0.15)
    G.rectangle("fill", gx - post / 2 - tg.w * 0.45 * k, cy, post, gy - cy)
    G.rectangle("fill", gx - post / 2 + tg.w * 0.45 * k, cy, post, gy - cy)
    local top = cy - (tg.h / 2 + 0.15) * k
    G.rectangle("fill", gx - tg.w * 0.55 * k, top - post / 2, tg.w * 1.1 * k, math.max(1, post * 0.6))
    -- Plate (swinging after a hit; a gong swings wide).
    local sw = tg.swing * tg.h * k * ((kind == "gong") and 2.4 or 1.6)
    px, py = cx + sw, cy - math.abs(sw) * 0.15
    local f = tg.flash > 0 and 1 or 0
    if kind == "gong" then
      G.setColor(0.52 + 0.4 * f, 0.55 + 0.38 * f, 0.6 + 0.3 * f)
    elseif kind == "bull" then
      G.setColor(0.93 + 0.07 * f, 0.92 + 0.08 * f, 0.86 + 0.14 * f)
    else
      G.setColor(0.93 + 0.07 * f, 0.92 + 0.08 * f, 0.86 + 0.14 * f)
    end
    if tg.round then
      G.circle("fill", px, py, w / 2)
    else
      G.rectangle("fill", px - w / 2, py - h / 2, w, h)
    end
    if kind == "bull" and w > 6 then
      G.setColor(0.75, 0.15, 0.12)
      G.circle("fill", px, py, w / 2 * require("src.targets").BULL_CORE)
      G.setColor(0.95, 0.92, 0.85)
      G.circle("fill", px, py, w / 2 * require("src.targets").BULL_CORE * 0.45)
    elseif kind == "gong" and w > 8 then
      G.setColor(0.8, 0.82, 0.86, 0.55)
      G.circle("fill", px - w * 0.16, py - w * 0.16, w * 0.22)
      G.setColor(0.3, 0.32, 0.36, 0.7)
      G.circle("line", px, py, w * 0.5 - 1)
    end
  end
  if tg.flash > 0 then
    local f = tg.flash / 0.12
    local ring = (kind == "gong") and 1.2 or 0.6
    G.setColor(1, 1, 0.9, 0.7 * f)
    G.setLineWidth(1.5)
    G.circle("line", px, py, math.max(w, h) * (ring + (1 - f) * 1.4))
    G.setLineWidth(1)
  end
  -- Marks from earlier hits: lead splashes on steel, holes in paper.
  if w > 6 and kind ~= "popper" then
    if paper then G.setColor(0.08, 0.06, 0.05) else G.setColor(0.35, 0.35, 0.38) end
    local mr = math.max(1, 0.045 * k)
    for _, m in ipairs(tg.marks) do
      G.circle("fill", px + m[1] * k, py - m[2] * k, mr)
    end
  end
  tg._sx, tg._sy, tg._sw, tg._sh = px, py, w, h
end

local function draw_flag(world, fl, time)
  local zn = world.zones[fl.zone]
  local sx, sy, d = proj(fl.x, fl.y, fl.z)
  if not in_view(sx, sy, 120) then return end
  local POLE, FW, FH = 4.5, 1.6, 0.8
  local tx, ty = proj(fl.x, fl.y + POLE, fl.z)
  local k = cam.ppr / d
  G.setColor(0.2, 0.2, 0.2)
  G.setLineWidth(math.max(1, 0.06 * k))
  G.line(sx, sy, tx, ty)
  G.setLineWidth(1)
  -- Flag: lifts with speed (horizontal by ~7 m/s), points downwind.
  local speed = zn.speed
  local lift = math.min(1, speed / 7) * 1.45 + 0.1
  local wx, wz = 0, 0
  if speed > 0.01 then wx, wz = zn.wx / speed, zn.wz / speed end
  local segs = 4
  local prev_t, prev_b
  local flap = time * (2 + speed * 0.9) + fl.phase
  for i = 0, segs do
    local f = i / segs
    local L = FW * f
    local ripple = (0.06 + 0.02 * speed) * sin(flap - f * 5) * f
    local dirx = wx * sin(lift) + (-wz) * ripple
    local dirz = wz * sin(lift) + wx * ripple
    local diry = -cos(lift)
    local ax, ay, az = fl.x + dirx * L, fl.y + POLE + diry * L, fl.z + dirz * L
    local s1x, s1y = proj(ax, ay, az)
    local s2x, s2y = proj(ax, ay - FH, az)
    if prev_t then
      G.setColor(0.95, 0.35 + 0.1 * (i % 2), 0.1)
      G.polygon("fill", prev_t[1], prev_t[2], s1x, s1y, s2x, s2y, prev_b[1], prev_b[2])
    end
    prev_t, prev_b = { s1x, s1y }, { s2x, s2y }
  end
end

local function draw_dust(p)
  local sx, sy, d = proj(p.x, p.y, p.z)
  if not in_view(sx, sy, 40) then return end
  local k = cam.ppr / d
  local a = U.clamp(1 - p.age / p.life, 0, 1)
  G.setColor(p.r, p.g, p.b, 0.75 * a)
  G.circle("fill", sx, sy, math.max(1, p.size * k))
end

---------------------------------------------------------------------------
-- Mirage over the picture (src/mirage.lua), read at the distance in focus.
---------------------------------------------------------------------------

Scope.mirage = Mirage.new()

local function draw_mirage(world, time, focus_dist, boost)
  if cam.mag < 8 then return end
  local cross = Mirage.crosswind(world, cam.yaw, focus_dist or 800)
  local strength = Mirage.strength(world, cross) * (boost or 1) * U.clamp((cam.mag - 7) / 8, 0, 1)
  Scope.mirage:draw(time, cross, strength, Scope.cx, Scope.cy, Scope.r, Scope.r, Scope.r,
    7 + 17 * cam.mag / 25, cam.low and 48 or Mirage.MAX)
end

---------------------------------------------------------------------------
-- Reticle (first focal plane: marks subtend true angles at every power).
---------------------------------------------------------------------------

local function draw_reticle(mag, style)
  style = style or "tree"
  local cx, cy, R = Scope.cx, Scope.cy, Scope.r
  local unit = U.angle_unit_mil() / 1000 * cam.ppr -- px per reticle unit
  local major = U.moa() and 2 or 1
  local label_every = U.moa() and 10 or 2
  local span = U.moa() and 40 or 10 -- units each side
  G.setColor(0.03, 0.03, 0.03)
  G.setLineWidth(1)
  local inner = span * unit
  if style == "duplex" then inner = math.max(10, 2.5 * unit) end
  -- Thick posts outside the scale.
  local postw = 4
  G.rectangle("fill", cx - R, cy - postw / 2, R - inner, postw)
  G.rectangle("fill", cx + inner, cy - postw / 2, R - inner, postw)
  G.rectangle("fill", cx - postw / 2, cy + inner, postw, R - inner)
  G.rectangle("fill", cx - postw / 2, cy - R, postw, R - inner * 0.6)
  G.line(cx - inner, cy, cx + inner, cy)
  G.line(cx, cy - inner * 0.6, cx, cy + inner)
  local font = G.getFont()
  local step = major
  if unit * step < 4 then step = step * 2 end
  if style == "mildot" then
    -- Dots at every unit on both axes (no hash marks).
    local r = U.clamp(unit * step * 0.16, 1.2, 3.6)
    for i = step, span, step do
      for _, sgn in ipairs({ -1, 1 }) do G.circle("fill", cx + sgn * i * unit, cy, r) end
      G.circle("fill", cx, cy + i * unit, r)
      if i <= span * 0.6 then G.circle("fill", cx, cy - i * unit, r) end
    end
  elseif style ~= "duplex" then
  -- Horizontal scale.
  for i = step, span, step do
    local long = (i % label_every == 0) and 6 or 3
    for _, sgn in ipairs({ -1, 1 }) do
      local x = cx + sgn * i * unit
      G.line(x, cy - long, x, cy + long)
      if i % label_every == 0 and unit * label_every > 22 and i < span then
        G.print(tostring(i), x - font:getWidth(tostring(i)) / 2, cy + 7)
      end
    end
    if unit * step >= 9 then
      for _, sgn in ipairs({ -1, 1 }) do
        local x = cx + sgn * (i - step / 2) * unit
        G.line(x, cy - 1.5, x, cy + 1.5)
      end
    end
  end
  -- Vertical scale.
  for i = step, span, step do
    local long = (i % label_every == 0) and 6 or 3
    local y = cy + i * unit
    G.line(cx - long, y, cx + long, y)
    if i % label_every == 0 and unit * label_every > 22 and i < span then
      G.print(tostring(i), cx + 8, y - font:getHeight() / 2)
    end
    if i <= span * 0.6 then
      local yu = cy - i * unit
      G.line(cx - long, yu, cx + long, yu)
    end
  end
  end
  -- Holdover tree: wind dots on each major line below the centre.
  if style == "tree" and unit >= 7 then
    local rows = U.moa() and 20 or 8
    local rowstep = U.moa() and 2 or 1
    for row = 2 * rowstep, rows, rowstep do
      local y = cy + row * unit
      local width = math.floor(row / rowstep / 2 + 1) * rowstep
      for j = rowstep, width, rowstep do
        G.rectangle("fill", cx + j * unit - 1, y - 1, 2, 2)
        G.rectangle("fill", cx - j * unit - 1, y - 1, 2, 2)
      end
    end
  end
  -- Centre dot.
  G.rectangle("fill", cx - 1, cy - 1, 2, 2)
end

local MASK = {}
do
  local n = 48
  for i = 0, n - 1 do
    local a0, a1 = 2 * math.pi * i / n, 2 * math.pi * (i + 1) / n
    MASK[#MASK + 1] = { a0, a1 }
  end
end

local function draw_mask()
  local cx, cy, R = Scope.cx, Scope.cy, Scope.r
  local OUT = 520
  G.setColor(0, 0, 0)
  for _, m in ipairs(MASK) do
    local c0, s0, c1, s1 = cos(m[1]), sin(m[1]), cos(m[2]), sin(m[2])
    G.polygon("fill", cx + c0 * R, cy + s0 * R, cx + c0 * OUT, cy + s0 * OUT,
      cx + c1 * OUT, cy + s1 * OUT, cx + c1 * R, cy + s1 * R)
  end
  -- Soft edge.
  for i = 1, 6 do
    G.setColor(0, 0, 0, 0.12 * (7 - i) / 6)
    G.setLineWidth(3)
    G.circle("line", cx, cy, R - i * 3)
  end
  G.setLineWidth(1)
end

---------------------------------------------------------------------------

-- view = { yaw, pitch, mag, time, flights, dust, settings, focus }
function Scope.draw(world, view)
  cam.yaw, cam.pitch, cam.mag = view.yaw, view.pitch, view.mag
  cam.ppr = Scope.ppr(view.mag)
  cam.low = view.settings.detail == "low"
  BANDS = cam.low and BANDS_LOW or BANDS_HIGH
  local sun = world.sun
  local warm = 1 - sun.tod
  cam.warm = warm
  local bright = 0.88 + 0.12 * sun.tod
  cam.light = { bright * (1 + 0.12 * warm), bright, bright * (1 - 0.2 * warm) }
  draw_sky(world)
  if not cam.low then draw_clouds(world, view.time or 0) end
  draw_ridges(world)

  -- Objects in view, far to near, merged with the terrain bands.
  local objs = {}
  local objective = view.mark_call and view.called
  if objective and objective.hidden then objective = nil end
  local hf = Scope.half_fov(view.mag) * 1.3
  local function visible_bearing(x, z)
    return math.abs(atan2(z, x) - cam.yaw) < hf
  end
  for _, tg in ipairs(world.targets) do
    -- Off-screen objects are culled. Never reuse a label from an earlier frame.
    tg._sx = nil
    if not tg.hidden and visible_bearing(tg.x, tg.z) then objs[#objs + 1] = { d = sqrt(tg.x * tg.x + tg.z * tg.z), kind = 1, o = tg } end
  end
  for _, fl in ipairs(world.flags) do
    if visible_bearing(fl.x, fl.z) then objs[#objs + 1] = { d = sqrt(fl.x * fl.x + fl.z * fl.z), kind = 2, o = fl } end
  end
  for si, s in ipairs(world.scrub) do
    if visible_bearing(s.x, s.z) and not (cam.low and si % 2 == 0) then objs[#objs + 1] = { d = sqrt(s.x * s.x + s.z * s.z), kind = 3, o = s } end
  end
  for _, p in ipairs(view.dust or {}) do
    objs[#objs + 1] = { d = sqrt(p.x * p.x + p.z * p.z) - 0.5, kind = 4, o = p }
  end
  table.sort(objs, function(a, b) return a.d > b.d end)

  local j = 1
  local function draw_obj(ob)
    if ob.kind == 1 then draw_target(world, ob.o, view.time)
    elseif ob.kind == 2 then draw_flag(world, ob.o, view.time)
    elseif ob.kind == 3 then draw_scrub(world, ob.o)
    else draw_dust(ob.o) end
  end
  far_d = nil
  local use_mesh = ground_setup(cam.low)
  if use_mesh then
    local ok = pcall(ground_prepare, world)
    if not ok then Ground.ok = false; use_mesh = false end
  end
  for bi = #BANDS, 1, -1 do
    local d = BANDS[bi]
    while objs[j] and objs[j].d > d do
      draw_obj(objs[j])
      j = j + 1
    end
    if use_mesh then
      if not pcall(ground_draw, bi) then Ground.ok = false; use_mesh = false; draw_band(world, d, bi) end
    else
      draw_band(world, d, bi)
    end
  end
  while objs[j] do draw_obj(objs[j]); j = j + 1 end

  -- Bullet trace: the shock wave's swirl is visible from behind the gun.
  if view.settings.trace then
    for _, fl in ipairs(view.flights or {}) do
      if fl.t < fl.res.tof then
        local S = require("src.shot")
        for k = 0, 5 do
          local p = S.position(fl.res.flight, fl.t - k * 0.025)
          if p and p.t > 0.04 then
            local sx, sy = proj(p.x, p.y, p.z)
            if in_view(sx, sy) then
              G.setColor(0.15, 0.15, 0.18, 0.5 * (1 - k / 6))
              G.circle("fill", sx, sy, math.max(1.2, 3 - k * 0.3))
            end
          end
        end
      end
    end
  end

  -- Another shooter's muzzle flash.
  if view.flash then
    local f = view.flash
    local sx, sy, d = proj(f.x, f.y, f.z)
    if in_view(sx, sy, 10) then
      local rad = math.max(2.2, 0.11 * cam.ppr / d)
      G.setColor(1, 0.7, 0.2, 0.75)
      G.circle("fill", sx, sy, rad * 1.7)
      G.setColor(1, 0.98, 0.85)
      G.circle("fill", sx, sy, rad)
    end
  end

  if not view.no_mirage then draw_mirage(world, view.time or 0, view.focus, view.heat) end
  -- The prop you are resting on is nearer than anything but the reticle.
  if view.prop then Props.draw(view.prop, view.prop_x, view.prop_y, cam.light, view.prop_away) end
  if not view.no_reticle then draw_reticle(view.mag, view.reticle) end
  draw_mask()
  if view.slowing then
    -- Slow motion: a darker edge and a bright bullet.
    G.setColor(0, 0, 0, 0.22)
    G.rectangle("fill", 0, 0, 640, 480)
    for _, fl in ipairs(view.flights or {}) do
      if fl.slow then
        local S = require("src.shot")
        local p = S.position(fl.res.flight, fl.t)
        if p then
          local sx, sy = proj(p.x, p.y, p.z)
          if in_view(sx, sy) then
            G.setColor(1, 0.95, 0.7, 0.35)
            G.circle("fill", sx, sy, 7)
            G.setColor(1, 1, 0.9, 0.95)
            G.circle("fill", sx, sy, 2.6)
          end
        end
      end
    end
  end

  -- Target number tags (drawn over the mask edge clipping).
  if view.settings.labels then
    local font = G.getFont()
    for _, tg in ipairs(world.targets) do
      if tg ~= objective and tg._sx and in_view(tg._sx, tg._sy, -12) then
        local s = "T" .. tg.n
        local called = view.called == tg
        G.setColor(called and 1 or 1, called and 0.85 or 1, called and 0.2 or 1, called and 1 or 0.75)
        G.print(s, tg._sx - font:getWidth(s) / 2, tg._sy - math.max(tg._sw, 4) / 2 - font:getHeight() - 3)
      end
    end
  end
  -- Score popups float up from the target.
  if view.popups and #view.popups > 0 then
    local font = G.getFont()
    for _, p in ipairs(view.popups) do
      local sx, sy = proj(p.x, p.y, p.z)
      if in_view(sx, sy, 20) then
        local a = U.clamp(2.2 - p.age, 0, 1)
        local rise = p.age * 22
        local s = p.text
        G.setColor(0, 0, 0, 0.6 * a)
        G.print(s, sx - font:getWidth(s) / 2 + 1, sy - rise + 1)
        G.setColor(p.color[1], p.color[2], p.color[3], a)
        G.print(s, sx - font:getWidth(s) / 2, sy - rise)
      end
    end
  end
  if objective then
    local x, y = objective._sx, objective._sy
    if not x then x, y = proj(objective.x, objective.y, objective.z) end
    Marker.draw(Scope.cx, Scope.cy, Scope.r, x, y, objective._sw, objective._sh, objective.n, view.time or 0)
  end
end

return Scope
