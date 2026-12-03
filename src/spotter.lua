-- src/spotter.lua: what the spotter says. Four styles, and a spotter who
-- gets better the more rounds you shoot together (career-wide).
local Spotter = {}

Spotter.STYLES = { "standard", "terse", "chatty", "coach" }
Spotter.LEVEL_NAMES = { "Rookie", "Steady", "Veteran" }

-- Rounds shot with the spotter -> level 1..3.
function Spotter.level(n)
  n = n or 0
  if n >= 100 then return 3 elseif n >= 30 then return 2 end
  return 1
end

-- Rounds to the next level (nil at the top).
function Spotter.to_next(n)
  n = n or 0
  if n < 30 then return 30 - n elseif n < 100 then return 100 - n end
  return nil
end

local CHATTY_HIT = {
  "That's a hit!", "Good hit. Steel is singing.", "On it. Nice shot.", "Got it. Do that again.",
  "Smack. Right where you wanted it.", "Hit! Cycle the bolt.",
}
local CHATTY_NEAR = {
  "So close! I felt that one.", "Missed by a hair.", "You kissed it. Just missed.", "Whoa, almost.",
}
local CHATTY_MISS = {
  "Miss. Take a breath.", "Not this time. Check the wind.", "Missed. Settle in.", "Wide. Look at the flags.",
}

local function pick(list, rng)
  return list[1 + math.floor(rng.next() * #list) % #list]
end

-- ctx: style, level, rng, result ("hit" | "edge" | "wrong" | "miss" | "dirt" | "none"),
--   tg, called, dist (text), vel (text), zone, pts, up, right (display text with
--   direction words), up_dir, right_dir ("high"/"low", "right"/"left"), near,
--   ground (text), cause (name, size text), wind (text) or nil, popper (bool), gong (bool)
function Spotter.line(c)
  local style = c.style or "standard"
  local out
  local r = c.result
  local tgname = c.tg and ("T" .. c.tg.n) or "?"
  local zone = c.zone and (c.zone == "core" and "centre" or (c.zone .. " zone")) or nil
  if style == "terse" then
    if r == "hit" then
      out = "Hit." .. (zone and (" " .. zone .. ".") or "")
    elseif r == "edge" then out = "Edge. No score."
    elseif r == "wrong" then out = "Wrong plate."
    elseif r == "miss" then
      out = string.format("%s %s, %s %s.", c.up_dir == "high" and "High" or "Low", c.up_n, c.right_dir == "right" and "right" or "left", c.right_n)
    elseif r == "dirt" then out = "Dirt, " .. (c.ground or "?") .. "."
    else out = "No splash." end
  elseif style == "chatty" then
    if r == "hit" then
      out = pick(CHATTY_HIT, c.rng)
      if zone then out = out .. " " .. zone .. ", " .. tgname .. "." end
      if c.gong then out = out .. " Listen to that gong." end
    elseif r == "edge" then out = "You clipped the edge of " .. tgname .. ". Steel rang, no score."
    elseif r == "wrong" then out = "That's the wrong plate, " .. tgname .. "."
    elseif r == "miss" then
      out = (c.near and pick(CHATTY_NEAR, c.rng) or pick(CHATTY_MISS, c.rng)) ..
        string.format(" %s %s, %s %s.", c.up_n, c.up_dir, c.right_n, c.right_dir)
    elseif r == "dirt" then out = "Dirt, " .. (c.ground or "?") .. " out. Something went wrong."
    else out = "I didn't see a splash." end
  else
    -- standard and coach
    if r == "hit" then
      out = string.format("HIT  %s  %s  (%s)", tgname, c.dist or "", c.vel or "")
      if zone then out = out .. string.format("  %s  +%d", zone, c.pts or 0) end
      if c.popper then out = out .. "  Down" end
    elseif r == "edge" then out = string.format("Edge of %s: steel, no score", tgname)
    elseif r == "wrong" then out = string.format("Wrong plate: hit T%d, called T%d", c.tg.n, c.called.n)
    elseif r == "miss" then
      out = string.format("Miss %s: %s %s %s, %s %s %s%s", tgname, c.up_n, c.unit, c.up_dir, c.right_n, c.unit,
        c.right_dir, c.near and "  (close!)" or "")
    elseif r == "dirt" then out = "Impact in the dirt, " .. (c.ground or "?")
    else out = "No splash seen." end
  end
  -- A steadier spotter reads the wind for you (not while it is the test).
  if c.wind and c.level >= 2 and r ~= "none" then out = out .. "  " .. c.wind end
  if style == "coach" and c.cause and r ~= "none" then
    out = out .. "  Biggest cause: " .. c.cause
  end
  return out
end

-- The spotter's wind read: a steady-crosswind estimate with an error that
-- shrinks as the level rises. eff is in m/s (+ blowing left to right).
function Spotter.wind_read(level, eff, gusty, rng, speed_value, speed_unit)
  if eff == nil then return nil end
  local sd = (level >= 3) and 0.4 or 1.0
  local mph = eff / 0.44704 + rng.gauss() * sd
  local txt
  if math.abs(mph) < 1 then
    txt = "Wind light."
  else
    local v = math.abs(speed_value(math.abs(mph) * 0.44704))
    txt = string.format("Wind about %.0f %s from the %s.", v, speed_unit, mph > 0 and "left" or "right")
  end
  if level >= 3 and gusty then txt = txt .. " Gust at the break." end
  return txt
end

return Spotter
