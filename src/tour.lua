-- The Tour is a view of existing badges and personal bests. There is no
-- separate save state, and replaying a stop cannot earn a second stamp.
local D = require("src.data")
local Prs = require("src.prs")
local U = require("src.util")
local Tour = {}

-- Challenge IDs refer to the same events as the Challenges menu.
local route = {
  { venue = "prairie", "gongs", "patience", "walk" },
  { venue = "canyon", "zones",
    { name = "Canyon Classic", mode = "match", threshold = 20 }, "crossing" },
  { venue = "alpine",
    { name = "Summit Cup", mode = "match", threshold = 30 }, "thinair",
    { name = "Ridge Circuit", mode = "prs", threshold = 4 } },
  { venue = "desert",
    { name = "Desert Open", mode = "match", threshold = 40 },
    { name = "Sunset Circuit", mode = "prs", threshold = 6 }, "twomiles" },
}

local function table_or_empty(t) return type(t) == "table" and t or {} end
local function whole(n)
  return type(n) == "number" and n >= 0 and n < math.huge and n == math.floor(n)
end

-- Read the original venue:id and prs:venue:id keys directly. A preset
-- may have been removed since the record was set. Use the same loose
-- points ceiling as Season.sanitize for old matches. PRS counts rounds.
local function records(scores)
  local best = { match = {}, prs = {} }
  local rounds = Prs.rounds()
  for key, score in pairs(table_or_empty(scores)) do
    if type(key) == "string" then
      local prs = key:match("^prs:(%w+):[%w_%-]+$")
      local venue = prs or key:match("^(%w+):[%w_%-]+$")
      if D.matches[venue] and U.valid_score(score, prs and rounds) then
        local list = prs and best.prs or best.match
        list[venue] = math.max(list[venue] or 0, score)
      end
    end
  end
  return best
end

-- A result may refer to a stop in a previous snapshot. Locate it by
-- card and position, and search at most one lap excluding that stop.
function Tour.next_stop(snapshot, after)
  local passed, first = not after, nil
  for i, card in ipairs(snapshot.cards) do
    for j, stop in ipairs(card.stops) do
      if after and i == after.card and j == after.index then
        passed = true
      elseif stop.open and not stop.done then
        if passed then return stop end
        first = first or stop
      end
    end
  end
  return first
end

function Tour.snapshot(app)
  local career = table_or_empty(app.career)
  local badges = table_or_empty(career.badges)
  local best = records(app.scores)
  local points = whole(career.points) and career.points or 0
  local locks = table_or_empty(app.settings).career_locks ~= false
  local function remaining(item)
    return locks and math.max(0, (item.unlock or 0) - points) or 0
  end

  local snapshot = { cards = {}, count = 0, collected = 0 }
  for i, entry in ipairs(route) do
    local venue = D.venue_by_id(entry.venue)
    local need = remaining(venue)
    local card = { index = i, venue = venue, stops = {}, count = 0, open = need == 0, need = need }
    snapshot.cards[i] = card
    for j, event in ipairs(entry) do
      local stop = { index = j, card = i, need = need }
      if type(event) == "string" then
        local ch = D.challenge_by_id(event)
        stop.name, stop.mode, stop.challenge = ch.name, "challenge", ch
        stop.need = math.max(need, remaining(D.rifle_by_id(ch.rifle)))
        stop.goal = ch.goal.hits == 1 and "1 hit" or D.goal_text(ch.goal)
        stop.done = badges["ch_" .. ch.id] == true
      else
        stop.name, stop.mode, stop.threshold = event.name, event.mode, event.threshold
        stop.goal = event.threshold .. (event.mode == "prs" and " hits" or " pts")
        stop.best = best[event.mode][venue.id]
        stop.done = (stop.best or 0) >= event.threshold
      end
      stop.open = stop.need == 0
      card.stops[j] = stop
      if stop.done then card.count = card.count + 1 end
    end
    snapshot.count = snapshot.count + card.count
    if card.count == #card.stops then snapshot.collected = snapshot.collected + 1 end
  end
  snapshot.next = Tour.next_stop(snapshot)
  return snapshot
end

return Tour
