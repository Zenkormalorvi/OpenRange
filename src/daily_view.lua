-- Dated scorecards share the venue strips. The four small icons live in
-- a separate sheet so opening the title does not allocate them.
local Cup = require("src.local_cup")
local Fonts = require("src.fonts")
local Shop = require("src.shop")
local Title = require("src.title_menu")
local UI = require("src.guide")
local G = love.graphics
local V = {}
local tabs = { "Today", "History", "Local Cup" }
local months = { "Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec" }

local sheet, icons
local function icon(i, x, y, scale)
  if not sheet then
    sheet = G.newImage("src/art/daily.png")
    sheet:setFilter("nearest", "nearest")
    icons = {}
    for k = 1, 4 do icons[k] = G.newQuad((k-1)*40, 0, 40, 40, 160, 40) end
  end
  G.setColor(1, 1, 1)
  G.draw(sheet, icons[i], x, y, 0, scale, scale)
end

local function text(font, color, value, x, y, align)
  value = tostring(value)
  G.setFont(font)
  G.setColor(color)
  if align then x = x - math.floor(font:getWidth(value) * (align == "right" and 1 or 0.5)) end
  G.print(value, x, y)
end

local function box(color, x, y, w, h)
  G.setColor(color)
  G.rectangle("fill", x, y, w, h, 5)
end

local function date(key)
  return key:sub(7) .. " " .. months[tonumber(key:sub(5,6))] .. " " .. key:sub(1,4)
end

local function days(n) return n .. (n == 1 and " day" or " days") end
local function points(n) return n .. (n == 1 and " pt" or " pts") end

local function banner(app, key, title, label)
  local venue = Title.daily_venue(key)
  G.setColor(UI.bg)
  G.rectangle("fill", 0, 0, 640, 480)
  UI.banner(venue.id, title or venue.name, label .. "    /    " .. date(key))
  if app.storage_error then
    G.setColor(UI.bg)
    G.rectangle("fill", 0, 106, 640, 38)
    text(Fonts.menu, UI.danger, app.storage_notice or "Progress not saved.", 24, 114)
  end
end

