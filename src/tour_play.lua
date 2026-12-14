-- A Tour stop launches an ordinary event. Only that event awards points and
-- records a result. The Tour compares the resulting profile with the old one.
local A = require("src.audio")
local D = require("src.data")
local I = require("src.input")
local Tour = require("src.tour")
local Result = require("src.tour_result")
local Play = {}

-- With no stop selected, offer a regular Prairie match for career points.
-- It cannot accidentally complete a stop from a different venue.
function Play.start(app, card_index, index, seed)
  local snapshot = Tour.snapshot(app)
  if not snapshot.cards[card_index] then return false end
  local card = snapshot.cards[index and card_index or 1]
  local stop = index and card.stops[index]
  if index and not (stop and stop.open) then return false end
  local ch = stop and stop.challenge
  local preset = app:rifle_by_id(ch and ch.rifle or app.settings.rifle)
  if not app:unlocked(preset) then preset = D.rifle_by_id("308") end
  local run = { card = card, index = index, origin = card_index, seed = seed or os.time() }
  app:start_range(stop and stop.mode or "match", preset, card.venue,
    { challenge = ch, seed = run.seed, tour = run })
  return true
end

-- Return to the attempted stop when leaving an event early.
function Play.leave(app, run)
  if run.index then app:go_tour(run.origin, run.index)
  else app:go_tour(nil, nil, run.origin) end
end

function Play.pin(app, card)
  if card.count ~= #card.stops then return end
  local id = card.venue.id
  app.settings.postcard = app.settings.postcard == id and "" or id
  app:save()
  A.play("click", 0.4)
end

local function progress(snapshot, pts)
  for _, card in ipairs(snapshot.cards) do
    for _, stop in ipairs(card.stops) do
      if not stop.done and not stop.open then
        local name = card.open and stop.name or card.venue.name
        return name .. " in " .. stop.need .. (stop.need == 1 and " pt" or " pts"), pts, pts + stop.need
      end
    end
  end
  return snapshot.collected == #snapshot.cards and "Tour complete" or "Postcards collected",
    snapshot.collected, #snapshot.cards
end

local Receipt = {}
Receipt.__index = Receipt

function Play.finish(range)
  local app, run, match = range.app, range.tour, range.match
  A.clear()
  app:save_log()
  local snapshot = Tour.snapshot(app)
  local card = snapshot.cards[run.card.index]
  local stop = run.index and card.stops[run.index]
  local result = setmetatable({
    app = app, screen = "tour_result", run = run, card = card, stop = stop,
    reward = range.reward, score = match.score, bridge = not stop,
    complete = snapshot.collected == #snapshot.cards,
    new_card = card.count == #card.stops and run.card.count < card.count,
  }, Receipt)
  result.ok = not stop or (stop.challenge and match.goal_ok == true)
    or (stop.threshold ~= nil and match.score >= stop.threshold)
  result.fresh = stop and stop.done and not run.card.stops[run.index].done or false
  result.progress, result.value, result.max = progress(snapshot, app:points())
  if result.ok or (stop and stop.done) then
    result.next = Tour.next_stop(snapshot, stop)
    if result.next then
      result.action = "Next stop"
    elseif result.complete then
      result.action = app.settings.postcard == card.venue.id and "Reset title" or "Set title"
    elseif not result.bridge then
      result.action = "Earn points"
    end
  end
  -- Release the live scene as soon as the receipt is ready.
  app:set_scene(result)
end

function Receipt:draw()
  Result.draw(self.app, self)
end

function Receipt:update()
  local app, run = self.app, self.run
  if I.pressed("b") then
    app:go_tour(nil, nil, run.origin)
  elseif I.pressed("a") then
    if not Play.start(app, run.origin, run.index, run.seed) then Play.leave(app, run) end
  elseif I.pressed("y") and self.action then
    if self.next then
      Play.start(app, self.next.card, self.next.index)
    elseif self.complete then
      Play.pin(app, self.card)
      app:go_tour(nil, nil, self.card.index)
    else
      Play.start(app, run.origin)
    end
  end
end

return Play
