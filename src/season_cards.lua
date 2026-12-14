-- Shared by the roster, rivalry pages, results and the next event brief.
local Fonts = require("src.fonts")
local UI = require("src.guide")
local Season = require("src.season")
local G = love.graphics
local Cards = {}
local art, faces
local ids = { voss = 0, calloway = 1, hartigan = 2, reyes = 3, sandoval = 4 }

function Cards.portrait(rival, x, y, scale)
  if not art then
    art = G.newImage("src/art/rivals.png")
    art:setFilter("nearest", "nearest")
    faces = {}
    for id, i in pairs(ids) do faces[id] = G.newQuad(40 * i, 0, 40, 40, 200, 40) end
  end
  G.setColor(1, 1, 1)
  G.draw(art, faces[rival.id], x, y, 0, scale or 1, scale or 1)
end

function Cards.text(font, color, value, x, y, right)
  G.setFont(font)
  G.setColor(color)
  if right then x = right - font:getWidth(value) end
  G.print(value, x, y)
end

function Cards.gap(name, gap)
  if gap == 0 then return "Level with " .. name .. " on season points." end
  local n = math.abs(gap)
  return (gap > 0 and "You lead " or "You trail ") .. name .. " by " .. n .. (n == 1 and " point." or " points.")
end

function Cards.tiebreak(story)
  local ahead = story.place < story.rank and "You" or story.rival.name
  if story.tiebreak == "wins" then return ahead .. (ahead == "You" and " lead" or " leads") .. " on wins." end
  if story.tiebreak == "total" then return ahead .. (ahead == "You" and " lead" or " leads") .. " on total score." end
  return "Wins and totals level. You win the tiebreak."
end

function Cards.quote(story, x, y, width)
  local msg = '"' .. story.quote .. '"'
  local font = Fonts.menu:getWidth(msg) <= width and Fonts.menu or Fonts.medium
  G.setFont(font)
  G.setColor(UI.ink)
  G.printf(msg, x, y, width, "left")
end

function Cards.standing(row, place)
  return Season.ordinal(place) .. " overall    /    " .. row.pts .. (row.pts == 1 and " pt" or " pts")
end

return Cards
