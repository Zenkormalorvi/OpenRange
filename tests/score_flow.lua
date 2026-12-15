-- Use predetermined successful outcomes to isolate the clock and UI from
-- randomness. All scoring, profile, Logbook and input paths are real.
return function(app, capture, step, press)
  local D = require("src.data")
  local Shot = require("src.shot")
  local function attempt(r, seconds)
    local t = r:called_target() or r.world.targets[1]
    local original = Shot.fire
    Shot.fire = function()
      return { flight = {}, tof = seconds, impact = {
        kind = "target", target = t, counts = true, x = t.x, y = t.y, z = t.z,
        lat = 0, vert = 0, v = 1,
      } }
    end
    r:fire()
    Shot.fire = original
  end

  -- The very first badge is a real payout on a fresh career.
  app:go_campaign(1)
  press("a")
  local first = app.scene
  attempt(first, 0.05)
  step(4)
  assert(first.hits == 1 and not first.finish_choice, "finish prompt interrupted result")
  step(32)
  assert(first.finish_choice and not first.pause)
  capture("first_day_choice")
  press("a")
  local receipt = app.scene.receipt
  assert(receipt.fresh and receipt.grade == 1 and app:points() == 2)
  assert(receipt.badge and receipt.reward:find("+2 career points", 1, true))
  capture("first_day_reward")

  -- Stay for silver, finish from the existing pause menu and check replay
  -- cannot pay the first badge again.
  press("x")
  first = app.scene
  attempt(first, 0.05)
  step(36)
  assert(first.finish_choice)
  press("b")
  assert(app.scene == first and not first.finish_choice and not first.pause)
  for _ = 2, 3 do
    attempt(first, 0.05)
    step(36)
    assert(not first.finish_choice)
  end
  press("start")
  press("dpup")
  assert(first:pause_items()[first.pause.sel] == "Finish mission")
  press("a")
  receipt = app.scene.receipt
  assert(receipt.grade == 2 and not receipt.badge and not receipt.reward and app:points() == 2)

  app.career.campaign = {3, 0, 0}
  local function timed(fps, view, remaining)
    app.settings.slowmo = view
    app:go_campaign(4)
    press("a")
    press("a")
    local r = app.scene
    local m = r.match
    m.time_left = remaining
    local before = #app.logbook
    attempt(r, 1)
    for _ = 1, fps * 3 do love.update(1 / fps) end
    local expected = remaining >= 1 and 1 or 0
    assert(m.state == "done" and m.reason == "time" and m.time_left == 0)
    assert(m.score == expected * 3 and m.results[1].points == m.score,
      string.format("incorrect score at %d FPS with %s and %.3fs left", fps, view, remaining))
    assert(m.hits == expected and m.results[1].hits == expected and r.hits == expected)
    assert(m.pending == 0 and not r.campaign.pending and #r.flights == 0)
    assert(#app.logbook == before + 1 and app.logbook[before + 1].hit == (expected == 1))
    assert(#r.log == 1 and r.log[1].hit == (expected == 1))
  end
  for _, fps in ipairs({10, 20, 30, 60}) do
    for _, view in ipairs({"slow", "cam", "off"}) do
      timed(fps, view, 1.5)
      timed(fps, view, 1)
      timed(fps, view, 0.999)
    end
  end

  -- A single long frame can include an on-time result and cross the cutoff
  -- with another outstanding. Paused time must affect neither.
  app:start_range("match", D.rifle_by_id("308"), D.venues[1])
  press("a")
  local r = app.scene
  r.match.time_left = 1.02
  attempt(r, 1)
  attempt(r, 1.03)
  r.pause = { sel = 1 }
  love.update(1.2)
  assert(r.match.time_left == 1.02 and r.match.pending == 2)
  r.pause = nil
  love.update(0.95)
  assert(r.match.hits == 0 and r.match.state == "live")
  love.update(0.1)
  assert(r.match.state == "done" and r.match.hits == 1 and r.match.pending == 0)
  assert(app.logbook[#app.logbook-1].hit and not app.logbook[#app.logbook].hit)
  print("First Day rewards and timed scoring checks passed")
end
