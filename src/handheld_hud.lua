-- Keep both rails inside the 104 px margins of the 640 x 480 view.
local UI = require("src.guide")
local F = require("src.fonts")
local I = require("src.input")
local U = require("src.util")
local C = require("src.campaign")
local G = love.graphics
local Controls = require("src.controls")
local H = {}
local left, right, width = 6, 542, 92

local function text(x, y, w, font, color, s)
  if font:getWidth(s) > w then font = F.medium end
  G.setColor(color)
  G.setFont(font)
  G.printf(s, x, y, w, "center")
end

local function stat(x, y, label, value, color)
  text(x,y,width,F.medium,UI.muted,label)
  text(x,y+18,width,F.big,color or UI.ink,value)
end

local function meter(x, y, fraction, color)
  G.setColor(UI.line)
  G.rectangle("fill", x+10,y,width-20,5)
  G.setColor(color)
  G.rectangle("fill", x+10,y,math.floor(U.clamp(fraction,0,1)*(width-20)+.5),5)
end

local function heading(r)
  if r.arcade then return end -- the pace strip uses this row
  local m, run = r.match, r.campaign
  local name
  if run then
    local mission = C.missions[run.index]
    if r.mode == "range" then
      name = r.hits == 0 and "First Day    /    Hit T1 to finish" or
        (r.finish_choice and "First Day    /    T1 complete" or I.prompt("T1 complete    /    {start} then Finish mission"))
    elseif mission then
      name = mission.name .. "    /    " .. mission.goal
    end
  elseif r.welcome then
    name = r.welcome == "plate" and "First Range Day    /    Ring any plate" or I.prompt("Plate rung! Open the result with {select}")
  elseif r.cup then
    name = "Local Cup    /    Round " .. r.cup_round .. "    /    Player " .. r.cup_player
  elseif m then
    local stage = m.stages[m.i]
    name = (m.single and r.venue.name or ("Stage " .. m.i .. "/" .. #m.stages)) .. "    /    " .. stage.name
  end
  name = name or (r.venue.name .. (r.drill and "    /    Wind Drill" or "    /    Range Day"))
  local y = r.settings.perf and 15 or 4
  if r.settings.perf then
    G.setColor(UI.bg)
    G.rectangle("fill",100,y,440,20,3)
  end
  text(100,y,440,F.menu,UI.gold,name)
end

local function status(r)
  local b = r.breath
  stat(left, 62, "ZOOM", string.format("%.0fx",r.mag))
  local range = r.lase and r.lase.d and U.dist(r.lase.d)
  stat(left, 123, "RANGE", range or (r.lase and "—" or I.prompt("{a} Measure")), range and UI.ink or UI.mint)
  if r.field then
    text(left,164,width,F.medium,UI.muted,r.lase_left .. " left")
  elseif r.lase and not range then
    text(left,164,width,F.medium,UI.muted,"No return")
  end
  local unit = U.angle_unit_mil()
  text(left,201,width,F.medium,UI.muted,U.angle_name())
  text(left,220,width,F.menu,UI.ink,string.format("%s %.1f",r.dial_e >= 0 and "U" or "D",math.abs(r.dial_e)/unit))
  text(left,242,width,F.menu,UI.ink,string.format("%s %.1f",r.dial_w >= 0 and "R" or "L",math.abs(r.dial_w)/unit))
  local holding, rest = b.state == "hold", b.recover > 0
  text(left,299,width,F.medium,UI.muted,holding and "HOLDING" or rest and "REST" or I.prompt("{breath} Hold"))
  meter(left,323,b.meter,rest and UI.danger or UI.mint)
  text(left,363,width,F.menu,r.bolt>0 and UI.gold or UI.mint,r.bolt>0 and "Cycling" or "Ready")
end

local function score(r)
  local m, drill = r.match, r.drill
  local t = r:called_target()
  if t then
    G.setColor(UI.gold)
    G.rectangle("fill",right,46,width,65,6)
    text(right,54,width,F.medium,UI.dark,"TARGET")
    text(right,72,width,F.title,UI.dark,"T" .. t.n)
  else
    stat(right,62,"HITS",tostring(r.hits),UI.mint)
  end
  if m then
    local stage = m.stages[m.i]
    local seconds = math.max(0,math.ceil(m.time_left))
    local clock = seconds <= 15 and UI.danger or UI.ink
    stat(right,123,"TIME",string.format("%d:%02d",math.floor(seconds/60),seconds%60),clock)
    meter(right,171,m.time_left/stage.time,clock)
    local points = m.score + (m.state == "live" and m.stage_points or 0)
    local goal = r.campaign and r.campaign.target
    if r.arcade and not r.arcade.duo then goal = r.arcade.event.mark+1 end
    stat(right,201,"SCORE",tostring(points),goal and points >= goal and UI.mint or UI.ink)
    if goal then meter(right,249,points/goal,UI.mint) end
    stat(right,285,r.campaign and "HITS LEFT" or "ROUNDS",tostring(math.max(0,#stage.seq-m.seq_i+1)))
    text(right,343,width,F.medium,UI.muted,r.arcade and "HITS" or "STAGE")
    text(right,363,width,F.menu,UI.mint,r.arcade and tostring(r.hits) or (m.i .. " / " .. #m.stages))
  elseif drill then
    stat(right,123,"STEP",math.min(drill.n, drill.total) .. "/" .. drill.total)
    meter(right,171,(drill.n-1)/drill.total,UI.mint)
    stat(right,201,"HITS",tostring(drill.hits))
    stat(right,285,r.campaign and "FIRST TRY" or "SHOTS",tostring(r.campaign and (drill.first_try or 0) or r.shots))
  else
    stat(right,123,"SHOTS",tostring(r.shots))
    stat(right,201,"ACCURACY",r.shots>0 and string.format("%.0f%%",100*r.hits/r.shots) or "—")
    if r.campaign then
      local tier = r.hits < 1 and "BRONZE" or r.hits < 3 and "SILVER" or "GOLD"
      local goal = r.hits < 1 and 1 or r.hits < 3 and 3 or 5
      stat(right,285,tier,math.min(goal,r.hits) .. "/" .. goal,UI.gold)
      meter(right,333,r.hits/goal,UI.gold)
    end
  end
end

function H.draw(r)
  heading(r)
  local free = not (r.campaign or r.match or r.drill)
  G.setColor(UI.bg)
  G.rectangle("fill",left,46,width,356,6)
  G.rectangle("fill",right,46,width,free and 220 or 356,6)
  G.setColor(UI.line)
  for y = 189, 279, 90 do
    G.rectangle("fill",left+10,y,width-20,1)
    if not free or y < 266 then G.rectangle("fill",right+10,y,width-20,1) end
  end
  status(r)
  score(r)
  text(left,411,width,F.medium,UI.muted,I.prompt("{start}"))
  text(left,427,width,F.menu,UI.mint,"Pause")
  if #r.debriefs > 0 and r.overlay ~= "debrief" then
    text(right,411,width,F.medium,UI.muted,I.prompt("{select}"))
    text(right,427,width,F.menu,UI.mint,"Debrief")
  end
end

function H.pause(r)
  G.setColor(UI.bg)
  G.rectangle("fill",0,0,640,480)
  if r.pause.view == "summary" then return r:draw_summary() end
  if r.pause.view == "controls" then return Controls.draw(r) end
  local items,locked = r:pause_items()
  local level = r.campaign and C.missions[r.campaign.index]
  UI.banner(r.venue.id,"Paused",level and level.name or r.venue.name)
  local spacing = #items == 7 and 38 or 42
  local top = 286-#items*spacing/2
  for i, label in ipairs(items) do
    local y,selected = top+(i-1)*spacing, i==r.pause.sel
    G.setColor(selected and UI.gold or UI.panel)
    G.rectangle("fill",42,y,556,spacing-5,5)
    y = y + (spacing-42)/2
    if selected then
      G.setColor(UI.dark)
      G.polygon("fill",57,y+11,67,y+18,57,y+25)
    end
    G.setColor(selected and UI.dark or UI.ink)
    G.setFont(F.big:getWidth(label) <= 505 and F.big or F.menu)
    G.print(label,78,y+6)
  end
  local primary = r.pause.sel == 2 and (locked and "Set by stage" or "{a} Change") or "{a} Select"
  UI.footer(primary,"{b} Resume","{select} Controls")
end

function H.finish()
  -- This decision occupies the lower third. Preserve the middle of the view,
  -- the HUD, and the last outcome in the message strip below.
  G.setColor(UI.bg)
  G.rectangle("fill",110,310,420,106,7)
  text(118,325,404,F.big,UI.gold,"Bronze earned    /    2 more for silver")
  local a, b = I.prompt("{a} Finish mission"), I.prompt("{b} Keep playing")
  local gap = 24
  local w = F.menu:getWidth(a)+24
  local x = math.floor((640-w-gap-F.menu:getWidth(b))/2)
  G.setColor(UI.gold)
  G.rectangle("fill",x,362,w,36,4)
  G.setFont(F.menu)
  G.setColor(UI.dark)
  G.print(a,x+12,370)
  G.setColor(UI.ink)
  G.print(b,x+w+gap,370)
end

return H
