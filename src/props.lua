-- src/props.lua: what you are resting on in a PRS stage, seen through the
-- bottom (and for the barricade, the top) of the scope picture. Near things
-- are out of focus, so they are drawn a little see-through: a target held
-- over still shows. Coordinates are screen pixels around the scope circle
-- (centre 320, 244, radius 216); the scope's mask clips whatever sticks out.
--
-- All shapes are built once, when the file is loaded, so drawing a prop
-- allocates nothing.
local G = love.graphics

local Props = {}

local sin, cos, floor = math.sin, math.cos, math.floor

-- Shape lists, by position id.
local shapes = {}
local cur

local function color(r, g, b, a) return { r, g, b, a or 0.86 } end

local WOOD = color(0.47, 0.33, 0.19)
local WOOD_LIT = color(0.62, 0.46, 0.28)
local WOOD_DARK = color(0.25, 0.17, 0.10)
local WOOD_FAR = color(0.36, 0.26, 0.16, 0.7)
local BLUR = color(0.14, 0.10, 0.07, 0.28)
local TILE = color(0.55, 0.25, 0.18)
local TILE_DARK = color(0.31, 0.13, 0.10)
local TILE_LIT = color(0.70, 0.38, 0.28)
local BRICK = color(0.52, 0.30, 0.24)
local MORTAR = color(0.72, 0.68, 0.62, 0.7)
local RUST = color(0.40, 0.23, 0.14)
local RUST_DARK = color(0.20, 0.12, 0.09)
local RUST_LIT = color(0.58, 0.36, 0.22)
local RUBBER = color(0.12, 0.12, 0.13, 0.9)
local RUBBER_LIT = color(0.31, 0.31, 0.33, 0.9)
local HOLE = color(0.02, 0.02, 0.02, 0.9)
local ROPE = color(0.70, 0.58, 0.36, 0.92)
local ROPE_DARK = color(0.38, 0.29, 0.16, 0.9)
local STRAP = color(0.25, 0.30, 0.18, 0.9)
local GRASS = color(0.40, 0.47, 0.19, 0.8)
local GRASS_LIT = color(0.62, 0.64, 0.30, 0.75)
local MAT = color(0.27, 0.29, 0.21)

