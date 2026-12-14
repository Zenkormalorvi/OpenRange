-- Challenge picker. Keep the current event in view when a result returns
-- to the list. The last two entries open Records and the Tour map.
local D = require("src.data")
local Fonts = require("src.fonts")
local UI = require("src.guide")
local Tour = require("src.tour")
local G = love.graphics
local M = {}

local VISIBLE, ROW = 8, 29
local X, W = 308, 312
local RECORDS = "Records and badges"

local function completed(app, ch)
  return app.career.badges["ch_" .. ch.id] == true
end

local function locked(app, ch)
  return not app:unlocked(D.venue_by_id(ch.venue)) or not app:unlocked(D.rifle_by_id(ch.rifle))
end

local function draw_list(app, sel)
  local total = #D.challenges + 2
  local first = math.max(1, math.min(sel - 3, total - VISIBLE + 1))
  G.setFont(Fonts.medium)
  G.setColor(UI.muted)
  G.print("EVENT LIST", 28, 156)
  G.printf(sel .. " / " .. total, 20, 156, 251, "right")
  for i = first, math.min(total, first + VISIBLE - 1) do
    local ch = D.challenges[i]
    local y = 181 + (i - first) * ROW
    local on = i == sel
    local closed = ch and locked(app, ch)
    local done = ch and completed(app, ch)
    if on then
      G.setColor(UI.gold)
      G.rectangle("fill", 20, y, 259, ROW - 1, 4)
    end
    G.setColor(on and UI.dark or (closed and UI.muted or UI.ink))
    G.setFont(Fonts.menu)
    G.print(ch and ch.name or (i == total and "Tour map" or RECORDS), 28, y + 4)
    if closed or done then
      G.setFont(Fonts.medium)
      G.setColor(on and UI.dark or (closed and UI.muted or UI.mint))
      G.printf(closed and "LOCKED" or "DONE", 195, y + 6, 76, "right")
    end
  end
  G.setColor(UI.line)
  G.rectangle("fill", 293, 158, 1, 254)
end

local function stat(y, label, value, color)
  G.setFont(Fonts.menu)
  G.setColor(UI.muted)
  G.print(label, X, y)
  G.setColor(color or UI.ink)
  G.printf(value, X, y, W, "right")
end

local function draw_progress(app)
  local earned = 0
  for _, ch in ipairs(D.challenges) do
    if completed(app, ch) then earned = earned + 1 end
  end
  stat(369, "Challenge badges", earned .. " / " .. #D.challenges, UI.mint)
  for i = 1, #D.challenges do
    local left = math.floor(W * (i - 1) / #D.challenges)
    local right = math.floor(W * i / #D.challenges)
    G.setColor(i <= earned and UI.mint or UI.line)
    G.rectangle("fill", X + left, 399, right - left - 3, 8)
  end
end

local function draw_event(app, ch, venue)
  local preset = D.rifle_by_id(ch.rifle)
  local done = completed(app, ch)
  G.setFont(Fonts.menu)
  G.setColor(UI.ink)
  G.printf(ch.info, X, 190, W, "left")
  stat(260, "Goal", ch.goal.hits == 1 and "1 hit" or D.goal_text(ch.goal))
  stat(285, "Stage", #ch.seq .. (#ch.seq == 1 and " round" or " rounds") .. " / " .. ch.time .. " s")
  stat(310, "Rifle", preset.name)
  stat(335, done and "Earned" or "First clear", "Badge + " .. ch.reward .. " pts", done and UI.mint or UI.gold)
  if locked(app, ch) then
    local needs = not app:unlocked(venue) and venue.name or ""
    if not app:unlocked(preset) then needs = needs == "" and preset.name or needs .. " + " .. preset.name end
    local left = math.max(venue.unlock or 0, preset.unlock or 0) - app:points()
    stat(369, "Locked", left .. " more career " .. (left == 1 and "point" or "points"), UI.danger)
    G.setFont(Fonts.medium)
    G.setColor(UI.ink)
    G.print("Needs " .. needs, X, 394)
    UI.footer("{move} Browse", "{b} Back")
  else
    draw_progress(app)
    UI.footer(done and "{a} Replay" or "{a} Play", "{b} Back", "{move} Browse")
  end
end

function M.draw(self)
  local app, ch = self.app, D.challenges[self.sel]
  local tour = self.sel == #D.challenges + 2
  local venue = D.venue_by_id(ch and ch.venue or app.settings.venue)
  UI.banner(venue.id, "Challenges", ch and venue.name or "Career")
  draw_list(app, self.sel)
  G.setFont(Fonts.title)
  G.setColor(UI.gold)
  G.print(ch and ch.name or (tour and "Tour map" or RECORDS), X, 153)
  if ch then return draw_event(app, ch, venue) end
  if tour then
    self.tour = self.tour or Tour.snapshot(app)
    G.setFont(Fonts.menu)
    G.setColor(UI.ink)
    G.printf("Collect three stamps at each venue to earn a postcard for the title screen.", X, 190, W, "left")
    stat(277, "Stamps", self.tour.count .. " / 12", UI.mint)
    stat(306, "Postcards", self.tour.collected .. " / 4", UI.mint)
    stat(335, "Career points", tostring(app:points()))
    UI.footer("{a} Open", "{b} Back")
    return
  end

  G.setFont(Fonts.menu)
  G.setColor(UI.ink)
  G.printf("Review your best results, streaks and earned badges.", X, 190, W, "left")
  stat(260, "Rank", D.rank_for(app:points()))
  stat(285, "Career points", tostring(app:points()))
  stat(310, "Best streak", tostring(app.career.records.streak_best or 0))
  stat(335, "Daily streak", tostring(app.career.daily.streak or 0))
  draw_progress(app)
  UI.footer("{a} Open", "{b} Back", "{move} Browse")
end

return M
