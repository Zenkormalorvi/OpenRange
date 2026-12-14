-- texlua tests/perf.lua .   Exercises the real update/draw hooks without a GPU.
local root = arg[1] or "."
package.path = root .. "/?.lua;" .. package.path

local line, samples, depth = nil, 0, 0
local function noop() end
local font = {
  getWidth = function(_, s) return #s * 7 end,
  getHeight = function() return 13 end,
}
local G = {
  getDimensions = function() return 640, 480 end,
  clear = noop, scale = noop, translate = noop, setColor = noop,
  push = function() depth = depth + 1 end,
  pop = function() depth = depth - 1 end,
  setFont = function(f) assert(f == font) end,
  getStats = function(t)
    samples = samples + 1
    t.drawcalls = 123
    return t
  end,
  rectangle = function(_, x, y, w, h)
    assert(x >= 0 and x + w <= 640 and y == 0 and h <= 16, "strip bounds")
  end,
  print = function(s, x, y)
    assert(y == 0 and math.abs(x + font:getWidth(s) / 2 - 320) <= 1, "top center")
    line = s
  end,
}
love = { graphics = G }
local app = dofile(root .. "/main.lua")
require("src.fonts").small = font
local dt, raw
app.scene = {
  update = function(_, d, elapsed) dt, raw = d, elapsed end,
  draw = noop,
}
local function frame(elapsed, count)
  for _ = 1, count or 1 do
    line = nil
    love.update(elapsed)
    love.draw()
    assert(depth == 0, "unbalanced graphics state")
  end
end

assert(app.settings.perf == false)
frame(1.1)
assert(not line and samples == 0, "off by default")
app.settings.perf = true
frame(1 / 60, 60)
assert(line:find("60 FPS   max 16.7 ms   >34ms 0   >50ms 0", 1, true), line)
assert(line:match("Lua %d+%.%d MiB   123 draws$"), line)
assert(samples == 1, "sample graphics once per window")

-- 25 x 34 ms, 50 ms and 100 ms take exactly 1 s. Only the last two
-- exceed 34 ms, and only one exceeds 50 ms, even with simulation clamping.
frame(0.034, 25)
frame(0.050)
frame(0.100)
assert(dt == 0.05 and raw == 0.1, "scene still gets both clocks")
assert(line:find("27 FPS   max 100.0 ms   >34ms 2   >50ms 1", 1, true), line)
assert(samples == 2)

frame(0.4)
app.settings.perf = false
frame(0.9)
assert(not line and samples == 2)
G.getStats = nil
app.settings.perf = true
frame(1 / 30, 30)
assert(line:find("30 FPS   max 33.3 ms   >34ms 0   >50ms 0", 1, true), line)
assert(not line:find("draws"), "omit missing GPU counters")
print("performance display checks passed")
