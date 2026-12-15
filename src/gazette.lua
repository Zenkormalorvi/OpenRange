-- One sports page for each Season result, built from the recorded event.
local Book = require("src.season_book")
local Cards = require("src.season_cards")
local D = require("src.data")
local F = require("src.fonts")
local Season = require("src.season")
local UI = require("src.guide")
local G = love.graphics
local Gazette = {}
local paper, ink, rust = {.97,.91,.76}, {.115,.18,.16}, {.58,.2,.11}

local function copy(font, color, value, x, y, w, align)
  G.setFont(font)
  G.setColor(color)
  G.printf(value, x, y, w, align or "left")
end

local function rule(x,y,w,h)
  G.setColor(ink)
  G.rectangle("fill",x,y,w,h or 1)
end

local function byline(self)
  local t = self.story
  local s = self.season
  local res = s.results[self.k]
  local leader = Season.standings(s)[1]
  local difference = math.abs(res.you-res.r[t.index])
  local headline = self.headline
  if self.final and t.place==1 then headline = "The cup is yours!"
  elseif self.final then headline = leader.name .. " takes the cup"
  elseif difference==1 then headline = "Just one point between rivals"
  elseif res.you == res.r[t.index] then headline = "Nothing separates the rivals" end
  local recap = "You placed " .. Season.ordinal(t.your_place) .. " at " .. Season.EVENTS[self.k].name .. ". "
  if self.final then
    recap = recap .. "You finish " .. Season.ordinal(t.place) .. " overall with " .. t.you.pts .. " points."
  else
    recap = recap .. (leader.you and "You lead" or leader.name .. " leads") ..
        " the season with " .. leader.pts .. " points."
  end
  local last = Book.rows(self.app.career)[self.final and 2 or 1]
  local history
  if last then
    if last.rival == t.rival.id then
      history = "Season " .. last.n .. " ended with you " .. (last.place==1 and "above " or "behind ") .. t.rival.name .. "."
    else
      history = "You finished " .. Season.ordinal(last.place) .. " last season with " .. last.points .. " points."
    end
  else
    history = "Head to head   /   " .. t.wins .. " W   " .. t.losses .. " L   " .. t.ties .. " T"
  end
  return { headline=headline, recap=recap, history=history }
end

function Gazette.draw(self, event)
  if not self.press then self.press = byline(self) end
  local press, t = self.press, self.story
  G.setColor(paper)
  G.rectangle("fill",0,0,640,428)
  rule(18,20,604,2)
  copy(F.medium, ink, "SEASON " .. self.season.n, 22,33,120)
  copy(F.medium, ink, "ISSUE " .. self.k, 484,33,132,"right")
  copy(F.banner, ink, "The Range Gazette", 20,24,600,"center")
  rule(18,70,604,3)
  rule(18,76,604)
  copy(F.title, rust, press.headline, 20,90,600,"center")
  rule(18,133,604)
  rule(355,197,1,206)
  UI.landscape(event.venue,22,198)
  copy(F.medium,rust,D.venue_by_id(event.venue).name:upper() .. "     /     " .. event.name:upper(),22,275,324)
  copy(F.menu,ink,press.recap,22,302,321)
  rule(22,376,320)
  copy(F.menu,rust,self.final and "Final edition" or "Up next    /    " .. Season.EVENTS[self.k+1].name,22,383,323)
  Cards.portrait(t.rival,370,197)
  copy(F.medium,rust,"FROM THE CLUBHOUSE",421,197,200)
  copy(F.menu,ink,t.rival.name,421,216,195)
  rule(370,246,247)
  copy(F.menu,ink,'"' .. t.quote .. '"',370,256,245)
  rule(370,334,247)
  copy(F.medium,rust,press.history,370,345,245)
end

return Gazette
