-- Spin drift from measured bullet data: which rifles use it, how it compares
-- with flying the full model, and the fallback to Litz's formula.
-- Usage: texlua tests/spin_drift.lua
package.path = "./?.lua;" .. package.path
local B, S, D = require("ob.ballistics"), require("src.shot"), require("src.data")
local failed = 0
local function check(ok, text)
  print((ok and "ok    " or "FAIL: ") .. text)
  if not ok then failed = failed + 1 end
end
local IN, YD = B.M_PER_IN, B.M_PER_YD
local air = B.site_atmosphere { altitude = 0, pressure = 101325, temperature = 288.15, humidity = 0.5 }
local world = { atmosphere = air, venue = { altitude = 0, latitude = 45, azimuth = 0 }, temp = 288.15, pressure = 101325 }
local function rifle(id, changes)
  local p = {}
  for _, r in ipairs(D.rifles) do if r.id == id then for k, v in pairs(r) do p[k] = v end end end
  for k, v in pairs(changes or {}) do p[k] = v end
  local r = S.make_rifle(p)
  S.zero(r, world, { spin = true })
  return r
end
local function litz(r, t) return 1.25 * (r.sg + 1.2) * t ^ 1.83 * IN end

local expect = { ["308"] = "168 Grain Sierra International", ["50bmg"] = "Ball, M33" }
for _, p in ipairs(D.rifles) do
  local ref = S.spin_reference(p)
  check((ref and ref.name) == expect[p.id], p.id .. " uses " .. (ref and ref.name or "Litz's formula"))
end

-- The curve against the same bullet flown with the full model, muzzle to 1,500 yd.
for id, name in pairs(expect) do
  local r, ref = rifle(id), nil
  for _, t in ipairs(require("ob.spin_tables")) do if t.name == name then ref = t end end
  local p = r.preset
  local dia = p.dia * IN
  local md2 = r.mass * dia * dia
  local pts = B.trajectory({ drag = r.drag, bc = r.bc, mv = r.mv, atmosphere = air, elevation = 0.01, sight_height = r.sight,
    spin = { mass = r.mass, diameter = dia, ix = ref.ix * md2, iy = ref.iy * md2, twist = p.twist * IN,
      damping = B.coefficient_table(ref.damping, true), lift = B.coefficient_table(ref.lift, true),
      overturning = B.coefficient_table(ref.overturning, true) } }, { 300 * YD, 600 * YD, 1000 * YD, 1500 * YD })
  local worst, last, rising = 0, 0, true
  for _, pt in ipairs(pts) do
    local d = S.spin_drift(r, pt.time)
    worst = math.max(worst, math.abs(d - pt.windage))
    rising, last = rising and d > last, d
  end
  check(worst < 0.01, string.format("%s: curve within 1 cm of the full model to 1,500 yd (%.1f mm)", id, worst * 1000))
  check(rising, id .. ": drift grows with range")
end

local right, left = rifle("308"), rifle("308", { twist_dir = -1 })
check(right.drift_rows and S.spin_drift(right, 1.7) > 0, "right-hand twist drifts right")
check(math.abs(S.spin_drift(right, 1.7) + S.spin_drift(left, 1.7)) < 1e-6, "left-hand twist mirrors it")
check(S.spin_drift(rifle("308", { twist = 12 }), 1.7) < S.spin_drift(right, 1.7), "a slower twist drifts less")

local wobbly = rifle("308", { twist = 24 })
check(not wobbly.drift_rows and math.abs(S.spin_drift(wobbly, 1) - litz(wobbly, 1)) < 1e-12, "an unstable bullet falls back to Litz")
local long = rifle("65cm")
check(not long.drift_rows and math.abs(S.spin_drift(long, 1) - litz(long, 1)) < 1e-12, "a bullet unlike the measured ones keeps Litz")
check(S.spin_drift(right, 0) == 0, "no drift at the muzzle")

local off = S.make_rifle(right.preset)
S.zero(off, world, { spin = false })
check(not off.drift_rows, "no spin model is flown with spin drift off")
if failed > 0 then print(failed .. " checks FAILED"); os.exit(1) end
print("spin drift checks passed")
