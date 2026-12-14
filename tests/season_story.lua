-- Run from the game root with texlua tests/season_story.lua or LuaJIT.
local Season = require("src.season")
local Story = require("src.season_story")
local U = require("src.util")

-- Only the scorecard is needed. Reading it may not play or record an event.
local field, add = Season.field, Season.add
Season.field = function() error("recalculated rival scores") end
Season.add = function() error("recorded another event") end
assert(not Story.snapshot({ results = {} }))
local s = { results = { { you = 50, r = { 40, 30, 20, 10, 0 } } } }
local first = Story.snapshot(s)
assert(first.place == 1 and first.rank == 2 and first.index == 1 and first.gap == 3)
assert(first.you.pts == 10 and first.them.pts == 7 and first.earned == 10)
assert(first.your_place == 1 and first.their_place == 2 and first.wins == 1 and not first.tiebreak)

-- Dutch is now one place ahead, even though Maren won the event.
s.results[2] = { you = 0, r = { 40, 30, 20, 10, 5 } }
local down = Story.snapshot(s)
assert(down.index == 2 and down.rival == Season.RIVALS[2] and down.them.i == 2)
assert(down.place == 3 and down.rank == 2 and down.gap == -1)
assert(down.your_place == 6 and down.their_place == 2 and down.earned == 1)
assert(down.quote:find("my old seat", 1, true), "Dutch just passed the player")
local maren = Story.snapshot(s, 1)
assert(maren.rank == 1 and maren.gap == -6 and maren.them.pts == 17)

-- A shared event win leaves the championship gap unchanged.
s.results[3] = { you = 12, r = { 12, 8, 7, 6, 5 } }
local tied = Story.snapshot(s, 1)
assert(tied.your_place == 1 and tied.their_place == 1 and tied.earned == 10)
assert(tied.wins == 1 and tied.losses == 1 and tied.ties == 1 and table.concat(tied.form) == "WLT")
assert(tied.gap == -6 and tied.you.wins == 2 and not tied.tiebreak)

-- Championship tiebreaks are separate from a tied event. In the first
-- example both earn 12 points, but the player has a win despite lower total.
local function pair(a, b)
  return Story.snapshot({ results = { a, b } }, 1)
end
local win = pair({ you = 6, r = { 5, 4, 3, 2, 1 } }, { you = 2, r = { 8, 10, 9, 5, 1 } })
assert(win.gap == 0 and win.tiebreak == "wins" and win.place < win.rank and win.you.total < win.them.total)
local total = pair({ you = 6, r = { 5, 4, 3, 2, 1 } }, { you = 5, r = { 9, 4, 3, 2, 1 } })
assert(total.gap == 0 and total.tiebreak == "total" and total.place > total.rank)
local exact = pair({ you = 6, r = { 5, 4, 3, 2, 1 } }, { you = 5, r = { 6, 4, 3, 2, 1 } })
assert(exact.gap == 0 and exact.tiebreak == "player" and exact.place < exact.rank)

-- W/L move the gap by three points. A/B move it by nine.
local scores = {
  W = { 6, 5, 4, 3, 2, 1 }, L = { 5, 6, 4, 3, 2, 1 }, T = { 6, 6, 4, 3, 2, 1 },
  A = { 6, 1, 5, 4, 3, 2 }, B = { 1, 6, 5, 4, 3, 2 },
}
local function card(pattern, rival)
  local season = { results = {} }
  for symbol in pattern:gmatch(".") do
    local v = scores[symbol]
    local row = { you = v[1], r = { v[2], v[3], v[4], v[5], v[6] } }
    row.r[1], row.r[rival] = row.r[rival], row.r[1]
    table.insert(season.results, row)
  end
  return season
end

local seen = {}
for i in ipairs(Season.RIVALS) do
  for _, pattern in ipairs({ "W", "WL", "WT", "WB", "LA", "AL", "BW", "LL", "WW",
      "WWW", "WWWW", "WWWWW", "LLLLLL", "WWWWWW", "WLWLWL" }) do
    local season = card(pattern, i)
    local before = U.serialize(season)
    local r = Story.snapshot(season, i)
    assert(r.index == i and r.wins + r.losses + r.ties == #pattern)
    assert(#r.quote > 0 and #r.quote <= 53 and not r.quote:find('[\r\n"]'))
    assert(not seen[r.quote], "repeated line for a different moment or rival: " .. r.quote)
    seen[r.quote] = true
    assert(Story.snapshot(season, i).quote == r.quote and U.serialize(season) == before)
  end
end
Season.field, Season.add = field, add
print("season story checks passed")
