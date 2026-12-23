-- src/util.lua: small helpers, unit formatting and smooth noise.
local B = require("ob.ballistics")

local U = {}

-- Match records and the Tour must agree on what counts as a saved score.
function U.valid_score(n, limit)
  return type(n) == "number" and n >= 0 and n <= (limit or 100000) and n == math.floor(n)
end

function U.clamp(x, a, b) if x < a then return a elseif x > b then return b end return x end
function U.lerp(a, b, t) return a + (b - a) * t end
function U.sign(x) if x > 0 then return 1 elseif x < 0 then return -1 end return 0 end
function U.round(x, step)
  step = step or 1
  return math.floor(x / step + 0.5) * step
end

-- Deterministic smooth 1-D value noise in [-1, 1].
local function hash(i, seed)
  local x = math.sin(i * 127.1 + seed * 311.7) * 43758.5453
  return (x - math.floor(x)) * 2 - 1
end
function U.noise(x, seed)
  seed = seed or 0
  local i = math.floor(x)
  local f = x - i
  local u = f * f * (3 - 2 * f)
  return hash(i, seed) * (1 - u) + hash(i + 1, seed) * u
end
-- Two octaves, roughly [-1, 1].
function U.fbm(x, seed)
  return (U.noise(x, seed) * 0.7 + U.noise(x * 2.7, seed + 13) * 0.3)
end

-- A small seeded PRNG (so venues and conditions are reproducible).
function U.rng(seed)
  local s = seed % 2147483647
  if s <= 0 then s = s + 2147483646 end
  local r = {}
  function r.next()
    s = (s * 16807) % 2147483647
    return (s - 1) / 2147483646
  end
  function r.range(a, b) return a + (b - a) * r.next() end
  function r.gauss()
    local u1, u2 = math.max(r.next(), 1e-12), r.next()
    return math.sqrt(-2 * math.log(u1)) * math.cos(2 * math.pi * u2)
  end
  return r
end

-- A seed for a new session. Clock times close together would start the
-- generator in nearly the same place, and give nearly the same weather.
function U.fresh_seed(t)
  local s = math.floor(t) % 2147483647
  for _ = 1, 3 do s = (s * 48271 + math.floor(s / 1009) + 11) % 2147483647 end
  return s
end

---------------------------------------------------------------------------
-- Units. settings.units is one of "yd_mil", "m_mil", "yd_moa".
---------------------------------------------------------------------------

U.settings = nil -- set by main

function U.metric() return U.settings.units == "m_mil" end
function U.moa() return U.settings.units == "yd_moa" end

-- Size of one turret click and one reticle subtension, in mrad.
function U.click_mil() if U.moa() then return 0.25 * 0.290888 else return 0.1 end end
function U.angle_unit_mil() if U.moa() then return 0.290888 else return 1 end end
function U.angle_name() if U.moa() then return "MOA" else return "MIL" end end

function U.dist(m, digits)
  if U.metric() then return string.format("%." .. (digits or 0) .. "f m", m) end
  return string.format("%." .. (digits or 0) .. "f yd", m / B.M_PER_YD)
end
function U.dist_value(m) if U.metric() then return m else return m / B.M_PER_YD end end
function U.dist_unit() if U.metric() then return "m" else return "yd" end end

-- An angle in mrad, as the display unit.
function U.ang(mil, digits)
  local v = mil / U.angle_unit_mil()
  return string.format("%." .. (digits or 1) .. "f", v)
end
function U.speed_value(mps) if U.metric() then return mps end return mps / B.MPS_PER_MPH end
function U.speed_unit() if U.metric() then return "m/s" end return "mph" end
function U.speed(mps)
  if U.metric() then return string.format("%.1f m/s", mps) end
  return string.format("%.1f mph", mps / B.MPS_PER_MPH)
end
function U.temp(k)
  if U.metric() then return string.format("%.0f °C", k - 273.15) end
  return string.format("%.0f °F", (k - 273.15) * 9 / 5 + 32)
end
function U.pressure(pa)
  if U.metric() then return string.format("%.0f hPa", pa / 100) end
  return string.format("%.2f inHg", pa / B.PA_PER_INHG)
end
function U.length_small(m)
  if U.metric() then return string.format("%.0f cm", m * 100) end
  return string.format("%.1f in", m / B.M_PER_IN)
end
function U.velocity(mps, digits)
  if U.metric() then return string.format("%." .. (digits or 0) .. "f m/s", mps) end
  return string.format("%." .. (digits or 0) .. "f fps", mps / B.M_PER_FT)
end
function U.energy(ftlb)
  if U.metric() then return string.format("%.0f J", ftlb / 0.737562) end
  return string.format("%.0f ft-lb", ftlb)
end

-- Clock position (1..12, halves) of a wind blowing FROM angle `from`
-- (radians, 0 = from the target, positive = from the right).
function U.clock(from)
  local h = from / (math.pi / 6)
  h = U.round(h, 0.5) % 12
  if h <= 0 then h = h + 12 end
  if h == math.floor(h) then return string.format("%d:00", h) end
  return string.format("%d:30", math.floor(h))
end

-- Simple serializer for settings and scores (tables of plain values).
function U.serialize(v, indent)
  indent = indent or ""
  local t = type(v)
  if t == "number" or t == "boolean" then return tostring(v) end
  if t == "string" then return string.format("%q", v) end
  local keys = {}
  for k in pairs(v) do keys[#keys + 1] = k end
  table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
  local parts = {}
  for _, k in ipairs(keys) do
    local ks = type(k) == "string" and string.format("[%q]", k) or "[" .. tostring(k) .. "]"
    parts[#parts + 1] = indent .. "  " .. ks .. " = " .. U.serialize(v[k], indent .. "  ")
  end
  return "{\n" .. table.concat(parts, ",\n") .. "\n" .. indent .. "}"
end

-- Read only the plain values emitted above. Never execute a save as Lua.
local escapes = { ['"'] = '"', ["\\"] = "\\", a = "\a", b = "\b", f = "\f",
  n = "\n", r = "\r", t = "\t", v = "\v", ["\n"] = "\n" }

local function parse(s)
  local i = 1
  local function take(pattern)
    local a, b = s:find(pattern, i)
    if a then i = b + 1; return s:sub(a, b) end
  end
  local function scalar()
    if take('^"') then
      local out = {}
      repeat
        out[#out + 1] = take('^[^"\\]*')
        if take('^"') then return table.concat(out) end
        assert(take("^\\"))
        -- %q uses decimal escapes as well as escaped literal newlines.
        local digits = take("^%d%d?%d?")
        out[#out + 1] = digits and string.char(tonumber(digits)) or assert(escapes[take("^.")])
      until false
    end
    if take("^true") then return true end
    if take("^false") then return false end
    local n = assert(tonumber(take("^[-+%d.eE]+")))
    assert(math.abs(n) < math.huge)
    return n
  end
  local function value(depth)
    if not take("^{%s*") then return scalar() end
    assert(depth < 32)
    local t = {}
    if take("^}") then return t end
    repeat
      assert(take("^%[%s*"))
      local k = scalar()
      assert(t[k] == nil and take("^%s*%]%s*=%s*"))
      t[k] = value(depth + 1)
    until not take("^%s*,%s*")
    assert(take("^%s*}"))
    return t
  end
  take("^%s*")
  local v = value(0)
  assert(take("^%s*$"))
  return v
end

function U.deserialize(s)
  local ok, v = pcall(parse, s)
  if ok then return v end
  return nil
end

return U
