-- src/rifle_art.lua: richly shaded side-profile gunsmith rifle illustration
-- for Rifle Select, Workshop, and Builder. Pure love.graphics primitives
-- (headless-safe, zero external textures, fast on RG35XX Pro).
local D = require("src.data")
local U = require("src.util")
local UI = require("src.guide")

local G = love.graphics
local RA = {}

-- Derive a complete visual spec for either a stock preset or a custom build.
local function spec_for(r)
  local P = r.parts
  local id = r.id or ""
  local stock, barrel, action, trigger, muzzle, optic
  if P then
    stock = P.stock or "sport"
    barrel = P.barrel or "m24"
    action = P.action or "std"
    trigger = P.trigger or "tun"
    muzzle = P.muzzle or "none"
    optic = P.optic or "tac525"
  else
    if id == "50bmg" then
      stock, barrel, action, trigger, muzzle, optic = "chas", "hv30", "cus", "mat", "brake", "hi840"
    elseif id == "338lm" then
      stock, barrel, action, trigger, muzzle, optic = "chas", "hv26", "cus", "mat", "brake", "cmp432"
    elseif id == "300wm" then
      stock, barrel, action, trigger, muzzle, optic = "sport", "hv26", "std", "tun", "brake", "tac525"
    elseif id == "65cm" then
      stock, barrel, action, trigger, muzzle, optic = "chas", "m24", "cus", "mat", "brake", "tac525"
    elseif id == "6dasher" then
      stock, barrel, action, trigger, muzzle, optic = "bench", "hv26", "bnc", "two", "none", "cmp432"
    elseif id == "22lr" then
      stock, barrel, action, trigger, muzzle, optic = "hunt", "lt20", "bud", "fac", "none", "bud39"
    else
      stock, barrel, action, trigger, muzzle, optic = "sport", "sp22", "std", "tun", "none", "hun318"
    end
    if r.brake then muzzle = "brake" end
    if r.suppressed then muzzle = "supp" end
  end

  local bp = D.part("barrel", barrel)
  local op = D.part("optic", optic)
  local blen = bp and bp.len or 24
  local heavy = (barrel == "hv26" or barrel == "hv30" or id == "50bmg")
  local stainless = (barrel == "m24" or barrel == "hv26" or barrel == "hv30")
  local carbon = (barrel == "cf24")
  local big_bore = (r.dia or 0.308) >= 0.45
  local rimfire = (r.dia or 0.308) <= 0.23 and (r.mass or 140) <= 60
  local bipod = (stock == "chas" or heavy or big_bore) and not rimfire and stock ~= "light" and stock ~= "hunt"

  return {
    stock = stock,
    barrel = barrel,
    blen = blen,
    heavy = heavy,
    stainless = stainless,
    carbon = carbon,
    action = action,
    trigger = trigger,
    muzzle = muzzle,
    optic = optic,
    mag_max = (r.mag_max or (op and op.max) or 25),
    sight = U.clamp(r.sight or 1.75, 1.3, 2.7),
    big_bore = big_bore,
    rimfire = rimfire,
    bipod = bipod,
    wear = r.custom and U.clamp(D.wear(r), 0, 1.2) or 0,
  }
end

-- Draw a tapered 3D cylinder (barrel, suppressor, scope tube) using 5 lit bands.
local function draw_cylinder(x0, x1, cy, r0, r1, dark, mid, spec, bounce)
  -- Full dark silhouette outline
  G.setColor(dark[1] * 0.55, dark[2] * 0.55, dark[3] * 0.55)
  G.polygon("fill",
    x0, cy - r0 - 0.8, x1, cy - r1 - 0.8,
    x1, cy + r1 + 0.8, x0, cy + r0 + 0.8)
  -- Base mid body
  G.setColor(mid)
  G.polygon("fill", x0, cy - r0, x1, cy - r1, x1, cy + r1, x0, cy + r0)
  -- Lower core shadow band
  G.setColor(dark)
  G.polygon("fill", x0, cy + r0 * 0.12, x1, cy + r1 * 0.12, x1, cy + r1, x0, cy + r0)
  -- Subtle bottom bounce light
  G.setColor(bounce)
  G.polygon("fill", x0, cy + r0 * 0.72, x1, cy + r1 * 0.72, x1, cy + r1 * 0.94, x0, cy + r0 * 0.94)
  -- Upper specular highlight strip
  G.setColor(spec)
  G.polygon("fill", x0, cy - r0 * 0.66, x1, cy - r1 * 0.66, x1, cy - r1 * 0.24, x0, cy - r0 * 0.24)
  -- Razor crisp specular glint line
  G.setColor(math.min(1, spec[1] + 0.16), math.min(1, spec[2] + 0.16), math.min(1, spec[3] + 0.15), 0.85)
  G.line(x0, cy - r0 * 0.48, x1, cy - r1 * 0.48)
end

local workbench_img

local function get_workbench()
  if workbench_img ~= nil then return workbench_img end
  if not G.newImage then workbench_img = false; return false end
  local ok, img = pcall(G.newImage, "src/art/workbench.png")
  if ok and img then
    img:setFilter("linear", "linear")
    workbench_img = img
  else
    workbench_img = false
  end
  return workbench_img
