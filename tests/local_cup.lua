-- Run from the game root with texlua tests/local_cup.lua or LuaJIT.
local Cup = require("src.local_cup")
local U = require("src.util")

local function reject(c, ...)
  local before = U.serialize(c)
  assert(Cup.submit(c, ...) == false and U.serialize(c) == before)
end

assert(not Cup.new(nil))
assert(not Cup.new("00010102"), "a cup requires three valid dates")
for _, bad in ipairs({ false, {}, 20260101, "", "20261302", "20250229", "notadate" }) do
  assert(not Cup.new(bad))
end
assert(table.concat(Cup.new("20240301").keys, ",") == "20240301,20240229,20240228")
assert(table.concat(Cup.new("20250301").keys, ",") == "20250301,20250228,20250227")
assert(not Cup.submit(nil) and not Cup.advance(nil))
for _, bad in ipairs({ false, 1, "bad", {}, { player = 1, round = 1 } }) do
  assert(not Cup.submit(bad, 1, 1, 5, 2) and not Cup.advance(bad))
end

local a, b = Cup.new("20260101"), Cup.new("20260101")
assert(table.concat(a.keys, ",") == "20260101,20251231,20251230")
reject(a, 1, 1)
reject(a, 1, 1, 1)
for _, bad in ipairs({ false, {}, "1", -1, 0.5, 0/0, math.huge, 100001 }) do
  reject(a, bad, 1, 1, 1)
  reject(a, 1, bad, 1, 1)
  reject(a, 1, 1, bad, 1)
  reject(a, 1, 1, 1, bad)
end
reject(a, 1, 1, 12, 7)

-- Before both scores arrive, the next player is the only public change.
assert(Cup.submit(a, 1, 1, 17, 5))
assert(Cup.submit(b, 1, 1, 0, 0))
assert(U.serialize(a) == U.serialize(b) and a.player == 2)
reject(a, 1, 2, 17, -1)
assert(Cup.submit(b, 1, 2, 8, 1) and b.rounds[1].winner == 2)
assert(Cup.submit(a, 1, 2, 8, 1) and a.rounds[1].winner == 1)
assert(a.rounds[1].scores[1] == 17 and a.rounds[1].hits[1] == 5)

-- Exhaust all 27 outcome sequences, stopping early on two straight wins.
-- P2 has more hits even on tied scores. Only round wins decide the cup.
local function play(outcomes)
  local c = Cup.new("20260510")
  assert(not c.finished and c.winner == nil and #c.rounds == 0)
  local wins = { 0, 0 }
  for round, won in ipairs(outcomes) do
    local first = round == 2 and 2 or 1
    local second = 3 - first
    local scores = { won == 1 and 11 or 10, won == 2 and 40 or 10 }
    local hits = { 2, 6 }
    assert(c.round == round and c.player == first and not Cup.advance(c))
    reject(c, round - 1, first, 9, 1)
    reject(c, round + 1, first, 9, 1)
    reject(c, round, second, 9, 1)
    assert(Cup.submit(c, round, first, scores[first], hits[first]))
    assert(c.player == second and not c.rounds[round] and not Cup.advance(c))
    reject(c, round, first, 9, 1)
    reject(c, round + 1, second, 9, 1)
    assert(Cup.submit(c, round, second, scores[second], hits[second]))
    assert(c.player == nil and #c.rounds == round)
    local row = c.rounds[round]
    assert(row.winner == won)
    if won ~= 0 then wins[won] = wins[won] + 1 end
    for p = 1, 2 do
      assert(row.scores[p] == scores[p] and row.hits[p] == hits[p] and c.wins[p] == wins[p])
      reject(c, round, p, 10, 2)
      reject(c, round + 1, p, 10, 2)
    end
    if round == 3 or (round == 2 and won ~= 0 and won == outcomes[1]) then
      local expected = wins[1] == wins[2] and 0 or (wins[1] > wins[2] and 1 or 2)
      assert(c.finished and c.winner == expected and not Cup.advance(c))
      return
    end
    assert(not c.finished and c.winner == nil and Cup.advance(c))
  end
end
for one = 0, 2 do
  for two = 0, 2 do
    for three = 0, 2 do play({ one, two, three }) end
  end
end
print("local cup checks passed")
