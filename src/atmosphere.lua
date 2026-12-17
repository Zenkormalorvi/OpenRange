-- Cosmetic layers only. No random draws from the shared simulation.
local G = love.graphics
local A = {}
local atlas, sun, clouds
local gradients = {}
local caps = {{40,119,173},{81,93,153},{67,82,138},{82,105,129}}
local profiles = {
  day      = {sky=1, light={1,.99,.98}, haze={.67,.78,.82}, mist=.05},
  dawn     = {sky=2, light={1,.84,.78}, haze={.91,.66,.62}, mist=.19},
  sunset   = {sky=3, light={1,.77,.60}, haze={.94,.56,.42}, mist=.14},
  overcast = {sky=4, light={.82,.88,.96}, haze={.65,.74,.79}, mist=.22},
  rain     = {sky=4, light={.72,.81,.88}, haze={.56,.68,.74}, mist=.31},
  snow     = {sky=4, light={.86,.93,1}, haze={.78,.87,.94}, mist=.34},
  dust     = {sky=1, light={1,.86,.72}, haze={.94,.74,.50}, mist=.30},
  fog      = {sky=4, light={.86,.91,.94}, haze={.78,.83,.83}, mist=.44},
}

function A.condition(world)
  local wet = world.ridge_seed % 1
  local id = world.venue.id
  if wet < .18 then
    if id == "alpine" then return "snow" end
    if id == "desert" or id == "canyon" then return "dust" end
    return "rain"
  end
  if wet < .26 and id ~= "desert" then return "fog" end
  if wet < .36 then return "overcast" end
  if world.sun.tod < .32 then return world.sun.sz < 0 and "dawn" or "sunset" end
  return "day"
end

local function load()
  atlas = G.newImage("src/art/atmosphere.png")
  atlas:setFilter("linear", "linear")
  for i=1,4 do gradients[i] = G.newQuad((i-1)*32+4,0,24,254,1024,512) end
  sun = G.newQuad(128,0,256,254,1024,512)
  clouds = G.newQuad(0,256,1024,256,1024,512)
end

function A.begin(world, cam, time)
  if not atlas then load() end
  cam.world = world
  cam.weather = A.condition(world)
  cam.air = profiles[cam.weather]
  cam.light = cam.air.light
  cam.clock = time
  cam.shadow = -world.sun.sz * math.min(2.6, world.sun.shadow)
  cam.breeze = math.min(1, world.base_speed*.22)
end

