-- Tab jumps are shortcuts only. The original flat list, locks and
-- button mapping must still work from the illustrated menus.
return function(app, screen, step, press)
  local Menu = require("src.menu")
  local D = require("src.data")
  local U = require("src.util")
  local function key(k)
    love.keypressed(k); step(1); love.keyreleased(k); step(1)
  end
  local function has(text, phrase) assert(text:find(phrase, 1, true), "missing " .. phrase) end
  local title = screen("play")
  has(title, "Campaign")
  has(title, "A Start")
  has(title, "X Quick start")
  has(title, '"src":[0,288,154,24]')
  press("dpdown")
  local range = screen("range_day")
  has(range, "A Quick start")
  has(range, "X Customize")
  for i = 1, 6 do press("dpdown") end
  assert(app.scene.sel == 8)
  local day = screen("daily")
  has(day, D.venues[tonumber(app:daily_key()) % #D.venues + 1].name)
  press("dpright")
  assert(app.scene.sel == 9)
  has(screen("clubhouse"), "Logbook")
  press("dpdown")
  press("dpright")
  assert(app.scene.sel == 12)
  has(screen("system"), "Settings")
  press("dpright")
  assert(app.scene.sel == 8, "remember Play focus")
  key("right")
  assert(app.scene.sel == 10, "remember Clubhouse focus")
  has(screen("keyboard"), "Enter Select")
  key("right"); key("return")
  local menu = app.scene
  assert(menu.screen == "settings" and menu.sel == 1)
  local prefs = U.serialize(app.settings)
  has(screen("feedback"), "Q / E Page")
  key("e")
  assert(menu.sel == 7)
  has(screen("rules"), "Career locks")
  press("rightshoulder")
  assert(menu.sel == 13)
  has(screen("preferences"), "L1 / R1 Page")
  press("rightshoulder"); press("dpup")
  assert(menu.sel == #Menu.SETTINGS + 1)
  press("leftshoulder")
  assert(menu.sel == 7 and prefs == U.serialize(app.settings))
  press("b")
  assert(app.scene.screen == "title")

  -- Check every venue strip, both match formats and the blocked action.
  local ids = { prairie = 0, canyon = 72, desert = 144, alpine = 216 }
  for _, units in ipairs({ "yd_mil", "m_mil" }) do
    app.settings.units = units
    app:apply_settings()
    local venues = Menu.new(app, "venue", {mode = "match"})
    app:set_scene(venues)
    for i, v in ipairs(D.venues) do
      assert(venues.sel == i)
      local text = screen(v.id .. "_" .. units)
      has(text, '"src":[0,' .. ids[v.id] .. ',320,72]')
      has(text, '"filter":"nearest"')
      has(text, "Best score")
      if v.id == "canyon" and units == "yd_mil" then has(text, "out to 1650 yd") end
      if app:unlocked(v) then has(text, "A Start")
      else
        has(text, "more career")
        assert(not text:find("A Start", 1, true))
        press("a")
        assert(app.scene == venues and app.settings.venue == "prairie")
      end
      press("dpleft")
      has(screen(v.id .. "_course_" .. units), "Best hits")
      press("dpright"); press("dpdown")
    end
  end

  local menu2 = Menu.new(app, "challenges")
  app:set_scene(menu2)
  app.career.badges["ch_" .. D.challenges[1].id] = true
  has(screen("challenge_badge"), "DONE")
  local seen_lock = false
  for i = 2, #D.challenges do
    press("dpdown")
    local text = screen("challenge_" .. i)
    if text:find("Needs ", 1, true) then
      seen_lock = true
      press("a")
      assert(app.scene == menu2)
    end
  end
  assert(seen_lock)
  press("dpdown")
  has(screen("badges"), "Records and badges")
  press("a")
  assert(app.scene.screen == "records")
  press("b")
  assert(app.scene.screen == "challenges")
  print("illustrated menu checks passed")
end
