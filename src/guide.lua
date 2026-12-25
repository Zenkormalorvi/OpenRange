-- Shared 640x480 menu framing. One nearest-filtered texture for the four
-- landscapes and the title lettering. No per-frame image or canvas work.
local Fonts = require("src.fonts")
local I = require("src.input")
local G = love.graphics
local UI = {
  bg = {0.075, 0.145, 0.145}, panel = {0.12, 0.21, 0.205}, line = {0.24, 0.34, 0.31},
  ink = {1, 0.96, 0.83}, muted = {0.72, 0.81, 0.77}, dark = {0.06, 0.15, 0.14},
  gold = {1, 0.79, 0.38}, mint = {0.55, 0.88, 0.72}, danger = {1, 0.65, 0.48},
}

local atlas, logo
local strips = {}
local function load_art()
  atlas = G.newImage("src/art/venues.png")
  atlas:setFilter("nearest", "nearest")
  for i, id in ipairs({ "prairie", "canyon", "desert", "alpine" }) do
    strips[id] = G.newQuad(0, (i - 1) * 72, 320, 72, 320, 312)
  end
  logo = G.newQuad(0, 288, 154, 24, 320, 312)
end

function UI.landscape(id,x,y,scale)
  if not atlas then load_art() end
  G.setColor(1,1,1)
  G.draw(atlas, strips[id] or strips.prairie,x,y,0,scale or 1,scale or 1)
end

function UI.banner(id, title, kicker)
  if not atlas then load_art() end
  G.setColor(1, 1, 1)
  G.draw(atlas, strips[id] or strips.prairie, 0, 0, 0, 2, 2)
  if not title then G.draw(atlas, logo, 22, 36, 0, 2, 2) end
  G.setColor(UI.dark)
  G.setFont(Fonts.medium)
  G.print(kicker or "Powered by OpenBallistics", 23, 16)
  if title then
    G.setFont(Fonts.banner:getWidth(title) <= 352 and Fonts.banner or Fonts.title)
    G.print(title, 21, 34)
  end
end

-- Left and right turn the page. The underline also marks the selected page
-- for players who cannot easily distinguish the two text colors.
function UI.tabs(names, active, shoulders)
  local width = 564 / #names
  G.setColor(UI.panel)
  G.rectangle("fill", 0, 144, 640, 38)
  G.setColor(UI.gold)
  G.rectangle("fill", 38 + (active - 1) * width, 179, width, 3)
  G.setFont(Fonts.menu)
  if shoulders then
    G.printf(I.prompt("{zoomout}"), 0, 152, 38, "center")
    G.printf(I.prompt("{zoomin}"), 602, 152, 38, "center")
  else
    G.polygon("fill", 14, 163, 23, 157, 23, 169)
    G.polygon("fill", 626, 163, 617, 157, 617, 169)
  end
  for i, name in ipairs(names) do
    G.setColor(i == active and UI.gold or UI.muted)
    G.printf(name, 38 + (i - 1) * width, 152, width, "center")
  end
end

local function span(font, text)
  return text and font:getWidth(text) + 24 or 0
end

function UI.footer(primary, secondary, third)
  G.setColor(UI.line)
  G.rectangle("fill", 20, 428, 600, 1)
  local a, b = I.prompt(primary), secondary and I.prompt(secondary)
  local c = third and I.prompt(third)
  local font = Fonts.menu
  if span(font, a) + span(font, b) + span(font, c) > 600 then font = Fonts.medium end
  local w = span(font, a)
  G.setColor(UI.gold)
  G.rectangle("fill", 20, 437, w, 34, 4)
  local y = 454 - math.floor(font:getHeight() / 2)
  G.setFont(font)
  G.setColor(UI.dark)
  G.print(a, 32, y)
  G.setColor(UI.ink)
  if b then G.print(b, 44 + w, y) end
  G.setColor(UI.muted)
  if c then G.print(c, 44 + w + span(font, b), y) end
end

return UI
