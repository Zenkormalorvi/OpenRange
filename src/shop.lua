-- src/shop.lua: the parts budget. Career points still decide what is on sale;
-- money earned along with them pays for it, once, for every rifle. Starter
-- parts (on sale from the beginning) are free. With career locks off there is
-- no budget at all.
--
-- Saved as career.shop = { cash = dollars, owned = { ["barrel:hv26"] = true } }.
local D = require("src.data")

local Shop = {}
Shop.PER_POINT = 15 -- dollars earned with each career point

function Shop.key(kind, id) return kind .. ":" .. id end
function Shop.free(part) return (part.unlock or 0) <= 0 end

function Shop.money(n)
  return "$" .. string.format("%d", math.floor(n)):reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", "")
end

local function valid_cash(v) return type(v) == "number" and v == v and v >= 0 and v < 1e9 end

local function grant(owned, kind, id)
  local p = D.part(kind, id)
  if p.id == id and not Shop.free(p) then owned[Shop.key(kind, id)] = true end
end

-- The career's shop, made or repaired if need be. A career from before the
-- budget keeps everything it could already use: every part its points had
-- unlocked, and every part on a saved rifle.
function Shop.ensure(app)
  local c = app.career
  local s = c.shop
  if type(s) == "table" and type(s.owned) == "table" then
    if not valid_cash(s.cash) then s.cash = 0 end
    s.cash = math.floor(s.cash)
    for k, v in pairs(s.owned) do
      if type(k) ~= "string" or v ~= true then s.owned[k] = nil end
    end
    return s
  end
  local cash = type(s) == "table" and valid_cash(s.cash) and math.floor(s.cash) or 0
  s = { cash = cash, owned = {} }
  for _, kind in ipairs(D.part_kinds) do
    for _, p in ipairs(D.parts[kind]) do
      if (c.points or 0) >= (p.unlock or 0) then grant(s.owned, kind, p.id) end
    end
  end
  for _, r in ipairs(app.custom or {}) do
    local parts = r.parts
    if not parts then
      -- A rifle from before parts: the set it would be given when edited.
      local copy = {}
      for k, v in pairs(r) do copy[k] = v end
      local ok, up = pcall(D.upgrade_custom, copy)
      parts = ok and up.parts or {}
    end
    for _, kind in ipairs(D.part_kinds) do grant(s.owned, kind, parts[kind]) end
  end
  c.shop = s
  return s
end

local function state(app)
  local s = app.career.shop
  if type(s) == "table" and type(s.owned) == "table" and type(s.cash) == "number" then return s end
  return Shop.ensure(app)
end

function Shop.cash(app) return state(app).cash end

function Shop.earn(app, points)
  local s = state(app)
  local n = math.floor(points * Shop.PER_POINT)
  s.cash = s.cash + n
  return n
end

function Shop.owns(app, kind, id)
  local p = D.part(kind, id)
  if p.id ~= id then return false end
  return Shop.free(p) or state(app).owned[Shop.key(kind, id)] == true
end

-- What saving rifle r would cost: the total and the list of parts to buy.
-- `had` = the parts the rifle already carries; keeping those costs nothing.
function Shop.cart(app, r, had)
  local total, list = 0, {}
  if not (app.settings.career_locks and r.parts) then return total, list end
  for _, kind in ipairs(D.part_kinds) do
    local id = r.parts[kind]
    if not (had and had[kind] == id) and not Shop.owns(app, kind, id) then
      local price = D.part(kind, id).price
      total = total + price
      list[#list + 1] = { kind = kind, id = id, price = price }
    end
  end
  return total, list
end

function Shop.buy(app, r, had)
  local total, list = Shop.cart(app, r, had)
  local s = state(app)
  if total > s.cash then return false, total end
  s.cash = s.cash - total
  for _, item in ipairs(list) do s.owned[Shop.key(item.kind, item.id)] = true end
  return true, total
end

-- How unlike two parts of a kind are, to find the nearest usable one.
local DISTANCE = {
  barrel = function(a, b) return math.abs(a.len - b.len) + math.abs(a.prec - b.prec) end,
  action = function(a, b) return math.abs(a.moa - b.moa) end,
  stock = function(a, b) return math.abs(a.prec - b.prec) + math.abs(a.w - b.w) * 0.05 end,
  trigger = function(a, b) return math.abs(a.jerk - b.jerk) end,
  muzzle = function(a, b) return math.abs(a.recoil - b.recoil) end,
  optic = function(a, b) return math.abs(a.max - b.max) + math.abs(a.min - b.min) end,
}

-- A new build starts from parts the player has: anything else is swapped for
-- the nearest one that is free or owned.
function Shop.fit(app, r)
  if not (app.settings.career_locks and r.parts) then return r end
  for _, kind in ipairs(D.part_kinds) do
    if not Shop.owns(app, kind, r.parts[kind]) then
      local want = D.part(kind, r.parts[kind])
      local best, bd
      for _, p in ipairs(D.parts[kind]) do
        if Shop.owns(app, kind, p.id) then
          local d = DISTANCE[kind](p, want)
          if not bd or d < bd then best, bd = p.id, d end
        end
      end
      if best then r.parts[kind] = best end
    end
  end
  return D.finish_custom(r)
end

return Shop
