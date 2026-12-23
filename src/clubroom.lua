-- The club keeps dated firsts, cosmetic choices and one-time sponsor receipts.
-- Cash stays in the existing shop. The room never changes scores or unlocks.
local A = require("src.audio")
local Book = require("src.season_book")
local Campaign = require("src.campaign")
local F = require("src.fonts")
local History = require("src.daily_history")
local I = require("src.input")
local Shop = require("src.shop")
local Tour = require("src.tour")
local U = require("src.util")
local UI = require("src.guide")
local G = love.graphics

local Room = {}
Room.__index = Room

local function photo(key, title, venue, goal, caption)
  return {key=key, title=title, venue=venue, goal=goal, caption=caption}
end

local pages = {
  photo("first", "First day out", "prairie", "Finish First Day in Campaign.", "Your first medal. Plenty of room on the shelf."),
  photo("prairie", "Prairie Open", "prairie", "Clear Chapter 1 in Campaign.", "The sun went down just as they called your name."),
  photo("canyon", "Canyon Classic", "canyon", "Clear Chapter 2 in Campaign.", "Someone tied your ribbon to the old bridge."),
  photo("alpine", "Summit Cup", "alpine", "Clear Chapter 3 in Campaign.", "Snow on the podium and a long drive home."),
  photo("desert", "Desert Open", "desert", "Clear all four chapters in Campaign.", "From Prairie Flats to the finals. You made it."),
  photo("champion", "Season champion", "canyon", "Place first overall in a Season.", "Your name is on the championship cup."),
  photo("season", "Full season", "canyon", "Finish a Season in Competition.", "Six events, five rivals and a new page in the record book."),
  photo("card", "Wish you were here", "prairie", "Complete a venue postcard.", "A whole landscape in your pocket."),
  photo("weekly", "Cup week", "desert", "Win a weekly cup in Quick Play.", "A week to remember. The cup is yours."),
  photo("gold", "All gold", "alpine", "Earn all 16 gold Campaign medals.", "Every mission, every gold. What a run."),
}
local milestones = {}
for _, page in ipairs(pages) do milestones[page.key] = page end
local trophies = {milestones.prairie,milestones.canyon,milestones.alpine,milestones.desert,milestones.champion}

local decor = {
  { key="rug", name="Woven rug", cost=40, desc="A handwoven runner for the hearth." },
  { key="fern", name="Hanging fern", cost=80, desc="A little green beside the cabin window." },
  { key="radio", name="Vintage radio", cost=120, desc="A walnut cabinet with brass dials." },
  { key="lamp", name="Railway lantern", cost=160, desc="Amber glass for the reading corner." },
  { key="quilt", name="Patchwork throw", sponsor="Prairie Textiles", page=milestones.first, pay=60 },
  { key="flag", name="Club pennant", sponsor="Summit Athletics", page=milestones.prairie, pay=100 },
  { key="clock", name="Brass clock", sponsor="Red Rock Clocks", page=milestones.card, pay=180 },
  { key="cat", name="Ginger the cat", sponsor="Pine Ridge Rescue", page=milestones.season, pay=240 },
}
local tabs = { "Trophies", "Decor", "Sponsors", "Album" }
local function safe(value) return type(value)=="table" and value or {} end

local function clean(value)
  local data = safe(value)
  local owned, placed, deals, dates = safe(data.owned), safe(data.placed), safe(data.deals), safe(data.dates)
  local out = {owned={}, placed={}, deals={}, dates={}}
  for _, item in ipairs(decor) do
    local key = item.key
    if item.cost then
      if owned[key] == true then out.owned[key] = true end
    elseif deals[key]=="signed" or deals[key]=="paid" then
      out.deals[key] = deals[key]
    end
    if placed[key]==true then out.placed[key] = true end
  end
  for _, page in ipairs(pages) do
    local stamp = dates[page.key]
    if stamp=="legacy" or History.previous(stamp) then out.dates[page.key] = stamp end
  end
  return out
end

