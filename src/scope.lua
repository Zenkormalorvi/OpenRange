-- src/scope.lua: the view through a first-focal-plane riflescope.
--
-- Projection: a world point's bearing and elevation relative to the
-- crosshair, times pixels per radian (fine for a field of view of a few
-- degrees). Field of view ~ 370 mil / magnification, a typical 5-25x.
local U = require("src.util")
local Mirage = require("src.mirage")
local Props = require("src.props")
local GroundTex = require("src.groundtex")
local Art = require("src.range_art")
local Air = require("src.atmosphere")
local Adaptive = require("src.adaptive")
local Marker = require("src.campaign_marker")
local FX = require("src.scope_fx")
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

local function in_view(sx, sy, margin)
  local dx, dy = sx - Scope.cx, sy - Scope.cy
  local m = Scope.r + (margin or 0)
  return dx * dx + dy * dy < m * m
end

---------------------------------------------------------------------------
-- Scenery
---------------------------------------------------------------------------

local function make_bands(ratio)
  local t, d = {}, 2.5
  while d < 6000 do t[#t + 1] = d; d = d * ratio end
  return t
end
local BANDS_HIGH, BANDS_LOW = make_bands(1.064), make_bands(1.11)
local BANDS = BANDS_HIGH

-- Heights of the band drawn just before (farther away), for shading by
-- slope: ground rising away from the shooter faces the light.
local far_h, far_d = {}, nil

local function draw_band(world, d, idx)
  local v = world.venue
  local hf = Scope.half_fov(cam.mag) * 1.08
  local n = cam.low and 8 or 14
  local bottom = Scope.cy + Scope.r + 2
  local haze = 1 - exp(-d / 3300)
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

local Ground = { ok = nil, az={}, cz={}, sz={}, cover={}, sh={} }

local SHADOW_TINTS = {
  prairie = { 0.42, 0.50, 0.62 },
  canyon  = { 0.58, 0.36, 0.44 },
  desert  = { 0.54, 0.42, 0.46 },
  alpine  = { 0.44, 0.56, 0.78 },
}

local ROCK_COLS = {
  prairie = { 0.54, 0.48, 0.38 },
  canyon  = { 0.68, 0.31, 0.20 },
  desert  = { 0.66, 0.52, 0.40 },
  alpine  = { 0.45, 0.49, 0.54 },
}

local function ground_setup(low)
  local key = low and "low" or "high"
  -- A driver can fail while updating or drawing a previously valid mesh.
  -- Do not retry that upload every frame after switching to flat bands.
  if Ground.ok == false then return false end
  if Ground.key == key and Ground.mesh then return true end
  if not (love.graphics.newMesh and love.graphics.newImage and love.image and love.image.newImageData) then
    Ground.ok = false
    return false
  end
  local ok = pcall(function()
    local bands = low and BANDS_LOW or BANDS_HIGH
    local n = low and 10 or 20
    local nrows = #bands + 1
    local verts = {}
    for i = 1, nrows * (n + 1) do verts[i] = { 0, 0, 0, 0, 1, 1, 1, 1 } end
    local map = {}
    for b = #bands, 1, -1 do
      for i = 1, n do
        local far0 = b * (n + 1) + i
        local near0 = (b - 1) * (n + 1) + i
        map[#map + 1] = far0; map[#map + 1] = far0 + 1; map[#map + 1] = near0
        map[#map + 1] = far0 + 1; map[#map + 1] = near0 + 1; map[#map + 1] = near0
      end
    end
    if Ground.shader == nil then
      Ground.shader = FX.terrain_shader()
    end
    local mesh = love.graphics.newMesh(verts, "triangles", "stream")
    mesh:setVertexMap(map)
    Ground.mesh, Ground.verts, Ground.n, Ground.bands, Ground.key = mesh, verts, n, bands, key
    Ground.h, Ground.sh, Ground.miny, Ground.maxy, Ground.dist = {}, {}, {}, {}, {}
    for r = 0, #bands do Ground.h[r], Ground.sh[r] = {}, {} end
    Ground.tex = nil
  end)
  Ground.ok = ok
  return ok
end

local function ground_prepare(world)
  local n, bands, H, SH = Ground.n, Ground.bands, Ground.h, Ground.sh
  local nb = #bands
  local ratio = bands[2] / bands[1]
  local hf = Scope.half_fov(cam.mag) * 1.08
  local v = world.venue
  local tex = GroundTex.get(v)
  if tex ~= Ground.tex then
    Ground.mesh:setTexture(tex)
    Ground.tex = tex
  end
  local air = cam.air
  local S = GroundTex.TILE[v.id] or 20
  local sun = world.sun
  local K = 1.05 * (1.35 - sun.el)
  local L = cam.light
  local grass, far = v.grass, air.haze
  local dist, az, cz, sz = Ground.dist, Ground.az, Ground.cz, Ground.sz
  local cache = FX.terrain_cache(world, bands)
  dist[0] = bands[1] / ratio
  for r = 1, nb do dist[r] = bands[r] end
  for i = 0, n do
    az[i] = cam.yaw - hf + 2 * hf * i / n
    cz[i], sz[i] = cos(az[i]), sin(az[i])
  end
  local verts = Ground.verts
  local shader = Ground.shader and tex
  local snow = v.snowline
  if shader then
    Ground.shader:send("u_haze", far)
    Ground.shader:send("u_desert_scale", v.id == "desert" and S or 0)
    Ground.shader:send("u_shadow_tint", SHADOW_TINTS[v.id] or SHADOW_TINTS.prairie)
    Ground.shader:send("u_rock_col", ROCK_COLS[v.id] or ROCK_COLS.prairie)
    local clk = cam.clock or 0
    local drift = 0.0055 * (0.45 + cam.breeze)
    Ground.shader:send("u_cloud_off", { clk * drift, clk * drift * 0.55 })
    local sunny = (cam.weather == "day" or cam.weather == "dawn" or cam.weather == "sunset")
    Ground.shader:send("u_cloud_amt", cam.low and 0 or (sunny and 0.85 or 0.25))
    Ground.shader:send("u_detail", U.clamp(0.48 + (cam.mag - 5) / 24, 0.48, 1.0))
    Ground.shader:send("u_strata", v.strata and 1.0 or 0.0)
    Ground.shader:send("u_warm", cam.warm or 0)
    local fog_amt = (cam.weather == "fog" and 1.0) or (cam.weather == "dawn" and 0.65)
      or (cam.weather == "sunset" and 0.52) or (cam.weather == "snow" and 0.58)
      or (v.id == "alpine" and 0.44 or 0.24)
    Ground.shader:send("u_fog_amt", cam.low and 0 or fog_amt)
  end
  local cover = Scope.cy+Scope.r+4
  local reachedBottom = false
  for r = 0, nb do
    local d, row, shrow = dist[r], H[r], SH[r]
    local miny, maxy = 1e9, -1e9
    for i = 0, n do
      local h, sh = FX.sample_band(cache, world, r, d, az[i], cz[i], sz[i])
      row[i], shrow[i] = h, sh
      local el = atan2(h, d)
      local sy = Scope.cy - (el - cam.pitch)*cam.ppr
      local vt = verts[r*(n+1)+i+1]
      vt[1], vt[2] = Scope.cx + (az[i]-cam.yaw)*cam.ppr, sy
      -- True world-space planar UVs eliminate hillside zebra-stretching.
      vt[3], vt[4] = (d * cz[i]) / S, (d * sz[i]) / S
      miny, maxy = math.min(miny,sy), math.max(maxy,sy)
    end
    Ground.miny[r], Ground.maxy[r] = miny, maxy
    -- Only a complete nearer row can hide an entire strip behind it.
    Ground.cover[r] = cover
    if miny >= Scope.cy+Scope.r then reachedBottom = true end
    if reachedBottom then cover = math.min(cover,maxy+2) end
  end
  for r = 0, nb do
    local prev, nextRow = math.max(0,r-1), math.min(nb,r+1)
    local d, dn, df = dist[r],dist[prev],dist[nextRow]
    local row, near, farr, shrow = H[r], H[prev], H[nextRow], SH[r]
    -- Smoothly ramp horizon mist at far edges so desert/prairie berms dissolve into the sky.
    local edge_fog = d > 2600 and U.clamp((d - 2600) / 3000, 0, 1) * 0.42 or 0
    local haze = math.min(.94, 1 - exp(-d / 4400) + air.mist * math.min(1, d / 820) + edge_fog)
    for i = 0, n do
      local x, z, h = d*cz[i], d*sz[i], row[i]
      local vt = verts[r*(n+1)+i+1]
      -- Slope of the ground in each direction, for the sun's light.
      local gx = (df ~= dn) and (farr[i] - near[i]) / (df - dn) or 0
      local i0, i1 = (i > 0) and i - 1 or i, (i < n) and i + 1 or i
      local gz = (row[i1] - row[i0]) / math.max(0.01, d * (az[i1] - az[i0]))
      local shade = (1 + U.clamp((-gx * sun.sx - gz * sun.sz) * K, -0.32, 0.34)) * shrow[i]
      local variation = U.noise(x / 140 + z / 55, 5)
      shade = shade * (.93 + .14 * variation)
      if v.strata then shade = shade * (.95 + .10 * sin(h / 6.5)) end
      local snow_k = 0
      if snow then
        local frost = h - snow - 14 * variation
        if frost > 0 then snow_k = math.min(0.88, 0.45 + frost / 220) end
        if cam.weather == "snow" then snow_k = math.max(snow_k, 0.32 + 0.12 * variation) end
      end
      if shader then
        -- Alpine snow boosts diffuse brightness/coolness while keeping u_haze pure.
        local lr = math.min(1.15, L[1] * shade * (1 + snow_k * 0.42))
        local lg = math.min(1.18, L[2] * shade * (1 + snow_k * 0.46))
        local lb = math.min(1.24, L[3] * shade * (1 + snow_k * 0.56))
        vt[5], vt[6], vt[7], vt[8] = lr, lg, lb, haze
      else
        local amount = math.max(haze, snow_k * 0.7)
        for c=1,3 do
          local base = L[c]*shade*(tex and 1 or grass[c])
          local tint = far[c]/(tex and grass[c] or 1)
          vt[4+c]=math.min(1,base+(tint-base)*amount)
        end
        vt[8] = v.id == "desert" and U.clamp((4350-d)/850, 0, 1) or 1
      end
    end
  end
  Ground.mesh:setVertices(verts)
end

-- The index buffer runs far-to-near. Submit adjacent terrain strips as
-- one mesh until an intervening object needs to be painted.
local function ground_draw(first, last)
  local stride = 6 * Ground.n
  Ground.mesh:setDrawRange((#BANDS-first)*stride+1, (first-last+1)*stride)
  G.setColor(1, 1, 1, 1)
  if Ground.shader and Ground.tex then
    G.setShader(Ground.shader)
    local ok,err=pcall(G.draw,Ground.mesh)
    G.setShader()
    if not ok then error(err) end
  else
    G.draw(Ground.mesh)
  end
end

local BERM_COLS = {
  prairie = { 0.40, 0.33, 0.23 },
  canyon  = { 0.52, 0.30, 0.20 },
  desert  = { 0.56, 0.48, 0.36 },
  alpine  = { 0.38, 0.39, 0.37 },
}

-- Earthen mound outline behind a target, in screen pixels. xm and ym widen
-- or raise it, yoff moves it down. Shared with the overlap test.
local function berm_outline(gx, gy, w, h, seed, xm, ym, yoff)
  local bw = math.max(w * 2.6, h * 2.2)
  local bh = math.max(h * 1.12, w * 0.92)
  local base_y = gy + math.max(1.5, bh * 0.16)
  local s = (seed or 1) * 1.73
  return {
    gx - bw * 1.02 * xm, base_y + yoff,
    gx - bw * 0.78 * xm, base_y - bh * (0.42 + 0.06 * sin(s + 1.1)) * ym + yoff,
    gx - bw * 0.48 * xm, base_y - bh * (0.90 + 0.07 * sin(s + 2.3)) * ym + yoff,
    gx - bw * 0.16 * xm, base_y - bh * (0.99 + 0.05 * cos(s + 0.7)) * ym + yoff,
    gx + bw * 0.18 * xm, base_y - bh * (0.96 + 0.06 * sin(s + 3.4)) * ym + yoff,
    gx + bw * 0.50 * xm, base_y - bh * (0.86 + 0.07 * cos(s + 1.9)) * ym + yoff,
    gx + bw * 0.80 * xm, base_y - bh * (0.38 + 0.06 * sin(s + 4.2)) * ym + yoff,
    gx + bw * 1.02 * xm, base_y + yoff,
  }, bw, bh, base_y, s
end

-- Mounds are drawn for static targets at least this many pixels wide.
local BERM_MIN_W = 3.5

local function draw_berm(world, gx, gy, w, h, d, seed)
  if cam.low or w < BERM_MIN_W then return end
  local vid = world.venue and world.venue.id or "prairie"
  local bc = BERM_COLS[vid] or BERM_COLS.prairie
  local L, H = cam.light, cam.air.haze
  local hf = U.clamp(d / 3200 + cam.air.mist * 0.34, 0, 0.66)
  local r = bc[1] * L[1] + (H[1] - bc[1] * L[1]) * hf
  local g = bc[2] * L[2] + (H[2] - bc[2] * L[2]) * hf
  local b = bc[3] * L[3] + (H[3] - bc[3] * L[3]) * hf
  -- Organic 9-point natural earthen mound profile (varies gently per target position)
  local function mound_poly(xm, ym, yoff)
    return (berm_outline(gx, gy, w, h, seed, xm, ym, yoff))
  end
  local _, bw, bh, base_y, s = berm_outline(gx, gy, w, h, seed, 1, 1, 0)
  -- Soft outer soil halo blending mound smoothly into surrounding terrain
  G.setColor(r * 0.78, g * 0.76, b * 0.73, 0.34)
  G.polygon("fill", mound_poly(1.08, 1.06, 0.8))
  -- Core graded earth embankment
  G.setColor(r * 0.74, g * 0.72, b * 0.69, 0.78)
  G.polygon("fill", mound_poly(0.98, 0.98, 0))
  -- Sunlit raking dirt crest catching upper daylight
  G.setColor(math.min(1, r * 1.12), math.min(1, g * 1.10), math.min(1, b * 1.06), 0.46)
  G.polygon("fill",
    gx - bw * 0.52, base_y - bh * 0.80,
    gx - bw * 0.16, base_y - bh * (0.97 + 0.05 * cos(s + 0.7)),
    gx + bw * 0.18, base_y - bh * (0.94 + 0.06 * sin(s + 3.4)),
    gx + bw * 0.52, base_y - bh * 0.78,
    gx + bw * 0.44, base_y - bh * 0.60,
    gx - bw * 0.44, base_y - bh * 0.62)
  -- Soft churned bullet-impact soil pocket behind the target stand (2 layered soft passes)
  G.setColor(r * 0.52, g * 0.49, b * 0.46, 0.28)
  G.ellipse("fill", gx, base_y - bh * 0.36, bw * 0.48, bh * 0.34)
  G.setColor(r * 0.44, g * 0.41, b * 0.38, 0.24)
  G.ellipse("fill", gx, base_y - bh * 0.34, bw * 0.30, bh * 0.22)
  -- Soft base contact skirt grounding the berm toe into the range grass/gravel
  G.setColor(r * 0.58, g * 0.56, b * 0.50, 0.28)
  G.ellipse("fill", gx, base_y, bw * 0.96, math.max(1.5, bh * 0.16))
end

-- Screen position, size and ground point of a target at the current camera.
local function target_geometry(world, tg)
  local cx, cy, d = proj(tg.x, tg.y, tg.z)
  local k = cam.ppr / d
  local gx, gy = proj(tg.x, world:ground(tg.x, tg.z), tg.z)
  local w, h = math.max(1, tg.w * k), math.max(1, tg.h * k)
  -- Prevent extreme vertical leg stilts on targets perched behind steep ridges.
  local max_leg = math.max(h * 1.85, 1.85 * k)
  gy = math.min(gy, cy + h * 0.5 + max_leg)
  return cx, cy, d, k, gx, gy, w, h
end

-- For tests: a target's face and the outer edge of its mound (nil if it has
-- none) at the given magnification, looking straight downrange.
function Scope.target_shapes(world, tg, mag)
  cam.yaw, cam.pitch, cam.ppr = 0, 0, Scope.ppr(mag)
  local cx, cy, d, _, gx, gy, w, h = target_geometry(world, tg)
  local face = { x = cx - w / 2, y = cy - h / 2, w = w, h = h, d = d }
  if tg.motion or w < BERM_MIN_W then return face, nil end
  return face, (berm_outline(gx, gy, w, h, tg.n, 1.08, 1.06, 0.8))
end

local function draw_target(world, tg, time, called)
  local cx, cy, d, k, gx, gy, w, h = target_geometry(world, tg)
  if not in_view(cx, cy, 60) then return end
  local kind = tg.kind
  local post = math.max(1, 0.08 * k)
  local px, py = cx, cy
  local paper = (kind == "ipsc" or kind == "walker")
  -- Graded dirt backstop berm behind static range positions (improves depth & dust spotting).
  if not tg.motion then
    draw_berm(world, gx, gy, w, h, d, tg.n)
  end
  -- Grounded contact shadow + directional cast shadow anchoring the stand.
  G.setColor(.08,.07,.08,.44)
  G.ellipse("fill",gx,gy,math.max(2,w*.92),math.max(1,w*.10))
  if not cam.low and w>5 then
    local offset = cam.shadow*math.min(gy-py,w*2)*.46
    G.setColor(.09,.08,.12,.30)
    G.ellipse("fill",gx+offset,gy,w*.62+math.abs(offset)*.18,math.max(1,h*.09))
  end
  if paper then
    -- A weathered timber stake (or, for a walker, a steel trolley on a rail).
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
      local top = py+h/2-1
      G.rectangle("fill",gx-post/2,top,post,math.max(1,gy-top))
      if post>=3 then
        G.setColor(.72,.50,.28)
        G.rectangle("fill",gx-post/2,top,post*.35,math.max(1,gy-top))
        G.setColor(.13,.12,.11)
        G.rectangle("fill",gx-post/2,top,post,math.min(post,gy-top))
      end
    end
    Art.face(tg,px,py,w,h)
  elseif kind == "popper" then
    -- Heavy steel popper pivoting back on a rusted base hinge.
    local f = tg.fall
    local hinge = py + h / 2
    local hh = math.max(1.5, h * (1 - f * 0.92))
    G.setColor(.18,.15,.14)
    G.rectangle("fill",gx-post*.75,hinge,post*1.5,math.max(1,gy-hinge))
    G.rectangle("fill",gx-w*.42,hinge,w*.84,math.max(1,post*.8))
    local sw = tg.swing * tg.h * k * 0.6
    px, py = px+sw, hinge-hh*.5
    Art.face(tg,px,py,w,hh)
  else
    -- Angled heavy steel A-frame stand + crossbar + articulated hanging chains.
    local top = cy - h/2 - math.max(1.5, .18*k)
    local span = w*.54 + post*.75
    local leg_splay = math.max(post * 1.4, w * 0.22)
    local leg_w = math.max(1.2, post * 0.92)
    G.setLineWidth(leg_w)
    for side=-1,1,2 do
      local tx = gx + side * span
      local bx_out = tx + side * leg_splay
      local bx_in = tx - side * leg_splay * 0.28
      -- Dark weathered steel A-frame legs (front + rear splay leg)
      G.setColor(.16, .15, .16)
      G.line(tx, top, bx_out, gy)
      G.setColor(.24, .22, .21)
      G.line(tx, top, bx_in, gy - math.max(0.5, post * 0.4))
      if post >= 2 then
        -- Sunlit weathered iron edge highlight + base skid foot
        G.setColor(.46, .42, .38, 0.85)
        G.setLineWidth(math.max(1, leg_w * 0.34))
        G.line(tx - 0.5, top, bx_out - 0.5, gy)
        G.setLineWidth(leg_w)
        G.setColor(.11, .11, .12)
        G.rectangle("fill", bx_out - post * 1.2, gy - post * 0.45, post * 2.4, post * 0.55)
      end
    end
    G.setLineWidth(1)
    -- Heavy galvanized top crossbar + orange bracket collars
    G.setColor(.17, .17, .19)
    G.rectangle("fill", gx - span - post * 1.1, top - post * 0.55, 2 * (span + post * 1.1), post * 1.05)
    if post >= 2 then
      G.setColor(.54, .55, .54)
      G.rectangle("fill", gx - span - post * 1.1, top - post * 0.55, 2 * (span + post * 1.1), math.max(1, post * 0.28))
      for side = -1, 1, 2 do
        local x = gx + side * span
        G.setColor(.68, .34, .18)
        G.rectangle("fill", x - post * 0.55, top + post * 0.3, post * 1.1, post * 0.65)
      end
    end
    -- Swinging AR500 steel plate (gongs swing wide on chains).
    local sw = tg.swing * tg.h * k * ((kind == "gong") and 2.5 or 1.65)
    px, py = cx + sw, cy - math.abs(sw) * 0.16
    -- Articulated hanging chain links connecting crossbar to target ears/bolts.
    if w > 5 then
      for side = -1, 1, 2 do
        local x0 = gx + side * w * 0.25
        local y0 = top + post * 0.2
        local x1 = px + side * w * 0.25
        local y1 = py - h * ((kind == "gong") and 0.38 or 0.34)
        G.setColor(.22, .20, .19)
        G.setLineWidth(math.max(1, post * 0.42))
        G.line(x0, y0, x1, y1)
        if not cam.low and w > 18 then
          local links = 5
          local lr = math.max(1.0, post * 0.36)
          for li = 1, links do
            local t_l = li / (links + 1)
            local lx = x0 + (x1 - x0) * t_l
            local ly = y0 + (y1 - y0) * t_l
            G.setColor((li % 2 == 0) and .44 or .20, (li % 2 == 0) and .40 or .18, (li % 2 == 0) and .36 or .18)
            G.ellipse("line", lx, ly, lr * 0.72, lr * 1.15)
          end
        end
      end
      G.setLineWidth(1)
    end
    -- Subtle 3D AR500 steel plate thickness shadow behind the face.
    if not cam.low and w > 8 then
      local bevel = math.max(1.2, math.min(3.2, w * 0.056))
      G.setColor(0.08, 0.09, 0.11, 0.72)
      if tg.round then
        G.circle("fill", px + bevel, py + (kind == "gong" and h * 0.03 or 0) + bevel * 0.85, w * (kind == "gong" and 0.42 or 0.45))
      else
        G.rectangle("fill", px - w * 0.44 + bevel, py - h * 0.44 + bevel * 0.85, w * 0.88, h * 0.88)
      end
    end
    Art.face(tg,px,py,w,h)
    -- Specular sunlight glint sliding across bare steel rim as the plate swings.
    if not cam.low and w>14 then
      if tg.round then
        local a = -2.4 + U.clamp(tg.swing*4,-.6,.6)
        G.setColor(1,.98,.84,.72)
        local r = w*.41
        G.line(px+r*cos(a-.28),py+r*sin(a-.28),px+r*cos(a),py+r*sin(a),
          px+r*cos(a+.28),py+r*sin(a+.28))
      else
        G.setColor(1, .97, .85, .45)
        G.line(px - w * 0.48, py - h * 0.48, px + w * 0.48, py - h * 0.48)
        G.line(px - w * 0.48, py - h * 0.48, px - w * 0.48, py + h * 0.42)
      end
    end
  end
  -- Soft silhouette-matched aerial-perspective haze glaze (zero rectangular box around shaped targets).
  if not cam.low and d > 420 and w > 3 then
    local hf = U.clamp((d - 420) / 3600 + cam.air.mist * 0.35, 0, 0.40)
    local H = cam.air.haze
    G.setColor(H[1], H[2], H[3], hf * 0.58)
    if tg.round then
      G.circle("fill", px, py + (kind == "gong" and h * 0.03 or 0), w * (kind == "gong" and 0.42 or 0.45))
    elseif paper then
      -- Match octagonal IPSC head + torso cleanly
      G.rectangle("fill", px - w * 0.115, py - h * 0.475, w * 0.23, h * 0.19)
      G.polygon("fill",
        px - w * 0.19, py - h * 0.285, px + w * 0.19, py - h * 0.285,
        px + w * 0.33, py - h * 0.14,  px + w * 0.33, py + h * 0.34,
        px + w * 0.20, py + h * 0.47,  px - w * 0.20, py + h * 0.47,
        px - w * 0.33, py + h * 0.34,  px - w * 0.33, py - h * 0.14)
    elseif kind == "popper" then
      local hh = math.max(1.5, h * (1 - (tg.fall or 0) * 0.92))
      G.circle("fill", px, py - hh * 0.32, w * 0.145)
      G.polygon("fill",
        px - w * 0.10, py - hh * 0.28, px + w * 0.10, py - hh * 0.28,
        px + w * 0.21, py + hh * 0.47, px - w * 0.21, py + hh * 0.47)
    else
      G.rectangle("fill", px - w * 0.44, py - h * 0.44, w * 0.88, h * 0.88)
    end
  end
  if tg.flash > 0 then
    local f = tg.flash / 0.12
    local ring = (kind == "gong") and 1.2 or 0.6
    G.setColor(1, 0.96, 0.78, 0.8 * f)
    G.setLineWidth(1.5)
    G.circle("line", px, py, math.max(w, h) * (ring + (1 - f) * 1.4))
    -- Directional hot AR500 steel splash sparks radiating from bullet impact.
    if not paper and not cam.low and w > 5 then
      local spread = math.max(w, h) * (0.45 + (1 - f) * 1.95)
      for s = 1, 9 do
        local ang = s * 0.71 + tg.n * 1.7
        local r0 = spread * (0.38 + (s % 3) * 0.14)
        local r1 = spread * (0.86 + (s % 2) * 0.28)
        G.setColor(1, 0.84 - (s % 3) * 0.13, 0.40, 0.92 * f)
        G.line(px + cos(ang) * r0, py + sin(ang) * r0, px + cos(ang) * r1, py + sin(ang) * r1)
      end
    end
    G.setLineWidth(1)
  end
  -- Persistent impact marks: chipped paint + bright raw AR500 splash ring + dark lead core.
  if w > 6 and kind ~= "popper" then
    local mr = math.max(1, 0.048 * k)
    for _, m in ipairs(tg.marks) do
      local mx, my = px + m[1] * k, py - m[2] * k
      if paper then
        G.setColor(0.22, 0.16, 0.11, 0.65)
        G.circle("fill", mx, my, mr * 1.35)
        G.setColor(0.06, 0.05, 0.05)
        G.circle("fill", mx, my, mr * 0.85)
      else
        if w > 12 then
          -- Chipped paint halo + metallic star-burst lead splash
          G.setColor(0.46, 0.44, 0.42, 0.85)
          G.circle("fill", mx, my, mr * 1.85)
          G.setColor(0.84, 0.87, 0.90, 0.88)
          G.circle("fill", mx, my, mr * 1.35)
        end
        G.setColor(0.20, 0.21, 0.24)
        G.circle("fill", mx, my, mr * 0.82)
      end
    end
  end
  tg._sx, tg._sy, tg._sw, tg._sh = px, py, w, h
end

local function draw_flag(world, fl, time)
  local zn = world.zones[fl.zone]
  local sx, sy, d = proj(fl.x, fl.y, fl.z)
  if not in_view(sx, sy, 120) then return end
  local POLE, FW, FH = 4.6, 1.75, 0.82
  local tx, ty = proj(fl.x, fl.y + POLE, fl.z)
  local k = cam.ppr / d
  -- Cast ground shadow beneath wind-flag mast.
  if not cam.low and k > 2.5 then
    local slen = cam.shadow * POLE * k * 0.55
    G.setColor(0.06, 0.07, 0.09, 0.34)
    G.setLineWidth(math.max(1, 0.07 * k))
    G.line(sx, sy, sx + slen, sy + math.max(1, k * 0.25))
    G.ellipse("fill", sx, sy, math.max(1.5, 0.32 * k), math.max(1, 0.08 * k))
  end
  -- Brushed galvanized mast with sunlit highlight edge.
  local pw = math.max(1, 0.065 * k)
  G.setColor(0.24, 0.25, 0.26)
  G.setLineWidth(pw)
  G.line(sx, sy, tx, ty)
  if pw >= 2 then
    G.setColor(0.62, 0.64, 0.65, 0.75)
    G.setLineWidth(pw * 0.35)
    G.line(sx - 0.5, sy, tx - 0.5, ty)
  end
  G.setLineWidth(1)
  -- Tapered surveyor-orange windsock / range pennant driven by true local zone wind.
  local speed = zn.speed
  local lift = math.min(1, speed / 7) * 1.45 + 0.1
  local wx, wz = 0, 0
  if speed > 0.01 then wx, wz = zn.wx / speed, zn.wz / speed end
  local segs = (cam.low or k<8) and 4 or 10
  local prevX, prevY, prevBottom
  local flap = time * (2.2 + speed * 0.95) + fl.phase
  for i = 0, segs do
    local f = i / segs
    local L = FW * f
    local taper = 1.0 - 0.52 * f
    local ripple = (0.06 + 0.022 * speed) * sin(flap - f * 5.2) * f
    local dirx = wx * sin(lift) + (-wz) * ripple
    local dirz = wz * sin(lift) + wx * ripple
    local diry = -cos(lift) + .058*sin(flap-f*6.2)*f
    local ax, ay, az = fl.x + dirx * L, fl.y + POLE + diry * L, fl.z + dirz * L
    local s1x, s1y = proj(ax, ay, az)
    local s2x, s2y = proj(ax, ay - FH * taper, az)
    if prevX then
      local fold = .5 + .5 * cos(flap - f * 6.2)
      -- Alternating surveyor-orange & high-vis reflective white bands on segment 3 & 7
      local white_band = (segs >= 8) and (i == 3 or i == 7)
      if white_band then
        G.setColor(.86 + .12 * fold, .85 + .12 * fold, .80 + .12 * fold)
      else
        G.setColor(.84 + .15 * fold, .27 + .18 * fold, .08 + .05 * fold)
      end
      G.polygon("fill", prevX, prevY, s1x, s1y, s2x, s2y, prevX, prevBottom)
      if k > 4 then
        G.setColor(.36, .12, .06, .52)
        G.line(prevX, prevBottom, s2x, s2y)
      end
    end
    prevX, prevY, prevBottom = s1x, s1y, s2y
  end
end

local function soft_puff(cx, cy, rx, ry, r, g, b, alpha)
  if alpha <= 0.004 then return end
  G.setColor(r, g, b, alpha * 0.16)
  G.ellipse("fill", cx, cy, rx * 1.42, ry * 1.42)
  G.setColor(r, g, b, alpha * 0.24)
  G.ellipse("fill", cx, cy, rx * 1.08, ry * 1.08)
  G.setColor(r, g, b, alpha * 0.34)
  G.ellipse("fill", cx, cy, rx * 0.74, ry * 0.74)
  G.setColor(r, g, b, alpha * 0.42)
  G.ellipse("fill", cx, cy, rx * 0.42, ry * 0.42)
end

local function draw_dust(p)
  local sx, sy, d = proj(p.x, p.y, p.z)
  if not in_view(sx, sy, 48) then return end
  local k = cam.ppr / d
  local t = U.clamp(p.age / p.life, 0, 1)
  local a = (1 - t) * (1 - 0.25 * t)
  local rad = math.max(1.8, p.size * k * (0.88 + 0.65 * t))
  local L = cam.light
  -- Feathered ground contact shadow + billowing multi-lobe dust plume (no crisp circle rims).
  soft_puff(sx, sy + rad * 0.36, rad * 1.38, rad * 0.62,
    p.r * 0.52 * L[1], p.g * 0.49 * L[2], p.b * 0.46 * L[3], 0.46 * a)
  soft_puff(sx + rad * 0.28, sy + rad * 0.06, rad * 1.12, rad * 0.96,
    p.r * 0.82 * L[1], p.g * 0.78 * L[2], p.b * 0.74 * L[3], 0.64 * a)
  soft_puff(sx - rad * 0.18, sy - rad * 0.18, rad * 0.92, rad * 0.88,
    math.min(1, p.r * 1.12) * L[1], math.min(1, p.g * 1.08) * L[2], math.min(1, p.b * 1.02) * L[3], 0.74 * a)
  if not cam.low then
    soft_puff(sx + rad * 0.06, sy - rad * (0.42 + t * 0.45), rad * 0.76, rad * 0.68,
      math.min(1, p.r * 1.16) * L[1], math.min(1, p.g * 1.12) * L[2], math.min(1, p.b * 1.06) * L[3], 0.50 * a)
  end
  if not cam.low and t < 0.45 and rad > 3 then
    -- Fast gravel / soil clod ejecta specks bursting upward on initial splash.
    local ef = 1 - t / 0.45
    G.setColor(p.r * 0.42 * L[1], p.g * 0.38 * L[2], p.b * 0.34 * L[3], 0.82 * ef)
    for c = -2, 2 do
      local ex = sx + c * rad * (0.36 + t * 0.9)
      local ey = sy - rad * (0.35 + (2.5 - math.abs(c)) * 0.42 * (0.5 + t))
      G.circle("fill", ex, ey, math.max(1, rad * 0.13))
    end
  end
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
  -- Centre dot: illuminated warm tactical red in low-light/overcast weather.
  -- Kept to the usual 2 px so it never hides a small far plate.
  local wth = cam.weather
  if wth == "dawn" or wth == "sunset" or wth == "overcast" or wth == "rain" or wth == "fog" or wth == "snow" then
    G.setColor(1.0, 0.34, 0.22, 0.95)
    G.rectangle("fill", cx - 1, cy - 1, 2, 2)
  else
    G.rectangle("fill", cx - 1, cy - 1, 2, 2)
  end
end

local MASK = {}
do
  local n = 48
  local cx, cy, R, OUT = Scope.cx, Scope.cy, Scope.r, 520
  for i = 0, n - 1 do
    local a0, a1 = 2 * math.pi * i / n, 2 * math.pi * (i + 1) / n
    local c0, s0, c1, s1 = cos(a0), sin(a0), cos(a1), sin(a1)
    MASK[#MASK + 1] = { cx + c0 * R, cy + s0 * R, cx + c0 * OUT, cy + s0 * OUT,
      cx + c1 * OUT, cy + s1 * OUT, cx + c1 * R, cy + s1 * R }
  end
end

local function draw_mask()
  local cx, cy, R = Scope.cx, Scope.cy, Scope.r
  G.setColor(0, 0, 0)
  for _, vertices in ipairs(MASK) do G.polygon("fill", vertices) end
  -- Soft edge.
  for i = 1, 6 do
    G.setColor(0, 0, 0, 0.12 * (7 - i) / 6)
    G.setLineWidth(3)
    G.circle("line", cx, cy, R - i * 3)
  end
  G.setLineWidth(1)
end

---------------------------------------------------------------------------

-- Nearby labels must not cover a second face, e.g. Alpine T1 and T8.
local function tag_fits(targets, x, y, w, h)
  if y < 34 or y+h > 453 or x < 100 or x+w > 540 then return false end
  if x < Scope.cx+6 and x+w > Scope.cx-6 then return false end
  if y < Scope.cy+6 and y+h > Scope.cy-6 then return false end
  for _,t in ipairs(targets) do
    if t._sx and math.abs(t._sx-x-w/2)<(t._sw+w)/2+2 and
        math.abs(t._sy-y-h/2)<(t._sh+h)/2+1 then return false end
  end
  return true
end

local function draw_tag(targets, t, font, called)
  local text = "T"..t.n
  local w,h = font:getWidth(text),font:getHeight()
  local x = math.floor(t._sx-w/2)
  local y = math.floor(t._sy-math.max(t._sh,4)/2-h-5)
  if not tag_fits(targets,x,y,w,h) then
    -- Reserve the right side of the vertical post for the gold badge.
    if t._sx < Scope.cx+12 then
      x = math.floor(math.min(t._sx-t._sw/2-5, Scope.cx-8)-w)
    else
      x = math.floor(t._sx+t._sw/2+5)
    end
    y = math.floor(t._sy-h/2)
    if math.abs(t._sy-Scope.cy) < h/2+6 then y = Scope.cy-h-7 end
    if not tag_fits(targets,x,y,w,h) then return end
  end
  G.setColor(.05,.09,.12,.76)
  G.rectangle("fill",x-2,y,w+4,h,2)
  G.setColor(1,called and .85 or 1,called and .2 or .9)
  G.print(text,x,y)
end

local WEATHER_GRADE = {
  day      = { 1.01, 1.01, 1.00 },
  dawn     = { 1.04, 0.97, 0.95 },
  sunset   = { 1.06, 0.95, 0.89 },
  overcast = { 0.95, 0.98, 1.03 },
  rain     = { 0.92, 0.96, 1.02 },
  snow     = { 0.97, 1.00, 1.04 },
  dust     = { 1.05, 0.97, 0.88 },
  fog      = { 0.96, 0.98, 0.99 },
}

-- view = { yaw, pitch, mag, time, flights, dust, settings, focus, eye_x, eye_y, smoke }
function Scope.draw(world, view)
  cam.yaw, cam.pitch, cam.mag = view.yaw, view.pitch, view.mag
  cam.ppr = Scope.ppr(view.mag)
  cam.low = Adaptive.low(world, view.settings.detail)
  BANDS = cam.low and BANDS_LOW or BANDS_HIGH
  cam.warm = 1-world.sun.tod
  Air.begin(world,cam,view.time or 0)

  -- Begin single-pass optical lens canvas when shaders & canvases are supported.
  local use_lens = FX.begin_lens(Scope.cx, Scope.cy, Scope.r, cam.low)

  Art.sky(world,cam,Scope.cx,Scope.cy,Scope.r)

  -- Subtle soaring hawks circling high valley thermals above the ridgeline.
  if not cam.low and cam.weather ~= "rain" and cam.weather ~= "snow" and cam.weather ~= "fog" then
    local t = view.time or 0
    local wid = world.venue and world.venue.id or "prairie"
    local crown = (wid == "alpine" and 0.18) or (wid == "canyon" and 0.118) or (wid == "desert" and 0.013) or 0.010
    G.setColor(0.14, 0.16, 0.20, 0.52)
    for b = 1, 3 do
      local az = sin(t * (0.045 + b * 0.012) + b * 2.1) * 0.11 + (b - 2) * 0.035
      local el = crown + 0.014 + b * 0.008 + sin(t * 0.4 + b * 1.7) * 0.0025
      local bx = Scope.cx + (az - cam.yaw) * cam.ppr
      local by = Scope.cy - (el - cam.pitch) * cam.ppr
      if in_view(bx, by, -8) then
        local span = U.clamp(cam.ppr * (0.00055 + b * 0.00012), 2.5, 9.5)
        local flap = sin(t * (3.6 + b * 0.7) + b * 1.9) * span * 0.30
        G.line(bx - span, by - flap, bx - span * 0.32, by - span * 0.24, bx, by,
               bx + span * 0.32, by - span * 0.24, bx + span, by - flap)
      end
    end
  end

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
  Art.collect(world,cam,Scope.r,objs)
  for _, p in ipairs(view.dust or {}) do
    objs[#objs + 1] = { d = sqrt(p.x * p.x + p.z * p.z) - 0.5, kind = 4, o = p }
  end
  table.sort(objs, function(a, b) return a.d > b.d end)

  local j = 1
  local function draw_obj(ob)
    if ob.kind == 1 then draw_target(world, ob.o, view.time)
    elseif ob.kind == 2 then draw_flag(world, ob.o, view.time)
    elseif ob.kind == 3 then Art.draw(ob,cam,Scope.cx,Scope.cy)
    else draw_dust(ob.o) end
  end
  far_d = nil
  local use_mesh = ground_setup(cam.low)
  if use_mesh then
    local ok = pcall(ground_prepare, world)
    if not ok then Ground.ok = false; use_mesh = false end
  end
  local first, last
  local fog_drawn = false
  for bi = #BANDS, 1, -1 do
    local d = BANDS[bi]
    if not fog_drawn and d < 1250 then
      fog_drawn = true
      local fy = use_mesh and Ground.miny[bi] or nil
      if fy and fy < 1e8 then Air.valley_fog(cam, Scope.cx, Scope.cy, Scope.r, fy) end
    end
    while objs[j] and objs[j].d > d do
      draw_obj(objs[j])
      j = j + 1
    end
    if use_mesh then
      local lo = math.min(Ground.miny[bi], Ground.miny[bi-1])
      local hi = math.max(Ground.maxy[bi], Ground.maxy[bi-1])
      if lo <= Ground.cover[bi-1] and hi >= Scope.cy-Scope.r-4 then
        first, last = first or bi, bi
      end
      if first and (bi==1 or (objs[j] and objs[j].d > BANDS[bi-1])) then
        if not pcall(ground_draw, first, last) then
          Ground.ok, use_mesh = false, false
          for b=first,bi,-1 do draw_band(world, BANDS[b], b) end
        end
        first = nil
      end
    else
      draw_band(world, d, bi)
    end
  end
  while objs[j] do draw_obj(objs[j]); j = j + 1 end

  -- Bullet trace: refractive supersonic shock vapor swirl behind the bullet.
  if view.settings.trace then
    for _, fl in ipairs(view.flights or {}) do
      if fl.t < fl.res.tof then
        local S = require("src.shot")
        for k = 0, 6 do
          local p = S.position(fl.res.flight, fl.t - k * 0.022)
          if p and p.t > 0.04 then
            local sx, sy = proj(p.x, p.y, p.z)
            if in_view(sx, sy) then
              local f = 1 - k / 7
              local rad = math.max(1.2, 3.2 - k * 0.32)
              G.setColor(0.95, 0.97, 1.0, 0.32 * f)
              G.circle("line", sx, sy, rad + 0.9)
              G.setColor(0.18, 0.20, 0.24, 0.42 * f)
              G.circle("fill", sx, sy, rad * 0.78)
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
      G.setColor(1, 0.65, 0.18, 0.45)
      G.circle("fill", sx, sy, rad * 2.5)
      G.setColor(1, 0.78, 0.25, 0.80)
      G.circle("fill", sx, sy, rad * 1.5)
      G.setColor(1, 0.99, 0.90)
      G.circle("fill", sx, sy, rad)
    end
  end

  Air.particles(world,cam,Scope.cx,Scope.cy,Scope.r)

  -- Post-shot muzzle smoke wisps drifting lazily past the bottom of the glass.
  if view.smoke and view.smoke > 0 and not cam.low then
    local sm = U.clamp(view.smoke, 0, 1)
    local zn = world.zones and world.zones[1]
    local cross = zn and (-zn.wx * sin(cam.yaw) + zn.wz * cos(cam.yaw)) or 0
    local drift = (1 - sm) * cross * 18
    local t = view.time or 0
    for i = 1, 4 do
      local bx = Scope.cx + (i - 2.5) * 44 + drift + sin(t * 2.3 + i * 1.9) * 14
      local by = Scope.cy + Scope.r * 0.62 - (1 - sm) * (58 + i * 16)
      local rad = 32 + (1 - sm) * 52 + (i % 2) * 14
      local base_a = sm * 0.16
      G.setColor(0.84, 0.86, 0.88, base_a * 0.28)
      G.ellipse("fill", bx, by, rad * 1.38, rad * 1.12)
      G.setColor(0.86, 0.88, 0.90, base_a * 0.42)
      G.ellipse("fill", bx + 4, by - 3, rad * 0.94, rad * 0.80)
      G.setColor(0.88, 0.90, 0.91, base_a * 0.52)
      G.ellipse("fill", bx - 3, by - 5, rad * 0.54, rad * 0.48)
    end
  end

  -- The prop you are resting on is nearer than anything but the reticle.
  if view.prop then Props.draw(view.prop, view.prop_x, view.prop_y, cam.light, view.prop_away) end

  if use_lens then
    -- Compute smooth continuous mirage drift for the GPU refractive optics pass.
    local m_str, m_calm = 0, 0
    local m_dir, m_scroll = { 0, -1 }, { 0, 0 }
    if not view.no_mirage and cam.mag >= 8 then
      local cross = Mirage.crosswind(world, cam.yaw, view.focus or 800)
      local strength = Mirage.strength(world, cross) * (view.heat or 1) * U.clamp((cam.mag - 7) / 8, 0, 1)
      local t = view.time or 0
      local dt = Scope.mirage.t and U.clamp(t - Scope.mirage.t, 0, 0.1) or 0
      Scope.mirage.t = t
      local lean = Mirage.lean(cross)
      local spd = 0.22 + 0.52 * (cam.mag / 25)
      Scope.mirage.ox = (Scope.mirage.ox - cross * spd * dt) % 1000
      Scope.mirage.oy = (Scope.mirage.oy + Mirage.RISE * spd * dt) % 1000
      Scope.mirage.lean_now, Scope.mirage.strength_now, Scope.mirage.drawn = lean, strength, strength > 0.04 and 1 or 0
      m_str = strength
      m_calm = U.clamp(1 - math.abs(cross) / 1.2, 0, 1)
      m_dir = { sin(lean), -cos(lean) }
      m_scroll = { Scope.mirage.ox, Scope.mirage.oy }
    end
    local ok = FX.end_lens(Scope.cx, Scope.cy, Scope.r, {
      mirage_dir = m_dir,
      mirage_scroll = m_scroll,
      mirage_str = m_str,
      mirage_calm = m_calm,
      time = view.time or 0,
      eye = { view.eye_x or 0, view.eye_y or 0 },
      grade = WEATHER_GRADE[cam.weather] or WEATHER_GRADE.day,
      coating = cam.low and 0.35 or 0.72,
      edge_blur = cam.low and 0.0 or 0.75,
    })
    -- Draw crisp native-resolution FFP reticle on top of the optical lens.
    if not view.no_reticle then draw_reticle(view.mag, view.reticle) end
    if not ok then draw_mask() end
    -- Tactile machined matte-anodized scope ring accents around the bezel.
    if not cam.low then
      local cx, cy, R = Scope.cx, Scope.cy, Scope.r
      G.setColor(0.16, 0.19, 0.21, 0.85)
      G.setLineWidth(2)
      G.circle("line", cx, cy, R + 1.5)
      G.setColor(0.32, 0.37, 0.40, 0.55)
      G.setLineWidth(1)
      G.arc("line", "open", cx, cy, R + 3.5, -2.55, -0.55)
      -- Subtle top elevation & right windage turret cap shoulders outside lens
      G.setColor(0.11, 0.13, 0.15, 0.92)
      G.rectangle("fill", cx - 18, cy - R - 11, 36, 9, 2, 2)
      G.rectangle("fill", cx + R + 2, cy - 16, 9, 32, 2, 2)
      G.setColor(0.36, 0.41, 0.44, 0.72)
      for k = -14, 14, 4 do
        G.line(cx + k, cy - R - 10, cx + k, cy - R - 3)
      end
      for k = -12, 12, 4 do
        G.line(cx + R + 3, cy + k, cx + R + 10, cy + k)
      end
    end
  else
    if not view.no_mirage then draw_mirage(world, view.time or 0, view.focus, view.heat) end
    if not view.no_reticle then draw_reticle(view.mag, view.reticle) end
    draw_mask()
  end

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
        draw_tag(world.targets,tg,font,view.called==tg)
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
