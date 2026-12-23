-- src/shot.lua: rifles as the solver sees them, zeroing, DOPE cards and
-- the flight of one shot through the world.
local B = require("ob.ballistics")
local SpinTables = require("ob.spin_tables")
local U = require("src.util")
local Targets = require("src.targets")

local S = {}

local YD, IN, FPS, GR = B.M_PER_YD, B.M_PER_IN, B.M_PER_FT, B.KG_PER_GR
local MOA = math.pi / 10800
local atan2 = math.atan2 or math.atan

-- Game tolerances: far below anything visible, and quick on a handheld.
local RTOL, ATOL = 1e-8, 1e-6

function S.make_rifle(preset)
  -- Barrel wear (custom rifles): up to 4.5% velocity and +90% group size
  -- as the barrel passes its life.
  local wear = 0
  if preset.custom then wear = math.min(1.5, require("src.data").wear(preset)) end
  return {
    wear = wear,
    preset = preset,
    drag = (preset.drag == "G1") and B.G1 or B.G7,
    bc = preset.bc,
    mv = preset.mv * FPS * (1 - 0.03 * wear), mv_ref = preset.mv * FPS * (1 - 0.03 * wear),
    mv_sd = preset.mv_sd * FPS,
    mass = preset.mass * GR,
    sight = preset.sight * IN,
    zero_dist = preset.zero * YD,
    precision = preset.precision * (preset.load_k or 1) * MOA * (1 + 0.6 * wear),
    twist_dir = preset.twist_dir or 1, bc_k = 1, stab_k = 1,
    zero_e = 0, zero_w = 0,
  }
end

-- Powder burns faster when warm: muzzle velocity follows the ammunition's
-- temperature (the published figure is for 15 C).
function S.set_temp(rifle, temp_k)
  rifle.mv = rifle.mv_ref * (1 + (rifle.preset.mv_temp or 0.001) * (temp_k - 288.15))
end

-- Miller's stability formula with velocity and air corrections. Not part of
-- the OpenBallistics port: the game's group sizes and build goals use it.
function S.stability(rifle, world)
  local p = rifle.preset
  local d = p.dia
  local t = p.twist / d
  local l = p.length / d
  local sg = 30 * p.mass / (t * t * d * d * d * l * (1 + l * l))
  sg = sg * (p.mv / 2800) ^ (1 / 3)
  local tf = (world.temp - 273.15) * 9 / 5 + 32
  sg = sg * (tf + 460) / 519 * (29.92 / (world.pressure / B.PA_PER_INHG))
  return sg
end

-- The measured bullet whose spin data can stand in for this one, or nil:
-- nearly the same diameter, and a length within the 0.33 calibres that
-- OpenBallistics' own comparison of similar bullets covers
-- (STUDY_SPAN_TOTAL_LENGTH_CALIBERS).
local MAX_LENGTH_DIFF, MAX_DIAMETER_DIFF = 0.33, 0.10
function S.spin_reference(preset)
  local best, best_diff
  for _, ref in ipairs(SpinTables) do
    local diff = math.abs(preset.length / preset.dia - ref.length)
    if diff <= MAX_LENGTH_DIFF and math.abs(preset.dia * IN / ref.diameter - 1) <= MAX_DIAMETER_DIFF
      and (not best or diff < best_diff) then
      best, best_diff = ref, diff
    end
  end
  return best
end

