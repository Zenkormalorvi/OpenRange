-- Shared range sprites and a single resident skyline. All art is baked
-- offline by tools/range_art.py. Positions stay fixed as the view moves.
local G, U = love.graphics, require("src.util")
local Air = require("src.atmosphere")
local A = {}
local abs, atan = math.abs, math.atan
local rows = {prairie=0, canyon=1, desert=2, alpine=3}
local crowns = {prairie=.010, canyon=.118, desert=.013, alpine=.18}
local faces, plants, skyline, location
local face, plant, panorama = {}, {}, nil
local kinds = {ipsc=0, walker=0, popper=1, plate=2, gong=4, bull=5}

local function atlas(name, mip)
  local path = "src/art/"..name..".png"
  local ok, img = pcall(G.newImage, path, {mipmaps=mip})
  -- Older GLES drivers can reject mipmaps for non-power-of-two images.
  if not ok then return G.newImage(path) end
  img:setFilter("linear", "linear")
  if mip then img:setMipmapFilter("linear") end
  return img
end

function A.sky(world, cam, cx, cy, radius)
  local id = world.venue.id
  if not faces then
    faces, plants = atlas("faces",true), atlas("flora",true)
    for i=0,11 do face[i]=G.newQuad(i%6*192,math.floor(i/6)*192,192,192,1152,384) end
    for i=0,31 do plant[i]=G.newQuad(i%8*128,math.floor(i/8)*128,128,128,1024,512) end
    panorama=G.newQuad(0,0,1024,256,1024,256)
  end
  if id ~= location then
    if skyline and skyline.release then skyline:release() end
    skyline, location = atlas(id,false), id
  end
  -- The horizon follows the far terrain crest. Repeat in world space,
  -- keeping the painted scale fixed while the camera pans.
  Air.sky(world,cam,cx,cy,radius,crowns[id])
  local s = cam.ppr / 9600
  local y = cy + (cam.pitch-crowns[id])*cam.ppr - 203*s
  if y > cy+radius or y+256*s < cy-radius then return end
  local L, H = cam.light, cam.air.haze
  -- Gently tint the far horizon into atmospheric haze so ridges recede naturally.
  local hf = math.min(0.58, 0.14 + cam.air.mist * 0.72)
  G.setColor(L[1]+(H[1]-L[1])*hf, L[2]+(H[2]-L[2])*hf, L[3]+(H[3]-L[3])*hf, 1-cam.air.mist*.44)
  local period = 1024*s
  local x = cx - radius - ((cam.yaw*cam.ppr + 668*s - radius) % period)
  while x < cx+radius do
    G.draw(skyline,panorama,x,y,0,s,s)
    x=x+period
  end
  -- Soft misty veil along the lower horizon seam so terrain blends seamlessly.
  local base_y = y + 188*s
  local veil_h = math.max(10, 48*s)
  if base_y < cy+radius and base_y+veil_h > cy-radius then
    for i = 1, 3 do
      local f = i / 3
      G.setColor(H[1], H[2], H[3], (0.12 + cam.air.mist * 0.25) * f)
      G.rectangle("fill", cx-radius, base_y + (i-1)*(veil_h/3), radius*2, veil_h/3 + 1)
    end
  end
end

function A.face(tg,x,y,w,h)
  local i = tg.kind=="plate" and tg.round and 3 or kinds[tg.kind]
  if w<20 then i=i+6 end
  G.setColor(1,1,1)
  G.draw(faces,face[i],x-w*.5,y-h*.5,0,w/192,h/192)
  if tg.flash>0 then
    G.setColor(1,1,0.8,.75)
    if tg.round then G.circle("fill",x,y,w*.5)
    elseif tg.kind~="ipsc" and tg.kind~="walker" then G.rectangle("fill",x-w*.5,y-h*.5,w,h) end
  end
end

