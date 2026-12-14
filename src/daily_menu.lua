-- A dated event can be played solo, shared with a guest, or used by a
-- two-player Local Cup. Only the first two have a career entry for the owner.
local A = require("src.audio")
local D = require("src.data")
local I = require("src.input")
local Title = require("src.title_menu")
local Cup = require("src.local_cup")
local History = require("src.daily_history")
local View = require("src.daily_view")
local Daily = {}
Daily.__index = Daily

-- Keep the date captured at launch, including through midnight and handoffs.
function Daily.start(app, key, guest, cup, campaign)
  local n = tonumber(key) or 0
  local rifles = {}
  for _, r in ipairs(D.rifles) do if r.id ~= "22lr" then rifles[#rifles + 1] = r end end
  local venue = Title.daily_venue(key)
  local rifle = rifles[math.floor(n / 7) % #rifles + 1]
  app:start_range("daily", rifle, venue, { seed = n, daily_key = key, first_player = guest, cup = cup, campaign = campaign })
end

local function find_day(rows, key)
  for _, row in ipairs(rows) do if row.key == key then return row end end
end

function Daily.new(app, tab)
  local key, d = app:daily_key(), app.career.daily
  local rows = History.rows(d)
  return setmetatable({
    app = app, screen = "daily", key = key, tab = tab or 1, index = 1, rows = rows,
    today = find_day(rows, key), streak = History.streak(d, key), cup = Cup.new(key),
  }, Daily)
end

function Daily.result(app, key, score, hits, previous, prior_best, reward)
  local d = app.career.daily
  return setmetatable({
    app = app, screen = "daily_result", key = key, score = score, hits = hits,
    previous = previous, prior_best = prior_best, reward = reward,
    today = find_day(History.rows(d), key), streak = History.streak(d, key),
  }, Daily)
end

function Daily.cup_result(app, cup)
  return setmetatable({
    app = app, screen = "cup_result", cup = cup, key = cup.keys[cup.round],
  }, Daily)
end

local function start_turn(app, cup)
  Daily.start(app, cup.keys[cup.round], nil, cup)
end

-- A finished turn stays covered until the active player acknowledges it.
-- Never retain a live range, and only give the comparison screen both totals.
function Daily.finish(range)
  local m, app, key = range.match, range.app, range.daily_key
  local guest, cup = range.first_player, range.cup
  local share = not cup and not guest and I.pressed("x")
  if not (I.pressed("a") or share) then return end
  m.state = "summary"
  A.clear()
  if cup then
    if not Cup.submit(cup, range.cup_round, range.cup_player, m.score, m.hits) then
      return app:go_daily(3)
    end
    if cup.player then return start_turn(app, cup) end
    return app:set_scene(Daily.cup_result(app, cup))
  end
  if guest then
    return app:set_scene(setmetatable({
      app = app, screen = "daily_pair", key = key,
      scores = {guest.score, m.score}, hits = {guest.hits, m.hits},
    }, Daily))
  end
  range:finish_match()
  app:save_log()
  if share then return Daily.start(app, key, {score = m.score, hits = m.hits}) end
  app:set_scene(Daily.result(app, key, m.score, m.hits, range.previous_daily, range.prior_best, range.reward))
end

local function browse(self)
  local turn = I.pressed("right") and 1 or (I.pressed("left") and -1)
  local step = I.pressed("down") and 1 or (I.pressed("up") and -1)
  if I.pressed("b") then
    self.app:back_menu()
  elseif turn then
    self.tab = (self.tab - 1 + turn) % 3 + 1
    A.play("click", 0.3)
  elseif self.tab == 2 and step and #self.rows > 0 then
    self.index = (self.index - 1 + step) % #self.rows + 1
    A.play("click", 0.3)
  elseif I.pressed("x") then
    self.tab = 3
    A.play("click", 0.3)
  elseif I.pressed("a") or I.pressed("start") then
    if self.tab == 2 then
      self.tab = 1
    elseif self.app:daily_key() ~= self.key then
      -- Refresh the preview before starting a new date.
      self.app:go_daily(self.tab)
    elseif self.tab == 3 then
      start_turn(self.app, self.cup)
    else
      Daily.start(self.app, self.key)
    end
  end
end

function Daily:update()
  local app = self.app
  if self.screen == "daily" then
    browse(self)
  elseif self.screen == "daily_result" then
    if I.pressed("y") then Daily.start(app, self.key)
    elseif I.pressed("x") then app:go_daily(3)
    elseif I.pressed("a") or I.pressed("b") then app:go_daily() end
  elseif self.screen == "daily_pair" then
    if I.pressed("x") then app:go_daily(3)
    elseif I.pressed("a") then app:go_title()
    elseif I.pressed("b") then app:go_daily() end
  elseif self.screen == "cup_result" then
    if I.pressed("b") then
      app:go_daily(3)
    elseif I.pressed("a") then
      if self.cup.finished then start_turn(app, Cup.new(self.cup.keys[1]))
      elseif Cup.advance(self.cup) then start_turn(app, self.cup) end
    end
  end
end

Daily.pending = View.pending
function Daily:draw() View[self.screen](self) end

return Daily
