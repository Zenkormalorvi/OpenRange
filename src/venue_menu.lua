-- Selection is still in data order. Changing venues only switches the
-- illustrated strip and the small block of text for the selected venue.
local B = require("ob.ballistics")
local D = require("src.data")
local Fonts = require("src.fonts")
local Prs = require("src.prs")
local U = require("src.util")
local UI = require("src.guide")
local G = love.graphics
local M = {}

local modes = { match = "MATCH", range = "RANGE DAY", drill = "WIND DRILL", field = "FIELD STAGE" }

local function describe(v)
  local dists, farthest = {}, 0
  for i, t in ipairs(v.targets) do
    dists[i] = U.metric() and string.format("%.0f", t.d * B.M_PER_YD) or tostring(t.d)
    farthest = math.max(farthest, t.d)
  end
  local wind = v.wind
  local kind = wind.switch > 0.5 and "switchy" or (wind.gust > 0.3 and "gusty" or "steady")
  return {
    rows = {
      { "Altitude", U.metric() and (v.altitude .. " m") or string.format("%.0f ft", v.altitude / B.M_PER_FT) },
      { "Latitude", string.format("%.1f°", v.latitude) },
      { "Facing", string.format("%03d°", v.azimuth) },
      { "Temperature", U.temp(v.temp[1] + 273.15) .. " to " .. U.temp(v.temp[2] + 273.15) },
      { "Wind", string.format("%.0f-%.0f %s, %s", U.speed_value(wind.speed[1] * B.MPS_PER_MPH),
        U.speed_value(wind.speed[2] * B.MPS_PER_MPH), U.speed_unit(), kind) },
      { "Plates", #v.targets .. ", out to " .. U.dist(farthest * B.M_PER_YD) },
    },
    distances = U.dist_unit() .. "    " .. table.concat(dists, ", "),
  }
end

local function match_info(app, v, prs)
  local id = app.settings.rifle
  local name = app:rifle_by_id(id).name
  local names = {}
  for i, stage in ipairs(prs and Prs.course or D.matches[v.id]) do names[i] = stage.name end
  local best
  if prs then
    local hits = app:best_prs(v.id, id)
    best = "Best hits    " .. (hits and (hits .. " / " .. Prs.rounds()) or "--")
  else
    best = "Best score    " .. (app:best_score(v.id, id) or "--")
  end
  return { stages = table.concat(names, "   /   "), best = best .. "    " .. name }
end

function M.draw(self)
  local app, v = self.app, D.venues[self.sel]
  local match = self.opts.mode == "match"
  local prs = match and self.opts.prs
  local open = app:unlocked(v)
  local mode = prs and "PRS COURSE" or modes[self.opts.mode] or "VENUE"
  UI.banner(v.id, v.name, mode .. "    /    " .. v.region)
  G.setColor(UI.muted)
  G.setFont(Fonts.medium)
  G.print("VENUES", 30, 157)
  G.printf(self.sel .. " / " .. #D.venues, 20, 157, 211, "right")
  for i, venue in ipairs(D.venues) do
    local y = 182 + (i-1)*36
    local on, locked = self.sel == i, not app:unlocked(venue)
    if on then
      G.setColor(UI.gold)
      G.rectangle("fill", 20, y, 222, 33, 4)
    end
    G.setColor(on and UI.dark or (locked and UI.muted or UI.ink))
    G.setFont(Fonts.menu)
    G.print(venue.name, 30, y+7)
    if locked then
      G.setFont(Fonts.medium)
      G.printf("LOCKED", 174, y+8, 57, "right")
    end
  end
  G.setColor(UI.line)
  G.rectangle("fill", 255, 158, 1, 255)
  G.setFont(Fonts.menu)
  if not open then
    local need = v.unlock - app:points()
    G.setColor(UI.danger)
    G.print(need .. " more career " .. (need == 1 and "point" or "points"), 30, 350)
    G.setColor(UI.muted)
    G.print(app:points() .. " / " .. v.unlock .. " pts", 30, 379)
  else
    G.setColor(UI.mint)
    G.print("Open", 30, 350)
    G.setColor(UI.muted)
    G.print(v.region, 30, 379)
  end

  -- Cache only for this trip through the picker. Settings and records
  -- cannot change while the picker is open.
  self.cards = self.cards or {}
  local card = self.cards[v.id] or describe(v)
  self.cards[v.id] = card
  for i, row in ipairs(card.rows) do
    local y = 155 + (i-1)*25
    G.setColor(UI.muted)
    G.print(row[1], 272, y)
    G.setColor(UI.ink)
    G.printf(row[2], 386, y, 232, "right")
  end
  G.setFont(Fonts.medium)
  G.setColor(UI.muted)
  G.printf(card.distances, 272, 307, 346, "left")
  if match then
    local key = prs and "prs" or "match"
    card[key] = card[key] or match_info(app, v, prs)
    G.setColor(UI.line)
    G.rectangle("fill", 272, 346, 346, 1)
    G.setColor(UI.gold)
    G.printf(card[key].stages, 272, 353, 346, "left")
    G.setColor(UI.mint)
    G.print(card[key].best, 272, 397)
  end
  local change = match and (prs and "Left/right  Match" or "Left/right  PRS course") or nil
  UI.footer(open and "{a} Start" or "{move} Browse", "{b} Back", change)
end

return M
