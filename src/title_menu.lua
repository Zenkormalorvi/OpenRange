-- The title and its short submenus share one list and a small Back stack.
local A = require("src.audio")
local Campaign = require("src.campaign")
local D = require("src.data")
local Fonts = require("src.fonts")
local I = require("src.input")
local Modes = require("src.modes")
local Shop = require("src.shop")
local Tour = require("src.tour")
local UI = require("src.guide")
local Version = require("src.version")
local G = love.graphics
local Title = {}

Title.items = { "Campaign", "Range Day", "Competition", "Challenges", "Clubhouse", "Settings" }

local pages = {
  ["Range Day"] = {
    {"Quick Start", "Prairie Flats", quick=true},
    {"Customize", "Choose your setup", mode="range"},
    {"Wind Drill", "10 rounds", mode="drill"},
  },
  Competition = {
    {"Season", "6 events against rivals", screen="season"},
    {"Quick Match", "5 timed stages", mode="match"},
    {"PRS", "3 stages", mode="match", prs=true},
    {"Multiplayer", "Local or Wi-Fi", page="Multiplayer"},
  },
  Multiplayer = {
    {"Local Cup", "Share one handheld", daily=3},
    {"Wi-Fi Play", "Two devices", screen="versus"},
    {"Quick Play for two", "Pass the handheld", arcade=true},
  },
  Challenges = {
    {"Today's Challenge", "Daily scores and history", daily=1},
    {"Skill Challenges", #D.challenges .. " events", screen="challenges"},
    {"Field Stage", "5 targets", mode="field"},
    {"Local Cup", "Best of three", daily=3},
  },
  Clubhouse = {
    {"Workshop", "Saved builds", screen="workshop"},
    {"Logbook", "Recent results", screen="logbook"},
    {"Records and Badges", "Career bests", screen="records"},
    {"Postcard Collection", "Title landscapes", collection=true},
    {"Trophy Room", "Decor, sponsors and album", room=true},
  },
}

if not Modes.all then
  Title.items = { "Campaign", "Range Day", "Records", "Settings" }
  pages = {
    ["Range Day"] = {
      {"Quick Start", "Prairie Flats", quick=true},
      {"Choose your setup", "Any rifle", mode="range"},
    },
    Records = {
      {"Logbook", "Recent results", screen="logbook"},
      {"Records and Badges", "Career bests", screen="records"},
    },
  }
end

function Title.daily_venue(key)
  return D.venues[(tonumber(key) or 0) % #D.venues + 1]
end

function Title.count(self)
  return #(pages[self.page] or Title.items)
end

local function open(self, page)
  self.parent = { page=self.page, sel=self.sel, parent=self.parent }
  self.page, self.sel = page, 1
  A.play("click", 0.3)
end

function Title.update(self)
  local app = self.app
  if self.preview_index then
    if I.pressed("b") or I.pressed("x") or I.pressed("start") then
      self.preview_index = nil
    elseif I.pressed("left") or I.pressed("right") then
      local delta = I.pressed("left") and -1 or 1
      self.preview_index = (self.preview_index - 1 + delta) % #D.venues + 1
    else
      return
    end
    A.play("click", 0.3)
    return
  end
  if self.quitting then
    if I.pressed("b") then self.quitting = false
    elseif I.pressed("a") then love.event.quit() end
    return
  end
  if I.pressed("b") then
    local p = self.parent
    if p then
      self.page, self.sel, self.parent = p.page, p.sel, p.parent
      A.play("click", 0.3)
    else
      self.quitting = true
    end
    return
  end
  if not self.page then
    if I.pressed("x") then
      if Modes.all then return require("src.arcade").start(app) end
      local _, index = D.venue_by_id(Campaign.status(app).venue)
      self.preview_index = index
      A.play("click", 0.3)
      return
    end
    if I.pressed("y") and app.career.checkpoint then return require("src.checkpoint").resume(app) end
  end
  if not (I.pressed("a") or I.pressed("start")) then return end
  if not self.page then
    local item = Title.items[self.sel]
    if item == "Campaign" then return app:go_campaign() end
    if item == "Settings" then return app:open_settings() end
    return open(self, item)
  end

  local row = pages[self.page][self.sel]
  if row.page then return open(self, row.page) end
  if row.quick then
    return app:start_range("range", D.rifle_by_id("308"), D.venue_by_id("prairie"),
      { welcome = not app.career.range_intro_done })
  end
  -- Restore the same list and row on Back from a picker or activity menu.
  app.menu_parent = self
  if row.arcade then return require("src.arcade").pair(app) end
  if row.room then return app:set_scene(require("src.clubroom").new(app)) end
  if row.daily then return app:go_daily(row.daily) end
  if row.collection then return app:go_postcards() end
  if row.mode then
    app:set_scene(self.new(app, "rifle", {mode=row.mode, prs=row.prs}))
  else
    app:set_scene(self.new(app, row.screen))
  end
end

local function center(font, color, label, y)
  G.setColor(color)
  G.setFont(font)
  G.printf(label, 20, y, 600, "center")
end

local function campaign(self)
  if self.campaign then return self.campaign end
  local c = Campaign.status(self.app)
  c.label = (c.complete and "Replay" or (c.done > 0 and "Continue" or "Start")) .. " Campaign"
  c.progress = c.complete and ("Campaign complete    /    " .. c.total .. " of " .. c.total) or
    string.format("Chapter %d    /    Mission %d of %d    /    %s",
      Campaign.missions[c.current].chapter, c.current, c.total, c.name)
  self.campaign = c
  return c
end

local function badge()
  G.setColor(UI.gold)
  G.rectangle("fill", 515, 16, 103, 30, 5)
  G.setColor(UI.dark)
  G.setFont(Fonts.menu)
  G.printf("v" .. Version.number, 515, 21, 103, "center")
end

local function preview(self)
  local i = self.preview_index
  local v = D.venues[i]
  G.setFont(Fonts.big)
  G.setColor(UI.gold)
  G.print("OPEN RANGE", 22, 18)
  G.setColor(UI.muted)
  G.print("/   Range preview", 172, 18)
  badge()

  -- Frame the right side of the original pixel art, where the landmarks sit.
  UI.landscape(v.id, -320, 62, 3)
  G.setColor(UI.gold)
  G.rectangle("fill", 0, 278, 640, 3)
  G.setColor(UI.ink)
  G.setFont(Fonts.banner)
  G.print(v.name, 22, 293)
  G.setFont(Fonts.big)
  G.setColor(UI.mint)
  G.print(v.region, 24, 342)
  G.setFont(Fonts.menu)
  G.setColor(UI.muted)
  G.printf(string.format("%02d  /  %02d", i, #D.venues), 400, 309, 216, "right")
  G.printf(self.app:unlocked(v) and "Available" or ("Unlock at " .. v.unlock .. " pts"),
    360, 346, 256, "right")
  for j = 1, #D.venues do
    G.setColor(i == j and UI.gold or UI.line)
    G.rectangle("fill", 22 + (j-1)*150, 392, 144, i == j and 8 or 4)
  end
  UI.footer("{b} Back", "Left / Right   Browse")
end

local function home(self)
  local app, c = self.app, campaign(self)
  if not self.cover then
    self.cover = c.venue
    local pin = app.settings.postcard
    if Modes.all and pin and pin ~= "" then
      for _, card in ipairs(Tour.snapshot(app).cards) do
        if card.venue.id == pin and card.count == #card.stops then self.cover = pin end
      end
    end
  end
  UI.banner(self.cover, nil, "")
  if self.quitting then
    center(Fonts.title, UI.gold, "Quit Open Range?", 231)
    center(Fonts.menu, UI.ink, "Save progress and return to the launcher.", 281)
    if app.storage_error then center(Fonts.menu, UI.danger, app.storage_notice, 344) end
    UI.footer("{a} Quit", "{b} Cancel")
    return
  end
  local few = #Title.items < 6
  for i, item in ipairs(Title.items) do
    local y, on = (few and 169 or 157) + (i-1)*(few and 50 or 36), self.sel == i
    if on then
      G.setColor(UI.gold)
      G.rectangle("fill", 146, y, 348, 34, 5)
      G.setColor(UI.dark)
      G.polygon("fill", 164, y+10, 174, y+17, 164, y+24)
    end
    center(Fonts.big, on and UI.dark or UI.ink, i==1 and c.label or item, y+5)
  end
  local checkpoint = app.career.checkpoint
  local notice = app.storage_notice or app.career_msg or checkpoint
  -- News first, for its few seconds. The saved match stays until it is used.
  center(Fonts.menu, UI.mint, c.progress, notice and 377 or 389)
  if app.storage_notice then
    center(Fonts.menu, app.storage_error and UI.danger or UI.gold, app.storage_notice, 401)
  elseif app.career_msg then
    center(Fonts.menu, UI.muted, app.career_msg.summary, 401)
  elseif checkpoint then
    local title = checkpoint.mission and Campaign.missions[checkpoint.mission].name
        or (checkpoint.mode=="prs" and "PRS" or "Quick Match")
    center(Fonts.menu, UI.gold, I.prompt("{y} Resume   /   ") .. title .. "   /   "
      .. D.venue_by_id(checkpoint.venue).name .. "   /   Stage " .. checkpoint.next, 401)
  end
  if Modes.all then UI.footer("{a} Select", "{x} Quick Play", "{b} Quit")
  else
    badge()
    UI.footer("{a} Select", "{x} Preview", "{b} Quit")
    return
  end
  G.setColor(UI.muted)
  G.setFont(Fonts.medium)
  G.printf("v" .. Version.number, 528, 446, 92, "right")
end

function Title.draw(self)
  if self.preview_index then return preview(self) end
  if not self.page then return home(self) end
  local app, rows = self.app, pages[self.page]
  UI.banner(app.settings.venue, self.page, "OPEN RANGE")
  local top = #rows == 5 and 155 or 276 - #rows * 26
  local gap = #rows == 5 and 48 or 52
  for i, row in ipairs(rows) do
    local on, y = self.sel == i, top + (i-1)*gap
    G.setColor(on and UI.gold or UI.panel)
    G.rectangle("fill", 48, y, 544, 46, 5)
    G.setColor(on and UI.dark or UI.ink)
    G.setFont(Fonts.big)
    G.print(row[1], 66, y+11)
    G.setColor(on and UI.dark or UI.muted)
    G.setFont(Fonts.menu)
    G.printf(row[2], 313, y+14, 260, "right")
  end
  if self.page == "Clubhouse" or self.page == "Records" then
    center(Fonts.menu, UI.mint, D.rank_for(app:points()) .. "    /    " .. app:points()
      .. " pts" .. (Modes.all and "    /    " .. Shop.money(Shop.cash(app)) or ""), 398)
  end
  UI.footer("{a} Select", "{b} Back")
end

return Title
