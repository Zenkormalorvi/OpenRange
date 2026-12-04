-- src/share.lua: a handloaded rifle as a short code that can be read out and
-- typed in on another handheld.
--
-- A code holds only what differs from the nearest preset rifle, so an
-- ordinary build is about a dozen characters. The last two characters are a
-- check: any one wrong character, or two neighbours swapped, is caught.
--
-- Codes refer to places in the lists of presets, calibres, parts, cartridges
-- and reticles. Only ever add to the END of those lists, or old codes will
-- build something else.
local D = require("src.data")
local Load = require("src.handload")

local Share = {}

Share.ALPHA = "0123456789ABCDEFGHJKMNPQRSTVWXYZ" -- no I, L, O or U
Share.MAX = 32                                    -- longest code there can be
local VERSION = 1

local value_of = {}
for i = 1, #Share.ALPHA do value_of[Share.ALPHA:sub(i, i)] = i - 1 end
value_of.O, value_of.I, value_of.L = 0, 1, 1

local floor, abs = math.floor, math.abs
local function q(v, k) return floor(v * k + 0.5) end

local function index_of(list, pred)
  for i, v in ipairs(list) do if pred(v) then return i end end
end
local function caliber_of(dia) return index_of(D.calibers, function(c) return abs(c[1] - dia) < 1e-6 end) end

local function check_value(syms, n)
  local s = n * 37
  for i = 1, n do s = (s + i * (syms[i] + 1)) % 1021 end
  return s % 1021
end

---------------------------------------------------------------------------
-- Encoding
---------------------------------------------------------------------------

