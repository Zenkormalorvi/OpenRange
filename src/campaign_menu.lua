-- Reuse regular events and their existing career rewards. Only events
-- launched here carry a mission number. A guide visit never carries one.
local A = require("src.audio")
local C = require("src.campaign")
local D = require("src.data")
local Daily = require("src.daily_menu")
local I = require("src.input")
local Menu = require("src.menu")
local Season = require("src.season")
local Story = require("src.campaign_story")
local View = require("src.campaign_view")
local M = {}
M.__index = M

-- First Day starts at T1. Ten Rounds continues from the next distance.
-- Keep the original IDs so a stage never renumbers a venue or its records.
function M.order(targets, pool, count, afterFirst)
  local function nearer(a,b)
    if targets[a].dist == targets[b].dist then return a < b end
    return targets[a].dist < targets[b].dist
  end
  table.sort(pool, nearer)
  if afterFirst and #pool > 1 then table.remove(pool, 1) end
  local seq = {}
  for i=1,math.min(count,#pool) do seq[i] = pool[i] end
  -- Fill longer events with adjacent repeats. Start with the far end
  -- so the first two steps stay distinct and never repeat a popper.
  if #seq < count then
    local repeatable = {}
    for i=#pool,1,-1 do
      local id = pool[i]
      if targets[id].kind ~= "popper" then repeatable[#repeatable+1] = id end
    end
    if #repeatable == 0 then repeatable[1] = pool[1] end
    for i=1,count-#seq do seq[#seq+1] = repeatable[1 + (i-1) % #repeatable] end
    table.sort(seq, nearer)
  end
  return seq
end

function M.new(app, index)
  local status = C.status(app)
  local self = setmetatable({ app=app, screen="campaign", status=status, age=0 }, M)
  self.index = C.missions[index] and index or status.current
  self.card = Story.card(app,self.index)
  return self
end

local function visit(self)
  local app, m = self.app, C.missions[self.index]
  local page = m.visit
  app.campaign_visit = self.index
  if page == "settings" then app:open_settings()
  elseif page == "history" then app:go_daily(2)
  elseif page == "cup" then app:go_daily(3)
  elseif page == "postcards" then app:go_postcards()
  elseif page == "season" or page == "standings" then
    local season = app.career.season
    local tab = 2
    if page == "season" and season then tab = #season.results > 0 and 4 or 1 end
    if page == "standings" and not season then tab = 1 end
    app:go_season(tab)
  else
    app:set_scene(Menu.new(app, page == "wifi" and "versus" or page, {from_guide=true}))
  end
end

local function start(app, index, date)
  local m = C.missions[index]
  if not m or index > C.status(app).current then return A.play("beep", 0.3) end
  local run = { index=index, goal=m.goal }
  if m.marks[1] > 0 and not m.event then run.target = m.marks[1] end
  if m.mode == "daily" then return Daily.start(app, date or app:daily_key(), nil, nil, run) end
  -- A stable draw for each mission allows fair retries. Exhibition events
  -- borrow the existing Season field with a private, unsaved table.
  local opts = { campaign=run, seed=8071 + index * 7919 }
  if m.challenge then opts.challenge = D.challenge_by_id(m.challenge) end
  local preset = D.rifle_by_id(opts.challenge and opts.challenge.rifle or "308")
  if m.event then
    opts.season = Season.new(preset.id, opts.seed)
    opts.event = m.event
    opts.seed = Season.event_seed(opts.season, m.event)
  end
  app:start_range(m.mode, preset, D.venue_by_id(m.venue), opts)
end

function M.result(app, receipt)
  return setmetatable({ app=app, screen="campaign_result", index=receipt.index, receipt=receipt,
    age=0, card=Story.card(app,receipt.index,receipt) }, M)
end

function M.finish(range)
  local run, app = range.campaign, range.app
  if run.finished then return end
  run.finished = true
  local score, place
  if range.drill then score = range.drill.points or 0
  elseif range.match then score = range.match.score
  else score = range.hits end
  if range.season then
    -- Six players. A first place is six, last place one. An empty score
    -- cannot advance by tying the rest of a scoreless field.
    place = Season.places({you=score, r=range.rivals})[0]
  end
  local value = place and (score > 0 and (7-place) or 0) or score
  local receipt = C.record(app, run.index, value)
  if not receipt then return app:go_campaign(run.index) end
  receipt.points, receipt.place = score, place
  if place then
    local field = {}
    for i, points in ipairs(range.rivals) do field[i] = points end
    table.sort(field, function(a,b) return a>b end)
    local needed = 7 - C.missions[run.index].marks[1]
    receipt.cutoff = math.max(1,field[needed])
  end
  receipt.venue, receipt.date = range.venue.id, range.daily_key
  receipt.reward = range.reward and range.reward.text
  receipt.badge = range.match and range.match.badge or range.first_badge
  A.clear()
  app:save_log()
  app:save()
  app:set_scene(M.result(app, receipt))
end

local function results(self)
  local app, r = self.app, self.receipt
  if I.pressed("select") then
    app:go_campaign(r.fresh and r.status.current or r.index)
    app.scene.map = true
  elseif I.pressed("b") then app:go_campaign(r.index)
  elseif I.pressed("x") or ((I.pressed("a") or I.pressed("start")) and r.grade == 0) then
    start(app, r.index, r.date)
  elseif I.pressed("a") or I.pressed("start") then
    app:go_campaign(r.fresh and r.status.current or r.index)
  end
end

function M:update(dt)
  self.age = self.age + (dt or 0)
  if self.receipt then return results(self) end
  local confirm = I.pressed("a") or I.pressed("start")
  if self.guide then
    if I.pressed("b") or I.pressed("x") then self.guide = false
    elseif confirm then visit(self) end
    return
  end
  local turn = I.pressed("right") and 1 or (I.pressed("left") and -1)
  local step = I.pressed("down") and 1 or (I.pressed("up") and -1)
  -- Travel horizontally along the road, vertically down the mission list.
  if self.map then turn,step = step,turn end
  local previous = self.index
  if I.pressed("select") or (self.map and I.pressed("b")) then
    self.map = not self.map
    A.play("click",0.3)
  elseif I.pressed("b") then self.app:go_title()
  elseif I.pressed("x") then self.guide = true
  elseif turn or step then
    if turn then
      local page = (C.missions[self.index].chapter-1+turn) % #C.chapters
      local current = self.status.current
      self.index = C.missions[current].chapter == page+1 and current or page*4+1
    else
      self.index = (self.index - 1 + step) % self.status.total + 1
    end
    A.play("click", 0.3)
  elseif I.pressed("y") then self.index = self.status.current
  elseif confirm then
    if self.index > self.status.current then self.index = self.status.current
    else start(self.app, self.index) end
  end
  if previous ~= self.index then self.card = Story.card(self.app,self.index) end
end

function M:draw()
  View.draw(self)
end

return M
