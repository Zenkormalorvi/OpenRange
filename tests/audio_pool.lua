-- Run with texlua or Lua 5.3. Pooled voices must not keep an earlier pitch,
-- and the pool must stay within its voice limit.
local made = {}
local Source = {}
Source.__index = Source
function Source:clone()
  local s = setmetatable({ pitch = 1, playing = false }, Source)
  made[#made + 1] = s
  return s
end
function Source:setVolume() end
function Source:setLooping() end
function Source:setPitch(p) self.pitch = p end
function Source:seek() end
function Source:play() self.playing = true end
function Source:stop() self.playing = false end
function Source:pause() self.playing = false end
function Source:isPlaying() return self.playing end
function Source:release() end
local SoundData = { setSample = function() end }
SoundData.__index = SoundData
love = {
  sound = { newSoundData = function() return setmetatable({}, SoundData) end },
  audio = { newSource = function() return setmetatable({ pitch = 1 }, Source) end },
}
local A = require("src.audio")
A.load()

local function finish_all() for _, s in ipairs(made) do s.playing = false end end

A.play("click", 0.6, 1.25)
assert(made[1].pitch == 1.25, "first click plays at the asked pitch")
finish_all()
A.play("click", 0.3)
assert(#made == 1, "a finished voice is reused")
assert(made[1].pitch == 1, "a reused voice resets to normal pitch")

for _ = 1, 40 do A.play("click", 0.3, 1.1) end
local live = 0
for _, s in ipairs(made) do if s.playing then live = live + 1 end end
assert(live <= 24, "no more than 24 voices play at once (" .. live .. ")")
print("audio pool checks passed")
