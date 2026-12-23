-- Drive the pause guide from a timed stage with the real input handlers.
return function(app, capture, step, press)
  local G, I, D = love.graphics, require("src.input"), require("src.data")
  local function key(k)
    love.keypressed(k); step(1); love.keyreleased(k); step(1)
  end
  local function screen(name)
    local lines, draw = {}, G.print
    G.print = function(s, ...)
      lines[#lines+1] = tostring(s)
      draw(s, ...)
    end
    capture(name)
    G.print = draw
    return table.concat(lines, "\n")
  end
  app.settings.controller, app.settings.swap_ab = {}, false
  app:apply_settings()
  app:start_range("match", D.rifles[1], D.venues[1], {seed=7567})
  local r = app.scene
  key("return"); key("escape")
  local left = r.match.time_left
  assert(r.pause and r.match.state == "live")
  assert(screen("pause_keys"):find("Tab Controls"))
  key("tab")
  local controls = screen("controls_keys")
  assert(controls:find("Game controls") and controls:find("W A S D") and controls:find("I J K L"))
  assert(controls:find("Backspace or Z") and controls:find("Esc or P") and controls:find("Left stick"))
  assert(I.last_device == "keys" and not r.overlay)
  key("right")
  local menus = screen("controls_shortcuts")
  assert(not menus:find("Quick Play") and menus:find("Resume save") and menus:find("Road map"))
  key("backspace")
  assert(r.pause and not r.pause.view and r.pause.sel == 1)
  for _=1,4 do key("down") end
  assert(r:pause_items()[r.pause.sel] == "Controls")
  key("return")
  assert(r.pause.view == "controls" and not r.pause.shortcuts)
  key("escape")
  assert(r.pause and not r.pause.view)
  press("back")
  assert(I.rebind("a", "rightshoulder"))
  local remapped = screen("controls_pad")
  assert(remapped:find("Enter or R\nR1") and remapped:find("L1 / A"))
  assert(I.last_device == "pad")
  assert(I.rebind("a", "a"))
  press("dpleft"); assert(r.pause.shortcuts)
  press("b")
  assert(r.pause and not r.pause.view and r.match.time_left == left)
  press("start")
  assert(not r.pause and r.match.time_left < left)
  r:end_stage("complete")
  press("start"); press("dpup")
  assert(screen("pause_save_controls"):find("Save and exit"))
  press("back"); press("back")
  assert(r:pause_items()[r.pause.sel] == "Save and exit")
  print("Paused controls, keyboard aliases, remaps, shortcut pages and frozen clock passed")
end
