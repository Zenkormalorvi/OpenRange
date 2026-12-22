-- src/net.lua: head-to-head over Wi-Fi (UDP on the local network).
--
-- Two devices run the same seeded stage and swap scores. The messages are
-- tiny text lines, so a lost packet only delays an update. The transport is
-- a small table (send, recv, close) so tests can use an in-memory one.
local N = {}
local unpack = table.unpack or unpack
local Version = require("src.version")

N.PORT = 47810
N.TAG = "ORV1"
N.TIMEOUT = 8      -- seconds of silence before the link counts as lost
-- Both devices must run the same version: the messages, the stages and the
-- weather all follow the code. It travels in the handshake ("find", "here").
N.VERSION = Version.number

-- The version field of a handshake message, or nil if it is missing (0.12.0
-- and earlier sent none) or does not look like a version.
local function read_version(v)
  if type(v) == "string" and #v <= 12 and v:match("^%d[%w%.%-]*$") then return v end
end

-- How to name a version in a message to the player.
function N.version_text(v)
  return v and ("version " .. v) or "an older version (0.12.0 or earlier)"
end

---------------------------------------------------------------------------
-- Transports
---------------------------------------------------------------------------

-- Real UDP through LuaSocket (bundled with LOVE). Returns nil, reason.
function N.udp_transport(port)
  local ok, socket = pcall(require, "socket")
  if not ok or type(socket) ~= "table" or not socket.udp then return nil, "no network library" end
  local u = socket.udp()
  if not u then return nil, "no socket" end
  u:settimeout(0)
  pcall(u.setoption, u, "reuseaddr", true)
  local bound, err = u:setsockname("*", port or N.PORT)
  if not bound then pcall(u.close, u); return nil, err or "port busy" end
  pcall(u.setoption, u, "broadcast", true)
  return {
    broadcast = "255.255.255.255",
    port = port or N.PORT,
    send = function(ip, prt, msg) return u:sendto(msg, ip, prt) end,
    recv = function()
      local data, ip, prt = u:receivefrom()
      if data then return data, ip, prt end
    end,
    close = function() pcall(u.close, u) end,
  }
end