-- Keep foreground decorations outside each target's entire path. Use
-- a separate random stream so changing scenery cannot affect the game.
local function scatter(world)
  local rng=U.rng(3743+math.floor(world.ridge_seed*100))
  local venue=world.venue.id
  local row=rows[venue]*8
  local clear={}
  for i,t in ipairs(world.targets) do
    local travel = t.motion and t.motion.amp or 0
    local d=math.sqrt(t.x0*t.x0+t.z0*t.z0)
    local low, high=t.y, t.y
    if t.motion then
      for j=-8,8 do
        local off=travel*j/8
        local y=world:ground(t.x0-off*math.sin(t.bearing), t.z0+off*math.cos(t.bearing))+t.yoff+t.h/2
        low, high=math.min(low,y), math.max(high,y)
      end
    end
    local pad=t.h/d+.001
    clear[i]={az=t.bearing, half=(travel+t.w*.7)/d+.0006, bottom=atan(low/d)-pad, top=atan(high/d)+pad}
  end
  -- Fixed angular bins keep the per-frame walk local to this view.
  local out={}
  for i=-12,12 do out[i]={} end
  local function blocked(az, el, extent)
    for _,t in ipairs(clear) do
      if abs(az-t.az)<extent*.58+t.half and el+extent>t.bottom and el-extent*.15<t.top then return true end
    end
    return false
  end
  local function place(d,az,size,col)
    local extent=size/d
    local el=atan(world:ground(d*math.cos(az),d*math.sin(az))/d)
    if blocked(az, el, extent) then return end
    local bin=out[math.floor(az*40)]
    if not bin then return end
    local organic = col<2 or col==4 or (col>=5 and venue~="canyon")
    bin[#bin+1]={d=d, kind=3, az=az, el=el, size=extent, sprite=plant[row+col],
      sway=organic and (col<2 and .057 or .021) or 0,
      height=col>=5 and .85 or .43,
      light=rng.range(.83,1), fade=math.min(.42,d/5500), sparse=#bin%5==0 or (col>=5 and #bin%3==0)}
  end
  local function place_prop(d, az, size, prop_kind, label)
    local extent = size / d
    local el = atan(world:ground(d * math.cos(az), d * math.sin(az)) / d)
    if blocked(az, el, extent * 1.2) then return end
    local bin = out[math.floor(az * 40)]
    if not bin then return end
    bin[#bin+1] = {
      d=d, kind=3, prop=prop_kind, label=label, az=az, el=el, size=extent,
      light=rng.range(.86, 1.0), fade=math.min(.44, d/5200), sparse=true
    }
  end
  for _,s in ipairs(world.scrub) do
    local d=math.sqrt(s.x*s.x+s.z*s.z)
    place(d,atan(s.z/s.x),s.s*1.3,s.rock and 3 or 4)
  end
  for i=1,380 do
    local az = rng.range(-.19,.19)
    local d = 95*math.exp(rng.range(0,3.4))
    if i%5==0 and d>420 then
      place(d,az,rng.range(3.2,9.5),rng.range(0,1)<.5 and 5 or 6)
    else
      local size=rng.range(.48,1.32)
      place(d,az,size,math.floor(rng.range(0,4)))
      place(d+1,az+size*.75/d,size*.66,0)
    end
  end
  -- Clusters along valley walls, with gaps between stands.
  if venue=="alpine" or venue=="canyon" or venue=="prairie" then
    local clusters = (venue == "prairie") and 34 or 54
    for i=1,clusters do
      local az = rng.range(-.15,.15)
      local d = rng.range(480,2250)
      local cnt = (venue=="canyon" and 3 or (venue=="prairie" and 5 or 7))
      for j=1,cnt do
        place(d+rng.range(-28,28),az+rng.range(-.009,.009),
          rng.range(4.2,12.5),j%2+5)
      end
    end
  end
  -- Small groups of wildflowers / bunchgrass last to preserve the main layout.
  if venue=="prairie" or venue=="alpine" then
    for i=1,42 do
      local az = rng.range(-.115,.115)
      local d = rng.range(105,395)
      for j=1,3 do
        place(d+j*1.5,az+j*.002,rng.range(.56,.95),j==2 and 0 or 1)
      end
    end
  end
  -- Authentic range yardage marker boards along the range flanks (200 - 1000 yd).
  local yd_m = 0.9144
  for _, yd in ipairs({200, 400, 600, 800, 1000}) do
    local d = yd * yd_m
    if d <= (world.far or 1000) * 1.15 then
      local side = ((yd / 200) % 2 == 0) and 1 or -1
      local az = side * rng.range(0.068, 0.115)
      place_prop(d, az, 1.55, "yardage", tostring(yd))
    end
  end
  -- Venue-specific authentic mid-range landmarks outside all firing lanes.
  for i = 1, 7 do
    local side = (i % 2 == 0) and 1 or -1
    local d = rng.range(190, math.min(1150, (world.far or 900) * 1.1))
    local az = side * rng.range(0.085, 0.165)
    if venue == "prairie" then
      place_prop(d, az, rng.range(2.2, 3.2), "fence")
    elseif venue == "alpine" then
      place_prop(d, az, rng.range(2.6, 3.8), (i % 3 == 0) and "cairn" or "snowfence")
    elseif venue == "desert" then
      place_prop(d, az, rng.range(1.6, 2.4), (i % 2 == 0) and "barrel" or "fence")
    else
      place_prop(d, az, rng.range(2.0, 3.0), "cairn")
    end
  end
  return out
end

local cache=setmetatable({}, {__mode="k"})
function A.collect(world,cam,radius,objects)
  local items=cache[world]
  if not items then items=scatter(world) cache[world]=items end
  local hf=radius/cam.ppr
  local span=hf+140/cam.ppr
  for b=math.max(-12,math.floor((cam.yaw-span)*40)),math.min(12,math.floor((cam.yaw+span)*40)) do
    for _,s in ipairs(items[b]) do
      local size=s.size*cam.ppr
      local max_sz = s.prop and 140 or 132
      if (not cam.low or s.sparse) and size>=4 and size<max_sz then
        local dx, dy=s.az-cam.yaw, s.el-cam.pitch+s.size*.36
        local bound=hf+s.size*.75
        if dx*dx+dy*dy<bound*bound then objects[#objects+1]=s end
      end
    end
  end
end

local function draw_prop(s, cam, x, y, size, r, g, b, opacity)
  local p = s.prop
  -- Contact shadow beneath landmark
  G.setColor(0.06, 0.07, 0.09, opacity * 0.42)
  G.ellipse("fill", x + cam.shadow * size * 0.14, y, size * 0.52, math.max(1.2, size * 0.10))
  if p == "yardage" then
    -- Weathered timber post + crisp white/black range distance board
    local pw = math.max(1.4, size * 0.09)
    local ph = size * 0.92
    G.setColor(0.32 * r, 0.24 * g, 0.17 * b, opacity)
    G.rectangle("fill", x - pw * 0.5, y - ph, pw, ph)
    local bw, bh = size * 0.68, size * 0.34
    local bx, by = x - bw * 0.5, y - ph - bh * 0.22
    G.setColor(0.18 * r, 0.18 * g, 0.19 * b, opacity)
    G.rectangle("fill", bx - 1, by - 1, bw + 2, bh + 2)
    G.setColor(0.88 * r, 0.86 * g, 0.80 * b, opacity)
    G.rectangle("fill", bx, by, bw, bh)
    if size >= 20 and s.label and G.getFont then
      local font = G.getFont()
      if font then
        local tw, th = font:getWidth(s.label), font:getHeight()
        local sc = math.min((bw * 0.84) / math.max(1, tw), (bh * 0.82) / math.max(1, th))
        if sc >= 0.35 then
          G.setColor(0.12, 0.13, 0.14, opacity * 0.92)
          G.print(s.label, x - tw * sc * 0.5, by + (bh - th * sc) * 0.5, 0, sc, sc)
        end
      end
    end
  elseif p == "fence" or p == "snowfence" then
    -- Weathered wooden split-rail or alpine timber snow-fence span
    local span = size * 1.45
    local h = size * 0.52
    local pw = math.max(1.2, size * 0.06)
    G.setColor(0.36 * r, 0.28 * g, 0.21 * b, opacity)
    G.rectangle("fill", x - span * 0.5, y - h, pw, h)
    G.rectangle("fill", x + span * 0.5 - pw, y - h, pw, h)
    if p == "snowfence" then
      G.rectangle("fill", x - pw * 0.5, y - h, pw, h)
      G.setColor(0.46 * r, 0.39 * g, 0.32 * b, opacity)
      for k = 1, 3 do
        local ry = y - h * (0.28 + k * 0.22)
        G.rectangle("fill", x - span * 0.52, ry, span * 1.04, math.max(1, size * 0.055))
      end
    else
      G.setColor(0.44 * r, 0.35 * g, 0.26 * b, opacity)
      G.rectangle("fill", x - span * 0.54, y - h * 0.82, span * 1.08, math.max(1, size * 0.055))
      G.rectangle("fill", x - span * 0.54, y - h * 0.44, span * 1.08, math.max(1, size * 0.055))
    end
  elseif p == "barrel" then
    -- Weathered rusted desert range 55-gal drum
    local bw, bh = size * 0.44, size * 0.62
    G.setColor(0.42 * r, 0.26 * g, 0.18 * b, opacity)
    G.rectangle("fill", x - bw * 0.5, y - bh, bw, bh)
    G.setColor(0.56 * r, 0.36 * g, 0.24 * b, opacity)
    G.rectangle("fill", x - bw * 0.5, y - bh, bw * 0.35, bh)
    G.setColor(0.24 * r, 0.16 * g, 0.12 * b, opacity)
    G.rectangle("fill", x - bw * 0.52, y - bh * 0.68, bw * 1.04, math.max(1, bh * 0.07))
    G.rectangle("fill", x - bw * 0.52, y - bh * 0.34, bw * 1.04, math.max(1, bh * 0.07))
  else
    -- Stacked weathered stone trail cairn (canyon / alpine)
    G.setColor(0.48 * r, 0.44 * g, 0.40 * b, opacity)
    G.ellipse("fill", x, y - size * 0.14, size * 0.30, size * 0.14)
    G.setColor(0.56 * r, 0.52 * g, 0.48 * b, opacity)
    G.ellipse("fill", x - size * 0.03, y - size * 0.31, size * 0.21, size * 0.11)
    G.setColor(0.62 * r, 0.58 * g, 0.54 * b, opacity)
    G.ellipse("fill", x + size * 0.02, y - size * 0.44, size * 0.12, size * 0.08)
  end
end

function A.draw(s,cam,cx,cy)
  local size=s.size*cam.ppr
  local x=cx+(s.az-cam.yaw)*cam.ppr
  local y=cy+(cam.pitch-s.el)*cam.ppr
  local L, H = cam.light, cam.air.haze
  local k=s.light
  local edge=math.min(1,(size-3)/3,(132-size)/16)
  local opacity=edge*(1-s.fade*0.42*(1+cam.air.mist))
  if opacity<=0 then return end
  -- Blend distant objects into atmospheric aerial perspective so they sit naturally in the valley.
  local fog = math.min(0.74, s.fade * (0.95 + cam.air.mist * 1.1))
  local r = k*L[1] + (H[1] - k*L[1]) * fog
  local g = k*L[2] + (H[2] - k*L[2]) * fog
  local b = k*L[3] + (H[3] - k*L[3]) * fog
  if s.prop then
    draw_prop(s, cam, x, y, size, r, g, b, opacity)
    return
  end
  local shear = 0
  if not cam.low and size>10 then
    local len = cam.shadow*s.height*size*.7
    local width = size*.7+abs(len)
    G.setColor(1,1,1,opacity*(.78-cam.air.mist*.85))
    G.draw(plants,plant[7],x+len*.45-width*.5,y-size*.155,0,width/128,size*.31/128)
    if s.sway>0 then
      -- Bend plants using the true local wind zone speed and crosswind direction.
      local zn = cam.world and cam.world:zone_at(s.d)
      local cross = zn and (-zn.wx * math.sin(cam.yaw) + zn.wz * math.cos(cam.yaw)) or 0
      local spd = zn and zn.speed or (cam.breeze * 4.5)
      local lean = U.clamp(cross / 6.5, -1.35, 1.35)
      local gust = math.min(1.4, spd * 0.24)
      local phase = cam.clock*(2.1 + spd*0.35)+s.az*48+s.d*.04
      local flutter = (math.sin(phase)+.42*math.sin(phase*2.6+s.d*.11))*gust
      shear = s.sway * (lean * 0.95 + flutter * 0.65)
    end
  end
  G.setColor(r, g, b, opacity)
  -- Shear about the roots. The ground contact stays fixed.
  G.draw(plants,s.sprite,x-size*.5+size*.86*shear,y-size*.86,0,size/128,size/128,0,0,-shear,0)
end

return A
