-- Synthetic totals go through the existing end-of-event path. Exercise the
-- actual controller transitions, payout accounting, save and replay behavior.
return function(app, screen, step, press)
  local Tour = require("src.tour")
  local Play = require("src.tour_play")
  local Shop = require("src.shop")
  local U = require("src.util")
  local function has(text, wanted) assert(text:find(wanted, 1, true), wanted) end
  local function key(k)
    love.keypressed(k); step(1); love.keyreleased(k); step(1)
  end
  local function finish(score)
    local range = app.scene
    assert(range.tour and range.match.state == "brief")
    local m = range.match
    for i = 1, #m.stages do
      press("a")
      assert(m.state == "live")
      m.stage_points = i == 1 and score or 0
      if score > 0 then
        m.stage_hits = #m.stages[i].seq
        m.stage_gongs, m.stage_a = m.stage_hits, m.stage_hits
      end
      range:end_stage("complete")
      press("a")
    end
    assert(app.scene.screen == "tour_result")
    return app.scene
  end

  -- Discoverable on the title and by navigating the Challenges list.
  has(screen("tour_title"), "Y Tour  0 / 12")
  for i = 1, 5 do press("dpdown") end
  press("a"); press("dpup")
  has(screen("tour_entry"), "Tour map")
  press("a")
  assert(app.scene.page == "map")
  press("b")
  key("g")
  has(screen("tour_keyboard"), "Enter View stops")
  key("return")
  key("right")
  local route = app.scene
  assert(route.card == 2 and route.stop == 1)
  has(screen("tour_locked"), "40 more points")
  press("a")
  assert(app.scene == route and not Play.start(app, 2, 1), "locked event started")
  press("dpleft"); press("a"); press("b")
  assert(app.scene.page == "route" and app.scene.stop == 1 and app:points() == 0)
  press("a"); press("a"); press("start")
  app.scene.pause.sel = 5
  press("a")
  assert(app.scene.page == "route" and Tour.snapshot(app).count == 0, "early exit awarded a stamp")

  -- A returning player already holds the first badge and 22 career points.
  app.career.points = 22
  app.career.badges.ch_gongs = true
  app:save(); app:load_save()
  app:go_tour()
  assert(app.scene.stop == 2 and app.scene.data.count == 1)
  press("y")
  local seed = app.scene.challenge_seed
  local missed = finish(0)
  assert(not missed.ok and not missed.action and not missed.fresh and missed.card.count == 1)
  has(screen("tour_missed"), "A Retry")
  press("a")
  assert(app.scene.challenge_seed == seed)
  local result = finish(14)
  assert(result.ok and result.fresh and result.reward.points == 6 and result.reward.money == 6 * Shop.PER_POINT)
  assert(result.next.name == "Walk the Line" and result.progress == "Red Canyon in 12 pts")
  has(screen("tour_cleared"), "Y Next stop")
  local cash = Shop.cash(app)
  press("a")
  local replay = finish(14)
  assert(replay.ok and not replay.fresh and replay.card.count == 2 and not replay.reward)
  assert(app:points() == 28 and Shop.cash(app) == cash, "duplicate challenge payout")
  press("a")
  local lost = finish(0)
  assert(not lost.ok and lost.stop.done and lost.card.count == 2)
  press("b")
  has(screen("tour_partial"), "2 / 12 stamps")
  press("a")
  assert(app.scene.stop == 3)
  press("a")
  local complete = finish(15)
  assert(complete.new_card and complete.action == "Earn points" and app:points() == 38)
  has(screen("tour_postcard"), "Postcard earned")
  press("y")
  local bridge = finish(2)
  assert(bridge.bridge and app:points() == 40 and bridge.next.card == 2)
  assert(Tour.snapshot(app).count == 3)
  press("y")
  assert(app.scene.tour.origin == 2)
  press("b"); press("b")
  assert(app.scene.page == "map" and app.scene.card == 2)
  press("dpup"); press("x")
  assert(app.settings.postcard == "prairie")
  app.settings.postcard = ""
  app:load_save()
  assert(app.settings.postcard == "prairie")
  press("x")
  assert(app.settings.postcard == "")
  app:go_tour(2, 3)
  has(screen("tour_more_points"), "40 more points")
  press("y")
  local short = finish(0)
  assert(short.bridge and short.reward == nil and short.next.card == 2)
  press("b")

  -- Complete the rest in sequence. Test simultaneous career and score
  -- milestones, including an invalid old record that must be replaceable.
  app.career.points = 400
  app.scores["canyon:308"] = "broken"
  app.scores["prs:alpine:308"] = 999
  app.career.badges.ch_zones = "broken"
  app:go_tour()
  press("y")
  for i = 4, 12 do
    local r = app.scene.tour
    local stop = r.card.stops[r.index]
    assert((r.card.index - 1) * 3 + r.index == i)
    local before = app:points()
    local expected = stop.challenge and stop.challenge.reward or stop.threshold * (stop.mode == "prs" and 2 or 1)
    local done = finish(stop.threshold or 10)
    assert(done.ok and done.fresh and done.new_card == (i%3 == 0))
    assert(Tour.snapshot(app).count == i and app:points() == before + expected)
    if i < 12 then assert(done.next); press("y") end
  end
  assert(app.scene.complete and not app.scene.next)
  has(screen("tour_complete"), "Tour complete")
  press("y")
  assert(app.settings.postcard == "desert" and app.scene.page == "map")
  has(screen("tour_full_map"), "4 / 4 postcards")
  local profile = U.serialize(app.career)
  app:load_save(); app:go_title()
  local text = screen("tour_pinned")
  has(text, "Y Tour  12 / 12")
  has(text, '"src":[0,144,320,72]')
  assert(U.serialize(app.career) == profile)
  app.settings.swap_ab = true; app:apply_settings()
  press("y"); press("b")
  assert(app.scene.page == "route")
  press("a"); press("a")
  assert(app.scene.screen == "title")
  print("Tour flow checks passed")
end
