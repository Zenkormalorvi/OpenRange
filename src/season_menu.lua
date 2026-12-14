-- The Season screen shares one set of actions across all its pages.
local A = require("src.audio")
local D = require("src.data")
local Fonts = require("src.fonts")
local I = require("src.input")
local Season = require("src.season")
local UI = require("src.guide")
local G = love.graphics
local M = {}

local preview = { "Schedule", "Rivals" }
local opening = { "Schedule", "Standings" }
local active = { "Schedule", "Standings", "Last event" }
local overview = #Season.EVENTS .. " EVENTS    /    " .. #Season.RIVALS .. " RIVALS"
local points = "Points by place    " .. table.concat(Season.POINTS, " / ")

local function pages(s)
  if not s then return preview end
  return #s.results == 0 and opening or active
end

function M.update(self)
  local turn = I.pressed("right") and 1 or (I.pressed("left") and -1)
  if turn then
    local count = #pages(self.app.career.season)
    self.season_tab = ((self.season_tab or 1) - 1 + turn) % count + 1
    self.drop_confirm = nil
    A.play("click", 0.3)
    return true
  end
  -- The second press returns to the empty schedule in the same menu.
  if self.drop_confirm and I.pressed("x") then self.season_tab = 1 end
end

local function stripe(i, y, h, highlight)
  if highlight or i % 2 == 1 then
    G.setColor(highlight and UI.gold or UI.panel)
    G.rectangle("fill", 16, y, 608, h, 4, 4)
  end
end

local function schedule(cache, next_k, rifle)
  for i, ev in ipairs(Season.EVENTS) do
    local y = 188 + (i - 1) * 28
    local next_up = i == next_k
    local place = cache and cache.places[i]
    stripe(i, y, 28, next_up)
    G.setFont(Fonts.menu)
    G.setColor(next_up and UI.dark or UI.muted)
    G.print(string.format("%02d", i), 27, y + 4)
    G.setColor(next_up and UI.dark or UI.ink)
    G.print(ev.name, 65, y + 4)
    G.print(D.venue_by_id(ev.venue).name, 216, y + 4)
    G.setColor(next_up and UI.dark or UI.muted)
    G.print(Season.format(ev), 355, y + 4)
    if next_up or place then
      G.setColor(next_up and UI.dark or (place == 1 and UI.mint or UI.ink))
      G.printf(next_up and "NEXT" or Season.ordinal(place), 548, y + 4, 63, "right")
    end
  end
  G.setColor(UI.line)
  G.rectangle("fill", 20, 361, 600, 1)
  if not cache then
    G.setColor(UI.ink)
    G.print("Pick one rifle for the season. All venues are open.", 26, 365)
    G.setFont(Fonts.medium)
    G.setColor(UI.muted)
    G.print("Rivals share your rifle, targets, weather, wobble and plate help.", 26, 387)
    G.setColor(UI.mint)
    G.print(points, 26, 405)
    return
  end

  if next_k then
    local ev = Season.EVENTS[next_k]
    G.setColor(UI.ink)
    G.print(ev.prs and "Three PRS stages off the props. Each hit scores one point." or ev.info, 26, 370)
  else
    G.setColor(UI.gold)
    G.print(cache.place == 1 and "You are the champion." or string.format("%s takes the season. You finished %s.",
      cache.standings[1].name, Season.ordinal(cache.place)), 26, 370)
  end
  G.setColor(rifle and UI.muted or UI.danger)
  G.print(rifle and rifle.name or "Saved rifle unavailable. Pick another.", 26, 396)
end

local function rivals()
  for i, rival in ipairs(Season.RIVALS) do
    local y = 190 + (i - 1) * 46
    stripe(i, y, 46)
    G.setColor(UI.line)
    G.rectangle("fill", 27, y + 6, 34, 34, 5, 5)
    G.setFont(Fonts.menu)
    G.setColor(UI.gold)
    local initials = rival.name:sub(1, 1) .. (rival.name:match(" (%S)") or "")
    G.printf(initials, 27, y + 13, 34, "center")
    G.setColor(UI.ink)
    G.print(rival.name, 76, y + 3)
    G.setFont(Fonts.medium)
    G.setColor(UI.muted)
    G.print(rival.note, 76, y + 24)
  end