function A.sky(world, cam, cx, cy, radius, crest)
  local p = cam.air
  local scale = cam.ppr / 9600
  local base = cy + (cam.pitch-crest)*cam.ppr
  local left, top = cx-radius, cy-radius
  if base < top-60*scale then return end
  -- The tops of the gradients match the solid cap above them.
  local cap = base - 340*scale
  G.setColor(1,1,1)
  if cap > top then
    local col = caps[p.sky]
    G.setColor(col[1]/255,col[2]/255,col[3]/255)
    G.rectangle("fill",left,top,radius*2,math.min(radius*2,cap-top+1))
    G.setColor(1,1,1)
  end
  G.draw(atlas,gradients[p.sky],left,cap,0,radius*2/24,400*scale/254)
  local sun_x = cx + (world.sun.sz*.055-cam.yaw)*cam.ppr
  local sun_y = base - (p.sky==1 and 210 or 158)*scale
  if p.sky==2 or p.sky==3 then
    G.draw(atlas,sun,sun_x-64*scale,sun_y,0,scale*0.5,scale*0.5)
  elseif p.sky==1 and not cam.low then
    G.setColor(1, 0.98, 0.90, 0.42)
    G.draw(atlas,sun,sun_x-72*scale,sun_y-22*scale,0,scale*0.58,scale*0.58)
  end
  local t = cam.low and 0 or cam.clock
  local cr, cg, cb = 1, p.sky==3 and .84 or .98, p.sky==3 and .70 or 1
  -- Far high-altitude wispy photographic cloud deck (slower parallax).
  if not cam.low then
    local fscale = scale * 0.38
    local fwidth = fscale * 1024
    local fx = left - ((cam.yaw*cam.ppr*0.72 - radius - t*scale*(1.2+cam.breeze*2.2)) % fwidth)
    local fy = base - scale*270
    G.setColor(cr, cg, cb, p.sky==4 and .46 or .32)
    if fy < cy+radius and fy+256*fscale > top then
      while fx < cx+radius do
        G.draw(atlas,clouds,fx,fy,0,fscale,fscale)
        fx=fx+fwidth
      end
    end
  end
  -- Primary volumetric cumulus cloud deck driven by breeze.
  local cscale = scale * 0.54
  local width = cscale*1024
  local x = left - ((cam.yaw*cam.ppr - radius - t*scale*(2+cam.breeze*4)) % width)
  local y = base - scale*228
  G.setColor(cr, cg, cb, p.sky==4 and .78 or .58)
  if y < cy+radius and y+256*cscale > top then
    while x < cx+radius do
      G.draw(atlas,clouds,x,y,0,cscale,cscale)
      x=x+width
    end
  end
  -- Soft feathered additive crepuscular sunbeams (volumetric god-rays) in clear/dawn/sunset skies.
  if not cam.low and (p.sky == 1 or p.sky == 2 or p.sky == 3) and G.setBlendMode then
    local sx = cx + (world.sun.sz * 0.08 - cam.yaw) * cam.ppr * 0.45
    local sy = base - 215 * scale
    local strength = (p.sky == 3 and 0.052) or (p.sky == 2 and 0.044) or 0.024
    local rr, gg, bb = (p.sky == 3 and 1.0 or 0.99), (p.sky == 3 and 0.80 or 0.94), (p.sky == 3 and 0.56 or 0.82)
    G.setBlendMode("add")
    for k = -2, 2 do
      local drift = math.sin(t * 0.14 + k * 1.3) * 0.035
      local ang = 0.24 * k + drift - world.sun.sz * 0.28
      local w0 = 10 + math.abs(k) * 3.5
      local w1 = 76 + (k % 2 == 0 and 20 or 0)
      local len = radius * 2.15
      local dx, dy = math.sin(ang), math.cos(ang)
      local px, py = dy, -dx
      local base_a = strength * (1.0 - math.abs(k) * 0.16)
      -- 3 nested widths x 3 lengthwise attenuation bands eliminate any hard geometric shaft edges.
      for layer = 1, 3 do
        local wm = (layer == 1 and 1.45) or (layer == 2 and 0.92) or 0.46
        local lm = (layer == 1 and 0.28) or (layer == 2 and 0.36) or 0.36
        for seg = 0, 2 do
          local f0, f1 = seg / 3, (seg + 1) / 3
          local fa = (seg == 0 and 1.0) or (seg == 1 and 0.58) or 0.22
          local wa = (w0 + (w1 - w0) * f0) * wm
          local wb = (w0 + (w1 - w0) * f1) * wm
          local ax, ay = sx + dx * (len * f0), sy + dy * (len * f0)
          local bx, by = sx + dx * (len * f1), sy + dy * (len * f1)
          G.setColor(rr, gg, bb, base_a * lm * fa)
          G.polygon("fill",
            ax - px * wa, ay - py * wa,
            ax + px * wa, ay + py * wa,
            bx + px * wb, by + py * wb,
            bx - px * wb, by - py * wb)
        end
      end
    end
    G.setBlendMode("alpha")
  end
end

