-- Optional one-line display. Frame intervals include time spent waiting for
-- presentation and are sampled before the simulation's timestep limit.
local Fonts = require("src.fonts")
local Perf = {}
local seconds, frames, worst, slow, spikes = 0, 0, 0, 0, 0
local stats = {}
local line, width

local function reset()
  seconds, frames, worst, slow, spikes = 0, 0, 0, 0, 0
end

function Perf.update(elapsed, enabled)
  if not enabled then
    if frames > 0 or line then reset(); line = nil end
    return
  end
  if elapsed <= 0 then return end
  seconds, frames = seconds + elapsed, frames + 1
  if elapsed > worst then worst = elapsed end
  if elapsed > 0.034 then slow = slow + 1 end
  if elapsed > 0.050 then spikes = spikes + 1 end
end

function Perf.draw()
  local G, font = love.graphics, Fonts.small
  -- Refresh the text once per second. Sample the Lua heap and this
  -- frame's draw calls before rendering the strip.
  if seconds >= 1 - 1e-9 then
    local sample = G.getStats and G.getStats(stats)
    local calls = sample and sample.drawcalls
    line = string.format("%.0f FPS   max %.1f ms   >34ms %d   >50ms %d   Lua %.1f MiB%s",
      frames / seconds, worst * 1000, slow, spikes, collectgarbage("count") / 1024,
      calls and ("   " .. calls .. " draws") or "")
    width = font:getWidth(line)
    reset()
  elseif not line then
    line = "Measuring frame time..."
    width = font:getWidth(line)
  end

  local x = math.floor((640 - width) / 2)
  G.push("all")
  G.setColor(0.02, 0.04, 0.06, 0.92)
  G.rectangle("fill", x - 5, 0, width + 10, font:getHeight() + 1)
  G.setColor(0.9, 0.96, 1)
  G.setFont(font)
  G.print(line, x, 0)
  G.pop()
end

return Perf
