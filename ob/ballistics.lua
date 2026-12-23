-- ob/ballistics.lua
--
-- A Lua port of the point-mass trajectory solver of OpenBallistics
-- (crates/openballistics, MPL-2.0). It follows the Rust code equation for
-- equation so that a shot in the game lands where the library says it would:
--
--   * drag: the G1 function from the 1924 Ordnance table (log10 G
--     interpolated in ln(v^2/100)) and the G7 BRL table, both with the
--     library's shape-preserving cubic Hermite interpolation
--     (drag.rs, drag/g1.rs, drag/standard.rs);
--   * air: SiteAtmosphere from station pressure, temperature and humidity,
--     CIPM-2007 moist-air density, lapse with height (atmosphere.rs);
--   * motion: McCoy (8.1)-(8.6) point mass in the earth frame, with optional
--     Coriolis (effects.rs) and wind piecewise constant in horizontal range
--     (trajectory/wind.rs RangeSegmentedWind);
--   * shot geometry: inclined line of sight, cant, sight height, bore
--     elevation and windage relative to the line of sight;
--   * integration: classical RK4 with step-doubling error control, ranges
--     and wind boundaries landed on with the Illinois method on the step
--     length (trajectory.rs);
--   * spin: the modified point-mass model with the classical yaw of repose,
--     McCoy (9.57), (9.59) and (9.60), when a shot has `spin`
--     (trajectory/modified.rs, stability.rs).
--
-- Matches the library at v0.13.0 (tests/compare.lua). Not ported:
-- ballistic-coefficient bands, height-varying wind, normal gravity, the
-- Magnus terms and yaw drag of the modified point-mass model, the 6-DOF
-- model, aerodynamic jump.
--
-- Units are SI throughout: m, s, m/s, kg, K, Pa, rad. Ballistic
-- coefficients are given in lb/in^2 as published.
--
-- Written for LuaJIT (LÖVE) and also runs on Lua 5.3.

local T = require("ob.tables")

local sqrt, exp, log, sin, cos, abs, pi = math.sqrt, math.exp, math.log, math.sin, math.cos, math.abs, math.pi
local huge = math.huge
local function fmax(a, b) if a > b then return a end return b end
local function fmin(a, b) if a < b then return a end return b end
local EPS = 2.220446049250313e-16

local B = {}

-- Exact unit factors (units.rs).
B.M_PER_FT = 0.3048
B.M_PER_IN = 0.0254
B.M_PER_YD = 0.9144
B.KG_PER_LB = 0.45359237
B.KG_PER_GR = 0.45359237 / 7000
B.MPS_PER_MPH = 0.44704
B.PA_PER_INHG = 3386.389
B.G_STD = 9.80665
B.KG_M2_PER_LB_IN2 = B.KG_PER_LB / (B.M_PER_IN * B.M_PER_IN)
B.EARTH_OMEGA = 7.292115e-5

---------------------------------------------------------------------------
-- Shape-preserving cubic Hermite pieces (drag.rs).
---------------------------------------------------------------------------

local function hermite(t, h, y0, y1, d0, d1)
  local t2 = t * t
  local t3 = t2 * t
  return (2 * t3 - 3 * t2 + 1) * y0 + (t3 - 2 * t2 + t) * h * d0
       + (-2 * t3 + 3 * t2) * y1 + (t3 - t2) * h * d1
end

local function interior_slope(h_prev, d_prev, h_next, d_next)
  if d_prev * d_next <= 0 then return 0 end
  local w1 = 2 * h_next + h_prev
  local w2 = h_next + 2 * h_prev
  return (w1 + w2) / (w1 / d_prev + w2 / d_next)
end

local function end_slope(h_end, d_end, h_in, d_in)
  local d = ((2 * h_end + h_in) * d_end - h_end * d_in) / (h_end + h_in)
  if d * d_end <= 0 then
    return 0
  elseif d_end * d_in < 0 and abs(d) > 3 * abs(d_end) then
    return 3 * d_end
  end
  return d