local function push(bits, v, n)
  for i = n - 1, 0, -1 do bits[#bits + 1] = floor(v / 2 ^ i) % 2 end
end

-- A flag, then the value only if it differs from the usual one.
local function differ(bits, v, usual, n)
  if v == usual then push(bits, 0, 1) else push(bits, 1, 1); push(bits, v, n) end
end

local function fields(r)
  if not (r.parts and r.hand) then
    return nil, "This rifle keeps the load it was saved with, which a code cannot carry. Edit it, change Cartridge to handload it, and save."
  end
  local f = {
    mass = q(r.mass, 1), drag = (r.drag == "G1") and 0 or 1, bc = q(r.bc, 1000), twist = q(r.twist, 100),
    left = (r.twist_dir or 1) < 0 and 1 or 0, sight = q(r.sight, 100), zero = q(r.zero, 100),
    length = q(r.length, 1000),
    manual = (r.len_manual or abs(r.length - D.auto_length(r.mass, r.dia)) > 0.0005) and 1 or 0,
    reticle = index_of(D.reticles, function(x) return x.id == (r.reticle or "tree") end),
    case = index_of(Load.cases, function(x) return x.id == r.hand.case end),
    charge = q(r.hand.charge, 1) - Load.MIN, seat = q(r.hand.seat, 1 / Load.SEAT_STEP), parts = {},
  }
  local ok = f.mass >= 15 and f.mass <= 900 and abs(r.mass - f.mass) < 1e-6
    and f.bc >= 20 and f.bc <= 1500 and f.twist >= 500 and f.twist <= 2400
    and f.sight >= 80 and f.sight <= 360 and f.zero >= 2000 and f.zero <= 60000
    and (f.manual == 0 or (f.length >= 300 and f.length <= 3500))
    and f.reticle and f.case and f.charge >= 0 and f.charge <= Load.MAX - Load.MIN
    and f.seat >= 0 and f.seat <= q(Load.SEAT_MAX, 1 / Load.SEAT_STEP)
  for k, kind in ipairs(D.part_kinds) do
    f.parts[k] = index_of(D.parts[kind], function(x) return x.id == r.parts[kind] end)
    ok = ok and f.parts[k] ~= nil
  end
  if not ok then return nil, "Some number on this rifle is outside what a code can hold." end
  return f
end

local function encode_from(r, f, b)
  local base = D.rifles[b]
  local bits = {}
  push(bits, VERSION, 2)
  push(bits, b - 1, 3)
  if abs(r.dia - base.dia) < 1e-6 then push(bits, 0, 1)
  else
    local c = caliber_of(r.dia)
    if not c then return nil end
    push(bits, 1, 1); push(bits, c - 1, 4)
  end
  differ(bits, f.mass, base.mass, 10)
  push(bits, f.manual, 1)
  if f.manual == 1 then differ(bits, f.length, q(base.length, 1000), 12) end
  push(bits, f.drag, 1)
  differ(bits, f.bc, q(base.bc, 1000), 11)
  differ(bits, f.twist, q(base.twist, 100), 12)
  push(bits, f.left, 1)
  differ(bits, f.sight, q(base.sight, 100), 9)
  differ(bits, f.zero, q(base.zero, 100), 16)
  differ(bits, f.reticle - 1, 0, 2)
  for k, kind in ipairs(D.part_kinds) do
    local _, usual = D.part(kind, D.default_parts[kind])
    differ(bits, f.parts[k] - 1, usual - 1, 3)
  end
  local _, own = Load.case(base.id)
  differ(bits, f.case - 1, (own or 1) - 1, 4)
  differ(bits, f.charge, -Load.MIN, 4)
  differ(bits, f.seat, q(Load.DEFAULT_SEAT, 1 / Load.SEAT_STEP), 5)
  local syms = {}
  for i = 1, #bits, 5 do
    local v = 0
    for j = 0, 4 do v = v * 2 + (bits[i + j] or 0) end
    syms[#syms + 1] = v
  end
  local c = check_value(syms, #syms)
  syms[#syms + 1], syms[#syms + 2] = floor(c / 32), c % 32
  local out = {}
  for i, v in ipairs(syms) do out[i] = Share.ALPHA:sub(v + 1, v + 1) end
  return table.concat(out)
end

-- The code for rifle r, or nil and why not.
function Share.encode(r)
  local f, why = fields(r)
  if not f then return nil, why end
  local best
  for b = 1, math.min(8, #D.rifles) do
    local code = encode_from(r, f, b)
    if code and (not best or #code < #best) then best = code end
  end
  if not best then return nil, "A code cannot hold this calibre." end
  return best
end

---------------------------------------------------------------------------
-- Decoding
---------------------------------------------------------------------------

-- Spaces and dashes dropped, capitals, and look-alike letters read as digits.
function Share.clean(text)
  local out = {}
  for ch in tostring(text or ""):upper():gmatch("[^%s%-]") do
    local v = value_of[ch]
    if not v then return nil end
    out[#out + 1] = Share.ALPHA:sub(v + 1, v + 1)
  end
  return table.concat(out)
end

-- In fours, for reading.
function Share.pretty(code) return (code:gsub("(....)", "%1 "):gsub(" $", "")) end

local BAD = "That code does not check out."

-- The rifle a code describes (not yet named or saved), or nil and why not.
function Share.decode(text)
  local code = Share.clean(text)
  if not code or #code < 3 or #code > Share.MAX then return nil, BAD end
  local syms = {}
  for i = 1, #code do syms[i] = value_of[code:sub(i, i)] end
  local n = #syms - 2
  if syms[n + 1] * 32 + syms[n + 2] ~= check_value(syms, n) then return nil, BAD end

  local at, short = 0, false
  local function take(count)
    local v = 0
    for _ = 1, count do
      local s = syms[floor(at / 5) + 1]
      if at >= n * 5 then short, s = true, 0 end
      v = v * 2 + floor(s / 2 ^ (4 - at % 5)) % 2
      at = at + 1
    end
    return v
  end
  local function other(usual, count) if take(1) == 1 then return take(count) end return usual end

  if take(2) ~= VERSION then return nil, "That code is from a newer version of the game." end
  local base = D.rifles[take(3) + 1]
  if not base then return nil, BAD end
  local dia = base.dia
  if take(1) == 1 then
    local c = D.calibers[take(4) + 1]
    if not c then return nil, BAD end
    dia = c[1]
  end
  local mass = other(base.mass, 10)
  local manual = take(1) == 1
  local length = manual and other(q(base.length, 1000), 12) / 1000 or nil
  local drag = take(1) == 0 and "G1" or "G7"
  local bc = other(q(base.bc, 1000), 11)
  local twist = other(q(base.twist, 100), 12)
  local left = take(1) == 1
  local sight = other(q(base.sight, 100), 9)
  local zero = other(q(base.zero, 100), 16)
  local reticle = D.reticles[other(0, 2) + 1]
  local parts = {}
  for _, kind in ipairs(D.part_kinds) do
    local _, usual = D.part(kind, D.default_parts[kind])
    local p = D.parts[kind][other(usual - 1, 3) + 1]
    if not p then return nil, BAD end
    parts[kind] = p.id
  end
  local _, own = Load.case(base.id)
  local case = Load.cases[other((own or 1) - 1, 4) + 1]
  local charge = other(-Load.MIN, 4) + Load.MIN
  local seat = other(q(Load.DEFAULT_SEAT, 1 / Load.SEAT_STEP), 5)
  -- Everything must be used up, bar the padding of the last character.
  if short or n * 5 - at >= 5 then return nil, BAD end
  while at < n * 5 do if take(1) ~= 0 then return nil, BAD end end
  if not (reticle and case and mass >= 15 and mass <= 900 and bc >= 20 and bc <= 1500 and twist >= 500 and twist <= 2400
      and sight >= 80 and sight <= 360 and zero >= 2000 and zero <= 60000 and (not length or (length >= 0.3 and length <= 3.5))
      and charge <= Load.MAX and seat <= q(Load.SEAT_MAX, 1 / Load.SEAT_STEP)) then
    return nil, BAD
  end
  local hand = Load.new(case.id)
  hand.charge = case.rimfire and 0 or charge
  hand.seat = seat * Load.SEAT_STEP
  return D.finish_custom({
    drag = drag, bc = bc / 1000, mass = mass, dia = dia, length = length or D.auto_length(mass, dia), len_manual = manual,
    twist = twist / 100, twist_dir = left and -1 or 1, sight = sight / 100, zero = zero / 100,
    reticle = reticle.id, parts = parts, hand = hand,
  })
end

return Share
