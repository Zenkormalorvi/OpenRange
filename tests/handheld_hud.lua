-- Exercise actual draw paths and measure uploads, independently of GPU speed.
return function(app, capture, step, press)
  local G, I = love.graphics, require("src.input")
  local D, Adaptive = require("src.data"), require("src.adaptive")
  local newMesh, uploads, fail = G.newMesh, {}
  G.newMesh = function(...)
    local mesh = newMesh(...)
    local set = mesh.setVertices
    function mesh:setVertices(v)
      uploads[#uploads+1] = #v
      if fail then error("simulated driver error") end
      return set(self,v)
    end
    return mesh
  end

  local function frame(name)
    local lines, normal, formatted = {}, G.print, G.printf
    local function record(s) lines[#lines+1] = tostring(s) end
    G.print = function(s, ...) record(s); normal(s, ...) end
    G.printf = function(s, ...) record(s); formatted(s, ...) end
    if name then capture(name) else love.draw() end
    G.print, G.printf = normal, formatted
    return table.concat(lines,"\n")
  end

  app.settings.hud, app.settings.detail = "compact", "auto"
  app:go_campaign(1)
  press("a")
  local r = app.scene
  local first = frame("compact_first_day")
  assert(first:find("ACCURACY") and not first:find("ELEVATION"))
  app.settings.hud = "detailed"
  assert(frame():find("ELEVATION"))
  app.settings.hud = "compact"
  r.hits, r.shots, r.finish_choice = 1, 1, true
  assert(frame("compact_finish"):find("A Finish mission"))
  app.settings.swap_ab = true
  app:apply_settings()
  local swapped = frame()
  assert(swapped:find("B Finish mission") and swapped:find("A Keep playing"))
  I.last_device = "keys"
  assert(frame():find("Enter Finish mission"))
  app.settings.swap_ab = false
  app:apply_settings()
  press("start")
  local before = #uploads
  for i=1,4 do
    local pause = frame()
    assert(pause:find("Paused") and not pause:find("Bronze earned"))
  end
  assert(#uploads == before and before > 0)

  app:start_range("match",D.rifle_by_id("308"),D.venues[1],{seed=7567})
  r = app.scene
  assert(not frame():find("Save menu"))
  press("a")
  r:end_stage("complete")
  assert(frame("compact_done"):find("Start Save menu"))
  press("a")
  assert(frame("compact_brief"):find("Start Save menu"))
  press("start")
  assert(frame():find("Save and exit"))

  app:start_range("range",D.rifle_by_id("308"),D.venues[1],{seed=7567})
  r = app.scene
  local hud = frame()
  assert(hud:find("Measure") and hud:find("Start\nPause"))
  step(65) -- stable 30 fps
  local function slow() for i=1,25 do love.update(.04) end end
  slow()
  assert(not Adaptive.low(r.world,"auto"))
  press("start"); slow(); slow(); press("start")
  slow()
  assert(not Adaptive.low(r.world,"auto"))
  slow()
  assert(Adaptive.low(r.world,"auto"))
  love.draw()
  local low = uploads[#uploads]
  assert(low > 0 and low < uploads[1])
  step(90) -- no oscillation during a session
  assert(Adaptive.low(r.world,"auto") and not Adaptive.low({},"auto"))
  app.settings.detail = "high"
  step(); love.draw()
  assert(uploads[#uploads] == uploads[1])
  app.settings.detail = "low"
  step(); love.draw()
  assert(uploads[#uploads] == low)
  before, fail = #uploads, true
  for i=1,4 do love.draw() end
  assert(#uploads == before+1, "failed mesh upload must not retry every frame")
  G.newMesh = newMesh
  print("Handheld HUD, pause, adaptive detail and mesh fallback passed")
end
