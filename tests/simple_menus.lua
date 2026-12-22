-- The menus as they ship: Campaign, Range Day, Records and Settings, with
-- every rifle open in Range Day and no way into the modes left out.
return function(app, capture, step, press)
  local C, D, U = require("src.campaign"), require("src.data"), require("src.util")
  local Menu, Modes = require("src.menu"), require("src.modes")
  assert(Modes.all == false, "the older menus are on")
  local gone = { "Season", "Quick Match", "Quick Play", "Daily", "Local Cup", "Wi%-Fi", "Workshop", "Postcard", "Trophy",
    "Clubhouse", "Competition", "Multiplayer", "Skill Challenge", "stamp", "Sponsor", "%$%d", "Exhibition", "exhibition" }
  local function look(name)
    local seen, G = {}, love.graphics
    local print_, printf_ = G.print, G.printf
    G.print = function(t, ...) seen[#seen + 1] = tostring(t); return print_(t, ...) end
    G.printf = function(t, ...) seen[#seen + 1] = tostring(t); return printf_(t, ...) end
    capture(name)
    G.print, G.printf = print_, printf_
    local text = table.concat(seen, "\n")
    for _, word in ipairs(gone) do
      local line = text:match("[^\n]*" .. word .. "[^\n]*")
      assert(not line, name .. " still mentions: " .. tostring(line))
    end
    return text
  end
  local function has(text, phrase) assert(text:find(phrase, 1, true), "missing " .. phrase) end

  -- Title.
  app.career.points = 0
  local title = look("simple_title")
  for _, item in ipairs({ "Start Campaign", "Range Day", "Records", "Settings" }) do has(title, item) end
  assert(app.scene:count() == 4)
  press("x"); assert(app.scene.screen == "title", "X still starts Quick Play")

  -- Range Day: a fresh career can take any rifle.
  press("dpdown"); press("a")
  assert(app.scene.page == "Range Day" and app.scene:count() == 2)
  look("simple_range_day")
  press("dpdown"); press("a")
  local picker = app.scene
  assert(picker.screen == "rifle" and picker.opts.mode == "range")
  for i, r in ipairs(D.rifles) do
    picker.sel = i
    assert(picker:rifle_open(r), r.name .. " is locked")
    assert(not look("simple_rifle_" .. r.id):find("career points", 1, true), r.name .. " shows a lock")
  end
  for i, r in ipairs(D.rifles) do
    app:set_scene(Menu.new(app, "rifle", { mode = "range" }))
    app.scene.sel = i
    press("a"); assert(app.scene.screen == "venue")
    app.scene.sel = 1
    press("a")
    assert(app.scene.mode == "range" and app.scene.preset.id == r.id, r.name .. " did not start")
    look("simple_play_" .. r.id)
    press("start"); press("dpup"); press("a")
    assert(app.scene.screen == "title")
  end
  -- Venues still follow the career.
  app:set_scene(Menu.new(app, "venue", { mode = "range" }))
  app.scene.sel = 2
  has(look("simple_venue_locked"), "more career points")
  press("a"); assert(app.scene.screen == "venue")

  -- Points announce venues, not rifles.
  app:go_title(); app.career_msg = nil
  app:add_points(45, "test")
  assert(app.career_msg.summary:find("1 unlocked") and app.career_msg.text:find("Red Canyon")
    and not app.career_msg.text:find("Creedmoor"))

  -- A rifle built in an older version can still be used, and does not wear
  -- out, as there is no Workshop to fit a new barrel.
  local old = require("src.builder").new_rifle(D.rifle_by_id("65cm"))
  old.id, old.name = "custom1", "Old build"
  app.custom[1] = old
  app:start_range("range", old, D.venues[1], { seed = 4 })
  app.scene:fire()
  assert(not old.rounds or old.rounds == 0)
  app:go_title()

  -- Records.
  press("dpdown"); press("dpdown"); press("a")
  assert(app.scene.page == "Records" and app.scene:count() == 2)
  look("simple_records_page")
  press("a"); assert(app.scene.screen == "logbook"); look("simple_logbook"); press("b")
  press("dpdown"); press("a"); assert(app.scene.screen == "records")
  local list = app.scene:badge_list()
  for i, b in ipairs(list) do
    assert(b.id ~= "duelist" and b.id ~= "daily7" and b.id ~= "champion" and not b.id:find("^wb_"), b.name .. " cannot be earned")
    app.scene.sel = i
    look("simple_records")
  end
  app.career.badges.champion = true
  assert(#Menu.new(app, "records"):badge_list() == #list + 1, "an earned badge is hidden")
  app.career.badges.champion = nil
  press("b"); press("b")
  assert(app.scene.screen == "title" and not app.scene.page)

  -- Settings.
  press("dpdown"); press("a"); assert(app.scene.screen == "settings")
  for i = 1, #Menu.SETTINGS + 1 do app.scene.sel = i; look("simple_settings") end
  press("b")

  -- Every mission page, guide, visit, briefing and result.
  app.career.campaign = {}
  for i, m in ipairs(C.missions) do app.career.campaign[i] = m.marks[1] end
  for i, m in ipairs(C.missions) do
    app:go_campaign(i); look("simple_mission_" .. i)
    app.scene.map = true; look("simple_road_" .. i); app.scene.map = false
    press("x"); look("simple_guide_" .. i)
    press("a"); look("simple_visit_" .. i)
    press("b"); assert(app.scene.screen == "campaign" and app.scene.index == i, "visit " .. i .. " did not come back")
    press("a")
    local r = app.scene
    assert(r.campaign.index == i)
    look("simple_brief_" .. i)
    if r.match then
      press("a"); look("simple_live_" .. i)
      press("start"); look("simple_pause_" .. i); press("b")
      for k = 1, #r.match.stages do
        r.match.stage_points = 6
        r:end_stage("complete")
        if k < #r.match.stages then press("a"); press("a") end
      end
      look("simple_done_" .. i)
      press("a"); assert(app.scene.screen == "campaign_result")
      look("simple_result_" .. i)
    end
  end

  -- Old campaign progress carries over, with any Daily score for mission 3.
  for _, score in ipairs({ 0, 58, 104 }) do
    local kept = C.sanitize({ 1, 3, score, 20, 24 })
    assert(#kept == 5 and kept[3] == score, "older progress was cut short")
  end
  -- Nothing saved for the modes left out is thrown away.
  app.career.season = require("src.season").new("308", 7, 3)
  app.career.shop.cash = 1234
  app.career.daily.best["20280229"] = 12
  app:save(); app:load_save(); app:go_title(); app:save(); app:load_save()
  assert(app.career.season.n == 3 and app.career.shop.cash == 1234 and app.career.daily.best["20280229"] == 12 and #app.custom == 1)
  print("simple menu checks passed")
end
