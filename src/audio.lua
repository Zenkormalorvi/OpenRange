-- src/audio.lua: procedurally made sounds (no asset files), with delayed
-- playback so an impact is heard after the sound has travelled back.
local A = {}

local RATE = 22050
local sources = {}
local queue = {}
local theme, musicLevel = nil, 0
A.volume = 0.8

local function make(seconds, fn)
  local n = math.floor(seconds * RATE)
  local sd = love.sound.newSoundData(n, RATE, 16, 1)
  local state = {}
  for i = 0, n - 1 do
    local v = fn(i / RATE, state)
    if v > 1 then v = 1 elseif v < -1 then v = -1 end
    sd:setSample(i, v)
  end
  return love.audio.newSource(sd, "static")
end

function A.load()
  if not (love.sound and love.audio) then return end
  local rnd = love.math and love.math.random or math.random
  -- Rifle report: a sharp crack, a body of low-passed noise and a thump
  -- that sweeps down, with a ragged tail.
  sources.shot = make(1.1, function(t, s)
    s.n = rnd() * 2 - 1
    s.lp = (s.lp or 0) + (s.n - (s.lp or 0)) * (t < 0.012 and 0.95 or 0.22)
    s.lp2 = (s.lp2 or 0) + (s.lp - (s.lp2 or 0)) * 0.07
    s.lp3 = (s.lp3 or 0) + (s.lp2 - (s.lp3 or 0)) * 0.25
    local crack = math.exp(-t * 90) * s.n
    local body = math.exp(-t * 9) * s.lp2 * 3.4
    local ph = 2 * math.pi * (38 * t + 40 * (1 - math.exp(-t * 14)) / 14 * 3)
    local thump = math.exp(-t * 11) * math.sin(ph) * 0.8
    local tail = math.exp(-t * 3.2) * s.lp3 * 0.9 * (0.6 + 0.4 * math.sin(t * 31))
    return 0.8 * crack + body + thump + tail
  end)
  -- The same report heard off a canyon wall: duller and softer.
  sources.echo = make(1.4, function(t, s)
    s.n = rnd() * 2 - 1
    s.lp = (s.lp or 0) + (s.n - (s.lp or 0)) * 0.06
    s.lp2 = (s.lp2 or 0) + (s.lp - (s.lp2 or 0)) * 0.15
    return math.exp(-t * 3.4) * s.lp2 * 5.5 * (1 - math.exp(-t * 60))
  end)
  sources.rimfire = make(0.25, function(t, s)
    s.lp = (s.lp or 0) + ((rnd() * 2 - 1) - (s.lp or 0)) * 0.5
    return math.exp(-t * 35) * s.lp * 0.8
  end)
  -- Steel: inharmonic partials with long decay.
  sources.ding = make(1.2, function(t)
    local e = math.exp(-t * 4.5)
    return e * (0.5 * math.sin(2 * math.pi * 1190 * t) + 0.3 * math.sin(2 * math.pi * 2770 * t)
      + 0.2 * math.sin(2 * math.pi * 4410 * t) * math.exp(-t * 6))
  end)
  -- A gong: a bell-like cluster of inharmonic partials with a slow shimmer.
  sources.gong = make(2.8, function(t)
    local e = math.exp(-t * 1.5)
    local shimmer = 0.75 + 0.25 * math.sin(2 * math.pi * 3.1 * t)
    local v = 0.45 * math.sin(2 * math.pi * 410 * t) + 0.3 * math.sin(2 * math.pi * 627 * t)
      + 0.22 * math.sin(2 * math.pi * 889 * t) * math.exp(-t * 1.2)
      + 0.15 * math.sin(2 * math.pi * 1243 * t) * math.exp(-t * 2.4)
    local strike = math.exp(-t * 120) * math.sin(2 * math.pi * 2300 * t) * 0.5
    return e * v * shimmer + strike
  end)
  -- A bullet passing close: a quick falling zip.
  sources.whiz = make(0.35, function(t, s)
    local f = 650 + 2400 * math.exp(-t * 7)
    s.ph = (s.ph or 0) + 2 * math.pi * f / RATE
    local e = math.exp(-t * 9) * (1 - math.exp(-t * 400))
    s.lp = (s.lp or 0) + ((rnd() * 2 - 1) - (s.lp or 0)) * 0.3
    return e * (0.45 * math.sin(s.ph) + 0.25 * s.lp)
  end)
  -- A muzzle brake: a sharper, wider blast layered on the report.
  sources.blast = make(0.5, function(t, s)
    s.lp = (s.lp or 0) + ((rnd() * 2 - 1) - (s.lp or 0)) * 0.6
    return math.exp(-t * 22) * s.lp * 1.1 * (1 - math.exp(-t * 500))
  end)
  -- Dirt: a soft thump.
  sources.thud = make(0.3, function(t, s)
    s.lp = (s.lp or 0) + ((rnd() * 2 - 1) - (s.lp or 0)) * 0.05
    return math.exp(-t * 18) * s.lp * 2.5
  end)
  sources.click = make(0.03, function(t)
    return math.exp(-t * 400) * math.sin(2 * math.pi * 2400 * t) * 0.6
  end)
  sources.bolt = make(0.35, function(t)
    local a = math.exp(-((t - 0.02) * 120) ^ 2) + math.exp(-((t - 0.22) * 120) ^ 2)
    return a * (rnd() * 2 - 1) * 0.7
  end)
  -- Wind: filtered noise that loops (the end is faded into the start).
  do
    local n = math.floor(3.2 * RATE)
    local buf = {}
    local lp, lp2 = 0, 0
    for i = 1, n do
      lp = lp + ((rnd() * 2 - 1) - lp) * 0.035
      lp2 = lp2 + (lp - lp2) * 0.12
      local t = i / RATE
      buf[i] = lp2 * (3.2 + 0.9 * math.sin(t * 2.1) + 0.6 * math.sin(t * 5.3 + 1))
    end
    local fade = math.floor(0.4 * RATE)
    for i = 1, fade do
      local k = i / fade
      buf[i] = buf[i] * k + buf[n - fade + i] * (1 - k)
    end
    local m = n - fade
    local sd = love.sound.newSoundData(m, RATE, 16, 1)
    for i = 1, m do
      local v = buf[i]
      if v > 1 then v = 1 elseif v < -1 then v = -1 end
      sd:setSample(i - 1, v)
    end
    sources.wind = love.audio.newSource(sd, "static")
  end
  -- A short three-note flourish for milestones, in the key of the theme.
  sources.medal = make(0.9, function(t)
    local value = 0
    for i = 0, 2 do
      local age = t - i * .105
      if age > 0 then
        local hz = i == 0 and 587.33 or (i == 1 and 739.99 or 880)
        local phase = 2 * math.pi * hz * age
        value = value + (.28 * math.sin(phase) + .07 * math.sin(phase*2)) *
          (1-math.exp(-age*150)) * math.exp(-age*7)
      end
    end
    return value
  end)
  -- Stream the loop so the handheld never expands the whole track to PCM.
  local ok, stream = pcall(love.audio.newSource, "src/music/trail.ogg", "stream")
  if ok and stream then
    theme = stream
    theme:setLooping(true)
    theme:setVolume(0)
  end
  sources.beep = make(0.12, function(t)
    return math.sin(2 * math.pi * 1800 * t) * 0.35 * (t < 0.1 and 1 or 0)
  end)
