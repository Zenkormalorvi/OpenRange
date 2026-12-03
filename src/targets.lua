-- src/targets.lua: what a target is and how a bullet scores on it.
--
-- Kinds:
--   plate   steel plate, round (no h) or rectangular
--   gong    round steel that rings; the size sets the pitch
--   bull    round plate that only counts in its centre circle
--   popper  steel that falls over when hit, then is reset
--   ipsc    cardboard silhouette with A / C / D scoring zones
--   walker  an ipsc silhouette on a trolley, moving across the range
local T = {}

T.ZONE_VALUE = { A = 5, C = 3, D = 1 }       -- IPSC points
T.ZONE_SHARE = { A = 1.0, C = 0.6, D = 0.2 } -- share of the distance points
T.BULL_CORE = 0.5                            -- inner circle, fraction of the radius

-- Which zone of a silhouette a point is in: u, v are the offsets from the
-- centre in units of half the width and half the height. Returns "A", "C",
-- "D" or nil (off the target).
function T.ipsc_zone(u, v)
  local au = math.abs(u)
  if v > 1 or v < -1 then return nil end
  if v > 0.62 then
    -- Head.
    if au > 0.3 then return nil end
    if au <= 0.2 and v <= 0.93 then return "A" end
    return "D"
  end
  -- Body, with sloped shoulders.
  local limit = 1
  if v > 0.3 then limit = 1 - (v - 0.3) * 1.2 end
  if au > limit then return nil end
  if au <= 0.33 and v >= -0.25 and v <= 0.55 then return "A" end
  if au <= 0.62 and v >= -0.7 and v <= 0.6 then return "C" end
  return "D"
end

-- A hit test at (lat, vert) metres from the target's centre (+ right, + up).
-- Returns nil for a miss, else { zone = ..., counts = bool }.
function T.test(tg, lat, vert, grow)
  grow = grow or 1
  local k = tg.kind
  if k == "ipsc" or k == "walker" then
    local zone = T.ipsc_zone(lat / (tg.w / 2 * grow), vert / (tg.h / 2 * grow))
    if zone then return { zone = zone, counts = true } end
    return nil
  elseif tg.round then
    local r = tg.w / 2 * grow
    local d2 = lat * lat + vert * vert
    if d2 > r * r then return nil end
    if k == "bull" then
      if d2 <= (r * T.BULL_CORE) ^ 2 then return { zone = "core", counts = true } end
      return { zone = "edge", counts = false }
    end
    return { counts = true }
  else
    if math.abs(lat) <= tg.w / 2 * grow and math.abs(vert) <= tg.h / 2 * grow then
      return { counts = true }
    end
    return nil
  end
end

-- Distance points for a scoring hit (the match rule is 1 point per 100 yd),
-- shared out by zone on silhouettes.
function T.points(dist_m, zone)
  local base = math.max(1, math.floor(dist_m / 0.9144 / 100 + 0.5))
  local share = T.ZONE_SHARE[zone or ""] or 1
  return math.max(1, math.floor(base * share + 0.5))
end

function T.is_moving(tg) return tg.motion ~= nil end

-- Where a moving target is at world time t: the offset along its lateral
-- axis (+ right of its bearing), a triangle wave of constant speed with a
-- short pause at each end.
function T.offset(tg, t)
  local m = tg.motion
  if not m then return 0 end
  local period = 4 * m.amp / m.speed
  local u = (t / period + m.phase) % 1
  local tri = (u < 0.5) and (4 * u - 1) or (3 - 4 * u)
  tri = math.max(-1, math.min(1, tri * 1.12))
  return m.amp * tri
end

-- Pitch multiplier for a gong of a given face size (m).
function T.gong_pitch(w)
  local inches = w / 0.0254
  return math.max(0.4, math.min(1.7, (14 / inches) ^ 0.55))
end

-- A short label of a kind for lists.
T.NAMES = {
  plate = "Plate", gong = "Gong", bull = "Bull plate", popper = "Popper", ipsc = "Silhouette", walker = "Walker",
}

return T
