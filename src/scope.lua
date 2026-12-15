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

local Ground = { ok = nil, az={}, cz={}, sz={}, cover={} }

-- A single texture sample. Vertex alpha carries the distance haze. The
-- default renderer also works on drivers where this shader is unavailable.
local function ground_shader()
  return G.newShader([[
    extern vec3 haze;
    vec4 effect(vec4 light, Image tile, vec2 uv, vec2 pixel) {
      vec3 albedo = Texel(tile,uv).rgb;
      return vec4(mix(albedo*light.rgb, haze, light.a), 1.0);
    }
  ]])
end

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
    local n = low and 8 or 14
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
    if Ground.shader==nil then
      local supported, shader = pcall(ground_shader)
      Ground.shader = supported and shader or false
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

local snowTint = {.89,.93,.99}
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
  local air = cam.air
  local S = GroundTex.TILE[v.id] or 20
  local sun = world.sun
  local K = 0.9 * (1.35 - sun.el)
  local L = cam.light
  local grass, far = v.grass, air.haze
  local dist, az, cz, sz = Ground.dist, Ground.az, Ground.cz, Ground.sz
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
    if snow then Ground.shader:send("haze",snowTint)
    else Ground.shader:send("haze",far) end
  end
  local cover = Scope.cy+Scope.r+4
  local reachedBottom = false
  for r = 0, nb do
    local d, row = dist[r], H[r]
    local miny, maxy = 1e9, -1e9
    for i = 0, n do
      local h = world:ground(d * cz[i], d * sz[i])
      row[i] = h
      local el = atan2(h,d)
      local sy = Scope.cy - (el - cam.pitch)*cam.ppr
      local vt = verts[r*(n+1)+i+1]
      vt[1],vt[2] = Scope.cx + (az[i]-cam.yaw)*cam.ppr,sy
      -- Mix world and angular coordinates to avoid long streaks.
      vt[3],vt[4] = d*sz[i]*.40/S + az[i]*13, el*26 + d*.026/S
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
    local row, near, farr = H[r], H[prev], H[nextRow]
    local haze = math.min(.79,1-exp(-d/5000)+air.mist*math.min(1,d/840))
    for i = 0, n do
      local x,z,h = d*cz[i],d*sz[i],row[i]
      local vt = verts[r*(n+1)+i+1]
      -- Slope of the ground in each direction, for the sun's light.
      local gx = (df ~= dn) and (farr[i] - near[i]) / (df - dn) or 0
      local i0, i1 = (i > 0) and i - 1 or i, (i < n) and i + 1 or i
      local gz = (row[i1] - row[i0]) / math.max(0.01, d * (az[i1] - az[i0]))
      local shade = 1 + U.clamp((-gx * sun.sx - gz * sun.sz) * K, -0.26, 0.3)
      local variation = U.noise(x / 140 + z / 55, 5)
      shade = shade * (.93 + .15 * variation)
      if v.strata then shade = shade * (.97 + .095*sin(h/7)) end
      local amount = haze
      if snow then
        local frost = h-snow-14*variation
        if frost>0 then amount=math.max(amount,math.min(.94,.64+frost/240)) end
        if cam.weather=="snow" then amount=math.max(amount,.33+.12*variation) end
      end
      if shader then
        vt[5],vt[6],vt[7],vt[8] = math.min(1,L[1]*shade),math.min(1,L[2]*shade),
          math.min(1,L[3]*shade),amount
      else
        for c=1,3 do
          local base = L[c]*shade*(tex and 1 or grass[c])
          local tint = far[c]/(tex and grass[c] or 1)
          vt[4+c]=math.min(1,base+(tint-base)*amount)
        end
        vt[8]=1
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
  -- A short contact shadow visually anchors the stand to the ground.
  G.setColor(.09,.07,.09,.37)
  G.ellipse("fill",gx,gy,math.max(2,w*.85),math.max(1,w*.09))
  if not cam.low and w>5 then
    local offset = cam.shadow*math.min(gy-py,w*2)*.46
    G.setColor(.1,.08,.13,.27)
    G.ellipse("fill",gx+offset,gy,w*.6+math.abs(offset)*.18,math.max(1,h*.085))
  end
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
    -- A body that tips back on its hinge: seen from the front it shortens.
    local f = tg.fall
    local hinge = py + h / 2
    local hh = math.max(1.5, h * (1 - f * 0.92))
    G.setColor(.16,.15,.16)
    G.rectangle("fill",gx-post*.65,hinge,post*1.3,math.max(1,gy-hinge))
    G.rectangle("fill",gx-w*.35,hinge,w*.7,math.max(1,post*.7))
    local sw = tg.swing * tg.h * k * 0.6
    px, py = px+sw, hinge-hh*.5
    Art.face(tg,px,py,w,hh)
  else
    -- Post and hanger (plates, gongs, bull plates).
    local top = cy - h/2 - math.max(1, .15*k)
    local span = w*.5+post*.6
    G.setColor(.14,.16,.19)
    for side=-1,1,2 do
      local x = gx + side*span - post*.5
      G.rectangle("fill",x,top,post,gy-top)
      if post>2 then
        G.setColor(.55,.58,.57)
        G.rectangle("fill",x,top,post*.32,gy-top)
        G.setColor(.14,.16,.19)
      end
    end
    G.rectangle("fill",gx-span-post,top-post*.5,2*(span+post),post)
    if post>=2 then
      G.setColor(.64,.68,.68)
      G.rectangle("fill",gx-span-post,top-post*.5,2*(span+post),math.max(1,post*.24))
      for side=-1,1,2 do
        local x = gx+side*span
        G.setColor(.1,.11,.13)
        G.rectangle("fill",x-post*1.35,gy-post*.55,post*2.7,post*.65)
        G.setColor(.98,.59,.12)
        G.rectangle("fill",x-post*.5,top+post,post,post*.66)
      end
      G.setColor(.14,.16,.19)
    end
    -- Plate (swinging after a hit; a gong swings wide).
    local sw = tg.swing * tg.h * k * ((kind == "gong") and 2.4 or 1.6)
    px, py = cx + sw, cy - math.abs(sw) * 0.15
    if w>6 then
      for side=-1,1,2 do
        G.line(gx+side*w*.22,top,px+side*w*.22,py-h*.3)
      end
    end
    Art.face(tg,px,py,w,h)
    -- A narrow reflection travels with the existing swing animation.
    if not cam.low and tg.round and w>16 then
      local a = -2.4 + U.clamp(tg.swing*4,-.6,.6)
      G.setColor(1,.98,.84,.72)
      local r = w*.41
      G.line(px+r*cos(a-.28),py+r*sin(a-.28),px+r*cos(a),py+r*sin(a),
        px+r*cos(a+.28),py+r*sin(a+.28))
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
  local segs = (cam.low or k<8) and 4 or 9
  local prevX, prevY, prevBottom
  local flap = time * (2 + speed * 0.9) + fl.phase
  for i = 0, segs do
    local f = i / segs
    local L = FW * f
    local ripple = (0.06 + 0.02 * speed) * sin(flap - f * 5) * f
    local dirx = wx * sin(lift) + (-wz) * ripple
    local dirz = wz * sin(lift) + wx * ripple
    local diry = -cos(lift) + .055*sin(flap-f*6)*f
    local ax, ay, az = fl.x + dirx * L, fl.y + POLE + diry * L, fl.z + dirz * L
    local s1x, s1y = proj(ax, ay, az)
    local s2x, s2y = proj(ax, ay - FH, az)
    if prevX then
      local fold = .5+.5*cos(flap-f*6)
      G.setColor(.81+.19*fold,.19+.21*fold,.065)
      G.polygon("fill", prevX, prevY, s1x, s1y, s2x, s2y, prevX, prevBottom)
      if k>4 then
        G.setColor(1,.84,.49)
        G.polygon("fill",prevX,prevY+FH*k*.1,s1x,s1y+FH*k*.1,
          s1x,s1y+FH*k*.18,prevX,prevY+FH*k*.18)
        G.setColor(.46,.11,.08,.65)
        G.line(prevX,prevBottom,s2x,s2y)
      end
    end
    prevX, prevY, prevBottom = s1x, s1y, s2y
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
    x = math.floor(t._sx+t._sw/2+5)
    y = math.floor(t._sy-h/2)
    if not tag_fits(targets,x,y,w,h) then return end
  end
  G.setColor(.05,.09,.12,.76)
  G.rectangle("fill",x-2,y,w+4,h,2)
  G.setColor(1,called and .85 or 1,called and .2 or .9)
  G.print(text,x,y)
end

-- view = { yaw, pitch, mag, time, flights, dust, settings, focus }
function Scope.draw(world, view)
  cam.yaw, cam.pitch, cam.mag = view.yaw, view.pitch, view.mag
  cam.ppr = Scope.ppr(view.mag)
  cam.low = Adaptive.low(world, view.settings.detail)
  BANDS = cam.low and BANDS_LOW or BANDS_HIGH
  cam.warm = 1-world.sun.tod
  Air.begin(world,cam,view.time or 0)
  Art.sky(world,cam,Scope.cx,Scope.cy,Scope.r)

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
  for bi = #BANDS, 1, -1 do
    local d = BANDS[bi]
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

  Air.particles(world,cam,Scope.cx,Scope.cy,Scope.r)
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
