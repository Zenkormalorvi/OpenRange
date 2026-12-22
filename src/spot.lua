-- src/spot.lua: the spotter's side of a Wi-Fi spotter/shooter round.
--
-- The shooter's device sends each shot as the miss at the target in mils;
-- the spotter reads it off a mil grid, dials a correction and sends it. The
-- spotter also reads the wind (from a copy of the same weather) and can call
-- it. Both devices share the team score.
local B = require("ob.ballistics")
local U = require("src.util")
local D = require("src.data")
local W = require("src.world")
local I = require("src.input")
local A = require("src.audio")
local Fonts = require("src.fonts")
local Spotter = require("src.spotter")
local Mirage = require("src.mirage")

local G = love.graphics

local Spot = {}
Spot.__index = Spot

local PX_PER_MIL = 34

function Spot.new(app, sess, venue, rifle)
  local self = setmetatable({}, Spot)
  self.app, self.sess = app, sess
  self.venue, self.rifle = venue, rifle
  self.world = W.new(venue, sess.cfg.seed)
  self.world:session_front(sess.cfg.seed)
  self.mirage = Mirage.new()
  self.rng = U.rng(sess.cfg.seed + 5)
  self.tgt = nil               -- { n, dist, w, h, kind }
  self.shots = {}              -- newest last: { n, hit, up, right, tn, dist }
  self.dial = { up = 0, right = 0 }
  self.step = 0.1              -- mil per D-pad press
  self.wind = { mph = 0, shown = 0, t = 99 }
  self.errors = {}             -- how far each sent correction was from the ideal
  self.sent = 0
  self.msg, self.msg_t = nil, 0
  self.time = 0
  self.level = Spotter.level(app.career.spotter_n)
  self.final = false
  return self
end

function Spot:message(text, secs) self.msg, self.msg_t = text, secs or 3 end

-- The steady crosswind (m/s, + from the left) the bullet meets on its way to
-- the called target, weighted towards the start of the flight.
function Spot:crosswind(dist)
  local w = self.world
  local sum, wsum = 0, 0
  for i, zn in ipairs(w.zones) do
    local s0 = zn.start
    local s1 = w.zone_starts[i + 1] or math.huge
    if s0 < dist then
      local span = math.min(s1, dist) - s0
      local k = span * (1.2 - 0.5 * ((s0 + math.min(s1, dist)) / 2) / dist)
      sum = sum + k * zn.wz
      wsum = wsum + k
    end
  end
  return wsum > 0 and sum / wsum or 0
end

