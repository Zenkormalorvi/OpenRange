-- Two levels: the four postcards and a three-stop itinerary for each.
-- Only snapshot on entry. Browsing never changes a score or loads a venue.
local A = require("src.audio")
local Fonts = require("src.fonts")
local I = require("src.input")
local Play = require("src.tour_play")
local Tour = require("src.tour")
local UI = require("src.guide")
local G = love.graphics
local M = {}
M.__index = M

local function focus(snapshot)
  if snapshot.next then return snapshot.next.card end
  for i, card in ipairs(snapshot.cards) do
    if card.count < #card.stops then return i end
  end
  return 1
end

local function suggested(card)
  for _, stop in ipairs(card.stops) do
    if not stop.done and stop.open then return stop end
  end
  for _, stop in ipairs(card.stops) do
    if not stop.done then return stop end
  end
end

function M.new(app, card, stop, selected)
  local data = Tour.snapshot(app)
  local index = card or selected or focus(data)
  local names = {}
  for i, c in ipairs(data.cards) do names[i] = c.venue.name end
  local next_up = suggested(data.cards[index])
  return setmetatable({
    screen = "tour", app = app, data = data, names = names,
    page = card and "route" or "map", card = index,
    stop = stop or (next_up and next_up.index) or 1,
  }, M)
end

function M:update()
  local map = self.page == "map"
  local card = self.data.cards[self.card]
  local step = I.pressed("down") and 1 or (I.pressed("up") and -1)
  local turn = I.pressed("right") and 1 or (I.pressed("left") and -1)
  if I.pressed("b") then
    if map then self.app:go_title() else self.page = "map" end
  elseif step or turn then
    if map or turn then
      self.card = (self.card - 1 + (turn or step)) % #self.names + 1
      local next_up = suggested(self.data.cards[self.card])
      self.stop = next_up and next_up.index or 1
    else
      self.stop = (self.stop - 1 + step) % #card.stops + 1
    end
    A.play("click", 0.3)
  elseif I.pressed("a") or I.pressed("start") then
    if map then
      self.page = "route"
    elseif not Play.start(self.app, self.card, self.stop) then
      A.play("beep", 0.3)
    end
  elseif map and I.pressed("x") and card.count == #card.stops then
    Play.pin(self.app, card)
  elseif I.pressed("y") then
    if map and card.count == #card.stops then return end
    local stop = map and suggested(card) or card.stops[self.stop]
    if not stop.open then Play.start(self.app, self.card)
    elseif map then Play.start(self.app, self.card, stop.index) end
  end
end

local function text(font, ink, s, x, y, right)
  G.setColor(ink)
  G.setFont(font)
  if right then G.printf(s, x, y, right - x, "right") else G.print(s, x, y) end
end

-- Draw filled stamps with a check so completion does not depend on color.
local function stamp(x, y, done, active)
  local ink = active and UI.dark or (done and UI.mint or UI.line)
  G.setColor(ink)
  G.circle("fill", x, y, 9)
  G.setColor(active and UI.gold or (done and UI.dark or UI.bg))
  if done then
    G.setLineWidth(2)
    G.line(x-4, y, x-1, y+3, x+5, y-3)
    G.setLineWidth(1)
  else
    G.circle("fill", x, y, 6)
  end
end

local function notice(app, msg)
  if app.storage_error then
    text(Fonts.medium, UI.danger, app.storage_notice or "Progress not saved.", 27, 399)
  else
    text(Fonts.medium, UI.muted, msg, 27, 399)
  end
end

local function remaining(n)
  return n .. " more " .. (n == 1 and "point" or "points")
end