end

-- Gunsmith bench mat backdrop with oiled-walnut workbench art + subtle vignette.
local function draw_mat(x, y, w, h)
  local wb = get_workbench()
  if wb then
    local iw, ih = wb:getDimensions()
    G.setColor(0.92, 0.90, 0.88, 1)
    G.draw(wb, x, y, 0, w / iw, h / ih)
    -- Subtle inner shadow vignette so the rifle silhouette pops cleanly
    G.setColor(0.03, 0.05, 0.06, 0.24)
    G.rectangle("fill", x, y, w, h, 4, 4)
    G.setColor(UI.line[1], UI.line[2], UI.line[3], 0.90)
    G.rectangle("line", x + 0.5, y + 0.5, w - 1, h - 1, 5, 5)
    return
  end
  G.setColor(0.052, 0.102, 0.104, 0.98)
  G.rectangle("fill", x, y, w, h, 5, 5)
  G.setColor(0.14, 0.24, 0.23, 0.34)
  G.ellipse("fill", x + w * 0.50, y + h * 0.46, w * 0.42, h * 0.38)
  G.setColor(0.20, 0.32, 0.30, 0.28)
  local step = 20
  for gx = x + step, x + w - 4, step do
    G.line(gx, y + 3, gx, y + h - 3)
  end
  for gy = y + step, y + h - 4, step do
    G.line(x + 3, gy, x + w - 3, gy)
  end
  G.setColor(UI.gold[1], UI.gold[2], UI.gold[3], 0.35)
  for gx = x + 10, x + w - 10, 10 do
    local tall = ((gx - x) % 50 == 0) and 5 or 2
    G.line(gx, y + h - 1 - tall, gx, y + h - 1)
  end
  G.setColor(UI.line[1], UI.line[2], UI.line[3], 0.90)
  G.rectangle("line", x + 0.5, y + 0.5, w - 1, h - 1, 5, 5)
end