-- In-memory network for tests: hub:endpoint("a") gives a transport with
-- address "a"; sends to an address (or the broadcast address) are queued.
function N.hub()
  local hub = { boxes = {}, drop = nil }
  function hub:endpoint(addr)
    local box = {}
    self.boxes[addr] = box
    local t = { broadcast = "bcast", port = N.PORT }
    function t.send(ip, prt, msg)
      if hub.drop and hub.drop(msg) then return true end
      if ip == "bcast" then
        for a, b in pairs(hub.boxes) do
          if a ~= addr then b[#b + 1] = { msg, addr, N.PORT } end
        end
      elseif hub.boxes[ip] then
        local b = hub.boxes[ip]
        b[#b + 1] = { msg, addr, N.PORT }
      end
      return true
    end
    function t.recv()
      local m = table.remove(box, 1)
      if m then return m[1], m[2], m[3] end
    end
    function t.close() hub.boxes[addr] = nil end
    return t
  end
  return hub
end

---------------------------------------------------------------------------
-- A session
---------------------------------------------------------------------------

local function pack(...)
  local t = { N.TAG }
  for i = 1, select("#", ...) do t[#t + 1] = tostring((select(i, ...))) end
  return table.concat(t, "|")
end

local function unpack_msg(msg)
  local f = {}
  for part in (msg .. "|"):gmatch("([^|]*)|") do f[#f + 1] = part end
  if f[1] ~= N.TAG then return nil end
  return f
end

function N.random_code(rng)
  return string.format("%04d", math.floor(rng() * 10000) % 10000)
end

-- role: "host" or "join". cfg (host only): { rifle=, venue=, seed= }.
function N.new(transport, role, code, name, cfg)
  local s = setmetatable({}, { __index = N })
  s.t, s.role, s.code, s.name = transport, role, tostring(code), name or "Shooter"
  s.version = N.VERSION
  s.cfg = cfg                       -- host: set by the lobby; join: learned
  s.state = role == "host" and "waiting" or "searching"
  s.peer_name = nil
  s.timer, s.since_rx, s.sent_at = 0, 0, 0
  s.opp = { score = 0, hits = 0, shots = 0, done = false, known = false }
  s.me = { score = 0, hits = 0, shots = 0, done = false }
  s.started = false
  return s
end

function N:send(msg)
  if not self.t then return end
  if self.peer_ip then self.t.send(self.peer_ip, self.peer_port, msg)
  elseif self.role == "join" then self.t.send(self.t.broadcast, self.t.port, msg) end
end

function N:close()
  if self.t then self.t.close(); self.t = nil end
  self.state = "closed"
end

function N:linked() return self.state == "linked" or self.state == "playing" end

-- The host starts: both sides get the same seed, rifle and venue.
function N:start()
  if self.role ~= "host" or self.state ~= "linked" or not self.cfg then return false end
  self.state = "starting"
  self.started = true
  self:send(self:cfg_text("go"))
  return true
end

function N:set_score(score, hits, shots, done)
  local me = self.me
  if me.score == score and me.hits == hits and me.shots == shots and me.done == (done and true or false) then return end
  me.score, me.hits, me.shots, me.done = score, hits, shots, done and true or false
  self.dirty = true
end

function N:cfg_text(kind)
  local c = self.cfg
  return pack(kind or "cfg", c.seed, c.rifle, c.venue, c.mode or "score", c.swap and 1 or 0)
end

local function read_cfg(f)
  return { seed = tonumber(f[3]), rifle = f[4], venue = f[5], mode = f[6] or "score", swap = f[7] == "1" }
end

-- What this device is in the chosen mode: "player" (score, duel),
-- "shooter" or "spotter".
function N:my_role()
  local c = self.cfg
  if not c or c.mode ~= "spotter" then return "player" end
  local host_shoots = not c.swap
  return ((self.role == "host") == host_shoots) and "shooter" or "spotter"
end

-- Reliable one-off messages (a hit, a call from the spotter): resent until
-- the other side acknowledges them.
function N:event(kind, ...)
  self.ev_seq = (self.ev_seq or 0) + 1
  local args = {}
  for i = 1, select("#", ...) do args[i] = tostring((select(i, ...))) end
  self.outbox = self.outbox or {}
  self.outbox[#self.outbox + 1] = { seq = self.ev_seq, text = pack("ev", self.ev_seq, kind, unpack(args)), age = 99 }
end

-- The next received event, or nil: { kind = , args = { ... } }.
function N:poll()
  if self.inbox and #self.inbox > 0 then return table.remove(self.inbox, 1) end
end

function N:take_ev(f)
  local seq = tonumber(f[3])
  if not seq then return end
  local want = (self.next_seq or 1)
  if seq > want then return end        -- an earlier one is still missing: wait for it
  self:send(pack("ack", seq))
  if seq < want then return end        -- already have it
  self.next_seq = want + 1
  local args = {}
  for i = 5, #f do args[#args + 1] = f[i] end
  self.inbox = self.inbox or {}
  self.inbox[#self.inbox + 1] = { kind = f[4], args = args }
end

function N:take_ack(f)
  local seq = tonumber(f[3])
  local out = self.outbox or {}
  for i = #out, 1, -1 do if out[i].seq == seq then table.remove(out, i) end end
end

-- Host: someone with the right code but another version. Tell them ours (so
-- they can say why) and drop them, without taking them on as the peer. Builds
-- from before the check ignore the version field and show "Lost contact".
function N:turn_away(ip, port, version)
  self.refused = { version = version }
  if not self.t then return end
  self.t.send(ip, port, pack("here", self.code, self.name, self.version))
  self.t.send(ip, port, pack("bye"))
end

function N:handle(msg, ip, port)
  local f = unpack_msg(msg)
  if not f then return end
  local kind = f[2]
  if self.state == "refused" then
    -- A host from before the check took us on: keep saying goodbye.
    if ip == self.refused_ip and kind ~= "bye" then self.t.send(ip, port, pack("bye")) end
    return
  end
  if self.role == "host" and kind == "find" and f[3] == self.code and read_version(f[5]) ~= self.version then
    return self:turn_away(ip, port, read_version(f[5]))
  end
  -- Only the other player keeps the link alive, not a third device nearby.
  if ip == self.peer_ip then self.since_rx = 0 end
  if self.role == "host" then
    if kind == "find" and f[3] == self.code then
      if not self.peer_ip or self.peer_ip == ip then
        self.peer_ip, self.peer_port, self.peer_name = ip, port, f[4]
        self.since_rx = 0
        self.refused = nil
        if self.state == "waiting" then self.state = "linked" end
        self:send(pack("here", self.code, self.name, self.version))
        if self.cfg then self:send(self:cfg_text()) end
      end
    elseif ip == self.peer_ip then
      if kind == "ready" and self.state == "starting" then self.state = "playing"
      elseif kind == "score" then
        self.opp = { score = tonumber(f[3]) or 0, hits = tonumber(f[4]) or 0, shots = tonumber(f[5]) or 0, done = f[6] == "1", known = true,
          clock = tonumber(f[7]) }
        if self.state == "starting" then self.state = "playing" end
      elseif kind == "ev" then self:take_ev(f)
      elseif kind == "ack" then self:take_ack(f)
      elseif kind == "bye" then self.state = "lost"
      end
    end
  else
    if kind == "here" and f[3] == self.code and not self.peer_ip then
      local theirs = read_version(f[5])
      if theirs ~= self.version then
        self.state = "refused"
        self.refused, self.refused_ip, self.peer_name = { version = theirs }, ip, f[4]
        self.t.send(ip, port, pack("bye"))
        return
      end
      self.peer_ip, self.peer_port, self.peer_name = ip, port, f[4]
      self.since_rx = 0
      self.state = "linked"
      self:send(pack("find", self.code, self.name, self.version))
    elseif ip == self.peer_ip then
      if kind == "cfg" or kind == "go" then
        self.cfg = read_cfg(f)
        if kind == "go" then
          if not self.started then self.started = true; self.go = true end
          self:send(pack("ready", self.cfg.seed))
          if self.state == "linked" then self.state = "playing" end
        end
      elseif kind == "score" then
        self.opp = { score = tonumber(f[3]) or 0, hits = tonumber(f[4]) or 0, shots = tonumber(f[5]) or 0, done = f[6] == "1", known = true,
          clock = tonumber(f[7]) }
      elseif kind == "ev" then self:take_ev(f)
      elseif kind == "ack" then self:take_ack(f)
      elseif kind == "bye" then self.state = "lost"
      end
    end
  end
end

function N:update(dt)
  if not self.t or self.state == "closed" then return end
  while true do
    local data, ip, port = self.t.recv()
    if not data then break end
    self:handle(data, ip, port)
  end
  self.timer = self.timer + dt
  self.since_rx = self.since_rx + dt
  if self:linked() or self.state == "starting" then
    if self.since_rx > N.TIMEOUT then self.state = "lost" end
  end
  if self.timer >= 0.5 or (self.dirty and self.timer >= 0.05) then
    self.timer = 0
    if self.role == "join" and self.state == "searching" then
      self:send(pack("find", self.code, self.name, self.version))
    elseif self.role == "host" and self.state == "linked" and self.cfg then
      self:send(self:cfg_text())
    elseif self.role == "host" and self.state == "starting" then
      self:send(self:cfg_text("go"))
    elseif self.role == "join" and self.state == "linked" then
      self:send(pack("find", self.code, self.name, self.version))
    end
    if self.state == "playing" or self.state == "starting" then
      local me = self.me
      self:send(pack("score", me.score, me.hits, me.shots, me.done and 1 or 0, string.format("%.2f", self.clock or 0)))
    end
    self.dirty = false
  end
  -- Resend events nobody has acknowledged yet.
  if self.outbox and (self.state == "playing" or self.state == "starting") then
    for _, e in ipairs(self.outbox) do
      e.age = e.age + dt
      if e.age >= 0.4 then e.age = 0; self:send(e.text) end
    end
  end
end

function N:bye()
  if self.peer_ip then pcall(self.send, self, pack("bye")) end
end

return N
