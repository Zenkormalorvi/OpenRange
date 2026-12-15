-- Use the real title, stage clock, profile and pass-and-play scenes, with
-- synthetic points so scoring is independent of the input device and venue.
return function(app, capture, step, press)
  local U = require("src.util")
  local Arcade = require("src.arcade")
  local today = "20280305" -- Sunday of the week with leap day
  function app:daily_key() return today end
  local function serial() return U.serialize({app.career,app.scores,app.logbook}) end
  local function stage()
    local r = app.scene
    assert(r.arcade and r.guest and r.match.state == "live")
    local st = r.match.stages[1]
    assert(st.time >= 60 and st.time <= 90 and #st.seq == r.arcade.event.rounds)
    return r, table.concat(st.seq, ",") .. "/" .. r.arcade.event.key .. "/" .. r.venue.id
  end
  local function finish(score, expected)
    local r = stage()
    r.match.stage_points = score
    r:end_stage("complete")
    love.focus(false)
    assert(not r.pause, "finished turn entered pause instead of handing off")
    love.draw() -- the one frame before the next update must also be private
    love.focus(true)
    step(2)
    assert(app.scene.screen == expected, tostring(app.scene.screen))
    assert(Arcade.tick(r) and app.scene.screen == expected, "second finish changed scene")
    return app.scene
  end

  press("x")
  local r, course = stage()
  assert(r.arcade.week.monday=="20280228" and r.arcade.week.events[2].key=="20280229")
  capture("arcade_live")
  r.match.time_left, r.match.stage_points = 48, 3
  step(1)
  local result = finish(12,"arcade_result")
  assert(result.prize == 2 and app:points() == 2 and result.week.wins == 1)
  assert(app.career.daily.last == nil and not next(app.scores) and #app.logbook == 0)
  capture("arcade_solo")
  today = "20280306"
  press("a")
  local again, course2 = stage()
  assert(course == course2 and again.arcade.best.score == 12 and again.arcade.ghost == 0)
  again.match.time_left = 47
  step(1)
  assert(again.arcade.ghost==12)
  capture("arcade_ghost")
  result = finish(13,"arcade_result")
  assert(result.prize==0 and result.record and app:points()==2)
  press("dpleft")
  capture("arcade_pick")
  press("a")
  assert(finish(11,"arcade_result").prize==2)
  press("dpleft"); press("a")
  local cup = finish(11,"arcade_result")
  assert(cup.champion and cup.prize==10 and app:points()==14 and app.career.arcade.cups==1)
  assert(app.career.clubroom.dates.weekly == today)
  capture("arcade_cup")
  today = "20280305"
  press("b")
  app:load_save()
  press("x")
  assert(app.scene.arcade.best.score == 13)
  assert(finish(14, "arcade_result").prize==0 and app:points()==14)

  local saved = serial()
  press("x")
  assert(app.scene.screen=="arcade_ready" and app.scene.duo.player==1)
  capture("arcade_ready")
  press("a")
  local a, route = stage()
  assert(a.arcade.duo.player==1 and not a.arcade.best)
  local handoff = finish(14, "arcade_ready")
  assert(handoff.duo.player==2 and not handoff.scores)
  capture("arcade_handoff")
  step(200); press("a")
  local b, route2 = stage()
  assert(route == route2 and not b.arcade.best and b.arcade.duo.player==2)
  assert(b.match.time_left > b.arcade.event.seconds-1)
  local reveal = finish(15,"arcade_reveal")
  assert(not reveal.scores)
  capture("arcade_reveal")
  press("a")
  assert(reveal.scores[1]==14 and reveal.scores[2]==15)
  capture("arcade_pair")
  press("a")
  assert(app.scene.duo.player==2)
  press("a")
  local timed = stage()
  timed.match.time_left, timed.match.stage_points = 0.01, 3
  press("start",1)
  assert(not timed.pause and app.scene.screen=="arcade_ready" and not app.scene.scores)
  press("a")
  finish(3,"arcade_reveal")
  press("a")
  assert(app.scene.scores[1]==3 and app.scene.scores[2]==3 and serial()==saved)
  press("b")
  -- The separate Multiplayer entry should leave the title stack intact.
  press("dpdown"); press("dpdown"); press("a")
  press("dpup"); press("a"); press("dpup"); press("a")
  assert(app.scene.screen=="arcade_ready")
  press("b")
  assert(app.scene.page=="Multiplayer" and app.scene.sel==3 and serial()==saved)
  app:go_title()

  -- A rolled-back clock cannot pay for the same days a second time.
  today = "20280304"
  press("x")
  assert(finish(17,"arcade_result").week.practice and serial()==saved)
  press("b")
  today = "20280306"
  press("x")
  local monday = stage()
  monday.match.time_left = 0.01
  step(2)
  assert(app.scene.screen=="arcade_result" and app.scene.score==0)
  assert(app.career.arcade.cups==1 and not app.career.arcade.days[2])
  press("a")
  assert(finish(10,"arcade_result").prize==2)
  press("b")
  app.career.arcade.days[1].pace = {{"bad",1}}
  press("x")
  assert(not app.scene.arcade.best.pace and finish(12,"arcade_result").prize==0)
  print("Quick Play, weekly rewards, ghost, midnight and two-player rematches passed")
end
