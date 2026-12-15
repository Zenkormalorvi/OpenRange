-- The timeline, portraits and large score labels share the menu palette.
local Cards = require("src.season_cards")
local F = require("src.fonts")
local UI = require("src.guide")
local G = love.graphics
local V = {}
local days = { "MON", "TUE", "WED", "THU", "FRI", "SAT", "SUN" }

local function text(font, color, s, x, y, align)
  G.setFont(font)
  G.setColor(color)
  if align then x = x - math.floor(font:getWidth(s) * (align == "right" and 1 or 0.5)) end
  G.print(s, x, y)
end

local function box(color, x, y, w, h)
  G.setColor(color)
  G.rectangle("fill", x, y, w, h, 4)
end

local sheet, icons
local function icon(n, x, y)
  if not sheet then
    sheet = G.newImage("src/art/daily.png")
    sheet:setFilter("nearest", "nearest")
    icons = {}
    for i = 1, 4 do icons[i] = G.newQuad((i-1)*40, 0, 40, 40, 160, 40) end
  end
  G.setColor(1, 1, 1)
  G.draw(sheet, icons[n], x, y, 0, 2, 2)
end

local function points(n) return n .. (n == 1 and " pt" or " pts") end
local function date(key) return key:sub(1,4) .. "-" .. key:sub(5,6) .. "-" .. key:sub(7) end
local function format(event) return event.rounds .. " rounds    /    " .. event.seconds .. " seconds" end

local function banner(self, event, title)
  local label = self.duo and "TWO PLAYERS" or "QUICK PLAY"
  G.setColor(UI.bg)
  G.rectangle("fill", 0, 0, 640, 480)
  UI.banner(event.venue.id, title, label .. "    /    " .. date(event.key) .. "    /    " .. event.venue.name)
  if self.app.storage_error then
    G.setColor(UI.bg)
    G.rectangle("fill", 0, 106, 640, 38)
    text(F.menu, UI.danger, self.app.storage_notice or "Progress not saved.", 24, 114)
  end
end

function V.hud(range)
  local run = range.arcade
  local event = run.event
  local msg, color
  if run.duo then
    msg = "Player " .. run.duo.player .. "    /    " .. event.venue.name
  else
    msg = event.rival.name .. "   " .. points(event.mark)
    if run.week.practice then
      msg = msg .. "    /    Practice only"
    elseif run.best and run.best.pace then
      local gap = range.match.stage_points - run.ghost
      msg = msg .. "    /    vs. best pace  " .. string.format("%+d", gap)
      color = gap > 0 and UI.mint or gap < 0 and UI.danger
    elseif run.best then
      msg = msg .. "    /    Best  " .. points(run.best.score)
    else
      msg = "Beat " .. msg .. "   /   +2 career pts"
    end
  end
  local y, w = range.settings.perf and 15 or 2, F.menu:getWidth(msg) + 24
  box(UI.dark, 320 - math.floor(w/2), y, w, 24)
  text(F.menu, color or UI.gold, msg, 320, y+2, "center")
end

-- A stage can finish between draw and update. Cover it immediately, even on
-- that one frame, so a pass-and-play partner never sees an interim result.
function V.wait(range)
  local run = range.arcade
  banner({ app = range.app, duo = run.duo }, run.event, "Round complete")
end

local function timeline(self)
  local week = self.week
  text(F.big, UI.ink, week.name, 23, 294)
  local won = week.wins >= 3
  local label = week.practice and "Practice only" or won and "Cup won" or (week.wins .. " / 3 wins    +8 career pts")
  text(F.menu, won and UI.gold or UI.mint, label, 614, 298, "right")
  for i, day in ipairs(days) do
    local event, best = week.events[i], week.days[i]
    local selected, x = self.index == i, 20 + (i-1)*86
    local win = best and best.score > event.mark
    local status = win and "Won" or best and points(best.score) or event and "Open" or "--"
    box(selected and UI.gold or UI.panel, x, 327, 81, 60)
    text(F.menu, selected and UI.dark or UI.muted, day, x+40, 334, "center")
    text(F.menu, selected and UI.dark or (win and UI.mint or UI.ink), status, x+40, 358, "center")
  end
