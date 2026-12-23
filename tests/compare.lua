-- Runs the reference cases of refgen (Rust) through the Lua port.
package.path = arg[1] .. "/?.lua;" .. package.path
local B = require("ob.ballistics")
local f = string.format
local function out(case, pts)
  for _, p in ipairs(pts) do
    print(f("%s %.17e %.17e %.17e %.17e %.17e", case, p.range, p.height_above_los, p.windage, p.time, p.velocity))
  end
end
for _, m in ipairs({0.05, 0.5, 0.9, 0.95, 1.0, 1.05, 1.2, 2.0, 3.3, 5.0}) do
  print(f("cdG7 %.17e %.17e", m, B.G7.cd(m)))
  print(f("cdG1 %.17e %.17e", m, B.G1.cd(m)))
end
local function atm(alt, p, t, h) return B.site_atmosphere{altitude=alt, pressure=p, temperature=t, humidity=h} end
local a = atm(1000, 89000, 298.15, 0.4)
for _, alt in ipairs({500, 1000, 1050, 1300}) do
  local rho, c = a.air_at(alt); print(f("air %.17e %.17e %.17e", alt, rho, c))
end
local YD, MIL, FPS, IN = 0.9144, 1e-3, 0.3048, 0.0254
local r1 = {} for i = 0, 12 do r1[#r1+1] = 100*i*YD end
local s1 = {drag=B.G7, bc=0.326, mv=2710*FPS, atmosphere=a, elevation=10*MIL, sight_height=1.75*IN}
out("c1", B.trajectory(s1, r1))
local ze, zw = B.zero(s1, 100*YD); print(f("z1 %.17e %.17e", ze, zw))
local r2 = {} for i = 1, 10 do r2[#r2+1] = 100*i*YD end
out("c2", B.trajectory({drag=B.G1, bc=0.505, mv=2600*FPS, atmosphere=atm(0,101325,288.15,0),
  elevation=12*MIL, windage=0.5*MIL, cant=math.rad(2), los_angle=math.rad(5), sight_height=1.5*IN,
  earth={latitude=math.rad(45), azimuth=math.rad(90)}, wind={{start=0, down=-2, vert=0, cross=4.47}}}, r2))
local r3 = {} for i = 1, 16 do r3[#r3+1] = 100*i end
out("c3", B.trajectory({drag=B.G7, bc=0.381, mv=2750*FPS, atmosphere=atm(1500,84000,278.15,0.8),
  elevation=18*MIL, sight_height=2*IN, wind={{start=0,down=0,vert=0,cross=3},{start=250,down=1,vert=0,cross=-2},{start=700,down=-1.5,vert=0.3,cross=6}}}, r3))
local r4 = {} for i = 1, 6 do r4[#r4+1] = 50*i*YD end
out("c4", B.trajectory({drag=B.G1, bc=0.138, mv=1070*FPS, atmosphere=atm(300,97000,268.15,0.5),
  elevation=25*MIL, sight_height=1.5*IN, wind={{start=0,down=0,vert=0,cross=-2}}}, r4))
-- The modified point-mass model with the measured 168 gr match bullet.
local ref = require("ob.spin_tables")[1]
local function spun(twist)
  local mass, dia = 0.01089, ref.diameter -- kg, m, as the report gives them
  local md2 = mass * dia * dia
  return { mass = mass, diameter = dia, ix = ref.ix * md2, iy = ref.iy * md2, twist = twist * IN,
    damping = B.coefficient_table(ref.damping), lift = B.coefficient_table(ref.lift),
    overturning = B.coefficient_table(ref.overturning) }
end
local r5 = {} for i = 0, 8 do r5[#r5+1] = 100*i*YD end
local a5 = atm(0, 101325, 288.15, 0)
local c5 = B.trajectory({drag=B.G7, bc=0.243, mv=2400*FPS, atmosphere=a5, elevation=8*MIL, sight_height=1.6*IN, spin=spun(10)}, r5)
out("c5", c5)
for _, p in ipairs(c5) do print(f("s5 %.17e %.17e", p.spin_rate, p.stability)) end
out("c6", B.trajectory({drag=B.G7, bc=0.243, mv=2400*FPS, atmosphere=a5, elevation=8*MIL, sight_height=1.6*IN,
  cant=math.rad(2), los_angle=math.rad(-10), earth={latitude=math.rad(45), azimuth=math.rad(90)},
  wind={{start=0, down=-2, vert=0, cross=4.47}}, spin=spun(-12)}, r5))