end

-- Slopes for arrays xs, ys (1-based), as shape_preserving_slopes.
local function slopes(xs, ys)
  local n = #xs
  local hs, ds = {}, {}
  for i = 1, n - 1 do
    hs[i] = xs[i + 1] - xs[i]
    ds[i] = (ys[i + 1] - ys[i]) / hs[i]
  end
  local s = {}
  if n == 2 then
    s[1], s[2] = ds[1], ds[1]
    return s
  end
  s[1] = end_slope(hs[1], ds[1], hs[2], ds[2])
  for i = 2, n - 1 do
    s[i] = interior_slope(hs[i - 1], ds[i - 1], hs[i], ds[i])
  end
  s[n] = end_slope(hs[n - 1], ds[n - 1], hs[n - 2], ds[n - 2])
  return s
end

-- Index i (1-based) of the interval [xs[i], xs[i+1]] holding x: the
-- partition point (first index with xs > x) less one, clamped to the last
-- interval.
local function interval_of(xs, x)
  local lo, hi = 1, #xs + 1 -- first index with xs[idx] > x lies in [lo, hi]
  while lo < hi do
    local mid = math.floor((lo + hi) / 2)
    if xs[mid] <= x then lo = mid + 1 else hi = mid end
  end
  local i = lo - 1
  if i < 1 then i = 1 end
  if i > #xs - 1 then i = #xs - 1 end
  return i
end

---------------------------------------------------------------------------
-- Drag models. Each is { cd = function(mach) -> cd or nil, min, max, name }.
-- nil means outside the model's Mach range (a domain error).
---------------------------------------------------------------------------

