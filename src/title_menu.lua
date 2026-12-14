-- Keep one flat selection so repeated Up/Down, including wraparound,
-- still reaches the same action. Left/Right jumps between sections.
local A = require("src.audio")
local Campaign = require("src.campaign")
local D = require("src.data")
local Fonts = require("src.fonts")
local I = require("src.input")
local Season = require("src.season")
local Shop = require("src.shop")
local Tour = require("src.tour")
local UI = require("src.guide")
local Version = require("src.version")
local G = love.graphics

local Title = {}
Title.items = {
  "Campaign", "Range Day", "Match", "Season", "Wind Drill", "Field Stage", "Challenges", "Daily",
  "Rifle Workshop", "Logbook", "Wi-Fi Play",
  "Settings", "Quit",
}
local sections = { "Play", "Clubhouse", "System" }
local first = { 1, 9, 12 }
local help = {
  ["Range Day"] = "Jump into Prairie Flats or customize a session. Stay as long as you like.",
  Match = "Play five timed stages or switch to a three-stage PRS course at venue selection.",
  Season = "Face five rivals over six events. Compare results and build your record book.",
  ["Wind Drill"] = "Finish ten rounds and get a report on your consistency.",
  ["Field Stage"] = "Play a short event with five unknown distances and limited help.",
  Challenges = "Earn badges for challenges. Find records and the Tour map below the events.",
  Daily = "Chase a personal best, browse your scores or share a best-of-three Local Cup.",
  ["Rifle Workshop"] = "Manage your saved builds, browse goals or enter a shared code.",
  Logbook = "Review recent results and your career statistics.",
  ["Wi-Fi Play"] = "Host or join a game on the same network. Both players need the same version.",
  Settings = "Adjust controls, sound, scenery and the performance display.",
  Quit = "Save your progress and return to the launcher.",
}

local function section(sel)
  for i = #first, 1, -1 do if sel >= first[i] then return i end end
end

function Title.turn(self)
  local delta = I.pressed("left") and -1 or (I.pressed("right") and 1)
  if not delta then return false end
  local page = section(self.sel)
  self.last_row = self.last_row or {}
  self.last_row[page] = self.sel
  local target = (page - 1 + delta) % #sections + 1
  self.sel = self.last_row[target] or first[target]
  A.play("click", 0.3)
  return true
end

