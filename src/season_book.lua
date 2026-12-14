-- Keep five final standings summaries. While a finished season still has
-- its full scorecard, show it directly and leave the profile untouched.
local Season = require("src.season")
local Book = {}
local LIMIT = 5
local events, places = #Season.EVENTS, #Season.POINTS
local low, high = events * Season.POINTS[places], events * Season.POINTS[1]
local rivals = {}
for _, rival in ipairs(Season.RIVALS) do rivals[rival.id] = true end

local function summary(season)
  local s = Season.sanitize(season)
  if not s or not Season.over(s) then return end
  local rows = Season.standings(s)
  for place, player in ipairs(rows) do
    if player.you then
      -- Follow the same competitor as the final standings page.
      local other = rows[place == 1 and 2 or place - 1]
      return {
        n = s.n, seed = s.seed, place = place, points = player.pts, wins = player.wins,
        champion = place == 1 and "you" or Season.RIVALS[rows[1].i].id,
        rival = Season.RIVALS[other.i].id, gap = player.pts - other.pts,
      }
    end
  end
end

local function whole(n, min, max)
  return type(n) == "number" and n >= min and n <= max and n == math.floor(n)
end

-- Treat an invalid history entry independently of the active season.
-- Copy just the summary fields so a returned row cannot edit the save.
local function clean(row)
  if type(row) ~= "table" or not whole(row.n, 1, 100000) or not whole(row.seed, 0, 2147483646)
    or not whole(row.place, 1, places) or not whole(row.points, low, high)
    or not whole(row.wins, 0, events) or not whole(row.gap, row.points - high, row.points - low)
    or not rivals[row.rival] then return end
  if row.place == 1 then
    if row.champion ~= "you" or row.gap < 0 then return end
  elseif not rivals[row.champion] or row.gap > 0 or (row.place == 2) ~= (row.rival == row.champion) then
    return
  end
  return {
    n = row.n, seed = row.seed, place = row.place, points = row.points, wins = row.wins,
    champion = row.champion, rival = row.rival, gap = row.gap,
  }
end

local function history(value, current)
  local rows = { current }
  if type(value) ~= "table" then return rows end
  -- Save order is newest first. Skip holes without relying on #value or
  -- walking up to a potentially damaged, very large numeric key.
  local keys = {}
  for k in pairs(value) do
    if type(k) == "number" and k >= 1 and k < math.huge and k == math.floor(k) then keys[#keys + 1] = k end
  end
  table.sort(keys)
  for _, k in ipairs(keys) do
    local row = clean(value[k])
    if row then
      for _, newer in ipairs(rows) do
        if newer.n == row.n and newer.seed == row.seed then row = nil; break end
      end
      if row then rows[#rows + 1] = row end
      if #rows == LIMIT then break end
    end
  end
  return rows
end

function Book.sanitize(value)
  local rows = history(value)
  if #rows > 0 then return rows end
end

function Book.rows(career)
  return history(career.season_book, summary(career.season))
end

-- Called only when a new season replaces the previous one. Its existing
-- save also persists the book. No awards are issued from history.
function Book.archive(career)
  local rows = Book.rows(career)
  career.season_book = #rows > 0 and rows or nil
end

return Book