-- A tabulated C_D(M) curve with monotone cubic interpolation (DragTable).
function B.drag_table(points, name)
  local xs, ys = {}, {}
  for i, p in ipairs(points) do xs[i], ys[i] = p[1], p[2] end
  local d = slopes(xs, ys)
  local min, max = xs[1], xs[#xs]
  return {
    name = name or "table",
    min = min,
    max = max,
    cd = function(mach)
      if not (mach >= min and mach <= max) then return nil end
      local i = interval_of(xs, mach)
      local h = xs[i + 1] - xs[i]
      return hermite((mach - xs[i]) / h, h, ys[i], ys[i + 1], d[i], d[i + 1])
    end,
  }
end

B.G7 = B.drag_table(T.G7, "G7")

-- The G1 function (drag/g1.rs).
do
  local A0 = 1120.27 * B.M_PER_FT
  local RHO0 = 1.2034
  local SCALE = 8 * B.KG_M2_PER_LB_IN2 / (pi * RHO0)
  local args, vals = T.G1_ARG, T.G1_VAL
  local n = #args
  local xs, ys = {}, {}
  for i = 1, n do
    xs[i] = log(args[i])
    ys[i] = (vals[i] - 100000) / 1e4
  end
  local d = slopes(xs, ys)
  local first, last = args[1], args[n]
  local min = sqrt(first * 100) / A0
  local max = sqrt(last * 100) / A0
  B.G1 = {
    name = "G1",
    min = min,
    max = max,
    cd = function(mach)
      if not (mach >= min and mach <= max) then return nil end
      local v = mach * A0
      local a = v * v / 100
      if a < first then a = first elseif a > last then a = last end
      local i = interval_of(args, a)
      local x = log(a)
      local h = xs[i + 1] - xs[i]
      local lg = hermite((x - xs[i]) / h, h, ys[i], ys[i + 1], d[i], d[i + 1])
      return SCALE * 10 ^ lg / v
    end,
  }
end

-- An aerodynamic coefficient against Mach number, linear between points
-- (stability.rs CoefficientTable). Returns nil outside the points, or the
-- end value when `hold` is set, which the library never does: the game has
-- to fly shots that start faster and end slower than the measurements.
function B.coefficient_table(points, hold)
  local xs, ys = {}, {}
  for i, p in ipairs(points) do xs[i], ys[i] = p[1], p[2] end
  local min, max = xs[1], xs[#xs]
  return function(mach)
    if not (mach >= min and mach <= max) then
      if not hold or mach ~= mach then return nil end
      return mach < min and ys[1] or ys[#ys]
    end
    local i = interval_of(xs, mach)
    return ys[i] + (ys[i + 1] - ys[i]) * ((mach - xs[i]) / (xs[i + 1] - xs[i]))
  end
end

---------------------------------------------------------------------------
-- Site atmosphere (atmosphere.rs SiteAtmosphere).
---------------------------------------------------------------------------

local CIPM_R = 8.314472
local CIPM_MA_REF = 28.96546e-3
local CIPM_MA_CO2_SLOPE = 12.011e-3
local CIPM_MV = 18.01528e-3
local CA, CB, CC, CD = 1.2378847e-5, -1.9121316e-2, 33.93711047, -6.3431645e3
local C_ALPHA, C_BETA, C_GAMMA = 1.00062, 3.14e-8, 5.6e-7
local A0_, A1_, A2_ = 1.58123e-6, -2.9331e-8, 1.1043e-10
local B0_, B1_ = 5.707e-6, -2.051e-8
local C0_, C1_ = 1.9898e-4, -2.376e-6
local D_Z, E_Z = 1.83e-11, -0.765e-8
local LAPSE = -6.5e-3
local MAX_GEOP = 11000
local MAX_DEPTH = 2000
local MIN_T = 173.15
local G0P = 9.80665
local R_EARTH = 6356766

local function sat_vapour_pressure(tk)
  return exp(CA * tk * tk + CB * tk + CC + CD / tk)
end
local function enhancement(p, tc)
  return C_ALPHA + C_BETA * p + C_GAMMA * tc * tc
end
local function compressibility(p, tk, xv)
  local t = tk - 273.15
  return 1 - (p / tk) * (A0_ + A1_ * t + A2_ * t * t + (B0_ + B1_ * t) * xv + (C0_ + C1_ * t) * xv * xv)
       + (p * p) / (tk * tk) * (D_Z + E_Z * xv * xv)
end
local function moist_density(p, tk, xv, ma)
  local z = compressibility(p, tk, xv)
  return p * ma / (z * CIPM_R * tk) * (1 - xv * (1 - CIPM_MV / ma))
end
local function geopotential(z)
  return R_EARTH * z / (R_EARTH + z)
end

-- conditions: altitude (m), pressure (Pa, station), temperature (K),
-- humidity (relative, 0..1), co2 (mole fraction, default 0.0004).
function B.site_atmosphere(c)
  local p0, t0 = c.pressure, c.temperature
  local co2 = c.co2 or 0.0004
  local h_site = geopotential(c.altitude or 0)
  local xv = (c.humidity or 0) * enhancement(p0, t0 - 273.15) * sat_vapour_pressure(t0) / p0
  local ma = CIPM_MA_REF + CIPM_MA_CO2_SLOPE * (co2 - 0.0004)
  local molar = (1 - xv) * ma + xv * CIPM_MV
  local exponent = G0P * molar / (CIPM_R * LAPSE)
  local k = G0P * molar / CIPM_R
  local cp_over_r = (1 - xv) * 3.5 + xv * 4.0
  local gamma = cp_over_r / (cp_over_r - 1)

  local function temp_at(dh) return t0 + LAPSE * dh end
  local function ideal_p(dh) return p0 * (t0 / temp_at(dh)) ^ exponent end
  local function rate(h, y)
    local t = temp_at(h)
    local p = ideal_p(h) * exp(y)
    local z = compressibility(p, t, xv)
    return -k * (1 / z - 1) / t
  end
  local function pressure_at_height(dh)
    local step = dh / 16
    local y = 0
    for i = 0, 15 do
      local h = step * i
      local k1 = rate(h, y)
      local k2 = rate(h + step / 2, y + step / 2 * k1)
      local k3 = rate(h + step / 2, y + step / 2 * k2)
      local k4 = rate(h + step, y + step * k3)
      y = y + step / 6 * (k1 + 2 * k2 + 2 * k3 + k4)
    end
    return ideal_p(dh) * exp(y)
  end

  local atm = { conditions = c, vapour_fraction = xv }
  -- Returns density (kg/m^3), speed of sound (m/s), temperature (K), or nil
  -- outside the model's range.
  function atm.air_at(altitude)
    local h = geopotential(altitude)
    local dh = h - h_site
    if dh < -MAX_DEPTH or h > MAX_GEOP or temp_at(dh) < MIN_T then return nil end
    local t = temp_at(dh)
    local p = pressure_at_height(dh)
    local rho = moist_density(p, t, xv, ma)
    return rho, sqrt(gamma * CIPM_R * t / molar), t
  end
  return atm
end

-- Station pressure at altitude for a standard day, a convenience for
-- making up conditions (USSA 1976 lowest layer).
function B.standard_station_pressure(altitude_m)
  local h = geopotential(altitude_m)
  return 101325 * (288.15 / (288.15 + LAPSE * h)) ^ (G0P * 28.9644 / (8314.32 * LAPSE))
end

---------------------------------------------------------------------------
-- The solver (trajectory.rs Solver, point-mass model).
---------------------------------------------------------------------------

local function dot(a, b) return a[1] * b[1] + a[2] * b[2] + a[3] * b[3] end

-- shot fields:
--   drag         a drag model (B.G1, B.G7 or B.drag_table(...))
--   bc           ballistic coefficient, lb/in^2
--   mv           muzzle velocity, m/s
--   atmosphere   from B.site_atmosphere
--   muzzle_altitude  m above sea level (default: the atmosphere's site)
--   elevation, windage   bore angles relative to the line of sight, rad
--   los_angle    line-of-sight angle above horizontal, rad
--   cant         rad, sight_height m, lateral_offset m
--   wind         { {start=m, down=, vert=, cross=}, ... } m/s, first start 0
--                (down + is tailwind, cross + blows left to right)
--   earth        { latitude=rad, azimuth=rad } for Coriolis, or nil
--   gravity      m/s^2 (default 9.80665)
--   mass         kg (for energy), optional
--   spin         { mass=kg, diameter=m, ix=, iy=kg m^2, twist=m per turn (+ right hand),
--                  damping=, lift=, overturning= B.coefficient_table(...) }
--                for spin drift, or nil for a plain point mass
--   rtol, atol   tolerances (defaults 1e-10, 1e-9 as the library)
--   max_steps    safety limit (default 200000)
local Solver = {}
Solver.__index = Solver

function B.new_solver(shot)
  local self = setmetatable({}, Solver)
  self.shot = shot
  local A = shot.los_angle or 0
  local kappa = shot.cant or 0
  local sa, ca = sin(A), cos(A)
  local sk, ck = sin(kappa), cos(kappa)
  local along = { ca, sa, 0 }
  local up = { -sa, ca, 0 }
  local right = { 0, 0, 1 }
  local rup = { ck * up[1] + sk * right[1], ck * up[2] + sk * right[2], ck * up[3] + sk * right[3] }
  local rright = { ck * right[1] - sk * up[1], ck * right[2] - sk * up[2], ck * right[3] - sk * up[3] }
  local H, L = shot.sight_height or 0, shot.lateral_offset or 0
  self.along, self.up, self.right = along, up, right
  self.sight = { H * rup[1] + L * rright[1], H * rup[2] + L * rright[2], H * rup[3] + L * rright[3] }
  local ev, wh = shot.elevation or 0, shot.windage or 0
  local sv, cv, sh, ch = sin(ev), cos(ev), sin(wh), cos(wh)
  self.bore = {
    cv * ch * along[1] + sv * rup[1] + cv * sh * rright[1],
    cv * ch * along[2] + sv * rup[2] + cv * sh * rright[2],
    cv * ch * along[3] + sv * rup[3] + cv * sh * rright[3],
  }
  if shot.earth then
    local w = B.EARTH_OMEGA
    local sl, cl = sin(shot.earth.latitude), cos(shot.earth.latitude)
    local sz, cz = sin(shot.earth.azimuth), cos(shot.earth.azimuth)
    self.rot = { w * cl * cz, w * sl, -w * cl * sz }
  end
  self.wind = shot.wind or { { start = 0, down = 0, vert = 0, cross = 0 } }
  self.g = shot.gravity or B.G_STD
  self.alt0 = shot.muzzle_altitude or (shot.atmosphere.conditions.altitude or 0)
  self.c = shot.bc * B.KG_M2_PER_LB_IN2
  self.rtol = shot.rtol or 1e-10
  self.atol = shot.atol or 1e-9
  self.max_steps = shot.max_steps or 200000
  self.steps = 0
  self.spin = shot.spin
  return self
end

function Solver:range_of(s)
  return (s.x - self.sight[1]) * self.along[1] + (s.y - self.sight[2]) * self.along[2]
       + (s.z - self.sight[3]) * self.along[3]
end

function Solver:closing(s)
  return s.vx * self.along[1] + s.vy * self.along[2] + s.vz * self.along[3]
end

local YAW_LIMIT = sin(5 * pi / 180)

-- Gyroscopic stability factor, McCoy (10.85): stable above 1.
local function gyroscopic(sp, p, rho, v, cma)
  local d = sp.diameter
  return sp.ix * sp.ix * p * p / (2 * rho * sp.iy * (pi * d * d / 4) * d * v * v * cma)
end

-- Spin damping, McCoy (9.60), and the lift of the yaw of repose, McCoy
-- (9.59) with (9.57), added to the rates `r`. (ux, uy, uz) is the velocity
-- relative to the air. Returns false outside the coefficients' range.
function Solver:add_spin(r, s, rho, ux, uy, uz, v, mach)
  local sp = self.spin
  local clp, cla, cma = sp.damping(mach), sp.lift(mach), sp.overturning(mach)
  if not (clp and cla and cma) then return false end
  local d, m, p = sp.diameter, sp.mass, s.spin
  local area = pi * d * d / 4
  r.spin = 0.5 * rho * v * area * d * d * clp * p / sp.ix
  -- The model holds only for a gyroscopically stable bullet.
  if gyroscopic(sp, p, rho, v, cma) <= 1 then
    error("ob: gyroscopically unstable", 0)
  end
  -- What turns the flight path apart from the air, and the inertial spin.
  local gx, gy, gz, pg = 0, -self.g, 0, p
  local o = self.rot
  if o then
    gx = gx - 2 * (o[2] * s.vz - o[3] * s.vy) + (o[2] * uz - o[3] * uy)
    gy = gy - 2 * (o[3] * s.vx - o[1] * s.vz) + (o[3] * ux - o[1] * uz)
    gz = gz - 2 * (o[1] * s.vy - o[2] * s.vx) + (o[1] * uy - o[2] * ux)
    pg = pg + (o[1] * ux + o[2] * uy + o[3] * uz) / v
  end
  local lift = rho * area * cla * v * v / (2 * m)
  local f = -2 * sp.ix * pg / (v * v)
  local rx, ry, rz = f * (uy * gz - uz * gy), f * (uz * gx - ux * gz), f * (ux * gy - uy * gx)
  local ix, iy, iz = ux / v, uy / v, uz / v
  local cx, cy, cz = iy * rz - iz * ry, iz * rx - ix * rz, ix * ry - iy * rx
  local P = rho * v * v * area * d * cma
  local Q = 2 * sp.ix * pg / v * lift
  local n = P * P + Q * Q
  local ax, ay, az = (P * rx - Q * cx) / n, (P * ry - Q * cy) / n, (P * rz - Q * cz) / n
  if sqrt(ax * ax + ay * ay + az * az) > YAW_LIMIT then error("ob: yaw of repose too large", 0) end
  r.vx, r.vy, r.vz = r.vx + lift * ax, r.vy + lift * ay, r.vz + lift * az
  return true
end

-- Right-hand side; k is the index of the wind segment held over the step.
-- Returns the rate table, or nil outside a model's domain.
function Solver:derivative(s, k)
  local rho, a = self.shot.atmosphere.air_at(self.alt0 + s.y)
  if not rho then return nil end
  local w = self.wind[k]
  local ux, uy, uz = s.vx - w.down, s.vy - w.vert, s.vz - w.cross
  local airspeed = sqrt(ux * ux + uy * uy + uz * uz)
  local mach = airspeed / a
  local cd = self.shot.drag.cd(mach)
  if not cd then return nil end
  local kk = rho * pi * cd / (8 * self.c) * airspeed
  local r = { x = s.vx, y = s.vy, z = s.vz, vx = -kk * ux, vy = -kk * uy - self.g, vz = -kk * uz }
  local o = self.rot
  if o then
    r.vx = r.vx - 2 * (o[2] * s.vz - o[3] * s.vy)
    r.vy = r.vy - 2 * (o[3] * s.vx - o[1] * s.vz)
    r.vz = r.vz - 2 * (o[1] * s.vy - o[2] * s.vx)
  end
  if self.spin and not self:add_spin(r, s, rho, ux, uy, uz, airspeed, mach) then return nil end
  return r
end

local function advanced(s, r, h)
  return { x = s.x + h * r.x, y = s.y + h * r.y, z = s.z + h * r.z,
           vx = s.vx + h * r.vx, vy = s.vy + h * r.vy, vz = s.vz + h * r.vz,
           spin = s.spin and s.spin + h * r.spin }
end

function Solver:rk4(s, h, k)
  local k1 = self:derivative(s, k); if not k1 then return nil end
  local k2 = self:derivative(advanced(s, k1, h / 2), k); if not k2 then return nil end
  local k3 = self:derivative(advanced(s, k2, h / 2), k); if not k3 then return nil end
  local k4 = self:derivative(advanced(s, k3, h), k); if not k4 then return nil end
  local w = {
    x = (k1.x + 2 * k2.x + 2 * k3.x + k4.x) / 6,
    y = (k1.y + 2 * k2.y + 2 * k3.y + k4.y) / 6,
    z = (k1.z + 2 * k2.z + 2 * k3.z + k4.z) / 6,
    vx = (k1.vx + 2 * k2.vx + 2 * k3.vx + k4.vx) / 6,
    vy = (k1.vy + 2 * k2.vy + 2 * k3.vy + k4.vy) / 6,
    vz = (k1.vz + 2 * k2.vz + 2 * k3.vz + k4.vz) / 6,
    spin = s.spin and (k1.spin + 2 * k2.spin + 2 * k3.spin + k4.spin) / 6,
  }
  return advanced(s, w, h)
end

-- Two half steps (the accepted, more accurate solution).
function Solver:propagate(s, h, k)
  local mid = self:rk4(s, h / 2, k); if not mid then return nil end
  return self:rk4(mid, h / 2, k)
end

-- The spin rate comes last and is compared only when the shot has one.
local COMPONENTS = { "x", "y", "z", "vx", "vy", "vz", "spin" }

function Solver:count()
  self.steps = self.steps + 1
  if self.steps > self.max_steps then error("ob: step limit exceeded", 0) end
end

-- One accepted adaptive step: returns new state, step taken, next step.
function Solver:step(s, t, h, k)
  local rtol, atol = self.rtol, self.atol
  while true do
    local full = self:rk4(s, h, k)
    local half = full and self:propagate(s, h, k)
    if not half then
      if not self:derivative(s, k) then error("ob: state outside model range", 0) end
      h = h * 0.2
      self:count()
      if h < 1e-12 * (abs(t) + 1) then error("ob: step too small (domain)", 0) end
    else
      local norm = 0
      for i = 1, s.spin and 7 or 6 do
        local c = COMPONENTS[i]
        local a, b, y0 = half[c], full[c], s[c]
        local scale = atol + rtol * fmax(abs(a), abs(y0))
        local e = abs(a - b) / 15 / scale
        if e > norm then norm = e end
      end
      if norm ~= norm or norm == huge then error("ob: non-finite state", 0) end
      local factor
      if norm == 0 then
        factor = 5
      else
        factor = 0.9 * norm ^ -0.2
        if factor < 0.2 then factor = 0.2 elseif factor > 5 then factor = 5 end
      end
      if norm <= 1 then
        return half, h, fmin(h * factor, 10 * (abs(t) + 1))
      end
      h = h * factor
      self:count()
      if h < 1e-12 * (abs(t) + 1) then error("ob: step too small", 0) end
    end
  end
end

-- Illinois regula falsi on the step length (Solver::locate_to).
function Solver:locate(s, t, a0, b0, k, g, tol)
  local function eval(h)
    if h == 0 then return g(s) end
    local p = self:propagate(s, h, k)
    if not p then error("ob: domain error while locating an event", 0) end
    return g(p)
  end
  local a, b = a0, b0
  local ga, gb = eval(a), eval(b)
  if ga >= 0 or gb < 0 then
    if ga == 0 then return a end
    error("ob: event not bracketed", 0)
  end
  tol = tol or 1e-13 * fmax(fmax(abs(ga), abs(gb)), 1)
  local side = 0
  for _ = 1, 200 do
    local c = (a * gb - b * ga) / (gb - ga)
    if c < a then c = a elseif c > b then c = b end
    local gc = eval(c)
    if abs(gc) <= tol or abs(b - a) <= 4 * EPS * fmax(b0, 1e-300) then return c end
    if gc < 0 then
      a, ga = c, gc
      if side == -1 then gb = gb * 0.5 end
      side = -1
    else
      b, gb = c, gc
      if side == 1 then ga = ga * 0.5 end
      side = 1
    end
  end
  error("ob: event did not converge", 0)
end

function Solver:point(s, t, range, k)
  local rho, a, temp = self.shot.atmosphere.air_at(self.alt0 + s.y)
  local w = self.wind[k]
  local ux, uy, uz = s.vx - w.down, s.vy - w.vert, s.vz - w.cross
  local airspeed = sqrt(ux * ux + uy * uy + uz * uz)
  local speed = sqrt(s.vx * s.vx + s.vy * s.vy + s.vz * s.vz)
  local d = { s.x - self.sight[1], s.y - self.sight[2], s.z - self.sight[3] }
  local m = self.shot.mass
  local cma = self.spin and a and self.spin.overturning(airspeed / a)
  return {
    range = range,
    horizontal_range = s.x,
    time = t,
    height = s.y,
    height_above_los = dot(d, self.up),
    windage = dot(d, self.right),
    x = s.x, y = s.y, z = s.z,
    velocity = speed,
    airspeed = airspeed,
    mach = a and airspeed / a or nil,
    energy = m and 0.5 * m * speed * speed or nil,
    spin_rate = s.spin,
    stability = cma and gyroscopic(self.spin, s.spin, rho, airspeed, cma) or nil,
  }
end

local function wind_landing_tolerance(start, finish, boundary)
  local relative = fmax(fmax(1e-13 * abs(start - boundary), 1e-26), 4 * EPS * abs(boundary))
  local scale = fmax(abs(start - boundary), abs(finish - boundary))
  return fmin(relative, 1e-13 * fmax(scale, 1))
end

-- Trajectory points at the given distances along the line of sight
-- (ascending, metres). If the flight cannot be finished this raises an error;
-- the points reached before that stay in self.out.
function Solver:run(ranges)
  local v0 = self.shot.mv
  local b = self.bore
  local s = { x = 0, y = 0, z = 0, vx = v0 * b[1], vy = v0 * b[2], vz = v0 * b[3],
    spin = self.spin and 2 * pi * v0 / self.spin.twist or nil }
  local t = 0
  local wind = self.wind
  local k = 1
  local function next_start(i) local seg = wind[i + 1]; return seg and seg.start or huge end
  local wind_to = next_start(k)
  local h = 1e-4
  local out = {}
  self.out = out
  local ti = 1
  if ranges[1] and ranges[1] <= 0 then
    out[1] = self:point(s, t, 0, k)
    ti = 2
  end
  while ti <= #ranges do
    local target = ranges[ti]
    if s.x >= wind_to then
      k = k + 1
      wind_to = next_start(k)
    elseif self:range_of(s) >= target then
      self:set_range(s, target)
      out[#out + 1] = self:point(s, t, target, k)
      ti = ti + 1
    else
      self:count()
      if self:closing(s) <= 0 then error("ob: not moving downrange", 0) end
      local cand, h_taken, h_next = self:step(s, t, h, k)
      if self:closing(cand) <= 0 then
        -- The projectile stops closing on the line of sight within this
        -- step: cut the step there; with no event before it, give up.
        local h_turn = self:locate(s, t, 0, h_taken, k, function(st) return -self:closing(st) end)
        cand = self:propagate(s, h_turn, k)
        h_taken = h_turn
        if self:range_of(cand) < target and cand.x < wind_to then
          error("ob: not moving downrange", 0)
        end
      end
      local h_star, event, boundary
      if self:range_of(cand) >= target then
        h_star = self:locate(s, t, 0, h_taken, k, function(st) return self:range_of(st) - target end)
        event = "range"
      end
      if cand.x >= wind_to then
        local bnd = wind_to
        local hb = self:locate(s, t, 0, h_taken, k, function(st) return st.x - bnd end,
          wind_landing_tolerance(s.x, cand.x, bnd))
        if not h_star or hb < h_star then
          h_star, event, boundary = hb, "wind", bnd
        end
      end
      if not event then
        s = cand
        t = t + h_taken
        h = h_next
      else
        s = self:propagate(s, h_star, k)
        t = t + h_star
        if event == "range" then
          self:set_range(s, target)
          out[#out + 1] = self:point(s, t, target, k)
          ti = ti + 1
        else
          s.x = boundary
        end
        h = h_next
      end
    end
  end
  return out
end

function Solver:set_range(s, range)
  local delta = range - self:range_of(s)
  s.x = s.x + delta * self.along[1]
  s.y = s.y + delta * self.along[2]
  s.z = s.z + delta * self.along[3]
end

-- Convenience: trajectory points for a shot at the given ranges.
function B.trajectory(shot, ranges)
  return B.new_solver(shot):run(ranges)
end

-- Bore elevation and windage (rad) that put the shot on the line of sight
-- at `distance` (m), in the shot's conditions but with no wind unless
-- `keep_wind` is set (the usual zeroing convention). A secant iteration on
-- each angle, as the library's ZeroSolution, to a miss below 1e-7 m.
function B.zero(shot, distance, keep_wind)
  local trial = {}
  for key, v in pairs(shot) do trial[key] = v end
  if not keep_wind then trial.wind = nil end
  local ev, wh = 0, 0
  local function miss(e, w)
    trial.elevation, trial.windage = e, w
    local p = B.trajectory(trial, { distance })[1]
    return p.height_above_los, p.windage
  end
  local h0, w0 = miss(ev, wh)
  -- First guess from the flat-fire slope dh/dθ ≈ distance.
  local ev1, wh1 = ev - h0 / distance, wh - w0 / distance
  for _ = 1, 30 do
    local h1, w1 = miss(ev1, wh1)
    if abs(h1) < 1e-7 and abs(w1) < 1e-7 then break end
    local ev2 = (h1 ~= h0) and ev1 - h1 * (ev1 - ev) / (h1 - h0) or ev1 - h1 / distance
    local wh2 = (w1 ~= w0) and wh1 - w1 * (wh1 - wh) / (w1 - w0) or wh1 - w1 / distance
    ev, wh, h0, w0 = ev1, wh1, h1, w1
    ev1, wh1 = ev2, wh2
  end
  return ev1, wh1
end

return B