end

function A.music(enabled, dt)
  if not theme then return end
  local previous = musicLevel
  if enabled and A.volume > 0 then
    musicLevel = math.min(1, previous + dt * 1.5)
  else
    musicLevel = math.max(0, previous - dt * 4)
  end
  if musicLevel == 0 and previous == 0 then return end
  theme:setVolume(A.volume * .32 * musicLevel)
  if musicLevel == 0 then
    if theme.pause then theme:pause() else theme:stop() end
  elseif previous == 0 then theme:play() end
end

local voice_pool = {}
local active_voices = {}
local MAX_VOICES = 24

function A.play(name, volume, pitch)
  local src = sources[name]
  if not src then return end
  local bucket = voice_pool[name]
  if not bucket then bucket = {}; voice_pool[name] = bucket end
  local s
  for i = 1, #bucket do
    local cand = bucket[i]
    if cand.isPlaying and not cand:isPlaying() then
      s = cand
      break
    end
  end
  if not s then
    if #active_voices >= MAX_VOICES then
      -- Steal the oldest finished voice, or the oldest active voice if all busy.
      local steal_i = 1
      for i = 1, #active_voices do
        if active_voices[i].isPlaying and not active_voices[i]:isPlaying() then
          steal_i = i
          break
        end
      end
      local old = table.remove(active_voices, steal_i)
      if old.stop then old:stop() end
      if old.release then pcall(old.release, old) end
      for _, b in pairs(voice_pool) do
        for j = #b, 1, -1 do
          if b[j] == old then table.remove(b, j) end
        end
      end
    end
    s = src:clone()
    bucket[#bucket + 1] = s
    active_voices[#active_voices + 1] = s
  end
  s:setVolume((volume or 1) * A.volume)
  -- A pooled voice keeps the last pitch it played at, so always set one.
  s:setPitch(pitch or 1)
  if s.seek then pcall(s.seek, s, 0) end
  s:play()
end

-- Plays after `delay` seconds of game time (how long the sound takes to get
-- here); heard(), if given, is called when it does.
function A.later(delay, name, volume, pitch, heard)
  queue[#queue + 1] = { t = delay, name = name, volume = volume, pitch = pitch, heard = heard }
end

-- Air takes the edge off a sound from far away: a pitch factor for d metres.
function A.far_pitch(d) return 1 - math.min(0.18, d / 10000) end

function A.update(dt)
  for i = #queue, 1, -1 do
    local q = queue[i]
    q.t = q.t - dt
    if q.t <= 0 then
      table.remove(queue, i)
      A.play(q.name, q.volume, q.pitch)
      if q.heard then q.heard() end
    end
  end
end

-- The wind in the grass: level 0..1 (0 stops it).
local ambient
function A.set_ambient(level)
  local src = sources.wind
  if not src then return end
  if level <= 0.001 then
    if ambient then ambient:stop() ; ambient = nil end
    return
  end
  if not ambient then
    ambient = src:clone()
    if ambient.setLooping then ambient:setLooping(true) end
    ambient:play()
  end
  ambient:setVolume(level * A.volume * 0.5)
  if ambient.setPitch then ambient:setPitch(0.85 + 0.3 * level) end
end

function A.clear()
  queue = {}
  A.set_ambient(0)
end

return A