-- Draw richly shaded stock contour.
local function draw_stock(s, bx, by, sc)
  local st = s.stock
  if st == "chas" then
    local body = { 0.24, 0.29, 0.28 }
    local top_hi = { 0.42, 0.49, 0.47 }
    local shd = { 0.13, 0.16, 0.16 }
    local outline = { 0.06, 0.08, 0.08 }

    -- Grooved rubber recoil pad
    G.setColor(0.08, 0.09, 0.10)
    G.rectangle("fill", bx - 105 * sc, by - 4.5 * sc, 6 * sc, 26 * sc, 2, 2)
    G.setColor(0.18, 0.20, 0.21)
    for k = 0, 5 do
      G.line(bx - 104 * sc, by + (-2 + k * 4.2) * sc, bx - 100 * sc, by + (-2 + k * 4.2) * sc)
    end

    -- Skeletonized machined buttstock + monopod rail
    G.setColor(body)
    G.rectangle("fill", bx - 99 * sc, by - 2.5 * sc, 45 * sc, 6 * sc, 1, 1)
    G.polygon("fill",
      bx - 99 * sc, by + 16 * sc, bx - 56 * sc, by + 10 * sc,
      bx - 56 * sc, by + 15.5 * sc, bx - 99 * sc, by + 20.5 * sc)
    G.rectangle("fill", bx - 78 * sc, by + 2.5 * sc, 5.5 * sc, 15 * sc)
    -- Bevel highlights & shadows on chassis rails
    G.setColor(top_hi)
    G.line(bx - 98 * sc, by - 2 * sc, bx - 55 * sc, by - 2 * sc)
    G.setColor(shd)
    G.line(bx - 98 * sc, by + 3 * sc, bx - 55 * sc, by + 3 * sc)
    -- Bag rider wheel / thumbwheel adjuster
    G.setColor(0.16, 0.18, 0.19)
    G.circle("fill", bx - 75.5 * sc, by + 9.5 * sc, 3.2 * sc)
    G.setColor(0.42, 0.46, 0.48)
    G.circle("line", bx - 75.5 * sc, by + 9.5 * sc, 3.2 * sc)

    -- Contoured adjustable cheek riser + steel guide posts
    G.setColor(0.48, 0.52, 0.54)
    G.rectangle("fill", bx - 84 * sc, by - 5 * sc, 2 * sc, 4 * sc)
    G.rectangle("fill", bx - 72 * sc, by - 5 * sc, 2 * sc, 4 * sc)
    G.setColor(0.14, 0.16, 0.17)
    G.rectangle("fill", bx - 91 * sc, by - 10 * sc, 26 * sc, 6.5 * sc, 2.5, 2.5)
    G.setColor(0.32, 0.36, 0.37)
    G.line(bx - 89 * sc, by - 9 * sc, bx - 67 * sc, by - 9 * sc)

    -- Main chassis bedding block
    G.setColor(outline)
    G.rectangle("fill", bx - 57 * sc, by - 4 * sc, 60 * sc, 14 * sc, 2, 2)
    G.setColor(body)
    G.rectangle("fill", bx - 56 * sc, by - 3 * sc, 58 * sc, 12 * sc, 2, 2)
    G.setColor(top_hi)
    G.rectangle("fill", bx - 55 * sc, by - 2.6 * sc, 56 * sc, 2.2 * sc)
    G.setColor(shd)
    G.rectangle("fill", bx - 55 * sc, by + 6.2 * sc, 56 * sc, 2.6 * sc)

    -- Vertical rubberized tactical grip with stippling
    G.setColor(0.12, 0.14, 0.15)
    G.polygon("fill",
      bx - 52 * sc, by + 8 * sc, bx - 41.5 * sc, by + 8 * sc,
      bx - 45.5 * sc, by + 27 * sc, bx - 56.5 * sc, by + 24.5 * sc)
    G.setColor(0.24, 0.27, 0.28)
    G.line(bx - 51 * sc, by + 9 * sc, bx - 55 * sc, by + 23.5 * sc)
    G.setColor(0.20, 0.22, 0.24)
    for k = 0, 3 do
      G.line(bx - (52 + k * 0.7) * sc, by + (12 + k * 3.4) * sc, bx - (44 + k * 0.7) * sc, by + (12.5 + k * 3.4) * sc)
    end

    -- M-LOK forend with chamfered edge & ARCA Swiss rail strip underneath
    local flen = (s.big_bore and 66 or 58) * sc
    G.setColor(outline)
    G.rectangle("fill", bx + 1 * sc, by - 3 * sc, flen + 1.5 * sc, 12 * sc, 1.5, 1.5)
    G.setColor(body)
    G.rectangle("fill", bx + 2 * sc, by - 2 * sc, flen, 10 * sc, 1, 1)
    G.setColor(top_hi)
    G.rectangle("fill", bx + 2 * sc, by - 1.8 * sc, flen, 2.0 * sc)
    G.setColor(shd)
    G.rectangle("fill", bx + 2 * sc, by + 5.8 * sc, flen, 2.2 * sc)
    -- M-LOK ventilation slots with inner bevel
    for k = 0, 3 do
      local mx = bx + (8 + k * 13) * sc
      G.setColor(0.06, 0.08, 0.09)
      G.rectangle("fill", mx, by + 1.2 * sc, 8.5 * sc, 3.0 * sc, 1, 1)
      G.setColor(top_hi[1], top_hi[2], top_hi[3], 0.45)
      G.line(mx + 1, by + 4.4 * sc, mx + 7.5 * sc, by + 4.4 * sc)
    end

    -- Detachable AICS steel box magazine with stiffening ribs & floorplate
    local mw = (s.big_bore and 19 or 14.5) * sc
    local mh = (s.big_bore and 16.5 or 14.5) * sc
    G.setColor(0.11, 0.13, 0.14)
    G.polygon("fill",
      bx - 21 * sc, by + 9 * sc, bx - 21 * sc + mw, by + 9 * sc,
      bx - 19 * sc + mw, by + 9 * sc + mh, bx - 20 * sc, by + 8.5 * sc + mh)
    G.setColor(0.28, 0.32, 0.34)
    G.line(bx - 18.5 * sc, by + 11 * sc, bx - 17.8 * sc, by + 7 * sc + mh)
    G.line(bx - 14.5 * sc, by + 11 * sc, bx - 13.8 * sc, by + 7 * sc + mh)
    -- Floorplate lip
    G.setColor(0.18, 0.21, 0.22)
    G.rectangle("fill", bx - 20.8 * sc, by + 7.5 * sc + mh, mw + 2.4 * sc, 2.5 * sc, 1, 1)

  elseif st == "bench" then
    -- Heavy laminated benchrest stock: rich multi-ply grey/birch laminate with sculpted comb.
    G.setColor(0.09, 0.10, 0.11)
    G.rectangle("fill", bx - 103 * sc, by - 4.5 * sc, 5 * sc, 25 * sc, 1.5, 1.5)
    -- Outer dark contour
    G.setColor(0.14, 0.16, 0.18)
    G.polygon("fill",
      bx - 99 * sc, by - 6 * sc, bx - 64 * sc, by - 6 * sc,
      bx - 52 * sc, by - 2.8 * sc, bx + 55 * sc, by - 1.8 * sc,
      bx + 55 * sc, by + 12 * sc, bx - 22 * sc, by + 12 * sc,
      bx - 36 * sc, by + 24 * sc, bx - 49 * sc, by + 23 * sc,
      bx - 49 * sc, by + 13 * sc, bx - 99 * sc, by + 20 * sc)
    -- Main laminated body
    G.setColor(0.34, 0.38, 0.41)
    G.polygon("fill",
      bx - 98 * sc, by - 5 * sc, bx - 64 * sc, by - 5 * sc,
      bx - 52 * sc, by - 2 * sc, bx + 54 * sc, by - 1 * sc,
      bx + 54 * sc, by + 11 * sc, bx - 22 * sc, by + 11 * sc,
      bx - 36 * sc, by + 23 * sc, bx - 48 * sc, by + 22 * sc,
      bx - 48 * sc, by + 12 * sc, bx - 98 * sc, by + 19 * sc)
    -- Sculpted sunlit upper bevel + warm laminate plies
    G.setColor(0.56, 0.60, 0.63, 0.75)
    G.polygon("fill",
      bx - 97 * sc, by - 4.8 * sc, bx - 64 * sc, by - 4.8 * sc,
      bx - 52 * sc, by - 1.8 * sc, bx + 53 * sc, by - 0.8 * sc,
      bx + 53 * sc, by + 1.4 * sc, bx - 97 * sc, by - 1.2 * sc)
    G.setColor(0.20, 0.23, 0.26, 0.72)
    G.line(bx - 95 * sc, by + 2.0 * sc, bx + 52 * sc, by + 2.0 * sc)
    G.line(bx - 95 * sc, by + 6.5 * sc, bx + 52 * sc, by + 6.5 * sc)
    G.setColor(0.52, 0.50, 0.44, 0.45)
    G.line(bx - 95 * sc, by + 4.2 * sc, bx + 52 * sc, by + 4.2 * sc)
    G.line(bx - 95 * sc, by + 9.0 * sc, bx + 52 * sc, by + 9.0 * sc)
    -- Lower shadow bevel along flat bench forend
    G.setColor(0.18, 0.21, 0.24)
    G.rectangle("fill", bx - 22 * sc, by + 8.8 * sc, 76 * sc, 2.2 * sc)
  else
    -- Classic oiled walnut ("hunt"), matte OD composite ("sport"), or carbon weave ("light").
    local base, hi, shd, grain
    if st == "hunt" then
      base = { 0.46, 0.25, 0.12 }
      hi   = { 0.70, 0.42, 0.21 }
      shd  = { 0.26, 0.13, 0.06 }
      grain = { 0.30, 0.15, 0.07, 0.65 }
    elseif st == "light" then
      base = { 0.19, 0.21, 0.23 }
      hi   = { 0.40, 0.44, 0.47 }
      shd  = { 0.10, 0.11, 0.12 }
      grain = { 0.32, 0.35, 0.38, 0.55 }
    else
      base = { 0.26, 0.31, 0.24 }
      hi   = { 0.44, 0.50, 0.40 }
      shd  = { 0.14, 0.17, 0.13 }
      grain = { 0.18, 0.22, 0.17, 0.60 }
    end
    local slim = (st == "light" or s.rimfire) and 0.85 or 1.0
    local flen = (st == "light" and 45 or 52) * sc

    -- Rubber buttpad + white/brass spacer line on hunting walnut
    G.setColor(0.10, 0.10, 0.11)
    G.rectangle("fill", bx - 103 * sc, by - 2.5 * sc, 5 * sc, 21.5 * sc, 1.5, 1.5)
    if st == "hunt" then
      G.setColor(0.88, 0.84, 0.72, 0.85)
      G.line(bx - 98 * sc, by - 2 * sc, bx - 98 * sc, by + 18 * sc)
    end

    -- Dark crisp silhouette border
    G.setColor(shd[1] * 0.55, shd[2] * 0.55, shd[3] * 0.55)
    G.polygon("fill",
      bx - 99 * sc, by - 3 * sc, bx - 64 * sc, by - 5.2 * sc,
      bx - 52 * sc, by + 0.2 * sc, bx - 42 * sc, by - 1.8 * sc,
      bx + flen + 1 * sc, by - 0.8 * sc, bx + flen - 2.5 * sc, by + 9.2 * sc * slim,
      bx - 20 * sc, by + 10.2 * sc * slim, bx - 34 * sc, by + 12.2 * sc,
      bx - 44 * sc, by + 22.2 * sc, bx - 52.8 * sc, by + 20 * sc,
      bx - 56.5 * sc, by + 11 * sc, bx - 99 * sc, by + 19 * sc)

    -- Main stock body
    G.setColor(base)
    G.polygon("fill",
      bx - 98 * sc, by - 2 * sc, bx - 64 * sc, by - 4.2 * sc,
      bx - 52 * sc, by + 1 * sc, bx - 42 * sc, by - 1 * sc,
      bx + flen, by + 0 * sc, bx + flen - 3 * sc, by + 8.2 * sc * slim,
      bx - 20 * sc, by + 9.2 * sc * slim, bx - 34 * sc, by + 11.2 * sc,
      bx - 44 * sc, by + 21.2 * sc, bx - 52 * sc, by + 19.2 * sc,
      bx - 56 * sc, by + 10.2 * sc, bx - 98 * sc, by + 18 * sc)

    -- Contoured upper sunlit comb & forend sheen
    G.setColor(hi[1], hi[2], hi[3], 0.80)
    G.polygon("fill",
      bx - 96 * sc, by - 1.8 * sc, bx - 64 * sc, by - 3.9 * sc,
      bx - 54 * sc, by + 0.5 * sc, bx - 64 * sc, by - 0.8 * sc,
      bx - 96 * sc, by + 1.2 * sc)
    G.line(bx - 40 * sc, by + 0.4 * sc, bx + flen - 2 * sc, by + 0.4 * sc)

    -- Lower contour shadow along belly & forend underside
    G.setColor(shd[1], shd[2], shd[3], 0.72)
    G.polygon("fill",
      bx - 97 * sc, by + 13.5 * sc, bx - 56 * sc, by + 7.8 * sc,
      bx - 56 * sc, by + 10.0 * sc, bx - 97 * sc, by + 17.8 * sc)
    G.polygon("fill",
      bx - 20 * sc, by + 6.4 * sc * slim, bx + flen - 3 * sc, by + 6.0 * sc * slim,
      bx + flen - 3 * sc, by + 8.2 * sc * slim, bx - 20 * sc, by + 9.2 * sc * slim)

    -- Fine wood grain / carbon weave / grip checkering
    G.setColor(grain)
    if st == "light" then
      for gx = -90, 38, 7 do
        G.line(bx + gx * sc, by + 1.5 * sc, bx + (gx + 5) * sc, by + 7.2 * sc)
      end
    else
      G.line(bx - 92 * sc, by + 4.5 * sc, bx - 60 * sc, by + 3.2 * sc)
      G.line(bx - 92 * sc, by + 9.5 * sc, bx - 58 * sc, by + 6.8 * sc)
      G.line(bx - 14 * sc, by + 4.2 * sc, bx + flen - 6 * sc, by + 3.4 * sc)
      -- Grip checkering panel
      G.setColor(shd[1], shd[2], shd[3], 0.55)
      for k = 0, 3 do
        G.line(bx - (51 - k * 1.6) * sc, by + (10 + k * 2.4) * sc, bx - (46 - k * 1.6) * sc, by + (15 + k * 1.4) * sc)
      end
    end
    -- Forend sling swivel stud
    G.setColor(0.55, 0.58, 0.60)
    G.circle("fill", bx + (flen - 9 * sc), by + 9.5 * sc * slim, 1.3 * sc)
  end