-- Values always run oldest to newest. Mark the latest with an underline
-- as well as a color change. The personal best can predate the eight bars.
local function graph(day, top)
  local scores = day.scores
  text(Fonts.medium, UI.muted, "RECENT SCORES", 27, top)
  text(Fonts.medium, UI.mint, "Best    " .. points(day.best), 611, top, "right")
  if #scores == 0 then
    text(Fonts.menu, UI.ink, "This save has a best score only.", 27, top+39)
    return
  end
  local width = math.floor(592 / math.max(4, #scores))
  local peak = 1
  for _, score in ipairs(scores) do peak = math.max(peak, score) end
  for i, score in ipairs(scores) do
    local x = 24 + width*(i-1)
    local height = 4 + math.floor(39 * score / peak)
    local latest = i == #scores
    local color = latest and UI.gold or UI.mint
    box(color, x+5, top+86-height, width-10, height)
    text(Fonts.menu, latest and UI.gold or UI.ink, score, x+width/2, top+20, "center")
    if latest then
      G.setColor(UI.gold)
      G.rectangle("fill", x+6, top+90, width-12, 3)
    end
  end
end

local function today(self)
  local day = self.today
  box(UI.panel, 20, 193, 600, 88)
  icon(1, 28, 197, 2)
  text(Fonts.medium, UI.muted, "DAILY CHALLENGE", 124, 207)
  text(Fonts.big, UI.ink, day and ("Beat " .. points(day.best)) or "Set your first score", 124, 234)
  text(Fonts.medium, UI.muted, "STREAK", 593, 207, "right")
  text(Fonts.big, UI.mint, days(self.streak), 593, 234, "right")
  if day then
    graph(day, 292)
    text(Fonts.medium, UI.muted, "Play again to improve your best. The first score counts for career points.", 27, 399)
  else
    text(Fonts.big, UI.gold, "Six rounds    /    240 seconds", 26, 302)
    text(Fonts.menu, UI.ink, "Your first score today earns career points.", 26, 338)
    text(Fonts.menu, UI.muted, "Finish seven days in a row to earn a badge.", 26, 370)
  end
  UI.footer(day and "{a} Play again" or "{a} Play Daily", "{x} Local Cup", self.app.campaign_visit and "{b} Campaign" or "{b} Title")
end

local function history(self)
  local rows, index = self.rows, self.index
  local day = rows[index]
  if not day then
    icon(4, 280, 216, 2)
    text(Fonts.title, UI.gold, "Your first result goes here", 320, 310, "center")
    text(Fonts.menu, UI.muted, "Finish a Daily to start your score history.", 320, 357, "center")
  else
    local first = math.max(1, math.min(index - 2, #rows - 5))
    for i = first, math.min(first+5, #rows) do
      local row = rows[i]
      local y = 194 + (i-first)*34
      local on = i == index
      box(on and UI.gold or UI.panel, 20, y, 241, 31)
      text(Fonts.menu, on and UI.dark or UI.ink, date(row.key), 30, y+5)
      text(Fonts.menu, on and UI.dark or UI.mint, row.best, 250, y+5, "right")
    end
    text(Fonts.medium, UI.muted, "Up/down    " .. index .. " / " .. #rows .. (#rows == 1 and " date" or " dates"), 27, 402)
    text(Fonts.big, UI.gold, Title.daily_venue(day.key).name, 282, 198)
    text(Fonts.menu, UI.ink, "Best    " .. points(day.best), 282, 231)
    text(Fonts.menu, UI.muted, "Latest    " .. (day.latest and points(day.latest) or "--"), 282, 257)
    text(Fonts.medium, UI.muted, "RECENT SCORES    /    OLDEST FIRST", 282, 299)
    if #day.scores == 0 then text(Fonts.menu, UI.ink, "Only the best score was saved.", 282, 342) end
    for i, score in ipairs(day.scores) do
      local x, y = 282 + ((i-1)%4)*85, 325 + math.floor((i-1)/4)*43
      box(UI.panel, x, y, 79, 37)
      text(Fonts.menu, score == day.best and UI.mint or UI.ink, score, x+39, y+8, "center")
    end
  end
  UI.footer("{a} Today", "{x} Local Cup", self.app.campaign_visit and "{b} Campaign" or "{b} Title")
end

local function cup_preview(self)
  box(UI.panel, 20, 192, 600, 87)
  icon(2, 31, 195, 2)
  text(Fonts.title, UI.gold, "Best of three", 128, 203)
  text(Fonts.menu, UI.ink, "Two players share one handheld. No career changes.", 128, 243)
  for i, key in ipairs(self.cup.keys) do
    local y = 293 + (i-1)*32
    text(Fonts.menu, UI.muted, "0" .. i, 28, y)
    text(Fonts.menu, UI.ink, Title.daily_venue(key).name, 77, y)
    text(Fonts.menu, UI.muted, date(key), 269, y)
    text(Fonts.menu, UI.mint, "Player " .. Cup.starter(i) .. " starts", 610, y, "right")
  end
  text(Fonts.medium, UI.muted, "Win two rounds to clinch it. If wins are tied after three, share the cup.", 27, 398)
  UI.footer("{a} Start cup", self.app.campaign_visit and "{b} Campaign" or "{b} Title")
end

function V.daily(self)
  local row = self.tab == 2 and self.rows[self.index]
  local key = row and row.key or self.key
  local title = self.tab == 2 and "Score history" or (self.tab == 3 and "Local Cup")
  banner(self.app, key, title, self.tab == 3 and "PASS AND PLAY" or "DAILY")
  UI.tabs(tabs, self.tab)
  if self.tab == 1 then today(self)
  elseif self.tab == 2 then history(self)
  else cup_preview(self) end
end

function V.daily_result(self)
  local day, score, prior = self.today, self.score, self.prior_best
  local improved = prior and score > prior
  local label = not day and "Daily complete" or not prior and "First score today"
    or improved and "New daily best" or score == prior and "Best matched" or "Daily complete"
  banner(self.app, self.key, label, "DAILY    /    " .. Title.daily_venue(self.key).name)
  icon(improved and 4 or 1, 24, 158, 2)
  local gain = improved and ("    (+" .. (score-prior) .. ")") or ""
  text(Fonts.title, UI.gold, points(score) .. gain, 121, 163)
  text(Fonts.menu, UI.ink, self.hits .. " / 6 hits", 121, 205)
  text(Fonts.menu, UI.mint, days(self.streak) .. " in a row", 611, 167, "right")
  text(Fonts.menu, UI.muted, "Previous    " .. (self.previous or "--"), 611, 205, "right")
  G.setColor(UI.line)
  G.rectangle("fill", 20, 247, 600, 1)
  if day then
    graph(day, 262)
    local r = self.reward
    local line = r and r.points > 0 and ("+" .. r.points .. " career points    +" .. Shop.money(r.money))
      or (prior and "Your first score already counted for career points." or "No career points this time.")
    text(Fonts.menu, UI.ink, line, 27, 366)
    text(Fonts.medium, UI.muted, "Can you beat " .. day.best .. "? Retry the same course or start a friendly cup.", 27, 396)
  else
    text(Fonts.menu, UI.danger, "Score outside saved dates. Check the handheld clock.", 27, 296)
  end
  UI.footer("{y} Retry solo", "{x} Local Cup", "{b} Daily")
end

-- This view never reads points or hit counts. Even a waiting screen must
-- completely cover the previous player's game and notices.
function V.pending(r)
  local c, guest = r.cup, r.first_player
  local handoff = c and c.player == Cup.starter(c.round)
  local reveal = guest or (c and not handoff)
  local title = handoff and "Pass the handheld" or (reveal and "Ready to reveal" or "Daily complete")
  banner(r.app, r.daily_key, title, c and ("LOCAL CUP    /    ROUND " .. c.round) or "DAILY")
  icon(3, 280, 174, 2)
  local message, hint
  if handoff then
    message = "Player " .. (3 - c.player) .. " is up next"
    hint = "Pass the handheld now. Both scores stay hidden until you finish."
  elseif reveal then
    message = "Both players have finished"
    hint = "Look at the screen together to see who won."
  else
    message = "Solo or pass and play?"
    hint = "A guest can play the same course before either score is shown."
  end
  text(Fonts.title, UI.gold, message, 320, 276, "center")
  text(Fonts.menu, UI.ink, hint, 320, 326, "center")
  text(Fonts.medium, UI.muted, c and "This friendly leaves your career unchanged." or
    "Only player one adds to the saved Daily record.", 320, 369, "center")
  if #r.flights > 0 then UI.footer("Finishing the round...")
  elseif handoff then UI.footer("{a} Player " .. (3 - c.player) .. " ready")
  elseif reveal then UI.footer("{a} Reveal scores")
  else UI.footer("{a} Solo results", "{x} Hand to player two") end
end

local function score_pair(scores, hits, y)
  local high = math.max(scores[1], scores[2])
  for i = 1, 2 do
    local x = 20 + (i-1)*306
    local won = scores[i] == high and scores[1] ~= scores[2]
    box(won and UI.gold or UI.panel, x, y, 294, 89)
    text(Fonts.menu, won and UI.dark or UI.ink, "Player " .. i, x+14, y+10)
    text(Fonts.title, won and UI.dark or UI.mint, points(scores[i]), x+14, y+41)
    text(Fonts.medium, won and UI.dark or UI.muted, hits[i] .. " / 6 hits", x+279, y+51, "right")
  end
end

function V.daily_pair(self)
  banner(self.app, self.key, "Daily results", "PASS AND PLAY")
  local scores = self.scores
  score_pair(scores, self.hits, 173)
  local winner = scores[1] > scores[2] and "Player one wins" or "Player two wins"
  text(Fonts.title, UI.gold, scores[1] == scores[2] and "Tie game" or winner, 320, 290, "center")
  text(Fonts.menu, UI.ink, "Try a best-of-three Local Cup for a rematch.", 320, 350, "center")
  UI.footer(self.app.campaign_visit and "{a} Campaign" or "{a} Title", "{x} Local Cup", "{b} Daily")
end

function V.cup_result(self)
  local c = self.cup
  local result = c.rounds[c.round]
  local who = c.finished and c.winner or result.winner
  local label
  if who == 0 then label = c.finished and "Cup shared" or "Round tied"
  else label = "Player " .. who .. (c.finished and " wins the cup" or " wins the round") end
  banner(self.app, self.key, label, "LOCAL CUP    /    ROUND " .. c.round)
  icon(c.finished and 2 or 3, 25, 147, 1)
  text(Fonts.big, UI.gold, "Round wins", 82, 155)
  text(Fonts.big, UI.ink, "P1   " .. c.wins[1] .. "     /     " .. c.wins[2] .. "   P2", 606, 155, "right")
  score_pair(result.scores, result.hits, 194)
  for i, row in ipairs(c.rounds) do
    local y = 298 + (i-1)*30
    text(Fonts.menu, UI.muted, "0" .. i, 29, y)
    text(Fonts.menu, UI.ink, Title.daily_venue(c.keys[i]).name, 76, y)
    text(Fonts.menu, UI.ink, row.scores[1] .. "   /   " .. row.scores[2], 369, y, "center")
    local name = row.winner == 0 and "Tied" or ("Player " .. row.winner .. " wins")
    text(Fonts.menu, UI.mint, name, 604, y, "right")
  end
  if c.finished then
    text(Fonts.medium, UI.muted, "Cup complete. A rematch uses the same three dates.", 28, 398)
    UI.footer("{a} Rematch", "{b} Local Cup")
  else
    local next_round = c.round + 1
    local next_up = "Next    " .. Title.daily_venue(c.keys[next_round]).name .. "    /    Player " .. Cup.starter(next_round) .. " starts"
    text(Fonts.menu, UI.gold, next_up, 28, 393)
    UI.footer("{a} Next round", "{b} Leave cup")
  end
end

return V
