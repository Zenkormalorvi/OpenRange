-- src/world.lua: a venue brought to life: terrain, targets, wind and air.
--
-- World frame: origin at the shooter's eye (the sight), x downrange along
-- the venue's azimuth, y up, z to the right. Metres.
local B = require("ob.ballistics")
local U = require("src.util")

local W = {}
W.__index = W

local YD = B.M_PER_YD
local atan2 = math.atan2 or math.atan

-- Smooth (cosine) interpolation through the profile points.
local function profile_height(profile, x)
  if x <= profile[1][1] then return profile[1][2] end
  for i = 1, #profile - 1 do
    local a, b = profile[i], profile[i + 1]
    if x <= b[1] then
      local t = (x - a[1]) / (b[1] - a[1])
      local s = (1 - math.cos(t * math.pi)) / 2
      return a[2] + (b[2] - a[2]) * s
    end
  end
  return profile[#profile][2]
end

function W.new(venue, seed)
  local self = setmetatable({}, W)
  self.venue = venue
  self.seed = seed or os.time()
  local r = U.rng(self.seed)
  self.rng = r

  -- Conditions for the session.
  local t_c = r.range(venue.temp[1], venue.temp[2])
  local weather = r.range(-0.012, 0.012)
  self.base_temp = t_c + 273.15
  -- The day warms (or the cloud comes over) while you shoot: K per second.
  self.trend = r.range(-0.0006, 0.0035)
  self.pressure = B.standard_station_pressure(venue.altitude) * (1 + weather)
  self.humidity = r.range(venue.humidity[1], venue.humidity[2])
  self.time = 0
  self:update_air()

  -- Targets.
  self.targets = {}
  local far = 0
  for i, t in ipairs(venue.targets) do
    local dist = t.d * YD
    local a = math.rad(t.a)
    local x, z = dist * math.cos(a), dist * math.sin(a)
    local kind = t.kind or "plate"
    local w = t.size * B.M_PER_IN
    local h = (t.h or t.size) * B.M_PER_IN
    local round = (t.h == nil) and (kind == "plate" or kind == "gong" or kind == "bull")
    local yoff = t.y or ((kind == "ipsc" or t.speed) and 0.3 or (kind == "popper" and 0.2 or 1.0))
    local y = self:ground(x, z) + yoff + h / 2
    local tg = {
      n = i, x = x, y = y, z = z, w = w, h = h, round = round, bearing = a, kind = kind,
      x0 = x, z0 = z, yoff = yoff,
      dist = math.sqrt(x * x + y * y + z * z), swing = 0, swing_v = 0, marks = {}, flash = 0,
      fall = 0, fall_t = nil, down = false,
    }
    if t.speed then
      tg.motion = { speed = t.speed, amp = t.amp or 5, phase = t.phase or (i * 0.37) % 1 }
      tg.kind = "walker"
    end
    if kind == "gong" then tg.pitch = require("src.targets").gong_pitch(w) end
    self.targets[i] = tg
    if x > far then far = x end
  end
  self.far = far
  -- Shooting lanes: the ground is cut down where it would hide a plate.
  self.lanes = {}
  for i, tg in ipairs(self.targets) do
    local dh = math.sqrt(tg.x * tg.x + tg.z * tg.z)
    self.lanes[i] = { bx = tg.x / dh, bz = tg.z / dh, dist = dh, y = tg.y - tg.h / 2 }
  end

  -- Wind zones: piecewise constant in range (as the solver's segments).
  local wv = venue.wind
  self.zone_starts = { 0, far * 0.22, far * 0.5, far * 0.78 }
  self.zones = {}
  local base_speed = r.range(wv.speed[1], wv.speed[2]) * B.MPS_PER_MPH
  local base_from = r.range(wv.from[1], wv.from[2]) * math.pi / 6
  for i = 1, #self.zone_starts do
    self.zones[i] = {
      start = self.zone_starts[i],
      speed_k = 1 + r.range(-wv.switch, wv.switch) * 0.6,
      from_off = r.range(-wv.switch, wv.switch) * 1.2,
      phase = r.range(0, 100),
      speed = base_speed, from = base_from,
    }
  end
  self.base_speed, self.base_from = base_speed, base_from
  self.fronts = {}  -- gust fronts, in time order (see add_front)
  self:terrain_wind()
  self.hist = {}
  self.hist_t = 0
  self:update_wind(0)

  -- Wind flags: one per zone, near the line of fire.
  self.flags = {}
  for i, zn in ipairs(self.zones) do
    local x = (i == 1) and 140 or (zn.start + (self.zone_starts[i + 1] or far * 1.06)) / 2
    local side = (i % 2 == 0) and 1 or -1
    local z = x * math.tan(math.rad(side * r.range(3, 7)))
    self.flags[i] = { x = x, z = z, y = self:ground(x, z), zone = i, phase = r.range(0, 10) }
  end

  -- Scenery for scale: bushes and rocks.
  self.scrub = {}
  for _ = 1, 260 do
    local d = 90 + (r.next() ^ 1.4) * (far * 1.3)
    local a = math.rad(r.range(-14, 14))
    local x, z = d * math.cos(a), d * math.sin(a)
    local size = r.range(0.4, 1.6)
    self.scrub[#self.scrub + 1] = { x = x, z = z, y = self:ground(x, z), s = size, rock = r.next() < 0.3,
      shade = r.range(0.75, 1.0) }
  end
  table.sort(self.scrub, function(a, b) return a.x > b.x end)

  -- Mountains on the horizon (heights in degrees by bearing).
  self.ridge_seed = r.range(0, 1000)

  -- The sun: where it is (bearing from the shooting direction, elevation)
  -- decides the lighting, the shadows and how warm the light is.
  local az = r.range(-3.0, 3.0)
  local el = r.range(0.14, 0.95)
  local tod = U.clamp((el - 0.14) / 0.6, 0, 1)
  self.clouds = {}
  for i = 1, 9 do
    local lumps = {}
    for k = 1, 5 do lumps[k] = { r.range(-0.8, 0.8), r.range(-0.05, 0.3), r.range(0.28, 0.6) } end
    self.clouds[i] = { az = r.range(-0.9, 0.9), el = r.range(0.05, 0.32), span = r.range(0.03, 0.11),
      speed = r.range(0.0006, 0.0025) * (self.base_speed > 4 and 1.6 or 1), lumps = lumps }
  end
  self.sun = { az = az, el = el, sx = math.cos(az), sz = math.sin(az), tod = tod,
    shadow = U.clamp(1 / math.tan(el), 0.6, 4) }
  return self
end

function W:ground(x, z)
  local h = self:base_ground(x, z)
  local lanes = self.lanes
  if lanes then
    for i = 1, #lanes do
      local ln = lanes[i]
      local along = x * ln.bx + z * ln.bz
      if along > 1.5 and along < ln.dist * 0.985 then
        local lat = math.abs(z * ln.bx - x * ln.bz)
        local width = 3 + along * 0.03
        if lat < width then
          local cap = ln.y * along / ln.dist - math.min(1.0, 0.1 + along * 0.02)
          if h > cap then
            local k = 1 - lat / width
            k = k * k * (3 - 2 * k)
            h = h - (h - cap) * k
          end
        end
      end
    end
  end
  return h
end

function W:base_ground(x, z)
  local v = self.venue
  local h = profile_height(v.profile, x)
  local u = v.undulate or 0
  if u > 0 then
    h = h + u * (U.noise(x / 180 + z / 90, 3) * 0.6 + U.noise(z / 60 - x / 400, 7) * 0.4)
    h = h + u * 0.3 * U.noise(z / 25 + x / 50, 11)
  end
  -- Keep the firing point flat.
  local near = math.sqrt(x * x + z * z)
  if near < 6 then
    local k = near / 6
    h = profile_height(v.profile, x) * (1 - k) + h * k
  end
  return h
end

local AIR_STEP, AIR_LO, AIR_HI = 4, -180, 230
local STD_ATMO

local function finish_air(self, exact, rho_t, a_t)
  local alt0 = self.venue.altitude
  local floor = math.floor
  self.atmosphere = {
    conditions = exact.conditions,
    air_at = function(alt)
      local h = (alt - alt0) / AIR_STEP
      if h >= AIR_LO and h < AIR_HI then
        local i = floor(h)
        local f = h - i
        local r0, r1 = rho_t[i], rho_t[i + 1]
        if r0 and r1 then
          return r0 + (r1 - r0) * f, a_t[i] + (a_t[i + 1] - a_t[i]) * f
        end
      end
      return exact.air_at(alt)
    end,
  }
  self.exact_atmosphere = exact
  local rho, a = exact.air_at(alt0)
  self.density, self.sound_speed = rho, a
  self._density_alt_for = nil
end

function W:start_air_job()
  local temp = self.base_temp + self.trend * self.time + 1.5 * math.sin(self.time / 400)
  self.temp = temp
  local exact = B.site_atmosphere {
    altitude = self.venue.altitude, pressure = self.pressure,
    temperature = temp, humidity = self.humidity,
  }
  self._air_job = { exact = exact, rho_t = {}, a_t = {}, i = AIR_LO }
end

function W:step_air_job(budget)
  local job = self._air_job
  if not job then return end
  local alt0, exact = self.venue.altitude, job.exact
  local rho_t, a_t = job.rho_t, job.a_t
  local stop = math.min(AIR_HI, job.i + (budget or 16) - 1)
  for i = job.i, stop do
    rho_t[i], a_t[i] = exact.air_at(alt0 + i * AIR_STEP)
  end
  job.i = stop + 1
  if job.i > AIR_HI then
    finish_air(self, exact, rho_t, a_t)
    self._air_job = nil
  end
end

function W:update_air()
  self:start_air_job()
  self:step_air_job(AIR_HI - AIR_LO + 1)
end

-- Density altitude (m): the standard-atmosphere altitude with this density.
-- Cached per air density update so the Kestrel overlay does zero RK4 per frame.
function W:density_altitude()
  if self._density_alt_for == self.density and self._density_alt then
    return self._density_alt
  end
  STD_ATMO = STD_ATMO or B.site_atmosphere { altitude = 0, pressure = 101325, temperature = 288.15, humidity = 0 }
  local lo, hi = -2000, 9000
  for _ = 1, 40 do
    local mid = (lo + hi) / 2
    local rho = STD_ATMO.air_at(mid)
    if rho > self.density then lo = mid else hi = mid end
  end
  self._density_alt = (lo + hi) / 2
  self._density_alt_for = self.density
  return self._density_alt
end

-- Terrain effects on the wind, fixed for the venue: a zone that sits on a
-- crest runs faster, one in a hollow is slower and swirls more, and wind
-- blowing across a slope is pushed up or down it.
function W:terrain_wind()
  local far = self.far
  local az = 0
  for _, tg in ipairs(self.targets) do az = az + atan2(tg.z, tg.x) end
  az = az / math.max(1, #self.targets)
  local ca, sa = math.cos(az), math.sin(az)
  local function g(d, lat) return self:base_ground(d * ca - lat * sa, d * sa + lat * ca) end
  for i, zn in ipairs(self.zones) do
    local s0 = zn.start
    local s1 = self.zone_starts[i + 1] or far * 1.06
    local mid = (s0 + s1) / 2
    local relief = g(mid, 0) - (g(s0 + 5, 0) + g(s1 - 5, 0)) / 2
    -- Local relief over a 60 m patch (hummocks, gullies).
    local patch = (g(mid + 30, 0) + g(mid - 30, 0) + g(mid, 30) + g(mid, -30)) / 4 - g(mid, 0)
    local rough = relief - patch * 0.5
    zn.terrain_k = U.clamp(1 + rough * 0.02, 0.78, 1.3)
    zn.turb = 1 + U.clamp(-rough * 0.05, 0, 1.2)
    zn.gx = (g(mid + 10, 0) - g(mid - 10, 0)) / 20
    zn.gz = (g(mid, 10) - g(mid, -10)) / 20
    zn.mid = mid
    zn.relief = rough
  end
end

-- A gust front arriving at time t: a surge, and then the wind has changed
-- for good (stronger or weaker, and from another quarter). It sweeps the
-- zones one after another, from the far end or from the firing line. The
-- generator is the caller's own, so scheduling never disturbs the venue's.
function W:add_front(t, rng)
  local stronger = rng.next() < 0.7
  local f = {
    t = t,
    dir = (rng.next() < 0.5) and 1 or -1,      -- 1: reaches the shooter first
    lag = rng.range(3, 5.5),                   -- seconds from zone to zone
    ramp = 3.5,
    k = stronger and rng.range(1.35, 1.8) or rng.range(0.4, 0.65),
    add = (stronger and rng.range(1.5, 3.5) or 0) * B.MPS_PER_MPH,
    turn = rng.range(0.6, 1.4) * ((rng.next() < 0.5) and -1 or 1),
    surge = rng.range(0.2, 0.45),
  }
  self.fronts[#self.fronts + 1] = f
  if self.zones[1].speed then self:update_wind(0) end
  return f
end

-- Weather shared over Wi-Fi: half the sessions have a front, at a time that
-- follows from the session seed, so both devices see the same one.
function W:session_front(seed)
  local r = U.rng((seed or 0) * 7 + 1234)
  for _ = 1, 4 do r.next() end
  if r.next() < 0.5 then return self:add_front(r.range(30, 80), r) end
end

-- When front f reaches zone i.
function W:front_arrival(f, i)
  local order = (f.dir > 0) and (i - 1) or (#self.zones - i)
  return f.t + order * f.lag
end

-- The wind of zone i at time t (seconds since the session started): the
-- overall wind wanders slowly; each zone follows with its own offset, gusts
-- and terrain effect. Returns speed, from, and the wind vector (world
-- frame: x downrange, y up, z right) in m/s.
function W:zone_state(i, t)
  local zn = self.zones[i]
  local v = self.venue.wind
  local drift_speed = self.base_speed * (1 + 0.35 * U.fbm(t / 60, 1))
  local drift_from = self.base_from + 0.35 * U.fbm(t / 90, 2)
  local gust = v.gust * U.fbm(t / 7 + zn.phase, 20 + i)
  local speed = math.max(0, drift_speed * zn.speed_k * zn.terrain_k * (1 + gust))
  local from = drift_from + zn.from_off + 0.25 * v.gust * zn.turb * U.fbm(t / 11 + zn.phase, 40 + i)
  local fronts = self.fronts
  for k = 1, #fronts do
    local f = fronts[k]
    local x = (t - self:front_arrival(f, i)) / f.ramp
    if x > 0 then
      local p = math.min(1, x)
      p = p * p * (3 - 2 * p)
      speed = speed * (1 + p * (f.k - 1)) + p * f.add * zn.terrain_k
      speed = speed * (1 + f.surge * x * math.exp(1 - x))
      from = from + p * f.turn
    end
  end
  local dir = from + math.pi
  local wx, wz = speed * math.cos(dir), speed * math.sin(dir)
  local wy = U.clamp((zn.gx * wx + zn.gz * wz) * 0.8, -1.2, 1.2)
  return speed, from, wx, wy, wz
end

function W:update_wind(dt)
  self.time = self.time + dt
  for i, zn in ipairs(self.zones) do
    zn.speed, zn.from, zn.wx, zn.wy, zn.wz = self:zone_state(i, self.time)
  end
  -- A short history of the wind at the shooter (for the meter's average,
  -- gust and lull).
  self.hist_t = self.hist_t + dt
  if self.hist_t >= 0.25 or #self.hist == 0 then
    self.hist_t = 0
    local h = self.hist
    h[#h + 1] = { t = self.time, v = self.zones[1].speed }
    while #h > 0 and h[1].t < self.time - 20 do table.remove(h, 1) end
  end
end

-- Average, peak and lull of the wind at the shooter over the last 20 s.
function W:wind_stats()
  local h = self.hist
  if #h == 0 then return self.zones[1].speed, self.zones[1].speed, self.zones[1].speed end
  local sum, hi, lo = 0, 0, math.huge
  for _, p in ipairs(h) do
    sum = sum + p.v
    if p.v > hi then hi = p.v end
    if p.v < lo then lo = p.v end
  end
  return sum / #h, hi, lo
end

function W:update(dt)
  self:update_wind(dt)
  if math.floor(self.time / 20) ~= math.floor((self.time - dt) / 20) then self:start_air_job() end
  if self._air_job then self:step_air_job(16) end
  for _, tg in ipairs(self.targets) do
    -- Damped pendulum after a hit.
    tg.swing_v = tg.swing_v - (tg.swing * 18 + tg.swing_v * 1.6) * dt
    tg.swing = tg.swing + tg.swing_v * dt
    tg.flash = math.max(0, tg.flash - dt)
    if tg.motion then
      tg.x, tg.z = self:target_pos(tg, self.time)
      tg.y = self:ground(tg.x, tg.z) + tg.yoff + tg.h / 2
      tg.dist = math.sqrt(tg.x * tg.x + tg.y * tg.y + tg.z * tg.z)
    end
    -- A popper falls back over 0.3 s, lies down, and is stood up again.
    if tg.fall_t then
      tg.fall_t = tg.fall_t + dt
      local t = tg.fall_t
      if t < 0.3 then tg.fall = t / 0.3
      elseif t < 3.6 then tg.fall = 1
      elseif t < 4.2 then tg.fall = 1 - (t - 3.6) / 0.6
      else tg.fall, tg.fall_t = 0, nil end
      tg.down = tg.fall > 0.6
    end
  end
end

-- Where a target is at world time t (m, world frame). Walkers move along
-- the line across their bearing; everything else stays put.
function W:target_pos(tg, t)
  if not tg.motion then return tg.x, tg.z end
  local s = require("src.targets").offset(tg, t)
  return tg.x0 - s * math.sin(tg.bearing), tg.z0 + s * math.cos(tg.bearing)
end

-- Knock a popper down.
function W:drop(tg)
  if tg.kind == "popper" and not tg.fall_t then tg.fall_t = 0 end
end

function W:zone_at(x)
  local k = 1
  for i, zn in ipairs(self.zones) do if x >= zn.start then k = i end end
  return self.zones[k], k
end

-- Wind segments for the solver, in the frame of a shot whose horizontal
-- direction is `yaw` from the world x axis. With a fire time t0 and a
-- time-of-flight function tof(range), each zone carries the wind it will
-- have when the bullet crosses it (gusts come and go during the flight);
-- without them, the wind as it is right now.
function W:wind_segments(yaw, t0, tof)
  local c, s = math.cos(yaw), math.sin(yaw)
  local segs = {}
  for i, zn in ipairs(self.zones) do
    local wx, wy, wz = zn.wx, zn.wy, zn.wz
    if t0 then
      local s1 = self.zone_starts[i + 1] or self.far * 1.06
      local _, _, x, y, z = self:zone_state(i, t0 + tof((zn.start + s1) / 2))
      wx, wy, wz = x, y, z
    end
    segs[i] = {
      start = zn.start / math.max(c, 0.2),
      down = wx * c + wz * s,
      vert = wy,
      cross = -wx * s + wz * c,
    }
  end
  segs[1].start = 0
  return segs
end

-- The first thing along a ray from the eye: returns distance, point, target.
function W:raycast(yaw, pitch, max)
  max = max or 4000
  local dx = math.cos(pitch) * math.cos(yaw)
  local dy = math.sin(pitch)
  local dz = math.cos(pitch) * math.sin(yaw)
  -- Targets first (as discs facing the shooter, slightly enlarged: the
  -- beam has a divergence of about 1 mrad).
  local best, best_t
  for _, tg in ipairs(self.targets) do
    local d = tg.x * dx + tg.y * dy + tg.z * dz
    if d > 0 and not tg.hidden then
      local px, py, pz = dx * d - tg.x, dy * d - tg.y, dz * d - tg.z
      local off = math.sqrt(px * px + py * py + pz * pz)
      if off < math.max(tg.w, tg.h) * 0.5 + d * 0.0012 and (not best or d < best) then
        best, best_t = d, tg
      end
    end
  end
  local step = 4
  local d = 20
  while d < max do
    local x, y, z = dx * d, dy * d, dz * d
    if y < self:ground(x, z) then
      -- Refine.
      local lo, hi = d - step, d
      for _ = 1, 12 do
        local mid = (lo + hi) / 2
        if dy * mid < self:ground(dx * mid, dz * mid) then hi = mid else lo = mid end
      end
      d = (lo + hi) / 2
      if best and best < d then return best, best_t end
      return d, nil
    end
    step = math.max(4, d * 0.01)
    d = d + step
  end
  if best then return best, best_t end
  return nil
end

return W