-- Shapes added while `above` is set hang over the view, and leave upward
-- when you move; the rest drop away below.
local above = false
local function add(s)
  s.up = above
  cur[#cur + 1] = s
end
local function poly(c, ...) add({ k = "p", c = c, pts = { ... } }) end
local function line(c, width, ...) add({ k = "l", c = c, w = width, pts = { ... } }) end
local function oval(c, x, y, rx, ry) add({ k = "e", c = c, x = x, y = y, rx = rx, ry = ry }) end
local function box(c, x0, y0, x1, y1) poly(c, x0, y0, x1, y0, x1, y1, x0, y1) end

-- A bar of the given thickness from one point to another.
local function beam(c, x0, y0, x1, y1, t)
  local dx, dy = x1 - x0, y1 - y0
  local n = math.sqrt(dx * dx + dy * dy)
  local ox, oy = -dy / n * t / 2, dx / n * t / 2
  poly(c, x0 + ox, y0 + oy, x1 + ox, y1 + oy, x1 - ox, y1 - oy, x0 - ox, y0 - oy)
end

-- A plank lying across the view, with grain, a lit top edge and soft edges.
local function board(y0, y1)
  box(BLUR, 40, y0 - 5, 600, y0)
  box(WOOD, 40, y0, 600, y1)
  box(WOOD_LIT, 40, y0, 600, y0 + 4)
  box(WOOD_DARK, 40, y1 - 4, 600, y1)
  box(BLUR, 40, y1, 600, y1 + 5)
  local h = y1 - y0
  line(WOOD_DARK, 1, 90, y0 + h * 0.38, 210, y0 + h * 0.34, 300, y0 + h * 0.42, 420, y0 + h * 0.36, 560, y0 + h * 0.40)
  line(WOOD_DARK, 1, 120, y0 + h * 0.70, 250, y0 + h * 0.66, 380, y0 + h * 0.74, 540, y0 + h * 0.68)
  oval(WOOD_DARK, 236, y0 + h * 0.55, 9, 3)
  oval(WOOD_DARK, 428, y0 + h * 0.52, 6, 2)
end

local function post(x0, x1, y0, y1)
  box(BLUR, x0 - 5, y0, x0, y1)
  box(WOOD, x0, y0, x1, y1)
  box(WOOD_LIT, x0, y0, x0 + 4, y1)
  box(WOOD_DARK, x1 - 5, y0, x1, y1)
  box(BLUR, x1, y0, x1 + 5, y1)
end

local function tufts(n, base, tall)
  for i = 0, n - 1 do
    local x = 130 + (i * 380) / n + 7 * sin(i * 5.3)
    local h = tall * (0.55 + 0.45 * math.abs(sin(i * 2.9)))
    local lean = 11 * sin(i * 1.7)
    line((i % 3 == 0) and GRASS_LIT or GRASS, 2, x, base + 30, x + lean * 0.4, base - h * 0.55, x + lean, base - h)
  end
end

---------------------------------------------------------------------------
-- Barricade, three heights.
---------------------------------------------------------------------------

-- High: on the top rung, the lower ones and the posts showing under it.
cur = {}; shapes.bar_high = cur
box(WOOD_FAR, 178, 446, 462, 457)
post(186, 210, 404, 520)
post(430, 454, 404, 520)
board(386, 414)

-- Mid: shooting through a gap, a rung above and the posts at both sides.
cur = {}; shapes.bar_mid = cur
post(126, 156, 60, 420)
post(484, 514, 60, 420)
above = true; board(14, 80); above = false
board(396, 430)

-- Low: down under a heavy beam, a thick post on the left, grass in front.
cur = {}; shapes.bar_low = cur
post(132, 184, 90, 520)
above = true
board(-20, 116)
box(WOOD_DARK, 40, 104, 600, 112)
above = false
board(390, 416)
tufts(26, 448, 24)

---------------------------------------------------------------------------
-- Rooftop: tiles falling away to the right, and a chimney.
---------------------------------------------------------------------------

cur = {}; shapes.rooftop = cur
box(BLUR, 118, 262, 180, 420)
box(BRICK, 123, 270, 175, 420)
box(TILE_DARK, 117, 262, 181, 272)
for i = 0, 8 do
  local y = 286 + i * 15
  line(MORTAR, 1, 123, y, 175, y)
  local x = (i % 2 == 0) and 140 or 157
  line(MORTAR, 1, x, y - 15, x, y)
end
local function ridge(x) return 368 + (x - 96) * 0.13 end
poly(TILE, 40, ridge(40), 600, ridge(600), 600, 540, 40, 540)
for row = 1, 4 do
  local off = row * 19
  line(TILE_DARK, 2, 40, ridge(40) + off, 600, ridge(600) + off)
  local x = 60 + (row % 2) * 17
  while x < 590 do
    line(TILE_DARK, 1, x, ridge(x) + off - 19, x - 3, ridge(x - 3) + off)
    x = x + 34
  end
end
line(TILE_DARK, 11, 40, ridge(40), 600, ridge(600))
line(TILE_LIT, 3, 40, ridge(40) - 4, 600, ridge(600) - 4)
line(BLUR, 5, 40, ridge(40) - 9, 600, ridge(600) - 9)

---------------------------------------------------------------------------
-- Tank trap: rusty steel crossed three ways.
---------------------------------------------------------------------------

local function girder(x0, y0, x1, y1, t)
  beam(BLUR, x0, y0, x1, y1, t + 8)
  beam(RUST, x0, y0, x1, y1, t)
  beam(RUST_DARK, x0, y0, x1, y1, t * 0.3)
  local dx, dy = x1 - x0, y1 - y0
  local n = math.sqrt(dx * dx + dy * dy)
  local ox, oy = -dy / n * (t / 2 - 2), dx / n * (t / 2 - 2)
  if oy > 0 then ox, oy = -ox, -oy end
  line(RUST_LIT, 2, x0 + ox, y0 + oy, x1 + ox, y1 + oy)
  for i = 1, 5 do
    local f = i / 6
    oval(RUST_LIT, x0 + dx * f - ox * 0.55, y0 + dy * f - oy * 0.55, 2.2, 2.2)
  end
end

cur = {}; shapes.tank = cur
girder(424, 530, 520, 276, 24)
girder(142, 358, 372, 524, 26)
girder(132, 522, 340, 386, 26)
girder(90, 428, 560, 392, 30)
oval(RUST_DARK, 262, 417, 17, 15)
oval(RUST_LIT, 262, 417, 5, 5)

---------------------------------------------------------------------------
-- Tire stack.
---------------------------------------------------------------------------

local function tire(x, y, rx, ry, deep)
  oval(BLUR, x, y + 2, rx + 6, ry + 6)
  oval(RUBBER, x, y + deep, rx, ry)
  box(RUBBER, x - rx, y, x + rx, y + deep)
  oval(RUBBER_LIT, x, y, rx, ry)
  oval(RUBBER, x, y + 1, rx * 0.86, ry * 0.76)
  oval(HOLE, x, y + 1, rx * 0.45, ry * 0.34)
  for i = 1, 11 do
    local a = math.pi * i / 12
    local tx, ty = x - rx * cos(a), y + ry * sin(a)
    line(RUBBER_LIT, 3, tx, ty + 3, tx - 5 * cos(a), ty + deep - 2)
  end
end

cur = {}; shapes.tires = cur
tire(418, 430, 72, 24, 40)
tire(414, 394, 66, 22, 24)
tire(214, 436, 80, 27, 44)
tire(218, 396, 74, 25, 28)

---------------------------------------------------------------------------
-- Slung rope between two uprights, the rifle's sling hanging off it.
---------------------------------------------------------------------------

cur = {}; shapes.rope = cur
post(112, 132, 226, 520)
post(508, 528, 226, 520)
do
  -- A sagging curve, drawn as short straight lengths with twist marks.
  local function sag(x)
    local u = (x - 320) / 198
    return 406 - 52 * u * u
  end
  local prev
  for i = 0, 22 do
    local x = 122 + i * 18
    if prev then
      beam(BLUR, prev, sag(prev), x, sag(x), 22)
      beam(ROPE, prev - 1, sag(prev - 1), x + 1, sag(x + 1), 14)
      local m = (prev + x) / 2
      line(ROPE_DARK, 2, m - 6, sag(m) + 6, m + 5, sag(m) - 6)
    end
    prev = x
  end
  beam(STRAP, 366, sag(366) - 7, 372, sag(372) + 9, 20)
  beam(STRAP, 370, sag(370) + 6, 424, 520, 15)
  oval(ROPE_DARK, 122, sag(122), 13, 11)
  oval(ROPE_DARK, 518, sag(518), 13, 11)
end

---------------------------------------------------------------------------
-- Prone: the edge of the mat and the grass beyond it.
---------------------------------------------------------------------------

cur = {}; shapes.prone = cur
tufts(34, 434, 36)
poly(MAT, 40, 456, 190, 440, 450, 440, 600, 456, 600, 520, 40, 520)
line(BLUR, 5, 40, 453, 190, 437, 450, 437, 600, 453)

---------------------------------------------------------------------------

-- How a prop rides the wobble: pixels per mrad, sideways and up and down.
local RIDE = {
  rope = { 34, 12 }, tires = { 12, 32 },
}
local RIDE_STILL = { 14, 12 }
local MAX_RIDE = 28
Props.DROP = 340          -- pixels a prop slides when you leave or reach it
Props.LEAVE, Props.ARRIVE = 0.8, 1.0 -- seconds for the slide

function Props.has(id) return shapes[id] ~= nil end

local function clamp(v) if v < -MAX_RIDE then return -MAX_RIDE elseif v > MAX_RIDE then return MAX_RIDE end return v end

-- Where prop `id` sits, given the wobble in mrad (+ right, + up).
function Props.offset(id, sway_x, sway_y)
  local k = RIDE[id] or RIDE_STILL
  return floor(clamp(-(sway_x or 0) * k[1]) + 0.5), floor(clamp((sway_y or 0) * k[2]) + 0.5)
end

-- What to show while on the way from one prop to the next: `left` seconds of
-- a `total` second move remain. Returns the id and how far out of the way it
-- is (pixels), or nil between the two.
function Props.moving(from, to, left, total)
  local gone = total - left
  if gone < Props.LEAVE then
    local f = math.max(0, gone) / Props.LEAVE
    return from, floor(Props.DROP * f * f + 0.5)
  end
  if left < Props.ARRIVE then
    local f = math.max(0, left) / Props.ARRIVE
    return to, floor(Props.DROP * f * f + 0.5)
  end
  return nil
end

-- Does prop `id`, shifted by (dx, dy), cover the screen point (x, y)?
-- (Used by the tests to see that the middle of the picture stays clear.)
function Props.covers(id, dx, dy, x, y)
  local list = shapes[id]
  if not list then return false end
  x, y = x - (dx or 0), y - (dy or 0)
  for i = 1, #list do
    local s = list[i]
    local p = s.pts
    if s.k == "e" then
      if ((x - s.x) / s.rx) ^ 2 + ((y - s.y) / s.ry) ^ 2 <= 1 then return true end
    elseif s.k == "l" then
      for j = 1, #p - 3, 2 do
        local ax, ay, bx, by = p[j], p[j + 1], p[j + 2], p[j + 3]
        local vx, vy = bx - ax, by - ay
        local n = vx * vx + vy * vy
        local t = n > 0 and math.max(0, math.min(1, ((x - ax) * vx + (y - ay) * vy) / n)) or 0
        if (x - ax - vx * t) ^ 2 + (y - ay - vy * t) ^ 2 <= (s.w / 2) ^ 2 then return true end
      end
    else
      local inside, n = false, #p / 2
      local jx, jy = p[2 * n - 1], p[2 * n]
      for j = 1, n do
        local ix, iy = p[2 * j - 1], p[2 * j]
        if (iy > y) ~= (jy > y) and x < (jx - ix) * (y - iy) / (jy - iy) + ix then inside = not inside end
        jx, jy = ix, iy
      end
      if inside then return true end
    end
  end
  return false
end

-- light = the scene's light colour (three numbers). away = pixels the prop
-- is out of the way (while you are moving).
function Props.draw(id, dx, dy, light, away)
  local list = shapes[id]
  if not list then return end
  local lr, lg, lb = 1, 1, 1
  if light then lr, lg, lb = light[1], light[2], light[3] end
  away = away or 0
  G.push()
  G.translate(dx, dy + away)
  local up = false
  for i = 1, #list do
    local s = list[i]
    if s.up ~= up then
      G.translate(0, s.up and -2 * away or 2 * away)
      up = s.up
    end
    local c = s.c
    G.setColor(c[1] * lr, c[2] * lg, c[3] * lb, c[4])
    if s.k == "p" then
      G.polygon("fill", s.pts)
    elseif s.k == "l" then
      G.setLineWidth(s.w)
      G.line(s.pts)
    else
      G.ellipse("fill", s.x, s.y, s.rx, s.ry)
    end
  end
  G.setLineWidth(1)
  G.pop()
end

return Props
