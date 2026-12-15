local C = require("src.campaign")
local Road = require("src.campaign_road")
local Cards = require("src.season_cards")
local D = require("src.data")
local F = require("src.fonts")
local I = require("src.input")
local Season = require("src.season")
local UI = require("src.guide")
local G = love.graphics
local View = {}
local gradeName = { [0]="Try again", "Bronze", "Silver", "Gold" }
local metals = { {1,0.65,0.4}, {0.76,0.87,0.98}, UI.gold }
local pages = { settings="Settings", logbook="Logbook", records="Records", history="History",
  postcards="Postcards", workshop="Workshop", challenges="Challenges", cup="Local Cup", wifi="Wi-Fi Play",
  season="Season", standings="Season" }
local icons, pins
local function pin(n, x, y)
  if not icons then
    icons = G.newImage("src/art/campaign.png")
    icons:setFilter("nearest","nearest")
    pins = {}
    for i=1,5 do pins[i] = G.newQuad(40*(i-1),0,40,40,200,40) end
  end
  G.setColor(1,1,1)
  G.draw(icons,pins[n],x,y,0,2,2)
end

local function text(font, ink, s, x, y, right)
  G.setFont(font)
  G.setColor(ink)
  if right then x = right - font:getWidth(s) end
  G.print(s,x,y)
end

local function box(ink,x,y,w,h)
  G.setColor(ink)
  G.rectangle("fill",x,y,w,h,5)
end

local function wrap(ink, s, x, y, width)
  G.setFont(F.menu)
  G.setColor(ink)
  G.printf(I.prompt(s),x,y,width,"left")
end

local function value(m, score)
  if score == nil then return "--" end
  if m.mode == "range" then return score .. (score==1 and " hit" or " hits") end
  if m.mode == "season" then return score == 0 and "Unplaced" or Season.ordinal(7-score) end
  return score .. (score==1 and " pt" or " pts")
end

local function hint(self,s)
  if self.app.storage_error then
    text(F.medium, UI.danger, self.app.storage_notice or "Progress not saved.", 24, 400)
  else
    text(F.medium, UI.muted, s, 24, 400)
  end
end

local function marks(m, y)
  for n, name in ipairs(gradeName) do
    local x = 20 + (n-1)*204
    box(UI.panel,x,y,192,63)
    text(F.medium, metals[n], string.upper(name), x+12,y+7)
    text(F.big, UI.ink, m.marks[n]==0 and "Finish" or value(m,m.marks[n]),x+12,y+26)
  end
end

local function guide(self,m)
  text(F.title,UI.gold,m.topic,24,195)
  wrap(UI.ink,m.note,25,233,588)
  marks(m,320)
  hint(self,"Bronze opens the next mission. Side visits are optional and use the regular mode.")
  UI.footer("{a} Visit " .. pages[m.visit],"{b} Mission","{x} Close guide")
end

local function route(self,m)
  local index, status = self.index, self.status
  local best = self.app.career.campaign or {}
  local locked = index > status.current
  local card = self.card
  box(UI.dark,20,86,600,52)
  Cards.portrait(card.rival,26,92)
  text(F.menu, UI.mint, card.rival.name,76,90)
  text(F.medium, UI.muted, "Silver or better    " .. card.silver .. "/" .. card.total,0,92,608)
  Cards.quote(card,76,112,530)
  for j=1,4 do
    local i = (m.chapter-1)*4+j
    local row = C.missions[i]
    local on, done = i == index, i <= status.done
    local y = 195 + (j-1)*49
    local grade = C.grade(row,best[i])
    local ink = on and UI.dark or (i>status.current and UI.muted or UI.ink)
    box(on and UI.gold or UI.panel,20,y,248,44)
    text(F.medium, on and UI.dark or UI.muted, string.format("%02d",i),31,y+14)
    text(F.menu,ink,row.name,61,y+12)
    if done then
      text(F.big,on and UI.dark or metals[grade],gradeName[grade]:sub(1,1),0,y+10,254)
    elseif i == status.current then
      text(F.big,on and UI.dark or UI.gold,">",0,y+10,254)
    else
      G.setColor(ink)
      G.rectangle("line",238,y+12,10,12,3)
      G.rectangle("fill",235,y+18,16,12,2)
    end
  end
  local venue = D.venue_by_id(C.venue(m,self.app))
  text(F.medium, UI.mint, m.format .. "    /    " .. venue.name,289,198)
  text(F.title, UI.gold, m.goal,287,222)
  wrap(UI.ink,m.tip,289,265,327)
  if locked then
    text(F.menu,UI.muted,"Clear mission " .. (index-1) .. " to unlock",289,357)
  elseif best[index] ~= nil then
    local grade = C.grade(m,best[index])
    text(F.menu,metals[grade] or UI.muted,"Best    " .. value(m,best[index]) .. "    /    " .. gradeName[grade],289,357)
  else
    text(F.menu,UI.mint,"Silver    " .. value(m,m.marks[2]) .. "     Gold    " .. value(m,m.marks[3]),289,357)
  end
  local label = locked and "{a} Current mission" or (index <= status.done and "{a} Replay" or "{a} Start mission")
  hint(self,I.prompt("{select}  Road map      /      {y}  Current mission      /      ") ..
    (status.complete and (status.gold .. " of 16 gold medals") or "Bronze opens the next mission"))
  UI.footer(label, "{x} " .. pages[m.visit] .. " guide", "{b} Title")