-- Record milestones at the regular save boundary, even for players who
-- haven't opened this room. Never invent dates for older achievements.
function Room.sync(app, loading)
  local c = app.career
  local room = clean(c.clubroom)
  c.clubroom = room
  local d = room.dates
  local function record(key, earned)
    if earned and not d[key] then
      local today = not loading and app:daily_key()
      d[key] = History.previous(today) and today or "legacy"
    end
  end
  local best = Campaign.sanitize(c.campaign) or {}
  local cleared, gold = 0, 0
  for i, score in ipairs(best) do
    local grade = Campaign.grade(Campaign.missions[i],score)
    if grade > 0 then cleared = i end
    if grade == 3 then gold = gold + 1 end
  end
  record("first", cleared > 0)
  for i=1,4 do record(trophies[i].key, cleared >= i*4) end
  record("gold", gold == #Campaign.missions)
  if not d.season or not d.champion then
    local results = Book.rows(c)
    record("season", #results > 0)
    record("champion", U.valid_score(c.titles) and c.titles > 0 or safe(c.badges).champion==true)
    for _, row in ipairs(results) do record("champion", row.place==1) end
  end
  if not d.card then record("card", Tour.snapshot(app).collected > 0) end
  local cups = safe(c.arcade).cups
  record("weekly", U.valid_score(cups) and cups > 0)
  return cleared
end

local function available(app, item)
  local room = app.career.clubroom
  if item.cost then return room.owned[item.key] or app.settings.career_locks == false end
  return room.deals[item.key] == "paid"
end

local function signed_goal(room, item)
  return room.dates[item.page.key] ~= nil
end

function Room.new(app)
  local cleared = Room.sync(app)
  local self = setmetatable({app=app, screen="clubroom", index={1,1,1,1}, tab=1, elapsed=0,
    photos=0, cleared=cleared, awards=0},Room)
  local room = app.career.clubroom
  local newest = ""
  for i,page in ipairs(pages) do
    local key = room.dates[page.key]
    if key then
      self.photos = self.photos+1
      if self.photos==1 then self.index[4] = i end
      if key~="legacy" and key >= newest then newest, self.index[4] = key, i end
    end
  end
  for n,page in ipairs(trophies) do
    if room.dates[page.key] then
      self.awards = self.awards+1
      self.index[1] = n
    end
  end
  for n=1,4 do
    local gift = decor[n+4]
    if room.deals[gift.key] ~= "paid" and signed_goal(room,gift) then
      self.index[3]=n
      break
    end
  end
  return self
end

local function change(self, item, message, alter)
  local app = self.app
  local before, balance = app.career.clubroom, Shop.cash(app)
  -- Commit the cash change and its receipt in the same verified write.
  app.career.clubroom = clean(before)
  alter(app.career.clubroom,item.key,app.career.shop)
  if not app:save() then
    app.career.clubroom, app.career.shop.cash = before, balance
    self.note = "Could not save. Your balance is unchanged."
    return
  end
  self.note = message
  A.play("click",0.6,1.25)
end

local function decorate(self, n)
  local app, item = self.app, decor[n]
  if available(app,item) then
    local place = not app.career.clubroom.placed[item.key]
    local message = place and "On display." or "Stored in your collection."
    if item.key=="cat" then message = place and "Ginger has settled by the fire." or "Ginger went out for a walk." end
    change(self,item,message,function(room,k)
      room.placed[k] = place or nil
    end)
  elseif item.sponsor then
    self.tab, self.index[3] = 3, n-4
  elseif Shop.cash(app)<item.cost then
    self.note = "Earn more cash in events or collect a sponsor reward."
  elseif not self.confirm then
    self.confirm = true
  else
    self.confirm = nil
    change(self,item,"Purchased and on display.",function(room,k,shop)
      shop.cash = shop.cash-item.cost
      room.owned[k], room.placed[k] = true,true
    end)
  end
end

local function respond(self, n)
  local room, gift = self.app.career.clubroom, decor[n+4]
  local status = room.deals[gift.key]
  if status=="paid" then
    self.tab, self.index[2] = 2, n+4
  elseif not status then
    change(self,gift,signed_goal(room,gift) and "Signed. Your reward is ready." or "Signed. Return when the goal is complete.",
      function(data,k) data.deals[k]="signed" end)
  elseif signed_goal(room,gift) then
    change(self,gift,"Received "..Shop.money(gift.pay).." and "..gift.name..".",function(data,k,shop)
      data.deals[k], data.placed[k] = "paid",true
      shop.cash = shop.cash + gift.pay
    end)
  else
    self.note = "Your invitation stays open until you finish."
  end
end

local counts = {5,#decor,4,#pages}
function Room:update(dt)
  self.elapsed = self.elapsed+dt
  if I.pressed("b") then
    if self.confirm then self.confirm=nil; return end
    return self.app:back_menu()
  end
  local tab = self.tab
  local n = self.index[tab]
  local turn = I.pressed("right") and 1 or (I.pressed("left") and -1)
  local step = (I.pressed("down") or I.pressed("zoomin")) and 1 or
    ((I.pressed("up") or I.pressed("zoomout")) and -1)
  if I.pressed("a") then
    self.note = nil
    if tab==2 then return decorate(self,n) end
    if tab==3 then return respond(self,n) end
    step = 1
  end
  if self.confirm then return end
  if turn or step then
    self.note = nil
    if turn then self.tab = (tab-1+turn) % #tabs + 1
    else self.index[tab] = (n-1+step) % counts[tab]+1 end
    A.play("click",0.3)
  end
end

local atlas, frames
local layout = {
  base={0,0,320,96, 0,0}, rug={0,192,132,12, 132,84}, fern={0,96,36,48, 0,5},
  radio={80,96,24,15, 11,42}, lamp={160,96,20,26, 268,31}, quilt={240,96,21,24, 72,62},
  flag={0,144,23,31, 269,8}, clock={80,144,20,20, 113,13}, cat={160,144,51,25, 231,68},
}
for i=1,5 do layout["cup"..i] = {160+(i-1)*24,192,24,24,136+(i-1)*22,7} end
for i=0,3 do layout["fire"..i] = {i*56,212,56,44,165,32} end

local function sprite(id,x,y,shade)
  if not frames then
    atlas = G.newImage("src/art/clubroom.png")
    atlas:setFilter("nearest","nearest")
    frames = {}
    for name, v in pairs(layout) do frames[name]=G.newQuad(v[1],v[2],v[3],v[4],320,256) end
  end
  local v = layout[id]
  G.setColor(shade or 1,shade or 1,shade or 1)
  G.draw(atlas,frames[id],x or v[5]*2,y or v[6]*2,0,2,2)
end

-- A chapter trophy (1 to 4) for the Records screen. Dark until it is won.
function Room.cup(n,x,y,won) sprite("cup"..n,x,y,not won and 0.22 or nil) end

local function cabin(self,n)
  local app = self.app
  local room = app.career.clubroom
  sprite("base")
  sprite("fire"..(math.floor(self.elapsed*5)%4))
  for i=1,5 do
    if room.dates[trophies[i].key] then sprite("cup"..i) end
  end
  for i,item in ipairs(decor) do
    -- An unowned piece in Decor is only a preview.
    if available(app,item) and room.placed[item.key] or
       (self.tab==2 and i==n and not available(app,item)) then sprite(item.key) end
  end
  if self.tab==1 then
    local x = 296+44*(n-1)
    G.setColor(UI.gold)
    G.polygon("fill",x-7,77,x+7,77,x,70)
    local age = self.elapsed % 2.5
    if room.dates[trophies[n].key] and age < .6 then
      local half = 2 * math.floor(4*math.sin(math.pi*age/.6))
      if half>0 then
        G.setColor(1,1,.8)
        G.rectangle("fill",x-12-half,16,half*2,2)
        G.rectangle("fill",x-13,17-half,2,half*2)
      end
    end
  end
end

local function text(font, ink, s, x, y, right)
  G.setColor(ink)
  G.setFont(font)
  if right then x=right-font:getWidth(s) end
  G.print(s,x,y)
end

local months = {"Jan","Feb","Mar","Apr","May","Jun","Jul","Aug","Sep","Oct","Nov","Dec"}
local function date(key)
  if not key then return "Not yet earned" end
  if key=="legacy" then return "Earlier career" end
  return key:sub(7,8).." "..months[tonumber(key:sub(5,6))].." "..key:sub(1,4)
end

local function trophy(self,n)
  local page = trophies[n]
  local stamp = self.app.career.clubroom.dates[page.key]
  text(F.title,UI.ink,page.title,25,274)
  text(F.menu,UI.mint,date(stamp),0,281,612)
  text(F.menu,UI.ink,stamp and page.caption or page.goal,26,318)
  if n<=4 then
    local complete = math.min(4,math.max(0,self.cleared-4*(n-1)))
    for i=1,4 do
      G.setColor(complete>=i and UI.gold or UI.line)
      G.rectangle("fill",26+145*(i-1),360,139,6,2)
    end
    text(F.menu,UI.muted,Campaign.chapters[n].."    /    "..complete.." of 4 missions",26,388)
  else
    text(F.menu,UI.muted,stamp and "Your championship cup stays here between seasons."
      or "Enter a season in Competition.",26,388)
  end
  return "{a} Next trophy"
end

local function decorate_page(self,n)
  local item, room = decor[n],self.app.career.clubroom
  local canDisplay = available(self.app,item)
  local status = canDisplay and (room.placed[item.key] and "On display" or "In storage") or "Preview"
  local detail = item.desc or ("A gift from "..item.sponsor..".")
  local hint = item.cost and ("Price    "..Shop.money(item.cost)) or ("Earn from "..item.sponsor)
  if item.key=="cat" and canDisplay then
    status = room.placed.cat and "By the fire" or "Out exploring"
    hint = "Ginger likes the warmest seat in the house."
  end
  text(F.title,UI.ink,item.name,25,274)
  text(F.menu,UI.mint,status,0,281,612)
  if self.confirm then
    text(F.big,UI.gold,"Buy for "..Shop.money(item.cost).." from your career budget?",26,320)
    text(F.menu,UI.muted,"Balance after purchase    "..Shop.money(Shop.cash(self.app)-item.cost),26,388)
    return "{a} Confirm purchase"
  end
  text(F.menu,UI.ink,detail,26,318)
  if item.cost and not self.app.settings.career_locks and not room.owned[item.key] then
    hint = "Free display while career locks are off."
  elseif canDisplay and item.key~="cat" then hint = "You can put this away or display it any time." end
  text(F.menu,UI.muted,self.note or hint,26,388)
  if canDisplay and item.key=="cat" then return room.placed.cat and "{a} Let out" or "{a} Call Ginger" end
  return canDisplay and (room.placed[item.key] and "{a} Put away" or "{a} Display")
    or (item.cost and "{a} Buy" or "{a} View sponsor")
end

local function sponsor_page(self,n)
  local gift,room = decor[n+4],self.app.career.clubroom
  local status = room.deals[gift.key]
  local met = signed_goal(room,gift)
  local label = status=="paid" and "Collected" or (status and (met and "Ready" or "Signed") or "Invitation")
  text(F.title,UI.ink,gift.sponsor,25,274)
  text(F.menu,UI.mint,label,0,281,612)
  text(F.menu,UI.ink,gift.page.goal..(met and "    /    Complete" or ""),26,315)
  text(F.menu,UI.gold,"Reward    "..Shop.money(gift.pay).."  +  "..gift.name,26,345)
  local hint = status=="paid" and "Your gift is in Decor." or "Sign any invitation. Past achievements count."
  if status=="signed" then hint=met and "Collect your one-time reward." or "Return here to collect once you finish." end
  text(F.menu,UI.muted,self.note or hint,26,388)
  if status=="paid" then return "{a} View gift" end
  if not status then return "{a} Sign" end
  return met and "{a} Collect" or "{a} Check"
end

local function album(self,n)
  local page = pages[n]
  local stamp = self.app.career.clubroom.dates[page.key]
  text(F.title,UI.ink,page.title,25,274)
  text(F.menu,UI.ink,stamp and page.caption or page.goal,26,318)
  -- The full strip doubles as a guide to the next unfilled pages.
  for i, milestone in ipairs(pages) do
    local earned = self.app.career.clubroom.dates[milestone.key]
    G.setColor(i==n and UI.gold or earned and UI.mint or UI.line)
    G.rectangle("fill",26+58*(i-1),360,53,6,2)
    if i==n then G.polygon("fill",47+58*(i-1),372,57+58*(i-1),372,52+58*(i-1),366) end
  end
  text(F.menu,UI.muted,stamp and "Goal met    /    "..page.goal or "Complete the goal to add this picture.",26,388)
  return "{a} Next page"
end

local views = {trophy,decorate_page,sponsor_page,album}
function Room:draw()
  local tab,n = self.tab,self.index[self.tab]
  G.setColor(UI.bg)
  G.rectangle("fill",0,0,640,480)
  local right = Shop.money(Shop.cash(self.app))
  if tab==4 then
    local page = pages[n]
    local earned = self.app.career.clubroom.dates[page.key]
    G.push()
    G.scale(2,2)
    UI.landscape(page.venue,0,0)
    G.pop()
    if earned then
      G.setColor(UI.ink)
      G.rectangle("fill",0,144,640,48)
      for i,cup in ipairs(trophies) do
        if page==cup then
          G.setColor(UI.ink)
          G.rectangle("fill",548,94,64,64,4)
          G.setColor(UI.dark)
          G.rectangle("fill",552,98,56,56,3)
          sprite("cup"..i,556,102)
        end
      end
      text(F.menu,UI.dark,"OPEN RANGE    /    CAREER ALBUM",25,158)
      text(F.menu,UI.dark,date(earned),0,158,612)
    else
      G.setColor(.03,.09,.09,.81)
      G.rectangle("fill",0,0,640,144)
      text(F.title,UI.ink,"Photo pending",225,56)
      text(F.menu,UI.muted,"OPEN RANGE    /    CAREER ALBUM",25,158)
    end
    right = self.photos.." / "..#pages.." photos"
  else
    cabin(self,n)
    if tab==1 then right=self.awards.." / 5 trophies" end
  end
  G.push()
  G.translate(0,48)
  UI.tabs(tabs,tab)
  G.pop()
  text(F.menu,UI.gold,string.upper(tabs[tab]).."    /    "..n.." of "..counts[tab],26,242)
  text(F.menu,UI.mint,right,0,242,612)
  local action = views[tab](self,n)
  if self.app.storage_error then
    G.setColor(UI.bg)
    G.rectangle("fill",0,385,640,40)
    text(F.menu,UI.danger,self.app.storage_notice or "Progress not saved.",26,388)
  end
  if self.confirm then UI.footer(action,"{b} Cancel")
  else UI.footer(action,"{b} Back","Up/down    Browse") end
end

return Room