end

function RA.draw(r, x, y, w, h)
  draw_mat(x, y, w, h)
  if not r then return end
  local s = spec_for(r)

  local sc = math.min((w - 22) / 248, (h - 14) / 72)
  local bx = x + w * 0.45
  local by = y + h * 0.57

  -- Soft two-layer shadow beneath rifle
  G.setColor(0, 0, 0, 0.22)
  G.ellipse("fill", x + w * 0.50, y + h - 8, w * 0.42, 4.5)
  G.setColor(0, 0, 0, 0.34)
  G.ellipse("fill", x + w * 0.50, y + h - 8, w * 0.33, 2.2)

  -- 1) Tactical Bipod with spring coil & notched leg extensions
  if s.bipod then
    local px = bx + 44 * sc
    local py = by + 7 * sc
    G.setColor(0.14, 0.16, 0.17)
    G.rectangle("fill", px - 4.5 * sc, py, 9 * sc, 4.5 * sc, 1, 1)
    -- Rear leg (darker)
    G.setLineWidth(math.max(1.4, 2.0 * sc))
    G.setColor(0.12, 0.14, 0.15)
    G.line(px + 2 * sc, py + 3 * sc, px + 18.5 * sc, py + 15.5 * sc)
    -- Front leg (lit steel edge)
    G.setColor(0.24, 0.28, 0.30)
    G.line(px - 1 * sc, py + 3 * sc, px + 14.5 * sc, py + 17.5 * sc)
    G.setLineWidth(1)
    G.setColor(0.45, 0.50, 0.52, 0.75)
    G.line(px - 1.5 * sc, py + 2.5 * sc, px + 11 * sc, py + 13.5 * sc)
    -- Return spring coil accent
    G.setColor(0.38, 0.42, 0.44)
    G.line(px - 3 * sc, py + 3.5 * sc, px + 5 * sc, py + 10.5 * sc)
    -- Textured rubber feet
    G.setColor(0.08, 0.09, 0.10)
    G.circle("fill", px + 14.8 * sc, py + 17.8 * sc, 2.3 * sc)
    G.circle("fill", px + 18.8 * sc, py + 15.8 * sc, 2.0 * sc)
  end

  -- 2) 3D Cylindrical Tapered Barrel
  local blen_px = (58 + (s.blen - 20) * 4.4) * sc
  local bthick = (s.big_bore and 7.4 or (s.heavy and 5.8 or (s.rimfire and 3.6 or 4.5))) * sc
  local btip_t = (s.heavy or s.big_bore) and (bthick * 0.86) or (bthick * 0.68)
  local bx0 = bx + 2 * sc
  local bx1 = bx0 + blen_px
  local bcy = by - 5.5 * sc

  if s.stainless then
    draw_cylinder(bx0, bx1, bcy, bthick * 0.5, btip_t * 0.5,
      { 0.40, 0.44, 0.47 }, { 0.68, 0.72, 0.75 }, { 0.90, 0.93, 0.95 }, { 0.52, 0.56, 0.59 })
  elseif s.carbon then
    draw_cylinder(bx0, bx1, bcy, bthick * 0.5, btip_t * 0.5,
      { 0.10, 0.12, 0.13 }, { 0.20, 0.22, 0.24 }, { 0.42, 0.46, 0.49 }, { 0.16, 0.18, 0.20 })
    -- Woven carbon sheen bands + machined stainless shank & muzzle collar
    G.setColor(0.34, 0.38, 0.41, 0.65)
    for cx = bx0 + 6 * sc, bx1 - 6 * sc, 4.5 * sc do
      G.line(cx, bcy - bthick * 0.36, cx + 2.8 * sc, bcy + bthick * 0.36)
    end
    draw_cylinder(bx1 - 5 * sc, bx1, bcy, btip_t * 0.52, btip_t * 0.52,
      { 0.42, 0.46, 0.49 }, { 0.72, 0.76, 0.78 }, { 0.92, 0.94, 0.96 }, { 0.55, 0.59, 0.61 })
  else
    draw_cylinder(bx0, bx1, bcy, bthick * 0.5, btip_t * 0.5,
      { 0.13, 0.16, 0.19 }, { 0.25, 0.29, 0.33 }, { 0.50, 0.56, 0.62 }, { 0.20, 0.24, 0.27 })
  end

  -- Recoil lug collar at receiver face
  G.setColor(0.28, 0.32, 0.35)
  G.rectangle("fill", bx0, bcy - bthick * 0.62, 2.6 * sc, bthick * 1.24)

  -- Subtle bronze heat-patina near throat when barrel wear is high
  if s.wear > 0.40 then
    local wa = math.min(0.45, (s.wear - 0.40) * 0.58)
    G.setColor(0.76, 0.48, 0.22, wa)
    G.rectangle("fill", bx0 + 2.6 * sc, bcy - bthick * 0.44, 18 * sc, bthick * 0.88)
  end

  -- 3) Muzzle Device (shaded with real baffle depth)
  if s.muzzle == "brake" then
    local ml = (s.big_bore and 19 or 13.5) * sc
    local mh = (s.big_bore and 11.0 or (btip_t + 2.8 * sc))
    draw_cylinder(bx1, bx1 + ml, bcy, mh * 0.5, mh * 0.5,
      { 0.11, 0.13, 0.15 }, { 0.22, 0.25, 0.28 }, { 0.46, 0.50, 0.54 }, { 0.18, 0.20, 0.22 })
    -- Machined lock nut
    G.setColor(0.32, 0.36, 0.39)
    G.rectangle("fill", bx1, bcy - mh * 0.46, 2.2 * sc, mh * 0.92)
    -- Angled gas-deflecting baffle ports with internal edge highlight
    local baffles = 3
    for k = 0, baffles - 1 do
      local vx = bx1 + (3.2 + k * (ml - 4.8 * sc) / baffles)
      G.setColor(0.04, 0.06, 0.07)
      G.rectangle("fill", vx, bcy - mh * 0.32, 2.3 * sc, mh * 0.64, 0.5, 0.5)
      G.setColor(0.42, 0.46, 0.50, 0.65)
      G.line(vx + 2.3 * sc, bcy - mh * 0.28, vx + 2.3 * sc, bcy + mh * 0.28)
    end
  elseif s.muzzle == "supp" then
    local sl = 27 * sc
    local sh = math.max(btip_t + 4.4 * sc, 8.8 * sc)
    draw_cylinder(bx1 - 2 * sc, bx1 - 2 * sc + sl, bcy, sh * 0.5, sh * 0.5,
      { 0.10, 0.12, 0.13 }, { 0.20, 0.23, 0.25 }, { 0.40, 0.45, 0.48 }, { 0.16, 0.18, 0.20 })
    -- Welded baffle seams & knurled QD collar
    G.setColor(0.08, 0.10, 0.11, 0.85)
    for k = 1, 4 do
      local rx = bx1 + k * (sl * 0.19)
      G.line(rx, bcy - sh * 0.48, rx, bcy + sh * 0.48)
    end
    G.setColor(0.38, 0.42, 0.45, 0.65)
    G.rectangle("fill", bx1 - 2 * sc, bcy - sh * 0.48, 3.2 * sc, sh * 0.96)
  elseif s.muzzle == "flash" then
    local fl = 9.5 * sc
    local fh = btip_t + 1.8 * sc
    draw_cylinder(bx1, bx1 + fl, bcy, fh * 0.5, fh * 0.5,
      { 0.11, 0.13, 0.15 }, { 0.22, 0.25, 0.28 }, { 0.44, 0.48, 0.52 }, { 0.18, 0.20, 0.22 })
    G.setColor(0.04, 0.06, 0.07)
    G.rectangle("fill", bx1 + 2.5 * sc, bcy - fh * 0.24, fl - 4.5 * sc, fh * 0.48)
  end

  -- 4) Shaded Stock (overlaps barrel root cleanly)
  draw_stock(s, bx, by, sc)

  -- 5) Chamfered Receiver, Fluted Stainless Bolt & Oversized Bolt Knob
  local rx0 = bx - 36 * sc
  local rw = 40 * sc
  local rh = (s.big_bore and 10.8 or 8.8) * sc
  if s.action == "bnc" then
    draw_cylinder(rx0, rx0 + rw, bcy, rh * 0.52, rh * 0.52,
      { 0.42, 0.46, 0.49 }, { 0.70, 0.74, 0.77 }, { 0.94, 0.96, 0.98 }, { 0.54, 0.58, 0.61 })
  elseif s.action == "cus" then
    draw_cylinder(rx0, rx0 + rw, bcy, rh * 0.52, rh * 0.52,
      { 0.10, 0.12, 0.14 }, { 0.21, 0.24, 0.27 }, { 0.46, 0.52, 0.56 }, { 0.16, 0.19, 0.21 })
  else
    draw_cylinder(rx0, rx0 + rw, bcy, rh * 0.52, rh * 0.52,
      { 0.14, 0.16, 0.18 }, { 0.27, 0.30, 0.33 }, { 0.48, 0.52, 0.56 }, { 0.21, 0.24, 0.26 })
  end

  -- Machined ejection port + spiral-fluted bolt body
  G.setColor(0.05, 0.07, 0.08)
  G.rectangle("fill", rx0 + 13.5 * sc, bcy - rh * 0.30, 17 * sc, rh * 0.54, 1.5, 1.5)
  draw_cylinder(rx0 + 14.5 * sc, rx0 + 29.5 * sc, bcy - rh * 0.03, rh * 0.18, rh * 0.18,
    { 0.48, 0.52, 0.55 }, { 0.78, 0.82, 0.85 }, { 0.96, 0.98, 1.0 }, { 0.60, 0.64, 0.67 })
  if s.action == "cus" or s.action == "bnc" then
    -- Spiral fluting lines on custom/bench bolt
    G.setColor(0.28, 0.32, 0.35, 0.85)
    for fx = 16, 27, 3.2 do
      G.line(rx0 + fx * sc, bcy - rh * 0.16, rx0 + (fx + 2.0) * sc, bcy + rh * 0.12)
    end
  end

  -- Bolt shroud + swept bolt handle + knurled tactical knob
  G.setColor(0.22, 0.25, 0.28)
  G.rectangle("fill", rx0 - 3.2 * sc, bcy - rh * 0.32, 3.6 * sc, rh * 0.62, 1, 1)
  G.setColor(0.62, 0.66, 0.70)
  G.setLineWidth(math.max(1.4, 2.0 * sc))
  G.line(rx0 + 9.5 * sc, bcy + 0.5 * sc, rx0 + 5.5 * sc, bcy + 7.2 * sc)
  G.setLineWidth(1)
  local kr = (s.action == "cus" or s.action == "bnc") and 2.9 * sc or 2.2 * sc
  G.setColor(0.11, 0.13, 0.14)
  G.circle("fill", rx0 + 5.2 * sc, bcy + 7.8 * sc, kr)
  G.setColor(0.42, 0.46, 0.49)
  G.circle("fill", rx0 + 4.5 * sc, bcy + 7.1 * sc, kr * 0.42)

  -- 6) Trigger guard & match/curved trigger shoe
  local tx = bx - 31 * sc
  local ty = by + 8.5 * sc
  G.setColor(0.16, 0.19, 0.21)
  G.setLineWidth(math.max(1.1, 1.3 * sc))
  G.rectangle("line", tx - 7 * sc, ty, 13.5 * sc, 7.8 * sc, 3, 3)
  G.setLineWidth(1)
  G.setColor(s.trigger == "two" and UI.gold or { 0.78, 0.82, 0.85 })
  if s.trigger == "mat" or s.trigger == "two" then
    G.rectangle("fill", tx - 1.5 * sc, ty + 1 * sc, 1.4 * sc, 5.4 * sc)
  else
    G.line(tx, ty + 1 * sc, tx - 2.6 * sc, ty + 5.8 * sc)
  end

  -- 7) Picatinny Rail (with real machined teeth!), Tactical Rings & Shaded Optic
  local rail_y = bcy - rh * 0.54 - 2.4 * sc
  G.setColor(0.14, 0.16, 0.18)
  G.rectangle("fill", rx0 + 1 * sc, rail_y, rw - 2 * sc, 2.6 * sc)
  G.setColor(0.36, 0.40, 0.43)
  for px = rx0 + 2 * sc, rx0 + rw - 3 * sc, 3.6 * sc do
    G.rectangle("fill", px, rail_y - 0.8 * sc, 2.0 * sc, 1.0 * sc)
  end

  local scope_lift = (4.8 + (s.sight - 1.3) * 5.2) * sc
  local sy = rail_y - scope_lift

  local mm = s.mag_max
  local lpvo = (mm <= 7)
  local long_scope = (mm >= 30)
  local tube_r = (mm >= 18 and 3.2 or 2.5) * sc
  local obj_r = (lpvo and 3.5 or (mm <= 10 and 4.9 or (mm <= 20 and 6.0 or (long_scope and 7.4 or 6.6)))) * sc
  local oc_r = (lpvo and 4.0 or 4.8) * sc
  local sx_rear = rx0 - (long_scope and 14 or 10) * sc
  local sx_front = rx0 + (lpvo and 42 or (mm <= 10 and 46 or (mm <= 20 and 54 or (long_scope and 69 or 60)))) * sc

  -- Shaded 3D optic body (ocular bell -> main tube -> tapered objective bell)
  local o_dk, o_md, o_sp, o_bn = { 0.08, 0.10, 0.11 }, { 0.16, 0.19, 0.21 }, { 0.38, 0.43, 0.46 }, { 0.13, 0.15, 0.17 }
  local taper_x = sx_front - (long_scope and 25 or 16.5) * sc
  local bell_x = sx_front - (long_scope and 16.5 or 10.5) * sc
  -- Ocular eyepiece & magnification throw ring
  draw_cylinder(sx_rear, sx_rear + 14.5 * sc, sy, oc_r, oc_r * 0.96, o_dk, o_md, o_sp, o_bn)
  -- Knurled magnification ring + throw lever
  G.setColor(0.24, 0.28, 0.31)
  G.rectangle("fill", sx_rear + 12.5 * sc, sy - oc_r * 1.06, 3.2 * sc, oc_r * 2.12, 1, 1)
  if mm >= 18 or lpvo then
    G.setColor(0.32, 0.36, 0.39)
    G.rectangle("fill", sx_rear + 13.4 * sc, sy - oc_r * 1.48, 1.5 * sc, oc_r * 0.48)
  end
  -- Main tube
  draw_cylinder(sx_rear + 15.5 * sc, taper_x, sy, tube_r, tube_r, o_dk, o_md, o_sp, o_bn)
  -- Objective bell taper & sunshade
  draw_cylinder(taper_x, bell_x, sy, tube_r, obj_r, o_dk, o_md, o_sp, o_bn)
  draw_cylinder(bell_x, sx_front, sy, obj_r, obj_r, o_dk, o_md, o_sp, o_bn)
  if long_scope then
    -- Sunshade seam line
    G.setColor(0.07, 0.09, 0.10)
    G.line(sx_front - 11 * sc, sy - obj_r, sx_front - 11 * sc, sy + obj_r)
  end

  -- Two machined tactical scope rings with cross-bolts
  local r1 = rx0 + 6 * sc
  local r2 = rx0 + 28 * sc
  for _, rx in ipairs({ r1, r2 }) do
    G.setColor(0.11, 0.13, 0.15)
    G.rectangle("fill", rx, sy - tube_r - 1.5 * sc, 4.8 * sc, (rail_y - sy) + tube_r + 1.8 * sc, 1, 1)
    G.setColor(0.34, 0.39, 0.42)
    G.rectangle("fill", rx + 0.6 * sc, sy - tube_r - 1.2 * sc, 3.6 * sc, 1.4 * sc)
    -- Clamp hex screw
    G.setColor(0.56, 0.60, 0.63)
    G.circle("fill", rx + 2.4 * sc, rail_y - 1.8 * sc, 1.1 * sc)
  end

  -- Knurled Elevation Turret with white calibration hash ticks + Parallax Drum
  local turret_x = (r1 + r2) * 0.5 + 1.5 * sc
  local turret_h = (mm >= 18 and 5.2 or 3.0) * sc
  G.setColor(0.14, 0.16, 0.18)
  G.rectangle("fill", turret_x - 3.8 * sc, sy - tube_r - turret_h, 7.6 * sc, turret_h + 1.2 * sc, 1, 1)
  G.setColor(0.38, 0.43, 0.46)
  G.rectangle("fill", turret_x - 3.2 * sc, sy - tube_r - turret_h, 6.4 * sc, 1.6 * sc)
  if mm >= 18 then
    -- White elevation hash ticks
    G.setColor(0.88, 0.90, 0.88, 0.80)
    for k = -2, 2 do
      G.line(turret_x + k * 1.4 * sc, sy - tube_r - 1.0 * sc, turret_x + k * 1.4 * sc, sy - tube_r - 2.3 * sc)
    end
  end
  -- Side parallax drum with center cap highlight
  local pr = (long_scope and 3.6 or 2.6) * sc
  G.setColor(0.12, 0.14, 0.16)
  G.circle("fill", turret_x, sy, pr + 0.6 * sc)
  G.setColor(0.26, 0.30, 0.33)
  G.circle("fill", turret_x, sy, pr)
  G.setColor(0.48, 0.53, 0.56)
  G.circle("line", turret_x, sy, pr * 0.62)

  -- Multi-coated emerald/sapphire objective & ocular glass reflection glints
  G.setColor(0.28, 0.82, 0.74, 0.90)
  G.rectangle("fill", sx_front - 1.6 * sc, sy - obj_r * 0.84, 1.6 * sc, obj_r * 1.68)
  G.setColor(0.80, 0.98, 0.95, 0.65)
  G.rectangle("fill", sx_front - 1.6 * sc, sy - obj_r * 0.65, 1.2 * sc, obj_r * 0.38)
  G.setColor(0.42, 0.84, 0.96, 0.78)
  G.rectangle("fill", sx_rear, sy - oc_r * 0.78, 1.4 * sc, oc_r * 1.56)
end

return RA