function M:draw_map(card)
  local data, app = self.data, self.app
  UI.banner(card.venue.id, data.collected == #data.cards and "Tour complete" or "Tour map", "OPEN RANGE    /    CAREER")
  text(Fonts.menu, UI.mint, data.count .. " / 12 stamps", 27, 155)
  text(Fonts.menu, UI.ink, data.collected .. " / 4 postcards", 248, 155)
  text(Fonts.menu, UI.gold, app:points() .. " pts", 437, 155, 611)

  for i, row in ipairs(data.cards) do
    local on = i == self.card
    local y = 185 + (i - 1) * 44
    local won = row.count == #row.stops
    G.setColor(on and UI.gold or UI.panel)
    G.rectangle("fill", 20, y, 600, 40, 5)
    text(Fonts.medium, on and UI.dark or UI.muted, "0" .. i, 33, y + 12)
    text(Fonts.big, on and UI.dark or UI.ink, row.venue.name, 72, y + 7)
    for j, stop in ipairs(row.stops) do stamp(259 + 30 * j, y + 20, stop.done, on) end
    local label = won and (app.settings.postcard == row.venue.id and "On title" or "Collected")
      or (row.open and (row.count .. " / 3 stamps") or remaining(row.need))
    text(Fonts.menu, on and UI.dark or (won and UI.mint or UI.muted), label, 373, y + 10, 605)
  end

  local stop = suggested(card)
  local hint
  if not stop then
    local pinned = app.settings.postcard == card.venue.id
    text(Fonts.menu, UI.mint, card.venue.name .. " postcard collected", 27, 370)
    notice(app, pinned and "This landscape appears on the title screen." or "Use this landscape on the title screen or open the route to replay.")
    hint = pinned and "{x} Reset title" or "{x} Set title"
  elseif stop.open then
    text(Fonts.menu, UI.gold, "Next stop    " .. stop.name .. "    /    " .. stop.goal, 27, 370)
    notice(app, "Collect all three stamps to unlock this landscape for the title screen.")
    hint = "{y} Continue"
  else
    text(Fonts.menu, UI.gold, stop.name .. " needs " .. remaining(stop.need), 27, 370)
    notice(app, "Preview any route or earn career points in a Prairie Flats match.")
    hint = "{y} Earn points"
  end
  UI.footer("{a} View stops", app.campaign_visit and "{b} Campaign" or "{b} Title", hint)
end

local formats = { challenge = "Challenge", match = "Match", prs = "PRS course" }
function M:draw_route(card)
  local venue = card.venue
  UI.banner(venue.id, venue.name, "TOUR    /    " .. card.count .. " OF 3 STAMPS")
  UI.tabs(self.names, self.card)
  for i, stop in ipairs(card.stops) do
    local on = self.stop == i
    local y = 193 + (i - 1) * 48
    G.setColor(on and UI.gold or UI.panel)
    G.rectangle("fill", 20, y, 600, 44, 5)
    stamp(43, y + 22, stop.done, on)
    text(Fonts.menu, on and UI.dark or UI.ink, stop.name, 67, y + 12)
    text(Fonts.medium, on and UI.dark or UI.muted, formats[stop.mode], 277, y + 14)
    local state = stop.done and "Stamped" or (stop.open and stop.goal or "Locked")
    text(Fonts.menu, on and UI.dark or (stop.done and UI.mint or UI.ink), state, 374, y + 12, 604)
  end
  local stop = card.stops[self.stop]
  local goal = "Goal    " .. stop.goal
  if stop.challenge then
    goal = goal .. "     /     " .. stop.challenge.time .. " sec"
  else
    goal = goal .. "     /     Best " .. (stop.best or "--")
  end
  text(Fonts.menu, UI.ink, goal, 27, 345)
  if stop.open then
    local detail
    if stop.challenge then
      detail = stop.done and "Badge earned. Replays keep your stamp."
        or "First clear    +" .. stop.challenge.reward .. " career points and a badge"
    else
      detail = "Reach the goal in one event to earn a stamp."
    end
    text(Fonts.menu, UI.mint, detail, 27, 372)
    notice(self.app, "Up/down selects a stop. Left/right changes the venue.")
    UI.footer(stop.done and "{a} Replay" or "{a} Start", "{b} Tour map")
  else
    text(Fonts.menu, UI.danger, "Locked    /    " .. remaining(stop.need) .. " to play", 27, 372)
    notice(self.app, "Earn points in a Prairie Flats match. Completed stamps stay yours.")
    UI.footer("{y} Earn points", "{b} Tour map")
  end
end

function M:draw()
  G.setColor(UI.bg)
  G.rectangle("fill", 0, 144, 640, 336)
  local card = self.data.cards[self.card]
  if self.page == "map" then self:draw_map(card) else self:draw_route(card) end
end

return M
