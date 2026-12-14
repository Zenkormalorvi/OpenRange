-- Run from the game root with texlua tests/tour_model.lua or LuaJIT.
local D = require("src.data")
local Tour = require("src.tour")
local U = require("src.util")

local app = { settings = { career_locks = true }, career = { points = 0, badges = {} }, scores = {} }
local fresh = Tour.snapshot(app)
assert(fresh.count == 0 and fresh.collected == 0 and #fresh.cards == 4)
assert(fresh.next == fresh.cards[1].stops[1])
local expected = {
  { "prairie", "gongs", "patience", "walk" },
  { "canyon", "zones", { "Canyon Classic", "match", 20 }, "crossing" },
  { "alpine", { "Summit Cup", "match", 30 }, "thinair", { "Ridge Circuit", "prs", 4 } },
  { "desert", { "Desert Open", "match", 40 }, { "Sunset Circuit", "prs", 6 }, "twomiles" },
}
for i, card in ipairs(fresh.cards) do
  assert(card.index == i and card.venue == D.venue_by_id(expected[i][1]))
  assert(card.count == 0 and #card.stops == 3)
  for j, stop in ipairs(card.stops) do
    assert(stop.index == j and stop.card == i and stop.done == false and stop.best == nil)
    local event = expected[i][j + 1]
    if type(event) == "string" then
      local ch = D.challenge_by_id(event)
      assert(stop.mode == "challenge" and stop.name == ch.name and stop.challenge == ch)
      assert(ch.venue == card.venue.id and stop.threshold == nil)
      assert(stop.goal == (ch.goal.hits == 1 and "1 hit" or D.goal_text(ch.goal)))
    else
      assert(stop.name == event[1] and stop.mode == event[2] and stop.threshold == event[3])
      assert(stop.challenge == nil and stop.goal == event[3] .. (event[2] == "prs" and " hits" or " pts"))
    end
  end
end

-- Opening a venue does not necessarily open every challenge on its card.
local unlocks = { {0, 0, 0}, {40, 40, 80}, {120, 120, 120}, {200, 200, 400} }
for _, pts in ipairs({0, 39, 40, 79, 80, 119, 120, 199, 200, 399, 400}) do
  app.career.points = pts
  for i, card in ipairs(Tour.snapshot(app).cards) do
    assert(card.need == math.max(0, unlocks[i][1] - pts) and card.open == (card.need == 0))
    for j, stop in ipairs(card.stops) do
      assert(stop.need == math.max(0, unlocks[i][j] - pts) and stop.open == (stop.need == 0))
    end
  end
end

-- Legacy records survive even if the custom preset is gone. Keep modes
-- separate and ignore unrelated keys, bogus entries and unearned badges.
local legacy = { scores = {
  ["canyon:old-preset"] = 20, ["canyon:custom77"] = 31, ["canyon:active"] = 8,
  ["alpine:retired"] = 0, ["prs:alpine:custom8"] = 4, ["desert:active"] = 39,
  ["prs:desert:old"] = 5, ["prs:desert:bad"] = 19, ["prs:desert:dupe"] = 5.5,
  ["alpine:nil"] = -1, ["alpine:bad"] = "88", ["alpine:bad2"] = {}, ["alpine:"] = 88,
  ["alpine:extra:key"] = 88, ["alpine:a"] = math.huge, ["alpine:b"] = 0/0,
  ["alpine:c"] = 1e20, ["alpine:d"] = 42.1, ["fake:alpine:old"] = 88, [42] = 88,
} }
local old = Tour.snapshot(legacy)
assert(old.count == 2 and old.collected == 0)
assert(old.cards[2].stops[2].best == 31 and old.cards[2].stops[2].done)
assert(old.cards[3].stops[1].best == 0 and old.cards[3].stops[3].best == 4)
assert(old.cards[4].stops[1].best == 39 and old.cards[4].stops[2].best == 5)
assert(Tour.snapshot({ settings = 1, career = false, scores = "bad" }).count == 0)
assert(Tour.snapshot({ career = { badges = "bad", points = {} } }).cards[2].need == 40)
assert(Tour.snapshot({ career = { badges = { ch_walk = 1, ch_zones = "yes", ch_gongs = {} } } }).count == 0)

-- Walk a simulated profile through all twelve stops. Use a stop from
-- the previous view for navigation, including the last-to-first wrap.
app.career.points, app.settings.career_locks = 0, false
local prior = fresh.cards[4].stops[3]
for n = 0, 11 do
  local before = U.serialize(app)
  local s = Tour.snapshot(app)
  local stop = s.cards[math.floor(n / 3) + 1].stops[n % 3 + 1]
  assert(s.count == n and s.collected == math.floor(n / 3))
  assert(stop.open and stop.need == 0 and s.cards[stop.card].open and s.cards[stop.card].need == 0)
  assert(s.next == stop and Tour.next_stop(s, prior) == stop)
  assert(U.serialize(app) == before, "reading progress changed the profile")
  if n == 2 then
    app.settings.career_locks = true
    local limited = Tour.snapshot(app)
    assert(limited.next.index == 3 and Tour.next_stop(limited, stop) == nil)
    app.settings.career_locks = false
  end
  if stop.challenge then
    app.career.badges["ch_" .. stop.challenge.id] = true
  else
    local key = (stop.mode == "prs" and "prs:" or "") .. s.cards[stop.card].venue.id .. ":custom9"
    app.scores[key] = stop.threshold - 1
    assert(Tour.snapshot(app).count == n)
    app.scores[key] = stop.threshold
  end
  if n == 2 then
    app.settings.career_locks = true
    assert(Tour.snapshot(app).next == nil, "no unfinished stops currently open")
    app.settings.career_locks = false
  end
  prior = stop
end
app.settings.career_locks = true
app.scores["desert:second"] = 52
local before = U.serialize(app)
local full = Tour.snapshot(app)
assert(full.count == 12 and full.collected == 4 and not full.next and not Tour.next_stop(full, prior))
assert(full.cards[4].count == 3 and not full.cards[4].open and full.cards[4].stops[1].best == 52)
assert(fresh.count == 0 and fresh.next.done == false and U.serialize(app) == before)
print("Tour model checks passed")
