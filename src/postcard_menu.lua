-- Two levels: the four postcards and a three-stop itinerary for each.
-- Refresh records on return from an event. A stamp always comes from a real result.
local A = require("src.audio")
local D = require("src.data")
local Fonts = require("src.fonts")
local I = require("src.input")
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

function M.new(app, back)
  local data = Tour.snapshot(app)
  local index = back and back.card or focus(data)
  local names = {}
  for i, c in ipairs(data.cards) do names[i] = c.venue.name end
  local next_up = suggested(data.cards[index])
  local earned = back and not back.done and data.cards[index].stops[back.index].done
  if earned then A.play("medal",0.55); I.vibrate(0.35,0.1) end
  return setmetatable({
    screen = "postcards", app = app, data = data, names = names,
    page = back and "route" or "map", card = index, stamped = earned,
    stop = back and back.index or (next_up and next_up.index) or 1,
  }, M)
end

function M:update()
  local map = self.page == "map"
  local card = self.data.cards[self.card]
  local step = I.pressed("down") and 1 or (I.pressed("up") and -1)
  local turn = I.pressed("right") and 1 or (I.pressed("left") and -1)
  if I.pressed("b") then
    if map then self.app:back_menu() else self.page = "map" end
  elseif step or turn then
    self.stamped = false
    if map or turn then
      self.card = (self.card - 1 + (turn or step)) % #self.names + 1
      local next_up = suggested(self.data.cards[self.card])
      self.stop = next_up and next_up.index or 1
    else
      self.stop = (self.stop - 1 + step) % #card.stops + 1
    end
    A.play("click", 0.3)
  elseif I.pressed("a") or I.pressed("start") then
    if map then self.page, self.stamped = "route", false; return end
    local goal = card.stops[self.stop]
    if not goal.open then return A.play("beep",0.3) end
    local app, challenge = self.app, goal.challenge
    local entry = app:rifle_by_id(challenge and challenge.rifle or app.settings.rifle)
    if not app:unlocked(entry) then entry = D.rifle_by_id("308") end
    local back = { card=self.card, index=self.stop, done=goal.done }
    app:start_range(goal.mode, entry, card.venue, {challenge=challenge, postcard=back})
  elseif map and I.pressed("x") and card.count == #card.stops then
    local app, id = self.app, card.venue.id
    app.settings.postcard = app.settings.postcard == id and "" or id
    app:save()
    A.play("click", 0.4)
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
  UI.banner(card.venue.id, "Postcards", "OPEN RANGE    /    CLUBHOUSE")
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
    notice(app, pinned and "This landscape appears on the title screen." or "Use this landscape on the title screen.")
    hint = pinned and "{x} Reset title" or "{x} Set title"
  elseif stop.open then
    text(Fonts.menu, UI.gold, "Next goal    " .. stop.name .. "    /    " .. stop.goal, 27, 370)
    notice(app, "Collect all three stamps to unlock this landscape for the title screen.")
  else
    text(Fonts.menu, UI.gold, stop.name .. " needs " .. remaining(stop.need), 27, 370)
    notice(app, "Earn career points in Campaign, Competition or Challenges.")
  end
  UI.footer("{a} View goals", app.campaign_visit and "{b} Campaign" or "{b} Back", hint)
end

local formats = { challenge = "Challenge", match = "Quick Match", prs = "PRS course" }
function M:draw_route(card)
  local venue = card.venue
  UI.banner(venue.id, venue.name, "POSTCARDS    /    " .. card.count .. " OF 3 STAMPS")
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
  local path = stop.challenge and "Challenges  /  Skill Challenges" or
    "Competition  /  " .. formats[stop.mode]
  text(Fonts.menu, UI.mint, path, 27, 372)
  local hint = stop.done and "Stamp collected" or (stop.open and "Complete this goal to earn a stamp."
    or remaining(stop.need) .. " to unlock")
  if self.stamped then
    hint = card.count == 3 and "New stamp! Postcard complete. Pin it from the collection."
       or "New stamp! " .. card.count .. " of 3 collected."
  end
  notice(self.app, hint)
  UI.footer(stop.open and (stop.done and "{a} Replay" or "{a} Play goal") or "{move} Browse",
    "{b} Postcards", stop.open and "{move} Browse" or nil)
end

function M:draw()
  G.setColor(UI.bg)
  G.rectangle("fill", 0, 144, 640, 336)
  local card = self.data.cards[self.card]
  if self.page == "map" then self:draw_map(card) else self:draw_route(card) end
end

return M
