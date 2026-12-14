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
  for i=1,4 do gradients[i] = G.newQuad((i-1)*16+2,0,12,127,512,256) end
  sun = G.newQuad(64,0,128,127,512,256)
  clouds = G.newQuad(0,128,512,128,512,256)
end

function A.begin(world, cam, time)
  if not atlas then load() end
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
  G.draw(atlas,gradients[p.sky],left,cap,0,radius*2/12,400*scale/127)
  if p.sky==2 or p.sky==3 then
    local x = cx + (world.sun.sz*.047-cam.yaw)*cam.ppr
    G.draw(atlas,sun,x-64*scale,base-162*scale,0,scale,scale)
  end
  local t = cam.low and 0 or cam.clock
  local width = scale*512
  local x = left - ((cam.yaw*cam.ppr - radius - t*scale*(2+cam.breeze*4)) % width)
  local y = base - scale*218
  G.setColor(1,p.sky==3 and .82 or .98,p.sky==3 and .68 or 1,p.sky==4 and .66 or .43)
  if y < cy+radius and y+128*scale > top then
    while x < cx+radius do
      G.draw(atlas,clouds,x,y,0,scale,scale)
      x=x+width
    end
  end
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
  if cam.low or (kind~="snow" and kind~="rain" and kind~="dust") then return end
  local rain, dust = kind=="rain", kind=="dust"
  local t, span = cam.clock, 2*r
  local dx = dust and 52 or (rain and 37 or 12)
  local dy = dust and -6 or (rain and 215 or 34)
  if dust then G.setColor(1,.82,.48,.36)
  elseif rain then G.setColor(.80,.92,1,.36)
  else G.setColor(.98,1,1,.82) end
  for i=1,dust and 34 or #particles do
    local p=particles[i]
    local age=t*p.speed
    local drift=rain and 0 or math.sin(age*1.7+p.phase)*9
    local x=(p.x*span+dx*age+drift)%span-r
    local y=(p.y*span+dy*age)%span-r
    local d=x*x+y*y
    if d<(r-8)^2 and d>32^2 and clear(world.targets,cx+x,cy+y) then
      if rain then G.line(cx+x,cy+y,cx+x+1,cy+y+6*p.speed)
      else G.circle("fill",cx+x,cy+y,p.speed*(dust and 1.8 or 1.2),6) end
    end
  end
end
return A