end

local function result(self,m)
  local r = self.receipt
  local won = r.grade > 0
  local title = r.final and "Campaign complete" or (r.chapter and "Chapter complete")
    or (won and (r.fresh and "Mission complete" or "Mission replay") or "Try again")
  local kicker = self.card.headline and ("RANGE GAZETTE    /    " .. self.card.headline)
    or string.format("CAMPAIGN    /    %02d    %s",r.index,m.name)
  UI.banner(r.venue or C.venue(m,self.app),title,kicker)
  if won then Road.medal(r.grade,self.age,536,31) else pin(m.chapter,536,31) end
  text(F.title,UI.ink,m.name,24,158)
  text(F.big,metals[r.grade] or UI.muted,won and (gradeName[r.grade] .. " medal") or m.goal,0,162,614)
  for i,label in ipairs({"This run","Personal best","Missions cleared"}) do
    local x = 20+(i-1)*204
    box(UI.panel,x,202,192,70)
    text(F.medium,UI.muted,label,x+12,211)
    local s = i==1 and value(m,r.score) or (i==2 and value(m,r.best) or r.status.done .. " / " .. r.status.total)
    text(F.title,i==1 and UI.gold or UI.mint,s,x+12,231)
  end
  local line = r.reward or "No new career points"
  if r.badge then line = line .. "    /    Badge earned" end
  if r.place then line = r.points .. " pts    /    Cutoff " .. r.cutoff .. "    /    " .. line end
  text(F.menu,UI.muted,line,26,280)
  local headline
  if r.final then
    headline = "All four chapters complete"
  elseif not won then
    local gap = r.cutoff and (r.cutoff - r.points) or (m.marks[1] - r.score)
    headline = "Short by " .. gap .. (gap==1 and " point" or " points")
  elseif r.fresh then
    headline = "Next    " .. C.missions[r.index+1].name
  else
    headline = r.score > r.previous and "New personal best" or "Replay complete"
  end
  local card = self.card
  box(UI.panel,20,309,600,80)
  Cards.portrait(card.rival,20,309,2)
  text(F.menu,UI.mint,card.rival.name,114,317)
  text(F.menu,UI.gold,headline,0,317,608)
  Cards.quote(card,114,343,494)
  hint(self,I.prompt("{select}  Road map      /      ") .. r.status.gold .. " / " .. r.status.total .. " gold medals")
  if won then UI.footer(r.fresh and not r.final and "{a} Next mission" or "{a} Missions","{x} Replay","{b} Back")
  else UI.footer("{a} Retry","{b} Missions") end
end

function View.draw(self)
  local m = C.missions[self.index]
  G.setColor(UI.bg)
  G.rectangle("fill",0,0,640,480)
  if self.receipt then return result(self,m) end
  if self.map and not self.guide then return Road.draw(self,value,gradeName) end
  local status = self.status
  UI.banner(C.venue(m,self.app),C.chapters[m.chapter],
    string.format("CAMPAIGN    /    CHAPTER %d OF 4    /    %d OF %d DONE",m.chapter,status.done,status.total))
  pin(status.complete and 5 or m.chapter,536,self.guide and 31 or 4)
  UI.tabs(C.chapters,m.chapter)
  if self.guide then guide(self,m) else route(self,m) end
end

return View
