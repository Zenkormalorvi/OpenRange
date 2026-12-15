-- Exercise the real menu and award paths with synthetic event totals.
return function(app, capture, step, press)
  local U = require("src.util")
  local Book = require("src.season_book")
  local Season = require("src.season")
  local function key(k)
    love.keypressed(k); step(1); love.keyreleased(k); step(1)
  end
  local function has(name, wanted)
    local G = love.graphics
    local print0, printf0 = G.print, G.printf
    local lines = {}
    local function add(value) lines[#lines+1] = tostring(value) end
    G.print, G.printf = add, add
    love.draw()
    G.print, G.printf = print0, printf0
    capture("season_" .. name)
    local text = table.concat(lines, "\n")
    for _, label in ipairs(wanted) do assert(text:find(label, 1, true), "missing " .. label) end
  end
  local function finish(k, score, others)
    local scene, s = app.scene, app.career.season
    assert(scene.season == s and scene.event == k)
    local m = scene.match
    scene.rivals = others
    for i = 1, #m.stages do
      assert(m.state == "brief")
      press("a")
      assert(m.state == "live" and scene.previous_result == nil)
      m.stage_points = score / #m.stages
      m.stage_hits = #m.stages == 3 and m.stage_points or 5
      scene:end_stage("complete")
      press("a")
    end
    local result = app.scene
    assert(result.screen == "season_result" and result.k == k and result.season == s)
    assert(#s.results == k and s.results[k].you == score)
    return result
  end

  app:new_season(app.settings.rifle)
  app:go_season()
  press("a")
  local opener = finish(1, 85, { 52, 65, 42, 35, 28 })
  assert(opener.story.index == 2 and opener.reward.points == 85)
  has("opener", {"You won the opener", "Dutch Calloway", "+10 season pts", "Canyon Switch", "Y Next event"})
  local profile = U.serialize(app.career)
  key("right")
  has("scorecard", {"Best in the field", "+85 career points", "G Next event"})
  press("dpright")
  has("gazette", {"The Range Gazette", "Dutch Calloway", "Canyon Switch"})
  press("dpright"); press("a")
  assert(app.scene.season_tab == 2 and app.scene.previous_result == opener)
  press("dpright"); press("dpright")
  has("rival", {opener.story.quote, "Your record"})
  for n = 1, 5 do
    press("dpdown")
    assert(app.scene.rival_index == (1+n)%5+1)
  end
  press("x"); press("dpup")
  assert(not app.scene.drop_confirm)
  press("b")
  assert(app.scene == opener)
  press("y")
  assert(app.scene.event == 2 and app.scene.story.quote == opener.story.quote)
  press("b")
  assert(app.scene == opener and U.serialize(app.career) == profile, "browse or preview paid twice")
  key("g")
  local second = finish(2, 65, { 54, 85, 42, 35, 28 })
  assert(second.story.index == 2 and second.story.gap == 0 and second.story.tiebreak == "player")
  has("level", {"Level with Dutch Calloway", "You win the tiebreak."})
  press("y")
  local third = finish(3, 12, {12, 9, 8, 6, 4})
  assert(third.story.earned == 10 and third.story.your_place == 1)
  has("draw", {"Tied for 1st", "12 hits"})
  press("dpright")
  assert(#third.stages == 3)
  has("three_stages", {third.stages[1].name, third.stages[2].name, third.stages[3].name})
  press("b")
  assert(app.scene.screen == "season" and app.scene.season_tab == 1)
  app:load_save()
  app:go_season()
  assert(#app.career.season.results == 3 and #Book.rows(app.career) == 0)
  press("a")
  local fourth = finish(4, 40, {30, 32, 28, 24, 20})
  assert(fourth.story.you.pts == 37)
  press("y")
  finish(5, 50, {30, 35, 29, 28, 22})
  press("y")
  local final = finish(6, 15, {12, 11, 10, 9, 8})
  assert(final.final and app.career.titles == 1 and final.info.bonus == 30)
  has("champion", {"Season champion!", "Y Records"})
  press("dpright")
  has("bonus", {"Season bonus", "Champion badge"})
  press("dpright")
  has("gazette_final", {"The cup is yours!", "Final edition"})
  app.settings.swap_ab = true; app:apply_settings()
  press("y")
  local done = U.serialize(app.career)
  has("records", {"Record book", "B New season", "A Results"})
  press("a")
  assert(app.scene == final)
  press("b")
  assert(app.scene.season_tab == 2)
  press("b"); press("a")
  assert(app.scene.screen == "season" and U.serialize(app.career) == done)
  press("b"); press("b")
  assert(app.career.season.n == 2 and #app.career.season_book == 1)
  app:load_save(); app:go_season()
  press("dpleft")
  has("archive", {"Record book", "1st", "57"})
  press("x"); press("x")
  assert(not app.career.season and #Book.rows(app.career) == 1)
  press("dpleft")
  has("retained", {"Record book", "1st", "57"})
  assert(app.career.titles == 1)
  print("Season flow checks passed")
end
