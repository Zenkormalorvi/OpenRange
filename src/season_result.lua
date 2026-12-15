-- A lightweight result screen. Keep the score lines but release the live
-- event, including its venue, when the player opens the standings.
local A = require("src.audio")
local Cards = require("src.season_cards")
local D = require("src.data")
local Fonts = require("src.fonts")
local I = require("src.input")
local Season = require("src.season")
local Story = require("src.season_story")
local UI = require("src.guide")
local G = love.graphics
local text = Cards.text
local Result = {}
Result.__index = Result
local tabs = { "Head to head", "Scorecard", "Gazette" }

local function outcome(s, story)
  if Season.over(s) then
    if story.place == 1 then return "Season champion!" end
    return "You finished " .. Season.ordinal(story.place) .. " overall"
  end
  local res = s.results[#s.results]
  for _, v in ipairs(res.r) do
    if v == res.you then return "Tied for " .. Season.ordinal(story.your_place) end
  end
  if story.your_place == 1 then return #s.results == 1 and "You won the opener" or "You won the event" end
  return "You placed " .. Season.ordinal(story.your_place)
end

function Result.new(app, s, reward, stages, info)
  local story = Story.snapshot(s)
  local k = #s.results
  local best = s.results[k].you
  for _, score in ipairs(s.results[k].r) do best = math.max(best, score) end
  local next_event = Season.EVENTS[k + 1]
  local after
  if next_event then
    after = "Next    " .. next_event.name .. "    /    " .. D.venue_by_id(next_event.venue).name
  else
    local winner = Season.standings(s)[1]
    after = "Champion    " .. winner.name .. "    /    " .. winner.pts .. " pts"
  end
  return setmetatable({
    app = app, screen = "season_result", season = s, k = k, story = story, tab = 1,
    reward = reward, stages = stages, info = info, headline = outcome(s, story),
    after = after, best = best, final = not next_event,
  }, Result)
end

function Result:update()
  local app = self.app
  if I.pressed("b") then
    app:go_season()
  elseif I.pressed("a") then
    app:go_season(2, self)
  elseif I.pressed("y") then
    if self.final then
      app:go_season(5, self)
    elseif not app:start_season_event(self) then
      app:go_season()
    end
  elseif I.pressed("left") or I.pressed("right") then
    self.tab = (self.tab - 1 + (I.pressed("left") and -1 or 1)) % #tabs + 1
    A.play("click", 0.3)
  end
end

-- The left badge and the rival portrait have the same footprint.
local function badge(x, y, place)
  G.setColor(UI.gold)
  G.polygon("fill", x, y, x+60, y, x+60, y+52, x+30, y+68, x, y+52)
  G.setColor(UI.dark)
  G.setFont(Fonts.medium)
  G.printf("EVENT", x, y+8, 60, "center")
  G.setFont(Fonts.big)
  G.printf(Season.ordinal(place), x, y+26, 60, "center")
end

local function entry(x, row, place, event_place, score, prs, rival)
  G.setColor(UI.panel)
  G.rectangle("fill", x, 230, 294, 98, 5)
  local unit = prs and " hit" or " pt"
  local result = score .. unit .. (score == 1 and "" or "s")
  if rival then
    Cards.portrait(rival, x+9, 239, 2)
    result = Season.ordinal(event_place) .. "    " .. result
  else
    badge(x+19, 230, event_place)
  end
  text(Fonts.menu, rival and UI.ink or UI.gold, row.name, x+102, 239)
  text(Fonts.big, UI.mint, result, x+102, 264)
  text(Fonts.medium, UI.muted, Cards.standing(row, place), x+102, 299)
end

local function comparison(self, event)
  local t = self.story
  local res = self.season.results[self.k]
  text(Fonts.title, UI.ink, self.headline, 24, 189)
  text(Fonts.big, UI.mint, "+" .. t.earned .. (t.earned == 1 and " season pt" or " season pts"), 0, 194, 615)
  entry(20, t.you, t.place, t.your_place, res.you, event.prs)
  entry(326, t.them, t.rank, t.their_place, res.r[t.index], event.prs, t.rival)
  text(Fonts.menu, UI.ink, Cards.gap(t.rival.name, t.gap), 26, 340)
  if t.gap == 0 then
    text(Fonts.menu, UI.muted, Cards.tiebreak(t), 26, 366)
  elseif not self.final and self.info and self.info.progress then
    text(Fonts.menu, UI.muted, self.info.progress, 26, 366)
  else
    Cards.quote(t, 26, 366, 587)
  end
  if not self.app.storage_error then text(Fonts.menu, UI.gold, self.after, 26, 394) end
end

local function details(self)
  local r = self.reward
  local t = self.story
  text(Fonts.big, UI.gold, "Event finish    " .. Season.ordinal(t.your_place), 26, 193)
  text(Fonts.menu, UI.mint, r and r.text or "No career points earned", 0, 196, 612)
  text(Fonts.medium, UI.muted, "STAGE", 30, 226)
  text(Fonts.medium, UI.muted, "HITS", 0, 226, 398)
  text(Fonts.medium, UI.muted, "SCORE", 0, 226, 596)
  for i, row in ipairs(self.stages) do
    local y = 246 + (i-1)*29
    if i%2 == 1 then
      G.setColor(UI.panel)
      G.rectangle("fill", 20, y, 600, 29, 4)
    end
    text(Fonts.menu, UI.ink, row.name or "Stage " .. i, 30, y+4)
    text(Fonts.menu, UI.ink, row.hits .. " / " .. row.of, 0, y+4, 398)
    text(Fonts.menu, UI.ink, tostring(row.points), 0, y+4, 596)
  end
  local total = self.season.results[self.k].you
  local points = self.app:points()
  local rank = D.rank_for(points)
  if #self.stages == 1 then
    text(Fonts.menu, UI.muted, "Best in the field", 30, 281)
    text(Fonts.menu, UI.ink, tostring(self.best), 0, 281, 596)
    G.setColor(UI.line)
    G.rectangle("fill", 20, 315, 600, 1)
  end
  local bonus = self.final and Season.BONUS[t.place]
  local line = "Total    " .. total
  if bonus then line = line .. "      Season bonus    +" .. bonus end
  if self.info and self.info.badge then line = line .. "      Champion badge" end
  text(Fonts.menu, UI.mint, line, 26, 339)
  if self.app.storage_error then return end
  if self.app.settings.career_locks and r and r.unlocks then
    G.setFont(Fonts.medium)
    G.setColor(UI.gold)
    G.printf(r.unlocks, 26, 366, 588)
  else
    local promoted = r and rank ~= D.rank_for(points - r.points)
    text(Fonts.menu, UI.ink, (promoted and "New rank    " or "Rank    ") .. rank, 26, 369)
    text(Fonts.medium, UI.muted, "Career total    " .. points .. " pts", 26, 397)
  end
end

function Result:draw()
  local event = Season.EVENTS[self.k]
  G.setColor(UI.bg)
  G.rectangle("fill", 0, 144, 640, 336)
  if self.tab == 3 then
    require("src.gazette").draw(self,event)
  else
    UI.banner(event.venue, event.name, "SEASON " .. self.season.n .. "    /    EVENT " .. self.k .. " OF " .. #Season.EVENTS)
    if self.tab == 1 then comparison(self, event) else details(self) end
  end
  UI.tabs(tabs, self.tab)
  if self.app.storage_error then
    G.setColor(UI.bg)
    G.rectangle("fill",0,391,640,37)
    text(Fonts.menu, UI.danger, self.app.storage_notice or "Progress not saved.", 26, 395)
  end
  UI.footer(self.final and "{y} Records" or "{y} Next event", "{a} Standings", "{b} Schedule")
end

-- Only shown on the following event's first brief, before the clock starts.
function Result.comment(t)
  G.setColor(UI.bg)
  G.rectangle("fill", 42, 354, 556, 73, 6)
  Cards.portrait(t.rival, 54, 370)
  text(Fonts.menu, UI.gold, t.rival.name, 109, 364)
  text(Fonts.medium, UI.mint, Cards.standing(t.them, t.rank), 0, 367, 580)
  Cards.quote(t, 109, 392, 472)
end

return Result
