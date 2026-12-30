-- One screen-space objective badge for the current Campaign step.
-- Use the same colors and type at the edge and over the visible object.
local Fonts = require("src.fonts")
local G = love.graphics
local M = {}
local gold, ink = {1, 0.81, 0.18}, {0.045, 0.09, 0.10}
local floor, abs, min, max = math.floor, math.abs, math.min, math.max

local function badge(x, y, n)
  local font, text = Fonts.menu, "T" .. n
  local width = font:getWidth(text)
  local half = max(19, math.ceil(width / 2) + 7)
  -- Keep the tag off both side panels even at the horizontal extremes.
  x = floor(max(108 + half, min(532 - half, x)) + 0.5)
  y = floor(y + 0.5)
  G.setColor(ink)
  G.rectangle("fill", x-half-2, y-14, 2*half+4, 28, 5)
  G.setColor(gold)
  G.rectangle("fill", x-half, y-12, 2*half, 24, 4)
  G.setColor(ink)
  G.setFont(font)
  G.print(text, x-floor(width/2), y-floor(font:getHeight()/2))
end

local function corners(x, y, w, h)
  for i=-1,1,2 do
    for j=-1,1,2 do
      local l, t = x + i*w, y + j*h
      -- Omit corners that would sit on a panel or the status strip.
      if l >= 100 and l <= 540 and t >= 35 and t <= 454 and
          (t <= 428 or abs(l-320) > 60) then
        G.line(l-i*8, t, l, t, l, t-j*8)
      end
    end
  end
end

-- Two chevrons share a direction. Only the outer one moves, so the
-- number stays easy to read. Leave the bottom status strip unobstructed.
local function pointer(cx, cy, r, dx, dy, number, time)
  local dist = r - 14
  if dy > 0 then dist = min(dist, (r-42)/dy) end
  local pulse = 2 + 2*math.sin(time*5)
  -- Mask the thick reticle posts behind the two chevrons.
  G.setColor(ink)
  G.circle("fill", cx+dx*(dist-10), cy+dy*(dist-10), 19)
  for i=0,1 do
    local offset = dist - 12 + i*(12+pulse)
    local x, y = cx + dx*offset, cy + dy*offset
    local bx, by = x - 10*dx, y - 10*dy
    G.setLineWidth(9)
    G.setColor(ink)
    G.line(bx-11*dy, by+11*dx, x, y, bx+11*dy, by-11*dx)
    G.setLineWidth(5)
    G.setColor(gold)
    G.line(bx-11*dy, by+11*dx, x, y, bx+11*dy, by-11*dx)
  end
  -- Keep the number clear of the crosshair without changing arrow direction.
  local x, y = dx*(dist-54), dy*(dist-54)
  if abs(y) < 24 then y = -24 end
  if abs(x) < 32 then x = 32 end
  badge(cx+x, cy+y, number)
end

function M.draw(cx, cy, r, x, y, w, h, number, time)
  local font = G.getFont()
  local dx, dy = x-cx, y-cy
  local d2 = dx*dx+dy*dy
  if d2 > (r-6)^2 or (abs(dx)<58 and dy>r-34) then
    local length = math.sqrt(d2)
    pointer(cx, cy, r, dx/length, dy/length, number, time)
  else
    -- Outline the outside only. The open corners leave the artwork clear.
    local hw, hh = max(12, math.ceil(w/2)+5), max(12, math.ceil(h/2)+5)
    x, y = floor(x+0.5), floor(y+0.5)
    G.setLineWidth(5)
    G.setColor(ink)
    corners(x,y,hw,hh)
    G.setLineWidth(3)
    G.setColor(gold)
    corners(x,y,hw,hh)
    local tagY = y-hh-20
    -- Flip the number below the brackets if it would obscure the center.
    if tagY < 50 or (abs(dx)<40 and abs(tagY-cy)<22 and y+hh+36<428) then
      tagY = y+hh+20
    end
    local tagX = abs(dx) < 32 and cx+32 or x
    badge(tagX, tagY, number)
  end
  G.setLineWidth(1)
  G.setFont(font)
end

return M
