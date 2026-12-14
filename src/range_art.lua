-- Shared range sprites and a single resident skyline. All art is baked
-- offline by tools/range_art.py. Positions stay fixed as the view moves.
local G, U = love.graphics, require("src.util")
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
  img:setFilter("linear", mip and "linear" or "nearest")
  if mip then img:setMipmapFilter("linear") end
  return img
end

function A.sky(world, cam, cx, cy, radius)
  local id = world.venue.id
  if not faces then
    faces, plants = atlas("faces",true), atlas("flora",true)
    for i=0,11 do face[i]=G.newQuad(i%6*96,math.floor(i/6)*96,96,96,576,192) end
    for i=0,31 do plant[i]=G.newQuad(i%8*64,math.floor(i/8)*64,64,64,512,256) end
    panorama=G.newQuad(0,0,1024,256,1024,256)
  end
  if id ~= location then
    if skyline and skyline.release then skyline:release() end
    skyline, location = atlas(id,false), id
  end
  -- The horizon follows the far terrain crest. Repeat in world space,
  -- keeping the painted scale fixed while the camera pans.
  local s = cam.ppr / 7900
  local y = cy + (cam.pitch-crowns[id])*cam.ppr - 203*s
  if y > cy+radius or y+256*s < cy-radius then return end
  local L = cam.light
  G.setColor(L[1],L[2],L[3])
  local period = 1024*s
  local x = cx - radius - ((cam.yaw*cam.ppr + 668*s - radius) % period)
  while x < cx+radius do
    G.draw(skyline,panorama,x,y,0,s,s)
    x=x+period
  end
end

function A.face(tg,x,y,w,h)
  local i = tg.kind=="plate" and tg.round and 3 or kinds[tg.kind]
  if w<20 then i=i+6 end
  G.setColor(1,1,1)
  G.draw(faces,face[i],x-w*.5,y-h*.5,0,w/96,h/96)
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
  local function place(d,az,size,col)
    local extent=size/d
    local el=atan(world:ground(d*math.cos(az),d*math.sin(az))/d)
    for _,t in ipairs(clear) do
      if abs(az-t.az)<extent*.55+t.half and el+extent>t.bottom and el-extent*.15<t.top then return end
    end
    local bin=out[math.floor(az*40)]
    bin[#bin+1]={d=d, kind=3, az=az, el=el, size=extent, sprite=plant[row+col],
      light=rng.range(.83,1), fade=math.min(.42,d/5500), sparse=#bin%5==0 or (col>=5 and #bin%3==0)}
  end
  for _,s in ipairs(world.scrub) do
    local d=math.sqrt(s.x*s.x+s.z*s.z)
    place(d,atan(s.z/s.x),s.s*1.3,s.rock and 3 or 4)
  end
  for i=1,360 do
    local az = rng.range(-.19,.19)
    local d = 95*math.exp(rng.range(0,3.4))
    if i%5==0 and d>420 then
      place(d,az,rng.range(3,9),rng.range(0,1)<.5 and 5 or 6)
    else
      local size=rng.range(.45,1.25)
      place(d,az,size,math.floor(rng.range(0,4)))
      place(d+1,az+size*.75/d,size*.66,0)
    end
  end
  -- Clusters along valley walls, with gaps between stands.
  if venue=="alpine" or venue=="canyon" then
    for i=1,54 do
      local az = rng.range(-.15,.15)
      local d = rng.range(510,2150)
      for j=1,(venue=="canyon" and 3 or 7) do
        place(d+rng.range(-28,28),az+rng.range(-.009,.009),
          rng.range(4,12),j%2+5)
      end
    end
  end
  return out
end

local cache=setmetatable({}, {__mode="k"})
function A.collect(world,cam,radius,objects)
  local items=cache[world]
  if not items then items=scatter(world) cache[world]=items end
  local hf=radius/cam.ppr
  local span=hf+124/cam.ppr
  for b=math.max(-12,math.floor((cam.yaw-span)*40)),math.min(12,math.floor((cam.yaw+span)*40)) do
    for _,s in ipairs(items[b]) do
      local size=s.size*cam.ppr
      if (not cam.low or s.sparse) and size>=4 and size<124 then
        local dx, dy=s.az-cam.yaw, s.el-cam.pitch+s.size*.36
        local bound=hf+s.size*.7
        if dx*dx+dy*dy<bound*bound then objects[#objects+1]=s end
      end
    end
  end
end

function A.draw(s,cam,cx,cy)
  local size=s.size*cam.ppr
  local x=cx+(s.az-cam.yaw)*cam.ppr
  local y=cy+(cam.pitch-s.el)*cam.ppr
  local L=cam.light
  local k=s.light
  local opacity=math.min(1,(size-3)/3,(124-size)/16)-s.fade
  if opacity<=0 then return end
  G.setColor(k*L[1],k*L[2],k*L[3],opacity)
  G.draw(plants,s.sprite,x-size*.5,y-size*.86,0,size/64,size/64)
end

return A
