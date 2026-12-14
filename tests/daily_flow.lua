-- Synthetic scores exercise the real handoff, award and menu transitions.
return function(app, capture, step, press)
  local U = require("src.util")
  local Shop = require("src.shop")
  local day = "20280301"
  function app:daily_key() return day end
  local function profile() return U.serialize({app.career, app.scores, app.logbook}) end
  local function key(k)
    love.keypressed(k); step(1); love.keyreleased(k); step(1)
  end
  local function screen(name, wanted, hidden)
    local G = love.graphics
    local p, pf = G.print, G.printf
    local lines = {}
    local function add(text) lines[#lines+1] = tostring(text) end
    G.print, G.printf = add, add
    love.draw()
    G.print, G.printf = p, pf
    capture("daily_" .. name)
    local text = table.concat(lines, "\n")
    for _, s in ipairs(wanted) do assert(text:find(s,1,true), "missing " .. s) end
    for _, s in ipairs(hidden or {}) do assert(not text:find(s,1,true), "revealed " .. s) end
  end
  local function finish(score, button)
    local r = app.scene
    assert(r.daily_key and r.match.state == "brief")
    local clock = r.world.time
    step(10)
    assert(r.world.time == clock, "handoff waiting time changed the event")
    press(button or "a")
    assert(r.match.state == "live")
    r.match.stage_points, r.match.hits = score, score > 0 and 4 or 0
    r:end_stage("complete")
    step(2)
    assert(r.match.state == "done")
    return r
  end

  for _ = 1, 3 do press("dpdown") end
  press("a")
  screen("entry", {"Today's Challenge", "Local Cup"})
  press("a")
  assert(app.scene.screen == "daily" and app.scene.tab == 1)
  key("right")
  screen("empty", {"Your first result goes here", "Enter Today"})
  key("down"); key("return")
  assert(app.scene.tab == 1)
  press("b")
  assert(app.scene.page == "Challenges" and app.scene.sel == 1)
  press("a"); press("a")
  local first = finish(33)
  screen("choice", {"Solo results", "Hand to player two"}, {"33", "4 / 6"})
  press("a")
  assert(app.scene.screen == "daily_result" and app:points() == 33)
  assert(Shop.cash(app) == 33 * Shop.PER_POINT)
  first:finish_match()
  assert(#app.career.daily.runs[day] == 1 and app:points() == 33)
  for _, score in ipairs({37,43,51}) do
    key("g")
    assert(app.scene.daily_key == day)
    finish(score)
    press("a")
  end
  screen("best", {"New daily best", "51 pts", "(+8)", "Previous    43", "1 day"})
  assert(app:points() == 33 and app.career.daily.streak == 1)
  press("y"); finish(40); press("a")
  screen("lower", {"Best    51 pts", "Previous    51"}, {"New daily best"})
  press("b"); press("dpright")
  local recent = app.scene.rows[1]
  assert(recent.best == 51 and recent.latest == 40 and table.concat(recent.scores, ",") == "33,37,43,51,40")
  screen("scores", {"Score history", "01 Mar 2028", "Latest    40 pts"})

  -- Old profiles have at most a best and one known prior attempt.
  app.career.daily = {best = {[day]=0}, last=day, streak=4}
  assert(app:save())
  app:load_save(); app:go_daily(2)
  screen("legacy", {"Only the best score was saved."})
  press("a"); press("a"); finish(9); press("a")
  assert(app:points() == 33 and app.scene.prior_best == 0 and not app.scene.previous)
  press("y")
  -- The original guest game records the owner only, even after midnight.
  finish(42)
  day = "20280302"
  press("x")
  assert(app.scene.daily_key == "20280301" and app.scene.first_player.score == 42)
  local saved = profile()
  finish(53)
  screen("guest", {"Reveal scores"}, {"42", "53", "career points"})
  press("a")
  screen("guest_scores", {"Daily results","42 pts","53 pts"}, {"career points"})
  assert(profile() == saved)
  press("x")
  assert(app.scene.screen == "daily" and app.scene.tab == 3)
  screen("cup", {"Local Cup", "02 Mar 2028", "01 Mar 2028", "29 Feb 2028"})
  press("a")
  local cup = app.scene.cup
  day = "20280303"
  for n, scores in ipairs({{49,44},{37,45},{51,46}}) do
    local starter = n == 2 and 2 or 1
    assert(app.scene.cup == cup and cup.round == n and cup.player == starter)
    local one = finish(scores[starter])
    local hidden = {tostring(scores[1]),tostring(scores[2]),"4 / 6 hits"}
    screen("pass" .. n, {"Pass the handheld","Player " .. (3-starter) .. " ready"}, hidden)
    press("x")
    assert(app.scene == one, "ordinary guest handoff triggered inside Cup")
    press("a")
    assert(app.scene.daily_key == one.daily_key and app.scene.venue == one.venue)
    assert(cup.player == 3-starter and not cup.rounds[n])
    finish(scores[3-starter])
    screen("ready" .. n, {"Reveal scores"}, hidden)
    press("a")
    assert(app.scene.screen == "cup_result" and cup.rounds[n].scores[1] == scores[1])
    assert(profile() == saved, "friendly changed the saved career")
    if n < 3 then press("a") end
  end
  screen("champion", {"Player 1 wins the cup","51 pts","46 pts","Rematch"})
  assert(cup.winner == 1 and cup.wins[1] == 2 and cup.wins[2] == 1)
  press("a")
  assert(app.scene.cup ~= cup and app.scene.cup.keys[1] == "20280302")
  finish(17); press("a"); press("b")
  assert(app.scene.tab == 3 and profile() == saved)
  press("a"); press("a"); press("start"); press("dpup"); press("a")
  assert(app.scene.tab == 3 and profile() == saved, "leaving a live cup affected career")
  app.settings.swap_ab = true; app:apply_settings()
  press("b")
  for round = 1, 2 do
    for _ = 1, 2 do
      finish(app.scene.cup.player == 2 and 9 or 0, "b")
      press("b")
    end
    if round == 1 then press("b") end
  end
  screen("early", {"Player 2 wins the cup", "B Rematch", "A Local Cup"})
  press("a")
  app:load_save()
  assert(profile() == saved and #app.career.daily.runs["20280301"] == 2)
  print("Daily flow checks passed")
end
