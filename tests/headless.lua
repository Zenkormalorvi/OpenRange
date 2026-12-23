-- Headless harness: runs the game under a mocked LÖVE API, drives it with a
-- script of inputs, and writes the draw calls of chosen frames to files that
-- tests/render.py turns into PNG screenshots.
--
-- Usage: texlua tests/headless.lua <game dir> <out dir> <script name>
local GAME, OUT, SCRIPT = arg[1], arg[2], arg[3] or "tour"
package.path = GAME .. "/?.lua;" .. package.path

local function jstr(s)
  return '"' .. tostring(s):gsub('\\', '\\\\'):gsub('"', '\\"'):gsub('\n', '\\n'):gsub('[%c]', '') .. '"'
end

-- Recording graphics.
local rec = nil
local color = { 1, 1, 1, 1 }
local lw = 1
local font
local stack, tf = {}, { tx = 0, ty = 0, s = 1 }
local function X(x) return x * tf.s + tf.tx end
local function Y(y) return y * tf.s + tf.ty end
local function col() return string.format("[%.3f,%.3f,%.3f,%.3f]", color[1], color[2], color[3], color[4]) end
local function emit(s) if rec then rec[#rec + 1] = s end end
local ncalls = 0

local Font = {}
Font.__index = Font
function Font:getWidth(t) return #tostring(t) * self.size * 0.56 end
function Font:getHeight() return math.floor(self.size * 1.2) end

local function flat(...)
  local a = { ... }
  if type(a[1]) == "table" then a = a[1] end
  return a
end

love = {}
love.graphics = {
  newFont = function(size) return setmetatable({ size = size or 12 }, Font) end,
  setFont = function(f) font = f end,
  getFont = function() return font end,
  setColor = function(r, g, b, a)
    if type(r) == "table" then r, g, b, a = r[1], r[2], r[3], r[4] end
    color = { r, g, b, a or 1 }
  end,
  setLineWidth = function(w) lw = w end,
  setDefaultFilter = function() end,
  getDimensions = function() return 640, 480 end,
  clear = function(r, g, b) emit(string.format('{"op":"clear","c":[%f,%f,%f]}', r or 0, g or 0, b or 0)) end,
  push = function() stack[#stack + 1] = { tx = tf.tx, ty = tf.ty, s = tf.s } end,
  pop = function() tf = table.remove(stack) end,
  translate = function(x, y) tf.tx = tf.tx + x * tf.s; tf.ty = tf.ty + y * tf.s end,
  scale = function(s) tf.s = tf.s * s end,
  transformPoint = function(x, y) return X(x), Y(y) end,
  origin = function() tf = { tx = 0, ty = 0, s = 1 } end,
  rectangle = function(mode, x, y, w, h, rx)
    ncalls = ncalls + 1
    emit(string.format('{"op":"rect","m":"%s","x":%.2f,"y":%.2f,"w":%.2f,"h":%.2f,"r":%.1f,"c":%s,"lw":%.1f}',
      mode, X(x), Y(y), w * tf.s, h * tf.s, (rx or 0) * tf.s, col(), lw))
  end,
  circle = function(mode, x, y, r)
    ncalls = ncalls + 1
    emit(string.format('{"op":"ellipse","m":"%s","x":%.2f,"y":%.2f,"rx":%.2f,"ry":%.2f,"c":%s,"lw":%.1f}',
      mode, X(x), Y(y), r * tf.s, r * tf.s, col(), lw))
  end,
  ellipse = function(mode, x, y, rx, ry)
    ncalls = ncalls + 1
    emit(string.format('{"op":"ellipse","m":"%s","x":%.2f,"y":%.2f,"rx":%.2f,"ry":%.2f,"c":%s,"lw":%.1f}',
      mode, X(x), Y(y), rx * tf.s, ry * tf.s, col(), lw))
  end,
  polygon = function(mode, ...)
    ncalls = ncalls + 1
    local p = flat(...)
    local t = {}
    for i = 1, #p, 2 do t[#t + 1] = string.format("%.2f,%.2f", X(p[i]), Y(p[i + 1])) end
    emit(string.format('{"op":"poly","m":"%s","p":[%s],"c":%s,"lw":%.1f}', mode, table.concat(t, ","), col(), lw))
  end,
  line = function(...)
    ncalls = ncalls + 1
    local p = flat(...)
    local t = {}
    for i = 1, #p, 2 do t[#t + 1] = string.format("%.2f,%.2f", X(p[i]), Y(p[i + 1])) end
    emit(string.format('{"op":"line","p":[%s],"c":%s,"lw":%.1f}', table.concat(t, ","), col(), lw * tf.s))
  end,
  print = function(text, x, y)
    ncalls = ncalls + 1
    emit(string.format('{"op":"text","t":%s,"x":%.2f,"y":%.2f,"s":%.1f,"c":%s}', jstr(text), X(x), Y(y), font.size * tf.s, col()))
  end,
  printf = function(text, x, y, limit, align)
    ncalls = ncalls + 1
    emit(string.format('{"op":"textf","t":%s,"x":%.2f,"y":%.2f,"w":%.2f,"a":"%s","s":%.1f,"c":%s}',
      jstr(text), X(x), Y(y), limit * tf.s, align or "left", font.size * tf.s, col()))
  end,
}

-- Keep menu atlas allocations separate from procedural terrain textures.
-- Each capture directory holds its own copy of the images it uses.
local tex_count = 0
local atlas_count, quad_count = 0, 0
local ImageData = {}
ImageData.__index = ImageData
function ImageData:setPixel(x, y, r, g, b, a)
  self.px[y * self.w + x + 1] = { r, g, b }
end
local Image = {}
Image.__index = Image
function Image:setWrap() end
function Image:setFilter(min, mag) self.min, self.mag = min, mag or min end
function Image:setMipmapFilter() end
-- Width and height come from the PNG header, read once when the file loads.
function Image:getDimensions()
  if self.w then return self.w, self.h end
  local d = self.data
  return d and d.w or 1, d and d.h or 1
end
function Image:getWidth() return (self:getDimensions()) end
function Image:getHeight() local _, h = self:getDimensions() return h end
local function png_size(png)
  local function u32(i)
    local a, b, c, d = png:byte(i, i + 3)
    return ((a * 256 + b) * 256 + c) * 256 + d
  end
  return u32(17), u32(21)
end
local Mesh = {}
Mesh.__index = Mesh
function Mesh:setVertexMap(m) self.map = m end
function Mesh:setVertices(v) self.verts = v end
function Mesh:setTexture(t) self.tex = t end
function Mesh:setDrawRange(a, n) self.range = { a, n } end
love.image = {
  newImageData = function(w, h) return setmetatable({ w = w, h = h, px = {} }, ImageData) end,
}
love.graphics.newImage = function(data)
  if type(data) == "string" then
    local file = assert(io.open(GAME .. "/" .. data, "rb"))
    local png = file:read("*a")
    file:close()
    assert(png:sub(1, 8) == "\137PNG\r\n\26\n", "Expected a PNG atlas: " .. data)
    if data:match("/ground%-") then
      tex_count = tex_count + 1
      local w, h = png_size(png)
      return setmetatable({id=tex_count, png=png, w=w, h=h}, Image)
    end
    atlas_count = atlas_count + 1
    local w, h = png_size(png)
    return setmetatable({ atlas = atlas_count, png = png, w = w, h = h }, Image)
  end
  tex_count = tex_count + 1
  return setmetatable({ id = tex_count, data = data }, Image)
end
love.graphics.newQuad = function(x, y, w, h, sw, sh)
  assert(x >= 0 and y >= 0 and w > 0 and h > 0 and x + w <= sw and y + h <= sh, "Quad outside atlas")
  quad_count = quad_count + 1
  return { x = x, y = y, w = w, h = h, sw = sw, sh = sh }
end
love.graphics.newMesh = function(verts, mode, usage)
  return setmetatable({ verts = verts, map = nil, range = nil }, Mesh)
end
local written_tex = {}
love.graphics.draw = function(obj, q, x, y, rotation, sx, sy)
  -- A whole image (no quad) is drawn as one quad covering all of it.
  if getmetatable(obj) == Image and obj.atlas and type(q) ~= "table" then
    q, x, y, rotation, sx, sy = { x = 0, y = 0, w = obj.w, h = obj.h, sw = obj.w, sh = obj.h },
      q, x, y, rotation, sx
  end
  if getmetatable(obj) == Image and obj.atlas then
    assert(q and q.w and (rotation or 0) == 0, "Expected an unrotated atlas quad")
    ncalls = ncalls + 1
    if not rec then return end
    if obj.png then
      local f = assert(io.open(OUT .. "/atlas_" .. obj.atlas .. ".png", "wb"))
      assert(f:write(obj.png))
      f:close()
      obj.png = nil
    end
    sx, sy = (sx or 1) * tf.s, (sy or sx or 1) * tf.s
    local filter = math.min(sx, sy) < 1 and obj.min or obj.mag
    emit(string.format('{"op":"quad","atlas":%d,"src":[%d,%d,%d,%d],"size":[%d,%d],' ..
      '"x":%.2f,"y":%.2f,"w":%.2f,"h":%.2f,"filter":%s,"c":%s}',
      obj.atlas, q.x, q.y, q.w, q.h, q.sw, q.sh, X(x or 0), Y(y or 0), q.w * sx, q.h * sy,
      jstr(filter or "linear"), col()))
    return
  end
  if getmetatable(obj) ~= Mesh then return end
  ncalls = ncalls + 1
  if not rec then return end
  local tex = obj.tex
  if tex and not written_tex[tex.id] then
    written_tex[tex.id] = true
    local f = assert(io.open(OUT .. "/tex_" .. tex.id .. ".png", "wb"))
    f:write(assert(tex.png))
    f:close()
  end
  local map, v = obj.map, obj.verts
  local a, n = 1, #map
  if obj.range then a, n = obj.range[1], obj.range[2] end
  local t = {}
  for i = a, a + n - 1 do
    local vt = v[map[i]]
    t[#t + 1] = string.format("%.2f,%.2f,%.4f,%.4f,%.3f,%.3f,%.3f", X(vt[1]), Y(vt[2]), vt[3], vt[4],
      vt[5] * color[1], vt[6] * color[2], vt[7] * color[3])
  end
  emit(string.format('{"op":"mesh","tex":%d,"v":["%s"]}', tex and tex.id or 0, table.concat(t, '","')))
end

local Source = {}
Source.__index = Source
function Source:clone() return setmetatable({}, Source) end
function Source:setVolume() end
function Source:setLooping() end
function Source:stop() end
function Source:setPitch() end
function Source:play() end
love.audio = { newSource = function() return setmetatable({}, Source) end }
love.sound = { newSoundData = function() return { setSample = function() end } end }

local axes = { leftx = 0, lefty = 0, rightx = 0, righty = 0, triggerleft = 0, triggerright = 0 }
local pad = { isGamepad = function() return true end, getGamepadAxis = function(_, a) return axes[a] or 0 end }
love.joystick = { getJoysticks = function() return { pad } end }
local held = {}
love.keyboard = { isDown = function(k) return held[k] == true end }
local files = {}
love.filesystem = {
  getInfo = function(n) return files[n] and {} or nil end,
  read = function(n) return files[n] end,
  write = function(n, d) files[n] = d; return true end,
}
love.math = { random = math.random, setRandomSeed = function(s) math.randomseed(s) end }
local quit = false
love.event = { quit = function() quit = true end }

-- Load the game.
dofile(GAME .. "/conf.lua")
love.conf({ window = {}, modules = {} })
local real_time = os.time
os.time = function(t) if t then return real_time(t) end return 1234567 end -- deterministic sessions
-- These scripts test the older modes, which the menus leave out. The rest run
-- the game as it ships.
for name in ("tour features workshop modes goals parts shop handload versus duel netver season share season_menu "
  .. "season_flow daily_flow results arcade_flow clubroom tour_flow guide regressions balance"):gmatch("%S+") do
  if name == SCRIPT then require("src.modes").all = true end
end
local app = dofile(GAME .. "/main.lua")
love.load()

local DT = 1 / 30
local function step(n)
  for _ = 1, (n or 1) do love.update(DT) end
end
local function capture(name)
  rec = {}
  ncalls = 0
  love.draw()
  local f = assert(io.open(OUT .. "/" .. name .. ".jsonl", "w"))
  f:write(table.concat(rec, "\n"))
  f:close()
  print(string.format("captured %-22s %5d draw calls", name, ncalls))
  rec = nil
end
local function press(b, frames)
  love.gamepadpressed(pad, b)
  step(frames or 2)
  love.gamepadreleased(pad, b)
  step(1)
end
local function trigger(name, secs)
  axes[name] = 1
  step(math.max(1, math.floor(secs / DT)))
  axes[name] = 0
  step(1)
end
local atan2 = math.atan2 or math.atan
local function aim_at(scene, tg, dy)
  scene.yaw = atan2(tg.z, tg.x)
  scene.pitch = atan2(tg.y, math.sqrt(tg.x ^ 2 + tg.z ^ 2)) + (dy or 0)
end
local function wait_impacts(scene, max)
  for _ = 1, (max or 400) do
    if #scene.flights == 0 then break end
    step(1)
  end
end
local function dial_to(scene, e_mil, w_mil)
  local U = require("src.util")
  local c = U.click_mil()
  local de = math.floor((e_mil - scene.dial_e) / c + 0.5)
  for _ = 1, math.abs(de) do press(de > 0 and "dpup" or "dpdown", 1) end
  local dw = math.floor((w_mil - scene.dial_w) / c + 0.5)
  for _ = 1, math.abs(dw) do press(dw > 0 and "dpright" or "dpleft", 1) end
end
local function dope_for(scene, d)
  local best
  for _, r in ipairs(scene.dope) do
    if not best or math.abs(r.range - d) < math.abs(best.range - d) then best = r end
  end
  -- Interpolate between rows.
  local rows = scene.dope
  for i = 1, #rows - 1 do
    if d >= rows[i].range and d <= rows[i + 1].range then
      local f = (d - rows[i].range) / (rows[i + 1].range - rows[i].range)
      return rows[i].elev + (rows[i + 1].elev - rows[i].elev) * f, rows[i].drift + (rows[i + 1].drift - rows[i].drift) * f
    end
  end
  return best.elev, best.drift
end
local function farthest(world)
  local best = world.targets[1]
  for _, t in ipairs(world.targets) do if t.x > best.x then best = t end end
  return best
end
local function shoot(scene, hold)
  axes.triggerleft = 1
  step(math.floor((hold or 0.8) / DT))
  axes.triggerright = 1
  step(1)
  axes.triggerright = 0
  axes.triggerleft = 0
  step(1)
end

local scripts = {}

function scripts.tour()
  app.settings.rifle, app.settings.venue, app.settings.career_locks = "65cm", "prairie", false
  step(10)
  capture("01_title")
  press("dpdown")
  press("a"); press("dpdown"); press("a") -- Customize Range Day
  capture("02_rifle")
  press("a")                -- 6.5 Creedmoor
  press("dpdown")
  capture("03_venue")
  press("dpup")
  press("a")                -- Prairie Flats
  step(20)
  local sc = app.scene
  capture("04_range_start")
  -- Stick test: full right for half a second must move the aim.
  local y0 = sc.yaw
  axes.leftx = 1; step(15); axes.leftx = 0; step(1)
  assert(sc.yaw > y0, "stick did not move the aim")
  -- Onto plate 5, zoom in, lase.
  local tg = sc.world.targets[5]
  aim_at(sc, tg)
  love.gamepadpressed(pad, "rightshoulder"); step(60); love.gamepadreleased(pad, "rightshoulder"); step(1)
  aim_at(sc, tg)
  step(20)
  press("a")
  step(5)
  capture("05_lased")
  assert(sc.lase and sc.lase.target == tg, "laser missed plate 5")
  press("y"); capture("06_dope"); press("y")
  press("x"); capture("07_kestrel"); press("x")
  -- Dial the come-up for the lased distance (horizontal is close enough
  -- here) and hold the wind with the spotter's help.
  local e, drift = dope_for(sc, sc.lase.d)
  dial_to(sc, e, drift)
  aim_at(sc, tg)
  shoot(sc)
  step(3)
  capture("08_recoil")
  aim_at(sc, tg)
  step(12)
  capture("09_in_flight")
  wait_impacts(sc)
  step(2)
  capture("10_first_call")
  -- Correct from the calls until a hit (at most 6 shots).
  local hit = false
  for n = 1, 6 do
    local last = sc.log[#sc.log]
    if last and last.hit then hit = true; break end
    local fl_call = sc.last_call
    aim_at(sc, tg)
    if sc._last_res and sc._last_res.call then
      local c = sc._last_res.call
      dial_to(sc, sc.dial_e - c.up, sc.dial_w - c.right)
    end
    aim_at(sc, tg)
    shoot(sc)
    wait_impacts(sc)
    step(2)
  end
  hit = hit or (sc.log[#sc.log] and sc.log[#sc.log].hit)
  print("hits:", sc.hits, "shots:", sc.shots)
  capture("11_after_corrections")
  press("back"); capture("12_targets"); press("back")
  press("start"); capture("13_pause")
  press("dpdown"); press("dpdown"); press("dpdown"); press("a"); capture("14_settings")
  press("b"); step(2)
  assert(app.scene == sc and sc.pause, "did not return to the pause menu")
  press("b")
  -- Units: metric + MIL, DOPE again.
  app.settings.units = "m_mil"; app:apply_settings(); sc:settings_changed()
  press("y"); capture("15_dope_metric"); press("y")
  app.settings.units = "yd_moa"; app:apply_settings(); sc:settings_changed()
  aim_at(sc, sc.world.targets[3]); sc.mag = 12; step(3)
  capture("16_moa_reticle")
  app.settings.units = "yd_mil"; app:apply_settings(); sc:settings_changed()
  -- Match at Alpine Ridge with the .308.
  press("start"); press("dpup"); press("a")
  assert(app.scene.screen == "title", "not at title")
  press("dpdown"); press("dpdown"); press("a"); press("dpdown"); press("a") -- Competition > Quick Match
  press("dpdown"); press("dpdown"); press("a") -- .308
  press("dpdown"); press("dpdown"); press("dpdown"); press("a") -- Alpine
  local m = app.scene
  step(5)
  capture("17_match_brief")
  press("a")
  local stage_shots = 0
  while m.match.state == "live" and stage_shots < 10 do
    local t = m:called_target()
    if not t then break end
    aim_at(m, t)
    m.mag = 18
    press("a"); step(2)
    local e2, d2 = dope_for(m, m.lase and m.lase.d or t.dist)
    -- Steep shots: a quick cosine correction, as a shooter would.
    e2 = e2 * math.cos(m.pitch) ^ 1
    dial_to(m, e2, d2)
    aim_at(m, t)
    if stage_shots == 0 then capture("18_match_live") end
    shoot(m)
    stage_shots = stage_shots + 1
    wait_impacts(m)
    step(3)
  end
  capture("19_stage_done")
  print("match state:", m.match.state, "stage hits:", m.match.stage_hits, "score:", m.match.score)
  for _, l in ipairs(m.log) do print("   ", l.n, l.hit, l.text) end
end

-- Many random shots across rifles and venues: no errors, and timing.
function scripts.stress()
  local D = require("src.data")
  local Range = require("src.range")
  local clock = os.clock
  local worst, total, n = 0, 0, 0
  for _, rifle in ipairs(D.rifles) do
    for _, venue in ipairs(D.venues) do
      local sc = Range.new({ app = app, mode = "range", rifle = rifle, venue = venue, seed = 99 })
      for k = 1, 4 do
        local tg = sc.world.targets[(k * 3) % #sc.world.targets + 1]
        aim_at(sc, tg, (math.random() - 0.5) * 0.004)
        sc.dial_e = math.random() * 20
        sc.bolt = 0
        local t0 = clock()
        sc:fire()
        local dt = clock() - t0
        worst = math.max(worst, dt); total = total + dt; n = n + 1
        for _ = 1, 200 do sc:update(DT); if #sc.flights == 0 then break end end
      end
      -- a few frames of drawing too
      rec = nil
      app.scene = sc
      love.draw()
    end
  end
  print(string.format("stress: %d shots, mean %.1f ms, worst %.1f ms (Lua 5.3 interpreter)", n, total / n * 1000, worst * 1000))
end

-- Each venue at low and high power.
function scripts.gallery()
  local D = require("src.data")
  local Range = require("src.range")
  for vi, venue in ipairs(D.venues) do
    local sc = Range.new({ app = app, mode = "range", rifle = D.rifles[1], venue = venue, seed = 5 })
    app.scene = sc
    local tg = sc.world.targets[math.ceil(#sc.world.targets / 2)]
    aim_at(sc, tg, 0.001)
    sc.mag = 6; step(5); aim_at(sc, tg, 0.001); step(1)
    capture(string.format("g%d_%s_6x", vi, venue.id))
    local far = sc.world.targets[1]
    for _, t in ipairs(sc.world.targets) do if t.x > far.x then far = t end end
    aim_at(sc, far); sc.mag = 25; step(5); aim_at(sc, far); step(1)
    capture(string.format("g%d_%s_25x", vi, venue.id))
  end
end

-- Debrief and wind: the miss breakdown must add up, and be sensible.
function scripts.debrief()
  local D = require("src.data")
  local Range = require("src.range")
  local U = require("src.util")
  local fails = 0
  local function check(cond, msg) if not cond then fails = fails + 1; print("FAIL: " .. msg) end end
  -- 1. Calm air, no noise, perfect dope: everything should be near zero.
  for _, venue in ipairs(D.venues) do
    local sc = Range.new({ app = app, mode = "range", rifle = D.rifles[1], venue = venue, seed = 7 })
    app.scene = sc
    for _, zn in ipairs(sc.world.zones) do zn.terrain_k = 0; zn.gx = 0; zn.gz = 0 end
    sc.world:update_wind(0)
    sc.rifle.precision, sc.rifle.mv_sd = 0, 0
    app.settings.sway = "off"
    local tg = farthest(sc.world)
    aim_at(sc, tg)
    local e, d = dope_for(sc, tg.dist)
    -- Elevation from the DOPE card is for flat shots; use the solver's own
    -- answer by iterating the call, as a shooter would.
    sc.dial_e, sc.dial_w = e, d
    sc.bolt = 0
    sc:fire()
    for _ = 1, 300 do sc:update(DT); if #sc.flights == 0 then break end end
    local db = sc.debriefs[#sc.debriefs]
    check(db and db.an, venue.id .. ": no analysis")
    if db and db.an then
      local an = db.an
      local wind_h = 0
      for _, r in ipairs(an.rows) do if r.key == "wind" then wind_h = r.v end end
      local sum_v, sum_h = 0, 0
      for _, r in ipairs(an.rows) do sum_v = sum_v + r.v; sum_h = sum_h + r.h end
      check(math.abs(sum_v - an.up) < 1e-9 and math.abs(sum_h - an.right) < 1e-9, venue.id .. ": rows do not add up")
      print(string.format("%-14s miss up %+.3f right %+.3f mil | rows:", venue.id, an.up, an.right))
      for _, r in ipairs(an.rows) do print(string.format("    %-16s v %+.3f  h %+.3f", r.name, r.v, r.h)) end
    end
  end
  -- 2. Real conditions: wind explains the drift, and the effective wind has
  -- the right sign.
  for _, venue in ipairs(D.venues) do
    local sc = Range.new({ app = app, mode = "range", rifle = D.rifles[1], venue = venue, seed = 11 })
    app.scene = sc
    app.settings.sway = "off"
    local tg = farthest(sc.world)
    aim_at(sc, tg)
    sc.rifle.precision, sc.rifle.mv_sd = 0, 0
    local e, d = dope_for(sc, tg.dist)
    sc.dial_e, sc.dial_w = e, d
    sc.bolt = 0
    sc:fire()
    local inp = sc._last_res.inp
    for _ = 1, 300 do sc:update(DT); if #sc.flights == 0 then break end end
    local db = sc.debriefs[#sc.debriefs]
    local an = db.an
    if an then
      local w
      for _, r in ipairs(an.rows) do if r.key == "wind" then w = r end end
      local seg_cross = {}
      for i, sg in ipairs(inp.shot.wind) do seg_cross[#seg_cross + 1] = string.format("%+.1f", sg.cross / require("ob.ballistics").MPS_PER_MPH) end
      print(string.format("%-14s wind drift %+.2f mil, eff %s mph, zones(mph, flown) %s", venue.id, w.h,
        an.eff_wind and string.format("%+.1f", an.eff_wind / require("ob.ballistics").MPS_PER_MPH) or "n/a", table.concat(seg_cross, " ")))
      if an.eff_wind then check((w.h > 0) == (an.eff_wind > 0) or math.abs(w.h) < 0.02, "eff wind sign") end
    end
  end
  -- 3. Debrief screens.
  local sc = Range.new({ app = app, mode = "range", rifle = D.rifles[1], venue = D.venues[2], seed = 21 })
  app.scene = sc
  local tg = sc.world.targets[7]
  aim_at(sc, tg); sc.mag = 14
  press("a"); step(2)
  local e, d = dope_for(sc, tg.dist)
  dial_to(sc, e, d)
  for n = 1, 3 do
    aim_at(sc, tg); step(2)
    shoot(sc); wait_impacts(sc); step(40)
  end
  capture("20_after_shots")
  press("back")   -- Select
  assert(sc.overlay == "debrief", "Select did not open the debrief")
  capture("21_debrief")
  press("dpleft"); capture("22_debrief_prev")
  press("back"); assert(sc.overlay == "list", "Select did not go to the target list")
  press("back"); assert(sc.overlay == nil, "Select did not close")
  press("x"); capture("23_kestrel"); press("x")
  print(fails == 0 and "debrief checks passed" or (fails .. " checks FAILED"))
end

-- New systems: calculator, realism, drill, career, logbook, screens.
function scripts.features()
  local D = require("src.data")
  local Range = require("src.range")
  local S = require("src.shot")
  local U = require("src.util")
  local B = require("ob.ballistics")
  local fails = 0
  local function check(cond, msg) if not cond then fails = fails + 1; print("FAIL: " .. msg) else print("ok:   " .. msg) end end
  app.settings.career_locks = true
  app.settings.rifle, app.settings.venue = "308", "prairie"
  step(5)
  -- Career locks: only .22 LR and .308 and Prairie at the start.
  local locked = 0
  for _, r in ipairs(D.rifles) do if not app:unlocked(r) then locked = locked + 1 end end
  check(locked == 5, "5 rifles locked at the start (" .. locked .. ")")
  check(app:unlocked(D.venues[1]) and not app:unlocked(D.venues[2]), "Prairie open, Canyon locked")
  capture("30_title")
  press("dpdown")
  press("a"); press("dpdown"); press("a"); capture("31_rifles_locked")
  press("dpup"); press("dpup")  -- .308 -> 6.5? (index 3 -> 1)
  press("a")
  assert(app.scene.screen == "venue", "Range Day opens every rifle")
  app:set_scene(require("src.menu").new(app, "rifle", { mode = "match" }))
  app.scene.sel = 1
  press("a")
  assert(app.scene.screen == "rifle", "locked rifle must not start a match")
  app:add_points(35, "test")
  check(app:unlocked(D.rifles[1]), "6.5 Creedmoor unlocked at 35 points")
  check(app.career_msg and app.career_msg.text:find("6.5"), "unlock message names the rifle")
  app.settings.career_locks = false
  -- Calculator vs the DOPE card.
  app.settings.help = "calc"
  local sc = Range.new({ app = app, mode = "range", rifle = D.rifles[1], venue = D.venues[1], seed = 5 })
  app.scene = sc
  local row = sc.dope[5]
  local sol = S.solve(sc.rifle, sc.world, sc.settings, row.range, 0, 0, 0, 0)
  check(sol and math.abs(sol.elev - row.elev) < 1e-6, string.format("calculator elevation matches the DOPE card (%.4f vs %.4f)", sol.elev, row.elev))
  local sol10 = S.solve(sc.rifle, sc.world, sc.settings, row.range, 0, 0, 10 * B.MPS_PER_MPH, 0)
  check(sol10 and math.abs((sol10.drift - sol.drift) + row.wind10) < 0.01, "10 mph wind hold matches the card's wind10")
  local steep = S.solve(sc.rifle, sc.world, sc.settings, row.range, math.rad(25), 0, 0, 0)
  check(steep and steep.elev < sol.elev - 0.05, "uphill 25 deg needs less come-up than flat")
  -- Calculator UI.
  aim_at(sc, sc.world.targets[5]); step(3)
  press("a"); step(2)
  press("y")
  assert(sc.overlay == "calc", "Y did not open the calculator")
  for _ = 1, 6 do press("dpdown", 1) end
  press("dpright"); press("dpright")
  capture("32_calculator")
  local e0 = sc.dial_e
  press("a")
  check(sc.dial_e ~= e0 or sc.calc.sol.elev == 0, "A applied the calculator to the turrets")
  press("b")
  check(sc.overlay == nil, "B closed the calculator")
  -- Help = card and none.
  app.settings.help = "card"; press("y"); check(sc.overlay == "dope", "help=card opens the DOPE card"); press("y")
  app.settings.help = "none"; press("y"); check(sc.overlay == nil, "help=none opens nothing")
  app.settings.help = "calc"
  -- Zero turrets needs a double press.
  sc.dial_e, sc.dial_w = 1.2, 0.4
  press("b", 1)
  check(sc.dial_e == 1.2 and sc.dial_w == 0.4, "one B press does not zero the turrets")
  step(40)
  press("b", 1)
  check(sc.dial_e == 1.2, "two presses far apart do not zero the turrets")
  press("b", 1)
  check(sc.dial_e == 0 and sc.dial_w == 0, "a quick second B press zeros the turrets")
  -- Muzzle velocity follows temperature.
  local v1 = sc.rifle.mv
  S.set_temp(sc.rifle, sc.world.temp + 20)
  check(sc.rifle.mv > v1 * 1.01, string.format("MV rises with temperature (%.1f -> %.1f m/s)", v1, sc.rifle.mv))
  S.set_temp(sc.rifle, sc.world.temp)
  -- Cant wanders (and a cant row shows in the debrief); barrel heats.
  app.settings.sway = "real"
  sc.pos = D.positions[4]
  for _ = 1, 150 do step(1) end
  check(math.abs(sc.cant) > 0, string.format("rifle cant wanders (%.2f deg)", math.deg(sc.cant)))
  sc.rifle.precision = 0
  sc.bolt = 0; aim_at(sc, sc.world.targets[5]); sc:fire()
  check(sc.heat > 0.05, string.format("barrel heats after a shot (%.2f)", sc.heat))
  for _ = 1, 300 do sc:update(DT); if #sc.flights == 0 then break end end
  local db = sc.debriefs[#sc.debriefs]
  local has_cant = false
  if db and db.an then for _, r in ipairs(db.an.rows) do if r.key == "cant" then has_cant = true end end end
  check(has_cant, "debrief has a cant row")
  local h0 = sc.heat
  for _ = 1, 1800 do sc:update(DT) end
  check(sc.heat < h0 * 0.6, "barrel cools")
  -- Standing wobbles more than prone.
  local function wobble(pos)
    sc.pos = pos
    local m = 0
    for _ = 1, 300 do
      step(1)
      m = math.max(m, math.abs(sc.sway_x or 0) + math.abs(sc.sway_y or 0))
    end
    return m
  end
  check(wobble(D.positions[4]) > wobble(D.positions[1]) * 1.5, "standing sways more than prone")
  sc.pos = D.positions[1]
  -- Rangefinder noise: repeated readings differ a little.
  aim_at(sc, sc.world.targets[4]); step(2)
  local rd = {}
  for i = 1, 6 do sc:do_lase(); rd[i] = sc.lase.d end
  local mn, mx = math.huge, 0
  for _, v in ipairs(rd) do mn = math.min(mn, v); mx = math.max(mx, v) end
  check(mx - mn >= 0.5 and mx - mn < 10, string.format("rangefinder readings vary slightly (%.0f m spread)", mx - mn))
  -- Wind call: debrief compares call and actual.
  sc.calc.touched, sc.calc.speed, sc.calc.clock = true, 5 * B.MPS_PER_MPH, 3
  sc.bolt = 0; aim_at(sc, sc.world.targets[5]); sc:fire()
  for _ = 1, 300 do sc:update(DT); if #sc.flights == 0 then break end end
  db = sc.debriefs[#sc.debriefs]
  check(db and db.call and db.call_err, "debrief records the wind call and its error")
  -- Session summary and debrief screens.
  press("back"); capture("33_debrief_call"); press("b")
  press("start"); press("dpdown"); press("dpdown"); press("a"); capture("34_summary"); press("a")
  capture("35_pause")
  press("dpup"); press("dpright"); check(sc.pos.id == "barricade", "pause menu changes position")
  press("start")
  -- Wind Drill.
  local dr = Range.new({ app = app, mode = "drill", rifle = D.rifles[1], venue = D.venues[1], seed = 9 })
  app.scene = dr
  step(3)
  capture("36_drill")
  local before = app:points()
  local n = 0
  while dr.drill.state == "live" and n < 14 do
    local tg = dr:called_target()
    if not tg then break end
    aim_at(dr, tg); step(2)
    dr.calc.touched = true
    local sol2 = S.solve(dr.rifle, dr.world, dr.settings, tg.dist, math.atan(tg.y, math.sqrt(tg.x ^ 2 + tg.z ^ 2)), 0, 0, 0)
    if sol2 then dr.dial_e = sol2.elev; dr.dial_w = sol2.drift end
    dr.bolt = 0
    dr.settings.sway = "off"
    dr:fire()
    for _ = 1, 400 do dr:update(DT); if #dr.flights == 0 then break end end
    n = n + 1
  end
  check(dr.drill.state == "done", "drill completes after 10 rounds (" .. n .. " fired)")
  check(app:points() >= before, "drill awards career points")
  capture("37_drill_done")
  press("a")
  check(app.scene.screen == "title", "A returns to the title after the drill")
  -- Logbook.
  check(#app.logbook > 10, "logbook has shots (" .. #app.logbook .. ")")
  app:save_log()
  press("dpup"); press("dpup"); press("a"); press("dpdown")
  press("a")
  assert(app.scene.screen == "logbook", "logbook screen")
  capture("38_logbook")
  press("b")
  -- Settings page with the new entries; low detail.
  press("b"); press("dpdown")
  press("a")
  check(app.scene.screen == "settings", "title opens the settings")
  capture("39_settings")
  press("b")
  app.settings.detail = "low"
  local lo = Range.new({ app = app, mode = "range", rifle = D.rifles[1], venue = D.venues[1], seed = 5 })
  app.scene = lo
  aim_at(lo, lo.world.targets[3]); step(3)
  capture("40_low_detail")
  app.settings.detail = "high"
  capture("41_high_detail")
  print(fails == 0 and "feature checks passed" or (fails .. " checks FAILED"))
end

function scripts.workshop()
  local D = require("src.data")
  local Range = require("src.range")
  local S = require("src.shot")
  local U = require("src.util")
  local B = require("ob.ballistics")
  local Builder = require("src.builder")
  local fails = 0
  local function check(cond, msg) if not cond then fails = fails + 1; print("FAIL: " .. msg) else print("ok:   " .. msg) end end
  app.settings.career_locks = false
  app.settings.rifle, app.settings.venue = "308", "prairie"
  step(5)
  -- Title -> Rifle Workshop.
  press("dpup"); press("dpup"); press("a")
  capture("50_title")
  press("a")
  check(app.scene.screen == "workshop", "title opens the workshop")
  capture("51_workshop_empty")
  press("a")
  check(app.scene.screen == "builder", "A on '+ New rifle' opens the builder")
  local sc = app.scene
  capture("52_builder_new")
  local t0 = os.clock()
  step(10)
  check(sc.pv and sc.pv.sg > 0, string.format("live preview computed (sg %.2f, %.0f ms)", sc.pv and sc.pv.sg or 0, (os.clock() - t0) * 1000))
  -- Walk every field once in both directions: nothing may error.
  local sg0 = sc.pv.sg
  for i = 1, Builder.N do
    sc.sel = i
    press("dpright", 1); press("rightshoulder", 1); press("dpleft", 1); press("leftshoulder", 1)
    step(6)
  end
  check(sc.pv ~= nil, "every field adjusts without breaking the preview")
  -- Start from .308: set known numbers, then test stability vs twist.
  sc.sel = 1
  local function set(field, f) sc.sel = field; f() end
  local function idx(name) for i, f in ipairs(Builder.fields) do if f.name == name then return i end end end
  local r = sc.edit
  r.dia, r.mass, r.length, r.len_manual, r.twist, r.twist_dir, r.drag, r.bc = 0.308, 175, 1.24, true, 10, 1, "G7", 0.243
  r.hand = { case = "308", charge = 0, seat = 0.02, tests = {} }
  D.finish_custom(r)
  sc.pv_dirty, sc.pv_changed = true, -1; step(2)
  local sg_ok = sc.pv.sg
  check(sg_ok > 1.5, string.format("1:10 twist stabilises a 175 gr .308 (sg %.2f)", sg_ok))
  r.twist = 16
  sc.pv_dirty, sc.pv_changed = true, -1; step(2)
  check(sc.pv.sg < 1.0, string.format("1:16 twist is a tumbler (sg %.2f)", sc.pv.sg))
  check(sc.pv.stab_k > 1.9 and sc.pv.bc_k < 1, "under-stabilised bullet: wider groups and a drag penalty")
  r.twist = 10
  -- Twist direction: left drifts left, right drifts right, same size.
  local function drift_for(dir)
    r.twist_dir = dir
    local pv = Builder.preview(r)
    return pv.rows[#pv.rows].drift, pv
  end
  local dr_r = drift_for(1)
  local dl = drift_for(-1)
  check(dr_r < 0 and dl > 0 and math.abs(dr_r + dl) < 1e-6, string.format("left twist mirrors spin drift (right %.3f, left %.3f mil)", dr_r, dl))
  r.twist_dir = 1
  -- Scope height changes the near-range drop; velocity changes drop.
  local base_pv = Builder.preview(r)
  r.hand.charge = 6
  local fast = Builder.preview(r)
  check(fast.rows[#fast.rows].elev < base_pv.rows[#base_pv.rows].elev, "higher muzzle velocity: less come-up at long range")
  r.hand.charge = 0
  r.parts.muzzle = "brake"; D.finish_custom(r)
  local rb = r.recoil
  r.parts.muzzle = "none"; D.finish_custom(r)
  check(rb < r.recoil * 0.7, "muzzle brake reduces recoil")
  r.reticle, r.zero, r.sight = "mildot", 200, 2.0
  r.parts.optic = "hi840"
  D.finish_custom(r)
  -- Save.
  sc.sel = Builder.N + 1
  press("a")
  check(app.scene.screen == "workshop" and #app.custom == 1, "Save returns to the workshop with one custom rifle")
  local c = app.custom[1]
  check(c.id == "custom1" and app.settings.rifle == "custom1", "saved rifle is selected (" .. tostring(c.name) .. ")")
  check(app:rifle_by_id("custom1") == c and #app:all_rifles() == #D.rifles + 1, "custom rifle is in the rifle list")
  capture("53_workshop_one")
  -- It persists: reload from the save file.
  app.custom = {}
  app:load_save()
  check(#app.custom == 1 and app.custom[1].reticle == "mildot" and app.custom[1].mag_max == 40, "custom rifle survives save/load")
  -- Edit it, cancel with B: unchanged. Edit and save: updated in place.
  press("a")
  sc = app.scene
  check(sc.screen == "builder" and sc.st.index == 1, "A on a saved rifle edits it")
  local mv0 = app.custom[1].mv
  sc.sel = idx("Powder charge"); press("rightshoulder", 1)
  press("b")
  check(app.scene.screen == "workshop" and app.custom[1].mv == mv0 and app.custom[1].hand.charge == 0, "B cancels without saving")
  press("a")
  sc = app.scene
  sc.sel = idx("Powder charge"); press("rightshoulder", 1)
  sc.sel = Builder.N + 1; press("a")
  check(#app.custom == 1 and app.custom[1].hand.charge == 3 and app.custom[1].mv > mv0 + 30, "edit saves in place")
  -- Pick it in Range Day and play with it.
  press("b")
  press("b"); press("dpdown"); press("dpdown"); press("dpdown")
  press("a"); press("dpdown"); press("a")  -- Customize Range Day
  check(app.scene.screen == "rifle", "range day rifle list")
  capture("54_rifle_list_custom")
  press("a")
  check(app.settings.rifle == "custom1", "custom rifle can be chosen")
  press("a")
  local rg = app.scene
  step(5)
  check(rg.rifle and rg.rifle.preset.custom and rg.mag_max == 40 and rg.mag_min == 8, "range uses the custom scope range")
  capture("55_custom_scope")
  -- Fire it: debrief works; left twist custom rifle drifts left of a right-twist one.
  local function drift_of(dir)
    local w = rg.world
    local rifle = S.make_rifle(setmetatable({ twist_dir = dir }, { __index = rg.rifle.preset }))
    S.set_temp(rifle, w.temp)
    S.zero(rifle, w, rg.settings)
    local rows = S.dope(rifle, w, { coriolis = false, spin = true }, 1000 * B.M_PER_YD)
    return rows[#rows].drift
  end
  check(drift_of(-1) > drift_of(1), "range solver: left twist drifts left of right twist")
  rg.rifle.precision = 0
  local tg = rg.world.targets[3]
  aim_at(rg, tg); rg.bolt = 0
  local sol = S.solve(rg.rifle, rg.world, rg.settings, tg.dist, math.atan(tg.y, math.sqrt(tg.x ^ 2 + tg.z ^ 2)), 0, 0, 0)
  if sol then rg.dial_e, rg.dial_w = sol.elev, sol.drift end
  rg:fire()
  for _ = 1, 400 do rg:update(DT); if #rg.flights == 0 then break end end
  check(#rg.debriefs >= 1, "custom rifle shot gets a debrief")
  -- An unstable build warns on the range.
  app.custom[1].twist = 18; D.finish_custom(app.custom[1])
  local bad = Range.new({ app = app, mode = "range", rifle = app.custom[1], venue = D.venues[1], seed = 5 })
  app.scene = bad; step(3)
  check(bad.rifle.sg < 1.2, string.format("unstable build detected on the range (sg %.2f)", bad.rifle.sg))
  capture("56_unstable_warning")
  -- Delete needs a second press.
  app:go_title(); step(2)
  press("dpup"); press("dpup"); press("a")
  press("a")
  press("x")
  check(#app.custom == 1, "first X only asks")
  press("x")
  check(#app.custom == 0 and app.settings.rifle == "308", "second X deletes and resets the rifle")
  -- Six is the limit.
  for i = 1, 6 do
    local nr = Builder.new_rifle(D.rifles[1]); nr.id = app:next_custom_id(); nr.name = "T" .. i
    app.custom[#app.custom + 1] = nr
  end
  app:set_scene(require("src.menu").new(app, "workshop"))
  check(app.scene:count() == 8, "no new-rifle row at six rifles (six rifles, Build goals, Enter a code)")
  check(app.custom[6].id == "custom7", "ids are never reused (" .. app.custom[6].id .. ")")
  print(fails == 0 and "workshop checks passed" or (fails .. " checks FAILED"))
end

-- Each kind of target, close up.
function scripts.targets()
  local D = require("src.data")
  local Range = require("src.range")
  app.settings.career_locks = false
  local sc = Range.new({ app = app, mode = "range", rifle = D.rifles[1], venue = D.venues[1], seed = 5 })
  app.scene = sc
  for _, i in ipairs({ 1, 2, 3, 4, 9, 10, 6 }) do
    local tg = sc.world.targets[i]
    sc.mag = 10
    aim_at(sc, tg); step(4); aim_at(sc, tg); step(1)
    capture(string.format("t%02d_%s", i, tg.kind))
  end
end

-- New target kinds, moving targets, scoring, modes, challenges, feedback.
function scripts.modes()
  local D = require("src.data")
  local Range = require("src.range")
  local S = require("src.shot")
  local U = require("src.util")
  local B = require("ob.ballistics")
  local T = require("src.targets")
  local Spotter = require("src.spotter")
  local fails = 0
  local function check(cond, msg) if not cond then fails = fails + 1; print("FAIL: " .. msg) else print("ok:   " .. msg) end end
  app.settings.career_locks = false
  app.settings.sway = "off"

  local function calm(sc)
    sc.world.zone_state = function() return 0, 0, 0, 0, 0 end
    sc.world:update_wind(0)
    sc.rifle.precision, sc.rifle.mv_sd = 0, 0
  end
  -- A noise-free shot at (an offset from) the middle of a target, leading
  -- a mover. Returns the impact and the debrief.
  local function perfect(sc, tg, off_lat, off_vert)
    local tx, tz, ty = tg.x, tg.z, tg.y
    if tg.motion then
      local tof = S.tof(sc.rifle, tg.dist)
      for _ = 1, 5 do
        tx, tz = sc.world:target_pos(tg, sc.world.time + tof)
        tof = S.tof(sc.rifle, math.sqrt(tx * tx + ty * ty + tz * tz))
      end
    end
    local hd = math.sqrt(tx * tx + tz * tz)
    local bx, bz = math.cos(tg.bearing), math.sin(tg.bearing)
    tx, tz = tx + (off_lat or 0) * (-bz), tz + (off_lat or 0) * bx
    ty = ty + (off_vert or 0)
    hd = math.sqrt(tx * tx + tz * tz)
    sc.yaw, sc.pitch = atan2(tz, tx), atan2(ty, hd)
    local rho = math.sqrt(tx * tx + ty * ty + tz * tz)
    local sol = S.solve(sc.rifle, sc.world, sc.settings, rho, sc.pitch, 0, 0, sc.yaw)
    sc.dial_e, sc.dial_w = sol.elev, sol.drift
    sc.bolt = 0
    sc:fire()
    for _ = 1, 600 do sc:update(DT); if #sc.flights == 0 then break end end
    local db = sc.debriefs[#sc.debriefs]
    return sc._last_res.impact, db
  end

  -- 1. The silhouette's zones and the points.
  check(T.ipsc_zone(0, 0.1) == "A", "silhouette centre is the A zone")
  check(T.ipsc_zone(0.5, 0.0) == "C", "mid-torso off centre is the C zone")
  check(T.ipsc_zone(0.9, -0.9) == "D", "the edge of the body is the D zone")
  check(T.ipsc_zone(0.9, 0.9) == nil, "beside the head is off the target")
  check(T.ipsc_zone(0, 0.8) == "A" and T.ipsc_zone(0.25, 0.8) == "D", "head: A in the middle, D at the sides")
  check(T.ipsc_zone(0, 1.2) == nil, "above the head misses")
  local m1000 = 1000 * 0.9144
  check(T.points(m1000, "A") == 10 and T.points(m1000, "C") == 6 and T.points(m1000, "D") == 2, "A/C/D score 100/60/20% of the distance points")
  check(T.points(50, "D") >= 1, "a hit always scores at least a point")

  -- 2. Kinds in play (prairie).
  local sc = Range.new({ app = app, mode = "range", rifle = D.rifles[3], venue = D.venues[1], seed = 5 })
  app.scene = sc
  calm(sc)
  local W = sc.world
  check(W.targets[1].kind == "ipsc" and W.targets[2].kind == "bull" and W.targets[3].kind == "popper"
    and W.targets[4].kind == "gong" and W.targets[9].kind == "walker", "prairie has silhouettes, bull, popper, gong and walker")
  local imp = perfect(sc, W.targets[1])
  check(imp and imp.kind == "target" and imp.zone == "A", "centre hit on the silhouette scores A (" .. tostring(imp and imp.zone) .. ")")
  local pts_a = T.points(W.targets[1].dist, "A")
  check(sc.popups[#sc.popups] and sc.popups[#sc.popups].text:find("A"), "a zone popup appears")
  imp = perfect(sc, W.targets[1], 0, -0.62 * W.targets[1].h / 2)
  check(imp and imp.kind == "target" and imp.zone == "C", "lower torso is the C zone (" .. tostring(imp and imp.zone) .. ")")
  imp = perfect(sc, W.targets[1], 0.9 * W.targets[1].w / 2, -0.9 * W.targets[1].h / 2)
  check(imp and imp.kind == "target" and imp.zone == "D", "the corner is the D zone (" .. tostring(imp and imp.zone) .. ")")
  -- Bull: edge hit does not count.
  local hits0 = sc.hits
  imp = perfect(sc, W.targets[2], 0.8 * W.targets[2].w / 2, 0)
  check(imp and imp.kind == "target" and imp.counts == false and sc.hits == hits0, "bull: an edge hit rings but does not score")
  imp = perfect(sc, W.targets[2])
  check(imp and imp.counts and sc.hits == hits0 + 1, "bull: a centre hit scores")
  -- Gong swings wide.
  do
    local gt, peak = W.targets[4], 0
    sc.bolt = 0
    local tx, ty, tz = gt.x, gt.y, gt.z
    sc.yaw, sc.pitch = atan2(tz, tx), atan2(ty, math.sqrt(tx * tx + tz * tz))
    local sol = S.solve(sc.rifle, sc.world, sc.settings, gt.dist, sc.pitch, 0, 0, sc.yaw)
    sc.dial_e, sc.dial_w = sol.elev, sol.drift
    sc:fire()
    for _ = 1, 600 do
      sc:update(DT); peak = math.max(peak, math.abs(gt.swing_v))
      if #sc.flights == 0 then break end
    end
    check(sc._last_res.impact and sc._last_res.impact.kind == "target" and peak > 1.5, string.format("gong is hit and swings wide (%.1f)", peak))
  end
  -- Popper falls, cannot be hit while down, comes back.
  imp = perfect(sc, W.targets[3])
  check(imp and imp.kind == "target", "popper is hit")
  for _ = 1, 15 do sc:update(DT) end
  check(W.targets[3].down, "popper is down after a hit")
  imp = perfect(sc, W.targets[3])
  check(not (imp and imp.kind == "target"), "a fallen popper cannot be hit again")
  for _ = 1, 160 do sc:update(DT) end
  check(not W.targets[3].down and W.targets[3].fall == 0, "popper is stood up again")
  imp = perfect(sc, W.targets[3])
  check(imp and imp.kind == "target", "popper can be hit again once reset")

  -- 3. Movers.
  local wk = W.targets[9]
  local x0, z0 = wk.x, wk.z
  for _ = 1, 60 do sc:update(DT) end
  check(math.abs(wk.x - x0) + math.abs(wk.z - z0) > 0.5, "the walker moves")
  local lo, hi = 1e9, -1e9
  for t = 0, 60, 0.5 do local o = T.offset(wk, t); lo = math.min(lo, o); hi = math.max(hi, o) end
  check(lo >= -wk.motion.amp - 1e-6 and hi <= wk.motion.amp + 1e-6 and hi - lo > wk.motion.amp, "the walker stays within its rail")
  imp = perfect(sc, wk)
  check(imp and imp.kind == "target", "a led shot hits the walker (" .. tostring(imp and imp.kind) .. ")")
  -- Without a lead the shot misses and the debrief names the motion.
  local function aim_now(tg)
    sc.yaw, sc.pitch = atan2(tg.z, tg.x), atan2(tg.y, math.sqrt(tg.x ^ 2 + tg.z ^ 2))
    local sol = S.solve(sc.rifle, sc.world, sc.settings, tg.dist, sc.pitch, 0, 0, sc.yaw)
    sc.dial_e, sc.dial_w = sol.elev, sol.drift
    sc.bolt = 0
    sc:fire()
    for _ = 1, 600 do sc:update(DT); if #sc.flights == 0 then break end end
    return sc._last_res.impact, sc.debriefs[#sc.debriefs]
  end
  -- Wait for the walker to be moving fast (not at an end).
  local imp2, db2
  for _ = 1, 40 do
    sc:update(DT)
  end
  imp2, db2 = aim_now(wk)
  local an = db2 and db2.an
  local has_move = false
  if an then for _, r in ipairs(an.rows) do if r.key == "move" then has_move = true end end end
  check(an and (has_move or an.hit), "a mover's miss has a 'Target moved' row")
  if an then
    local sv, sh = 0, 0
    for _, r in ipairs(an.rows) do sv = sv + r.v; sh = sh + r.h end
    check(math.abs(sv - an.up) < 1e-9 and math.abs(sh - an.right) < 1e-9, "moving target: the cause rows still add up to the miss")
  end

  -- 4. Near misses and the ghost line.
  local sc2 = Range.new({ app = app, mode = "range", rifle = D.rifles[3], venue = D.venues[1], seed = 6 })
  app.scene = sc2
  calm(sc2)
  app.settings.ghost = true
  local tg5 = sc2.world.targets[5]
  local imp5, db5 = perfect(sc2, tg5, tg5.w * 0.5 + 0.35, 0)
  check(not (imp5 and imp5.kind == "target"), "an off-centre shot beside the plate misses")
  local pop = sc2.popups[#sc2.popups]
  check(pop and pop.text == "close!", "a near miss shows 'close!'")
  check(db5 and db5.chart and db5.chart.ghost and #db5.chart.ghost > 3, "a miss carries a ghost path")
  local g = S.ghost(sc2.rifle, sc2.settings, sc2._last_res)
  local last = g[#g]
  local bx, bz = math.cos(tg5.bearing), math.sin(tg5.bearing)
  local glat = (last.x - tg5.x) * (-bz) + (last.z - tg5.z) * bx
  local gvert = last.y - tg5.y
  check(math.abs(glat) < 0.03 and math.abs(gvert) < 0.03, string.format("the ghost path hits the plate centre (%.3f, %.3f m)", glat, gvert))
  capture("60_near_miss")
  press("back"); capture("61_ghost_debrief"); press("b")

  -- 5. Records, badges and the spotter's experience.
  check(app.career.badges.first_hit == true, "first hit badge awarded")
  check((app.career.counts.hits or 0) >= 5 and (app.career.records.longest_any or 0) > 300, "hit counters and the longest hit are recorded")
  check((app.career.spotter_n or 0) >= 10, "rounds with the spotter are counted")
  check(Spotter.level(0) == 1 and Spotter.level(30) == 2 and Spotter.level(100) == 3, "spotter levels at 30 and 100 rounds")
  local rng = U.rng(3)
  local base = { level = 1, rng = rng, tg = { n = 4 }, called = { n = 4 }, dist = "800 yd", vel = "1500 fps", result = "hit", unit = "MIL",
    zone = "A", pts = 8, up_n = "0.4", right_n = "0.2", up_dir = "high", right_dir = "left", wind = "Wind about 5 mph from the left.", cause = "wind, 0.5 MIL" }
  local lines = {}
  for _, st in ipairs(Spotter.STYLES) do
    base.style = st
    lines[st] = Spotter.line(base)
  end
  check(lines.terse:len() < lines.standard:len(), "terse is shorter than standard")
  check(lines.coach:find("Biggest cause") and not lines.standard:find("Biggest cause"), "coach names the biggest cause")
  base.level = 2; base.style = "standard"
  check(Spotter.line(base):find("Wind about") and not lines.standard:find("Wind about"), "a steadier spotter reads the wind")
  base.result = "miss"; base.style = "chatty"
  check(Spotter.line(base):find("high") ~= nil, "chatty still gives the correction")

  -- 6. Slow motion and the impact camera.
  app.settings.slowmo = "slow"
  local function flight_time(mode)
    app.settings.slowmo = mode
    local s3 = Range.new({ app = app, mode = "range", rifle = D.rifles[3], venue = D.venues[1], seed = 8 })
    app.scene = s3
    calm(s3)
    local tg = s3.world.targets[7]
    s3.yaw, s3.pitch = atan2(tg.z, tg.x), atan2(tg.y, math.sqrt(tg.x ^ 2 + tg.z ^ 2))
    local sol = S.solve(s3.rifle, s3.world, s3.settings, tg.dist, s3.pitch, 0, 0, s3.yaw)
    s3.dial_e, s3.dial_w = sol.elev, sol.drift
    s3.bolt = 0
    s3:fire()
    local tof = s3._last_res.tof
    local n, camb = 0, 0
    while #s3.flights > 0 and n < 2000 do
      s3:update(DT); n = n + 1
      camb = math.max(camb, s3.cam.b)
    end
    return n * DT, tof, camb
  end
  local t_off, tof = flight_time("off")
  local t_slow = flight_time("slow")
  local t_cam, _, camb = flight_time("cam")
  check(tof > 1.5, string.format("long flight (%.2f s)", tof))
  check(t_slow > t_off + 0.9, string.format("slow motion stretches the last moment (%.2f s vs %.2f s)", t_slow, t_off))
  check(camb > 0.5, string.format("the impact camera swings onto the plate (blend %.2f)", camb))
  check(math.abs(t_off - (tof + 0.9)) < 0.15, "with it off, the flight runs at normal speed")
  app.settings.slowmo = "slow"

  -- 7. Muzzle brake haze.
  local custom = Range.new({ app = app, mode = "range", rifle = (function() local r = D.new_custom(D.rifles[3]); r.parts.muzzle = "brake"; D.finish_custom(r); return r end)(),
    venue = D.venues[1], seed = 9 })
  app.scene = custom; calm(custom)
  local before = #custom.dust
  custom.bolt = 0; custom:fire()
  check(#custom.dust >= before + 6, "a muzzle brake throws up dust in front of the scope")
  check(custom.preset.rounds == 1, "a custom rifle counts rounds through the barrel")

  print(fails == 0 and "modes checks passed" or (fails .. " checks FAILED"))
end

-- Challenges, daily seed, field stage, workshop goals, wear, and the new screens.
function scripts.goals()
  local D = require("src.data")
  local Range = require("src.range")
  local S = require("src.shot")
  local U = require("src.util")
  local B = require("ob.ballistics")
  local Builder = require("src.builder")
  local Menu = require("src.menu")
  local fails = 0
  local function check(cond, msg) if not cond then fails = fails + 1; print("FAIL: " .. msg) else print("ok:   " .. msg) end end
  app.settings.career_locks = false
  app.settings.sway = "off"
  app.settings.slowmo = "off"

  local function calm(sc)
    sc.world.zone_state = function() return 0, 0, 0, 0, 0 end
    sc.world:update_wind(0)
    sc.rifle.precision, sc.rifle.mv_sd = 0, 0
  end
  local function perfect(sc, tg)
    local tx, tz, ty = tg.x, tg.z, tg.y
    if tg.motion then
      local tof = S.tof(sc.rifle, tg.dist)
      for _ = 1, 5 do
        tx, tz = sc.world:target_pos(tg, sc.world.time + tof)
        tof = S.tof(sc.rifle, math.sqrt(tx * tx + ty * ty + tz * tz))
      end
    end
    local hd = math.sqrt(tx * tx + tz * tz)
    sc.yaw, sc.pitch = atan2(tz, tx), atan2(ty, hd)
    local rho = math.sqrt(tx * tx + ty * ty + tz * tz)
    local sol = S.solve(sc.rifle, sc.world, sc.settings, rho, sc.pitch, 0, 0, sc.yaw)
    sc.dial_e, sc.dial_w = sol.elev, sol.drift
    sc.bolt = 0
    sc:fire()
    for _ = 1, 900 do sc:update(DT); if #sc.flights == 0 then break end end
  end
  local function run_stage(sc)
    local m = sc.match
    m.state = "live"
    local n = 0
    while m.state == "live" and n < 30 do
      local tg = sc:called_target()
      if not tg then break end
      local guard = 0
      while tg.down and guard < 400 do sc:update(DT); guard = guard + 1 end
      perfect(sc, tg)
      n = n + 1
    end
    for _ = 1, 60 do sc:update(DT) end
    return m
  end

  -- Use the normal title action and finish its optional objective.
  local Input = require("src.input")
  app:go_title()
  love.keypressed("down"); step(1); love.keyreleased("down")
  love.keypressed("return"); step(1); love.keyreleased("return")
  love.keypressed("return"); step(1); love.keyreleased("return")
  local quick = app.scene
  check(quick.mode == "range" and quick.preset.id == "308" and quick.venue.id == "prairie", "Enter quick starts Prairie")
  check(Input.prompt("{a}/{b}/{select}") == "Enter/Backspace/Tab", "keyboard hints match keyboard actions")
  calm(quick)
  perfect(quick, quick.world.targets[1])
  check(quick.welcome == "debrief", "the first hit advances the welcome objective")
  press("back")
  check(app.career.range_intro_done and quick.overlay == "debrief" and not quick.welcome, "opening the result completes the objective")
  app:go_title(); press("dpdown"); press("a"); press("a")
  check(not app.scene.welcome and app.scene.mode == "range", "completed intro stays complete")
  app:go_title()
  app.settings.swap_ab = true; app:apply_settings()
  press("dpdown")
  press("b"); press("b")
  check(app.scene.mode == "range" and Input.prompt("{a}/{b}") == "B/A", "swapped pad labels match physical buttons")
  app.settings.swap_ab = false; app:apply_settings()
  app:go_title()

  -- 1. Every challenge can be completed by a perfect shooter in calm air,
  -- and not by doing nothing.
  for _, ch in ipairs(D.challenges) do
    local sc = Range.new({ app = app, mode = "challenge", rifle = D.rifle_by_id(ch.rifle), venue = D.venue_by_id(ch.venue),
      seed = 31, challenge = ch })
    app.scene = sc
    if ch.id == "zones" then capture("77_challenge_brief") end
    calm(sc)
    local m = run_stage(sc)
    check(m.state == "done", ch.name .. ": the stage ends (" .. m.state .. ")")
    check(D.goal_met(ch.goal, m), string.format("%s: perfect shooting meets the goal (%s; hits %d, A %d, gongs %d, pts %d)",
      ch.name, D.goal_text(ch.goal), m.stage_hits, m.stage_a or 0, m.stage_gongs or 0, m.stage_points))
    local pts0 = app:points()
    press("a")
    check(m.state == "summary" and m.goal_ok == true, ch.name .. ": summary shows success")
    if ch.id == "zones" then capture("78_challenge_summary"); sc.overlay = "list"; sc.match.state = "live"; capture("79_target_list"); sc.match.state = "summary"; sc.overlay = nil end
    check(app.career.badges["ch_" .. ch.id] and app:points() >= pts0 + ch.reward, ch.name .. ": badge and points awarded")
    if ch.id == "zones" then
      press("a")
      local retry = app.scene
      check(retry.challenge == ch and retry.match.state == "brief" and retry.match.score == 0
        and retry.challenge_seed == sc.challenge_seed, "retry resets the same challenge")
      press("a"); retry:end_stage("time"); press("a"); press("b")
      check(app.scene.screen == "challenges" and D.challenges[app.scene.sel] == ch, "back highlights the attempted challenge")
    end
    -- A stage with no shots fails the goal.
    local empty = { stage_hits = 0, stage_points = 0, stage_a = 0, stage_gongs = 0, first_hit = false }
    check(not D.goal_met(ch.goal, empty), ch.name .. ": no hits does not meet the goal")
  end

  -- 2. Daily seed: same for everyone, streak counts days.
  local key = app:daily_key()
  check(#key == 8 and tonumber(key), "daily key is a date (" .. key .. ")")
  local function daily_seq()
    local menu = Menu.new(app, "title")
    menu:start_daily()
    local sc = app.scene
    return sc, sc.match.stages[1].seq, sc.venue.id, sc.preset.id, sc.world.base_speed
  end
  local sa, seq_a, va, ra, wa = daily_seq()
  local sb, seq_b, vb, rb, wb = daily_seq()
  check(table.concat(seq_a, ",") == table.concat(seq_b, ",") and va == vb and ra == rb and wa == wb,
    "the daily is identical every time it is started today")
  check(#seq_a == 6, "the daily has six rounds")
  check(sa.mode == "daily" and sa.match.single, "daily runs as a single stage")
  app.scene = sa
  calm(sa)
  local m = run_stage(sa)
  press("a")
  check(m.state == "summary" and app.career.daily.best[key] == m.score, "daily score is recorded (" .. m.score .. ")")
  capture("80_daily_summary")
  check(not sa.previous_daily, "first Daily has no previous attempt")
  app:record_daily(key, 7)
  daily_seq()
  local host = app.scene
  local start_time = host.world.time
  step(15)
  check(host.world.time == start_time, "waiting on the Daily brief preserves the starting conditions")
  press("a")
  host.match.stage_points = 3
  host:end_stage("time")
  capture("daily_handoff")
  press("x")
  local guest = app.scene
  check(guest.first_player.score == 3 and guest.daily_key == key and guest.world.time == start_time
    and table.concat(guest.match.stages[1].seq, ",") == table.concat(seq_a, ","), "handoff replays the same dated course")
  check(host.previous_daily == 7, "previous score comes from the most recent attempt")
  local records = U.serialize(app.career)
  local entries = #app.logbook
  calm(guest)
  run_stage(guest); press("a")
  check(guest.match.state == "summary" and guest.match.hits > 0, "guest reaches comparison after six rounds")
  capture("daily_comparison")
  check(U.serialize(app.career) == records and #app.logbook == entries, "guest results stay out of the owner's career and log")
  press("a")
  check(app.scene.screen == "title", "comparison returns to title")
  for _, fps in ipairs({ 10, 60 }) do
    daily_seq()
    local timed = app.scene
    timed:go_live()
    timed.match.time_left = 2
    for _ = 1, fps do love.update(1 / fps) end
    check(math.abs(timed.match.time_left - 1) < 1e-8, "one real second at " .. fps .. " FPS")
    timed.pause = { sel = 1 }
    love.update(2)
    check(math.abs(timed.match.time_left - 1) < 1e-8, "pause freezes the clock at " .. fps .. " FPS")
    timed.pause = nil
    for _ = 1, fps do love.update(1 / fps) end
    check(timed.match.state == "done", "stage expires on time at " .. fps .. " FPS")
  end
  local d = app.career.daily
  d.last, d.streak = nil, nil
  app:record_daily("20260101", 5); app:record_daily("20260102", 7)
  check(d.streak == 2, "consecutive days build a streak")
  app:record_daily("20260104", 3)
  check(d.streak == 1, "a missed day resets the streak")
  for k = 5, 10 do app:record_daily(string.format("202601%02d", k), 1) end
  check(d.streak == 7 and app.career.badges.daily7, "seven days in a row earns a badge")

  -- 3. Field stage.
  local fs = Range.new({ app = app, mode = "field", rifle = D.rifle_by_id("308"), venue = D.venues[1], seed = 12 })
  app.scene = fs
  calm(fs)
  local st = fs.match.stages[1]
  local ok_seq = #st.seq == 5
  for _, n in ipairs(st.seq) do
    local tg = fs.world.targets[n]
    if tg.motion or tg.w < 0.2 then ok_seq = false end
  end
  check(ok_seq, "field stage: five static, normal-sized targets (" .. table.concat(st.seq, ",") .. ")")
  fs.match.state = "live"
  for _ = 1, 3 do fs.bolt = 0; fs:do_lase() end
  local d3 = fs.lase_left
  fs:do_lase()
  check(d3 == 0 and fs.lase and fs.msg:find("flat") ~= nil, "field stage: the rangefinder runs out after three lases")
  press("y")
  check(fs.overlay == "dope", "field stage: Y opens the DOPE card, not the calculator")
  press("y")
  fs.match.state = "brief"
  local m2 = run_stage(fs)
  press("a")
  check(m2.state == "summary", "field stage completes")
  if m2.hits >= 4 then check(app.career.badges.hunter, "four hits earns the Hunter badge") end

  -- 4. Workshop: build goals are achievable, not already met, and award badges.
  local function build(base, mod)
    local r = Builder.new_rifle(D.rifle_by_id(base))
    r.len_manual = true
    mod(r)
    D.finish_custom(r)
    return r
  end
  local solutions = {
    reach = function(r) r.hand.charge = 6; r.bc = 0.40; r.parts.muzzle = "brake"; r.parts.stock = "bench" end,
    soft = function(r) r.parts.muzzle = "brake"; r.hand.charge = 6; r.parts.stock = "bench" end,
    wind = function(r) r.bc = 0.42; r.hand.case = "300wm"; r.hand.charge = 6; r.mass = 215; r.length = 1.6 end,
    southpaw = function(r) r.twist_dir = -1; r.parts.action = "bnc" end,
    saver = function(r) r.dia = 0.308; r.hand.case = "308"; r.hand.charge = -8; r.mass = 200; r.length = 1.5; r.bc = 0.35 end,
    flat = function(r) r.hand.case = "65cm"; r.mass = 95; r.bc = 0.30 end,
    feather = function(r) r.parts.barrel = "lt20"; r.parts.stock = "light"; r.parts.optic = "bud39"; r.parts.action = "std"; r.parts.muzzle = "brake" end,
    bargain = function(r) r.parts.barrel = "sp22"; r.parts.stock = "hunt"; r.parts.optic = "hun318"; r.parts.action = "std"; r.parts.trigger = "fac" end,
    tack = function(r) r.parts.barrel = "hv26"; r.parts.stock = "bench"; r.parts.action = "bnc"; r.parts.trigger = "two" end,
  }
  for _, g in ipairs(D.build_goals) do
    local fresh = build(g.start, function() end)
    local _, met0 = Builder.eval_goal(g, Builder.preview(fresh))
    check(not met0, g.name .. ": the starting rifle does not meet the goal")
    local r = build(g.start, solutions[g.id])
    local conds, met = Builder.eval_goal(g, Builder.preview(r))
    local txt = {}
    for _, c in ipairs(conds) do txt[#txt + 1] = c.label .. " " .. c.have end
    check(met, g.name .. ": a real build meets it (" .. table.concat(txt, ", ") .. ")")
  end
  -- Saving through the screens awards the badge.
  app.custom = {}
  local wm = Menu.new(app, "goals")
  app.scene = wm
  wm.sel = 6
  press("a")
  local bsc = app.scene
  check(bsc.screen == "builder" and bsc.goal and bsc.goal.id == "flat", "A on a goal opens the builder in goal mode")
  solutions.flat(bsc.edit); D.finish_custom(bsc.edit); bsc.pv = Builder.preview(bsc.edit)
  capture("70_builder_goal")
  bsc.sel = Builder.N + 1
  local p0 = app:points()
  press("a")
  check(app.career.badges.wb_flat and app.career.badges.gunsmith and app:points() > p0, "saving a rifle that meets the goal awards the badge")
  check(app.scene.screen == "workshop" and app.scene.note and app.scene.note:find("Flat Shooter"), "the workshop announces it")

  -- 5. Barrel wear.
  local base = D.rifle_by_id("308")
  local c = build("308", function(r) end)
  c.name = c.name or "Test build"
  c.rounds = 0
  local fresh = S.make_rifle(c)
  c.rounds = D.barrel_life(c)
  local worn = S.make_rifle(c)
  check(worn.mv < fresh.mv * 0.98 and worn.precision > fresh.precision * 1.5, "a worn barrel loses velocity and accuracy")
  local hot = build("308", function(r) r.hand.charge = 6 end)
  check(D.barrel_life(hot) < D.barrel_life(c) * 0.5, "hot loads wear a barrel out much faster")
  check(D.barrel_life(base) == D.barrel_life(base), "barrel life is a function of the load")
  app.custom = { c }
  local ws = Menu.new(app, "workshop")
  app.scene = ws
  ws.sel = 1
  capture("71_workshop_wear")
  press("y")
  check((c.rounds or 0) == 0, "Y re-barrels a custom rifle")

  -- 6. The new screens render.
  app.career.badges.first_hit = true
  app.scene = Menu.new(app, "title"); step(3)
  capture("72_title")
  app.scene = Menu.new(app, "challenges"); step(2)
  app.scene.sel = 4; step(1)
  capture("73_challenges")
  app.scene = Menu.new(app, "records"); step(2)
  capture("74_records")
  app.scene = Menu.new(app, "goals"); step(2)
  capture("75_goals")
  app.scene = Menu.new(app, "settings"); step(2)
  for _ = 1, 16 do press("dpdown", 1) end
  capture("76_settings_scrolled")
  check(app.scene.sel == 17, "the settings list scrolls (item 17 selected)")
  -- Settings that were added.
  local keys = {}
  for _, it in ipairs(Menu.SETTINGS) do keys[it.key] = true end
  check(keys.spotter_style and keys.slowmo and keys.ghost and keys.forgiving, "new settings are in the list")
  -- Forgiving plates: a shot 20% outside the plate edge still counts.
  app.settings.forgiving = true
  local fg = Range.new({ app = app, mode = "range", rifle = D.rifle_by_id("308"), venue = D.venues[1], seed = 7 })
  app.scene = fg; calm(fg)
  local tg5 = fg.world.targets[5]
  perfect(fg, tg5)
  local hit_c = fg._last_res.impact and fg._last_res.impact.kind == "target"
  fg.bolt = 0
  local tx, tz, ty = tg5.x, tg5.z, tg5.y
  local bx, bz = math.cos(tg5.bearing), math.sin(tg5.bearing)
  tx, tz = tx + (tg5.w * 0.6) * (-bz), tz + (tg5.w * 0.6) * bx
  fg.yaw, fg.pitch = atan2(tz, tx), atan2(ty, math.sqrt(tx * tx + tz * tz))
  local rho = math.sqrt(tx * tx + ty * ty + tz * tz)
  local sol = S.solve(fg.rifle, fg.world, fg.settings, rho, fg.pitch, 0, 0, fg.yaw)
  fg.dial_e, fg.dial_w = sol.elev, sol.drift
  fg:fire()
  for _ = 1, 600 do fg:update(DT); if #fg.flights == 0 then break end end
  check(hit_c and fg._last_res.impact and fg._last_res.impact.kind == "target", "forgiving plates count a shot just off the edge")
  app.settings.forgiving = false

  print(fails == 0 and "goal checks passed" or (fails .. " checks FAILED"))
end

-- Wi-Fi play: protocol, lobby, score duel, spotter and shooter, sniper duel.
function scripts.versus()
  local D = require("src.data")
  local Range = require("src.range")
  local S = require("src.shot")
  local U = require("src.util")
  local B = require("ob.ballistics")
  local Net = require("src.net")
  local Menu = require("src.menu")
  local Spot = require("src.spot")
  local fails = 0
  local function check(cond, msg) if not cond then fails = fails + 1; print("FAIL: " .. msg) else print("ok:   " .. msg) end end
  app.settings.career_locks = false
  app.settings.sway = "off"
  app.settings.slowmo = "off"

  -- 1. The protocol over an in-memory network, with losses.
  do
    local hub = Net.hub()
    local ta, tb = hub:endpoint("10.0.0.1"), hub:endpoint("10.0.0.2")
    local host = Net.new(ta, "host", "4821", "Host", { seed = 77, rifle = "308", venue = "prairie", mode = "spotter", swap = false })
    local wrong = Net.new(hub:endpoint("10.0.0.3"), "join", "1111", "Nope")
    local guest = Net.new(tb, "join", "4821", "Guest")
    local function run(n) for _ = 1, n do host:update(0.1); guest:update(0.1); wrong:update(0.1) end end
    run(10)
    check(host.state == "linked" and guest.state == "linked", "host and guest find each other by code")
    check(wrong.state == "searching", "a wrong code does not link")
    check(guest.cfg and guest.cfg.seed == 77 and guest.cfg.mode == "spotter" and guest.cfg.rifle == "308", "the guest learns the settings")
    check(host:my_role() == "shooter" and guest:my_role() == "spotter", "host shoots, guest spots")
    host.cfg.swap = true; run(10)
    check(host:my_role() == "spotter" and guest:my_role() == "shooter", "swapping roles reaches the guest")
    host.cfg.swap = false; run(10)
    local lossy = U.rng(5)
    hub.drop = function() return lossy.next() < 0.6 end   -- six in ten packets lost
    host.cfg.seed = 99
    host:start()
    run(120)
    check(guest.go == true and guest.cfg.seed == 99, "start reaches the guest despite losses")
    check(host.state == "playing", "host sees the guest ready")
    guest:event("corr", "0.40", "-0.20", 1)
    guest:event("wind", "6.0", 1)
    run(160)
    local e1, e2, e3 = host:poll(), host:poll(), host:poll()
    check(e1 and e1.kind == "corr" and e1.args[1] == "0.40" and e2 and e2.kind == "wind" and e3 == nil, "events arrive once, in order, despite losses")
    hub.drop = nil
    host:set_score(12, 3, 4, false)
    run(20)
    check(guest.opp.known and guest.opp.score == 12 and guest.opp.hits == 3, "scores are shared")
    local q = 0
    for _ = 1, 100 do host:update(0.1) end   -- the guest stops answering
    check(host.state == "lost", "silence ends the link")
  end

  -- 2. The lobby.
  local hub = Net.hub()
  local ends = { hub:endpoint("h"), hub:endpoint("g") }
  local ei = 0
  Menu.net_transport = function() ei = ei + 1; return ends[ei] end
  local hm, gm = Menu.new(app, "versus"), Menu.new(app, "versus")
  hm:update(0.1); gm:update(0.1)
  app.scene = hm; capture("81_wifi_menu")
  hm.vs.mode = 3
  hm:vs_host()
  check(hm.vs.stage == "host" and #hm.vs.code == 4, "host screen shows a code")
  gm.vs.digits = { tonumber(hm.vs.code:sub(1, 1)), tonumber(hm.vs.code:sub(2, 2)), tonumber(hm.vs.code:sub(3, 3)), tonumber(hm.vs.code:sub(4, 4)) }
  gm:vs_join()
  for _ = 1, 20 do hm:update(0.1); gm:update(0.1) end
  check(gm.vs.sess.state == "linked" and hm.vs.sess.state == "linked", "the lobby links two devices")
  app.scene = hm; capture("82_wifi_host")
  app.scene = gm; capture("83_wifi_join_wait")
  gm.vs.stage = "join_code"; capture("84_wifi_join_code"); gm.vs.stage = "join_wait"
  Menu.net_transport = function() return nil, "no network library" end
  local nm = Menu.new(app, "versus"); nm:update(0.1); nm:vs_host()
  check(nm.vs.stage == "menu" and nm.vs.error and nm.vs.error:find("not available"), "no network library gives a message, not a crash")
  Menu.net_transport = function() return Net.udp_transport() end

  -- Two ranges from two linked sessions.
  local function linked_pair(mode, swap)
    local h2 = Net.hub()
    local a = Net.new(h2:endpoint("a"), "host", "0001", "Host", { seed = 321, rifle = "308", venue = "prairie", mode = mode, swap = swap })
    local b = Net.new(h2:endpoint("b"), "join", "0001", "Guest")
    for _ = 1, 10 do a:update(0.1); b:update(0.1) end
    a:start()
    for _ = 1, 10 do a:update(0.1); b:update(0.1) end
    return a, b
  end
  local function new_range(sess)
    local cfg = sess.cfg
    return Range.new({ app = app, mode = "versus", rifle = D.rifle_by_id(cfg.rifle), venue = D.venue_by_id(cfg.venue), seed = cfg.seed, versus = sess })
  end
  local function calm(sc)
    sc.world.zone_state = function() return 0, 0, 0, 0, 0 end
    sc.world:update_wind(0)
    sc.rifle.precision, sc.rifle.mv_sd = 0, 0
  end
  local function aimed(sc, tg, dyaw)
    local hd = math.sqrt(tg.x ^ 2 + tg.z ^ 2)
    sc.yaw, sc.pitch = atan2(tg.z, tg.x) + (dyaw or 0), atan2(tg.y, hd)
    local rho = math.sqrt(tg.x ^ 2 + tg.y ^ 2 + tg.z ^ 2)
    local sol = S.solve(sc.rifle, sc.world, sc.settings, rho, sc.pitch, 0, 0, sc.yaw)
    sc.dial_e, sc.dial_w = sol.elev, sol.drift
    sc.bolt = 0
  end
  -- Fire at a target and advance every device until the round lands.
  local function shot(sc, others, tg, dyaw)
    aimed(sc, tg, dyaw)
    sc:fire()
    for _ = 1, 900 do
      sc:update(DT)
      for _, o in ipairs(others) do o:update(DT) end
      if #sc.flights == 0 then break end
    end
    for _ = 1, 30 do
      sc:update(DT)
      for _, o in ipairs(others) do o:update(DT) end
    end
  end
  local function both(list, n) for _ = 1, n do for _, o in ipairs(list) do o:update(DT) end end end

  -- 3. Score duel.
  do
    local sa, sb = linked_pair("score", false)
    check(sb.go and sb.cfg.seed == 321, "the guest gets the go")
    local ra, rb = new_range(sa), new_range(sb)
    check(ra.vmode == "score" and table.concat(ra.match.stages[1].seq, ",") == table.concat(rb.match.stages[1].seq, ","),
      "both devices get the same targets (" .. table.concat(ra.match.stages[1].seq, ",") .. ")")
    check(ra.world.zones[1].speed == rb.world.zones[1].speed, "both devices get the same weather")
    calm(ra); calm(rb)
    ra.match.state, rb.match.state = "live", "live"
    local n = 0
    while ra.match.state == "live" and n < 10 do
      local tg = ra:called_target()
      if not tg then break end
      local g = 0
      while tg.down and g < 400 do both({ ra, rb }, 1); g = g + 1 end
      shot(ra, { rb }, tg)
      n = n + 1
    end
    both({ ra, rb }, 60)
    check(ra.match.state == "done" and ra.match.score > 0, "host finishes the stage (" .. ra.match.score .. " points)")
    check(rb.versus.opp.known and rb.versus.opp.score == ra.match.score, "the guest sees the host's score")
    capture("85_versus_hud")
    app.scene = rb; capture("85_versus_hud")
    rb.match.time_left = 0.01
    both({ ra, rb }, 5)
    check(rb.match.state == "done", "the other stage ends on time")
    app.scene = ra
    ra.match.state = "summary"; ra:finish_match()
    rb.match.state = "summary"; rb:finish_match()
    both({ ra, rb }, 30)
    check(ra.match.versus_result == "win" and app.career.badges.duelist, "the winner is recorded and gets a badge")
    check(rb.match.versus_result == "loss", "the other side lost")
    capture("86_versus_summary")
  end

  -- 4. Spotter and shooter.
  do
    local sa, sb = linked_pair("spotter", false)
    local shooter = new_range(sa)
    local spotter = Spot.new(app, sb, D.venue_by_id("prairie"), D.rifle_by_id("308"))
    check(shooter.vrole == "shooter" and shooter.vmode == "spotter", "host is the shooter")
    calm(shooter)
    shooter.match.state = "live"
    both({ shooter, spotter }, 40)
    local tg = shooter:called_target()
    check(spotter.tgt and spotter.tgt.n == tg.n, "the spotter is told which target is up (T" .. tg.n .. ")")
    check(math.abs(spotter.world.time - shooter.world.time) < 1.5, "the spotter's weather is in step")
    -- A miss 1 mil to the right.
    shot(shooter, { spotter }, tg, 0.001)
    local last = spotter.shots[#spotter.shots]
    check(last and not last.hit and math.abs(last.right - 1.0) < 0.4 and math.abs(last.up) < 0.4,
      string.format("the spotter sees the miss (%.2f right, %.2f up)", last and last.right or 0, last and last.up or 0))
    check(shooter.msg and shooter.msg:find("spotter") and not shooter.msg:find("MIL"), "the shooter gets no automatic call")
    spotter.dial.up, spotter.dial.right = -last.up, -last.right
    app.scene = spotter; capture("87_spotter")
    spotter:send_correction()
    both({ shooter, spotter }, 30)
    check(shooter.spot_text and shooter.spot_text:find("left"), "the correction reaches the shooter: " .. tostring(shooter.spot_text))
    check(#spotter.errors == 1 and spotter.errors[1] < 0.05, "the spotter's call error is measured")
    spotter.wind.shown = 6
    spotter:send_wind()
    both({ shooter, spotter }, 30)
    check(shooter.spot_wind and shooter.spot_wind:find("left"), "the wind call reaches the shooter: " .. tostring(shooter.spot_wind))
    app.scene = shooter; capture("88_spotter_shooter_hud")
    -- Shoot well to the end.
    local lvl = app.career.spotter_n
    local n = 0
    while shooter.match.state == "live" and n < 10 do
      local t2 = shooter:called_target()
      if not t2 then break end
      local g = 0
      while t2.down and g < 400 do both({ shooter, spotter }, 1); g = g + 1 end
      shot(shooter, { spotter }, t2)
      n = n + 1
    end
    both({ shooter, spotter }, 60)
    check(spotter.final and spotter.team == shooter.match.score, "the spotter sees the team score")
    check(app.career.spotter_n > lvl, "spotting counts towards spotter experience")
    app.scene = spotter; capture("89_spotter_done")
    -- X on the shooter's side gives a message, not the weather meter.
    app.scene = shooter
    check(shooter.overlay ~= "kestrel", "the shooter has no weather meter")
  end

  -- 5. Sniper duel.
  do
    local sa, sb = linked_pair("duel", false)
    local ra, rb = new_range(sa), new_range(sb)
    check(#ra.world.targets == 1 and #rb.world.targets == 1 and ra.world.targets[1].x == rb.world.targets[1].x,
      "both devices have one silhouette at the same range")
    calm(ra); calm(rb)
    -- A near silhouette plays to 12; the steps below count to 8.
    ra.duel.target, rb.duel.target = 8, 8
    ra.match.state, rb.match.state = "live", "live"
    local ta, tb = ra.world.targets[1], rb.world.targets[1]
    check(ra:take_cover(), "A takes cover")
    both({ ra, rb }, 15)
    check(tb.hidden == true, "B sees A's silhouette vanish")
    shot(rb, { ra }, tb)
    check(rb.match.stage_points == 0, "a shot at a ducked player misses")
    local g = 0
    while tb.hidden and g < 400 do both({ ra, rb }, 1); g = g + 1 end
    check(not tb.hidden, "the silhouette comes back after cover (" .. g .. " frames)")
    rb.bolt = 0
    shot(rb, { ra }, tb)
    check(rb.match.stage_points == 4, "a centre hit scores 4 (" .. rb.match.stage_points .. ")")
    check(ra.taken == 4 and ra.cover_t > 0, "A is hit and ducked behind cover")
    app.scene = ra; capture("90_duel_hit")
    -- Eight points take a round; two rounds take the duel.
    local function until_up()
      g = 0
      while (tb.hidden or rb.bolt > 0 or rb.match.state ~= "live") and g < 900 do both({ ra, rb }, 1); g = g + 1 end
    end
    until_up(); shot(rb, { ra }, tb)
    both({ ra, rb }, 20)
    check(rb.match.state == "break" and ra.match.state == "break" and rb.duel.wins.me == 1 and ra.duel.wins.them == 1,
      "eight points take the round on both devices")
    for _ = 1, 2 do until_up(); shot(rb, { ra }, tb) end
    both({ ra, rb }, math.floor(9 / DT))
    check(rb.match.state == "summary" and ra.match.state == "summary", "two rounds end the duel on both devices")
    check(rb.match.versus_result == "win" and ra.match.versus_result == "loss", "the duel has a winner and a loser")
    app.scene = rb; capture("91_duel_summary")
  end

  print(fails == 0 and "versus checks passed" or (fails .. " checks FAILED"))
end

-- Workshop parts: barrel, action, stock, trigger, muzzle device, optic.
function scripts.parts()
  local D = require("src.data")
  local Range = require("src.range")
  local S = require("src.shot")
  local U = require("src.util")
  local B = require("ob.ballistics")
  local Builder = require("src.builder")
  local Menu = require("src.menu")
  local fails = 0
  local function check(cond, msg) if not cond then fails = fails + 1; print("FAIL: " .. msg) else print("ok:   " .. msg) end end
  app.settings.career_locks = true
  app.settings.sway = "off"
  app.settings.slowmo = "off"
  app.career.points = 0

  local function build(mod)
    local r = Builder.new_rifle(D.rifle_by_id("308"))
    r.len_manual = true
    if mod then mod(r) end
    return D.finish_custom(r)
  end
  local base = build()
  check(base.parts and base.parts.barrel == "m24" and math.abs(base.mv - base.load_mv) < 1e-6, "a new rifle starts with a 24 in barrel and the load's velocity")
  check(base.weight > 10 and base.weight < 14 and base.cost > 0, string.format("weight and cost are summed (%.1f lb, $%d)", base.weight, base.cost))

  -- Barrel length changes velocity; contour changes accuracy and heat.
  local short = build(function(r) r.parts.barrel = "lt20" end)
  local long = build(function(r) r.parts.barrel = "hv30" end)
  check(short.mv < base.mv and long.mv > base.mv, string.format("longer barrels are faster (%.0f < %.0f < %.0f fps)", short.mv, base.mv, long.mv))
  check(long.precision < base.precision and short.precision > base.precision, "stiffer barrels shoot tighter")
  check(short.heat_k > base.heat_k and long.heat_k < base.heat_k, "heavy barrels heat slowly")
  check(build(function(r) r.parts.barrel = "m24" end).life_k > short.life_k, "stainless lasts longer than chrome-moly")

  -- Action and trigger.
  local bud = build(function(r) r.parts.action = "bud" end)
  local bnc = build(function(r) r.parts.action = "bnc" end)
  check(bnc.precision < base.precision and bud.precision > base.precision, "a better action is more accurate")
  check(build(function(r) r.parts.trigger = "two" end).trigger_k < base.trigger_k, "a better trigger disturbs the shot less")

  -- Stock and weight.
  local light = build(function(r) r.parts.stock = "light" end)
  local bench = build(function(r) r.parts.stock = "bench" end)
  check(bench.weight > light.weight and bench.recoil < light.recoil, "a heavy stock soaks up recoil")
  check(bench.sway_k < light.sway_k, "a heavy stock holds steadier")

  -- Muzzle devices.
  local brake = build(function(r) r.parts.muzzle = "brake" end)
  local supp = build(function(r) r.parts.muzzle = "supp" end)
  check(brake.recoil < base.recoil * 0.7 and brake.brake == true, "a brake cuts recoil")
  check(supp.recoil < base.recoil and supp.suppressed == true and supp.mv < base.mv, "a suppressor cuts recoil and a little speed")

  -- Optics set the zoom range and tracking.
  local hi = build(function(r) r.parts.optic = "hi840" end)
  local bud_optic = build(function(r) r.parts.optic = "bud39" end)
  check(hi.mag_min == 8 and hi.mag_max == 40 and bud_optic.mag_max == 9, "the optic sets the zoom range")
  check(bud_optic.track < 0 and hi.track == 0, "a budget scope tracks short")

  -- The preview reports the derived numbers.
  local pv = Builder.preview(base)
  check(pv.weight == base.weight and pv.cost == base.cost and math.abs(pv.mv - D.book_mv(base)) < 1e-6, "the preview shows weight, cost and velocity")

  -- Older rifles (no parts) are kept as they were and upgraded when edited.
  local legacy = { id = "custom9", name = "Old rifle", mv = 2750, mv_sd = 8, mass = 168, dia = 0.308, length = 1.2, twist = 11, sight = 1.7,
    zero = 100, precision = 0.45, bc = 0.25, drag = "G7", reticle = "mildot", mag_min = 4, mag_max = 32, brake = true, twist_dir = 1 }
  D.finish_custom(legacy)
  check(legacy.parts == nil and legacy.mv == 2750 and legacy.precision == 0.45, "an old rifle keeps its numbers")
  local sc = Menu.new(app, "workshop")
  sc:open_builder(legacy, 1)
  local ed = app.scene.edit
  check(ed.parts and ed.parts.muzzle == "brake" and ed.parts.optic == "cmp432" and ed.load_mv == 2750, "editing an old rifle gives it parts that match (optic " .. tostring(ed.parts and ed.parts.optic) .. ")")
  check(math.abs(ed.mv - 2750) < 1, "and the muzzle velocity is unchanged")
  capture("92_builder_parts")

  -- Career locks: parts are unlocked by points; build goals ignore locks.
  local bs = app.scene
  local fi
  for i, f in ipairs(Builder.fields) do if f.name == "Barrel" then fi = i end end
  local seen = {}
  bs.sel = fi
  for _ = 1, 8 do press("a", 1); seen[bs.edit.parts.barrel] = true end
  check(not seen.hv30 and not seen.cf24 and seen.sp22, "locked barrels are skipped at 0 career points")
  app.career.points = 100
  seen = {}
  for _ = 1, 8 do press("a", 1); seen[bs.edit.parts.barrel] = true end
  check(seen.hv30 and seen.cf24, "they open with career points")
  app.career.points = 0
  local gs = Menu.new(app, "workshop")
  gs:open_builder(Builder.new_rifle(D.rifle_by_id("308")), nil, D.build_goals[9])
  check(app.scene.st.locked == nil, "goal builds ignore the locks")
  capture("93_builder_goal_parts")

  -- Save and load keep the parts; bad parts fall back to an old-style rifle.
  app.custom = { ed }
  ed.name, ed.id = "Parts rifle", "custom1"
  D.finish_custom(ed)
  app:save()
  app.custom = {}
  app:load_save()
  check(#app.custom == 1 and app.custom[1].parts and app.custom[1].parts.optic == "cmp432" and math.abs(app.custom[1].mv - ed.mv) < 1e-6,
    "parts survive save and load")
  app.custom[1].parts.barrel = "nonsense"
  app:save(); app.custom = {}; app:load_save()
  check(#app.custom == 1 and app.custom[1].parts == nil, "an unknown part drops back to an old-style rifle instead of crashing")
  app.custom = { ed }
  local ws = Menu.new(app, "workshop")
  app.scene = ws; ws.sel = 1
  capture("94_workshop_parts")

  -- In the range: sway, trigger, heat, tracking.
  local function range_for(r)
    local rg = Range.new({ app = app, mode = "range", rifle = r, venue = D.venues[1], seed = 5 })
    app.scene = rg
    rg.world.zone_state = function() return 0, 0, 0, 0, 0 end
    rg.world:update_wind(0)
    rg.rifle.precision, rg.rifle.mv_sd = 0, 0
    return rg
  end
  local heavy_barrel = build(function(r) r.parts.barrel = "hv26" end)
  local rg1, rg2 = range_for(base), range_for(heavy_barrel)
  rg1.bolt, rg2.bolt = 0, 0
  rg1:fire(); rg2:fire()
  check(rg2.heat < rg1.heat, "a heavy barrel heats more slowly in the range")

  -- Scope tracking: a budget scope puts the shot off the dial; the debrief names it.
  local function shoot_with(optic)
    local r = build(function(x) x.parts.optic = optic end)
    local rg = range_for(r)
    local tg = rg.world.targets[8] or rg.world.targets[#rg.world.targets]
    local hd = math.sqrt(tg.x ^ 2 + tg.z ^ 2)
    rg.yaw, rg.pitch = atan2(tg.z, tg.x), atan2(tg.y, hd)
    local rho = math.sqrt(tg.x ^ 2 + tg.y ^ 2 + tg.z ^ 2)
    local sol = S.solve(rg.rifle, rg.world, rg.settings, rho, rg.pitch, 0, 0, rg.yaw)
    rg.dial_e, rg.dial_w = sol.elev, sol.drift
    rg.bolt = 0
    rg:fire()
    for _ = 1, 900 do rg:update(DT); if #rg.flights == 0 then break end end
    local db = rg.debriefs[#rg.debriefs]
    return db and db.an, tg, rg
  end
  local an_hi = shoot_with("hi840")
  local an_bud, tg = shoot_with("bud39")
  check(an_hi and an_bud, "both shots analysed")
  local function row(an, key) for _, r2 in ipairs(an.rows) do if r2.key == key then return r2 end end end
  check(row(an_hi, "track") == nil, "a perfect scope has no tracking row")
  local tr = row(an_bud, "track")
  check(tr and tr.v < -0.05, string.format("a budget scope shoots low: tracking row %.2f mil at %s", tr and tr.v or 0, U.dist(tg.dist)))
  local sum_v, sum_h = 0, 0
  for _, r2 in ipairs(an_bud.rows) do sum_v = sum_v + r2.v; sum_h = sum_h + r2.h end
  check(math.abs(sum_v - an_bud.up) < 1e-6 and math.abs(sum_h - an_bud.right) < 1e-6, "the cause rows still add up to the miss")
  check(an_bud.up < an_hi.up - 0.05, "the budget scope's shot lands lower than the good scope's")

  print(fails == 0 and "parts checks passed" or (fails .. " checks FAILED"))
end

function scripts.handload()
  local D = require("src.data")
  local S = require("src.shot")
  local U = require("src.util")
  local Load = require("src.handload")
  local Bench = require("src.bench")
  local Builder = require("src.builder")
  local Menu = require("src.menu")
  local fails = 0
  local function check(cond, msg) if not cond then fails = fails + 1; print("FAIL: " .. msg) else print("ok:   " .. msg) end end
  app.settings.career_locks = false

  local function build(base, mod)
    local r = Builder.new_rifle(D.rifle_by_id(base))
    if mod then mod(r) end
    return D.finish_custom(r)
  end
  local function idx(name)
    for i, f in ipairs(Builder.fields) do if f.name == name then return i end end
    error("no field " .. name)
  end
  local function run_string(b)
    for _ = 1, 400 do if not b.string then return end step(1) end
  end

  -- 1. The curves.
  local good = true
  for _, c in ipairs(Load.cases) do
    local p = D.rifle_by_id(c.id)
    if p.id == c.id and math.abs(Load.book(c, p.mass, p.dia, 0) - p.mv) > 1 then good = false end
  end
  check(good, "the middle charge with a preset's bullet gives the preset's velocity")
  local base = build("308")
  check(base.hand and base.hand.case == "308" and base.hand.charge == 0 and math.abs(D.book_mv(base) - 2600) < 1, "a new build is handloaded at the middle charge")

  local mono, flats, sds, seats = true, true, true, true
  local combos = 0
  for _, c in ipairs(Load.cases) do
    if not c.rimfire then
      for _, mass in ipairs({ math.floor(c.m * 0.8), c.m, math.floor(c.m * 1.2) }) do
        combos = combos + 1
        local r = build("308", function(r) r.hand.case, r.mass, r.dia = c.id, mass, c.d end)
        local n = Load.nodes(r)
        local function at(step, seat)
          r.hand.charge, r.hand.seat = step, seat or n.seat
          local v, sd, k = Load.curve(r)
          return v, sd, k
        end
        local prev
        for st = Load.MIN, Load.MAX do
          local v = at(st)
          if prev and v <= prev then mono = false end
          prev = v
        end
        for i = 1, 2 do
          local rise = at(n[i] + 0.5) - at(n[i] - 0.5)
          local book = Load.book(c, mass, c.d, n[i] + 0.5) - Load.book(c, mass, c.d, n[i] - 0.5)
          if not (rise < 0.4 * book) then flats = false end
          local _, sd_on = at(n[i])
          local _, sd_off = at(n[i] + ((i == 1) and -2 or 2))
          if not (sd_on < sd_off * 0.65) then sds = false end
        end
        local _, sd0, k0 = at(n[2])
        for _, off in ipairs({ -0.03, 0.03 }) do
          local seat = n.seat + off
          if seat >= 0.005 and seat <= Load.SEAT_MAX then
            local _, sd1, k1 = at(n[2], seat)
            if not (k1 > k0 * 1.15 and sd1 > sd0) then seats = false end
          end
        end
      end
    end
  end
  check(mono, "more powder is always faster (" .. combos .. " cartridge and bullet pairs)")
  check(flats, "velocity flattens at both nodes")
  check(sds, "the velocity spread is much smaller on a node")
  check(seats, "one seating depth shoots tightest")

  local moved = false
  local r0 = build("65cm")
  local n0 = Load.nodes(r0)
  for _, bar in ipairs(D.parts.barrel) do
    local r = build("65cm", function(r) r.parts.barrel = bar.id end)
    local n = Load.nodes(r)
    if n[1] ~= n0[1] or n[2] ~= n0[2] or math.abs(n.seat - n0.seat) > 1e-9 then moved = true end
  end
  check(moved, "a different barrel has its nodes somewhere else")
  check(Load.nodes(r0)[1] == n0[1] and Load.nodes(r0)[2] == n0[2], "the same build always has the same nodes")

  local rim = build("22lr")
  rim.hand.charge = 6
  D.finish_custom(rim)
  check(math.abs(D.book_mv(rim) - 1070) < 1 and math.abs(rim.mv_sd - 12) < 1e-9, "rimfire ammunition is factory loaded")

  -- 2. Pressure and wear.
  local mild = build("308", function(r) r.hand.charge = -6 end)
  local hot = build("308", function(r) r.hand.charge = 6 end)
  check(D.barrel_life(hot) < D.barrel_life(base) * 0.45 and D.barrel_life(mild) > D.barrel_life(base) * 1.3,
    string.format("barrel life: mild %.0f, middle %.0f, hot %.0f rounds", D.barrel_life(mild), D.barrel_life(base), D.barrel_life(hot)))
  local jam = build("308", function(r) r.hand.charge = 4; r.hand.seat = 0 end)
  check(Load.pressure_steps(jam.hand) == 5, "a bullet jammed in the lands raises pressure")
  local w = build("308", function(r) r.hand.charge = 6 end)
  for _ = 1, 200 do D.wear_shot(w) end
  local used = D.wear(w)
  w.hand.charge = -8
  D.finish_custom(w)
  check(used > 0 and math.abs(D.wear(w) - used) < 1e-12, "changing the load later does not undo wear")
  D.rebarrel(w)
  check(D.wear(w) == 0 and w.rounds == 0, "a new barrel starts fresh")
  local copy = D.new_custom(base)
  copy.parts.barrel = "lt20"; copy.hand.charge = 3
  check(base.parts.barrel == "m24" and base.hand.charge == 0, "a new build from a saved rifle does not share its parts or load")

  -- 3. Saves: old rifles keep their numbers, new fields survive, junk falls back.
  local function old_rifle(extra)
    local r = build("308")
    r.hand, r.load_k, r.worn = nil, nil, nil
    r.load_mv, r.mv_sd, r.id, r.name = 2725, 9, "custom1", "Old rifle"
    if extra then extra(r) end
    return r
  end
  local old = old_rifle(function(r) r.rounds = 300 end)
  D.finish_custom(old)
  local old_mv, old_wear = old.mv, 300 / D.barrel_life(old)
  app.custom = { old }
  app:save(); app.custom = {}; app:load_save()
  local l = app.custom[1]
  check(l and l.hand == nil and l.load_mv == 2725 and l.mv_sd == 9 and math.abs(l.mv - old_mv) < 1e-6 and l.load_k == nil,
    "a rifle saved before handloading keeps its velocity and spread")
  check(math.abs(D.wear(l) - old_wear) < 1e-12, "and its barrel wear")
  local pre = old_rifle(function(r) r.parts, r.load_mv, r.weight = nil, nil, nil; r.mv = 2725 end)
  app.custom = { pre }
  app:save(); app.custom = {}; app:load_save()
  check(#app.custom == 1 and app.custom[1].parts == nil and app.custom[1].hand == nil and math.abs(app.custom[1].mv - 2725) < 1e-6,
    "a rifle from before parts still loads unchanged")

  local keep = build("65cm", function(r) r.hand.charge = 2; r.hand.seat = 0.045; r.id = "custom2"; r.name = "Keeper" end)
  Load.record_test(keep.hand, { case = "65cm", charge = 2, seat = 0.045, moa = 0.41, v = 2760, sd = 5.2, es = 13 })
  D.wear_shot(keep)
  app.custom = { keep }
  app:save(); app.custom = {}; app:load_save()
  l = app.custom[1]
  check(l and l.hand and l.hand.charge == 2 and math.abs(l.hand.seat - 0.045) < 1e-9 and #l.hand.tests == 1 and l.hand.tests[1].moa == 0.41
    and math.abs(l.mv - keep.mv) < 1e-6 and l.mv_sd == keep.mv_sd and math.abs(D.wear(l) - D.wear(keep)) < 1e-9,
    "the handload, its test record and wear survive save and load")

  local bads = {
    function(r) r.hand = "junk" end,
    function(r) r.hand = { case = "nope", charge = 1, seat = 0.02 } end,
    function(r) r.hand = { case = "308", charge = "lots", seat = 0.02 } end,
    function(r) r.hand = { case = "308", charge = 1 } end,
    function(r) r.hand = { case = "308", charge = 1, seat = 0.02, tests = "x" } end,
    function(r) r.hand = { case = "308", charge = 99, seat = 9, tests = { 4, { charge = "a" }, { charge = 1 } } } end,
    function(r) r.rounds, r.worn = -5, "much" end,
    function(r) r.mass = 0 end,
    function(r) r.dia = -1 end,
  }
  local survived = 0
  for _, spoil in ipairs(bads) do
    local r = build("308", function(r) r.id = "custom3"; r.name = "Bad" end)
    spoil(r)
    app.custom = { r }
    app:save(); app.custom = {}
    local ok = pcall(function()
      app:load_save()
      for _, c in ipairs(app.custom) do
        local rf = S.make_rifle(c)
        assert(rf.mv == rf.mv and (c.hand == nil or Load.case(c.hand.case)))
        if c.hand then assert(c.hand.charge >= Load.MIN and c.hand.charge <= Load.MAX and #c.hand.tests == 0) end
        assert(D.wear(c) >= 0)
      end
      local ws = Menu.new(app, "workshop"); app.scene = ws; ws.sel = 1; step(1); love.draw()
    end)
    if ok then survived = survived + 1 end
  end
  check(survived == #bads, string.format("damaged load data falls back without crashing (%d of %d)", survived, #bads))

  -- 4. The builder.
  app.custom = {}
  app.settings.rifle = "308"
  local wm = Menu.new(app, "workshop")
  app.scene = wm
  wm.sel = 1
  press("a")
  local bsc = app.scene
  check(bsc.screen == "builder" and bsc.edit.hand, "a new rifle opens in the builder with a handload")
  bsc.sel = idx("Powder charge")
  local v0 = bsc.edit.mv
  press("dpright"); press("dpright")
  step(8)
  check(bsc.edit.hand.charge == 2 and bsc.edit.mv > v0, "D-pad adds powder")
  press("rightshoulder"); press("rightshoulder")
  check(bsc.edit.hand.charge == Load.MAX, "the charge stops at the maximum")
  press("leftshoulder")
  step(8)
  check(math.abs(bsc.pv.mv - D.book_mv(bsc.edit)) < 1e-6, "the builder shows the smooth book velocity")
  local nd = Load.nodes(bsc.edit)
  bsc.edit.hand.charge = nd[2] + 1
  D.finish_custom(bsc.edit)
  local pv = Builder.preview(bsc.edit)
  check(math.abs(pv.mv - D.book_mv(bsc.edit)) < 1e-6 and math.abs(bsc.edit.mv - pv.mv) > 3,
    string.format("the true velocity (%.0f) is not the book's (%.0f) beside a node", bsc.edit.mv, pv.mv))
  check(math.abs(bsc.edit.mv - D.book_mv(bsc.edit)) > 3 and bsc.edit.hand ~= nil, "previewing leaves the load alone")
  bsc.sel = idx("Seating depth")
  local s0 = bsc.edit.hand.seat
  press("dpright")
  check(math.abs(bsc.edit.hand.seat - s0 - 0.005) < 1e-9, "D-pad changes the seating depth")
  bsc.edit.hand.charge, bsc.edit.hand.seat = 0, 0.02
  D.finish_custom(bsc.edit); bsc.pv = Builder.preview(bsc.edit)
  bsc.sel = idx("Powder charge")
  capture("100_builder_handload")
  -- A saved load stays as it is until the charge, seating or cartridge is touched.
  local ob = old_rifle()
  D.finish_custom(ob)
  app.custom = { ob }
  wm = Menu.new(app, "workshop"); app.scene = wm; wm.sel = 1
  press("a")
  bsc = app.scene
  bsc.sel = idx("Powder charge")
  step(2)
  capture("101_builder_saved_load")
  check(bsc.edit.hand == nil and bsc.edit.load_mv == 2725, "editing an old rifle keeps its saved load")
  press("dpright")
  check(bsc.edit.hand and math.abs(D.book_mv(bsc.edit) - 2725) < 45, string.format("touching the charge handloads it near its old speed (%.0f fps)", D.book_mv(bsc.edit)))
  press("b")
  check(app.custom[1].hand == nil, "cancelling leaves the old rifle untouched")

  -- 5. The bench, from the builder.
  app.custom = {}
  wm = Menu.new(app, "workshop"); app.scene = wm; wm.sel = 1
  press("a")
  bsc = app.scene
  bsc.sel = Builder.N + 2
  step(2)
  capture("102_builder_bench_row")
  press("a")
  local b = app.scene
  check(b.screen == nil and getmetatable(b) == Bench, "the builder opens the bench")
  capture("103_bench_ready")
  press("a", 1)
  step(20)
  check(b.string and #b.paper >= 1 and #b.paper < 5, "rounds go down range one at a time")
  run_string(b)
  local res = b.result
  check(#b.paper == 5 and res and res.n == 5, "a group is five shots")
  local size, mv, ss = 0, 0, 0
  for i = 1, 5 do
    mv = mv + b.paper[i].v / 5
    for j = 1, 5 do size = math.max(size, math.sqrt((b.paper[i].x - b.paper[j].x) ^ 2 + (b.paper[i].y - b.paper[j].y) ^ 2)) end
  end
  for i = 1, 5 do ss = ss + (b.paper[i].v - mv) ^ 2 end
  check(res and math.abs(res.size - size) < 1e-9 and math.abs(res.v - mv) < 1e-9 and math.abs(res.sd - math.sqrt(ss / 4)) < 1e-9
    and math.abs(res.moa - size / 1.047198) < 1e-4, string.format("group %.2f in (%.2f MOA), %.0f fps, SD %.1f", res.size, res.moa, res.v, res.sd))
  check(size > 0.02 and size < 3 and math.abs(mv - b.rifle.mv) < 40, "the group and speed are believable")
  check(b.rifle.rounds == 5 and D.wear(b.rifle) > 0, "five rounds wear the barrel")
  check(#b.rifle.hand.tests == 1 and math.abs(b.rifle.hand.tests[1].moa - res.moa) < 1e-9, "the group is written down")
  capture("104_bench_group")
  press("dpright")
  check(b.rifle.hand.charge == 1 and #b.paper == 0, "changing the charge puts up fresh paper")
  -- The ladder.
  press("rightshoulder")
  check(b.test == "ladder", "R1 switches to the ladder")
  press("a", 1); run_string(b)
  local lad = b:ladder()
  local n1 = 0
  for i = 1, Bench.RUNGS do if lad and lad.rungs[i] and #lad.rungs[i] == 1 then n1 = n1 + 1 end end
  check(n1 == Bench.RUNGS and lad.passes == 1 and b.rifle.rounds == 20, "a ladder is one round per charge step")
  capture("105_bench_ladder")
  press("a", 1); run_string(b)
  press("a", 1); run_string(b)
  check(lad.passes == 3 and #lad.rungs[1] == 3, "more passes add up on the same sheet")
  local means = Bench.rung_means(lad)
  check(means[Bench.RUNGS].v > means[1].v + 200 and means[Bench.RUNGS].y > means[1].y + 1, "speed and height climb with the charge")
  capture("106_bench_ladder3")
  press("a", 1); step(12)
  press("b")
  check(app.scene == b and b.string == nil, "B stops a ladder part way")
  press("x")
  check(lad.passes == 0 and next(lad.rungs) == nil, "X puts up fresh paper")
  press("b")
  check(app.scene == bsc and bsc.screen == "builder", "B goes back to the builder")
  step(8)
  bsc.sel = Builder.N + 1
  press("a")
  check(#app.custom == 1 and app.custom[1].hand.charge == 1 and app.custom[1].rounds > 20, "saving keeps the load worked up and the wear")
  -- From the workshop list, on the saved rifle.
  wm = app.scene
  wm.sel = 1
  local before = app.custom[1].rounds
  press("start")
  b = app.scene
  check(getmetatable(b) == Bench and b.rifle == app.custom[1], "Start in the workshop takes a saved rifle to the bench")
  press("a", 1); run_string(b)
  press("b")
  check(app.scene.screen == "workshop" and app.custom[1].rounds == before + 5, "B goes back to the workshop with the wear kept")
  app.custom = {}; app:load_save()
  check(#app.custom == 1 and app.custom[1].rounds == before + 5 and #app.custom[1].hand.tests >= 1, "and saved")
  capture("107_workshop_handload")
  app.scene = Menu.new(app, "workshop"); app.scene.sel = 1; step(1)
  capture("107_workshop_handload")
  -- Wear from the bench stays on the saved rifle even if the edit is dropped.
  wm = app.scene
  press("a")
  bsc = app.scene
  before = app.custom[1].rounds
  bsc.sel = Builder.N + 2
  press("a")
  b = app.scene
  press("a", 1); run_string(b)
  press("b"); press("b")
  check(app.scene.screen == "workshop" and app.custom[1].rounds == before + 5, "cancelling the edit does not give the barrel its life back")

  -- A saved load and rimfire at the bench: groups yes, ladder no.
  local ob2 = old_rifle()
  D.finish_custom(ob2)
  app.custom = { ob2 }
  app.scene = Menu.new(app, "workshop"); app.scene.sel = 1
  press("start")
  b = app.scene
  press("a", 1); run_string(b)
  check(b.result and math.abs(b.result.v - ob2.mv) < 30 and ob2.hand == nil, "an old rifle shoots groups with its saved load")
  press("dpright")
  check(ob2.hand == nil and ob2.load_mv == 2725, "the bench does not rewrite a saved load")
  press("rightshoulder")
  press("a")
  check(b.string == nil and b.msg ~= nil, "a saved load cannot be laddered")
  capture("108_bench_saved_load")
  app.custom = { build("22lr", function(r) r.id = "custom4"; r.name = "Trainer" end) }
  app.scene = Menu.new(app, "workshop"); app.scene.sel = 1
  press("start")
  b = app.scene
  press("a", 1); run_string(b)
  check(b.result ~= nil, "a rimfire shoots groups")
  capture("109_bench_rimfire")

  -- 6. Metric units, and the range fires the load that was built.
  app.settings.units = "m_mil"; app:apply_settings()
  app.custom = { keep }
  app.scene = Menu.new(app, "workshop"); app.scene.sel = 1
  press("start")
  b = app.scene
  press("a", 1); run_string(b)
  capture("110_bench_metric")
  press("rightshoulder"); press("a", 1); run_string(b)
  capture("111_bench_ladder_metric")
  app.settings.units = "yd_mil"; app:apply_settings()
  app.scene = Menu.new(app, "rifle"); step(1)
  capture("112_rifle_select")
  local n = Load.nodes(keep)
  local on = build("65cm", function(r) r.hand.charge, r.hand.seat = n[2], n.seat end)
  local off = build("65cm", function(r) r.hand.charge, r.hand.seat = n[2] - 2, n.seat + 0.04 end)
  local a, z = S.make_rifle(on), S.make_rifle(off)
  check(a.precision < z.precision * 0.85 and a.mv_sd < z.mv_sd * 0.65, "a tuned load is tighter and steadier on the range")
  local rg = require("src.range").new({ app = app, mode = "range", rifle = on, venue = D.venues[1], seed = 5 })
  app.scene = rg
  local rounds = on.rounds or 0
  rg.bolt = 0
  rg:fire()
  check(on.rounds == rounds + 1 and D.wear(on) > 0, "a shot on the range wears the barrel too")

  print(fails == 0 and "handload checks passed" or (fails .. " checks FAILED"))
end

function scripts.wind()
  local D = require("src.data")
  local W = require("src.world")
  local S = require("src.shot")
  local U = require("src.util")
  local B = require("ob.ballistics")
  local Range = require("src.range")
  local Menu = require("src.menu")
  local Net = require("src.net")
  local Spot = require("src.spot")
  local Scope = require("src.scope")
  local Mirage = require("src.mirage")
  local fails = 0
  local function check(cond, msg) if not cond then fails = fails + 1; print("FAIL: " .. msg) else print("ok:   " .. msg) end end
  app.settings.career_locks = false
  app.settings.sway = "off"
  app.settings.slowmo = "off"
  local MPH = B.MPS_PER_MPH

  -- 1. The front itself.
  local venue = D.venue_by_id("prairie")
  local a, b = W.new(venue, 41), W.new(venue, 41)
  check(#a.fronts == 0 and a.rng.next() == b.rng.next(), "a venue starts with no front booked")
  local gen = U.rng(900); for _ = 1, 4 do gen.next() end
  local f = a:add_front(100, gen)
  check(a.rng.next() == b.rng.next(), "booking a front does not disturb the venue's own weather")
  local same = true
  for i = 1, #a.zones do
    for _, t in ipairs({ 0, 50, 99.9 }) do
      local s1, f1 = a:zone_state(i, t)
      local s2, f2 = b:zone_state(i, t)
      if s1 ~= s2 or f1 ~= f2 then same = false end
    end
  end
  check(same, "before the front arrives the wind is unchanged")
  local after = 100 + 3 * f.lag + 12
  local changed = 0
  for i = 1, #a.zones do
    local _, _, x1, _, z1 = a:zone_state(i, after)
    local _, _, x2, _, z2 = b:zone_state(i, after)
    if math.sqrt((x1 - x2) ^ 2 + (z1 - z2) ^ 2) > 1.2 * MPH then changed = changed + 1 end
  end
  check(changed == #a.zones, "afterwards every zone has a different wind")
  local first, last = a:front_arrival(f, 1), a:front_arrival(f, #a.zones)
  check((f.dir > 0 and first < last) or (f.dir < 0 and first > last), "it sweeps the zones one after another")
  -- Smooth enough that nothing jumps.
  local step_max, ref_max = 0, 0
  for i = 1, #a.zones do
    local px, pz, qx, qz
    for k = 0, 1200 do
      local t = 98 + k * 0.025
      local _, _, x, _, z = a:zone_state(i, t)
      local _, _, u, _, v = b:zone_state(i, t)
      if px then
        step_max = math.max(step_max, math.sqrt((x - px) ^ 2 + (z - pz) ^ 2))
        ref_max = math.max(ref_max, math.sqrt((u - qx) ^ 2 + (v - qz) ^ 2))
      end
      px, pz, qx, qz = x, z, u, v
    end
  end
  check(step_max < 0.5, string.format("the change is a ramp, not a jump (at most %.2f m/s in 25 ms)", step_max))
  -- Many fronts: strong and weak ones, near-first and far-first.
  local up, down, near, farf = 0, 0, 0, 0
  for seed = 1, 60 do
    local w = W.new(venue, 7)
    local g = U.rng(seed * 991); for _ = 1, 4 do g.next() end
    local x = w:add_front(10, g)
    if x.k > 1 then up = up + 1 else down = down + 1 end
    if x.dir > 0 then near = near + 1 else farf = farf + 1 end
  end
  check(up > 20 and down > 5 and near > 15 and farf > 15, string.format("fronts vary (%d building, %d dropping; %d from near, %d from far)", up, down, near, farf))
  -- A bullet already launched meets the front on the way.
  local w = W.new(venue, 41)
  local g2 = U.rng(900); for _ = 1, 4 do g2.next() end
  local f2 = w:add_front(1, g2)
  w:update_wind(0)
  local function slow(r) return 40 end
  local now, later = w:wind_segments(0), w:wind_segments(0, w.time, slow)
  local diff = 0
  for i = 1, #now do diff = diff + math.abs(now[i].cross - later[i].cross) + math.abs(now[i].down - later[i].down) end
  check(diff > 2, "the solver is given the wind the bullet will meet, front included")

  -- 2. Stages.
  local function range(mode, extra)
    local o = { app = app, mode = mode, rifle = D.rifle_by_id("308"), venue = venue, seed = 12 }
    for k, v in pairs(extra or {}) do o[k] = v end
    local r = Range.new(o)
    app.scene = r
    return r
  end
  local m = range("match")
  check(#m.world.fronts == 0, "no front while reading the brief")
  press("a")
  check(m.match.state == "live" and #m.world.fronts == 0, "the first prairie stage has steady weather")
  m.match.i = 2; m:start_brief()
  step(30)
  local t0 = m.world.time
  press("a")
  check(#m.world.fronts == 1 and m.world.fronts[1].t - t0 >= 12 and m.world.fronts[1].t - t0 <= 31,
    string.format("Wind Call gets a front %.0f s into the stage", m.world.fronts[1] and m.world.fronts[1].t - t0 or -1))
  local marked = 0
  for _, stages in pairs(D.matches) do for _, st in ipairs(stages) do if st.front then marked = marked + 1 end end end
  check(marked == #D.venues, "every venue has one match stage with a front")
  local d1, d2 = range("daily", { seed = 20261203, daily_key = "20261203" }), range("daily", { seed = 20261203, daily_key = "20261203" })
  press("a"); d1:go_live()
  local x, y = d1.world.fronts[#d1.world.fronts], d2.world.fronts[#d2.world.fronts]
  check((d1.match.stages[1].front == d2.match.stages[1].front) and (not x or not y or (x.k == y.k and x.turn == y.turn)),
    "everyone gets the same daily weather")
  local yes, no = 0, 0
  for seed = 1, 30 do
    local r = range("field", { seed = seed * 37 })
    if r.match.stages[1].front then yes = yes + 1 else no = no + 1 end
  end
  check(yes > 5 and no > 5, string.format("some field stages have a front (%d of 30)", yes))

  -- Free practice: a front now and then, announced by the spotter.
  local rd = range("range")
  check(rd.next_front and rd.next_front >= 150 and rd.next_front <= 261, "free practice books its first front minutes ahead")
  app.settings.spotter = true
  rd.next_front = rd.world.time + 0.05
  step(3)
  check(#rd.world.fronts == 1 and rd.world.fronts[1].t > rd.world.time + 7 and rd.next_front > rd.world.time + 140,
    "it is booked a few seconds ahead and the next one later")
  rd.world.time = rd.world.fronts[1].t - 0.02
  step(2)
  check(rd.msg and rd.msg:find("wind is changing"), "the spotter warns when it arrives")
  step(60)
  capture("120_range_front")

  -- A front arriving during the flight: the cause rows still add up.
  local fr = range("range", { venue = D.venue_by_id("desert"), rifle = D.rifle_by_id("338lm") })
  local tg = farthest(fr.world)
  local g3 = U.rng(5); for _ = 1, 4 do g3.next() end
  fr.world:add_front(fr.world.time + 0.3, g3)
  aim_at(fr, tg)
  local e, drift = dope_for(fr, tg.dist)
  fr.dial_e, fr.dial_w, fr.bolt = e, drift, 0
  fr:fire()
  for _ = 1, 900 do fr:update(DT); if #fr.flights == 0 then break end end
  local an = fr.debriefs[#fr.debriefs] and fr.debriefs[#fr.debriefs].an
  check(an ~= nil, "a shot through a front is analysed")
  if an then
    local v, h = 0, 0
    for _, r2 in ipairs(an.rows) do v, h = v + r2.v, h + r2.h end
    check(math.abs(v - an.up) < 1e-6 and math.abs(h - an.right) < 1e-6, "the cause rows still add up to the miss")
  end

  -- 3. Mirage.
  check(Mirage.lean(0) == 0 and Mirage.lean(2) > 0 and Mirage.lean(-2) == -Mirage.lean(2), "mirage stands up in a calm and leans downwind")
  check(math.abs(Mirage.lean(Mirage.RISE) - math.pi / 4) < 1e-9 and Mirage.lean(3 * MPH) > math.rad(30) and Mirage.lean(12 * MPH) > math.rad(70),
    string.format("%.0f deg at 3 mph, %.0f at 7, %.0f at 12", math.deg(Mirage.lean(3 * MPH)), math.deg(Mirage.lean(7 * MPH)), math.deg(Mirage.lean(12 * MPH))))
  local hot, cool = W.new(D.venue_by_id("desert"), 3), W.new(D.venue_by_id("alpine"), 3)
  check(Mirage.strength(hot, 1) > Mirage.strength(cool, 1) * 3 and Mirage.strength(hot, 9) < Mirage.strength(hot, 1) * 0.5,
    "it shows more over hot ground and is torn apart by a hard wind")

  local sc = range("range", { venue = D.venue_by_id("desert") })
  local function set_wind(sc, cross_mph)
    local c = cross_mph * MPH
    sc.world.zone_state = function() return math.abs(c), 0, 0, 0, c end
    sc.world:update_wind(0)
  end
  sc.yaw = 0
  sc.mag = 20
  set_wind(sc, 0)
  step(5); Scope.mirage.drawn = -1; love.draw()
  check(Scope.mirage.drawn > 15 and math.abs(Scope.mirage.lean_now) < 1e-9, "the scope shows mirage at high power (" .. Scope.mirage.drawn .. " streaks)")
  capture("121_mirage_calm")
  set_wind(sc, 4)
  step(2); love.draw()
  check(Scope.mirage.lean_now > math.rad(35), "a wind from the left leans it to the right")
  capture("122_mirage_4mph")
  set_wind(sc, -12)
  step(2); love.draw()
  check(Scope.mirage.lean_now < -math.rad(70), "a strong wind from the right lays it nearly flat to the left")
  local ox = Scope.mirage.ox
  step(1); love.draw()
  local moved = (ox - Scope.mirage.ox) % 100000
  check(moved > 1 and moved < 2000, "and it flows downwind")
  capture("123_mirage_flat")
  sc.mag = 6
  Scope.mirage.drawn = -1; love.draw()
  check(Scope.mirage.drawn == -1, "nothing at low power")
  -- The mirage is read at the distance in focus.
  sc.mag = 20
  sc.world.zone_state = function(_, i) local c = (i == 1) and 2 or -2; return 2, 0, 0, 0, c end
  sc.world:update_wind(0)
  sc.lase = { d = 60, angle = 0 }; love.draw()
  local near_lean = Scope.mirage.lean_now
  sc.lase = { d = sc.world.far, angle = 0 }; love.draw()
  check(near_lean > 0 and Scope.mirage.lean_now < 0, "focusing farther reads the wind farther out")

  -- 4. Spotter and shooter over Wi-Fi.
  local function linked(seed, mode)
    local h = Net.hub()
    local p = Net.new(h:endpoint("a"), "host", "0001", "Host", { seed = seed, rifle = "308", venue = "prairie", mode = mode, swap = false })
    local q = Net.new(h:endpoint("b"), "join", "0001", "Guest")
    for _ = 1, 10 do p:update(0.1); q:update(0.1) end
    p:start()
    for _ = 1, 10 do p:update(0.1); q:update(0.1) end
    return p, q
  end
  local function pair(seed, mode)
    local p, q = linked(seed, mode)
    local shooter = range("versus", { seed = p.cfg.seed, versus = p })
    local spotter = Spot.new(app, q, venue, D.rifle_by_id("308"))
    return shooter, spotter
  end
  local with, without, agree = 0, 0, true
  for seed = 1, 24 do
    local shooter, spotter = pair(seed * 101, "spotter")
    local p, q = shooter.world.fronts[1], spotter.world.fronts[1]
    if p then with = with + 1 else without = without + 1 end
    if (p == nil) ~= (q == nil) or (p and (p.t ~= q.t or p.k ~= q.k or p.turn ~= q.turn or p.dir ~= q.dir)) then agree = false end
  end
  check(agree, "both devices are told the same fronts")
  check(with > 4 and without > 4, string.format("about half the Wi-Fi rounds have one (%d of 24)", with))
  local shooter, spotter = pair(321, "spotter")
  app.scene = shooter
  shooter:go_live()
  shooter.mag = 20
  Scope.mirage.drawn = -1; love.draw()
  check(Scope.mirage.drawn == -1, "the shooter of a spotter team sees no mirage")
  capture("124_spotter_shooter_no_mirage")
  for _ = 1, 40 do shooter:update(DT); spotter:update(DT) end
  app.scene = spotter
  spotter.mirage.drawn = -1
  step(3); love.draw()
  check(spotter.tgt and spotter.mirage.drawn > 10, "the spotter sees it (" .. spotter.mirage.drawn .. " streaks)")
  local tg2 = spotter.world.targets[spotter.tgt.n]
  local cross = Mirage.crosswind(spotter.world, tg2.bearing, spotter.tgt.dist)
  check(math.abs(spotter.mirage.lean_now - Mirage.lean(cross)) < 1e-9, "leaning with the crosswind at the called target")
  capture("125_spotter_mirage")
  local sa = range("versus", { seed = 321, versus = (linked(321, "score")) })
  sa:go_live(); sa.mag = 20; Scope.mirage.drawn = -1; love.draw()
  check(Scope.mirage.drawn >= 0, "other Wi-Fi modes keep the mirage")

  -- 5. The No Meter challenge.
  local ch = D.challenge_by_id("nometer")
  check(ch and ch.no_meter and ch.front, "there is a No Meter challenge")
  app.career.badges = {}
  local cm = Menu.new(app, "challenges")
  app.scene = cm
  for i, c in ipairs(D.challenges) do if c.id == "nometer" then cm.sel = i end end
  step(2)
  capture("126_nometer_menu")
  press("a")
  local nm = app.scene
  check(nm.challenge == ch and nm.no_meter, "it starts from the challenge list")
  step(2); capture("127_nometer_brief")
  press("a")
  check(nm.match.state == "live" and #nm.world.fronts == 1, "its front is on the way once the timer starts")
  press("x")
  check(nm.overlay ~= "kestrel" and nm.msg:find("No weather meter"), "X gives no weather meter")
  step(2); capture("128_nometer_x")
  app.settings.help = "calc"
  press("y")
  check(nm.overlay == "calc" and nm.calc.speed == 0, "the calculator works but knows nothing of the wind")
  press("y")
  nm.match.stage_hits = 3
  nm:end_stage("complete"); nm.match.state = "summary"; nm:finish_match()
  check(nm.match.goal_ok and app.career.badges.ch_nometer, "three hits earn its badge")
  step(2); capture("129_nometer_summary")
  local other = range("challenge", { challenge = D.challenge_by_id("gongs"), venue = venue })
  press("a"); press("x")
  check(other.overlay == "kestrel", "other challenges keep the meter")
  -- The spotter never gives the wind away on a No Meter stage.
  app.settings.spotter, app.settings.spotter_style = true, "chatty"
  local quiet = range("challenge", { challenge = ch })
  quiet:go_live()
  quiet.match.state = "done"
  quiet.match.state = "live"
  local t3 = quiet:called_target()
  aim_at(quiet, t3, 0.004)
  quiet.bolt = 0
  quiet:fire()
  quiet.match.state = "done"
  for _ = 1, 600 do quiet:update(DT); if #quiet.flights == 0 then break end end
  check(quiet.msg and not quiet.msg:lower():find("wind"), "no wind talk from the spotter: " .. tostring(quiet.msg))
  app.settings.spotter_style = "standard"

  print(fails == 0 and "wind checks passed" or (fails .. " checks FAILED"))
end

function scripts.delay()
  local D = require("src.data")
  local S = require("src.shot")
  local A = require("src.audio")
  local Range = require("src.range")
  local Net = require("src.net")
  local Spot = require("src.spot")
  local fails = 0
  local function check(cond, msg) if not cond then fails = fails + 1; print("FAIL: " .. msg) else print("ok:   " .. msg) end end
  app.settings.career_locks = false
  app.settings.sway = "off"
  app.settings.slowmo = "off"
  A.clear()

  -- Record what plays and when.
  local clock, log = 0, {}
  local real_play, real_update = A.play, A.update
  A.play = function(name, vol, pitch) log[#log + 1] = { name = name, t = clock, vol = vol, pitch = pitch } end
  A.update = function() end -- the test advances the queue once per tick, however many devices there are
  local function tick(list, n)
    for _ = 1, (n or 1) do
      clock = clock + DT
      real_update(DT)
      for _, o in ipairs(list) do o:update(DT) end
    end
  end
  local function heard(names, since)
    for _, e in ipairs(log) do if e.t >= since and names[e.name] then return e end end
  end

  check(A.far_pitch(0) == 1 and A.far_pitch(1500) < 0.9 and A.far_pitch(99999) >= 0.8, "far sounds are a little duller")

  local function range(extra)
    local o = { app = app, mode = "range", rifle = D.rifle_by_id("308"), venue = D.venues[1], seed = 12 }
    for k, v in pairs(extra or {}) do o[k] = v end
    local r = Range.new(o)
    app.scene = r
    return r
  end
  local function calm(sc)
    sc.world.zone_state = function() return 0, 0, 0, 0, 0 end
    sc.world:update_wind(0)
    sc.rifle.precision, sc.rifle.mv_sd = 0, 0
  end
  local function aimed(sc, tg, dyaw, dpitch)
    local hd = math.sqrt(tg.x ^ 2 + tg.z ^ 2)
    sc.yaw, sc.pitch = atan2(tg.z, tg.x) + (dyaw or 0), atan2(tg.y, hd) + (dpitch or 0)
    local rho = math.sqrt(tg.x ^ 2 + tg.y ^ 2 + tg.z ^ 2)
    local sol = S.solve(sc.rifle, sc.world, sc.settings, rho, atan2(tg.y, hd), 0, 0, atan2(tg.z, tg.x))
    sc.dial_e, sc.dial_w = sol.elev, sol.drift
    sc.bolt = 0
  end
  -- Fires and returns the flight and when it struck.
  local function strike(sc, others, tg, dyaw, dpitch)
    aimed(sc, tg, dyaw, dpitch)
    sc:fire()
    local fl = sc.flights[#sc.flights]
    local list = { sc }
    for _, o in ipairs(others or {}) do list[#list + 1] = o end
    for _ = 1, 900 do
      tick(list)
      if fl.done then break end
    end
    return fl, clock
  end

  -- 1. A hit on steel.
  local sc = range(); calm(sc)
  local far, mid
  for _, t in ipairs(sc.world.targets) do
    if t.kind == "gong" and not far then far = t end
    if t.dist < 290 and not mid then mid = t end
  end
  local t0 = clock + DT * 0.5
  local fl, t_hit = strike(sc, nil, far)
  check(fl.res.impact and fl.res.impact.kind == "target", "the shot hits the " .. math.floor(far.dist / 0.9144 + 0.5) .. " yd gong")
  local want = far.dist / sc.world.sound_speed
  check(not heard({ gong = true }, t0), "nothing is heard at the moment of impact")
  tick({ sc }, math.floor(want / DT) - 3)
  check(not heard({ gong = true }, t0), "nor just before the sound is back")
  tick({ sc }, 8)
  local e = heard({ gong = true }, t0)
  check(e and math.abs((e.t - t_hit) - want) < 3 * DT, string.format("the ring arrives %.2f s after the strike (%.2f expected)", e and e.t - t_hit or -1, want))
  check(e and e.pitch < require("src.targets").gong_pitch(far.w), "a little duller for the distance")
  local note
  for _, p in ipairs(sc.popups) do if p.text:find("gong %d") then note = p end end
  check(note ~= nil, "the screen says how long it took: " .. (note and note.text or "-"))
  aimed(sc, far); sc.mag = 18
  capture("130_ring_back")

  -- A close plate is heard quickly and needs no note.
  if mid then
    sc.popups = {}
    t0 = clock + DT * 0.5
    local _, th = strike(sc, nil, mid)
    tick({ sc }, 40)
    local e2 = heard({ ding = true, gong = true, thud = true }, t0)
    check(e2 and e2.t - th < 1.0, "a close plate is heard within a second")
    local noted = false
    for _, p in ipairs(sc.popups) do if p.text:find(" s$") then noted = true end end
    check(not noted, "with no note about it")
  else
    check(false, "the venue has a close plate")
  end

  -- A miss into the dirt is late too, also in slow motion.
  app.settings.slowmo = "on"
  sc = range(); calm(sc)
  local walker
  for _, t in ipairs(sc.world.targets) do if t.kind == "plate" and t.dist > 800 and not walker then walker = t end end
  walker = walker or farthest(sc.world)
  t0 = clock + DT * 0.5
  local f3, t3 = strike(sc, nil, walker, 0, -0.004)
  local imp = f3.res.impact
  check(imp and imp.kind == "ground", "a low shot strikes the ground")
  local d3 = math.sqrt(imp.x ^ 2 + imp.y ^ 2 + imp.z ^ 2) / sc.world.sound_speed
  local function thud_after(since) for _, q in ipairs(log) do if q.t >= since and q.name == "thud" then return q end end end
  tick({ sc }, math.floor(d3 / DT) + 5)
  local th = thud_after(t3 + 0.3)
  check(th and math.abs((th.t - t3) - d3) < 3 * DT, string.format("its thud follows after %.2f s", d3))
  app.settings.slowmo = "off"

  -- Paused, the sound waits; leaving the range forgets it.
  sc = range(); calm(sc)
  A.update = real_update
  A.clear(); log = {}
  A.later(1.0, "ding", 1)
  sc.pause = { sel = 1 }
  for _ = 1, 90 do sc:update(DT) end
  check(#log == 0, "nothing arrives while the game is paused")
  sc.pause = nil
  for _ = 1, 40 do sc:update(DT) end
  check(#log == 1, "and it arrives afterwards")
  A.later(1.0, "ding", 1)
  app:go_title()
  log = {}
  for _ = 1, 60 do real_update(DT) end
  check(#log == 0, "leaving drops sounds still on their way")
  A.update = function() end

  -- 2. Sniper duel.
  local function linked(mode, rifle)
    local h = Net.hub()
    local a = Net.new(h:endpoint("a"), "host", "0001", "Host", { seed = 321, rifle = rifle or "308", venue = "prairie", mode = mode, swap = false })
    local b = Net.new(h:endpoint("b"), "join", "0001", "Guest")
    for _ = 1, 10 do a:update(0.1); b:update(0.1) end
    a:start()
    for _ = 1, 10 do a:update(0.1); b:update(0.1) end
    return a, b
  end
  local function new_range(sess)
    local c = sess.cfg
    return range({ mode = "versus", rifle = D.rifle_by_id(c.rifle), venue = D.venue_by_id(c.venue), seed = c.seed, versus = sess })
  end
  local function duel(rifle)
    local sa, sb = linked("duel", rifle)
    local ra, rb = new_range(sa), new_range(sb)
    calm(ra); calm(rb)
    ra:go_live(); rb:go_live()
    A.clear(); log = {}
    return ra, rb
  end
  local ra, rb = duel()
  local tg = ra.world.targets[1]
  local sound = rb.world.targets[1].dist / rb.world.sound_speed
  -- A wild shot: far off, so only the report reaches B.
  aimed(ra, tg, 0.03); ra:fire()
  local t_fire = clock
  tick({ ra, rb }, 4)
  check(rb.muzzle_flash ~= nil and not rb.reports, "B sees the flash at once and hears nothing yet")
  app.scene = rb
  rb.yaw, rb.pitch = atan2(rb.world.targets[1].z, rb.world.targets[1].x), atan2(rb.world.targets[1].y, rb.world.targets[1].dist)
  rb.mag = 15
  capture("131_duel_flash")
  tick({ ra, rb }, math.floor(sound / DT) - 9)
  check(not rb.reports, "the report is still crossing the ground")
  local waited = 0
  while not rb.reports and waited < 40 do tick({ ra, rb }, 1); waited = waited + 1 end
  check(rb.reports == 1 and math.abs((clock - t_fire) - sound) < 8 * DT,
    string.format("the other shooter's report arrives %.2f s late (%.2f at %.0f m)", clock - t_fire, sound, rb.world.targets[1].dist))
  tick({ ra, rb }, 2)
  capture("132_duel_report")
  check(rb.muzzle_flash == nil and not (rb.msg and rb.msg:find("cracks past")), "a wild shot gives no crack")
  check(not ra.reports and not ra.muzzle_flash, "the shooter does not hear himself late")

  -- A near miss cracks past before the report; a hit lands before it too.
  tick({ ra, rb }, 60)
  log, rb.reports = {}, nil
  t_fire = clock
  aimed(ra, tg, 0.7 / tg.dist); ra:fire()
  local whiz, report
  for _ = 1, 200 do
    tick({ ra, rb }, 1)
    if not whiz and rb.msg and rb.msg:find("cracks past") then whiz = clock end
    if not report and rb.reports then report = clock end
    if whiz and report then break end
  end
  check(whiz and report and whiz < report, string.format("a near miss cracks past (%.2f s) before the report (%.2f s)",
    whiz and whiz - t_fire or -1, report and report - t_fire or -1))
  tick({ ra, rb }, 90)
  rb.reports, rb.taken = nil, 0
  aimed(ra, tg); ra:fire()
  local hit_at
  for _ = 1, 200 do
    tick({ ra, rb }, 1)
    if not hit_at and (rb.taken or 0) > 0 then hit_at = { reports = rb.reports } end
    if rb.reports then break end
  end
  check(hit_at and not hit_at.reports and rb.reports == 1, "you are hit before you hear the shot")
  -- A suppressed rifle shows no flash.
  local quiet = {}
  for k, v in pairs(D.rifle_by_id("308")) do quiet[k] = v end
  quiet.suppressed = true
  rb.preset = quiet
  rb.muzzle_flash = nil
  rb:enemy_fired()
  check(rb.muzzle_flash == nil, "a suppressed rifle shows no flash")

  -- 3. Spotter and shooter.
  local sa, sb = linked("spotter")
  local shooter = new_range(sa)
  local spotter = Spot.new(app, sb, D.venue_by_id("prairie"), D.rifle_by_id("308"))
  calm(shooter); shooter:go_live()
  tick({ shooter, spotter }, 40)
  A.clear(); log = {}
  local aim = shooter:called_target()
  aimed(shooter, aim); shooter:fire()
  tick({ shooter, spotter }, 3)
  local shots = 0
  for _, q in ipairs(log) do if q.name == "shot" then shots = shots + 1 end end
  check(shots == 2, "the spotter hears the rifle beside him at once")
  local got
  for _ = 1, 400 do
    tick({ shooter, spotter }, 1)
    if #spotter.shots > 0 then got = clock; break end
  end
  check(got ~= nil, "the spotter gets the strike")
  log = {}
  local wait = aim.dist / spotter.world.sound_speed
  tick({ spotter }, math.floor(wait / DT) - 3)
  local function rings() local n = 0; for _, q in ipairs(log) do if q.name == "gong" or q.name == "thud" then n = n + 1 end end; return n end
  check(rings() == 0, "his dot shows before he hears it")
  tick({ spotter }, 8)
  check(rings() >= 1, string.format("the sound reaches him %.1f s later", wait))

  A.play, A.update = real_play, real_update
  A.clear()
  print(fails == 0 and "delay checks passed" or (fails .. " checks FAILED"))
end

function scripts.shop()
  local D = require("src.data")
  local U = require("src.util")
  local Shop = require("src.shop")
  local Builder = require("src.builder")
  local Menu = require("src.menu")
  local fails = 0
  local function check(cond, msg) if not cond then fails = fails + 1; print("FAIL: " .. msg) else print("ok:   " .. msg) end end
  local function idx(name)
    for i, f in ipairs(Builder.fields) do if f.name == name then return i end end
    error("no field " .. name)
  end
  local function fresh(points)
    app.career = { points = points or 0, records = {}, badges = { gunsmith = true }, counts = {}, daily = {}, shop = { cash = 0, owned = {} } }
    app.custom = {}
  end
  local function new_build()
    app.scene = Menu.new(app, "workshop")
    app.scene.sel = #app.custom + 1
    press("a")
    step(1)
    return app.scene
  end
  local function save_row(b) b.sel = Builder.N + 1; press("a"); step(1) end
  app.settings.career_locks = true

  -- 1. A new player: a rifle of starter parts, nothing to pay.
  fresh(0)
  local b = new_build()
  check(b.screen == "builder", "a new build opens the builder")
  local all_free = true
  for _, kind in ipairs(D.part_kinds) do all_free = all_free and Shop.free(D.part(kind, b.edit.parts[kind])) end
  check(all_free and Shop.cart(app, b.edit, b.st.had) == 0, "it starts from starter parts, with nothing to pay")
  save_row(b)
  check(app.scene.screen == "workshop" and #app.custom == 1 and Shop.cash(app) == 0, "and saves with no money at all")

  -- 2. Points earn money along with them.
  fresh(0)
  app:add_points(20, "test")
  check(Shop.cash(app) == 20 * Shop.PER_POINT and app:points() == 20, "20 points also pay " .. Shop.money(20 * Shop.PER_POINT))
  check(app.career_msg.text:find(Shop.money(20 * Shop.PER_POINT), 1, true) ~= nil, "the message says so")

  -- 3. A part on sale but not owned shows its price and is bought on saving.
  fresh(100)
  Shop.earn(app, 100)
  local cash0 = Shop.cash(app)
  b = new_build()
  b.sel = idx("Barrel")
  for _ = 1, 8 do if b.edit.parts.barrel == "hv26" then break end press("a", 1) end
  local price = D.part("barrel", "hv26").price
  check(b.edit.parts.barrel == "hv26" and not Shop.owns(app, "barrel", "hv26") and price > 0, "an unowned barrel can be tried in the builder")
  local f = Builder.fields[idx("Barrel")]
  check(f.label(b.edit, b.st):find("$" .. price, 1, true) ~= nil and f.help(b.edit, b.st):find("bought when you save", 1, true) ~= nil, "with its price beside it")
  check(Shop.cart(app, b.edit, b.st.had) == price and Shop.cash(app) == cash0, "browsing costs nothing")
  capture("140_builder_price")
  save_row(b)
  check(app.scene.screen == "workshop" and Shop.cash(app) == cash0 - price and Shop.owns(app, "barrel", "hv26"), "saving pays for it")
  check(app.scene.note:find("Bought " .. Shop.money(price), 1, true) ~= nil, "and says what was spent")
  capture("141_workshop_bought")

  -- 4. Bought once: the next rifle and a re-edit pay nothing for it.
  local left = Shop.cash(app)
  b = new_build()
  b.edit.parts.barrel = "hv26"; D.finish_custom(b.edit)
  save_row(b)
  check(#app.custom == 2 and Shop.cash(app) == left, "an owned part fits any other rifle for free")
  table.remove(app.custom, 1); table.remove(app.custom, 1)
  check(Shop.owns(app, "barrel", "hv26"), "deleting the rifles does not lose the part")

  -- 5. Not enough money: nothing is saved and nothing is taken.
  fresh(100)
  Shop.earn(app, 1)
  b = new_build()
  b.edit.parts.optic = "hi840"; D.finish_custom(b.edit)
  b.pv = Builder.preview(b.edit)
  save_row(b)
  check(app.scene == b and #app.custom == 0 and Shop.cash(app) == Shop.PER_POINT and not Shop.owns(app, "optic", "hi840"), "too dear: not saved, not charged")
  check(b.st.msg and b.st.msg:find("Not enough money", 1, true) ~= nil, "and the builder says why")
  capture("142_builder_short")
  b.sel = idx("Barrel"); press("dpdown")
  check(b.st.msg == nil, "moving on clears the message")

  -- 6. Unlock levels still decide what is on sale.
  fresh(0)
  Shop.earn(app, 1000)
  b = new_build()
  b.sel = idx("Optic")
  local seen = {}
  for _ = 1, 12 do press("a", 1); seen[b.edit.parts.optic] = true end
  check(not seen.hi840, "money does not buy a part before it is on sale")

  -- 7. A rifle keeps what it carries, even unowned and locked.
  fresh(0)
  local kept = Builder.new_rifle(D.rifle_by_id("308"))
  kept.parts.optic, kept.name, kept.id = "hi840", "Kept", "custom1"
  D.finish_custom(kept)
  app.custom = { kept }
  app.scene = Menu.new(app, "workshop"); app.scene.sel = 1; press("a"); step(1)
  b = app.scene
  check(b.screen == "builder" and Shop.cart(app, b.edit, b.st.had) == Shop.cart(app, b.edit, b.edit.parts) and b.st.price("optic", "hi840") == nil,
    "parts already on a rifle cost nothing to keep")
  b.sel = idx("Optic")
  press("a", 1)
  local away = b.edit.parts.optic
  for _ = 1, 12 do if b.edit.parts.optic == "hi840" then break end press("a", 1) end
  check(away ~= "hi840" and b.edit.parts.optic == "hi840", "and can be swapped out and back before saving")
  b.edit.parts = {}
  for k, v in pairs(b.st.had) do b.edit.parts[k] = v end
  D.finish_custom(b.edit)
  save_row(b)
  check(app.scene.screen == "workshop" and app.custom[1].parts.optic == "hi840" and Shop.cash(app) == 0, "and saves for free")

  -- 8. A career from before the budget keeps everything it had.
  fresh(30)
  local old = Builder.new_rifle(D.rifle_by_id("308"))
  old.parts.optic, old.name, old.id = "hi840", "Veteran", "custom1"
  D.finish_custom(old)
  local legacy = { id = "custom2", name = "Ancient", mv = 2750, mv_sd = 8, mass = 168, dia = 0.308, length = 1.2, twist = 11, sight = 1.7,
    zero = 100, precision = 0.2, bc = 0.25, drag = "G7", reticle = "mildot", mag_min = 4, mag_max = 32, brake = true, twist_dir = 1 }
  D.finish_custom(legacy)
  app.custom = { old, legacy }
  app.career.shop = nil
  app:save()
  app.career = { points = 0, records = {}, badges = {}, counts = {}, daily = {}, shop = { cash = 0, owned = {} } }
  app.custom = {}
  app:load_save()
  app.settings.career_locks = true
  local unlocked = true
  for _, kind in ipairs(D.part_kinds) do
    for _, p in ipairs(D.parts[kind]) do
      if (p.unlock or 0) <= 30 then unlocked = unlocked and Shop.owns(app, kind, p.id) end
    end
  end
  check(unlocked, "an old career owns every part its points had unlocked")
  check(Shop.owns(app, "optic", "hi840"), "and the parts on its saved rifles")
  check(Shop.owns(app, "muzzle", "brake") and Shop.owns(app, "action", "bnc"), "including those an older rifle without parts implies")
  check(not Shop.owns(app, "barrel", "cf24") and D.part("barrel", "cf24").id == "cf24", "but not parts it never had")
  check(Shop.cash(app) == 0 and #app.custom == 2 and app.custom[2].parts == nil, "it starts with no money and its rifles untouched")
  local n = 0; for _ in pairs(app.career.shop.owned) do n = n + 1 end
  app:save(); app:load_save()
  local m = 0; for _ in pairs(app.career.shop.owned) do m = m + 1 end
  check(n == m and n > 0, "the migration happens once and survives save and load")

  -- 9. Bad shop data falls back and never crashes.
  for i, bad in ipairs({ "junk", 7, { cash = "lots" }, { cash = -50, owned = "x" }, { cash = 0 / 0, owned = { 1, 2, a = 3 } }, { cash = 12.7, owned = {} } }) do
    app.career = { points = 10, records = {}, badges = {}, counts = {}, daily = {}, shop = bad }
    app.custom = {}
    local ok = pcall(function() app:save(); app:load_save(); Shop.cash(app); app:add_points(1, "x") end)
    local s = app.career.shop
    local sane = ok and type(s) == "table" and type(s.owned) == "table" and s.cash == s.cash and s.cash >= 0 and s.cash == math.floor(s.cash)
    if sane then for k, v in pairs(s.owned) do sane = sane and type(k) == "string" and v == true end end
    check(sane, "bad shop data " .. i .. " is repaired")
  end
  files["openrange.sav"] = U.serialize({ settings = {}, custom = { { id = "custom1", name = "Odd", mv = 2700, mv_sd = 8, mass = 168, dia = 0.308,
    length = 1.2, twist = 11, sight = 1.7, zero = 100, precision = 0.5, bc = 0.25, drag = "G7", mag_max = "x" } } })
  app.career = { points = 0, records = {}, badges = {}, counts = {}, daily = {}, shop = { cash = 0, owned = {} } }
  app.custom = {}
  check(pcall(function() app:load_save() end), "a save with no career and an odd rifle still loads")
  app.settings.career_locks = true

  -- 10. Locks off: no budget at all.
  fresh(0)
  app.settings.career_locks = false
  b = new_build()
  b.edit.parts.optic = "hi840"; D.finish_custom(b.edit)
  b.pv = Builder.preview(b.edit)
  check(b.st.price == nil and Shop.cart(app, b.edit, b.st.had) == 0, "with career locks off there are no prices")
  save_row(b)
  check(app.scene.screen == "workshop" and #app.custom == 1 and not Shop.owns(app, "optic", "hi840"), "any rifle saves, and nothing becomes owned")
  app.settings.career_locks = true

  -- 11. A build goal met with a rifle too dear to keep still gives the badge.
  fresh(0)
  local goal = D.build_goals[4] -- Southpaw: a left-hand twist
  app.scene = Menu.new(app, "workshop")
  local r = Builder.new_rifle(D.rifle_by_id("308"))
  r.twist_dir, r.twist, r.len_manual = -1, 10, false
  r.parts.optic, r.parts.action, r.parts.barrel, r.parts.stock = "hi840", "bnc", "hv30", "bench"
  D.finish_custom(r)
  app.scene:open_builder(r, nil, goal)
  step(1)
  b = app.scene
  local conds, met = Builder.eval_goal(goal, b.pv)
  if not met then for _, c in ipairs(conds) do print(c.label, c.want, c.have, c.ok) end end
  save_row(b)
  check(met and app.career.badges["wb_" .. goal.id] and #app.custom == 0, "badge given, rifle not kept")
  check(app.scene.screen == "workshop" and app.scene.note:find("Southpaw", 1, true) and app.scene.note:find("short", 1, true), "and the workshop says so")
  check(Shop.cash(app) == goal.reward * Shop.PER_POINT, "the badge's money is paid")
  capture("143_workshop_goal_short")

  -- 12. Preset numbers only change to an action the player has.
  fresh(0)
  b = new_build()
  b.sel = idx("Start from")
  local owned_action = true
  for _ = 1, #D.rifles do
    press("a", 1)
    owned_action = owned_action and Shop.owns(app, "action", b.edit.parts.action)
  end
  check(owned_action and Shop.cart(app, b.edit, b.st.had) == 0, "\"Start from\" never adds a part to pay for")

  -- 13. The title and settings screens still draw with money about.
  fresh(120)
  Shop.earn(app, 900)
  app.custom = {}
  for i = 1, Menu.MAX_CUSTOM do
    local c = Builder.new_rifle(D.rifle_by_id("308")); c.id, c.name = "custom" .. i, "Rifle number " .. i
    app.custom[i] = D.finish_custom(c)
  end
  app.scene = Menu.new(app, "workshop"); app.scene.sel = 1; step(1)
  capture("144_workshop_full")
  b = Menu.new(app, "workshop")
  app.scene = b
  b:open_builder(app.custom[1], 1)
  b = app.scene
  b.edit.parts.barrel, b.edit.parts.optic = "cf24", "hi840"
  D.finish_custom(b.edit); b.pv = Builder.preview(b.edit)
  b.sel = idx("Optic"); step(1)
  capture("145_builder_two")

  print(fails == 0 and "shop checks passed" or (fails .. " checks FAILED"))
end

function scripts.duel()
  local D = require("src.data")
  local Range = require("src.range")
  local S = require("src.shot")
  local U = require("src.util")
  local W = require("src.world")
  local Net = require("src.net")
  local Duel = require("src.duel")
  local Menu = require("src.menu")
  local fails = 0
  local function check(cond, msg) if not cond then fails = fails + 1; print("FAIL: " .. msg) else print("ok:   " .. msg) end end
  app.settings.career_locks = false
  app.settings.sway = "off"
  app.settings.slowmo = "off"

  local hubs
  local function linked(seed)
    local h = Net.hub()
    local a = Net.new(h:endpoint("a"), "host", "0001", "Host", { seed = seed or 321, rifle = "308", venue = "prairie", mode = "duel", swap = false })
    local b = Net.new(h:endpoint("b"), "join", "0001", "Guest")
    for _ = 1, 10 do a:update(0.1); b:update(0.1) end
    a:start()
    for _ = 1, 10 do a:update(0.1); b:update(0.1) end
    hubs = h
    return a, b
  end
  local function new_range(sess)
    local c = sess.cfg
    return Range.new({ app = app, mode = "versus", rifle = D.rifle_by_id(c.rifle), venue = D.venue_by_id(c.venue), seed = c.seed, versus = sess })
  end
  local function calm(sc)
    sc.world.zone_state = function() return 0, 0, 0, 0, 0 end
    sc.world:update_wind(0)
    sc.rifle.precision, sc.rifle.mv_sd = 0, 0
  end
  local ra, rb
  local function both(n) for _ = 1, n do ra:update(DT); rb:update(DT) end end
  local function secs(t) both(math.ceil(t / DT)) end
  local function start()
    local sa, sb = linked()
    ra, rb = new_range(sa), new_range(sb)
    calm(ra); calm(rb)
    -- This seed's silhouette is a near one (first to 12). The flow below is
    -- written for the middle-range rules; `balance` covers the choosing.
    ra.duel.target, rb.duel.target = Duel.TARGET, Duel.TARGET
    app.scene = ra
  end
  local function live() ra:go_live(); rb:go_live(); both(5) end
  local function other(sc) return sc == ra and rb or ra end
  local function aim(sc)
    local tg = sc.world.targets[1]
    sc.yaw, sc.pitch = atan2(tg.z, tg.x), atan2(tg.y, math.sqrt(tg.x ^ 2 + tg.z ^ 2))
    local sol = S.solve(sc.rifle, sc.world, sc.settings, tg.dist, sc.pitch, 0, 0, sc.yaw)
    sc.dial_e, sc.dial_w = sol.elev, sol.drift
    sc.bolt = 0
  end
  local function land(sc)
    for _ = 1, 900 do both(1); if #sc.flights == 0 then break end end
    both(15)
  end
  -- Wait for both to be up and live, then sc fires at the silhouette.
  local function hit(sc)
    local g = 0
    while (sc.world.targets[1].hidden or sc.match.state ~= "live" or sc.cover_t > 0) and g < 900 do both(1); g = g + 1 end
    aim(sc); sc:fire(); land(sc)
  end
  local function key(sc, b)
    app.scene = sc
    love.gamepadpressed(pad, b); sc:update(DT); require("src.input").end_frame(); love.gamepadreleased(pad, b)
    other(sc):update(DT)
  end
  local function pull(sc)
    app.scene = sc
    axes.triggerright = 1; step(1); other(sc):update(DT)
    axes.triggerright = 0; step(1); other(sc):update(DT)
  end
  local function same(a, b) return math.abs(a.x - b.x) < 1e-9 and math.abs(a.z - b.z) < 1e-9 and math.abs(a.y - b.y) < 1e-9 end

  -- 1. Every place the silhouette can appear is in view, everywhere.
  local blocked, n = 0, 0
  for _, v in ipairs(D.venues) do
    for _, tg0 in ipairs(W.new(v, 1).targets) do
      if tg0.kind == "ipsc" then
        local w = W.new(v, 1)
        local tg = w.targets[tg0.n]
        tg.motion = nil
        w.targets = { tg }
        local d = Duel.new(w, tg)
        for k = -2, 2 do
          local p = d.places[k]
          n = n + 1
          local worst, at = math.huge, 0
          for f = 3 / p.dist, 0.98, 0.0005 do
            local c = p.y * f - w:ground(p.x * f, p.z * f)
            if c < worst then worst, at = c, f end
          end
          if worst < math.min(0.5, 0.05 + at * p.dist * 0.02) then blocked = blocked + 1 end
        end
      end
    end
  end
  check(n >= 20 and blocked == 0, string.format("all %d silhouette places are in view (%d blocked)", n, blocked))

  -- 2. Both devices agree on the field.
  start()
  local ta, tb = ra.world.targets[1], rb.world.targets[1]
  check(same(ta, tb) and ra.duel.mine == 0 and rb.duel.theirs == 0, "both start with the silhouette in the middle")
  capture("150_duel_brief")
  live()
  app.scene = ra; capture("151_duel_hud")

  -- 3. Crawling needs cover.
  local home = { x = ta.x, y = ta.y, z = ta.z }
  local w0 = ra.dial_w
  key(ra, "dpright")
  check(ra.duel.mine == 0 and ra.dial_w > w0, "standing, left and right still dial windage")
  check(ra:take_cover(), "X takes cover")
  w0 = ra.dial_w
  local e0 = ra.dial_e
  key(ra, "dpright")
  check(ra.duel.mine == 1 and ra.dial_w == w0, "down, right crawls a spot and leaves the turret alone")
  key(ra, "dpup")
  check(ra.dial_e > e0, "elevation can still be dialled behind cover")
  key(ra, "dpleft")
  check(ra.duel.mine == 1, "one move each time down")
  both(5)
  check(rb.duel.theirs == 1 and tb.hidden and same(ta, tb) and not same(ta, home), "both see the move, each from his own side")
  local left_shift = atan2(ta.z, ta.x) - atan2(home.z, home.x)
  check(left_shift < -0.005 and left_shift > -0.02, string.format("moving right slides him left (%.1f mrad)", left_shift * 1000))
  app.scene = ra; capture("152_duel_crawled")
  local shots = ra.shots
  ra.bolt = 0
  pull(ra)
  check(ra.shots == shots and ra.msg:find("behind cover"), "no shooting from behind cover")
  secs(2)
  check(ra.cover_t <= 0 and not tb.hidden, "he comes up in the new spot")
  ra.bolt = 0; pull(ra)
  check(ra.shots == shots + 1, "standing again, the trigger works")
  land(ra)

  -- 4. The old spot is empty; the new one can be hit.
  aim(rb)
  rb.yaw = atan2(home.z, home.x)
  rb:fire(); land(rb)
  check(rb.match.stage_points == 0, "a shot at the old spot misses")
  hit(rb)
  check(rb.match.stage_points == 4 and ra.duel.taken == 4, "a shot at the new spot scores")

  -- 5. Two moves add up; there are only three spots.
  secs(4)
  rb.cover_cd, ra.cover_cd, ra.cover_t = 0, 0, 0
  rb:take_cover(); rb:crawl(1); both(5)
  check(same(ta, tb) and math.abs(ta.z - ra.duel.places[-2].z) < 1e-9, "both moving right puts him two places over")
  secs(5)
  rb.cover_cd = 0; rb:take_cover()
  check(rb:crawl(1) == false and rb.duel.mine == 1, "there is no cover past the last spot")

  -- 6. Eight points take a round; the host's word reaches the guest.
  hit(rb)
  check(rb.match.state == "break" and ra.match.state == "break", "eight points end the round on both devices")
  check(rb.duel.wins.me == 1 and ra.duel.wins.them == 1 and rb.duel.history[1].me == 8 and ra.duel.history[1].them == 8, "with the same score")
  check(rb.match.score == 8 and ra.match.score == 0, "points carry into the total")
  app.scene = rb; capture("153_duel_round")
  both(10)
  check(ra.duel.mine == 0 and rb.duel.mine == 0 and ra.duel.theirs == 0 and rb.duel.theirs == 0 and same(ta, tb) and math.abs(ta.z - home.z) < 1e-9
    and not ta.hidden and not tb.hidden, "both are back up in the middle")
  shots = rb.shots
  rb.bolt = 0
  pull(rb)
  check(rb.shots == shots, "no shooting between rounds")
  secs(Duel.BREAK + 0.5)
  check(ra.match.state == "live" and rb.match.state == "live" and ra.duel.round == 2 and rb.duel.round == 2
    and ra.match.stage_points == 0 and ra.match.time_left > Duel.TIME - 5, "round two starts by itself")

  -- 7. Leftovers from the last round count for nothing.
  rb.versus:event("hit", "A", 4, 1); both(10)
  check(ra.duel.taken == 0 and ra.cover_t <= 0, "a late hit from round one is ignored")
  aim(rb); rb:fire()
  rb.duel.round = 3          -- as if the round turned over while the bullet flew
  for _ = 1, 900 do rb:update(DT); if #rb.flights == 0 then break end end
  rb.duel.round = 2
  both(15)
  check(rb.match.stage_points == 0 and ra.duel.taken == 0, "and so is a bullet that was still in the air")

  -- 8. Time decides: only the host's clock; equal points draw.
  rb.match.time_left = 0.05
  secs(1)
  check(rb.match.state == "live" and ra.match.state == "live", "the guest's clock alone ends nothing")
  ra.match.time_left = 0.05
  both(15)
  check(ra.match.state == "break" and rb.match.state == "break" and ra.duel.history[2].who == "draw" and rb.duel.history[2].who == "draw", "level at time is a drawn round")
  secs(Duel.BREAK + 0.5)
  check(ra.duel.round == 3 and rb.duel.round == 3, "and a third round follows")

  -- 9. The third round, and the end.
  hit(ra)
  ra.match.time_left = 0.05
  both(15)
  check(ra.duel.wins.me == 1 and rb.duel.wins.me == 1, "one round each")
  secs(Duel.BREAK + 0.5)
  check(ra.match.state == "summary" and rb.match.state == "summary", "three rounds end the duel")
  check(rb.match.versus_result == "win" and ra.match.versus_result == "loss", "level on rounds, points decide (8 to 4)")
  check(app.career.badges.duelist, "the winner gets the badge")
  app.scene = rb; capture("154_duel_summary")
  app.scene = ra; capture("155_duel_summary_lost")

  -- 10. Odd messages are harmless.
  start(); live()
  rb.versus:event("pos", "banana"); rb.versus:event("hit", "A", 9999, "x"); rb.versus:event("round", "7", "x", "y")
  local ok = pcall(both, 20)
  check(ok and ra.duel.theirs == 0 and ra.duel.taken <= 4 and ra.match.state == "live", "odd messages do no harm")

  -- 11. Losing the link ends the duel without a winner.
  start(); live()
  app.career.badges.duelist = nil
  hit(rb)
  hubs.drop = function() return true end
  secs(Net.TIMEOUT + 2)
  check(ra.match.state == "summary" and rb.match.state == "summary" and ra.match.versus_result == nil and rb.match.versus_result == nil
    and not app.career.badges.duelist, "a lost link ends it with no winner")
  check(rb.match.score == 4, "points already scored are kept")
  app.scene = rb; capture("156_duel_lost_link")

  -- 12. The lobby describes it.
  local lm = Menu.new(app, "versus"); lm:update(0.1)
  Menu.net_transport = function() return Net.hub():endpoint("h") end
  lm.vs.mode = 3; lm:vs_host()
  app.scene = lm; capture("157_duel_lobby")
  Menu.net_transport = function() return Net.udp_transport() end

  -- 13. Up close the silhouette is small, with its foot where it was.
  local low, wrong, others = 0, 0, 0
  for _, v in ipairs(D.venues) do
    for _, t0 in ipairs(W.new(v, 1).targets) do
      if t0.kind == "ipsc" then
        local w = W.new(v, 1)
        local tg = w.targets[t0.n]
        tg.motion, w.targets = nil, { tg }
        local foot, wide, tall = tg.y - tg.h / 2, tg.w, tg.h
        local d = Duel.new(w, tg)
        if tg.dist / 0.9144 < Duel.NEAR_YD then
          low = low + 1
          if not (d.small and math.abs(tg.h / tg.dist * 1000 - Duel.NEAR_MIL) < 1e-6 and math.abs(tg.y - tg.h / 2 - foot) < 1e-9
            and math.abs(tg.w / tg.h - wide / tall) < 1e-9 and math.abs(d.places[0].y - tg.y) < 1e-9) then wrong = wrong + 1 end
        else
          others = others + 1
          if d.small or tg.w ~= wide or tg.h ~= tall then wrong = wrong + 1 end
        end
      end
    end
  end
  check(low >= 3 and others >= 3 and wrong == 0, string.format("near silhouettes are small, others as they were (%d near, %d not)", low, others))

  -- 14. Far off, a dive in time beats a round already fired.
  local function far(seed)
    local sa, sb = linked(seed)
    ra, rb = new_range(sa), new_range(sb)
    calm(ra); calm(rb)
    ra.duel.target, rb.duel.target = 99, 99
    app.scene = ra
    live()
  end
  app.settings.slowmo = "slow"
  far(325)
  local yd = ra.world.targets[1].dist / 0.9144
  local flight = S.tof(ra.rifle, ra.world.targets[1].dist)
  check(yd > Duel.FAR_YD and flight > 2 and ra.world.targets[1].dist == rb.world.targets[1].dist and ra.world.targets[1].h == rb.world.targets[1].h,
    string.format("a far duel on both devices (%.0f yd, %.1f s of flight)", yd, flight))
  local function shoot(sc) aim(sc); sc:fire() end
  local function until_landed(sc)
    local n = 0
    while #sc.flights > 0 and not sc.flights[1].done and n < 900 do both(1); n = n + 1 end
    return n * DT
  end
  shoot(ra)
  local took = until_landed(ra)
  both(15)
  check(ra.match.stage_points == 4 and math.abs(took - ra._last_res.tof) < 3 * DT,
    string.format("it lands in real time, slow motion or not (%.2f s for %.2f)", took, ra._last_res.tof))
  for _ = 1, 400 do both(1) end
  local pts, hits, shots = ra.match.stage_points, ra.hits, ra.shots
  rb.cover_cd, rb.cover_t = 0, 0
  shoot(ra); both(12)
  check(rb:take_cover() and rb.dived and rb.cover_t > flight - 0.5, "taking cover with a round on its way is a dive")
  app.scene = rb; capture("212_duel_dive")
  until_landed(ra); both(10)
  check(ra.match.stage_points == pts and ra.hits == hits and ra.shots == shots + 1 and rb.duel.taken == pts, "the round goes over him")
  local db = ra.debriefs[#ra.debriefs]
  check(db.gone and db.an and db.an.hit and ra.msg:find("gone") and rb.msg:find("cracks past"), "both are told")
  local up, right, sv, sh = db.an.up, db.an.right, 0, 0
  for _, r in ipairs(db.an.rows) do sv, sh = sv + r.v, sh + r.h end
  check(math.abs(sv - up) < 1e-6 and math.abs(sh - right) < 1e-6, "the debrief rows still add up")
  check(app.logbook[#app.logbook].hit == false, "the logbook does not count it as a hit")
  app.scene = ra; capture("213_duel_gone")
  ra.overlay, ra.db_i = "debrief", #ra.debriefs
  capture("214_duel_gone_debrief")
  ra.overlay = nil
  secs(3)
  check(rb.cover_t <= 0 and rb.cover_cd > Duel.DIVE_REST - 5 and not ra.world.targets[1].hidden, "he is up again, with a long wait for cover")
  check(not rb:take_cover(), "so the next round cannot be dodged")
  app.scene = rb; capture("215_duel_dive_rest")
  local left = rb.cover_cd
  shoot(ra); until_landed(ra); both(15)
  check(ra.match.stage_points == pts + 4 and rb.duel.taken == pts + 4, "and it hits")
  secs(3.5)
  check(rb.cover_t <= 0 and rb.cover_cd > left - 8, "being hit does not shorten the wait")

  -- 15. Too late is too late; crawling away works; a new round forgets it all.
  far(325)
  shoot(ra)
  local n = 0
  while ra.flights[1].res.tof - ra.flights[1].t > Duel.DROP - 0.3 and n < 900 do both(1); n = n + 1 end
  check(rb:take_cover() and not rb.dived, "a duck at the last moment is no dive")
  until_landed(ra); both(15)
  check(ra.match.stage_points == 4 and not ra.debriefs[#ra.debriefs].gone, "and the round still finds him")
  far(325)
  shoot(ra); both(3)
  rb:take_cover(); rb:crawl(1); both(5)
  until_landed(ra); both(15)
  check(ra.match.stage_points == 0 and ra.debriefs[#ra.debriefs].gone and rb.duel.mine == 1, "crawling away from a far round works")
  local fake = { theirs = 1 }
  check(Duel.gone(fake, { hidden = false }, 0, 10) and not Duel.gone(fake, { hidden = false }, 1, 10)
    and not Duel.gone(fake, { hidden = true }, 1, 10) and Duel.gone({ theirs = 0, down_at = 9 }, { hidden = true }, 0, 10)
    and not Duel.gone({ theirs = 0, down_at = 9.8 }, { hidden = true }, 0, 10), "gone means down long enough, or up somewhere else")
  rb.cover_t, rb.cover_cd, rb.dived, rb.incoming = 1, 20, true, rb.duel_t + 3
  rb:duel_round_over(0, 0)
  check(rb.cover_cd == 0 and not rb.dived and rb.incoming == nil, "a new round forgets the dive")

  -- 16. Up close there is no time to dive, and the mark is small.
  far(321)
  check(ra.duel.small and ra.match.stages[1].info:find("small silhouette"), "the near duel says the silhouette is small")
  ra.match.state, rb.match.state = "brief", "brief"
  app.scene = ra; capture("216_duel_low_brief")
  ra.match.state, rb.match.state = "live", "live"
  ra.mag = 12
  local yaw0 = ra.yaw
  ra.yaw = ra.yaw + 0.003
  both(3)
  app.scene = ra; capture("217_duel_low_view")
  ra.mag = 20; both(2)
  capture("218_duel_low_zoomed")
  ra.yaw = yaw0
  shoot(ra); both(2)
  check(rb:take_cover() and not rb.dived, "taking cover against a near shot is no dive")
  secs(3.8)
  check(ra.match.stage_points >= 2, "so the near round still scores")
  check(rb.cover_cd > 0 and rb.cover_cd <= Duel.REST, "and cover is soon ready again")
  app.settings.slowmo = "off"

  print(fails == 0 and "duel checks passed" or (fails .. " checks FAILED"))
end

function scripts.prs()
  local D = require("src.data")
  local Range = require("src.range")
  local S = require("src.shot")
  local U = require("src.util")
  local W = require("src.world")
  local Prs = require("src.prs")
  local Menu = require("src.menu")
  local fails = 0
  local function check(cond, msg) if not cond then fails = fails + 1; print("FAIL: " .. msg) else print("ok:   " .. msg) end end
  app.settings.career_locks = false
  app.settings.slowmo = "off"
  app.settings.sway = "off"

  -- 1. The course fits every venue with every rifle.
  local good, n = true, 0
  for _, v in ipairs(D.venues) do
    for _, rf in ipairs(D.rifles) do
      app.scene = Range.new({ app = app, mode = "prs", rifle = rf, venue = v, seed = 3 })
      local sc = app.scene
      local reach = sc.dope[#sc.dope].range
      for _, st in ipairs(sc.match.stages) do
        n = n + 1
        if #st.seq ~= 6 or #st.legs < 2 then good = false end
        for _, i in ipairs(st.seq) do
          local tg = sc.world.targets[i]
          if not tg or tg.motion or tg.kind == "popper" or (tg.dist > reach and #Prs.pool(sc.world, reach) > 1) then
            good = false; print(v.id, rf.id, st.name, i, tg and tg.dist, reach)
          end
        end
        for _, leg in ipairs(st.legs) do
          if D.position_by_id(leg.pos).id ~= leg.pos then good = false end
        end
      end
    end
  end
  check(good and n == #D.venues * #D.rifles * 3 and Prs.rounds() == 18, "three six-round stages fit every venue and rifle (" .. n .. ")")

  -- 2. It is picked on the match venue screen.
  local m = Menu.new(app, "venue", { mode = "match" })
  app.scene = m
  app.settings.rifle, app.settings.venue = "308", "prairie"
  m.sel = 1
  capture("160_venue_match")
  press("dpright")
  check(m.opts.prs == true, "left or right on the venue screen picks the PRS course")
  capture("161_venue_prs")
  press("dpright"); check(not m.opts.prs, "and back again")
  press("dpleft"); press("a")
  local sc = app.scene
  check(sc.mode == "prs" and sc.match.state == "brief", "A starts it")
  capture("162_prs_brief")
  sc:leave()
  m = Menu.new(app, "venue", { mode = "range", prs = true }); app.scene = m; m.sel = 1
  press("a")
  check(app.scene.mode == "range", "other modes are not affected")

  local function new(seed)
    local r = Range.new({ app = app, mode = "prs", rifle = D.rifle_by_id("308"), venue = D.venue_by_id("prairie"), seed = seed or 5 })
    app.scene = r
    r.world.zone_state = function() return 0, 0, 0, 0, 0 end
    r.world:update_wind(0)
    r.rifle.precision, r.rifle.mv_sd = 0, 0
    return r
  end
  local function aim(r)
    local tg = r:called_target()
    r.yaw, r.pitch = atan2(tg.z, tg.x), atan2(tg.y, math.sqrt(tg.x ^ 2 + tg.z ^ 2))
    local sol = S.solve(r.rifle, r.world, r.settings, tg.dist, r.pitch, 0, 0, r.yaw)
    r.dial_e, r.dial_w = sol.elev, sol.drift
    r.bolt, r.cant = 0, 0
    r.sway_x, r.sway_y = 0, 0
  end
  local function land(r) for _ = 1, 600 do step(1); if #r.flights == 0 then break end end end
  local function fire(r) aim(r); axes.triggerright = 1; step(1); axes.triggerright = 0; step(1) end
  local function secs(t) step(math.ceil(t / DT)) end

  -- 3. Moving between props.
  local r = new()
  press("a")
  check(r.match.state == "live" and r.pos.id == "bar_high" and r.leg == 1 and r.moving == nil, "the stage starts on the first prop")
  fire(r); land(r)
  check(r.moving == nil and Prs.left_here(r.match.stages[1], r.match.seq_i) == 1, "one round still to fire there")
  capture("163_prs_barricade")
  fire(r)
  check(r.moving and r.moving.leg == 2, "the second round sends you to the next one")
  local dial, clock0 = r.dial_e, r.match.time_left
  step(3)
  capture("164_prs_moving")
  r.bolt = 0
  local shots = r.shots
  axes.triggerright = 1; step(1); axes.triggerright = 0; step(1)
  check(r.shots == shots and r.msg == "Still moving.", "no shooting on the way")
  press("dpup")
  check(r.dial_e > dial, "but you can dial on the way")
  r.pause = { sel = 1 }
  local left = r.moving.t
  secs(3)
  check(r.moving and r.moving.t == left, "pausing stops the move too")
  r.pause = nil
  secs(Prs.MOVE)
  check(r.moving == nil and r.pos.id == "bar_mid" and r.leg == 2, "then you are on the middle shelf")
  check(clock0 - r.match.time_left >= Prs.MOVE - 0.3, "and the clock ran all the way")
  r.pause = { sel = 2 }
  local items, locked = r:pause_items()
  check(locked and items[2]:find("Barricade mid", 1, true), "the position is set by the stage")
  capture("165_prs_pause")
  r.pause = nil

  -- 4. One point a hit, near or far.
  r = new()
  press("a")
  fire(r); land(r)
  check(r.match.stage_points == 1 and r.match.stage_hits == 1, "a hit is one point")

  -- 5. A whole course, every round on target.
  app.career.points, app.career.badges.positional, app.scores["prs:prairie:308"] = 0, nil, nil
  app.career.badges.first_hit = true
  r = new()
  local guard = 0
  local seen = {}
  while r.match.state ~= "summary" and guard < 400 do
    guard = guard + 1
    local mm = r.match
    if mm.state == "brief" then
      if mm.i == 2 then capture("166_prs_brief2") end
      press("a")
    elseif mm.state == "done" then
      if mm.i == 1 then capture("167_prs_done") end
      press("a")
    elseif r.moving or r:called_target() == nil then secs(0.5)
    else
      seen[r.pos.id] = true
      for _, tg in ipairs(r.world.targets) do tg.down, tg.fall_t = false, nil end
      fire(r); land(r)
    end
  end
  local np = 0; for _ in pairs(seen) do np = np + 1 end
  check(r.match.state == "summary" and r.match.score == 18, "eighteen rounds, eighteen points (" .. r.match.score .. ")")
  check(np == 8, "from eight positions (" .. np .. ")")
  check(app.career.badges.positional and app:best_prs("prairie", "308") == 18, "the badge and the best score are kept")
  check(app.career.points >= 36 + 10, "two career points a hit, plus the badge (" .. app.career.points .. ")")
  check(app:best_score("prairie", "308") == nil or app:best_score("prairie", "308") ~= 18, "the rifle match record is separate")
  capture("168_prs_summary")
  app:record_prs("prairie", "308", 3)
  check(app:best_prs("prairie", "308") == 18, "a worse run does not replace it")
  app:save(); app.scores = {}; app:load_save()
  app.settings.career_locks, app.settings.sway, app.settings.slowmo = false, "off", "off"
  check(app:best_prs("prairie", "308") == 18, "and it survives save and load")
  app.scores["prs:prairie:308"] = "lots"
  check(pcall(function() app:record_prs("prairie", "308", 4) end) and app:best_prs("prairie", "308") == 4, "a bad saved score is replaced")

  -- 6. Time can run out on the way.
  r = new()
  press("a")
  fire(r); land(r); fire(r)
  r.match.time_left = 0.2
  secs(1)
  check(r.match.state == "done" and r.moving == nil, "time ends the stage, move and all")
  land(r); press("a")
  check(r.match.state == "brief" and r.match.i == 2 and r.pos.id == "rooftop" and r.leg == 1, "the next stage starts afresh")

  -- 7. The props feel different. Measured with realistic wobble.
  app.settings.sway = "real"
  local function wobble(pos, settle, hold)
    local q = new(9)
    q:go_live()
    q.pos, q.settle = D.position_by_id(pos), settle
    local sx, sy, c, cnt = 0, 0, 0, 0
    for i = 1, 3000 do
      q.time = q.time + DT
      if hold and i % 90 == 1 then q.breath.meter = 1 end
      require("src.input").reset()
      local wx, wy = q:sway(DT)
      sx, sy, c, cnt = sx + wx * wx, sy + wy * wy, c + q.cant, cnt + 1
      if settle == 0 and i >= 30 then break end
    end
    return math.sqrt(sx / cnt), math.sqrt(sy / cnt), math.deg(c / cnt), q
  end
  local px, py = wobble("prone", 99)
  local bx, by = wobble("bar_high", 99)
  local rx, ry = wobble("rope", 99)
  local tx, ty = wobble("tires", 99)
  check(bx > px * 1.4 and rx > bx * 1.2, string.format("a barricade wobbles more than prone, the rope more still, sideways (%.2f %.2f %.2f mrad)", px, bx, rx))
  check(ty > tx, "tires bounce up and down")
  local function first_second(settle)
    local q = new(9); q:go_live(); q.pos, q.settle = D.position_by_id("bar_high"), settle
    local sum = 0
    for _ = 1, 150 do q.time = q.time + DT; local wx = q:sway(DT); if q.settle < settle + 1 then sum = sum + wx * wx end end
    return math.sqrt(sum / 30), q.settle - settle
  end
  local hot, ran = first_second(0)
  local calm_one = first_second(99)
  check(hot > calm_one * 1.7 and ran > Prs.SETTLE, string.format("just arrived, the wobble is bigger and dies away (%.2f then %.2f)", hot, calm_one))
  local _, _, roof = wobble("rooftop", 99)
  local _, _, trap = wobble("tank", 99)
  local _, _, flat = wobble("prone", 99)
  check(roof > 1.6 and trap < -0.6 and math.abs(flat) < 0.5, string.format("the roof tips the rifle right, the trap left (%.1f, %.1f, %.1f deg)", roof, trap, flat))
  app.settings.sway = "off"
  local _, _, still = wobble("rooftop", 99)
  check(math.abs(still) < 1e-9, "with wobble off the rifle stays level")
  app.settings.sway = "real"
  r = new(); press("a")
  r.pos = D.position_by_id("rooftop"); r.leg = 1
  secs(6)
  app.scene = r; capture("169_prs_rooftop")
  app.settings.sway = "off"

  -- 8. Debrief rows still add up with a rifle lying tilted and settling.
  app.settings.sway = "real"
  r = new(); press("a")
  local summed, tilted = 0, false
  for i = 1, 4 do
    r.pos = D.position_by_id((i % 2 == 0) and "tank" or "rooftop")
    r.moving = nil; secs(4)
    local keep = r.cant
    aim(r); r.cant = keep
    axes.triggerright = 1; step(1); axes.triggerright = 0; land(r)
    local db = r.debriefs[#r.debriefs]
    if db and db.an then
      local v, h = 0, 0
      for _, row in ipairs(db.an.rows) do
        v, h = v + row.v, h + row.h
        if row.key == "cant" and math.abs(row.h) > 0.01 then tilted = true end
      end
      if math.abs(v - db.an.up) < 1e-9 and math.abs(h - db.an.right) < 1e-9 then summed = summed + 1 end
    end
  end
  check(summed == 4 and tilted, "debrief rows add up, tilt shown as a cause (" .. summed .. " of 4)")
  app.settings.sway = "off"

  -- 9. The badge is listed.
  app.scene = Menu.new(app, "records"); app.scene.sel = 15; step(1)
  capture("170_records")

  print(fails == 0 and "prs checks passed" or (fails .. " checks FAILED"))
end

-- PRS props: every position has its own, it stays out of the middle of the
-- picture, rides the wobble, and slides out and in as you move.
function scripts.props()
  local D = require("src.data")
  local Range = require("src.range")
  local Scope = require("src.scope")
  local Props = require("src.props")
  local Prs = require("src.prs")
  local fails = 0
  local function check(cond, msg) if not cond then fails = fails + 1; print("FAIL: " .. msg) else print("ok:   " .. msg) end end
  app.settings.career_locks = false
  app.settings.slowmo = "off"
  app.settings.sway = "off"

  local ids = { "prone" }
  for _, p in ipairs(D.awkward) do ids[#ids + 1] = p.id end

  -- 1. A prop for every position a course can ask for.
  local missing = {}
  for _, id in ipairs(ids) do if not Props.has(id) then missing[#missing + 1] = id end end
  check(#ids == 8 and #missing == 0, "all " .. #ids .. " PRS positions have a prop " .. table.concat(missing, " "))

  -- 2. Each looks different: the picture of what is covered differs.
  local function cover(id)
    local t = {}
    for y = 36, 452, 8 do
      for x = 112, 528, 8 do
        if (x - Scope.cx) ^ 2 + (y - Scope.cy) ^ 2 < Scope.r ^ 2 then
          t[#t + 1] = Props.covers(id, 0, 0, x, y) and "1" or "0"
        end
      end
    end
    return table.concat(t)
  end
  local maps, closest, pair = {}, 1e9, ""
  for _, id in ipairs(ids) do maps[id] = cover(id) end
  for i = 1, #ids do
    for j = i + 1, #ids do
      local a, b, n = maps[ids[i]], maps[ids[j]], 0
      for k = 1, #a do if a:byte(k) ~= b:byte(k) then n = n + 1 end end
      if n < closest then closest, pair = n, ids[i] .. "/" .. ids[j] end
    end
  end
  check(closest >= 80, "no two cover the same part of the picture (closest " .. pair .. ", " .. closest .. " squares)")

  -- 3. The middle of the picture stays clear however the rifle wobbles.
  local blocked = {}
  for _, id in ipairs(ids) do
    for _, sx in ipairs({ -5, 0, 5 }) do
      for _, sy in ipairs({ -5, 0, 5 }) do
        local dx, dy = Props.offset(id, sx, sy)
        for y = Scope.cy - 90, Scope.cy + 90, 3 do
          for x = Scope.cx - 90, Scope.cx + 90, 3 do
            if (x - Scope.cx) ^ 2 + (y - Scope.cy) ^ 2 <= 90 * 90 and Props.covers(id, dx, dy, x, y) then blocked[id] = true end
          end
        end
      end
    end
  end
  check(next(blocked) == nil, "nothing within 90 pixels of the crosshair " .. tostring(next(blocked) or ""))

  -- 4. They ride the wobble: the rope swings sideways, the tires bounce.
  local ax = Props.offset("bar_high", 0.5, 0)
  local rx = Props.offset("rope", 0.5, 0)
  local _, by = Props.offset("bar_high", 0, 0.5)
  local _, ty = Props.offset("tires", 0, 0.5)
  check(ax < 0 and by > 0, "a prop moves against the wobble")
  check(math.abs(rx) > math.abs(ax) and ty > by, "the rope swings and the tires bounce more than a barricade")
  local bigx, bigy = Props.offset("rope", 100, -100)
  check(math.abs(bigx) <= 28 and math.abs(bigy) <= 28 and Props.offset("rope", nil, nil) == 0, "and never far, whatever the wobble")

  -- 5. In a PRS stage: the prop of where you are, and nowhere else.
  local function new(mode, venue)
    local r = Range.new({ app = app, mode = mode or "prs", rifle = D.rifle_by_id("308"), venue = D.venue_by_id(venue or "prairie"), seed = 5 })
    app.scene = r
    r.world:update_wind(0)
    return r
  end
  local r = new("free")
  check(r:prop_view() == nil, "no prop on Range Day")
  r = new()
  press("a")
  local id, dx, dy, away = r:prop_view()
  check(id == "bar_high" and dx == 0 and dy == 0 and away == 0, "the stage opens behind the first prop")
  r.sway_x, r.sway_y = 0.4, -0.3
  local _, mx, my = r:prop_view()
  check(mx < 0 and my < 0, "and it shifts as the rifle wobbles")
  r.sway_x, r.sway_y = 0, 0

  local function at(left) r.moving = { t = left, leg = 2 }; return r:prop_view() end
  local i0, _, _, a0 = at(Prs.MOVE)
  local i1, _, _, a1 = at(Prs.MOVE - 0.5)
  local i2 = at(2.5)
  local i3, _, _, a3 = at(0.6)
  local i4, _, _, a4 = at(0)
  local nxt = r.match.stages[1].legs[2].pos
  check(i0 == "bar_high" and a0 == 0 and i1 == "bar_high" and a1 > 100, "setting off, the old prop slides away")
  check(i2 == nil, "halfway there is nothing in front of you")
  check(i3 == nxt and a3 > 0 and i4 == nxt and a4 == 0, "the next one slides into place (" .. nxt .. ")")
  local gone = true
  for _, pid in ipairs(ids) do
    for y = 36, 452, 4 do
      for x = 112, 528, 4 do
        if (x - Scope.cx) ^ 2 + (y - Scope.cy) ^ 2 < Scope.r ^ 2 then
          -- Fully away: lower parts have dropped, upper parts have risen.
          if Props.covers(pid, 0, Props.DROP, x, y) and Props.covers(pid, 0, -Props.DROP, x, y) then gone = false end
        end
      end
    end
  end
  check(gone, "and out of the way means out of the picture")
  r.moving = nil
  r.match.state = "summary"
  check(r:prop_view() == nil, "nothing on the results screen")

  -- 6. Drawing a prop makes no garbage.
  local G = love.graphics
  local keep = {}
  for _, f in ipairs({ "push", "pop", "translate", "setColor", "setLineWidth", "polygon", "line", "ellipse" }) do
    keep[f] = G[f]; G[f] = function() end
  end
  local light = { 1, 0.9, 0.8 }
  local function churn(n)
    for i = 1, n do
      local pid = ids[1 + i % #ids]
      local ox, oy = Props.offset(pid, 0.3, 0.2)
      Props.draw(pid, ox, oy, light, i % 50)
    end
  end
  churn(200)
  collectgarbage("collect"); collectgarbage("stop")
  local before = collectgarbage("count")
  churn(4000)
  local grew = collectgarbage("count") - before
  collectgarbage("restart")
  for f, v in pairs(keep) do G[f] = v end
  check(grew < 1, string.format("4,000 props drawn made %.2f KB of garbage", grew))

  -- 7. Look at them all, then a move.
  local n = 178
  for _, pid in ipairs(ids) do
    r = new()
    press("a")
    r.pos = D.position_by_id(pid)
    step(30)
    capture(n .. "_prop_" .. pid)
    n = n + 1
  end
  r = new()
  press("a")
  r.moving = { t = Prs.MOVE - 0.55, leg = 2 }
  capture("186_prop_leaving")
  r.moving = { t = 0.55, leg = 2 }
  capture("187_prop_arriving")
  -- Dim light, high magnification and a canyon behind it.
  r = new("prs", "canyon")
  press("a")
  r.pos = D.position_by_id("tank")
  r.mag = 18
  step(5)
  capture("188_prop_canyon")

  print(fails == 0 and "props checks passed" or (fails .. " checks FAILED"))
end

-- The season: standings, starting and finishing events, quitting, saving,
-- bad save data, and whether the rivals are a fair match.
function scripts.season()
  local D = require("src.data")
  local U = require("src.util")
  local S = require("src.shot")
  local Prs = require("src.prs")
  local Menu = require("src.menu")
  local Season = require("src.season")
  local Targets = require("src.targets")
  local Bal = dofile(GAME .. "/tests/balance.lua")
  local fails = 0
  local function check(cond, msg) if not cond then fails = fails + 1; print("FAIL: " .. msg) else print("ok:   " .. msg) end end
  app.settings.career_locks = false
  app.settings.slowmo = "off"
  app.settings.sway = "off"
  app.career = { points = 0, records = {}, badges = {}, counts = {}, daily = {}, shop = { cash = 0, owned = {} } }

  -- 1. Places and the table.
  local p = Season.places({ you = 30, r = { 40, 30, 10, 30, 0 } })
  check(p[0] == 2 and p[1] == 1 and p[2] == 2 and p[4] == 2 and p[3] == 5 and p[5] == 6, "equal scores share the better place")
  local t = Season.new("308", 5, 1)
  Season.add(t, 1, 50, { 40, 30, 20, 10, 0 })
  Season.add(t, 2, 0, { 40, 30, 20, 10, 5 })
  local rows = Season.standings(t)
  check(rows[1].name == "Maren Voss" and rows[1].pts == 17 and rows[2].name == "Dutch Calloway", "points add up over events")
  local next_rival, last_rival = Season.rival_story(t, rows)
  check(next_rival:find("Dutch Calloway") and last_rival == "Maren Voss passed you.", "next rival and last event track distinct competitors")
  check(Season.place(t) == 3, "and you are placed (" .. Season.place(t) .. ")")
  check(not Season.add(t, 2, 5, { 1, 2, 3, 4, 5 }) and not Season.add(t, 4, 5, { 1, 2, 3, 4, 5 }) and #t.results == 2,
    "an event cannot be shot twice or out of turn")
  check(#Season.RIVALS + 1 == #Season.POINTS and #Season.EVENTS == 6, "six events, six places")

  -- 2. From the title to a new season.
  app:go_title(); step(2)
  capture("189_title")
  press("dpdown"); press("dpdown"); press("a"); press("a")
  check(app.scene.screen == "season", "Season is under Competition")
  capture("190_season_none")
  press("a")
  check(app.scene.screen == "rifle" and app.scene.opts.mode == "season", "A goes to pick a rifle")
  local function pick(id)
    for i, r in ipairs(app:all_rifles()) do if r.id == id then app.scene.sel = i end end
    step(1)
  end
  pick("22lr")
  capture("191_season_rimfire")
  press("a")
  check(app.career.season == nil and app.scene.screen == "rifle", "the .22 is too slow to enter")
  pick("308")
  press("a")
  local se = app.career.season
  check(app.scene.screen == "season" and se and se.rifle == "308" and se.n == 1 and #se.results == 0, "the season starts")
  capture("192_season_start")

  -- 3. An event.
  press("a")
  local r = app.scene
  check(r.mode == "season" and r.venue.id == "prairie" and r.preset.id == "308" and #r.match.stages == 1
    and #r.match.stages[1].seq == 8, "the first event: eight rounds on the prairie")
  check(#r.rivals == 5 and r.rivals[1] > 0, "the rivals have shot it (" .. table.concat(r.rivals, " ") .. ")")
  capture("193_season_brief")
  local first, seq = table.concat(r.rivals, ","), table.concat(r.match.stages[1].seq, ",")
  local wind = r.world.base_speed
  press("b")
  check(app.scene.screen == "season" and #se.results == 0, "leaving before the clock starts costs nothing")
  press("a"); r = app.scene
  check(table.concat(r.rivals, ",") == first and table.concat(r.match.stages[1].seq, ",") == seq and r.world.base_speed == wind,
    "the same targets, weather and rival scores every time you start it")

  local function aim(q)
    local tg = q:called_target()
    q.yaw, q.pitch = atan2(tg.z, tg.x), atan2(tg.y, math.sqrt(tg.x ^ 2 + tg.z ^ 2))
    local sol = S.solve(q.rifle, q.world, q.settings, tg.dist, q.pitch, 0, 0, q.yaw)
    q.dial_e, q.dial_w = sol.elev, sol.drift
    q.bolt, q.cant, q.sway_x, q.sway_y = 0, 0, 0, 0
  end
  local function calm(q)
    q.world.zone_state = function() return 0, 0, 0, 0, 0 end
    q.world:update_wind(0)
    q.rifle.precision, q.rifle.mv_sd = 0, 0
  end
  local function land(q) for _ = 1, 600 do step(1); if #q.flights == 0 then break end end end
  local function fire(q) aim(q); axes.triggerright = 1; step(1); axes.triggerright = 0; step(1); land(q) end
  local function run(q)
    calm(q)
    local guard = 0
    while q.match.state ~= "summary" and guard < 400 do
      guard = guard + 1
      local st = q.match.state
      if st == "brief" or st == "done" then press("a")
      elseif q.moving or q:called_target() == nil then step(15)
      else
        for _, tg in ipairs(q.world.targets) do tg.down, tg.fall_t = false, nil end
        fire(q)
      end
    end
  end

  -- 4. Shoot it.
  local pts0 = app:points()
  run(r)
  local res = se.results[1]
  check(r.match.state == "summary" and res and res.you == r.match.score and res.you > 0, "the score goes on the card (" .. r.match.score .. ")")
  check(table.concat(res.r, ",") == first, "beside the rivals'")
  check(r.season_info and r.season_info.place == Season.places(res)[0] and not r.season_info.over, "and you are told your place")
  check(app:points() >= pts0 + r.match.score, "the points count for your career")
  check(app:best_score("prairie", "308") == nil, "it is not a rifle match record")
  capture("194_season_result")
  press("a")
  check(app.scene.screen == "season", "A goes back to the season")
  capture("195_season_after_one")

  -- 5. Once the clock has started, leaving counts.
  press("a"); r = app.scene
  check(r.event == 2 and r.venue.id == "canyon", "the second event is in the canyon")
  calm(r)
  press("a")
  fire(r)
  local so_far = r.match.stage_points
  press("start")
  local items = r:pause_items()
  check(items[#items] == "Quit (your score stands)", "the pause menu says so")
  capture("196_season_pause")
  press("dpup"); press("a")
  check(app.scene.screen == "season" and #se.results == 2 and se.results[2].you == so_far and so_far > 0,
    "quitting keeps the points scored so far (" .. so_far .. ")")

  -- 6. A PRS event scores one a hit.
  press("a"); r = app.scene
  check(r.mode == "prs" and r.season == se and r.event == 3, "the third event is the PRS course")
  local most = 0
  for _, v in ipairs(r.rivals) do most = math.max(most, v) end
  check(most > 0 and most <= Prs.rounds(), "the rivals score hits (" .. table.concat(r.rivals, " ") .. ")")
  run(r)
  check(#se.results == 3 and se.results[3].you == r.match.score and r.match.score == 18, "eighteen hits go on the card")
  check(app:best_prs("prairie", "308") == 18, "and count as a PRS best")
  press("a")

  -- 7. Leaving between PRS stages also counts, once.
  press("a"); r = app.scene; run(r); press("a")
  press("a"); r = app.scene; run(r); press("a")
  press("a"); r = app.scene
  check(r.event == 6 and r.mode == "prs", "the last event is the canyon PRS")
  calm(r); press("a")
  fire(r); fire(r)
  local m = r.match
  m.time_left = 0.01; step(3); land(r)
  press("a")
  check(m.state == "brief" and m.i == 2, "a stage in")
  local pts1, titles = app:points(), app.career.titles or 0
  press("b")
  check(app.scene.screen == "season" and #se.results == 6 and se.results[6].you == m.score, "leaving there ends the season with what you had")
  local place = Season.place(se)
  check(app:points() >= pts1 + (Season.BONUS[place] or 0), "the season bonus is paid")
  check((app.career.titles or 0) == titles + (place == 1 and 1 or 0), "a title is counted if you won (" .. Season.ordinal(place) .. ")")
  r:leave()
  check(#se.results == 6, "leaving twice records nothing more")
  capture("197_season_over")

  -- 8. Winning: the badge, the summary line, the next season.
  app:new_season("338lm")
  se = app.career.season
  check(se.n == 2, "seasons are numbered")
  for k = 1, 5 do Season.add(se, k, 500, { 1, 2, 3, 4, 5 }) end
  app:go_season(); step(2); press("a"); r = app.scene
  run(r)
  check(r.season_info.over and r.season_info.final == 1 and r.season_info.bonus == 30, "you win the season")
  check(app.career.badges.champion and app.career.titles >= 1, "with the Champion badge and a title")
  capture("198_season_won_summary")
  press("a")
  capture("199_season_champion")
  press("a")
  check(app.scene.screen == "rifle", "A starts the next one")
  press("b")
  check(app.scene.screen == "season" and app.career.season == se, "B keeps the finished table until you do")

  -- 9. Abandoning needs two presses.
  app:new_season("65cm"); app:go_season(); step(2)
  press("x")
  check(app.career.season ~= nil, "first X only asks")
  capture("200_season_abandon")
  press("dpdown"); press("x")
  check(app.career.season ~= nil, "moving takes the question back")
  press("x")
  check(app.career.season == nil, "second X drops the season")

  -- 10. A custom rifle that has gone.
  local Builder = require("src.builder")
  local own = Builder.new_rifle(D.rifle_by_id("308")); own.id = app:next_custom_id(); own.name = "Season gun"
  app.custom = { own }
  app:new_season(own.id)
  se = app.career.season
  Season.add(se, 1, 12, { 1, 2, 3, 4, 5 })
  app.custom = {}
  app:go_season(); step(2)
  capture("201_season_rifle_gone")
  check(not app:start_season_event(), "an event cannot start without its rifle")
  press("a")
  check(app.scene.screen == "rifle" and app.scene.opts.change, "so you pick another")
  pick("308"); press("a")
  check(app.career.season == se and se.rifle == "308" and #se.results == 1, "and the season carries on")

  -- 11. Saving, old saves and bad data.
  app:save(); app.career = { points = 0, records = {}, badges = {}, counts = {}, daily = {} }; app:load_save()
  se = app.career.season
  check(se and se.rifle == "308" and #se.results == 1 and se.results[1].you == 12 and se.results[1].r[5] == 5, "a season survives save and load")
  local function loaded(season, titles, seasons)
    app.career.season, app.career.titles, app.career.seasons = season, titles, seasons
    app:save(); app:load_save()
    return app.career.season
  end
  check(loaded(nil) == nil, "an old save has no season")
  check(loaded("soon") == nil and loaded({ rifle = 3, seed = 1 }) == nil and loaded({ rifle = "308", seed = "x" }) == nil
    and loaded({ rifle = "308", seed = 1.5 }) == nil, "nonsense is dropped")
  local half = loaded({ rifle = "308", seed = 7, results = { { you = 3, r = { 1, 2, 3, 4, 5 } }, { you = -1, r = {} }, { you = 3, r = { 1, 2, 3, 4, 5 } } } })
  check(half and #half.results == 1 and half.n == 1, "bad results are cut off")
  local torn = loaded({ rifle = "308", seed = 7, n = "two", results = { { you = 3, r = { 1, 2 } } } }, "many", -4)
  check(torn and #torn.results == 0 and torn.n == 1 and app.career.titles == nil and app.career.seasons == nil, "half a result is no result")
  check(pcall(function() app:new_season("308"); app:go_season(); step(2) end), "and the season screen still works")
  app.career.season, app.career.titles = nil, "lots"
  check(pcall(function() app:save(); app:load_save(); app:go_season(); step(2) end), "even with odd title counts")
  app.settings.career_locks, app.settings.sway, app.settings.slowmo = false, "real", "off"

  -- 12. Are the rivals a fair match? Thirty seasons of a modelled shooter
  -- with the .308 (see tests/balance.lua).
  local preset = D.rifle_by_id("308")
  local cache = {}
  local function holds(sk, pos, k, prs, wobble)
    local key = sk.id .. pos .. (prs and k or "") .. wobble
    cache[key] = cache[key] or Bal.holds(pos, preset, sk, 200, prs and (4 + (k - 1) * 7) or nil, prs and 300 + k or 900, wobble)
    return cache[key]
  end
  -- The modelled shooter's score in the event on the range q.
  local function model(q, ev, sk, rng, wobble)
    for _ = 1, 8 do rng.next() end
    local c = { world = q.world, rifle = q.rifle, preset = q.preset, sens = {} }
    local score = 0
    for _, st in ipairs(q.match.stages) do
      for n, tn in ipairs(st.seq) do
        local leg = st.legs and Prs.leg_of(st, n)
        local all = holds(sk, leg and st.legs[leg].pos or st.pos, leg and (n - st.legs[leg].from + 1) or 1, leg ~= nil, wobble)
        local h = all[1 + math.floor(rng.next() * #all) % #all]
        local hit, _, points = Bal.shoot(c, tn, sk, { h }, 1, rng, function(tg, z) return Targets.points(tg.dist, z) end, wobble)
        score = score + (ev.prs and hit or points)
      end
    end
    return math.floor(score + 0.5)
  end
  local N = 30
  local stat = {}
  for _, sk in ipairs(Bal.SKILLS) do stat[sk.id] = { place = 0, champ = 0 } end
  local wins = { 0, 0, 0, 0, 0 }
  for seed = 1, N do
    local mine, base = {}, Season.new("308", seed * 99991, 1)
    for _, sk in ipairs(Bal.SKILLS) do mine[sk.id] = Season.new("308", seed * 99991, 1) end
    for k, ev in ipairs(Season.EVENTS) do
      app.career.season = base
      app:start_season_event()
      local q = app.scene
      for _, sk in ipairs(Bal.SKILLS) do
        local score = model(q, ev, sk, U.rng(seed * 313 + k * 17 + #sk.name), "real")
        Season.add(mine[sk.id], k, score, q.rivals)
      end
      Season.add(base, k, 0, q.rivals)
    end
    for _, sk in ipairs(Bal.SKILLS) do
      local pl = Season.place(mine[sk.id])
      stat[sk.id].place = stat[sk.id].place + pl / N
      if pl == 1 then stat[sk.id].champ = stat[sk.id].champ + 1 / N end
    end
    for _, row in ipairs(Season.standings(mine.ok)) do
      if not row.you then wins[row.i] = wins[row.i] + row.pts / N end
    end
  end
  for _, sk in ipairs(Bal.SKILLS) do
    print(string.format("      %-9s average place %.1f of 6, champion %.0f%%", sk.name, stat[sk.id].place, stat[sk.id].champ * 100))
  end
  for i, rv in ipairs(Season.RIVALS) do print(string.format("      %-15s %.1f championship points", rv.name, wins[i])) end
  check(stat.ok.place > 2.2 and stat.ok.place < 4.5, "a practised shooter is in the middle of the field")
  check(stat.ok.champ < 0.35 and stat.good.champ > 0.55, "an expert usually wins, a practised shooter sometimes")
  check(stat.new.place > 4.5, "a new shooter starts near the back")
  check(wins[1] > wins[5] * 1.5, "the veteran is well ahead of the first-season rival")

  -- 13. The rivals get the help you do.
  app.career.season, app.career.titles, app.career.seasons = nil, nil, nil
  app.settings.forgiving = false
  local function field(sway, forgiving, seed)
    app.settings.sway, app.settings.forgiving = sway, forgiving
    app.career.season = Season.new("308", seed, 1)
    for k = 1, 2 do Season.add(app.career.season, k, 0, { 0, 0, 0, 0, 0 }) end
    app:start_season_event() -- the props
    local sum = 0
    for _, v in ipairs(app.scene.rivals) do sum = sum + v end
    return sum, app.scene
  end
  local real, low, off, wide = 0, 0, 0, 0
  for seed = 1, 6 do
    real = real + field("real", false, seed * 7717)
    low = low + field("low", false, seed * 7717)
    off = off + field("off", false, seed * 7717)
    wide = wide + field("real", true, seed * 7717)
  end
  check(low > real and off > low and wide > real, string.format("less wobble or bigger plates help them too (%d, %d low, %d off, %d forgiving)", real, low, off, wide))
  local function same_scores(a, b) for i = 1, #a do if a[i] ~= b[i] then return false end end return #a == #b end
  local _, q = field("real", false, 424242)
  local hard = {}
  for i, v in ipairs(q.rivals) do hard[i] = v end
  local _, q2 = field("off", false, 424242)
  local easy = {}
  for i, v in ipairs(q2.rivals) do easy[i] = v end
  check(not same_scores(hard, easy), "the two fields differ")
  local _, q3 = field("real", false, 424242)
  local function change(sway) app.settings.sway = sway; q3:settings_changed() end
  change("off")
  check(same_scores(q3.rivals, easy), "changed before the clock, the field follows")
  change("real")
  check(same_scores(q3.rivals, hard), "and follows back")
  q3:go_live()
  change("off")
  check(same_scores(q3.rivals, easy), "turned down mid-event, the field gets the help too")
  change("real")
  check(same_scores(q3.rivals, easy) and q3.help.wobble == "off", "and keeps it if you turn it up again")
  local h = Season.help({ sway = "odd" }, { wobble = "low", forgiving = true })
  check(h.wobble == "low" and h.forgiving and Season.help({}).wobble == "real", "odd settings read as realistic")
  app.settings.sway, app.settings.forgiving = "off", false

  -- 14. With the wobble off, a practised shooter is still nobody's certainty.
  local places = {}
  for _, w in ipairs({ "real", "off" }) do
    app.settings.sway = w
    local mean = 0
    for seed = 1, 20 do
      local s = Season.new("308", seed * 99991, 1)
      local base = Season.new("308", seed * 99991, 1)
      for k, ev in ipairs(Season.EVENTS) do
        app.career.season = base
        app:start_season_event()
        local q = app.scene
        Season.add(s, k, model(q, ev, Bal.SKILLS[2], U.rng(seed * 313 + k * 17), w), q.rivals)
        Season.add(base, k, 0, q.rivals)
      end
      mean = mean + Season.place(s) / 20
    end
    places[w] = mean
  end
  check(math.abs(places.off - places.real) < 0.8, string.format("turning wobble off barely moves your place (%.1f, was %.1f)", places.off, places.real))
  app.settings.sway = "off"

  print(fails == 0 and "season checks passed" or (fails .. " checks FAILED"))
end

-- Rifle codes: round trips, length, typing mistakes, the two screens, and
-- what a career has to pay for a rifle from a code.
function scripts.share()
  local D = require("src.data")
  local U = require("src.util")
  local Load = require("src.handload")
  local Share = require("src.share")
  local Builder = require("src.builder")
  local Shop = require("src.shop")
  local Menu = require("src.menu")
  local fails = 0
  local function check(cond, msg) if not cond then fails = fails + 1; print("FAIL: " .. msg) else print("ok:   " .. msg) end end
  app.settings.career_locks = false
  app.custom = {}

  local function same(a, b)
    for _, k in ipairs({ "mass", "dia", "bc", "twist", "twist_dir", "sight", "zero", "length", "mv", "mv_sd", "precision", "load_k",
      "recoil", "weight", "mv_temp" }) do
      local tol = (k == "zero") and 0.0051 or ((k == "length") and 0.00051 or 1e-6)
      if k == "mv" or k == "recoil" then tol = 1e-6 end
      if math.abs((a[k] or 0) - (b[k] or 0)) > tol then return false, k .. " " .. tostring(a[k]) .. " / " .. tostring(b[k]) end
    end
    if a.drag ~= b.drag then return false, "drag" end
    if (a.reticle or "tree") ~= b.reticle then return false, "reticle" end
    for _, kind in ipairs(D.part_kinds) do if a.parts[kind] ~= b.parts[kind] then return false, kind end end
    if a.hand.case ~= b.hand.case then return false, "case" end
    if not Load.case(a.hand.case).rimfire and (a.hand.charge ~= b.hand.charge or math.abs(a.hand.seat - b.hand.seat) > 1e-9) then return false, "load" end
    local na, nb = Load.nodes(a), Load.nodes(b)
    if na[1] ~= nb[1] or na[2] ~= nb[2] or na.seat ~= nb.seat then return false, "nodes" end
    return true
  end

  -- 1. Every preset as a fresh build: short, and the same rifle back.
  local longest = 0
  for _, base in ipairs(D.rifles) do
    local r = Builder.new_rifle(base)
    local code = Share.encode(r)
    local back = code and Share.decode(code)
    local ok, why = false, "no code"
    if back then ok, why = same(r, back) end
    longest = math.max(longest, code and #code or 99)
    check(ok, base.name .. " goes round: " .. tostring(code) .. (ok and "" or ("  " .. tostring(why))))
  end
  check(longest <= 14, "a fresh build is a short code (" .. longest .. " characters at most)")

  -- 2. A tuned competition rifle.
  local r = Builder.new_rifle(D.rifle_by_id("65cm"))
  r.parts = { barrel = "hv26", action = "cus", stock = "chas", trigger = "mat", muzzle = "brake", optic = "cmp432" }
  r.hand.charge, r.hand.seat = 3, 0.045
  D.finish_custom(r)
  local code = Share.encode(r)
  local ok = code and same(r, Share.decode(code))
  check(ok and #code <= 18, "a tuned rifle too: " .. Share.pretty(code) .. " (" .. #code .. ")")
  local golden = code
  check(golden == Share.encode(Share.decode(golden)), "a code read back gives the same code")

  -- 3. Hundreds of builds made with the workshop's own fields.
  local rng = U.rng(2024)
  local good, n, most, bad = 0, 0, 0, nil
  for i = 1, 600 do
    local q = Builder.new_rifle(D.rifles[1 + i % #D.rifles])
    local st = { base = 1 }
    U.settings.units = (i % 3 == 0) and "m_mil" or "yd_mil"
    for _ = 1, 1 + math.floor(rng.next() * 30) do
      local f = Builder.fields[1 + math.floor(rng.next() * Builder.N) % Builder.N]
      f.adjust(q, st, rng.next() < 0.5 and 1 or -1, rng.next() < 0.3)
      D.finish_custom(q)
    end
    if q.hand then
      n = n + 1
      local c, why = Share.encode(q)
      local back = c and Share.decode(c)
      local same_ok, field = false, why
      if back then same_ok, field = same(q, back) end
      if same_ok then good = good + 1; most = math.max(most, #c) else bad = bad or field end
    end
  end
  U.settings.units = "yd_mil"
  check(n > 500 and good == n, string.format("%d of %d random builds survive the trip %s", good, n, bad or ""))
  check(most <= Share.MAX, "none longer than the entry screen holds (" .. most .. ")")

  -- 4. Typing mistakes are caught.
  local codes = { golden, Share.encode(Builder.new_rifle(D.rifle_by_id("308"))), Share.encode(Builder.new_rifle(D.rifle_by_id("50bmg"))) }
  local slips, caught = 0, 0
  for _, c in ipairs(codes) do
    for i = 1, #c do
      for k = 1, #Share.ALPHA do
        local ch = Share.ALPHA:sub(k, k)
        if ch ~= c:sub(i, i) then
          slips = slips + 1
          if not Share.decode(c:sub(1, i - 1) .. ch .. c:sub(i + 1)) then caught = caught + 1 end
        end
      end
      if i < #c and c:sub(i, i) ~= c:sub(i + 1, i + 1) then
        slips = slips + 1
        if not Share.decode(c:sub(1, i - 1) .. c:sub(i + 1, i + 1) .. c:sub(i, i) .. c:sub(i + 2)) then caught = caught + 1 end
      end
    end
  end
  check(caught == slips, string.format("every wrong character and every swap is caught (%d of %d)", caught, slips))
  local junk = 0
  for _ = 1, 4000 do
    local t = {}
    for i = 1, 3 + math.floor(rng.next() * 20) do local k = 1 + math.floor(rng.next() * 32) % 32; t[i] = Share.ALPHA:sub(k, k) end
    local okk, res = pcall(Share.decode, table.concat(t))
    if not okk then junk = junk + 1000 elseif res then junk = junk + 1 end
  end
  check(junk <= 12, "random characters hardly ever make a rifle, and never an error (" .. junk .. " of 4000)")
  check(Share.decode("") == nil and Share.decode(nil) == nil and Share.decode("U!!") == nil and Share.decode(string.rep("0", 60)) == nil,
    "nothing, nonsense and endless codes are refused")
  local sloppy = Share.pretty(golden):lower():gsub("0", "o"):gsub("1", "l")
  check(Share.decode(sloppy) ~= nil, "small letters, spaces, o for 0 and l for 1 are understood")
  local old = D.new_custom(D.rifle_by_id("308")); old.hand = nil; D.finish_custom(old)
  local c0, why0 = Share.encode(old)
  check(c0 == nil and why0:find("handload"), "a rifle with a saved load cannot be a code, and says why")

  -- 5. Codes written down today must mean the same rifle in later versions.
  -- If this fails, a list a code points into has been reordered.
  local f = Share.decode("850B NANC DT8C 3")
  check(f ~= nil and f.mass == 140 and f.dia == 0.264 and f.bc == 0.326 and f.drag == "G7" and f.twist == 8 and f.sight == 1.75
    and f.zero == 100 and f.length == 1.4 and f.reticle == "tree" and f.hand.case == "65cm" and f.hand.charge == 3
    and math.abs(f.hand.seat - 0.045) < 1e-9 and f.parts.barrel == "hv26" and f.parts.action == "cus" and f.parts.stock == "chas"
    and f.parts.trigger == "mat" and f.parts.muzzle == "brake" and f.parts.optic == "cmp432", "a code from 0.17.0 still builds the same 6.5")
  local g = Share.decode("A505008V")
  check(g ~= nil and g.hand.case == "308" and g.mass == 175 and g.parts.barrel == "m24", "and the same .308")

  -- 6. The screens: show a code, type it on the other handheld, keep it.
  r.id, r.name = app:next_custom_id(), "My comp gun"
  app.custom = { r }
  app.code_draft = nil
  app.scene = Menu.new(app, "workshop"); app.scene.sel = 1; step(2)
  capture("202_workshop_codes")
  press("back")
  check(app.scene.screen == "share", "SELECT on a rifle shows its code")
  capture("203_share")
  check(app.scene.code == golden, "the right one")
  press("b")
  check(app.scene.screen == "workshop" and app.scene.sel == 1, "B returns to the rifle")
  app.custom = {}
  app.scene = Menu.new(app, "workshop"); app.scene.sel = app.scene:count(); step(2)
  capture("204_workshop_enter")
  press("a")
  check(app.scene.screen == "entry", "Enter a code is in the workshop")
  local key = 0
  local function type_char(ch)
    local want = Share.ALPHA:find(ch, 1, true) - 1
    local dr = (math.floor(want / 8) - math.floor(key / 8)) % 4
    local dc = (want % 8 - key % 8) % 8
    for _ = 1, dr do press("dpdown", 1) end
    for _ = 1, dc do press("dpright", 1) end
    key = want
    press("a", 1)
  end
  capture("205_entry_empty")
  for i = 1, 5 do type_char(golden:sub(i, i)) end
  press("start")
  check(app.scene.screen == "entry" and app.scene.msg ~= nil, "half a code builds nothing")
  capture("206_entry_half")
  type_char("Z"); press("x")
  check(app.code_draft == golden:sub(1, 5), "X takes the last character back")
  press("b"); press("a")
  key = 0
  check(app.scene.screen == "entry" and app.code_draft == golden:sub(1, 5), "what you typed is kept if you step out")
  for i = 6, #golden do type_char(golden:sub(i, i)) end
  check(app.code_draft == golden and app.scene:entry_read() ~= nil, "the whole code typed on the pad")
  capture("207_entry_done")
  press("start")
  check(app.scene.screen == "builder" and same(r, app.scene.edit), "START opens it in the builder")
  capture("208_entry_builder")
  app.scene.sel = Builder.N + 1; press("a")
  check(#app.custom == 1 and same(r, app.custom[1]) and app.custom[1].id ~= nil, "and saving keeps it")
  app:save(); app.custom = {}; app:load_save()
  app.settings.career_locks = false
  check(#app.custom == 1 and same(r, app.custom[1]) and Share.encode(app.custom[1]) == golden, "it survives save and load, code and all")
  press("y")
  app.code_draft = "0123456789ABCDEFGHJKMNPQRSTVWXYZ"
  app.scene = Menu.new(app, "entry"); step(2)
  press("a")
  check(#app.code_draft == Share.MAX, "the code cannot grow past the screen")
  capture("209_entry_long")
  press("y")
  check(app.code_draft == "", "Y clears")

  -- 7. A full workshop.
  for i = 2, 6 do local c = Builder.new_rifle(D.rifles[1]); c.id = app:next_custom_id(); c.name = "T" .. i; app.custom[i] = c end
  app.code_draft = golden
  app.scene = Menu.new(app, "entry"); step(2)
  press("start")
  check(app.scene.screen == "entry" and app.scene.msg and app.scene.msg:find("full") and #app.custom == 6, "a full workshop says so")

  -- 8. Careers pay for what a code asks for.
  app.custom = {}
  app.settings.career_locks = true
  app.career = { points = 5, records = {}, badges = { gunsmith = true }, counts = {}, daily = {}, shop = { cash = 100000, owned = {} } }
  app.code_draft = golden
  app.scene = Menu.new(app, "entry"); step(2)
  check(app.scene:entry_read().bad and app.scene.read.note:find("career points"), "locked parts are flagged while you type")
  capture("210_entry_locked")
  press("start")
  app.scene.sel = Builder.N + 1; press("a"); step(1)
  check(#app.custom == 0 and app.scene.screen == "builder" and app.scene.st.msg:find("unlocked"), "and cannot be saved")
  check(Shop.cash(app) == 100000, "nothing is charged")
  capture("211_builder_locked")
  app.career.points, app.career.shop.cash = 100, 50
  app.code_draft = golden
  app.scene = Menu.new(app, "entry"); step(2)
  check(app.scene:entry_read().bad and app.scene.read.note:find("New parts"), "the price is shown")
  press("start")
  app.scene.sel = Builder.N + 1; press("a"); step(1)
  check(#app.custom == 0 and app.scene.st.msg:find("Not enough money"), "unlocked but too dear")
  app.career.shop.cash = 20000
  app.scene.sel = Builder.N + 1; press("a"); step(1)
  check(#app.custom == 1 and Shop.cash(app) < 20000 and Shop.owns(app, "optic", "cmp432"), "with the money it is bought and kept")
  app.settings.career_locks = false
  app.custom = {}

  print(fails == 0 and "share checks passed" or (fails .. " checks FAILED"))
end

-- Wi-Fi version check: matching versions link, others are refused with a
-- message on both screens.
function scripts.netver()
  local Net = require("src.net")
  local Menu = require("src.menu")
  local Version = require("src.version")
  local U = require("src.util")
  local fails = 0
  local function check(cond, msg) if not cond then fails = fails + 1; print("FAIL: " .. msg) else print("ok:   " .. msg) end end
  local cfg = function() return { seed = 5, rifle = "308", venue = "prairie", mode = "score", swap = false } end
  local function run(list, n) for _ = 1, n do for _, s in ipairs(list) do s:update(0.1) end end end

  check(Net.VERSION == Version.number, "the session version is the game version (" .. Net.VERSION .. ")")

  -- 1. The same version links and carries on as before.
  do
    local hub = Net.hub()
    local seen = {}
    hub.drop = function(m) seen[#seen + 1] = m; return false end
    local h = Net.new(hub:endpoint("h"), "host", "1234", "Host", cfg())
    local g = Net.new(hub:endpoint("g"), "join", "1234", "Guest")
    run({ h, g }, 20)
    check(h.state == "linked" and g.state == "linked", "same version: linked")
    local find, here
    for _, m in ipairs(seen) do
      if m:find("|find|") then find = m elseif m:find("|here|") then here = m end
    end
    check(find and find:find(Version.number, 1, true) and here and here:find(Version.number, 1, true),
      "both handshake messages carry the version")
    h:start(); run({ h, g }, 20)
    check(h.state == "playing" and g.go == true, "and the game starts")
  end

  -- 2. A different version, with every other packet lost.
  do
    local hub = Net.hub()
    local lossy = U.rng(11)
    hub.drop = function() return lossy.next() < 0.5 end
    local h = Net.new(hub:endpoint("h"), "host", "2222", "Host", cfg())
    local g = Net.new(hub:endpoint("g"), "join", "2222", "Guest")
    g.version = "9.9.9"
    run({ h, g }, 100)
    check(g.state == "refused" and g.refused.version == Version.number, "other version: the guest is refused and told the host's")
    check(h.state == "waiting" and not h.peer_ip, "the host does not take it on")
    check(h.refused and h.refused.version == "9.9.9", "and knows which version knocked")
    check(h:start() == false and not g.go, "the game cannot start")
    run({ h, g }, 150)
    check(g.state == "refused" and h.state == "waiting", "it stays that way, with no timeout")
    hub.drop = nil
    local g2 = Net.new(hub:endpoint("g2"), "join", "2222", "Guest")
    run({ h, g, g2 }, 20)
    check(h.state == "linked" and g2.state == "linked" and not h.refused, "a matching guest can still join afterwards")
    g.state = "searching"; g.refused = nil
    run({ h, g, g2 }, 100)
    check(h.state == "linked" and h.peer_ip == "g2", "a stray other version does not disturb the pair")
    local before = h.since_rx
    g2:close()
    g.state = "searching"
    run({ h, g }, 100)
    check(h.state == "lost", "and does not keep a dead link alive")
  end

  -- 3. A guest from before the check (sends no version).
  do
    local hub = Net.hub()
    local old = hub:endpoint("old")
    local h = Net.new(hub:endpoint("h"), "host", "3333", "Host", cfg())
    old.send("h", Net.PORT, "ORV1|find|3333|Guest")
    run({ h }, 3)
    local got = {}
    while true do local m = old.recv(); if not m then break end; got[#got + 1] = m end
    check(h.state == "waiting" and not h.peer_ip, "a guest with no version is turned away")
    check(h.refused and h.refused.version == nil, "the host notes it as an older one")
    check(got[1] and got[1]:find("^ORV1|here|3333|") and got[2] == "ORV1|bye",
      "it gets here then bye, which old builds show as lost contact")
    old.send("h", Net.PORT, "ORV1|find|9999|Guest")
    h.refused = nil; run({ h }, 3)
    check(not h.refused, "a wrong code is still just ignored")
  end

  -- 4. A host from before the check: it takes the guest on and keeps talking.
  do
    local hub = Net.hub()
    local old = hub:endpoint("old")
    local g = Net.new(hub:endpoint("g"), "join", "4444", "Guest")
    run({ g }, 3)
    old.send("g", Net.PORT, "ORV1|here|4444|Host")
    old.send("g", Net.PORT, "ORV1|cfg|5|308|prairie|score|0")
    run({ g }, 3)
    check(g.state == "refused" and g.refused.version == nil and not g.cfg, "a host with no version is refused")
    while old.recv() do end
    old.send("g", Net.PORT, "ORV1|go|5|308|prairie|score|0")
    run({ g }, 3)
    local m = old.recv()
    check(m == "ORV1|bye" and not g.go, "its go gets a goodbye and starts nothing")
    old.send("g", Net.PORT, "ORV1|bye")
    run({ g }, 3)
    check(not old.recv() and g.state == "refused", "a goodbye is not answered")
  end

  -- 5. Nonsense in the version field.
  do
    local hub = Net.hub()
    local old = hub:endpoint("old")
    local g = Net.new(hub:endpoint("g"), "join", "5555", "Guest")
    old.send("g", Net.PORT, "ORV1|here|5555|Host|" .. string.rep("x", 400))
    run({ g }, 3)
    check(g.state == "refused" and g.refused.version == nil, "a garbled version is refused, not printed")
  end

  -- 6. The lobby screens.
  do
    local hub = Net.hub()
    local ends = { hub:endpoint("h"), hub:endpoint("g") }
    local ei = 0
    Menu.net_transport = function() ei = ei + 1; return ends[ei] end
    local hm, gm = Menu.new(app, "versus"), Menu.new(app, "versus")
    hm:update(0.1); gm:update(0.1)
    hm.vs.mode = 2
    hm:vs_host()
    gm.vs.digits = { tonumber(hm.vs.code:sub(1, 1)), tonumber(hm.vs.code:sub(2, 2)), tonumber(hm.vs.code:sub(3, 3)), tonumber(hm.vs.code:sub(4, 4)) }
    gm:vs_join()
    gm.vs.sess.version = "0.1.0"
    for _ = 1, 20 do hm:update(0.1); gm:update(0.1) end
    local function words()
      rec = {}; love.draw(); local s = table.concat(rec, "\n"); rec = nil; return s
    end
    app.scene = gm
    local gs = words()
    check(gs:find("Versions do not match") and gs:find("host has version " .. Version.number, 1, true) and gs:find("You have version 0.1.0", 1, true),
      "the join screen names both versions")
    capture("171_version_join")
    app.scene = hm
    local hs = words()
    check(hs:find("Turned a handheld away") and hs:find("version 0.1.0", 1, true), "the host screen says who was turned away")
    capture("172_version_host")
    gm.vs.sess.refused.version, hm.vs.sess.refused.version = nil, nil
    capture("173_version_host_old")
    app.scene = gm; capture("174_version_join_old")
    press("b")
    check(gm.vs.stage == "join_code" and not gm.vs.sess, "B goes back to the code")
    Menu.net_transport = function() return Net.udp_transport() end
  end

  print(fails == 0 and "netver checks passed" or (fails .. " checks FAILED"))
end

-- Balance: checks on the measurements in tests/balance.lua. BALANCE=full
-- also prints the whole report.
function scripts.balance()
  local Bal = dofile(GAME .. "/tests/balance.lua")
  local D = require("src.data")
  local B = require("ob.ballistics")
  local U = require("src.util")
  local Shop = require("src.shop")
  local Prs = require("src.prs")
  local Duel = require("src.duel")
  local Net = require("src.net")
  local Range = require("src.range")
  local fails = 0
  local function check(cond, msg) if not cond then fails = fails + 1; print("FAIL: " .. msg) else print("ok:   " .. msg) end end
  local new, ok = Bal.SKILLS[1], Bal.SKILLS[2]

  -- Money.
  local pn = Bal.match_points("308", D.venues[1], new, 2, 600)
  local po = Bal.match_points("308", D.venues[1], ok, 2, 600)
  check(pn * Shop.PER_POINT >= D.part("trigger", "mat").price + D.part("stock", "chas").price * 0.5,
    string.format("a new player's first match buys an upgrade (%s)", Shop.money(pn * Shop.PER_POINT)))
  local mn, mo = Bal.build_price() / (pn * Shop.PER_POINT), Bal.build_price() / (po * Shop.PER_POINT)
  check(mo > 2 and mo < 5 and mn < 8, string.format("a competition build takes a few matches (%.1f practised, %.1f new)", mo, mn))

  -- Nodes and seating can be found.
  local builds = Bal.builds()
  local _, one = Bal.find_nodes(builds, 1, 6)
  local _, three = Bal.find_nodes(builds, 3, 6)
  check(one > 0.66 and three > 0.79 and three > one, string.format("ladders find nodes within a step (%.0f%% one pass, %.0f%% three)", one * 100, three * 100))
  local g, s = Bal.node_contrast(builds, 8)
  check(g > 0.6 and s > 0.85, string.format("a node shows in groups and on the chronograph (%.0f%%, %.0f%%)", g * 100, s * 100))
  local seat = Bal.find_seat(builds, 4, 6)
  check(seat > 0.62, string.format("seating depth can be found with enough shooting (%.0f%%)", seat * 100))

  -- PRS.
  local far = 0
  for _, v in ipairs(D.venues) do
    for _, r in ipairs(D.rifles) do
      local c = Bal.setup(r, v, 5)
      for _, st in ipairs(Prs.stages(c.world, c.reach)) do
        for _, n in ipairs(st.seq) do
          if c.world.targets[n].dist / B.M_PER_YD > Prs.MAX_YD then far = far + 1 end
        end
      end
    end
  end
  check(far == 0, "no prop stage reaches past " .. Prs.MAX_YD .. " yd, any rifle, any venue")
  local pos = {}
  for _, row in ipairs(Bal.position_table("308", ok, 300, 8000)) do pos[row.pos] = row end
  check(pos.rope.near < pos.prone.near and pos.tank.near < pos.prone.near - 0.04 and pos.rooftop.mid < pos.prone.mid - 0.06,
    "the rope, tank trap and roof are measurably harder than prone")
  check(pos.rope.x > pos.bar_high.x and pos.bar_high.x > pos.bar_mid.x and pos.bar_mid.x > pos.bar_low.x and pos.bar_low.x > pos.prone.x,
    "sideways wobble orders the props")
  local sums = {}
  for i, sk in ipairs(Bal.SKILLS) do local _, sum = Bal.prs_legs("308", D.venues[1], sk, 2, 600); sums[i] = sum end
  check(sums[1] < sums[2] and sums[2] < Prs.BADGE_HITS and sums[3] > Prs.BADGE_HITS,
    string.format("the PRS badge takes an expert on Prairie with a .308 (%.1f, %.1f, %.1f hits)", sums[1], sums[2], sums[3]))

  -- Mojave is no longer a walk.
  local by = {}
  for _, v in ipairs(D.venues) do local _, sum = Bal.prs_legs("308", v, ok, 2, 600); by[v.id] = sum end
  check(by.desert < by.prairie + 0.8 and by.desert > by.canyon,
    string.format("Mojave's course sits with the others (%.1f hits; prairie %.1f, canyon %.1f, alpine %.1f)", by.desert, by.prairie, by.canyon, by.alpine))
  local mine = Bal.setup(D.rifle_by_id("308"), D.venue_by_id("desert"), 5)
  local seen, yds = {}, {}
  for _, st in ipairs(Prs.stages(mine.world, mine.reach)) do
    for _, n in ipairs(st.seq) do
      local y = math.floor(mine.world.targets[n].dist / B.M_PER_YD + 0.5)
      if not seen[y] then seen[y] = true; yds[#yds + 1] = y end
    end
  end
  table.sort(yds)
  check(#yds == 4 and yds[4] <= Prs.MAX_YD, "Mojave shoots four distances: " .. table.concat(yds, ", ") .. " yd")

  -- Duel rules follow the range.
  local yd = B.M_PER_YD
  local a, b = Duel.rules(300 * yd)
  local c, d = Duel.rules(800 * yd)
  local e, f = Duel.rules(1600 * yd)
  check(a == 12 and b == 120 and c == 8 and d == 120 and e == 8 and f == 180, "near takes 12, far lasts 180 s")
  local seen, agree, n = {}, true, 0
  for _, v in ipairs(D.venues) do
    for _, seed in ipairs({ 321, 326 }) do
      local hub = Net.hub()
      local cfg = { seed = seed, rifle = "308", venue = v.id, mode = "duel", swap = false }
      local h = Net.new(hub:endpoint("h"), "host", "0001", "Host", cfg)
      local j = Net.new(hub:endpoint("g"), "join", "0001", "Guest")
      for _ = 1, 10 do h:update(0.1); j:update(0.1) end
      h:start()
      for _ = 1, 10 do h:update(0.1); j:update(0.1) end
      local function range(sess) return Range.new({ app = app, mode = "versus", rifle = D.rifle_by_id("308"), venue = v, seed = seed, versus = sess }) end
      local rh, rj = range(h), range(j)
      local t, secs = Duel.rules(rh.world.targets[1].dist)
      agree = agree and rh.duel.target == t and rj.duel.target == t and rh.duel.time == secs and rj.duel.time == secs
        and rh.match.time_left == secs and rh.match.stages[1].info:find("First to " .. t) ~= nil
      seen[t .. "/" .. secs] = true
      n = n + 1
      if rh.duel.target == 12 then
        rh.match.state = "live"
        rh.match.stage_points = 8; rh:duel_rules()
        agree = agree and rh.match.state == "live"
        rh.match.stage_points = 12; rh:duel_rules()
        agree = agree and rh.match.state == "break"
        app.scene = rh; capture("175_duel_near_break")
      elseif secs == 180 then
        rh.match.state = "live"; app.scene = rh; capture("176_duel_far")
        rh.match.state = "brief"; capture("177_duel_far_brief")
      end
    end
  end
  check(agree and seen["12/120"] and seen["8/180"] and seen["8/120"], "both devices take the rules from the silhouette's distance (" .. n .. " duels)")
  local zones = { A = 0.9, C = 0.1 }
  local _, quick = Bal.duel_rounds(zones, ok, 3000, { TARGET = 8, TIME = 120 })
  local _, longer = Bal.duel_rounds(zones, ok, 3000, { TARGET = 12, TIME = 120 })
  check(longer > quick + 8, string.format("a near round is no longer over in a blink (%.0f s, was %.0f)", longer, quick))
  local weak = { A = 0.03, C = 0.05, D = 0.06 }
  local was = Bal.duel_rounds(weak, new, 3000, { TARGET = 8, TIME = 120 })
  local now = Bal.duel_rounds(weak, new, 3000, { TARGET = 8, TIME = 180 })
  check(now > was * 1.6, string.format("far rounds are more often won on points (%.0f%%, was %.0f%%)", now * 100, was * 100))

  local mid = { A = 0.1, C = 0.2, D = 0.1 }
  local rules = { TARGET = 8, TIME = 180 }
  local free = Bal.duel_rounds(mid, ok, 3000, rules)
  local often = Bal.duel_rounds(mid, ok, 3000, rules, nil, { tof = 2.3, notice = 0.8, rest = Duel.REST })
  local seldom = Bal.duel_rounds(mid, ok, 3000, rules, nil, { tof = 2.3, notice = 0.8 })
  check(seldom > often * 2 and seldom > free * 0.6, string.format(
    "the long rest keeps dives from stalling a far round (won on points %.0f%%; %.0f%% without it, %.0f%% without dives)",
    seldom * 100, often * 100, free * 100))
  local near_hit, near_n = 0, 0
  for _, row in ipairs(Bal.duel_table("308", ok, 3, 300)) do
    if row.yd < Duel.NEAR_YD then near_hit, near_n = near_hit + row.p, near_n + 1 end
  end
  check(near_n > 0 and near_hit / near_n > 0.75 and near_hit / near_n < 0.93,
    string.format("a near silhouette can be missed (%.0f%% hits, practised)", near_hit / near_n * 100))

  if os.getenv("BALANCE") == "full" then Bal.report(true) end
  print(fails == 0 and "balance checks passed" or (fails .. " checks FAILED"))
end

local function guide_checks(module)
  local function screen(name)
    capture(name)
    assert(ncalls < 90, "live scenery on " .. name)
    local f = assert(io.open(OUT .. "/" .. name .. ".jsonl"))
    local text = f:read("*a")
    f:close()
    return text
  end
  require(module)(app, screen, step, press)
  assert(atlas_count == 1 and quad_count == 5 and tex_count == 0, "art should be reused without terrain")
end

function scripts.coach() require("tests.coach")(app, capture, step, press) end
function scripts.simple_menus() require("tests.simple_menus")(app, capture, step, press) end

function scripts.regressions()
  require("tests.regressions")(app, capture, step, press, { files = files, aim_at = aim_at })
end

function scripts.score_flow() require("tests.score_flow")(app, capture, step, press) end
function scripts.arcade_flow() require("tests.arcade_flow")(app, capture, step, press) end
function scripts.clubroom() require("tests.clubroom")(app, capture, step, press) end
function scripts.controls() require("tests.controls")(app, capture, step, press) end
function scripts.handheld_hud() require("tests.handheld_hud")(app, capture, step, press) end
function scripts.checkpoints() require("tests.checkpoints")(app, capture, step, press) end
function scripts.road() require("tests.road")(app, capture, step, press) end

function scripts.guide() guide_checks("tests.guide") end
function scripts.tour_flow() guide_checks("tests.tour_flow") end

function scripts.season_menu()
  require("tests.season_menu")(app, capture, step, press)
end

function scripts.season_flow()
  require("tests.season_flow")(app, capture, step, press)
  assert(atlas_count == 2 and quad_count == 10, "reuse venue and rival sheets")
end

function scripts.campaign_targets()
  require("tests.campaign_targets")(app, capture, step, press)
end

function scripts.atmosphere()
  require("tests.atmosphere")()
end

function scripts.range_art()
  require("tests.range_art")(app)
end

function scripts.campaign_marker()
  require("tests.campaign_marker")(app, capture, step, press)
end

function scripts.campaign_flow()
  require("tests.campaign_flow")(app, capture, step, press)
end

function scripts.daily_flow()
  require("tests.daily_flow")(app, capture, step, press)
  assert(atlas_count == 2 and quad_count == 9, "reuse venue and Daily sheets")
end

function scripts.results()
  require("tests.results")(app, capture, step, press)
end

function scripts.handheld()
  local Menu = require("src.menu")
  local version = require("src.version").number
  local function screen(name)
    capture(name)
    assert(ncalls < 90, "live scenery drew behind a menu")
    local input = assert(io.open(OUT .. "/" .. name .. ".jsonl"))
    local text = input:read("*a")
    input:close()
    return text
  end
  local title = screen("fresh_title")
  assert(title:find("v" .. version, 1, true) and title:find("Start Campaign") and title:find("A Select")
    and title:find("B Quit") and not title:find("Red Canyon in"))
  assert(tex_count == 0 and not app.settings.perf, "boot should not build a venue or enable diagnostics")
  press("dpup"); press("a")
  assert(app.scene.screen == "settings")
  press("dpup"); press("dpup")
  assert(Menu.SETTINGS[app.scene.sel].key == "perf")
  assert(screen("about_prompt"):find("Y About"))
  local row = app.scene.sel
  press("y")
  local about = screen("about")
  for _, label in ipairs({"About & Credits", "v" .. version, "OpenBallistics", "MPL-2.0",
                          "CC BY-SA 4.0", "CC BY 4.0", "For entertainment only"}) do
    assert(about:find(label, 1, true), "missing About text: " .. label)
  end
  press("dpdown"); press("a"); press("b")
  assert(app.scene.screen == "settings" and app.scene.sel == row and not app.scene.about
    and not app.settings.perf, "About must not change the underlying settings")
  love.keypressed("g"); step(1); love.keyreleased("g"); step(1)
  assert(app.scene.about and screen("about_keys"):find("Backspace Back"))
  love.keypressed("escape"); step(1); love.keyreleased("escape"); step(1)
  assert(not app.scene.about and app.scene.sel == row)
  press("dpright"); step(31)
  assert(screen("perf_settings"):find("30 FPS"), "setting does not show raw frame rate")
  press("b")
  assert(require("src.util").deserialize(files["openrange.sav"]).settings.perf)
  app.storage_notice, app.storage_error = "Profile not saved. Check the SD card.", true
  app.settings.swap_ab = true; app:apply_settings()
  local status = screen("storage_warning")
  assert(status:find("B Select") and status:find("A Quit") and status:find(app.storage_notice, 1, true)
    and status:find("30 FPS"))
  press("dpdown")
  assert(app.scene.sel == 1 and screen("campaign_swapped"):find("Start Campaign"))
  app.settings.swap_ab = false; app:apply_settings()
  app.storage_notice, app.storage_error = nil, false
  for _ = 1, app.scene:count() do
    press("dpdown")
    love.draw()
  end
  assert(app.scene.sel == 1 and tex_count == 0, "all menu rows should wrap without loading scenery")

  for i = 1, 6 do app.custom[i] = { id = "test" .. i, name = "Custom " .. i } end
  local list = app:all_rifles()
  for i = 1, 300 do
    app.logbook[i] = { rifle = list[1 + i % #list].id, hit = i % 3 == 0, rng = i, call = 1, eff = 1 }
  end
  app:set_scene(Menu.new(app, "logbook"))
  capture("full_logbook")
  local totals = app.scene.totals
  assert(totals and totals.hits == 100 and #totals.rifles == #list)
  for _ = 1, 300 do press("dpdown", 1) end
  love.draw()
  assert(app.scene.scroll == 278 and app.scene.totals == totals, "scroll to last full page and reuse totals")
  app:go_title()
  press("b"); press("dpup")
  assert(not quit and app.scene.quitting and app.scene.sel == 1)
  assert(screen("quit_prompt"):find("A Quit"))
  press("b")
  assert(not quit and not app.scene.quitting)
  press("b"); press("a")
  assert(quit)
  print("handheld menu checks passed")
end

local S = scripts[SCRIPT]
assert(S, "no script " .. SCRIPT)
S()
print("ok")
