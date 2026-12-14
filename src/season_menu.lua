-- The Season screen shares one set of actions across all its pages.
local A = require("src.audio")
local D = require("src.data")
local Fonts = require("src.fonts")
local I = require("src.input")
local Season = require("src.season")
local Book = require("src.season_book")
local Cards = require("src.season_cards")
local Story = require("src.season_story")
local text = Cards.text
local UI = require("src.guide")
local G = love.graphics
local M = {}

local preview = { "Schedule", "Rivals" }
local opening = { "Schedule", "Standings" }
local active = { "Schedule", "Standings", "Last event", "Rivals" }
local with_records = {}
for _, list in ipairs({preview, opening, active}) do
  local copy = {}
  for i, name in ipairs(list) do copy[i] = name end
  copy[#copy+1] = "Records"
  with_records[list] = copy
end
local overview = #Season.EVENTS .. " EVENTS    /    " .. #Season.RIVALS .. " RIVALS"
local points = "Points by place    " .. table.concat(Season.POINTS, " / ")

local function pages(career)
  local s = career.season
  local list = not s and preview or (#s.results == 0 and opening or active)
  if career.season_book or (s and Season.over(s)) then return with_records[list] end
  return list
end

local function records(self)
  local c = self.app.career
  if not self.book or self.book_season ~= c.season then
    self.book, self.book_season = Book.rows(c), c.season
    self.book_index = 1
  end
  return self.book
end

local function story(self)
  local s = self.app.career.season
  local cache = self:season_tables(s)
  if not cache.story or cache.story.index ~= self.rival_index then
    cache.story = Story.snapshot(s, self.rival_index)
    self.rival_index = cache.story.index
  end
  return cache.story
end

function M.update(self)
  local turn = I.pressed("right") and 1 or (I.pressed("left") and -1)
  if turn then
    local count = #pages(self.app.career)
    self.season_tab = ((self.season_tab or 1) - 1 + turn) % count + 1
    self.drop_confirm = nil
    A.play("click", 0.3)
    return true
  end
  local step = I.pressed("down") and 1 or (I.pressed("up") and -1)
  if step then
    self.drop_confirm = nil
    local tab = pages(self.app.career)[self.season_tab or 1]
    if tab == "Rivals" and self.app.career.season then
      self.rival_index = (story(self).index - 1 + step) % #Season.RIVALS + 1
    elseif tab == "Records" then
      local rows = records(self)
      self.book_index = (self.book_index - 1 + step) % #rows + 1
    end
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
    Cards.portrait(rival, 24, y+3)
    G.setFont(Fonts.menu)
    G.setColor(UI.gold)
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

local form_colors = { W = UI.mint, L = UI.danger, T = UI.gold }
local function head_to_head(t)
  for i, rival in ipairs(Season.RIVALS) do
    local y = 190 + (i-1)*46
    local active_row = i == t.index
    G.setColor(active_row and UI.gold or UI.panel)
    G.rectangle("fill", 18, y, 209, 44, 4)
    Cards.portrait(rival, 21, y+2)
    text(Fonts.menu, active_row and UI.dark or UI.ink, rival.name, 71, y+12)
  end
  text(Fonts.big, UI.gold, t.rival.name, 247, 190)
  text(Fonts.medium, UI.muted, "Up/down to select", 0, 196, 617)
  text(Fonts.menu, UI.ink, Cards.standing(t.them, t.rank), 247, 221)
  text(Fonts.menu, UI.mint, "You    " .. Cards.standing(t.you, t.place), 247, 245)
  for k = 1, #Season.EVENTS do
    local x = 247 + (k-1)*62
    local symbol = t.form[k]
    G.setColor(form_colors[symbol] or UI.panel)
    G.rectangle("fill", x, 279, 54, 34, 4)
    G.setColor(symbol and UI.dark or UI.muted)
    G.setFont(Fonts.menu)
    G.printf(symbol or tostring(k), x, 286, 54, "center")
  end
  text(Fonts.menu, UI.ink, string.format("Your record    %d W   %d L   %d T", t.wins, t.losses, t.ties), 247, 323)
  G.setColor(UI.line)
  G.rectangle("fill", 247, 355, 365, 1)
  Cards.quote(t, 247, 369, 365)
end

local names = { you = "You" }
for _, rival in ipairs(Season.RIVALS) do names[rival.id] = rival.name end

local function history(self)
  local rows = records(self)
  local selected = rows[self.book_index]
  text(Fonts.medium, UI.muted, "SEASON", 28, 191)
  text(Fonts.medium, UI.muted, "PLACE", 132, 191)
  text(Fonts.medium, UI.muted, "POINTS", 0, 191, 268)
  text(Fonts.medium, UI.muted, "WINS", 0, 191, 364)
  text(Fonts.medium, UI.muted, "CHAMPION", 415, 191)
  for i, row in ipairs(rows) do
    local y = 213 + (i-1)*31
    local on = row == selected
    local ink = on and UI.dark or UI.ink
    stripe(i, y, 31, on)
    text(Fonts.menu, ink, tostring(row.n), 28, y+6)
    text(Fonts.menu, not on and row.place == 1 and UI.mint or ink, Season.ordinal(row.place), 132, y+6)
    text(Fonts.menu, ink, tostring(row.points), 0, y+6, 268)
    text(Fonts.menu, ink, tostring(row.wins), 0, y+6, 364)
    text(Fonts.menu, ink, names[row.champion], 415, y+6)
  end
  text(Fonts.menu, UI.mint, Cards.gap(names[selected.rival], selected.gap), 26, 376)
  text(Fonts.medium, UI.muted, "Last five completed seasons. Up/down selects a finish.", 26, 401)
end

function M.draw(self)
  local app = self.app
  local s = app.career.season
  local tabs = pages(app.career)
  local tab = self.season_tab or 1
  local page = tabs[tab]
  local cache = s and self:season_tables(s)
  local rifle = s and Season.rifle(app, s)
  local next_k = s and Season.next_event(s)
  local titles = app.career.titles or 0
  local k = page == "Last event" and cache.n or next_k or (s and #Season.EVENTS or 1)
  local kicker = overview
  if page == "Records" then kicker = "SEASON    /    CAREER"
  elseif page == "Last event" then kicker = "EVENT " .. k .. " OF " .. #Season.EVENTS
  elseif next_k then kicker = "NEXT    /    EVENT " .. next_k .. " OF " .. #Season.EVENTS
  elseif s then kicker = "SEASON COMPLETE"
  end
  if titles > 0 then kicker = kicker .. "    /    " .. titles .. (titles == 1 and " TITLE" or " TITLES") end
  local title = page == "Records" and "Record book" or (s and ("Season " .. s.n) or "Season")
  UI.banner(Season.EVENTS[k].venue, title, kicker)
  if app.storage_error then
    G.setColor(UI.bg)
    G.rectangle("fill", 0, 106, 640, 38)
    text(Fonts.menu, UI.danger, app.storage_notice or "Progress not saved.", 24, 114)
  end
  UI.tabs(tabs, tab)
  if tab == 1 then schedule(cache, next_k, rifle)
  elseif page == "Records" then history(self)
  elseif not s then rivals()
  elseif page == "Rivals" then head_to_head(story(self))
  else leaderboard(cache, page == "Last event") end

  local back = self.previous_result and "{b} Results" or "{b} Back"
  if self.drop_confirm then
    UI.footer("{x} Abandon this season", "{move} Cancel", back)
  elseif s and not next_k then
    UI.footer("{a} New season", back)
  else
    UI.footer(rifle and ("{a} Start event " .. next_k) or "{a} Pick a rifle", back, s and "{x} Abandon" or nil)
  end
end

return M
