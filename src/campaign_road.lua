-- The 16 stops share a painted road. Run tools/road_art.py after moving a stop.
local stops = {
  {13,96}, {33,78}, {51,92}, {69,67},
  {88,74}, {104,98}, {123,83}, {143,63},
  {162,79}, {180,62}, {200,81}, {219,58},
  {237,81}, {260,68}, {280,94}, {305,79},
}

local C = require("src.campaign")
local D = require("src.data")
local F = require("src.fonts")
local I = require("src.input")
local Cards = require("src.season_cards")
local UI = require("src.guide")
local G = love.graphics
local Road = {}

local art, scenery, pointer, flash
local badges, markers = {}, {}
local function load()
  if art then return end
  local function region(x,y,w,h) return G.newQuad(x,y,w,h,320,160) end
  art = G.newImage("src/art/road.png")
  art:setFilter("nearest","nearest")
  scenery = region(0,0,320,120)
  pointer, flash = region(220,121,17,10), region(240,122,9,9)
  for i=1,3 do badges[i] = region(40*(i-1),120,40,40) end
  for i=-1,3 do markers[i] = region(121+(i+1)*18,121,18,18) end
end

local function sprite(quad,x,y)
  G.draw(art,quad,x,y,0,2,2)
end

-- A small pin drop with two glints. Never block a button during the reveal.
function Road.medal(grade,age,x,y)
  load()
  G.setColor(1,1,1)
  local t = math.min(1,age*4)
  sprite(badges[grade],x,y-math.floor(17*(1-t)^2))
  if age > 0.22 and age < 0.55 then sprite(flash,x-4,y+4) end
  if age > 0.42 and age < 0.8 then sprite(flash,x+63,y+24) end
end

function Road.draw(self, value, grades)
  local index, status = self.index, self.status
  local best = self.app.career.campaign or {}
  local m, card = C.missions[index], self.card
  local text = Cards.text
  local locked = index > status.current
  load()
  text(F.big,UI.gold,"Road map    /    " .. C.chapters[m.chapter],20,17)
  text(F.menu,UI.ink,status.done .. " of " .. status.total .. " cleared",0,20,620)
  G.setColor(1,1,1)
  sprite(scenery,0,48)
  for i,stop in ipairs(stops) do
    local grade = i>status.current and -1 or C.grade(C.missions[i],best[i])
    sprite(markers[grade],stop[1]*2-18,48+stop[2]*2-18)
  end
  local x,y = stops[index][1]*2, 48+stops[index][2]*2
  sprite(pointer,x-16,y-44+math.floor(2*math.sin(self.age*5)))
  G.setFont(F.menu)
  G.setColor(1,1,1)
  for i,stop in ipairs(stops) do
    G.printf(tostring(i),stop[1]*2-16,48+stop[2]*2-10,34,"center")
  end

  local venue = D.venue_by_id(C.venue(m,self.app))
  text(F.big,UI.ink,index .. "  " .. m.name .. "   /   " .. venue.name,21,296)
  local badge = best[index] and grades[C.grade(m,best[index])] or "Open"
  text(F.menu,locked and UI.muted or UI.gold, locked and "Locked" or badge,0,299,618)
  Cards.portrait(card.rival,20,333,2)
  text(F.menu,UI.mint,card.rival.name,113,330)
  local tally = "Silver or better   " .. card.silver .. "/" .. card.total
  if card.wins+card.losses+card.ties > 0 then
    tally = ("Season %dW %dL %dT    /    "):format(card.wins,card.losses,card.ties) .. tally
  end
  text(F.menu,UI.muted,tally,0,330,618)
  Cards.quote(card,113,352,505)
  local goal = locked and ("Clear mission " .. (index-1) .. " to unlock") or m.goal
  local notice = self.app.storage_error and self.app.storage_notice
  text(F.menu,notice and UI.danger or UI.gold,notice or goal .. "    /    Silver  " .. value(m,m.marks[2]),113,393)
  UI.footer(locked and "{a} Current mission" or index<=status.done and "{a} Replay" or "{a} Start",
    "{move} Browse", "{b} Mission list")
end

return Road
