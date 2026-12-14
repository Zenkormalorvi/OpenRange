-- A local cup lives only for the current session. Keep the first score
-- off the public card until the other player has finished the same date.
local History = require("src.daily_history")
local U = require("src.util")
local Cup = {}

-- Weak keys let an abandoned cup and its unrevealed score be collected.
-- false means no score is waiting. nil means an unknown or finished cup.
local pending = setmetatable({}, { __mode = "k" })

function Cup.new(key)
  local previous = History.previous(key)
  local earliest = previous and History.previous(previous)
  if not earliest then return nil end
  local c = {
    keys = { key, previous, earliest }, round = 1, player = 1,
    wins = { 0, 0 }, rounds = {}, finished = false,
  }
  pending[c] = false
  return c
end

local function active(c)
  return type(c) == "table" and pending[c] ~= nil and c.finished == false
    and U.valid_score(c.round, 3) and c.round > 0 and type(c.rounds) == "table"
    and type(c.wins) == "table" and U.valid_score(c.wins[1], 1) and U.valid_score(c.wins[2], 1)
end

function Cup.starter(round)
  return round == 2 and 2 or 1
end

local function winner(pair)
  if pair[1] == pair[2] then return 0 end
  return pair[1] > pair[2] and 1 or 2
end

function Cup.submit(c, round, player, score, hits)
  if not active(c) or round ~= c.round or round ~= #c.rounds + 1 or player ~= c.player
    or not U.valid_score(score) or not U.valid_score(hits, 6) then return false end

  local first = pending[c]
  if not first then
    if player ~= Cup.starter(round) then return false end
    pending[c] = { round = round, player = player, score = score, hits = hits }
    c.player = 3 - player
    return true
  end
  if round ~= first.round or player ~= 3 - first.player then return false end

  -- Scores are always in player order, including P2's opening round.
  local scores, counts = {}, {}
  scores[first.player], scores[player] = first.score, score
  counts[first.player], counts[player] = first.hits, hits
  local won = winner(scores)
  c.rounds[round] = { scores = scores, hits = counts, winner = won }
  if won ~= 0 then c.wins[won] = c.wins[won] + 1 end
  c.player = nil
  pending[c] = false
  if c.wins[1] == 2 or c.wins[2] == 2 or round == 3 then
    c.finished, c.winner = true, winner(c.wins)
    pending[c] = nil
  end
  return true
end

function Cup.advance(c)
  if not active(c) or c.player ~= nil or pending[c] or c.round >= 3 or #c.rounds ~= c.round then
    return false
  end
  c.round = c.round + 1
  c.player = Cup.starter(c.round)
  return true
end

return Cup