function Spot:handle_events()
  local s = self.sess
  while true do
    local ev = s:poll()
    if not ev then break end
    local a = ev.args
    if ev.kind == "tgt" then
      self.tgt = { n = tonumber(a[1]) or 0, dist = tonumber(a[2]) or 0, w = tonumber(a[3]) or 0.5, h = tonumber(a[4]) or 0.5, kind = a[5] }
      self.dial = { up = 0, right = 0 }
      self:message("Next target: T" .. self.tgt.n, 3)
    elseif ev.kind == "shot" then
      local up, right = tonumber(a[3]), tonumber(a[4])
      self.shots[#self.shots + 1] = { n = tonumber(a[1]), hit = a[2] == "1", up = up, right = right, tn = tonumber(a[5]), dist = tonumber(a[6]) }
      if #self.shots > 8 then table.remove(self.shots, 1) end
      self.dial = { up = 0, right = 0 }
      self.last_sent = nil
      self.app:note_spotter_shot()
      self.level = Spotter.level(self.app.career.spotter_n)
      -- He sees the strike at once and hears it when the sound gets back.
      local d = U.clamp(tonumber(a[6]) or 0, 0, 5000)
      A.later(d / self.world.sound_speed, a[2] == "1" and "gong" or "thud", U.clamp(0.8 - d / 3000, 0.2, 0.7), A.far_pitch(d))
    elseif ev.kind == "fired" then
      -- The rifle is right beside him.
      A.play(self.rifle.id == "22lr" and "rimfire" or "shot", self.rifle.suppressed and 0.2 or 0.55)
    end
  end
end

function Spot:leave()
  self.sess:bye()
  self.sess:close()
  self.app:go_title()
end

function Spot:update(dt)
  A.update(dt)
  self.time = self.time + dt
  local s = self.sess
  s:update(dt)
  self:handle_events()
  if self.msg_t > 0 then self.msg_t = self.msg_t - dt end
  -- Keep the weather in step with the shooter's.
  local w = self.world
  if s.opp.clock and s.opp.clock ~= self.last_clock then
    self.last_clock = s.opp.clock
    w.time = s.opp.clock
    w:update_wind(0)
  else
    w:update_wind(dt)
  end
  -- A fresh wind reading about once a second, with the spotter's error.
  self.wind.t = self.wind.t + dt
  if self.tgt and self.wind.t >= 1 then
    self.wind.t = 0
    local sd = (self.level >= 3) and 0.4 or 1.0
    local true_mph = self:crosswind(self.tgt.dist) / B.MPS_PER_MPH
    self.wind.mph = true_mph + self.rng.gauss() * sd
    self.wind.shown = 0.6 * self.wind.shown + 0.4 * self.wind.mph
    self.wind.gust = self.level >= 3 and (w.zones[1].speed / B.MPS_PER_MPH > 1.25 * (w.base_speed / B.MPS_PER_MPH))
  end

  if s.opp.done and not self.final then
    self.final = true
    self:finish()
  end
  if self.final then
    if I.pressed("a") or I.pressed("b") then self:leave() end
    return
  end
  if I.pressed("b") then self:leave(); return end
  local st = self.step
  if I.pressed("up") then self.dial.up = self.dial.up + st; A.play("click", 0.2) end
  if I.pressed("down") then self.dial.up = self.dial.up - st; A.play("click", 0.2) end
  if I.pressed("right") then self.dial.right = self.dial.right + st; A.play("click", 0.2) end
  if I.pressed("left") then self.dial.right = self.dial.right - st; A.play("click", 0.2) end
  if I.pressed("zoomin") then self.step = 0.5 end
  if I.pressed("zoomout") then self.step = 0.1 end
  if I.pressed("a") then self:send_correction() end
  if I.pressed("x") then self:send_wind() end
end

function Spot:send_correction()
  local shot = self.shots[#self.shots]
  if not shot or self.last_sent == shot.n then
    self:message(shot and "Already sent." or "Nothing to correct yet.", 2)
    return
  end
  self.last_sent = shot.n
  self.sent = self.sent + 1
  self.sess:event("corr", string.format("%.2f", self.dial.up), string.format("%.2f", self.dial.right), shot.n)
  if shot.up and shot.right and not shot.hit then
    -- Ideal call: undo the miss.
    local err = math.sqrt((self.dial.up + shot.up) ^ 2 + (self.dial.right + shot.right) ^ 2)
    self.errors[#self.errors + 1] = err
    self:message(string.format("Sent. Off by %s %s.", U.ang(err), U.angle_name()), 4)
  elseif shot.hit then
    self:message("Sent. (That one was a hit.)", 3)
  else
    self:message("Sent.", 2)
  end
  A.play("beep", 0.4)
end

function Spot:send_wind()
  if not self.tgt then return end
  local mph = self.wind.shown
  self.sess:event("wind", string.format("%.1f", mph), self.tgt.n)
  self:message("Wind call sent.", 2)
  A.play("beep", 0.4)
end

function Spot:finish()
  local s, app = self.sess, self.app
  self.team = s.opp.score
  self.team_hits = s.opp.hits
  app:add_points(s.opp.score, "Spotting")
  if s.opp.hits >= 4 then self.badge = app:award("spotter_team") end
  app:save()
end

---------------------------------------------------------------------------
-- Drawing
---------------------------------------------------------------------------

local function panel(x, y, w, h)
  G.setColor(0.04, 0.05, 0.06, 0.92)
  G.rectangle("fill", x, y, w, h, 8, 8)
  G.setColor(0.5, 0.55, 0.6, 0.6)
  G.rectangle("line", x, y, w, h, 8, 8)
end

local function signed_text(v, pos, neg)
  if math.abs(v) < 0.005 then return "0.0" end
  return (v > 0 and pos or neg) .. " " .. U.ang(math.abs(v))
end

-- LÖVE clips in screen pixels, whatever the drawing is scaled by.
local function clip(x, y, w, h)
  if not G.setScissor then return end
  local x1, y1 = x + w, y + h
  if G.transformPoint then
    x, y = G.transformPoint(x, y)
    x1, y1 = G.transformPoint(x1, y1)
  end
  G.setScissor(x, y, x1 - x, y1 - y)
end

function Spot:draw_grid(x, y, w, h)
  panel(x, y, w, h)
  local cx, cy = x + w / 2, y + h / 2
  clip(x + 2, y + 2, w - 4, h - 4)
  G.setFont(Fonts.tiny)
  local range = math.floor(w / 2 / PX_PER_MIL)
  for m = -range, range do
    G.setColor(0.4, 0.45, 0.5, m == 0 and 0.9 or 0.35)
    G.rectangle("fill", cx + m * PX_PER_MIL, y + 4, 1, h - 8)
    if m ~= 0 then
      G.setColor(0.6, 0.66, 0.7)
      G.print(tostring(m), cx + m * PX_PER_MIL - 3, y + h - 16)
    end
  end
  for m = -range, range do
    G.setColor(0.4, 0.45, 0.5, m == 0 and 0.9 or 0.35)
    G.rectangle("fill", x + 4, cy - m * PX_PER_MIL, w - 8, 1)
  end
  -- The spotting scope's mirage, focused on the called target.
  if self.tgt then
    local tg = self.world.targets[self.tgt.n]
    local cross = Mirage.crosswind(self.world, tg and tg.bearing or 0, self.tgt.dist)
    local strength = math.max(0.6, Mirage.strength(self.world, cross))
    self.mirage:draw(self.time, cross, strength, cx, cy, w / 2 - 3, h / 2 - 3, nil, 24, 80)
    G.setFont(Fonts.tiny)
  end
  if self.tgt then
    local t = self.tgt
    local pw, ph = t.w / t.dist * 1000 * PX_PER_MIL, t.h / t.dist * 1000 * PX_PER_MIL
    G.setColor(0.85, 0.85, 0.8, 0.85)
    if t.kind == "ipsc" then
      G.rectangle("fill", cx - pw / 2, cy - ph / 2, pw, ph * 0.78)
      G.circle("fill", cx, cy - ph / 2 + ph * 0.05, pw * 0.2)
    elseif t.kind == "gong" or t.kind == "bull" or t.round then
      G.circle("fill", cx, cy, pw / 2)
    else
      G.rectangle("fill", cx - pw / 2, cy - ph / 2, pw, ph)
    end
  end
  for i, sh in ipairs(self.shots) do
    if sh.up and sh.right then
      local age = #self.shots - i
      local alpha = math.max(0.25, 1 - age * 0.25)
      local px, py = cx + sh.right * PX_PER_MIL, cy - sh.up * PX_PER_MIL
      px = U.clamp(px, x + 8, x + w - 8)
      py = U.clamp(py, y + 8, y + h - 8)
      if sh.hit then G.setColor(0.4, 1, 0.5, alpha) else G.setColor(1, 0.45, 0.35, alpha) end
      G.circle("fill", px, py, age == 0 and 5 or 3)
      if age == 0 then
        G.setColor(1, 1, 1, 0.9)
        G.circle("line", px, py, 8)
      end
    end
  end
  -- The correction being dialled: a cross where the shot should land next time.
  local dx, dy = cx + self.dial.right * PX_PER_MIL, cy - self.dial.up * PX_PER_MIL
  G.setColor(1, 0.85, 0.3, 0.9)
  G.rectangle("fill", dx - 7, dy, 14, 1)
  G.rectangle("fill", dx, dy - 7, 1, 14)
  if G.setScissor then G.setScissor() end
end

function Spot:draw()
  G.setColor(0.02, 0.03, 0.04)
  G.rectangle("fill", 0, 0, 640, 480)
  G.setFont(Fonts.big)
  G.setColor(1, 0.85, 0.4)
  G.print("Spotter", 28, 14)
  G.setFont(Fonts.small)
  G.setColor(0.6, 0.66, 0.7)
  G.print(string.format("%s   with %s   (%s)", self.venue.name, self.sess.peer_name or "the shooter", Spotter.LEVEL_NAMES[self.level]), 150, 24)

  self:draw_grid(28, 50, 380, 360)
  G.setFont(Fonts.small)
  G.setColor(0.6, 0.66, 0.7)
  G.print("1 line = 1 mil. Dots: your shooter's rounds. Mirage: upright is calm, flat is windy.", 28, 414)

  panel(420, 50, 192, 360)
  local x = 434
  G.setFont(Fonts.small)
  G.setColor(0.6, 0.66, 0.7)
  G.print("TARGET", x, 62)
  G.setFont(Fonts.medium)
  G.setColor(1, 0.85, 0.4)
  if self.tgt then
    G.print(string.format("T%d  %s", self.tgt.n, U.dist(self.tgt.dist)), x, 78)
  else
    G.setColor(0.7, 0.7, 0.7)
    G.print("waiting...", x, 78)
  end
  G.setFont(Fonts.small)
  G.setColor(0.6, 0.66, 0.7)
  G.print("WIND", x, 116)
  G.setFont(Fonts.medium)
  G.setColor(0.92, 0.92, 0.88)
  local mph = self.wind.shown
  if not self.tgt then
    G.print("--", x, 132)
  elseif math.abs(mph) < 1 then
    G.print("light", x, 132)
  else
    G.print(string.format("%.0f %s", math.abs(U.speed_value(math.abs(mph) * B.MPS_PER_MPH)), U.speed_unit()), x, 132)
    G.setFont(Fonts.small)
    G.print("from the " .. (mph > 0 and "LEFT" or "RIGHT"), x, 154)
    if self.wind.gust then G.print("gusting", x + 90, 154) end
  end
  G.setFont(Fonts.small)
  G.setColor(0.6, 0.66, 0.7)
  G.print("CORRECTION", x, 190)
  G.setFont(Fonts.medium)
  G.setColor(1, 0.85, 0.3)
  G.print(signed_text(self.dial.up, "UP", "DOWN"), x, 206)
  G.print(signed_text(self.dial.right, "RIGHT", "LEFT"), x, 230)
  G.setFont(Fonts.small)
  G.setColor(0.6, 0.66, 0.7)
  G.print(string.format("step %s %s", U.ang(self.step), U.angle_name()), x, 258)
  local sh = self.shots[#self.shots]
  if sh then
    G.setColor(0.92, 0.92, 0.88)
    G.print(sh.hit and "Last: HIT" or "Last: miss", x, 290)
    G.setColor(0.6, 0.66, 0.7)
    G.print(string.format("Rounds seen: %d", #self.shots), x, 308)
  end
  G.setFont(Fonts.small)
  G.setColor(0.6, 0.66, 0.7)
  G.printf(I.prompt("{move}   {zoomout}/{zoomin} Step\n{a} Send correction\n{x} Send wind call\n{b} Leave"), x, 334, 170)

  if self.msg and self.msg_t > 0 then
    G.setFont(Fonts.medium)
    G.setColor(0.6, 1, 0.65)
    G.printf(self.msg, 0, 438, 640, "center")
  end
  local s = self.sess
  G.setFont(Fonts.small)
  G.setColor(0.55, 0.85, 1)
  G.print(string.format("Team score %d   Hits %d/%d", s.opp.score, s.opp.hits, s.opp.shots), 28, 458)
  if s.state == "lost" then
    G.setColor(1, 0.55, 0.45)
    G.print("Lost contact with the shooter.", 300, 458)
  end

  if self.final then
    panel(150, 130, 340, 200)
    G.setFont(Fonts.title)
    G.setColor(1, 0.85, 0.4)
    G.print("Round complete", 170, 142)
    G.setFont(Fonts.medium)
    G.setColor(0.92, 0.92, 0.88)
    G.print(string.format("Team score %d", self.team), 170, 190)
    G.print(string.format("Hits %d of %d rounds", self.team_hits, s.opp.shots), 170, 214)
    if #self.errors > 0 then
      local sum = 0
      for _, e in ipairs(self.errors) do sum = sum + e end
      G.print(string.format("Your calls were off %s %s on average", U.ang(sum / #self.errors), U.angle_name()), 170, 238)
    end
    if self.badge then
      G.setColor(0.6, 1, 0.65)
      G.print("Badge: " .. self.badge, 170, 262)
    end
    G.setColor(1, 1, 1)
    G.print(I.prompt("{a}  Back to title"), 170, 296)
  end
end

return Spot
