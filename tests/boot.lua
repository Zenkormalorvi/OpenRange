-- Plays the packaged game inside real LÖVE. tests/boot.py puts this file in a
-- temporary copy of openrange.love as main.lua, with the game's own main.lua
-- beside it as openrange_main.lua. It never ships.
local app = require("openrange_main")
local C, D = require("src.campaign"), require("src.data")
local draw, quit, focus = love.draw, love.quit, love.focus
local phase, shots = os.getenv("BOOT_PHASE"), os.getenv("BOOT_SHOTS")
local finished = false

-- A test window may never get focus. Sleep is sent by hand below.
love.focus, love.visible = nil, nil

local function wait(frames)
  for _ = 1, frames or 1 do coroutine.yield() end
end

local function press(button)
  love.gamepadpressed(nil, button)
  wait(1)
  love.gamepadreleased(nil, button)
  wait(1)
end

local function at(screen)
  assert(app.scene.screen == screen, "expected " .. screen .. ", got " .. tostring(app.scene.screen))
end

-- Reads the finished frame back, so a screen that draws nothing fails.
local function look(name)
  local done
  love.graphics.captureScreenshot(function(image)
    local colors, n = {}, 0
    for y = 0, image:getHeight() - 1, 6 do
      for x = 0, image:getWidth() - 1, 6 do
        local r, g, b = image:getPixel(x, y)
        local key = math.floor(r * 15) * 256 + math.floor(g * 15) * 16 + math.floor(b * 15)
        if not colors[key] then colors[key], n = true, n + 1 end
      end
    end
    local file = assert(io.open(shots .. "/" .. name .. ".png", "wb"))
    file:write(image:encode("png"):getString())
    file:close()
    done = n
  end)
  for _ = 1, 10 do
    wait(1)
    if done then break end
  end
  assert(done, name .. ": no frame was drawn")
  assert(done >= 8, name .. " looks blank: only " .. done .. " colors")
end

local function to_title()
  press("start")
  assert(app.scene.pause, "Start did not pause")
  press("dpup")
  press("a")
end

local function first_run()
  at("title")
  look("title")
  press("x")
  for _, venue in ipairs(D.venues) do
    assert(app.scene.preview_index, "the range preview closed early")
    look("preview-" .. D.venues[app.scene.preview_index].id)
    press("dpright")
  end
  press("b")

  -- Range Day through the menus: any rifle, one shot, sleep and wake.
  press("dpdown"); press("a"); press("dpdown"); press("a")
  at("rifle")
  look("rifles")
  press("a"); at("venue"); press("a")
  local range = app.scene
  assert(range.mode == "range", "Range Day did not start")
  wait(10)
  press("triggerright")
  for _ = 1, 1500 do
    if #app.logbook > 0 and #range.flights == 0 then break end
    wait(1)
  end
  assert(#app.logbook == 1, "the shot was not logged")
  look("range")
  focus(false)
  assert(range.pause, "sleep did not pause the range")
  wait(2)
  focus(true)
  press("b")
  assert(not range.pause, "the range did not resume")
  press("start"); look("paused"); press("b")
  to_title()
  at("title")

  press("dpdown"); press("dpdown"); press("a"); press("a")
  at("logbook"); look("logbook"); press("b")
  press("dpdown"); press("a")
  at("records"); look("records"); press("b"); press("b")
  at("title")
  press("dpdown"); press("a")
  at("settings"); look("settings")
  press("a")
  assert(app.settings.units == "m_mil", "the setting did not change")
  press("b")

  -- Every mission loads and draws its own range.
  app.career.campaign = {}
  for i, m in ipairs(C.missions) do app.career.campaign[i] = m.marks[1] end
  for i, m in ipairs(C.missions) do
    app:go_campaign(i)
    press("a")
    local r = app.scene
    assert(r.campaign and r.campaign.index == i, "mission " .. i .. " did not start")
    press("a")
    wait(5)
    look(string.format("mission-%02d", i))
  end
  app:go_title()
end

local function second_run()
  at("title")
  look("title-again")
  assert(#app.logbook == 1, "the logbook was lost on restart")
  assert(app.settings.units == "m_mil", "settings were lost on restart")
  assert(C.status(app).complete, "campaign progress was lost on restart")
end

local script = coroutine.create(function()
  wait(3)
  assert(jit, "this LÖVE does not run LuaJIT")
  local w, h = love.graphics.getDimensions()
  assert(w == 640 and h == 480, "the window is " .. w .. "x" .. h);
  (phase == "first" and first_run or second_run)()
  -- Leave the way a player does, so saving on the way out is covered.
  press("b")
  finished = true
  press("a")
end)

function love.draw()
  draw()
  if coroutine.status(script) == "dead" then return end
  local ok, err = coroutine.resume(script)
  if not ok then error(debug.traceback(script, err), 0) end
end

function love.quit()
  local stay = quit()
  if finished and not stay then
    local file = assert(io.open(os.getenv("BOOT_RESULT"), "w"))
    file:write(phase, " ", jit.version, " LÖVE ", (string.format("%d.%d", love.getVersion())))
    file:close()
  end
  return stay
end

function love.errorhandler(message)
  print("GAME ERROR: " .. tostring(message))
  print(debug.traceback())
  return function() return 1 end
end
