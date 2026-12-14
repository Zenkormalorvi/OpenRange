-- One Tour receipt. The checks show the whole postcard, even on a missed replay.
local Fonts = require("src.fonts")
local Shop = require("src.shop")
local UI = require("src.guide")
local G = love.graphics
local M = {}

local function outcome(r)
  local title = "Match complete"
  if r.stop then
    local status = not r.ok and " missed" or (r.fresh and " cleared" or " cleared again")
    title = r.stop.name .. status
  end
  local points = r.reward and r.reward.points or 0
  local cash = r.reward and r.reward.money or 0
  local award = "+" .. points .. (points == 1 and " pt" or " pts") .. "     +" .. Shop.money(cash)
  -- Leave a gap even on the longest replay title with a four-digit award.
  local large = Fonts.title:getWidth(title) + Fonts.big:getWidth(award) <= 568
  local font = Fonts.big:getWidth(title) + Fonts.big:getWidth(award) <= 568 and Fonts.big or Fonts.menu
  G.setColor((r.bridge or r.ok) and UI.ink or UI.danger)
  G.setFont(large and Fonts.title or Fonts.big)
  G.print(title, 28, large and 156 or 160)
  G.setColor(points > 0 and UI.mint or UI.muted)
  G.setFont(font)
  G.print(award, 612 - font:getWidth(award), font == Fonts.big and 160 or 163)

  local score = "Score " .. r.score
  if r.stop and r.stop.mode == "prs" then score = score .. (r.score == 1 and " hit" or " hits") end
  G.setFont(Fonts.menu)
  G.setColor(UI.muted)
  G.print(score .. (r.stop and ("     /     Goal " .. r.stop.goal) or "     /     No stamp for this match"), 28, 194)
  local complete = r.card.count == #r.card.stops
  G.setColor(complete and UI.mint or UI.muted)
  local status = r.new_card and "Postcard earned" or (complete and "Postcard complete"
    or r.card.count .. " / " .. #r.card.stops .. " stamps")
  G.printf(status, 420, 194, 192, "right")
end

local function stamps(r)
  G.setColor(UI.line)
  G.rectangle("fill", 120, 253, 400, 2)
  for i, stop in ipairs(r.card.stops) do
    local x = 120 + (i - 1) * 200
    local missed = not r.ok and r.stop and r.stop.index == i
    local next_up = r.next and r.next.index == i and r.next.card == stop.card
    local color = stop.done and UI.mint or (missed and UI.danger or (next_up and UI.gold or UI.muted))
    G.setColor(color)
    G.circle("fill", x, 254, 22)
    G.setColor(UI.bg)
    G.circle("fill", x, 254, 20)
    if stop.done then
      G.setColor(UI.mint)
      G.circle("fill", x, 254, 18)
      G.setColor(UI.dark)
      G.setLineWidth(3)
      G.line(x-9, 254, x-3, 260, x+9, 248)
      G.setLineWidth(1)
    else
      G.setColor(color)
      G.setFont(Fonts.menu)
      G.printf("0" .. i, x-20, 244, 40, "center")
    end
    G.setColor(stop.done and UI.ink or color)
    G.setFont(Fonts.menu:getWidth(stop.name) <= 190 and Fonts.menu or Fonts.medium)
    G.printf(stop.name, x-95, 284, 190, "center")
  end
end

function M.draw(app, result)
  local venue = result.card.venue
  G.setColor(UI.bg)
  G.rectangle("fill", 0, 144, 640, 336)
  UI.banner(venue.id, venue.name, result.bridge and "TOUR    /    MATCH" or "TOUR    /    RESULTS")
  outcome(result)
  stamps(result)

  local y = app.storage_error and 316 or 331
  G.setFont(Fonts.menu)
  G.setColor(UI.gold)
  if result.next then
    G.print("Next stop    " .. result.next.name, 28, y)
  elseif result.action == "Earn points" or (result.bridge and not result.action) then
    G.print("Earn more in a Prairie match", 28, y)
  end
  G.setColor(UI.ink)
  G.print(result.progress, 28, y + 29)
  G.printf(result.value .. " / " .. result.max, 482, y + 29, 130, "right")
  G.setColor(UI.line)
  G.rectangle("fill", 28, y + 59, 584, 8)
  G.setColor(UI.mint)
  if result.value > 0 then G.rectangle("fill", 28, y + 59, math.floor(584 * result.value / result.max), 8) end
  if app.storage_error then
    G.setColor(UI.danger)
    G.print(app.storage_notice or "Progress not saved. Check the SD card.", 28, 396)
  end
  if result.action then UI.footer("{y} " .. result.action, "{a} Retry", "{b} Tour map")
  else UI.footer("{a} Retry", "{b} Tour map") end
end

return M
