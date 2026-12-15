-- Auto samples actual presentation times in play, independently of the
-- optional performance display. A slow start, pause or brief is not a vote.
local A = {}
local samples = setmetatable({}, {__mode = "k"})

function A.update(elapsed, detail, scene)
  local world = scene and scene.world
  if not world then return end
  if detail ~= "auto" then samples[world] = nil; return end
  local s = samples[world]
  if not s then
    samples[world] = {seconds=0, count=0, slow=0, windows=0}
    return
  end
  -- Stay at Low until leaving this venue session. Repeated switching would
  -- allocate new meshes and make scenery pop in and out during play.
  if s.low then return end
  if scene.pause or scene.finish_choice or (scene.match and scene.match.state ~= "live")
      or (scene.drill and scene.drill.state == "done") or elapsed > .5 then
    s.seconds, s.count, s.slow, s.windows = 0, 0, 0, 0
    return
  end
  if elapsed <= 0 then return end
  s.seconds, s.count = s.seconds + elapsed, s.count + 1
  if elapsed > .034 then s.slow = s.slow + 1 end
  if s.seconds >= 1 - 1e-9 then
    s.windows = s.slow * 5 >= s.count and s.windows + 1 or 0
    s.low = s.windows >= 2
    s.seconds, s.count, s.slow = 0, 0, 0
  end
end

function A.low(world, detail)
  if detail ~= "auto" then return detail == "low" end
  return samples[world] and samples[world].low or false
end

return A
