-- One check for each bug fixed in 0.31.1. Each runs on its own, so a broken
-- one does not hide the rest.
return function(app, capture, step, press, tools)
  local files, aim_at = tools.files, tools.aim_at
  local B, U, D = require("ob.ballistics"), require("src.util"), require("src.data")
  local S, Net, Season = require("src.shot"), require("src.net"), require("src.season")
  local Range, Menu, World = require("src.range"), require("src.menu"), require("src.world")
  local DT, MPH = 1 / 30, B.MPS_PER_MPH
  local failed = 0
  local function check(ok, text)
    print((ok and "ok:   " or "FAIL: ") .. text)
    if not ok then failed = failed + 1 end
  end
  local function group(name, f)
    local ok, err = xpcall(f, debug.traceback)
    if not ok then check(false, name .. " stopped: " .. tostring(err)) end
    app.settings_return = nil
    app.settings.units, app.settings.spin = "yd_mil", true
    app:apply_settings()
    app:go_title()
  end
  local function venue(id) return D.venue_by_id(id) end
  local function start(mode, extra, rifle, where)
    app:start_range(mode, rifle or D.rifle_by_id("308"), venue(where or "prairie"), extra or { seed = 5 })
    return app.scene
  end
  local function texts(scene)
    local out, G = {}, love.graphics
    local print_, printf_ = G.print, G.printf
    G.print = function(t, ...) out[#out + 1] = tostring(t); return print_(t, ...) end
    G.printf = function(t, ...) out[#out + 1] = tostring(t); return printf_(t, ...) end
    scene:draw()
    G.print, G.printf = print_, printf_
    return table.concat(out, "\n")
  end
  -- Two linked games: the host's and the guest's sessions.
  local function linked(mode)
    local hub = Net.hub()
    local a = Net.new(hub:endpoint("a"), "host", "0001", "Host", { seed = 321, rifle = "308", venue = "prairie", mode = mode, swap = false })
    local b = Net.new(hub:endpoint("b"), "join", "0001", "Guest")
    for _ = 1, 10 do a:update(0.1); b:update(0.1) end
    a:start()
    for _ = 1, 10 do a:update(0.1); b:update(0.1) end
    return a, b, hub
  end
  local function versus(sess)
    return Range.new({ app = app, mode = "versus", rifle = D.rifle_by_id("308"), venue = venue("prairie"), seed = 321, versus = sess })
  end
  local function open_settings()
    press("start")
    app.scene.pause.sel = 4
    press("a")
    assert(app.scene.screen == "settings")
  end
  app.settings.career_locks, app.settings.sway, app.settings.slowmo = false, "off", "off"

  group("slow bullets", function()
    local rifles = {}
    for _, p in ipairs(D.rifles) do rifles[#rifles + 1] = p end
    local function custom(id, changes)
      local p = {}
      for k, v in pairs(D.rifle_by_id(id)) do p[k] = v end
      for k, v in pairs(changes) do p[k] = v end
      rifles[#rifles + 1] = p
    end
    custom("22lr", { id = "slow22", name = "slow .22", mv = 950 })
    custom("308", { id = "brick", name = "low BC .308", bc = 0.1, drag = "G7" })
    for _, p in ipairs(rifles) do
      local lost, shots, near = {}, 0, 0
      for _, v in ipairs(D.venues) do
        local r = start("range", { seed = 5 }, p, v.id)
        r.rifle.precision, r.rifle.mv_sd = 0, 0
        r.world.zone_state = function() return 0, 0, 0, 0, 0 end
        r.world:update_wind(0)
        for i, tg in ipairs(r.world.targets) do
          aim_at(r, tg)
          local sol = S.solve(r.rifle, r.world, r.settings, tg.dist, r.pitch, 0, 0, r.yaw)
          local dial = { e = sol and sol.elev or 0, w = sol and sol.drift or 0 }
          local res = S.fire(r.rifle, r.world, r.settings, { yaw = r.yaw, pitch = r.pitch }, dial, U.rng(1), tg)
          shots = shots + 1
          if not res.impact then lost[#lost + 1] = v.id .. " T" .. i end
          if i == 1 and res.impact and res.impact.kind == "target" then near = near + 1 end
        end
      end
      check(#lost == 0, string.format("%s: every shot lands somewhere (%d of %d vanish%s)", p.name, #lost, shots,
        #lost > 0 and ", first " .. lost[1] or ""))
      check(near == #D.venues, string.format("%s: hits the nearest plate at every venue (%d of %d)", p.name, near, #D.venues))
    end
  end)

  group("settings during Wi-Fi play", function()
    local a, b = linked("score")
    local other = versus(b)
    local mine = start("versus", { seed = 321, versus = a })
    open_settings()
    for _ = 1, 20 * 30 do love.update(DT); other:update(DT) end
    check(b.state ~= "lost" and a.state ~= "lost", "20 s in Settings keeps the other player linked (" .. b.state .. ")")
    love.focus(false)
    for _ = 1, 20 * 30 do love.update(DT); other:update(DT) end
    love.focus(true)
    check(b.state ~= "lost", "so does losing the window focus there (" .. b.state .. ")")
    press("b")
    check(app.scene == mine, "closing Settings goes back to the match")
  end)

  group("final scorecard", function()
    local function play(r, points)
      for i = 1, #r.match.stages do
        press("a")
        r.match.stage_points, r.match.stage_hits = points, points
        r:end_stage("complete")
        if i < #r.match.stages then press("a") end
      end
      assert(r.match.state == "done" and r.match.i == #r.match.stages)
    end
    local function quit_menu() press("start"); press("dpup"); press("a") end
    app.scores = {}
    local before = app:points()
    play(start("match"), 10)
    quit_menu()
    local want = 10 * #D.matches.prairie
    check(app:best_score("prairie", "308") == want and app:points() - before == want and app.scene.screen == "title",
      "quitting from the last scorecard keeps the match")
    play(start("prs"), 3)
    before = app:points()
    love.quit()
    love.quit()
    check(app:best_prs("prairie", "308") and app:points() - before == 2 * app:best_prs("prairie", "308"),
      "closing the game there keeps a PRS course, once")
    app:go_title()
    app.scores = {}
    local r = start("match")
    press("a"); r.match.stage_points = 10; r:end_stage("complete")
    quit_menu()
    check(app:best_score("prairie", "308") == nil, "an unfinished match still does not count")
    -- A campaign mission shows its result instead of dropping it.
    app.career.campaign = { 5, 6, 20 }
    app:go_campaign(4)
    press("a")
    play(app.scene, 5)
    quit_menu()
    check(app.scene.screen == "campaign_result" and app.scene.receipt.points == 5 * #D.matches.prairie, "a finished campaign match keeps its result")
    app.career.campaign = { 5 }
    app:go_campaign(2)
    press("a")
    app.scene.drill.state, app.scene.drill.points = "done", 8
    quit_menu()
    check(app.scene.screen == "campaign_result" and app.scene.receipt.points == 8, "and so does a finished campaign drill")
    app.career.campaign = nil
  end)

  group("season", function()
    local function event()
      app.career.season = nil
      app:new_season("308")
      app:start_season_event()
      press("a")
      assert(app.scene:season_open())
      return app.scene
    end
    local r = event()
    r.match.stage_points = 12
    love.quit()
    local s = app.career.season
    check(#s.results == 1 and s.results[1].you == 12 and not s.open, "closing the game ends the season event with its score")
    -- The power goes: nothing runs, only the save file is left.
    r = event()
    local rivals = r.rivals
    r.match.stage_points = 7
    r:season_mark()
    app.scene = Menu.new(app, "title")
    app:load_save()
    s = app.career.season
    check(#s.results == 1 and s.results[1].you == 7 and not s.open, "so does losing power in the middle of it")
    local same = true
    for i, v in ipairs(rivals) do same = same and s.results[1].r[i] == v end
    check(same, "against the same rivals")
    app:load_save()
    check(#app.career.season.results == 1, "and it counts once")
    r = event()
    r.match.stage_points = 9
    press("start"); press("dpup"); press("a")
    app:load_save()
    check(#app.career.season.results == 1 and app.career.season.results[1].you == 9, "leaving by the menu works as before")
    check(Season.sanitize({ rifle = "308", seed = 1, results = {}, open = { k = 99, you = 1, r = {} } }).open == nil, "a bad mark in a save is dropped")
  end)

  group("sleep", function()
    start("range")
    app.career.counts.hits = 777
    local writes, write = 0, love.filesystem.write
    love.filesystem.write = function(...) writes = writes + 1; return write(...) end
    love.focus(false)
    local once = writes
    love.visible(false)
    love.filesystem.write = write
    love.visible(true); love.focus(true)
    check(once > 0 and files["openrange.sav"]:find("777") ~= nil, "progress is saved when the device goes to sleep")
    check(writes == once, "once, however many ways it says so")
  end)

  group("settings mid-stage", function()
    local r = start("match")
    press("a"); step(10)
    open_settings()
    press("b")
    local left = r.match.time_left
    step(30)
    check(app.scene == r and r.pause and r.match.time_left == left, "closing Settings returns to the pause menu, clock stopped")
  end)

  group("calculator", function()
    local r = start("range")
    press("y")
    r.calc.range = 1000 * B.M_PER_YD
    r:calc_solve()
    open_settings()
    app.settings.spin = false
    press("b")
    local shown = r.calc.sol.drift
    r:calc_solve()
    check(r.overlay == "calc" and shown == r.calc.sol.drift, "an open calculator follows a changed setting")
  end)

  group("paused duel", function()
    local a, b = linked("duel")
    local host, guest = versus(a), versus(b)
    host.match.state, guest.match.state = "live", "live"
    host.pause = { sel = 1 }
    for _ = 1, 30 * 30 do host:update(DT); guest:update(DT) end
    check(math.abs(host.match.time_left - guest.match.time_left) < 0.5, string.format(
      "the round clock runs on while the host is paused (%.0f and %.0f s left)", host.match.time_left, guest.match.time_left))
    for _ = 1, math.ceil((guest.match.time_left + 1) * 30) do host:update(DT); guest:update(DT) end
    check(guest.match.state == "break" and host.match.state == "break", "and the round ends for both")
    for _ = 1, 15 * 30 do host:update(DT); guest:update(DT) end
    check(host.duel.round == 2 and guest.duel.round == 2, "and the next one starts for both")
  end)

  group("third device", function()
    local a, _, hub = linked("score")
    local c = Net.new(hub:endpoint("c"), "join", "9999", "Someone else")
    for _ = 1, 300 do a:update(0.1); c:update(0.1) end
    check(a.state == "lost", "a third device searching nearby does not hide a lost player (" .. a.state .. ")")
  end)

  group("walkers", function()
    local w, tg
    for seed = 1, 9 do
      w = World.new(venue("alpine"), seed)
      for _, t in ipairs(w.targets) do if t.motion then tg = t end end
      if tg then break end
    end
    local rifle = S.make_rifle(D.rifle_by_id("308"))
    S.zero(rifle, w, app.settings)
    rifle.precision, rifle.mv_sd = 0, 0
    local worst, rise, split = 0, 0, 0
    for k = 1, 40 do
      w:update(0.8)
      local yaw, pitch = math.atan(tg.z / tg.x), math.atan(tg.y / math.sqrt(tg.x ^ 2 + tg.z ^ 2))
      local sol = S.solve(rifle, w, app.settings, tg.dist, pitch, 0, 0, yaw)
      local res = S.fire(rifle, w, app.settings, { yaw = yaw, pitch = pitch }, { e = sol.elev, w = sol.drift }, U.rng(k), tg)
      local pt
      for _, p in ipairs(res.flight) do if p.range == res.call.rho then pt = p end end
      local x, z = w:target_pos(tg, w.time + pt.t)
      local y = w:ground(x, z) + tg.yoff + tg.h / 2
      rise = math.max(rise, math.abs(y - tg.y))
      worst = math.max(worst, math.abs(res.call.up * res.call.rho / 1000 - (pt.y - y)))
      local an = S.analyze(rifle, w, app.settings, res)
      for _, row in ipairs(an.rows) do
        if row.key == "move" then split = math.max(split, math.abs(row.v * an.rho / 1000 + (y - tg.y))) end
      end
    end
    check(rise > 0.05 and worst < 1e-6, string.format(
      "a walker is scored at the height it has when the bullet arrives (moves %.0f cm, off by %.1f cm)", rise * 100, worst * 100))
    check(split < 1e-6, "and the debrief puts that under the target's movement")
  end)

  group("deleted rifles", function()
    app.custom = {}
    app.logbook = { { t = 1, rifle = "custom9", venue = "prairie", mode = "range", pos = "prone", shot = 1, hit = true, rng = 500 } }
    local t = texts(Menu.new(app, "logbook"))
    check(t:find("Deleted rifle") and not t:find("Creedmoor"), "a deleted rifle is not listed as a 6.5 Creedmoor")
    check(t:find("Deleted rifles%s+1 / 1"), "and its shots stay in the totals")
    app.logbook = {}
  end)

  group("metric", function()
    app.settings.units = "m_mil"; app:apply_settings()
    app.career.records = { longest_any = 1000, call_err = 2, longest = { ["308"] = 1000 } }
    app.logbook = {}
    for i = 1, 5 do
      app.logbook[i] = { t = 1, rifle = "308", venue = "prairie", mode = "range", pos = "prone", shot = i, hit = true, rng = 1000,
        up = 0.1, right = 0.1, eff = 10, call = 12 }
    end
    local function clean(name, text)
      local bad = text:match("[^\n]*%d %f[%a]yd%f[%A][^\n]*") or text:match("[^\n]*%f[%a]mph%f[%A][^\n]*")
      -- Muzzle speed and energy in both units at once are fine.
      for line in text:gmatch("[^\n]+") do
        if (line:find("fps") and not line:find("m/s")) or (line:find("ft%-lb") and not line:find(" J")) then bad = bad or line end
      end
      check(not bad, name .. " is metric" .. (bad and ": " .. bad or ""))
    end
    for _, screen in ipairs({ "venue", "records", "logbook" }) do
      clean(screen .. " screen", texts(Menu.new(app, screen, { mode = "range" })))
    end
    local log = texts(Menu.new(app, "logbook"))
    check(log:find("914") and log:find("%+4%.5"), "logbook distances and winds are converted, not just relabelled")
    app.custom = {}
    app:set_scene(Menu.new(app, "workshop"))
    press("a")
    for sel = 1, 12 do app.scene.sel = sel; clean("builder row " .. sel, texts(app.scene)) end
    app:go_title()
    local r = start("drill")
    r.drill.errs, r.drill.strength = { 3 }, { 3 }
    clean("wind drill", texts(r))
    r.drill.state, r.drill.mean_err = "done", 3
    clean("wind drill result", texts(r))
    r = start("range")
    r.stats.calls = { { err = 3 * MPH, strength = 3 * MPH } }
    r.pause = { sel = 3, view = "summary" }
    clean("session summary", texts(r))
    r.pause, r.overlay = nil, "dope"
    clean("DOPE card", texts(r))
    r.overlay = "calc"; r:calc_open()
    clean("calculator", texts(r))
    app.career.records = {}
    app:note_hit(r, { dist = 300, kind = "plate" })
    check(app:note_hit(r, { dist = 500, kind = "plate" }):find("500 m"), "the longest hit message is metric")
  end)

  group("spotter picture", function()
    local _, b = linked("spotter")
    local spot = require("src.spot").new(app, b, venue("prairie"), D.rifle_by_id("308"))
    local G, box = love.graphics, nil
    local size, scissor = G.getDimensions, G.setScissor
    G.getDimensions = function() return 1280, 720 end
    G.setScissor = function(x, y, w, h) if x then box = { x, y, w, h } end end
    local panel, rect = nil, G.rectangle
    app.scene = spot
    local grid = spot.draw_grid
    spot.draw_grid = function(self, x, y, w, h) panel = { x, y, w, h }; return grid(self, x, y, w, h) end
    love.draw()
    G.getDimensions, G.setScissor, G.rectangle = size, scissor, rect
    -- 720 / 480 = 1.5 times the size, with 160 px of black on each side.
    local ok = box and math.abs(box[1] - (160 + (panel[1] + 2) * 1.5)) < 0.01 and math.abs(box[2] - (panel[2] + 2) * 1.5) < 0.01
      and math.abs(box[3] - (panel[3] - 4) * 1.5) < 0.01 and math.abs(box[4] - (panel[4] - 4) * 1.5) < 0.01
    check(ok, "the spotter's view is clipped where it is drawn on a 1280x720 screen")
  end)

  print(failed == 0 and "regression checks passed" or failed .. " checks FAILED")
end