end

function V.arcade_result(self, event)
  local week, selected = self.week, self.index == self.played
  local best = week.days[self.index]
  local title = "Choose a day"
  if selected then
    title = self.champion and "Cup won!" or self.prize > 0 and "Rival beaten"
      or self.record and self.score > 0 and "Personal best" or "Round complete"
  end
  banner(self, event, title)
  if self.champion and selected then icon(2, 532, 18) end
  box(UI.panel, 20, 156, 360, 91)
  text(F.menu, UI.muted, selected and "This run" or "Time limit", 34, 168)
  text(F.title, UI.gold, selected and points(self.score) or event.seconds .. " sec", 34, 199)
  text(F.menu, UI.muted, "Personal best", 206, 168)
  text(F.title, UI.mint, best and points(best.score) or "--", 206, 199)
  box(UI.panel, 388, 156, 232, 91)
  Cards.portrait(event.rival, 392, 160, 2)
  text(F.menu, UI.ink, event.rival.name, 476, 168)
  text(F.title, UI.ink, points(event.mark), 476, 199)
  local reward
  if week.practice then
    reward = "Practice only. Check the handheld date to save scores."
  elseif selected and self.prize > 0 then
    reward = "+" .. self.prize .. " career points    /    " ..
      (self.champion and "Weekly cup and rival bonus" or "First win on this course")
  elseif best and best.score > event.mark then
    reward = "Rival beaten. Replay against your personal best pace."
  else
    reward = "Score " .. points(event.mark+1) .. " or more to win 2 career points."
  end
  text(F.menu, self.prize > 0 and selected and UI.mint or UI.ink, reward, 24, 259)
  timeline(self)
  text(F.menu, UI.muted, #week.events > 1 and "Left/right changes day" or "New event daily", 24, 397)
  text(F.menu, UI.muted, format(event), 612, 397, "right")
  UI.footer(best and "{a} Replay" or "{a} Play", "{x} Two players", "{b} Back")
end

function V.arcade_ready(self, event)
  local first = self.duo.player == self.duo.starter
  banner(self, event, first and "Quick Play" or "Pass the handheld")
  icon(3, 280, 162)
  text(F.title, UI.gold, "Player " .. self.duo.player .. " is up", 320, 251, "center")
  text(F.big, UI.ink, format(event), 320, 298, "center")
  text(F.menu, UI.ink, "Same course for both players. Highest score wins.", 320, 348, "center")
  text(F.menu, UI.muted, "Both scores stay hidden until the reveal. No career changes.", 320, 386, "center")
  UI.footer("{a} Start turn", "{b} Leave")
end

function V.arcade_reveal(self, event)
  banner(self, event, "Both turns complete")
  icon(3, 280, 183)
  text(F.title, UI.gold, "Ready to reveal?", 320, 288, "center")
  text(F.menu, UI.ink, "Look at the screen together to see who won.", 320, 346, "center")
  UI.footer("{a} Reveal scores", "{b} Leave")
end

function V.arcade_pair(self, event)
  local left, right = self.scores[1], self.scores[2]
  local winner = left == right and 0 or left > right and 1 or 2
  banner(self, event, winner == 0 and "Tie game" or "Player " .. winner .. " wins")
  icon(2, 532, 18)
  for i = 1, 2 do
    local x, win = 20 + (i-1)*305, winner == i
    box(win and UI.gold or UI.panel, x, 174, 295, 134)
    text(F.big, win and UI.dark or UI.ink, "Player " .. i, x+147, 195, "center")
    text(F.banner, win and UI.dark or UI.mint, points(self.scores[i]), x+147, 237, "center")
  end
  local next_player = 3 - self.duo.starter
  text(F.big, UI.gold, "Player " .. next_player .. " starts the rematch", 320, 338, "center")
  text(F.menu, UI.muted, "Rematch on this same course. Friendly scores stay separate.", 320, 385, "center")
  UI.footer("{a} Rematch", "{b} Back")
end

return V
