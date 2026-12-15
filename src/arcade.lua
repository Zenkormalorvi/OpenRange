-- Quick Play uses the regular stage clock and scoring rules. Every turn is a
-- guest round. Only a solo finish can change the weekly card or pay a prize.
local A = require("src.audio")
local D = require("src.data")
local History = require("src.daily_history")
local I = require("src.input")
local Season = require("src.season")
local U = require("src.util")
local View = require("src.arcade_view")
local Arcade = {}
Arcade.__index = Arcade

local festivals = { "Frost Cup", "Wildflower Cup", "Sunset Cup", "Harvest Cup" }
local times = { 60, 75, 90 }

-- Use the local calendar even across a daylight saving transition. Take one
-- snapshot per visit so that midnight cannot change the course on a rematch.
local function schedule(key)
  local y, m, d = tonumber(key:sub(1,4)), tonumber(key:sub(5,6)), tonumber(key:sub(7))
  local noon = os.time({ year = y, month = m, day = d, hour = 12 })
  local day = (os.date("*t", noon).wday + 5) % 7 + 1
  local events = {}
  for i = day, 1, -1 do
    local n = tonumber(key)
    local seconds = times[1 + n % #times]
    events[i] = {
      key = key, seed = n * 3 + 71, seconds = seconds, rounds = seconds == 90 and 5 or 4,
      venue = D.venues[n % #D.venues + 1], rival = Season.RIVALS[n % #Season.RIVALS + 1],
      mark = 3 + n % 5,
    }
    key = History.previous(key)
  end
  local monday = events[1].key
  local month = tonumber(monday:sub(5,6))
  return { events = events, monday = monday, name = festivals[math.floor((month % 12) / 3) + 1] }
end

-- A ghost stores at most one timestamp and cumulative score per scoring
-- event, in tenths of a second. No input replay or simulation state is saved.
local function read_best(row, event)
  if type(row) ~= "table" or not U.valid_score(row.score, 250) then return end
  local pace, at, score = {}, 0, 0
  if type(row.pace) == "table" then
    for i = 1, event.rounds do
      local mark = row.pace[i]
      if type(mark) ~= "table" or not U.valid_score(mark[1], event.seconds * 10)
        or not U.valid_score(mark[2], row.score) or mark[1] < at or mark[2] <= score then break end
      at, score = mark[1], mark[2]
      pace[i] = { at, score }
    end
  end
  return { score = row.score, pace = score == row.score and pace or nil }
end

local function load_week(app)
  local w = schedule(app:daily_key())
  local saved = app.career.arcade
  w.days, w.cups, w.wins = {}, 0, 0
  if type(saved) ~= "table" then return w end
  if U.valid_score(saved.cups) then w.cups = saved.cups end
  if type(saved.monday) ~= "string" or not History.previous(saved.monday) then return w end
  -- A clock rollback must not destroy newer records or pay twice. Treat the
  -- older course as practice until the clock catches up.
  w.practice = saved.monday > w.monday
  if saved.monday ~= w.monday or type(saved.days) ~= "table" then return w end
  for i = 1, 7 do
    local row = saved.days[i]
    if row ~= nil and not w.events[i] then w.practice = true end
    if w.events[i] then
      local best = read_best(row, w.events[i])
      w.days[i] = best
      if best and best.score > w.events[i].mark then w.wins = w.wins + 1 end
    end
  end
  return w
end

local function show(app, screen, week, index, duo)
  local page = setmetatable({
    app = app, screen = screen, week = week, index = index, duo = duo,
  }, Arcade)
  app:set_scene(page)
  return page
end

local function launch(app, week, index, duo)
  local event = week.events[index]
  local run = { week = week, index = index, event = event, duo = duo, pace = {}, ghost = 0 }
  if not duo then run.best = week.days[index] end
  app:start_range("arcade", D.rifle_by_id("308"), event.venue, { seed = event.seed, arcade = run })
  app.scene:go_live()
end

function Arcade.start(app)
  local week = load_week(app)
  launch(app, week, #week.events)
end

-- Scores are private until both players agree to reveal. Never attach one
-- player's result to the next player's range or store it in the profile.
local hidden = setmetatable({}, { __mode = "k" })
local function friendly(app, week, index, starter)
  local duo = { starter = starter, player = starter }
  hidden[duo] = {}
  show(app, "arcade_ready", week, index, duo)
end

function Arcade.pair(app)
  local week = load_week(app)
  friendly(app, week, #week.events, 1)
end

function Arcade.stage(range)
  local event = range.arcade.event
  local seq = range:pick_targets(event.rounds, false)
  seq[1] = 1
  return { name = "Quick Play", pos = D.positions[1].id, time = event.seconds, seq = seq,
    info = event.venue.name, front = event.seconds == 90 }
end

local function celebrate()
  A.play("medal", 0.6)
  I.vibrate(0.38, 0.1)
end

local function finish_solo(app, run, score)
  local week, i, prior = run.week, run.index, run.best
  local page = show(app, "arcade_result", week, i)
  page.played, page.score, page.prize = i, score, 0
  page.record = not week.practice and (not prior or score > prior.score)
  if not page.record then return end
  week.days[i] = { score = score, pace = run.pace }
  if score > run.event.mark and (not prior or prior.score <= run.event.mark) then
    week.wins, page.prize = week.wins + 1, 2
    if week.wins == 3 then
      week.cups, page.prize = week.cups + 1, page.prize + 8
      page.champion = true
    end
  end
  -- Stage the updated wins and the award before the same profile save.
  app.career.arcade = { monday = week.monday, days = week.days, cups = week.cups }
  if page.prize > 0 then
    app:add_points(page.prize, week.name)
    celebrate()
  else app:save() end
end

function Arcade.tick(range)
  local run, m = range.arcade, range.match
  if run.finished then return true end
  if not run.duo then
    local now = math.floor((run.event.seconds - m.time_left) * 10 + 0.5)
    local last = run.pace[#run.pace]
    if m.stage_points > (last and last[2] or 0) then
      run.pace[#run.pace+1] = { now, m.stage_points }
    end
    if run.best and run.best.pace then
      for _, mark in ipairs(run.best.pace) do
        if mark[1] > now then break end
        run.ghost = mark[2]
      end
    end
  end
  if m.state ~= "done" then return false end
  run.finished = true
  A.clear()
  local duo, app = run.duo, range.app
  if duo then
    hidden[duo][duo.player] = m.score
    if duo.player == duo.starter then
      duo.player = 3 - duo.player
      show(app, "arcade_ready", run.week, run.index, duo)
    else
      show(app, "arcade_reveal", run.week, run.index, duo)
    end
  else
    finish_solo(app, run, m.score)
  end
  return true
end

function Arcade:update()
  local app, duo, week = self.app, self.duo, self.week
  local accept = I.pressed("a") or I.pressed("start")
  if I.pressed("b") then return app:back_menu() end
  if self.screen == "arcade_result" then
    local turn = I.pressed("right") and 1 or (I.pressed("left") and -1)
    if turn then
      self.index = (self.index - 1 + turn) % #week.events + 1
      A.play("click", 0.3)
    elseif accept then launch(app, week, self.index)
    elseif I.pressed("x") then friendly(app, week, self.index, 1) end
  elseif accept then
    if self.screen == "arcade_ready" then launch(app, week, self.index, duo)
    elseif self.screen == "arcade_reveal" then
      self.scores, hidden[duo] = hidden[duo], nil
      self.screen = "arcade_pair"
      if self.scores[1] ~= self.scores[2] then celebrate() end
    elseif self.screen == "arcade_pair" then friendly(app, week, self.index, 3 - duo.starter) end
  end
end

Arcade.hud = View.hud
Arcade.wait = View.wait
function Arcade:draw() View[self.screen](self, self.week.events[self.index]) end

return Arcade
