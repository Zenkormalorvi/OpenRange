-- Run with texlua tests/season_book.lua or luajit tests/season_book.lua.
local Book = require("src.season_book")
local Season = require("src.season")
local U = require("src.util")

local function season(n, scores, rival_scores)
  local s = Season.new("removed", 1765694166 + n, n)
  for k, score in ipairs(scores) do
    assert(Season.add(s, k, score, rival_scores or { 17, 16, 14, 13, 12 }))
  end
  return s
end
local function roundtrip(data)
  return assert(U.deserialize(U.serialize(data)))
end

-- An older profile may still have the last season, or only title and
-- start counts. Never infer finishes from starts or replay old payouts.
local career = { points = 450, seasons = 7, titles = 2, badges = { champion = true }, shop = { cash = 350 } }
assert(#Book.rows(career) == 0)
Book.archive(career)
assert(career.season_book == nil)
career.season = season(7, { 15, 15, 15, 15, 15, 15 })
career = roundtrip(career)
local before = U.serialize(career)
local rows = Book.rows(career)
local third = rows[1]
assert(#rows == 1 and third.n == 7 and third.seed == career.season.seed)
assert(third.place == 3 and third.points == 30 and third.wins == 0)
assert(third.champion == "voss" and third.rival == "calloway" and third.gap == -12)
assert(U.serialize(career) == before, "browsing a legacy finish altered the profile")
Book.archive(career)
local archived = U.serialize(career)
Book.archive(career)
assert(U.serialize(career) == archived and #Book.rows(career) == 1, "duplicate final")

-- Partial, abandoned and malformed active seasons leave the book alone.
career.season = season(8, { 18, 17 })
Book.archive(career)
assert(#Book.rows(career) == 1 and career.season_book[1].n == 7)
career.season = nil
assert(#Book.rows(career) == 1)
career.season = season(9, { 18, 18, 18, 18, 18, 18 })
career.season.results[2].r[4] = false
assert(#Book.rows(career) == 1)

-- Shared event places still count as wins. A dead heat favors the player.
career.season = season(10, { 17, 17, 17, 17, 17, 17 })
local tie = Book.rows(career)[1]
assert(tie.place == 1 and tie.points == 60 and tie.wins == 6)
assert(tie.champion == "you" and tie.rival == "voss" and tie.gap == 0)
Book.archive(career)

-- Equal championship points and wins, but the rival wins on total score.
career.season = season(11, { 18, 18, 18, 12, 12, 12 }, { 17, 11, 10, 9, 8 })
local second = Book.rows(career)[1]
assert(second.place == 2 and second.points == 51 and second.wins == 3)
assert(second.champion == "voss" and second.rival == "voss" and second.gap == 0)
Book.archive(career)
career.season = season(12, { 18, 18, 18, 18, 18, 18 })
local win = Book.rows(career)[1]
assert(win.place == 1 and win.gap == 18 and win.rival == "voss")

-- Both number and seed identify a finish, even for seasons started in
-- the same second. The current scorecard takes priority over a saved row.
local other = roundtrip(win)
other.seed = win.seed + 1
local same = roundtrip(win)
same.n = win.n + 1
assert(#Book.sanitize({ win, win, other, same }) == 3)
local stale = roundtrip(third)
stale.n, stale.seed = win.n, win.seed
local merged = Book.rows({ season = career.season, season_book = { stale, other } })
assert(#merged == 2 and merged[1].place == 1 and merged[2].seed == other.seed)

-- Skip torn and malformed entries. Retain the order of the valid rows
-- and discard fields that do not belong to the summary.
assert(not Book.sanitize(nil) and not Book.sanitize("bad") and not Book.sanitize({}))
for key, invalid in pairs({ n = -1, seed = 1/0, points = 61, wins = 7, place = 0,
  champion = "unknown", rival = "you", gap = -1 }) do
  local bad = roundtrip(win)
  bad[key] = invalid
  assert(not Book.sanitize({ bad }), key)
end
other.extra = "untrusted"
local clean = Book.sanitize({ [1] = false, [2] = other, [3] = other, [7] = second,
  [1000000000] = tie, [0] = win, junk = third, [3.5] = third })
assert(#clean == 3 and clean[1].extra == nil and clean[2].n == 11 and clean[3].n == 10)
assert(other.extra == "untrusted")
assert(#Book.sanitize({ win, other, same, second, tie, third }) == 5)

for n = 13, 19 do
  Book.archive(career)
  career.season = season(n, { 15, 15, 15, 15, 15, 15 })
  career = roundtrip(career)
  career.season_book = Book.sanitize(career.season_book)
end
before = U.serialize(career)
rows = Book.rows(career)
assert(#rows == 5 and #career.season_book == 5)
for i, row in ipairs(rows) do assert(row.n == 20 - i) end
rows[1].place, rows[2].n = 5, 100
assert(U.serialize(career) == before, "a returned row wrote through to the save")
assert(career.points == 450 and career.titles == 2 and career.badges.champion and career.shop.cash == 350)

-- Run the real load, replacement and award hooks with a memory-backed save.
local files = { ["openrange.sav"] = U.serialize({ career = {
  season = season(1, { 15, 15, 15, 15, 15, 15 }), seasons = 1, points = 150,
} }) }
love = { graphics = {}, filesystem = {
  getInfo = function(path) return files[path] and {} end,
  read = function(path) return files[path] end,
  write = function(path, raw) files[path] = raw; return true end,
} }
local function load()
  local app = dofile("main.lua")
  app:load_save()
  return app
end
local app = load()
assert(app.career.season_book == nil and Book.rows(app.career)[1].place == 3)
for n, score in ipairs({18, 18, 16, 15, 13}) do
  app:new_season("removed")
  app = load()
  assert(#app.career.season_book == n and app.career.season_book[1].n == n)
  local s, pts = app.career.season, app:points()
  local result
  for k = 1, 6 do result = app:record_season(s, k, score, {17, 16, 14, 12, 11}) end
  local expected = ({40, 30, 15, 8, 0})[n]
  assert(result.over and app:points() == pts + expected)
  assert(not app:record_season(s, 6, 18, {17, 16, 14, 12, 11}))
  app = load()
  assert(app:points() == pts + expected and app.career.titles == math.min(n, 2))
  assert(Book.rows(app.career)[1].place == result.final and app.career.badges.champion)
end
print("Season book checks passed")