function Title.daily_venue(key)
  return D.venues[(tonumber(key) or 0) % #D.venues + 1]
end

local function preview(app, item, max_custom)
  if item == "Season" then
    local s = app.career.season
    local k = s and Season.next_event(s)
    local ev = Season.EVENTS[k or 1]
    if s and not k then return Season.EVENTS[#Season.EVENTS].venue, "Season " .. s.n .. " complete    /    View records" end
    return ev.venue, k and ("Event " .. k .. " / " .. #Season.EVENTS .. "    " .. ev.name) or "Start a new season"
  elseif item == "Daily" then
    local key = app:daily_key()
    local v = Title.daily_venue(key)
    local d = app.career.daily
    local best = type(d.best) == "table" and d.best[key]
    return v.id, v.name .. (type(best) == "number" and ("    Best " .. best .. " pts") or "    6 rounds")
  elseif item == "Challenges" then
    local earned = 0
    for _, ch in ipairs(D.challenges) do
      if app.career.badges["ch_" .. ch.id] == true then earned = earned + 1 end
    end
    return "canyon", earned .. " / " .. #D.challenges .. " challenge badges"
  elseif item == "Range Day" then
    return "prairie", "Free play"
  elseif item == "Logbook" then
    return "alpine", #app.logbook == 1 and "1 entry" or (#app.logbook .. " entries")
  elseif item == "Rifle Workshop" then
    return "alpine", #app.custom .. " / " .. max_custom .. " builds saved"
  elseif item == "Wi-Fi Play" then
    return "alpine", "Local network"
  elseif item == "Settings" or item == "Quit" then
    return "desert"
  end
  return app.settings.venue
end

local function draw_campaign(c)
  G.setFont(Fonts.title)
  G.setColor(UI.gold)
  G.print("Campaign", 262, 191)
  G.setFont(Fonts.big)
  G.setColor(UI.mint)
  G.printf(c.done .. " / " .. c.total, 468, 196, 146, "right")
  G.setFont(Fonts.menu)
  G.setColor(UI.muted)
  G.print(c.complete and "Campaign complete" or (c.chapter .. "    /    " .. D.venue_by_id(c.venue).name), 263, 230)
  G.setColor(UI.ink)
  G.print(c.complete and "Choose a mission to replay" or ("Mission " .. c.current .. "    " .. c.name), 263, 257)
  local stride = math.floor(354 / c.total)
  for i = 1, c.total do
    G.setColor(i <= c.done and UI.mint or (i == c.current and UI.gold or UI.line))
    G.rectangle("fill", 263 + (i-1)*stride, 291, stride-3, 7)
  end
end

local function draw_career(app)
  local pts, next_venue = app:points()
  for _, v in ipairs(D.venues) do
    if not app:unlocked(v) and (not next_venue or v.unlock < next_venue.unlock) then next_venue = v end
  end
  G.setColor(UI.panel)
  G.rectangle("fill", 251, 315, 369, 101, 5)
  if next_venue and not app.storage_notice then
    G.setColor(UI.line)
    G.rectangle("fill", 265, 376, 341, 5)
    G.setColor(UI.mint)
    if pts > 0 then G.rectangle("fill", 265, 376, math.floor(341 * pts / next_venue.unlock), 5) end
  end
  G.setFont(Fonts.menu)
  G.setColor(UI.ink)
  G.print(D.rank_for(pts), 265, 324)
  G.setColor(UI.gold)
  G.printf(app.settings.career_locks and Shop.money(Shop.cash(app)) or "Locks off", 455, 324, 151, "right")
  if app.storage_notice then
    G.setColor(app.storage_error and UI.danger or UI.gold)
    G.printf(app.storage_notice, 265, 354, 341, "left")
    return
  end
  G.setColor(UI.muted)
  G.print(pts .. (pts == 1 and " point" or " points"), 265, 349)
  G.setColor(UI.mint)
  if next_venue then
    local needed = next_venue.unlock - pts
    G.print(next_venue.name .. " in " .. needed .. (needed == 1 and " pt" or " pts"), 265, 387)
  else
    G.print("All venues open", 265, 387)
  end
end

function Title.draw(self)
  local app, item, page = self.app, Title.items[self.sel], section(self.sel)
  local id, status, campaign
  if item == "Campaign" then
    self.campaign = self.campaign or Campaign.status(app)
    campaign, id = self.campaign, self.campaign.venue
  else
    id, status = preview(app, item, self.MAX_CUSTOM)
  end
  if not self.tour_hint then
    local snapshot = Tour.snapshot(app)
    self.tour_hint = "{y} Tour  " .. snapshot.count .. " / 12"
    for _, card in ipairs(snapshot.cards) do
      if card.venue.id == app.settings.postcard and card.count == #card.stops then
        self.cover = card.venue.id
      end
    end
  end
  if self.cover then id = self.cover end
  UI.banner(id)
  UI.tabs(sections, page)
  local last = first[page + 1] and first[page + 1] - 1 or #Title.items
  local step = page == 1 and 28 or 32
  G.setColor(UI.line)
  G.rectangle("fill", 240, 194, 1, 222)
  G.setColor(UI.gold)
  G.rectangle("fill", 20, 194 + (self.sel - first[page]) * step, 210, step - 2, 4)
  G.setFont(Fonts.menu)
  for i = first[page], last do
    local y = 194 + (i - first[page]) * step + (step - 22) / 2
    G.setColor(i == self.sel and UI.dark or UI.ink)
    G.print(Title.items[i], 32, y)
    if i == self.sel then G.print(">", 206, y) end
  end
  G.setColor(UI.gold)
  if app.career_msg and campaign then
    G.setFont(Fonts.big)
    G.print("Career update", 262, 194)
    G.setColor(UI.ink)
    G.setFont(Fonts.medium)
    G.printf(app.career_msg.text, 262, 224, 354, "left")
    G.setColor(UI.mint)
    G.printf("Campaign    " .. campaign.done .. " / " .. campaign.total, 441, 198, 173, "right")
  elseif campaign then
    draw_campaign(campaign)
  else
    G.setFont(Fonts.title)
    G.print(item, 262, 191)
    G.setFont(Fonts.menu)
    G.setColor(UI.ink)
    G.printf(help[item], 263, 229, 351, "left")
    if status then
      G.setFont(Fonts.medium)
      G.setColor(UI.mint)
      G.print(status, 263, 292)
    end
  end
  draw_career(app)
  if campaign then
    local action = campaign.complete and "Replay" or (campaign.done > 0 and "Continue" or "Start")
    UI.footer("{a} " .. action, "{x} Quick start", self.tour_hint)
  elseif item == "Range Day" then UI.footer("{a} Quick start", "{x} Customize", self.tour_hint)
  elseif item == "Daily" then UI.footer("{a} Daily", "{x} Quick start", self.tour_hint)
  else UI.footer("{a} Select", "{move} Move", self.tour_hint) end
  G.setColor(UI.muted)
  G.setFont(Fonts.medium)
  G.printf("v" .. Version.number, 528, 446, 92, "right")
end

return Title