-- Spin drift against time of flight ({ t, metres / t^2 } rows, a ratio that
-- changes slowly enough for a few rows to do) in today's air,
-- from the solver's spinning-bullet model and the measured data. nil when
-- no measured bullet is close enough or the twist cannot keep it stable.
-- `shot` is the calm shot; one flight here saves integrating the spin for
-- every shot, DOPE row and debrief.
local DRIFT_STEP, DRIFT_REACH = 400, { 3600, 2400, 1200, 400 }
local function drift_curve(rifle, shot)
  local p = rifle.preset
  local ref = S.spin_reference(p)
  if not ref then return nil end
  local dia = p.dia * IN
  local md2 = rifle.mass * dia * dia
  local calm = {}
  for k, v in pairs(shot) do calm[k] = v end
  calm.earth, calm.wind, calm.windage, calm.elevation = nil, nil, 0, 0.03
  calm.rtol, calm.atol = 1e-6, 1e-5
  calm.spin = {
    mass = rifle.mass, diameter = dia, ix = ref.ix * md2, iy = ref.iy * md2,
    twist = p.twist * IN * rifle.twist_dir,
    damping = B.coefficient_table(ref.damping, true), lift = B.coefficient_table(ref.lift, true),
    overturning = B.coefficient_table(ref.overturning, true),
  }
  for _, reach in ipairs(DRIFT_REACH) do
    local ranges = {}
    for d = DRIFT_STEP, reach, DRIFT_STEP do ranges[#ranges + 1] = d end
    local ok, pts = pcall(B.trajectory, calm, ranges)
    if ok then
      local rows = {}
      for i, pt in ipairs(pts) do rows[i] = { pt.time, pt.windage / pt.time ^ 2 } end
      return rows
    end
  end
  return nil
end

-- Sideways spin drift (m, + right) after `tof` seconds. `r` is a rifle, or
-- a fired round's `inp`, with its stability, twist direction and drift
-- curve. Bullets without measured data use Litz's empirical formula.
function S.spin_drift(r, tof)
  if tof <= 0 then return 0 end
  local rows = r.drift_rows
  if not rows then return r.twist_dir * 1.25 * ((r.sg or 1.5) + 1.2) * tof ^ 1.83 * IN end
  local a = rows[1]
  local k = a[2]
  for i = 2, #rows do
    local b = rows[i]
    if tof <= a[1] then break end
    k = U.lerp(a[2], b[2], math.min(1, (tof - a[1]) / (b[1] - a[1])))
    a = b
  end
  return k * tof * tof
end

local function base_shot(rifle, world, settings)
  return {
    drag = rifle.drag, bc = rifle.bc * (rifle.bc_k or 1), mv = rifle.mv, mass = rifle.mass,
    atmosphere = world.atmosphere, muzzle_altitude = world.venue.altitude,
    sight_height = rifle.sight, rtol = RTOL, atol = ATOL,
    earth = settings.coriolis and { latitude = math.rad(world.venue.latitude), azimuth = math.rad(world.venue.azimuth) } or nil,
  }
end

-- Zero the rifle in today's air at its zero distance (no wind), as a
-- shooter would confirm zero before the match. Spin drift at the zero
-- distance is absorbed into the windage zero.
function S.zero(rifle, world, settings)
  rifle.sg = S.stability(rifle, world)
  -- An under-stabilised bullet wobbles: wider groups, and worse drag when
  -- it yaws badly.
  local sg = rifle.sg
  rifle.stab_k = (sg >= 1.3) and 1 or ((sg >= 1.0) and (1 + (1.3 - sg) * 3) or (1.9 + (1.0 - sg) * 8))
  rifle.bc_k = (sg >= 1.0) and 1 or math.max(0.6, 1 - (1.0 - sg) * 0.5)
  local shot = base_shot(rifle, world, settings)
  local e, w = B.zero(shot, rifle.zero_dist)
  rifle.drift_rows = settings.spin and drift_curve(rifle, shot) or nil
  if settings.spin then
    shot.elevation, shot.windage = e, w
    local p = B.trajectory(shot, { rifle.zero_dist })[1]
    w = w - S.spin_drift(rifle, p.time) / rifle.zero_dist
  end
  rifle.zero_e, rifle.zero_w = e, w
end

-- A DOPE card for today's conditions: come-ups and a 10 mph full-value
-- wind hold at each distance (display units), from the zeroed bore.
function S.dope(rifle, world, settings, max_m)
  local step = U.metric() and 100 or 100 * YD
  local ranges = {}
  local d = step
  while d <= max_m + 1 do ranges[#ranges + 1] = d; d = d + step end
  local shot = base_shot(rifle, world, settings)
  shot.elevation, shot.windage = rifle.zero_e, rifle.zero_w
  -- Some loads cannot reach the far plates at all (a .22 at two miles
  -- falls out of the atmosphere model): drop rows until the solver can.
  local calm, windy
  while #ranges > 0 do
    local ok1, a = pcall(B.trajectory, shot, ranges)
    local ok2, b = false, nil
    if ok1 then
      local w = {}
      for k, v in pairs(shot) do w[k] = v end
      w.wind = { { start = 0, down = 0, vert = 0, cross = 10 * B.MPS_PER_MPH } }
      ok2, b = pcall(B.trajectory, w, ranges)
    end
    if ok1 and ok2 then calm, windy = a, b; break end
    ranges[#ranges] = nil
  end
  calm, windy = calm or {}, windy or {}
  local rows = {}
  for i, p in ipairs(calm) do
    local sd = settings.spin and S.spin_drift(rifle, p.time) or 0
    rows[i] = {
      range = p.range,
      elev = -p.height_above_los / p.range * 1000,
      drift = -(p.windage + sd) / p.range * 1000,
      wind10 = (windy[i].windage - p.windage) / p.range * 1000,
      tof = p.time,
      vel = p.velocity,
      mach = p.mach,
    }
  end
  rifle.tof_rows = rows
  return rows
end

-- A firing solution for the ballistic calculator: the come-up and the
-- windage hold for a given line-of-sight range (m) and angle (rad), with a
-- steady wind (m/s: `down` + tailwind, `cross` + blowing left to right),
-- in the air as it is now. Returns nil if the solver cannot reach that far.
function S.solve(rifle, world, settings, range, angle, down, cross, yaw)
  local shot = base_shot(rifle, world, settings)
  shot.elevation, shot.windage = rifle.zero_e, rifle.zero_w
  shot.los_angle = angle
  shot.wind = { { start = 0, down = down or 0, vert = 0, cross = cross or 0 } }
  if shot.earth then shot.earth.azimuth = math.rad(world.venue.azimuth) + (yaw or 0) end
  local ok, pts = pcall(B.trajectory, shot, { range })
  if not ok or not pts[1] then return nil end
  local p = pts[1]
  local sd = settings.spin and S.spin_drift(rifle, p.time) or 0
  local ke = 0.5 * rifle.mass * p.velocity ^ 2 * 0.737562
  return {
    elev = -p.height_above_los / range * 1000,
    drift = -(p.windage + sd) / range * 1000,
    tof = p.time, vel = p.velocity, mach = p.mach, energy = ke,
  }
end

-- One round at a paper target `range` metres off the bench: muzzle velocity
-- mv (m/s), aiming error de / dw (rad) on top of the zero. Returns where it
-- struck relative to the point of aim (m, + up, + right), or nil.
function S.paper_shot(rifle, world, settings, range, mv, de, dw)
  local shot = base_shot(rifle, world, settings)
  shot.mv = mv
  shot.elevation, shot.windage = rifle.zero_e + de, rifle.zero_w + dw
  local ok, pts = pcall(B.trajectory, shot, { range })
  if not ok or not pts[1] then return nil end
  return pts[1].height_above_los, pts[1].windage
end

-- Approximate time of flight (s) to a range (m): from the DOPE rows, so the
-- wind can be sampled where and when the bullet crosses each zone.
function S.tof(rifle, range)
  local rows = rifle.tof_rows
  if not rows or #rows == 0 then return range / (rifle.mv * 0.85) end
  if range <= rows[1].range then return rows[1].tof * range / rows[1].range end
  for i = 2, #rows do
    if range <= rows[i].range then
      local a, b = rows[i - 1], rows[i]
      return U.lerp(a.tof, b.tof, (range - a.range) / (b.range - a.range))
    end
  end
  local a, b = rows[#rows - 1] or rows[#rows], rows[#rows]
  if a == b then return b.tof * range / b.range end
  return b.tof + (b.tof - a.tof) * (range - b.range) / (b.range - a.range)
end

-- Fire one round. aim = { yaw, pitch } of the line of sight at the break
-- (rad, world frame); dial = { e, w } turret settings (mrad).
-- Returns the flight: world-frame points, the impact and the spotter call.
function S.fire(rifle, world, settings, aim, dial, rng, called, cond)
  cond = cond or {}
  local heat = cond.heat or 0
  local shot = base_shot(rifle, world, settings)
  local yaw, pitch = aim.yaw, aim.pitch
  -- A hot barrel opens the groups up and spreads the velocities.
  local prec = rifle.precision * (rifle.stab_k or 1) * (1 + 0.7 * heat)
  -- Turrets that do not track true move the point of impact a little more
  -- (or less) than the dial says.
  local tk = 1 + (rifle.preset.track or 0)
  shot.elevation = rifle.zero_e + dial.e * tk / 1000 + rng.gauss() * prec
  shot.windage = rifle.zero_w + dial.w * tk / 1000 + rng.gauss() * prec
  shot.mv = rifle.mv + rng.gauss() * rifle.mv_sd * (1 + 0.5 * heat)
  shot.cant = cond.cant or 0
  shot.los_angle = pitch
  -- The wind the bullet will meet, zone by zone, and the wind as it was
  -- when the trigger broke (what the flags showed).
  local now_wind = world:wind_segments(yaw)
  shot.wind = world:wind_segments(yaw, world.time, function(r) return S.tof(rifle, r) end)
  if shot.earth then shot.earth.azimuth = math.rad(world.venue.azimuth) + yaw end

  local lx, ly, lz = math.cos(pitch) * math.cos(yaw), math.sin(pitch), math.cos(pitch) * math.sin(yaw)
  -- Plates near the line of sight, by their distance along it.
  local cands = {}
  for _, tg in ipairs(world.targets) do
    local rho = tg.x * lx + tg.y * ly + tg.z * lz
    if rho > 1 and not tg.down and not tg.hidden then
      local ox, oy, oz = tg.x - rho * lx, tg.y - rho * ly, tg.z - rho * lz
      local off = math.sqrt(ox * ox + oy * oy + oz * oz) / rho
      if off < 0.03 then
        cands[#cands + 1] = { tg = tg, rho = rho, off = off, tx = tg.x, tz = tg.z }
      end
    end
  end
  local max_range = math.min(world.far * 1.3 + 300, 4500)
  local ranges, tag = {}, {}
  local r = 5
  while r < max_range do
    ranges[#ranges + 1] = r
    r = r + (r < 200 and 10 or 20)
  end
  for _, c in ipairs(cands) do ranges[#ranges + 1] = c.rho; tag[c.rho] = c end
  table.sort(ranges)

  local solver
  local ok, pts = pcall(function()
    solver = B.new_solver(shot)
    return solver:run(ranges)
  end)
  -- A slow bullet falls out of the solver's reach before the far end of the
  -- range. It has met the ground or a plate long before that, so keep the
  -- part that was flown.
  if not ok then pts = solver and solver.out or {} end

  -- Shot-frame (muzzle origin) to world (eye origin).
  local sa, ca = math.sin(pitch), math.cos(pitch)
  local sx, sy = -rifle.sight * sa, rifle.sight * ca
  local cy, sy_ = math.cos(yaw), math.sin(yaw)
  local rx, rz = -sy_, cy -- shot's right, world frame
  local flight = {}
  local impact, call
  local sg = rifle.sg or 1.5
  local spin = { sg = sg, twist_dir = rifle.twist_dir, drift_rows = rifle.drift_rows }
  for i, p in ipairs(pts) do
    local x, y, z = p.x - sx, p.y - sy, p.z
    if settings.spin then z = z + S.spin_drift(spin, p.time) end
    local wx = x * cy - z * sy_
    local wz = x * sy_ + z * cy
    local pt = { t = p.time, x = wx, y = y, z = wz, v = p.velocity, range = p.range }
    flight[#flight + 1] = pt
    local prev = flight[#flight - 1]
    if not impact and prev then
      local g0 = world:ground(prev.x, prev.z)
      local g1 = world:ground(wx, wz)
      if prev.y >= g0 and y < g1 then
        local f = (prev.y - g0) / ((prev.y - g0) - (y - g1))
        impact = {
          kind = "ground", t = U.lerp(prev.t, p.time, f),
          x = U.lerp(prev.x, wx, f), z = U.lerp(prev.z, wz, f), v = U.lerp(prev.v, p.velocity, f),
        }
        impact.y = world:ground(impact.x, impact.z)
      end
    end
    local c = tag[p.range]
    if c then
      local tg = c.tg
      local bx, bz = math.cos(tg.bearing), math.sin(tg.bearing)
      -- A moving target is where it will be when the bullet arrives.
      local tx, tz = world:target_pos(tg, (world.time or 0) + p.time)
      -- Walking along a slope also takes it up or down.
      local rise = tg.motion and world:ground(tx, tz) - world:ground(c.tx, c.tz) or 0
      local lat = (wx - tx) * (-bz) + (wz - tz) * bx
      local vert = y - (tg.y + rise)
      local hit = Targets.test(tg, lat, vert, settings.forgiving and 1.3 or 1)
      if not impact and hit then
        impact = { kind = "target", target = tg, t = p.time, x = wx, y = y, z = wz, lat = lat, vert = vert,
          v = p.velocity, zone = hit.zone, counts = hit.counts }
      end
      if (called and tg == called) or (not called and (not call or c.off < call.off)) then
        local moved = (tx - c.tx) * (-bz) + (tz - c.tz) * bx
        call = { target = tg, rho = c.rho, off = c.off, up = vert / c.rho * 1000, right = lat / c.rho * 1000,
          tx = c.tx, ty = tg.y, tz = c.tz, moved = moved, rise = rise }
      end
    end
  end
  return {
    flight = flight, impact = impact, call = call, mv = shot.mv,
    tof = impact and impact.t or (flight[#flight] and flight[#flight].t or 0),
    inp = { shot = shot, dial = dial, heat = heat, yaw = yaw, pitch = pitch, now_wind = now_wind, spin = spin },
  }
end

-- Where a shot went wrong. The miss at the plate (as the spotter reports
-- it) is split into what each cause contributed, by running the same shot
-- again with that cause removed. Angles in mrad (+ up, + right).
-- Returns nil if there is no plate to speak of.
function S.analyze(rifle, world, settings, res)
  local c, inp = res.call, res.inp
  if not c or not inp then return nil end
  local rho = c.rho
  local function run(mod)
    local shot = {}
    for k, v in pairs(inp.shot) do shot[k] = v end
    mod(shot)
    local ok, pts = pcall(B.trajectory, shot, { rho })
    if not ok or not pts[1] then return nil end
    return pts[1]
  end
  local actual = run(function() end)
  if not actual then return nil end
  local function effect(mod)
    local p = run(mod)
    if not p then return 0, 0 end
    return (actual.height_above_los - p.height_above_los) / rho * 1000,
      (actual.windage - p.windage) / rho * 1000
  end
  local wind_v, wind_h = effect(function(sh) sh.wind = nil end)
  local cor_v, cor_h = 0, 0
  if inp.shot.earth then cor_v, cor_h = effect(function(sh) sh.earth = nil end) end
  local cant_v, cant_h = 0, 0
  if inp.shot.cant and inp.shot.cant ~= 0 then cant_v, cant_h = effect(function(sh) sh.cant = 0 end) end
  local tk = 1 + (rifle.preset.track or 0)
  local rifle_v, rifle_h = effect(function(sh)
    sh.mv = rifle.mv
    sh.elevation = rifle.zero_e + inp.dial.e * tk / 1000
    sh.windage = rifle.zero_w + inp.dial.w * tk / 1000
  end)
  local track_v, track_h = 0, 0
  if math.abs(tk - 1) > 1e-9 and (inp.dial.e ~= 0 or inp.dial.w ~= 0) then
    track_v, track_h = effect(function(sh)
      sh.elevation = sh.elevation - inp.dial.e * (tk - 1) / 1000
      sh.windage = sh.windage - inp.dial.w * (tk - 1) / 1000
    end)
  end
  local spin_h = settings.spin and S.spin_drift(inp.spin, actual.time) / rho * 1000 or 0
  -- The hold: where the crosshair was, against the centre of the plate.
  local tg = c.target
  local ttx, tty, ttz = c.tx or tg.x, c.ty or tg.y, c.tz or tg.z
  local horiz = math.sqrt(ttx * ttx + ttz * ttz)
  local yaw_t, pitch_t = atan2(ttz, ttx), atan2(tty, horiz)
  local hold_v = (inp.pitch - pitch_t) * 1000
  local hold_h = (inp.yaw - yaw_t) * math.cos(inp.pitch) * 1000
  -- Whatever is left is what the dialled solution did not cancel.
  -- A moving target walks out from under the bullet: that is a cause too.
  local move_h = (c.moved and c.moved ~= 0) and -c.moved / rho * 1000 or nil
  local move_v = move_h and -(c.rise or 0) / rho * 1000 or 0
  local dial_v = c.up - (hold_v + wind_v + cor_v + cant_v + rifle_v + move_v + track_v)
  local dial_h = c.right - (hold_h + wind_h + cor_h + cant_h + rifle_h + spin_h + (move_h or 0) + track_h)

  local rows = {
    { key = "hold", name = "Your hold", v = hold_v, h = hold_h },
    { key = "wind", name = "Wind", v = wind_v, h = wind_h },
  }
  if settings.spin then rows[#rows + 1] = { key = "spin", name = "Spin drift", v = 0, h = spin_h } end
  if inp.shot.earth then rows[#rows + 1] = { key = "cor", name = "Coriolis", v = cor_v, h = cor_h } end
  if inp.shot.cant and inp.shot.cant ~= 0 then rows[#rows + 1] = { key = "cant", name = "Rifle cant", v = cant_v, h = cant_h } end
  if move_h then rows[#rows + 1] = { key = "move", name = "Target moved", v = move_v, h = move_h } end
  if track_v ~= 0 or track_h ~= 0 then rows[#rows + 1] = { key = "track", name = "Scope tracking", v = track_v, h = track_h } end
  rows[#rows + 1] = { key = "rifle", name = "Rifle and load", v = rifle_v, h = rifle_h }
  rows[#rows + 1] = { key = "dial", name = "Dialed solution", v = dial_v, h = dial_h }

  -- The wind as one number: the steady crosswind that would have done the
  -- same to this bullet, from the 10 mph holds on the DOPE card.
  local eff
  local dope = rifle.tof_rows or {}
  local w10
  for i, r in ipairs(dope) do
    if rho <= r.range or i == #dope then
      local a = dope[i - 1] or { range = 0, wind10 = 0 }
      w10 = U.lerp(a.wind10, r.wind10, U.clamp((rho - a.range) / (r.range - a.range), 0, 1.5))
      break
    end
  end
  if w10 and math.abs(w10) > 0.02 then eff = wind_h / w10 * 10 * B.MPS_PER_MPH end

  return {
    rho = rho, target = tg, up = c.up, right = c.right, tx = ttx, tz = ttz,
    hit = res.impact and res.impact.kind == "target" and res.impact.target == tg and res.impact.counts ~= false,
    rows = rows, eff_wind = eff, tof = actual.time, cant = inp.shot.cant or 0, heat = inp.heat or 0,
  }
end

-- The path that would have hit the middle of the plate it was aimed at:
-- the same shot with the angles corrected by the miss. Returns world-frame
-- points up to the plate, or nil.
function S.ghost(rifle, settings, res)
  local inp, c = res.inp, res.call
  if not (inp and c) then return nil end
  local shot = {}
  for k, v in pairs(inp.shot) do shot[k] = v end
  shot.elevation = shot.elevation - c.up / 1000
  shot.windage = shot.windage - c.right / 1000
  local ranges = {}
  for _, p in ipairs(res.flight) do
    if p.range > 0 and p.range < c.rho * 0.9999 then ranges[#ranges + 1] = p.range end
  end
  ranges[#ranges + 1] = c.rho
  local ok, pts = pcall(B.trajectory, shot, ranges)
  if not ok then return nil end
  local pitch, yaw = inp.pitch, inp.yaw
  local sa, ca = math.sin(pitch), math.cos(pitch)
  local sx, sy = -rifle.sight * sa, rifle.sight * ca
  local cy, sy_ = math.cos(yaw), math.sin(yaw)
  local out = {}
  for _, p in ipairs(pts) do
    local x, y, z = p.x - sx, p.y - sy, p.z
    if settings.spin then z = z + S.spin_drift(inp.spin, p.time) end
    out[#out + 1] = { t = p.time, x = x * cy - z * sy_, y = y, z = x * sy_ + z * cy, range = p.range }
  end
  return out
end

-- Position along a flight at time t (linear between points).
function S.position(flight, t)
  local n = #flight
  if n == 0 then return nil end
  if t <= flight[1].t then return flight[1] end
  local lo, hi = 1, n
  if t >= flight[n].t then return flight[n] end
  while hi - lo > 1 do
    local mid = math.floor((lo + hi) / 2)
    if flight[mid].t <= t then lo = mid else hi = mid end
  end
  local a, b = flight[lo], flight[hi]
  local f = (t - a.t) / (b.t - a.t)
  return { x = U.lerp(a.x, b.x, f), y = U.lerp(a.y, b.y, f), z = U.lerp(a.z, b.z, f), t = t }
end

return S
