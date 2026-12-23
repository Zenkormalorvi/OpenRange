-- The guided first shot in Ten Rounds, played by someone who only does what
-- it says, and the fixes that shipped with it.
return function(app, capture, step, press, tools)
  local Coach, C, D = require("src.coach"), require("src.campaign"), require("src.data")
  local B, S, U, I = require("ob.ballistics"), require("src.shot"), require("src.util"), require("src.input")
  local function begin()
    app:go_campaign(2)
    press("a")
    return app.scene
  end
  -- A steady hand on the stick: puts the line of sight where it is asked to.
  local function aim(r, tg)
    r.yaw = math.atan(tg.z / tg.x) - (r.sway_x or 0) / 1000
    r.pitch = math.atan(tg.y / math.sqrt(tg.x ^ 2 + tg.z ^ 2)) - (r.sway_y or 0) / 1000
  end
  local function dial(r, want)
    local e_dir, e, w_dir, w = want:match("set the scope to ([UD]) (%d+%.%d) and ([RL]) (%d+%.%d)")
    e = tonumber(e) * (e_dir == "D" and -1 or 1)
    w = tonumber(w) * (w_dir == "L" and -1 or 1)
    local unit = U.angle_unit_mil()
    for _ = 1, 400 do
      local de, dw = e - r.dial_e / unit, w - r.dial_w / unit
      if math.abs(de) < 0.13 and math.abs(dw) < 0.13 then return end
      if math.abs(de) >= 0.13 then press(de > 0 and "dpup" or "dpdown", 1)
      else press(dw > 0 and "dpright" or "dpleft", 1) end
    end
    error("the D-pad never reached " .. want)
  end

  app.settings.sway = "real"
  for _, units in ipairs({ "yd_mil", "yd_moa", "m_mil" }) do
    app.settings.units = units; app:apply_settings()
    app.career.campaign = { 5 }
    local r = begin()
    assert(r.coach, "no lesson for a new player")
    local tg = r:called_target()
    local seen, shots, look_away = {}, 0, true
    for turn = 1, 200 do
      if app.scene ~= r or r.hits > 0 then break end
      local text = assert(Coach.text(r), "the lesson went quiet")
      local kind = text:match("gold arrows") or text:match("measure how far") or text:match("measured the ground") or text:match("open the calculator")
        or text:match("already has the distance") or text:match("close the calculator") or text:match("press {fire}") or text:match("D%-pad")
        or text:match("Watch for")
      assert(kind, "nothing to do for: " .. text)
      if not seen[kind] and units == "yd_mil" then capture("coach_" .. kind:gsub("[^%w]+", "_")) end
      seen[kind] = true
      if kind == "gold arrows" then aim(r, tg); step(1)
      elseif kind == "measure how far" and look_away then
        -- The first try misses the plate.
        look_away = false
        r.pitch = r.pitch - 0.004; press("a", 1)
      elseif kind == "measure how far" or kind == "measured the ground" then aim(r, tg); press("a", 1)
      elseif kind == "open the calculator" then press("y")
      elseif kind == "already has the distance" then press("a")
      elseif kind == "close the calculator" then press("b")
      elseif kind == "Watch for" then step(10)
      else
        if kind == "D-pad" then dial(r, text) end
        step(40)
        aim(r, tg)
        shots = shots + 1
        local before = r.shots
        r:fire()
        assert(r.shots == before + 1, "the rifle did not fire")
        step(3)
      end
    end
    assert(r.hits == 1, units .. ": followed every step and never hit")
    assert(shots <= 6, units .. ": took " .. shots .. " shots")
    for _, k in ipairs({ "gold arrows", "measured the ground", "open the calculator", "already has the distance", "close the calculator", "press {fire}" }) do
      assert(seen[k], units .. ": never said " .. k)
    end
    assert(Coach.text(r):find("every long shot"))
    if units == "yd_mil" then capture("coach_done") end
    step(30 * 10)
    assert(not r.coach, "the lesson never ends")
    print(units .. ": first hit after " .. shots .. " shots")
    app:go_title()
  end
  app.settings.units = "yd_mil"; app:apply_settings()

  -- It keeps out of the way: firing straight off is allowed, a miss still
  -- helps, and it is gone once the mission is cleared.
  local r = begin()
  aim(r, r:called_target()); r:fire(); step(150)
  assert(r.shots == 1 and (r.hits > 0 or Coach.text(r):find("D%-pad")))
  press("start"); assert(r.pause and not Coach.text(r)); app:go_title()
  app.career.campaign = { 5, 3 }
  assert(not begin().coach, "the lesson repeats after clearing")
  for i = 3, 16 do app.career.campaign[i] = C.missions[i].marks[1] end
  for i = 1, 16 do
    app:go_campaign(i); press("a")
    assert(not app.scene.coach, "a lesson in mission " .. i)
  end

  -- The calculator says so when a turret runs out.
  local function apply(rifle, venue, yd)
    app:start_range("range", D.rifle_by_id(rifle), D.venue_by_id(venue), { seed = 5 })
    local s = app.scene
    press("y")
    s.calc.range = yd * B.M_PER_YD
    s:calc_solve()
    press("a")
    return s
  end
  local s = apply("308", "prairie", 600)
  assert(s.msg == "Turrets set from the calculator.")
  s = apply("308", "prairie", 1760)
  local need = s.calc.sol.elev - 35
  assert(s.dial_e == 35 and need > 0.5 and s.msg:find("aim " .. U.ang(math.floor(s.calc.sol.elev * 10 + 0.5) / 10 - 35) .. " MIL high", 1, true), s.msg)
  capture("calc_limit")
  s = apply("22lr", "prairie", 1000)
  assert(s.msg:find("Too far for this scope"))

  -- Sessions started minutes apart get their own weather.
  local lo, hi = 1e9, -1e9
  for i = 0, 11 do
    local t = require("src.world").new(D.venues[1], U.fresh_seed(1797980000 + i * 300)).base_temp
    lo, hi = math.min(lo, t), math.max(hi, t)
  end
  assert(hi - lo > 8, "the weather repeats")

  -- Rifles from the old Workshop shoot like new and sound right.
  local Builder = require("src.builder")
  local function old(id, name)
    local x = Builder.new_rifle(D.rifle_by_id(id))
    x.id, x.name, x.worn, x.rounds = name, name, 1.6, 2500
    return x
  end
  local worn, new = S.make_rifle(old("65cm", "c1")), Builder.new_rifle(D.rifle_by_id("65cm"))
  assert(worn.mv == S.make_rifle(new).mv and worn.precision == S.make_rifle(new).precision)
  assert(D.rimfire(old("22lr", "c2")) and D.rimfire(D.rifle_by_id("22lr")) and not D.rimfire(old("308", "c3")) and not D.rimfire(D.rifle_by_id("6dasher")))
  app:start_range("range", old("50bmg", "c4"), D.venues[1], { seed = 5 })
  app.scene:fire()
  assert(app.scene.bolt == 2)

  -- Marks on a plate do not pile up for ever.
  app:start_range("range", D.rifle_by_id("308"), D.venues[1], { seed = 5 })
  s = app.scene
  s.rifle.precision, s.rifle.mv_sd = 0, 0
  app.settings.sway = "off"
  for _ = 1, s.MAX_MARKS + 15 do
    aim(s, s.world.targets[1]); s.dial_e = 1.2; s.bolt = 0; s:fire(); step(25)
  end
  assert(#s.world.targets[1].marks == s.MAX_MARKS)

  -- A final saved with the .308 starts over with its new rifle.
  local card = { version = 1, next = 2, seed = 1, mode = "match", venue = "desert", preset = "308", mission = 16, shots = 4,
    stages = { { hits = 4, of = 4, points = 35 } } }
  local Checkpoint = require("src.checkpoint")
  app.career.campaign[16] = nil
  assert(not Checkpoint.validate(app, card))
  card.preset = "50bmg"
  assert(Checkpoint.validate(app, card))

  -- News is shown while a match waits to be resumed, then makes way for it.
  app.career.checkpoint = card
  app:go_title()
  app.career_msg = { text = "news", summary = "Something happened", t = 1 }
  local function shows(what)
    local found, printf_ = false, love.graphics.printf
    love.graphics.printf = function(t, ...) if tostring(t):find(what, 1, true) then found = true end return printf_(t, ...) end
    love.draw()
    love.graphics.printf = printf_
    return found
  end
  assert(shows("Something happened"))
  step(45)
  assert(not shows("Something happened") and shows("Desert Open"))
  print("coach checks passed")
end
