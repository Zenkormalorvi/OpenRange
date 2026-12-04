-- src/duel.lua: the rules of the sniper duel: three firing spots each and
-- the best of three rounds. The range scene runs it; the host's tally decides
-- each round, so both devices always agree.
local U = require("src.util")

local Duel = {}
Duel.ROUNDS = 3
Duel.TARGET = 8    -- points that take a round, at middle ranges
Duel.TIME = 120    -- seconds in a round
-- Up close nearly every shot hits, so a round takes more points; far out the
-- shots are slow to come good, so it lasts longer.
Duel.NEAR_YD, Duel.NEAR_TARGET = 600, 12
Duel.FAR_YD, Duel.FAR_TIME = 1100, 180
Duel.BREAK = 7     -- seconds between rounds
Duel.CRAWL = 1.5   -- least time still down after crawling
-- Getting down takes a moment. A round that lands sooner after you start than
-- this still finds you; one that lands later goes over you.
Duel.DROP = 0.7
Duel.REST = 2.5       -- before cover is ready again
Duel.DIVE_REST = 30   -- the same, after diving from a round already fired
-- Up close the silhouette is a small one: this tall at most (mil).
Duel.NEAR_MIL = 0.85
Duel.SPOT_NAME = { [-1] = "LEFT", [0] = "CENTRE", [1] = "RIGHT" }

local atan2 = math.atan2 or math.atan

-- Spots are a hundredth of the range apart (about 10 mil), within reason.
function Duel.spacing(dist) return U.clamp(dist * 0.01, 4, 12) end

-- The points that take a round and its length, for a silhouette dist metres
-- away. Both devices see the same distance, so they agree.
function Duel.rules(dist)
  local yd = dist / 0.9144
  if yd < Duel.NEAR_YD then return Duel.NEAR_TARGET, Duel.TIME end
  if yd > Duel.FAR_YD then return Duel.TARGET, Duel.FAR_TIME end
  return Duel.TARGET, Duel.TIME
end

-- Shrinks a near silhouette, which would otherwise hardly be missed. Its foot
-- stays where it was. Both devices see the same distance, so they agree.
function Duel.trim(tg)
  if tg.kind ~= "ipsc" or tg.dist / 0.9144 >= Duel.NEAR_YD then return false end
  local s = Duel.NEAR_MIL * tg.dist / 1000 / tg.h
  if s >= 1 then return false end
  local foot = tg.y - tg.h / 2
  tg.w, tg.h = tg.w * s, tg.h * s
  tg.y = foot + tg.h / 2
  return true
end

-- True if cover taken now beats a round landing at `lands` (same clock).
function Duel.beats(now, lands)
  return lands ~= nil and lands - now >= Duel.DROP
end

-- True if a round fired at him when he was in `spot` finds him gone when it
-- lands: down long enough, or already up again somewhere else.
function Duel.gone(d, tg, spot, now)
  if tg.hidden then return d.down_at ~= nil and now - d.down_at >= Duel.DROP end
  return spot ~= nil and spot ~= d.theirs
end

-- Lays out the places the other silhouette can appear: its own shift and
-- ours add up, so there are five, two to each side of the middle. Cuts a
-- shooting lane to each, so none is hidden by the ground.
function Duel.new(world, tg)
  local small = Duel.trim(tg)
  local b = atan2(tg.z, tg.x)
  local flat = math.sqrt(tg.x * tg.x + tg.z * tg.z)
  local step = Duel.spacing(flat)
  local places = {}
  for k = -2, 2 do
    local x, z, y = tg.x, tg.z, tg.y
    if k ~= 0 then
      x, z = tg.x - k * step * math.sin(b), tg.z + k * step * math.cos(b)
      y = world:base_ground(x, z) + tg.yoff + tg.h / 2
    end
    local along = math.sqrt(x * x + z * z)
    places[k] = { x = x, y = y, z = z, bearing = atan2(z, x), dist = math.sqrt(x * x + y * y + z * z) }
    if k ~= 0 then
      world.lanes[#world.lanes + 1] = { bx = x / along, bz = z / along, dist = along, y = y - tg.h / 2 }
    end
  end
  local target, time = Duel.rules(tg.dist)
  return {
    places = places, step = step, target = target, time = time, small = small,
    round = 1, mine = 0, theirs = 0, moved = false,
    taken = 0,                       -- points against us this round
    wins = { me = 0, them = 0 }, total = { me = 0, them = 0 },
    history = {},
  }
end

-- Where the silhouette stands for our spot and theirs (-1 left, 0, 1 right,
-- each from that shooter's own point of view). Moving right slides him left
-- in our glass; so does his moving to his right, as he faces us.
function Duel.place(d, tg)
  local p = d.places[-(d.mine + d.theirs)]
  tg.x, tg.y, tg.z, tg.x0, tg.z0 = p.x, p.y, p.z, p.x, p.z
  tg.bearing, tg.dist = p.bearing, p.dist
end

-- A spot number from the other device; anything odd reads as the middle.
function Duel.spot(v)
  v = tonumber(v)
  if v == -1 or v == 1 then return v end
  return 0
end

-- Books a finished round. Returns "me", "them" or "draw".
function Duel.score_round(d, me, them)
  local who = (me > them) and "me" or ((them > me) and "them" or "draw")
  if who ~= "draw" then d.wins[who] = d.wins[who] + 1 end
  d.total.me, d.total.them = d.total.me + me, d.total.them + them
  d.history[#d.history + 1] = { me = me, them = them, who = who }
  return who
end

function Duel.over(d)
  local need = math.floor(Duel.ROUNDS / 2) + 1
  return d.wins.me >= need or d.wins.them >= need or #d.history >= Duel.ROUNDS
end

-- Rounds first, then points.
function Duel.result(d)
  local a, b = d.wins.me, d.wins.them
  if a == b then a, b = d.total.me, d.total.them end
  return (a > b) and "win" or ((a < b) and "loss" or "tie")
end

return Duel