end

-- Championship standings and individual results share the same columns.
-- Scores in an event can tie for a place. Overall rank uses the sorted table.
local function leaderboard(cache, last)
  local rows = last and cache.last or cache.standings
  local event = last and Season.EVENTS[cache.n]
  G.setColor(UI.muted)
  G.setFont(Fonts.medium)
  G.print("POS", 27, 188)
  G.print(last and event.name or (cache.n == #Season.EVENTS and "FINAL STANDINGS" or "STANDINGS"), 84, 188)
  G.printf(last and "RESULT" or "POINTS", 382, 188, 105, "right")
  G.printf(last and "SEASON PTS" or "WINS", 492, 188, 116, "right")
  G.setFont(Fonts.menu)
  local place
  for i, row in ipairs(rows) do
    local y = 209 + (i - 1) * 27
    if not last or i == 1 or rows[i - 1].v ~= row.v then place = i end
    stripe(i, y, 27, row.you)
    G.setColor(row.you and UI.dark or UI.muted)
    G.print(cache.n == 0 and "--" or Season.ordinal(place), 27, y + 4)
    G.setColor(row.you and UI.dark or UI.ink)
    G.print(row.name, 84, y + 4)
    G.printf(last and row.text or tostring(row.pts), 382, y + 4, 105, "right")
    G.printf(tostring(last and Season.POINTS[place] or row.wins), 492, y + 4, 116, "right")
    local value = last and row.v or row.pts
    local best = last and rows[1].v or rows[1].pts
    if best > 0 then
      G.setColor(UI.line)
      G.rectangle("fill", 251, y + 11, 134, 6)
      G.setColor(row.you and UI.dark or UI.mint)
      G.rectangle("fill", 251, y + 11, math.floor(134 * value / best), 6)
    end
  end
  G.setColor(UI.mint)
  G.print(last and (D.venue_by_id(event.venue).name .. "    " .. Season.format(event))
    or cache.rival or "No results yet. Your season is saved between events.", 26, 377)
  G.setColor(UI.muted)
  G.print(cache.progress or points, 26, 400)
end

function M.draw(self)
  local app = self.app
  local s = app.career.season
  local tabs = pages(s)
  local tab = self.season_tab or 1
  local cache = s and self:season_tables(s)
  local rifle = s and Season.rifle(app, s)
  local next_k = s and Season.next_event(s)
  local titles = app.career.titles or 0
  local k = tab == 3 and cache.n or next_k or (s and #Season.EVENTS or 1)
  local kicker = overview
  if tab == 3 then kicker = "EVENT " .. k .. " OF " .. #Season.EVENTS
  elseif next_k then kicker = "NEXT    /    EVENT " .. next_k .. " OF " .. #Season.EVENTS
  elseif s then kicker = "SEASON COMPLETE"
  end
  if titles > 0 then kicker = kicker .. "    /    " .. titles .. (titles == 1 and " TITLE" or " TITLES") end
  UI.banner(Season.EVENTS[k].venue, s and ("Season " .. s.n) or "Season", kicker)
  UI.tabs(tabs, tab)
  if tab == 1 then schedule(cache, next_k, rifle)
  elseif not s then rivals()
  else leaderboard(cache, tab == 3) end

  if self.drop_confirm then
    UI.footer("{x} Abandon this season", "{move} Cancel", "{b} Back")
  elseif s and not next_k then
    UI.footer("{a} New season", "{b} Back")
  else
    UI.footer(rifle and ("{a} Start event " .. next_k) or "{a} Pick a rifle", "{b} Back", s and "{x} Abandon" or nil)
  end
end

return M
