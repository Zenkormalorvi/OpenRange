-- Talks a new player through their first long shot, in Ten Rounds: measure,
-- open the calculator, set the scope, hold a breath, fire, correct. It only
-- watches what the player does. It never blocks a button, and it stops after
-- the first hit.
local F = require("src.fonts")
local I = require("src.input")
local Scope = require("src.scope")
local U = require("src.util")
local UI = require("src.guide")
local G = love.graphics
local Coach = {}

-- Only until the mission has been cleared once.
function Coach.new(r)
  local best = r.app.career.campaign
  if r.campaign and r.campaign.index == 2 and r.drill and not (best and best[2]) then return { left = 9 } end
end

function Coach.lase(r, target)
  local c = r.coach
  if not c then return end
  c.measured = target ~= nil and target == r:called_target()
  c.missed_lase = not c.measured
end

function Coach.dialled(r)
  if r.coach and r.coach.measured then r.coach.set = true end
end

local function turret(v, plus, minus)
  local shown = U.round(v / U.click_mil()) * U.click_mil() / U.angle_unit_mil()
  return string.format("%s %.1f", shown >= 0 and plus or minus, math.abs(shown))
end

-- A shot has landed. After a miss, work out where the turrets should go.
function Coach.landed(r, res)
  local c, call = r.coach, res.call
  if not c or r.hits > 0 or not call then return end
  c.fix = { e = turret(res.inp.dial.e - call.up, "U", "D"), w = turret(res.inp.dial.w - call.right, "R", "L") }
  c.set = true
end

-- What to do next, or nil when there is nothing to say.
function Coach.text(r)
  local c = r.coach
  if not c or r.pause or r.overlay == "debrief" or r.overlay == "list" or r.overlay == "kestrel" then return end
  if r.hits > 0 then
    return "That is every long shot: measure, set the scope, breathe, fire. Do the same for each new target."
  end
  local tg = r:called_target()
  if not tg then return end
  for _, fl in ipairs(r.flights) do if not fl.done then return "Watch for where it lands." end end
  local name = "T" .. tg.n
  if r.overlay == "calc" then
    if c.set or not c.measured then return "Press {b} to close the calculator." end
    return "It already has the distance. Press {a} to set the scope for it."
  end
  local x, y = math.atan(tg.z / tg.x) - r.yaw, math.atan(tg.y / math.sqrt(tg.x ^ 2 + tg.z ^ 2)) - r.pitch
  if x * x + y * y > (Scope.half_fov(r.mag) * 0.9) ^ 2 then
    return "Follow the gold arrows to " .. name .. " with the left stick."
  end
  if c.fix then
    return "Now correct it. With the D-pad, set the scope to " .. c.fix.e .. " and " .. c.fix.w .. ". Then aim at the middle and fire again."
  end
  if c.set then return "Aim at the middle of " .. name .. ". Hold {breath} to steady the rifle, then press {fire}." end
  if c.measured then return "Good. Now press {y} to open the calculator." end
  if c.missed_lase then return "That measured the ground. Hold {breath}, center " .. name .. " and press {a} again." end
  return "Put the crosshair on " .. name .. " and press {a} to measure how far it is."
end

function Coach.update(r, dt)
  local c = r.coach
  if not c or r.hits == 0 then return end
  c.left = c.left - dt
  if c.left <= 0 then r.coach = nil end
end

function Coach.draw(r)
  local text = Coach.text(r)
  if not text then return end
  G.setColor(UI.bg[1], UI.bg[2], UI.bg[3], 0.94)
  G.rectangle("fill", 108, 378, 424, 48, 6)
  G.setColor(UI.gold)
  G.rectangle("fill", 108, 378, 4, 48)
  G.setColor(UI.ink)
  G.setFont(F.menu)
  G.printf(I.prompt(text), 122, 383, 402, "left")
end

return Coach
