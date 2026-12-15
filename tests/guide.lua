-- Check the six main choices, nested navigation, locks and button mapping.
return function(app, screen, step, press)
  local Menu = require("src.menu")
  local D = require("src.data")
  local U = require("src.util")
  local function key(k)
    love.keypressed(k); step(1); love.keyreleased(k); step(1)
  end
  local function has(text, phrase) assert(text:find(phrase, 1, true), "missing " .. phrase) end
  local title = screen("play")
  local function tap(...)
    for _,button in ipairs({...}) do press(button) end
  end
  local function at(page, row)
    assert(app.scene.screen=="title" and app.scene.page==page and app.scene.sel==row, tostring(page))
  end
  assert(app.scene:count()==6)
  for _,name in ipairs({"Start Campaign", "Range Day", "Competition", "Challenges", "Clubhouse",
      "Settings", "A Select", "B Quit", "Mission 1 of 16", '"src":[0,288,154,24]'}) do has(title, name) end
  for _,name in ipairs({"Tour", "X Quick start", "Wind Drill", "Season", "System", "Rookie"}) do
    assert(not title:find(name,1,true))
  end
  has(title, "X Quick Play")
  tap("y","dpleft","dpright"); at(nil,1)
  tap("dpdown","a"); at("Range Day",1)
  has(screen("range_day"), "Quick Start")
  tap("dpup","a"); assert(app.scene.opts.mode=="drill")
  press("b"); at("Range Day",3)
  tap("b","dpdown","a"); at("Competition",1)
  has(screen("competition"), "Quick Match")
  tap("a","b"); at("Competition",1)
  for i=2,3 do
    tap("dpdown","a")
    assert(app.scene.opts.mode=="match" and (not not app.scene.opts.prs)==(i==3))
    press("a")
    assert(app.scene.screen=="venue")
    has(screen("format"..i), i==3 and "Best hits" or "Best score")
    tap("b","b"); at("Competition",i)
  end
  tap("dpdown","a"); at("Multiplayer",1)
  tap("a"); assert(app.scene.tab==3)
  tap("b","dpdown","a"); assert(app.scene.screen=="versus")
  tap("b"); at("Multiplayer",2)
  tap("b"); at("Competition",4)
  tap("b","dpdown","a"); at("Challenges",1)
  has(screen("challenges"), "Skill Challenges")
  tap("dpdown","a"); assert(app.scene.screen=="challenges")
  tap("b","dpdown","a"); assert(app.scene.opts.mode=="field")
  tap("b","dpdown","a"); assert(app.scene.tab==3)
  tap("b","b","dpdown","a"); at("Clubhouse",1)
  has(screen("clubhouse"), "Logbook")
  for i, name in ipairs({"workshop","logbook","records","postcards"}) do
    press("a"); assert(app.scene.screen==name)
    press("b"); at("Clubhouse",i)
    press("dpdown")
  end
  key("backspace"); at(nil,5)
  has(screen("keyboard"), "Enter Select")
  key("down"); key("return")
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
  at(nil,6)
  app.career.campaign={1,5}
  app:go_title()
  local returning=screen("returning")
  has(returning,"Continue Campaign")
  has(returning,"Mission 3 of 16")
  for i,m in ipairs(require("src.campaign").missions) do app.career.campaign[i]=m.marks[3] end
  app:go_title()
  has(screen("completed"),"Replay Campaign")
  app.career.campaign=nil
  app:go_title()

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
  assert(menu2.sel==1, "skill challenges wrap without extra menus")
  print("illustrated menu checks passed")
end