-- Soft feathered horizontal valley ground-fog ribbon pooled in distant terrain hollows.
function A.valley_fog(cam, cx, cy, radius, band_y)
  if cam.low or not band_y then return end
  local H = cam.air.haze
  local mist = cam.air.mist
  local amt = (cam.weather == "fog" and 0.22) or (cam.weather == "dawn" and 0.15)
    or (cam.weather == "sunset" and 0.12) or (cam.weather == "snow" and 0.14)
    or (cam.weather == "rain" and 0.13) or (0.055 + mist * 0.14)
  local h = math.max(22, radius * 0.24)
  local y0 = band_y - h * 0.48
  if y0 > cy + radius or y0 + h < cy - radius then return end
  -- 10 soft horizontal bell-curve strips (sin^2 falloff top & bottom) -> zero crisp oval edges.
  local slices = 10
  local sh = h / slices
  local drift = math.sin(cam.clock * 0.22) * 10
  for i = 0, slices - 1 do
    local u = (i + 0.5) / slices
    local bell = math.sin(math.pi * u)
    bell = bell * bell
    local wave = 0.88 + 0.12 * math.sin(cam.clock * 0.31 + i * 0.9)
    G.setColor(H[1], H[2], H[3], amt * bell * wave)
    G.rectangle("fill", cx - radius - 2, y0 + i * sh, radius * 2 + 4, sh + 1.2)
  end
  -- Soft subtle sunlit upper mist wisp
  G.setColor(math.min(1, H[1] * 1.06), math.min(1, H[2] * 1.05), math.min(1, H[3] * 1.03), amt * 0.35)
  G.rectangle("fill", cx - radius + drift, y0 + h * 0.32, radius * 2, h * 0.24)
end

-- Repeatable, time-based motion. Skip the middle and each visible face.
local particles = {}
local rng = require("src.util").rng(937)
for i=1,72 do
  particles[i]={x=rng.next(),y=rng.next(),speed=rng.range(.66,1.25),phase=rng.range(0,6.28)}
end
local function clear(targets,x,y)
  for _,t in ipairs(targets) do
    if t._sx and math.abs(t._sx-x)<t._sw*.5+9 and math.abs(t._sy-y)<t._sh*.5+9 then return false end
  end
  return true
end

function A.particles(world,cam,cx,cy,r)
  local kind = cam.weather
  if cam.low then return end
  local rain, dust, snow = kind=="rain", kind=="dust", kind=="snow"
  local motes = (not rain and not dust and not snow) and (kind=="day" or kind=="dawn" or kind=="sunset") and cam.breeze > 0.14
  if not (rain or dust or snow or motes) then return end
  -- Slant particles using the shooter's local crosswind vector.
  local zn = world.zones and world.zones[1]
  local cross = zn and (-zn.wx * math.sin(cam.yaw) + zn.wz * math.cos(cam.yaw)) or 0
  local t, span = cam.clock, 2*r
  local dx = dust and (cross * 14 + (cross >= 0 and 18 or -18))
    or (rain and (cross * 10) or (snow and (cross * 9) or (cross * 11)))
  local dy = dust and -5 or (rain and 215 or (snow and 34 or -4))
  local slant = rain and math.max(-6, math.min(6, cross * 0.55)) or 0
  if dust then G.setColor(1,.82,.48,.38)
  elseif rain then G.setColor(.80,.92,1,.38)
  elseif snow then G.setColor(.98,1,1,.84)
  else G.setColor(1,.95,.78,.26) end
  local count = motes and 22 or (dust and 38 or #particles)
  for i=1,count do
    local p=particles[i]
    local age=t*p.speed
    local drift=rain and 0 or math.sin(age*1.7+p.phase)*(motes and 14 or 9)
    local x=(p.x*span+dx*age+drift)%span-r
    local y=(p.y*span+dy*age)%span-r
    local d=x*x+y*y
    if d<(r-8)^2 and d>32^2 and clear(world.targets,cx+x,cy+y) then
      if rain then G.line(cx+x,cy+y,cx+x+slant,cy+y+6*p.speed)
      else G.circle("fill",cx+x,cy+y,p.speed*(motes and 1.1 or (dust and 1.8 or 1.25)),6) end
    end
  end
end
return A
