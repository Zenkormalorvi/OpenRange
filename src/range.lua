-- src/range.lua: the firing line. Range Day (free practice) and Match.
local B = require("ob.ballistics")
local U = require("src.util")
local D = require("src.data")
local W = require("src.world")
local S = require("src.shot")
local Scope = require("src.scope")
local I = require("src.input")
local A = require("src.audio")
local Fonts = require("src.fonts")
local Targets = require("src.targets")
local Spotter = require("src.spotter")
local Duel = require("src.duel")
local Prs = require("src.prs")
local Season = require("src.season")
local Modes = require("src.modes")
local SeasonResult = require("src.season_result")
local Story = require("src.season_story")
local Props = require("src.props")
local Shop = require("src.shop")
local Daily = require("src.daily_menu")
local Campaign = require("src.campaign_menu")
local Checkpoint = require("src.checkpoint")
local Coach = require("src.coach")
local UI = require("src.guide")

local G = love.graphics
local atan2 = math.atan2 or math.atan

local R = {}
R.__index = R
R.MAX_MARKS = 40   -- bullet marks kept on a target, the oldest go first


-- opts: { rifle = preset, venue = venue, mode = "range"|"match", app = app }
function R.new(opts)
  local self = setmetatable({}, R)
  self.app = opts.app
  self.settings = opts.app.settings
  self.mode = opts.mode
  self.seed = opts.seed or os.time()
  self.postcard = opts.postcard
  self.campaign = opts.campaign
  self.welcome = opts.welcome and "plate" or nil
  self.preset = opts.rifle
  self.venue = opts.venue
  self.world = W.new(opts.venue, opts.seed or os.time())
  self.rifle = S.make_rifle(opts.rifle)
  S.set_temp(self.rifle, self.world.temp)
  S.zero(self.rifle, self.world, self.settings)
  self.dope = S.dope(self.rifle, self.world, self.settings, self.world.far * 1.05)
  if opts.versus and opts.versus.cfg and opts.versus.cfg.mode == "duel" then
    -- The other shooter is the only target: a silhouette at a range both rifles reach.
    local reach = self.dope[#self.dope] and self.dope[#self.dope].range or 0
    local pool = {}
    for _, tg in ipairs(self.world.targets) do
      if tg.kind == "ipsc" and tg.dist <= reach * 0.95 then pool[#pool + 1] = tg end
    end
    if #pool == 0 then
      for _, tg in ipairs(self.world.targets) do
        if tg.dist <= reach * 0.95 and not tg.motion and tg.w >= 0.2 then pool[#pool + 1] = tg end
      end
    end
    if #pool == 0 then pool = { self.world.targets[1] } end
    local pick = pool[(math.floor((opts.seed or 0) / 5) % #pool) + 1]
    pick.n, pick.motion = 1, nil
    self.world.targets = { pick }
    self.duel = Duel.new(self.world, pick)
  end
  self.rng = U.rng((opts.seed or os.time()) + 99)
  -- Gust fronts have their own generator, so a stage's front is the same for
  -- everyone who gets the same seed.
  self.front_rng = U.rng((opts.seed or os.time()) * 13 + 501)
  for _ = 1, 4 do self.front_rng.next() end
  if opts.versus then self.world:session_front(opts.seed or os.time())
  elseif self.mode == "range" then self.next_front = self.front_rng.range(150, 260) end
  self.cant_rng = U.rng((opts.seed or os.time()) + 7)

  local first = self.world.targets[1]
  self.yaw = atan2(first.z, first.x)
  self.pitch = atan2(first.y, math.sqrt(first.x ^ 2 + first.z ^ 2)) - 0.002
  self.mag_min, self.mag_max = opts.rifle.mag_min or 5, opts.rifle.mag_max or 25
  self.mag = U.clamp(8, self.mag_min, self.mag_max)
  self.dial_e, self.dial_w = 0, 0
  self.time = 0
  self.breath = { state = "breathe", t = 0, held = 0, recover = 0, meter = 1 }
  self.recoil = { y = 0, vy = 0, x = 0, vx = 0 }
  self.smoke = 0
  self.bolt = 0
  self.flights = {}
  self.dust = {}
  self.msg, self.msg_t = nil, 0
  self.lase = nil
  self.lased = {}
  self.overlay = nil
  self.pause = nil
  self.shots, self.hits = 0, 0
  self.log = {}
  self.debriefs = {}
  self.popups = {}
  self.zones = {}
  self.cam = { b = 0 }
  self.spotter_level = Spotter.level(self.app.career and self.app.career.spotter_n)
  self.db_i = 0
  self.pos = D.positions[1]
  self.cant = 0       -- rifle tilt, rad (+ clockwise from behind)
  self.heat = 0       -- barrel heat, 0..1
  self.wind_call = 0  -- the shooter's wind call, m/s (+ blowing left to right)
  self.stats = { causes = {}, calls = {}, miss_sum = 0, miss_n = 0 }
  self.calc = { range = 400 * B.M_PER_YD, angle = 0, speed = 0, clock = 3, field = 1 }

  if self.mode == "drill" then
    local seq = {}
    if self.campaign then
      seq = self:pick_targets(10, false)
    else
      -- Standalone Wind Drill keeps its random far-half selection.
      local reach = self.dope[#self.dope] and self.dope[#self.dope].range or 0
      local pool = {}
      local nt = #self.world.targets
      for i = math.min(nt, math.ceil(nt / 2)), nt do
        local tg = self.world.targets[i]
        if tg.x <= reach and not tg.motion and tg.kind ~= "popper" and tg.w >= 0.2 then pool[#pool + 1] = i end
      end
      if #pool == 0 then pool = { 1 } end
      for i = 1, 10 do seq[i] = pool[1 + math.floor(self.rng.next() * #pool) % #pool] end
    end
    self.drill = { n = 1, total = 10, hits = 0, pending = 0, seq = seq, state = "live", errs = {}, strength = {} }
    self.coach = Coach.new(self)
    self:message(self.campaign and "Follow the gold marker to T2. Each hit clears one step."
      or I.prompt("Wind Drill: open the calculator with {y}."), 6)
  elseif self.mode == "match" then
    local stages = D.matches[self.venue.id]
    if self.campaign and (self.venue.id == "prairie" or self.venue.id == "canyon") then
      -- Only the opening stage changes. Never edit the shared match table.
      local original, opening = stages, {}
      for k, v in pairs(original[1]) do opening[k] = v end
      opening.seq = self:pick_targets(#opening.seq, false)
      stages = { opening }
      for i = 2, #original do stages[i] = original[i] end
    end
    self.match = {
      stages = stages, i = 1, state = "brief",
      score = 0, hits = 0, shots = 0, results = {},
    }
    self:start_brief()
  elseif self.mode == "prs" then
    local reach = self.dope[#self.dope] and self.dope[#self.dope].range or 0
    self.match = {
      stages = Prs.stages(self.world, reach), i = 1, state = "brief",
      score = 0, hits = 0, shots = 0, results = {},
    }
    self:start_brief()
  elseif self.mode == "challenge" or self.mode == "daily" or self.mode == "field" or self.mode == "versus"
    or self.mode == "season" or self.mode == "arcade" or self.mode == "stage" then
    -- One synthetic stage run through the match machinery.
    local st
    if self.mode == "challenge" then
      local ch = opts.challenge
      self.challenge = ch
      self.challenge_seed = opts.seed
      self.no_meter = ch.no_meter
      st = { name = ch.name, pos = ch.pos, time = ch.time, seq = ch.seq, info = ch.info, front = ch.front, heat = ch.heat }
    elseif self.mode == "versus" then
      self.versus = opts.versus
      self.vmode = self.versus.cfg.mode or "score"
      self.vrole = self.versus:my_role()
      local n = opts.seed or 0
      local pos = D.positions[(math.floor(n / 3) % 3) + 1].id
      if self.vmode == "duel" then
        local seq = {}
        for i = 1, 60 do seq[i] = 1 end
        st = { name = "Duel", pos = pos, time = self.duel.time, seq = seq,
          info = string.format("The %ssilhouette is the other shooter.\nA zone 4, C 2, D 1.\nFirst to %d takes the round. Best of %d.",
          self.duel.small and "small " or "", self.duel.target, Duel.ROUNDS) }
        self.cover_t, self.cover_cd, self.hit_flash, self.taken = 0, 0, 0, 0
        self.duel_t = 0   -- runs through the pause menu, like the other device
      elseif self.vmode == "spotter" then
        st = { name = "Spotter team", pos = pos, time = 240, seq = self:pick_targets(6, true),
          info = "Only your spotter can see the mirage. He reads the wind and your misses: wait for the call." }
      else
        st = { name = "Versus", pos = pos, time = 180, seq = self:pick_targets(6, true),
          info = "Same range, rifle and weather for both of you. Six rounds. Highest score wins." }
      end
    elseif self.mode == "season" then
      local ev = Season.EVENTS[opts.event]
      st = { name = ev.name, short = ev.short, pos = ev.pos, time = ev.time, seq = self:pick_targets(ev.rounds, ev.movers),
        info = ev.info, front = ev.front, heat = ev.heat }
    elseif self.mode == "stage" then
      -- A single campaign stage.
      st = { name = "Timed Stage", pos = "prone", time = 240, seq = self:pick_targets(6, false),
        info = "Six targets, near to far, and one clock." }
    elseif self.mode == "arcade" then
      self.arcade, self.guest = opts.arcade, true
      st = require("src.arcade").stage(self)
    elseif self.mode == "daily" then
      self.daily_key = opts.daily_key
      self.first_player = opts.first_player
      self.cup = opts.cup
      self.guest = self.first_player ~= nil or self.cup ~= nil
      if self.cup then self.cup_round, self.cup_player = self.cup.round, self.cup.player end
      local n = tonumber(opts.daily_key) or 0
      st = { name = "Daily " .. tostring(opts.daily_key):gsub("^(%d%d%d%d)(%d%d)(%d%d)$", "%1-%2-%3"),
        pos = D.positions[(math.floor(n / 3) % 3) + 1].id, time = 240, seq = self:pick_targets(6, true),
        info = "Same venue, rifle and weather for everyone today. Six rounds.",
        front = self.front_rng.next() < 0.5 }
    else
      self.field = true
      self.lase_left = 3
      st = { name = "Field Stage", pos = D.positions[2 + math.floor(self.rng.next() * 2) % 2].id, time = 180,
        seq = self:pick_targets(5, false), front = self.front_rng.next() < 0.5,
        info = "Ranges unknown. The DOPE card is yours, the calculator is not, and the rangefinder has three lases. Mil-range off the target sizes (Select)." }
    end
    self.match = {
      stages = { st }, i = 1, state = "brief", single = true,
      score = 0, hits = 0, shots = 0, results = {},
    }
    self:start_brief()
  elseif self.campaign then
    self:message("First Day    /    No time limit", 4)
  elseif self.welcome then
    self:message("Welcome to Prairie Flats. Ring any plate.", 6)
  elseif self.rifle.sg and self.rifle.sg < 1.2 then
    self:message(string.format("Warning: stability %.2f. This twist is too slow for the bullet.", self.rifle.sg), 7)
  else
    self:message("Range is hot. Lase a plate, dial, and send it.", 5)
  end
  if opts.season then
    -- A season event: the rivals shoot it now, on these targets.
    self.season, self.event = opts.season, opts.event
    self.previous_result = opts.previous_result
    if not self.campaign then self.story = Story.snapshot(self.season) end
    self.help = Season.help(self.settings)
    self.rivals = Season.field(self, opts.event, self.help)
  end
  return self
end

function R:message(text, secs)
  self.msg, self.msg_t = text, secs or 4
end

-- A finish can pay several times (score, badges, season bonus). Keep the
-- whole event here, independent of the title's temporary announcement.
function R:note_reward(points, money, unlocked)
  if self.guest or not (self.match or self.drill or self.campaign) then return end
  local r = self.reward or { points = 0, money = 0 }
  r.points, r.money = r.points + points, r.money + money
  if #unlocked > 0 then
    r.unlocks = (r.unlocks and r.unlocks .. ", " or "Unlocked    ") .. table.concat(unlocked, ", ")
  end
  r.text = string.format("+%d career points", r.points)
  if Modes.all then r.text = r.text .. "    +" .. Shop.money(r.money) end
  self.reward = r
end

---------------------------------------------------------------------------
-- Match flow
---------------------------------------------------------------------------

function R:start_brief()
  local m = self.match
  local st = m.stages[m.i]
  m.state = "brief"
  m.brief_info = self.campaign and st.info:gsub("%f[%a]round", "hit") or st.info
  if st.pos then self.pos = D.position_by_id(st.pos) end
  m.seq_i = 1
  m.time_left = st.time
  m.stage_hits, m.stage_points = 0, 0
  m.stage_a, m.stage_gongs, m.first_hit = 0, 0, false
  m.pending = 0
  self.moving, self.settle = nil, nil
  self.leg = st.legs and 1 or nil
  for _, tg in ipairs(self.world.targets) do tg.marks = {} end
end

-- The timer starts. A stage with a gust front gets it 12 to 30 s in.
function R:go_live()
  if not Checkpoint.begin(self) then return end
  local m = self.match
  m.state = "live"
  if self.season then
    self.season_live = true
    self.previous_result, self.story = nil, nil
    self:season_mark()
  end
  -- On a PRS stage you start by getting onto the first prop.
  if m.stages[m.i].legs then self.settle = 0 end
  if m.stages[m.i].front then
    self.world:add_front(self.world.time + self.front_rng.range(12, 30), self.front_rng)
  end
  A.play("beep", 0.8)
end

-- n targets in firing order, reachable with this rifle: no tiny plates, a
-- popper at most once (it lies down after a hit), movers only if asked.
function R:pick_targets(n, movers)
  local reach = self.dope[#self.dope] and self.dope[#self.dope].range or 0
  local pool = {}
  for i, tg in ipairs(self.world.targets) do
    if tg.dist <= reach * 0.97 and (movers or not tg.motion) and tg.w >= 0.2 then pool[#pool + 1] = i end
  end
  if #pool == 0 then pool = { 1 } end
  -- The dated Daily must stay identical for all players. Other generated
  -- campaign sequences introduce the next eligible distance in order.
  if self.campaign and self.mode ~= "daily" then
    return Campaign.order(self.world.targets, pool, n, self.mode == "drill")
  end
  local seq, used = {}, {}
  for k = 1, n do
    local pick
    for _ = 1, 30 do
      pick = pool[1 + math.floor(self.rng.next() * #pool) % #pool]
      if not (self.world.targets[pick].kind == "popper" and used[pick]) then break end
    end
    if self.world.targets[pick].kind == "popper" then used[pick] = true end
    seq[k] = pick
  end
  return seq
end

-- The end of a single-stage mode (or a whole match): records and rewards.
function R:finish_match()
  local m, app = self.match, self.app
  if self.campaign and self.campaign.finished then return end
  if self.arcade then return end
  if self.challenge then
    local ch = self.challenge
    m.goal_ok = D.goal_met(ch.goal, m)
    if m.goal_ok then m.badge = app:award("ch_" .. ch.id, ch.reward) end
    app:save()
  elseif self.versus then
    local v = self.versus
    if self.vmode == "duel" then
      -- A duel cut short by a lost link has no winner.
      if not self.duel.lost then
        m.versus_result = Duel.result(self.duel)
        if m.versus_result == "win" then m.badge = app:award("duelist") end
      end
    elseif self.vmode == "spotter" then
      if m.hits >= 4 then m.badge = app:award("spotter_team") end
    else
      m.versus_result = (v.opp.known and v.opp.done) and (m.score > v.opp.score and "win" or (m.score < v.opp.score and "loss" or "tie")) or nil
    end
    app:add_points(m.score, "Versus")
    app:save()
  elseif self.daily_key then
    if self.guest or self.daily_recorded then return end
    self.daily_recorded = true
    self.previous_daily, self.prior_best = app:record_daily(self.daily_key, m.score, true)
  elseif self.field then
    if m.hits >= 4 then m.badge = app:award("hunter") end
    app:add_points(m.score, "Field Stage")
    app:save()
  elseif self.mode == "prs" then
    if m.score >= Prs.BADGE_HITS then m.badge = app:award("positional") end
    app:record_prs(self.venue.id, self.preset.id, m.score)
  elseif self.mode == "stage" then
    app:add_points(m.score, "Timed stage")
  elseif self.mode == "season" then
    app:add_points(m.score, self.campaign and "Exhibition" or "Season event")
  else
    app:record_match(self.venue.id, self.preset.id, m.score)
  end
  if self.campaign then return Campaign.finish(self) end
  if self.season then
    self:season_record(m.score)
    if self.season_info then
      A.clear()
      app:save_log()
      for i, row in ipairs(m.results) do row.name = m.stages[i].name end
      app:set_scene(SeasonResult.new(app, self.season, self.reward, m.results, self.season_info))
    else
      app:go_season()
    end
  end
end

-- Once its clock has started a season event counts. The score so far goes in
-- the save file, because a handheld can close the game without telling it.
function R:season_mark()
  if not self:season_open() then return end
  local m = self.match
  self.app:mark_season(self.season, self.event, m.score + (m.state == "live" and m.stage_points or 0), self.rivals)
end

function R:season_record(score)
  if self.season_info then return end
  self.season_info = self.app:record_season(self.season, self.event, score, self.rivals)
end

-- True once leaving would end a season event with the score as it stands.
function R:season_open() return self.season ~= nil and self.season_live == true and self.season_info == nil end

-- Keeps a result that is finished but not signed off, and closes a season
-- event that has started. Called on the way out, by the menu or by closing
-- the game.
function R:bank()
  local m = self.match
  local final = m ~= nil and m.state == "done" and m.i >= #m.stages
  if self.campaign then
    if final then self:finish_match()
    elseif self.drill and self.drill.state == "done" then Campaign.finish(self) end
  elseif self:season_open() then
    local score = m.score + (m.state == "live" and m.stage_points or 0)
    if final and self.mode == "prs" then self.app:record_prs(self.venue.id, self.preset.id, score)
    else self.app:add_points(self.mode == "prs" and score * 2 or score, "Season event") end
    self:season_record(score)
  elseif final and not self.season then
    m.state = "summary"
    self:finish_match()
  end
end

-- Back to the title (or the season); ends a Wi-Fi session politely.
function R:leave()
  self:bank()
  if self.postcard then return self.app:go_postcards(self.postcard) end
  if self.campaign then
    if self.campaign.finished then return end   -- its result is on screen
    if self.mode == "range" and self.hits > 0 then return Campaign.finish(self) end
    return self.app:go_campaign(self.campaign.index)
  end
  if self.cup then return self.app:go_daily(3) end
  if self.daily_key and not self.first_player then return self.app:go_daily() end
  if self.versus then self.versus:bye(); self.versus:close() end
  if self.season then
    if self.previous_result and not self.season_live then
      A.clear()
      return self.app:set_scene(self.previous_result)
    end
    return self.app:go_season()
  end
  self.app:go_title()
end

function R:called_target()
  -- First Day opens up for optional practice after the first confirmed hit.
  if self.campaign and self.mode == "range" and self.hits == 0 then return self.world.targets[1] end
  local d = self.drill
  if d then
    if d.state ~= "live" or d.n > d.total then return nil end
    return self.world.targets[d.seq[d.n]]
  end
  local m = self.match
  if not m or m.state ~= "live" then return nil end
  local st = m.stages[m.i]
  local n = st.seq[m.seq_i]
  return n and self.world.targets[n] or nil
end

function R:end_stage(reason)
  local m = self.match
  if m.state ~= "live" then return end
  -- Any results still pending at zero are outside the scoring window.
  -- Record them without awarding a hit, badge or streak after the scorecard.
  if reason == "time" and not self.duel and m.pending > 0 then
    for i = #self.flights, 1, -1 do
      local fl = self.flights[i]
      if not fl.done then
        fl.scored = false
        self.log[#self.log + 1] = { n = fl.n, hit = false, text = "Out of time. No score." }
        if not self.guest then
          self.app:note_miss()
          if self.app.log_shot then self.app:log_shot(self, fl) end
        end
        table.remove(self.flights, i)
      end
    end
    m.pending = 0
    if self.campaign then self.campaign.pending = nil end
  end
  m.state = "done"
  m.reason = reason
  self.moving, self.settle = nil, nil
  m.results[m.i] = { hits = m.stage_hits, points = m.stage_points, of = #m.stages[m.i].seq }
  m.score = m.score + m.stage_points
  self:season_mark()
end

-- Stage time is real playing time, independent of camera effects and the
-- simulation's frame cap. Resolve events due by the buzzer before finalizing
-- the scorecard, even when a single frame crosses both deadlines.
local function tick_stage(self, elapsed)
  local m = self.match
  local tick = math.min(elapsed, m.time_left)
  m.time_left = m.time_left - tick
  if m.time_left <= 1e-8 then m.time_left = 0 end
  if self.duel then return end  -- The host decides the round.
  if m.pending > 0 then
    for _, fl in ipairs(self.flights) do
      if not fl.done then
        fl.stage_time = (fl.stage_time or 0) + tick
        if fl.stage_time + 1e-8 >= fl.res.tof then
          fl.done, fl.done_at, fl.t = true, self.time, fl.res.tof
          self:resolve(fl)
        end
      end
    end
  end
  if m.time_left == 0 and m.state == "live" then
    self:end_stage("time")
    self:message("Time!", 3)
  end
end

---------------------------------------------------------------------------
-- Update
---------------------------------------------------------------------------

function R:sway(dt)
  local s = self.settings.sway
  local k = (s == "off") and 0 or ((s == "low") and 0.5 or 1)
  local b = self.breath
  local t = self.time
  -- Breathing cycle and the effect of holding it.
  if b.state == "breathe" then
    if I.down("breath") and b.recover <= 0 then b.state = "hold"; b.held = 0 end
    b.meter = math.min(1, b.meter + dt * 0.25)
  elseif b.state == "hold" then
    b.held = b.held + dt
    b.meter = math.max(0, b.meter - dt / 10)
    if not I.down("breath") then
      b.state = "breathe"
    elseif b.meter <= 0 then
      b.state = "breathe"; b.recover = 3
      self:message("Out of breath.", 2)
    end
  end
  b.recover = math.max(0, b.recover - dt)
  local hold = (b.state == "hold")
  local target_amp = hold and 0 or ((b.recover > 0) and 1.6 or 1)
  b.amp = (b.amp or 1) + (target_amp - (b.amp or 1)) * math.min(1, dt * 2.5)
  local wobble = hold and (0.5 + math.max(0, b.held - 5) * 0.35) or (1 + b.recover * 0.3)
  b.wobble = (b.wobble or 1) + (wobble - (b.wobble or 1)) * math.min(1, dt * 3)
  -- Just arrived on a prop (or still on the way), the rifle is all over.
  local unsettled = 1
  if self.moving then
    unsettled = 3.5
  elseif self.settle then
    self.settle = self.settle + dt
    unsettled = 1 + 1.6 * math.max(0, 1 - self.settle / Prs.SETTLE)
  end
  local A0 = 0.16 * k * b.wobble * self.pos.sway * (self.preset.sway_k or 1) * unsettled
  local wx = A0 * (self.pos.swayx or 1) * (0.6 * math.sin(0.73 * t) + 0.4 * math.sin(1.91 * t + 1.3) + 0.15 * math.sin(4.1 * t))
  local wy = A0 * (self.pos.swayy or 1) * (0.6 * math.sin(0.91 * t + 0.5) + 0.4 * math.sin(2.31 * t) + 0.15 * math.sin(3.7 * t + 2))
  b.phase = (b.phase or 0) + dt * 2 * math.pi / 4.2
  local breathe = 0.45 * k * b.amp * math.sin(b.phase)
  -- The rifle's tilt wanders too (a bubble level on the scope shows it).
  local sigma = math.rad(self.pos.cant) * k * (hold and 0.5 or 1)
  local tau = 2.5
  -- Some props want the rifle to lie tilted; holding your breath, you can
  -- bring it most of the way back.
  local lie = math.rad(self.pos.tilt or 0) * k * (hold and 0.3 or 1)
  self.cant = self.cant + (lie - self.cant) / tau * dt + sigma * math.sqrt(2 * dt / tau) * self.cant_rng.gauss()
  local pulse = hold and 0.025 * k * math.max(0, math.sin(t * 2 * math.pi * 1.2)) ^ 8 or 0
  return wx, wy + breathe + pulse
end

function R:aim_view()
  local sx, sy = self.sway_x or 0, self.sway_y or 0
  return self.yaw + (sx + self.recoil.x) / 1000, self.pitch + (sy + self.recoil.y) / 1000
end

-- PRS movement is part of advancing a call. Campaign waits for the
-- scoring result, while standalone events spend a slot on each attempt.
local function advance_match(self)
  local m = self.match
  m.seq_i = m.seq_i + 1
  local st = m.stages[m.i]
  if st.legs and m.seq_i <= #st.seq then
    local leg = Prs.leg_of(st, m.seq_i)
    if leg ~= self.leg then self.moving = { t = Prs.MOVE, leg = leg } end
  end
end

function R:fire()
  if self.campaign and self.campaign.pending then
    return self:message("Waiting for result...", 1)
  end
  local yaw = self.yaw + (self.sway_x or 0) / 1000
  local pitch = self.pitch + (self.sway_y or 0) / 1000
  -- A small, random trigger disturbance.
  local jerk = (self.settings.sway == "off") and 0 or 0.04 * (self.preset.trigger_k or 1)
  yaw = yaw + self.rng.gauss() * jerk / 1000
  pitch = pitch + self.rng.gauss() * jerk / 1000
  local called = self:called_target()
  if self.campaign and called then self.campaign.pending = true end
  local res = S.fire(self.rifle, self.world, self.settings, { yaw = yaw, pitch = pitch },
    { e = self.dial_e, w = self.dial_w }, self.rng, called, { heat = self.heat, cant = self.cant })
  res.wind_call = self.calc.touched and self:calc_cross() or nil
  res.pos = self.pos.id
  self.heat = math.min(1, self.heat + (0.04 + self.preset.recoil * 0.012) * (self.preset.heat_k or 1))
  -- Only the Workshop can fit a new barrel, so without it they do not wear.
  if self.preset.custom and Modes.all then D.wear_shot(self.preset) end
  if self.versus and (self.vmode == "duel" or (self.vmode == "spotter" and self.vrole == "shooter")) then
    self.versus:event("fired")
  end
  self.flights[#self.flights + 1] = { res = res, t = 0, called = called, n = self.shots + 1, round = self.duel and self.duel.round,
    spot = self.duel and self.duel.theirs }
  self._last_res = res
  self.shots = self.shots + 1
  local pitch = 1.15 - math.min(0.4, self.preset.recoil / 30)
  A.play(D.rimfire(self.preset) and "rimfire" or "shot", (self.preset.brake and 1.0 or 0.9) * (self.preset.suppressed and 0.35 or 1), pitch)
  if self.preset.brake then
    -- The brake blasts sideways: louder, and a cloud of dust that hangs in
    -- front of the scope for a moment.
    A.play("blast", 0.8, pitch)
    local col = self.world.venue.grass
    for _ = 1, 7 do
      self.dust[#self.dust + 1] = {
        x = 3 + self.rng.next() * 3, y = (self.world:ground(4, 0)) + 0.4 + self.rng.next() * 0.8, z = self.rng.gauss() * 1.2,
        vx = 0.5, vy = 0.4 + self.rng.next(), vz = self.rng.gauss() * 0.6,
        size = 0.6 + self.rng.next() * 0.5, age = 0, life = 0.9 + self.rng.next() * 0.5,
        r = col[1] * 0.8 + 0.2, g = col[2] * 0.75 + 0.18, b = col[3] * 0.65 + 0.12,
      }
    end
  end
  for i, delay in ipairs(self.venue.echo or {}) do
    A.later(delay, "echo", 0.5 / i * (self.preset.suppressed and 0.35 or 1), pitch)
  end
  -- Recoil: the view jumps and settles a little off.
  local kick = self.preset.recoil * 2.2 * self.pos.recoil
  self.recoil.vy = self.recoil.vy + kick * 14
  self.recoil.vx = self.recoil.vx + self.rng.gauss() * kick * 3
  self.yaw = self.yaw + self.rng.gauss() * self.preset.recoil * 0.03 / 1000
  self.pitch = self.pitch + self.rng.gauss() * self.preset.recoil * 0.03 / 1000
  self.smoke = self.preset.suppressed and 0.45 or (self.preset.brake and 1.0 or 0.8)
  self.bolt = self.preset.dia >= 0.5 and 2.0 or 1.1   -- a .50 is slow to work
  A.later(0.55, "bolt", 0.6)
  if self.drill then
    if not self.campaign then self.drill.n = self.drill.n + 1 end
    self.drill.pending = self.drill.pending + 1
  end
  if self.match and self.match.state == "live" then
    local m = self.match
    self.flights[#self.flights].stage_idx = m.seq_i
    if not self.campaign then advance_match(self) end
    m.pending = m.pending + 1
    m.shots = m.shots + 1
  end
end

-- PRS: the prop to draw, where, and how far out of the way, or nil. As you
-- leave it slides out of the picture, and the next one slides in.
function R:prop_view()
  if self.mode ~= "prs" or not self.match or self.match.state == "summary" then return nil end
  local id, away = self.pos.id, 0
  local mv = self.moving
  if mv then
    local st = self.match.stages[self.match.i]
    id, away = Props.moving(id, st.legs[mv.leg].pos, mv.t, Prs.MOVE)
    if not id then return nil end
  end
  local dx, dy = Props.offset(id, self.sway_x, self.sway_y)
  return id, dx, dy, away
end

-- PRS: on the way to the next prop. The clock keeps running.
function R:update_move(dt)
  local mv, m = self.moving, self.match
  mv.t = mv.t - dt
  if mv.t > 0 then return end
  local st = m.stages[m.i]
  self.leg, self.moving, self.settle = mv.leg, nil, 0
  self.pos = D.position_by_id(st.legs[mv.leg].pos)
  A.play("click", 0.6)
  local n = Prs.left_here(st, m.seq_i)
  self:message(string.format("%s: %d round%s.", self.pos.name, n, n == 1 and "" or "s"), 3)
end

-- The steam of dust a heavy splash throws up.
function R:puff(x, y, z, n, size)
  local col = self.world.venue.grass
  for _ = 1, n do
    self.dust[#self.dust + 1] = {
      x = x + self.rng.gauss() * 0.3, y = y + 0.2 + self.rng.next() * 0.4, z = z + self.rng.gauss() * 0.3,
      vx = self.rng.gauss() * 0.8, vy = 1 + self.rng.next() * 2.5, vz = self.rng.gauss() * 0.8,
      size = (0.25 + self.rng.next() * 0.35) * (size or 1), age = 0, life = 1.4 + self.rng.next(),
      r = col[1] * 0.75 + 0.15, g = col[2] * 0.7 + 0.12, b = col[3] * 0.6 + 0.1,
    }
  end
end

function R:popup(x, y, z, text, color, big)
  self.popups[#self.popups + 1] = { x = x, y = y, z = z, text = text, age = 0, color = color or { 1, 1, 1 }, big = big }
end

-- When a distant hit is heard, say so at the target with how long the sound
-- took: count it and you have the range.
function R:sound_back(delay, word, x, y, z)
  if delay < 0.9 then return nil end
  return function()
    self:popup(x, y, z, string.format("%s %.1f s", word, delay), { 0.78, 0.86, 0.95 })
  end
end

-- Sniper duel: the other shooter fired. The flash arrives at once, the
-- report only after crossing the ground between you.
function R:enemy_fired()
  local tg = self.world.targets[1]
  if not tg then return end
  local d = tg.dist
  -- Their round lands about when mine would, with the same rifle.
  self.incoming = self.duel_t + S.tof(self.rifle, d)
  local delay = d / self.world.sound_speed
  local quiet = self.preset.suppressed
  if not quiet and not tg.hidden then
    self.muzzle_flash = { x = tg.x, y = tg.y + tg.h * 0.15, z = tg.z, t = 0.18 }
  end
  local vol = U.clamp(0.95 - d / 3000, 0.3, 0.8) * (quiet and 0.35 or 1)
  local pitch = A.far_pitch(d)
  A.later(delay, "echo", vol, 1.7 * pitch, function()
    self.reports = (self.reports or 0) + 1
    self.report_t, self.report_delay = 1.8, delay
  end)
  A.later(delay, "thud", vol, 0.65 * pitch)
  for i, e in ipairs(self.venue.echo or {}) do A.later(delay + e, "echo", vol * 0.45 / i, pitch) end
end

-- Sniper duel: the round went where he had been.
function R:resolve_gone(fl)
  local res = fl.res
  local imp = res.impact
  fl.gone = true
  self:make_debrief(fl)
  self:popup(imp.x, imp.y + 0.3, imp.z, "gone", { 1, 0.75, 0.45 }, true)
  A.later(math.sqrt(imp.x ^ 2 + imp.z ^ 2) / self.world.sound_speed, "thud", 0.3, A.far_pitch(imp.x))
  local text = "He was gone before your round got there."
  self:message(text, 5)
  self.log[#self.log + 1] = { n = fl.n, hit = false, text = text }
  self.app:note_spotter_shot()
  local m = self.match
  m.pending = math.max(0, m.pending - 1)
  if m.state == "live" then self.versus:event("near") end
end

function R:resolve(fl)
  local res = fl.res
  if self.duel and self.match.state == "live" and res.impact and res.impact.kind == "target" and fl.round == self.duel.round
    and Duel.gone(self.duel, res.impact.target, fl.spot, self.duel_t) then
    return self:resolve_gone(fl)
  end
  local imp = res.impact
  local w = self.world
  local c = res.call
  local called = fl.called
  if self.campaign then self.campaign.pending = nil end
  local hit = imp and imp.kind == "target"
  local tg_hit = hit and imp.target or nil
  local counts = hit and imp.counts ~= false
  local scored = counts and (not called or tg_hit == called)
  if (self.campaign or (self.match and not self.duel)) and called then fl.scored = not not scored end
  local zone = hit and imp.zone or nil
  local pts = scored and Targets.points(tg_hit.dist, zone) or 0
  if scored and self.vmode == "duel" then pts = ({ A = 4, C = 2, D = 1 })[zone] or 1 end
  if scored and self.mode == "prs" then pts = 1 end
  local live_scored = self.match or self.drill
  -- How far the miss was, in metres at the plate.
  local miss_m = c and math.sqrt(c.up ^ 2 + c.right ^ 2) * c.rho / 1000 or nil
  local near = (not hit) and c and miss_m < math.max(1.2, c.target.w * 1.5)

  -- Everything downrange is heard only once its sound has travelled back.
  if hit then
    local tg = tg_hit
    tg.swing_v = tg.swing_v + U.clamp(imp.lat / tg.w * 6, -2, 2) + 1.5
    tg.flash = 0.12
    tg.marks[#tg.marks + 1] = { imp.lat, imp.vert }
    if #tg.marks > R.MAX_MARKS then table.remove(tg.marks, 1) end
    local d = math.sqrt(imp.x ^ 2 + imp.y ^ 2 + imp.z ^ 2)
    local delay = d / w.sound_speed
    local vol = U.clamp(1.2 - d / 2500, 0.25, 1)
    local far = A.far_pitch(d)
    local function back(word) return self:sound_back(delay, word, tg.x, tg.y - tg.h * 0.2, tg.z) end
    if tg.kind == "gong" then
      A.later(delay, "gong", vol, tg.pitch * far, back("gong"))
      tg.swing_v = tg.swing_v + 1.2
    elseif tg.kind == "popper" then
      A.later(delay, "ding", vol, 1.5 * far, back("ding"))
      w:drop(tg)
    elseif tg.kind == "bull" and not counts then
      A.later(delay, "ding", vol * 0.6, 0.55 * far, back("tick"))
    elseif tg.kind == "ipsc" or tg.kind == "walker" then
      A.later(delay, "thud", vol * 0.7, far, back("thwack"))
    else
      A.later(delay, "ding", vol, far, back("ding"))
    end
  elseif imp then
    local d = math.sqrt(imp.x ^ 2 + imp.y ^ 2 + imp.z ^ 2)
    -- A splash right beside the plate is a bigger, closer-looking puff.
    local close_splash = false
    if c then
      local dxm, dzm = imp.x - (c.tx or c.target.x), imp.z - (c.tz or c.target.z)
      close_splash = math.sqrt(dxm * dxm + dzm * dzm) < 12
    end
    self:puff(imp.x, imp.y, imp.z, close_splash and 18 or 9, close_splash and 1.6 or 1)
    A.later(d / w.sound_speed, "thud", U.clamp((close_splash and 1.0 or 0.8) - d / 2500, 0.1, 0.7), A.far_pitch(d))
  end
  if near then
    -- The bullet went past close enough to hear.
    local tgp = c.target
    A.later(math.sqrt(tgp.x ^ 2 + tgp.z ^ 2) / w.sound_speed + 0.1, "whiz", U.clamp(0.7 - tgp.dist / 3500, 0.15, 0.6))
  end

  local db = self:make_debrief(fl)
  local an = db and db.an

  -- Popup over the target.
  if hit then
    local lift = tg_hit.h * 0.6 + 0.5
    if scored and tg_hit.kind ~= "plate" and zone and zone ~= "core" then
      local zc = { A = { 0.55, 1, 0.55 }, C = { 1, 0.85, 0.35 }, D = { 1, 0.6, 0.4 } }
      self:popup(tg_hit.x, tg_hit.y + lift, tg_hit.z, string.format("%s +%d", zone, pts), zc[zone], true)
    elseif scored then
      self:popup(tg_hit.x, tg_hit.y + lift, tg_hit.z, string.format("+%d", pts), { 0.7, 1, 0.7 }, true)
    elseif not counts then
      self:popup(tg_hit.x, tg_hit.y + lift, tg_hit.z, "edge", { 1, 0.6, 0.45 })
    else
      local label = self.campaign and ("T" .. tg_hit.n .. " +0") or "wrong plate"
      self:popup(tg_hit.x, tg_hit.y + lift, tg_hit.z, label, { 1, 0.6, 0.45 })
    end
  elseif near then
    self:popup(c.tx or c.target.x, (c.ty or c.target.y) + c.target.h * 0.6 + 0.5, c.tz or c.target.z, "close!", { 1, 0.85, 0.5 })
  end

  -- The call.
  local ctx = {
    style = self.settings.spotter_style, level = self.spotter_level, rng = self.rng, tg = tg_hit or (c and c.target),
    called = called, near = near, unit = U.angle_name(),
  }
  if scored then
    ctx.result, ctx.dist, ctx.vel, ctx.zone, ctx.pts = "hit", U.dist(tg_hit.dist), U.velocity(imp.v), zone, pts
    ctx.popper, ctx.gong = tg_hit.kind == "popper", tg_hit.kind == "gong"
  elseif hit and not counts then
    ctx.result = "edge"
  elseif hit and called then
    ctx.result = "wrong"
  elseif c then
    local up, rt = c.up / U.angle_unit_mil(), c.right / U.angle_unit_mil()
    ctx.result = "miss"
    ctx.up_n, ctx.right_n = U.ang(math.abs(c.up)), U.ang(math.abs(c.right))
    ctx.up_dir, ctx.right_dir = up >= 0 and "high" or "low", rt >= 0 and "right" or "left"
  elseif imp then
    ctx.result = "dirt"
    ctx.ground = U.dist(math.sqrt(imp.x ^ 2 + imp.z ^ 2))
  else
    ctx.result = "none"
  end
  if an and not (self.match and self.match.state == "live") and not self.drill and not self.no_meter then
    ctx.wind = Spotter.wind_read(self.spotter_level, an.eff_wind, db.gusty, self.rng, U.speed_value, U.speed_unit())
    -- The biggest cause, other than the dialled solution, for the coach.
    local best, bv = nil, 0.15
    for _, r2 in ipairs(an.rows) do
      local mag = math.sqrt(r2.v * r2.v + r2.h * r2.h)
      if r2.key ~= "dial" and r2.key ~= "hold" and mag > bv then best, bv = r2, mag end
    end
    if best then ctx.cause = string.format("%s, %s %s", best.name:lower(), U.ang(bv), U.angle_name()) end
  end
  local text
  if self.vmode == "spotter" and self.vrole == "shooter" then
    text = scored and ("Hit." .. (zone and (" " .. zone .. " zone.") or "")) or "Shot away. Wait for your spotter."
  elseif self.settings.spotter then
    text = Spotter.line(ctx)
  else
    text = scored and "Hit." or (hit and not counts and "Edge." or "Miss.")
  end
  if self.campaign and called and not scored and (not self.match or self.match.state == "live") then
    if hit then
      text = tg_hit ~= called and ("Hit T" .. tg_hit.n .. ".") or "Edge. No score."
    end
    local retry = "Retry T" .. called.n .. "."
    if Fonts.medium:getWidth(text .. "  " .. retry) > 616 then text = "Miss." end
    text = text .. "  " .. retry
  end
  self:message(text, 5)
  if not self.guest then
    self.app:note_spotter_shot()
    self.spotter_level = Spotter.level(self.app.career.spotter_n)
  end

  if scored then
    self.hits = self.hits + 1
    if zone and Targets.ZONE_VALUE[zone] then self.zones[zone] = (self.zones[zone] or 0) + 1 end
    if self.welcome == "plate" then self.welcome = "debrief" end
    if self.campaign and self.mode == "range" and self.hits == 1 then
      self.finish_pending = fl.n
      self.first_badge = not self.app.career.badges.first_hit
    end
    local rec = not self.guest and self.app:note_hit(self, tg_hit, zone)
    if rec then self:message(text .. "   " .. rec, 7) end
  elseif not self.guest then
    self.app:note_miss()
  end
  Coach.landed(self, res)

  if self.drill then
    local d = self.drill
    d.pending = math.max(0, d.pending - 1)
    if scored then
      d.hits = d.hits + 1
      if self.campaign then
        if not d.retry then d.first_try = (d.first_try or 0) + 1 end
        d.n, d.retry = d.n + 1, false
      end
    elseif self.campaign then
      d.retry = true
    end
    if db and db.call_err then
      d.errs[#d.errs + 1] = math.abs(db.call_err) / B.MPS_PER_MPH
      d.strength[#d.strength + 1] = db.call_strength / B.MPS_PER_MPH
    end
    if d.n > d.total and d.pending == 0 then
      d.state = "done"
      local mean = 0
      for _, e in ipairs(d.errs) do mean = mean + e end
      mean = (#d.errs > 0) and mean / #d.errs or nil
      d.mean_err = mean
      -- Keep all three medals attainable even though every completed
      -- campaign drill now has ten hits. Retrying always clears the step.
      local base = self.campaign and (d.first_try or 0) or d.hits
      d.points = base + ((mean and mean < 1.5) and 3 or 0)
      if self.app.add_points then self.app:add_points(d.points, "Wind Drill") end
      self.app:note_drill(mean)
    end
  end
  self.log[#self.log + 1] = { n = fl.n, hit = scored, text = text }
  if self.versus then
    if self.vmode == "spotter" and self.vrole == "shooter" then
      local an = db and db.an
      self.versus:event("shot", fl.n, scored and 1 or 0, an and string.format("%.2f", an.up) or "x",
        an and string.format("%.2f", an.right) or "x", called and called.n or 0, called and string.format("%.0f", called.dist) or 0)
    elseif self.vmode == "duel" and scored then
      -- A round still in the air when its duel round ended counts for nothing.
      if self.match.state == "live" and fl.round == self.duel.round then
        self.versus:event("hit", zone or "D", pts, fl.round)
      end
    elseif self.vmode == "duel" and near then
      self.versus:event("near")
    end
  end
  if self.match then
    local m = self.match
    m.pending = math.max(0, m.pending - 1)
    if m.state == "live" and scored and (not self.duel or fl.round == self.duel.round) then
      m.stage_hits = m.stage_hits + 1
      m.stage_points = m.stage_points + pts
      m.hits = m.hits + 1
      if zone == "A" then m.stage_a = (m.stage_a or 0) + 1 end
      if tg_hit.kind == "gong" then m.stage_gongs = (m.stage_gongs or 0) + 1 end
      if fl.stage_idx == 1 then m.first_hit = true end
      if self.campaign then advance_match(self) end
    end
    if m.state == "live" and not self.duel and m.seq_i > #m.stages[m.i].seq and m.pending == 0 then
      self:end_stage("complete")
    elseif scored then
      self:season_mark()
    end
  end
end

-- What the debrief screen shows about a shot: the miss split into causes
-- and the path as seen from the side and from above.
function R:make_debrief(fl)
  local res = fl.res
  local inp = res.inp
  local ok, an = pcall(S.analyze, self.rifle, self.world, self.settings, res)
  if not ok then an = nil end
  local db = { n = fl.n, an = an, match_live = self.match and self.match.state == "live", gone = fl.gone }
  if inp and #res.flight > 1 then
    local yaw, pitch = inp.yaw, inp.pitch
    local cy, sy, tp = math.cos(yaw), math.sin(yaw), math.tan(pitch)
    local imp = res.impact
    local t_end = imp and imp.t or math.huge
    local pts = {}
    local last_d = 0
    local end_d
    if an then end_d = (an.tx * cy + an.tz * sy) * 1.08 end
    for _, p in ipairs(res.flight) do
      local d = p.x * cy + p.z * sy
      if p.t > t_end then break end
      if end_d and d > end_d and not imp then break end
      pts[#pts + 1] = { d = d, h = p.y - d * tp, lat = -p.x * sy + p.z * cy,
        g = self.world:ground(p.x, p.z) - d * tp }
      last_d = d
    end
    if imp then
      local d = imp.x * cy + imp.z * sy
      pts[#pts + 1] = { d = d, h = imp.y - d * tp, lat = -imp.x * sy + imp.z * cy, g = imp.y - d * tp }
    end
    local chart = { pts = pts, zones = {} }
    if an then
      local tg = an.target
      local td = an.tx * cy + an.tz * sy
      chart.plate = { d = td, h = tg.y - td * tp, w = tg.w, hh = tg.h, lat = -an.tx * sy + an.tz * cy, n = tg.n }
    end
    for i, zn in ipairs(self.world.zones) do
      chart.zones[i] = {
        start = zn.start / math.max(cy, 0.2),
        flown = inp.shot.wind[i].cross, now = inp.now_wind[i].cross,
        vert = inp.shot.wind[i].vert,
        k = zn.terrain_k, relief = zn.relief,
      }
    end
    if self.settings.ghost and an and not an.hit then
      local g = S.ghost(self.rifle, self.settings, res)
      if g then
        chart.ghost = {}
        for _, p in ipairs(g) do
          local d = p.x * cy + p.z * sy
          chart.ghost[#chart.ghost + 1] = { d = d, h = p.y - d * tp, lat = -p.x * sy + p.z * cy }
        end
        db.ghost_end = g[#g]
      end
    end
    db.chart = chart
    local gsum = 0
    for i = 1, #inp.shot.wind do gsum = gsum + math.abs(inp.shot.wind[i].cross - inp.now_wind[i].cross) end
    db.gusty = gsum / math.max(1, #inp.shot.wind) > 1.0 * B.MPS_PER_MPH
  end
  if an then
    local hv = 0
    for _, r in ipairs(an.rows) do
      local mag = math.sqrt(r.v * r.v + r.h * r.h)
      local c = self.stats.causes[r.key] or { sum = 0, n = 0 }
      c.sum, c.n = c.sum + mag, c.n + 1
      self.stats.causes[r.key] = c
    end
    if not an.hit then
      self.stats.miss_sum = self.stats.miss_sum + math.sqrt(an.up ^ 2 + an.right ^ 2)
      self.stats.miss_n = self.stats.miss_n + 1
    end
    if res.wind_call and an.eff_wind then
      db.call = res.wind_call
      db.call_err = res.wind_call - an.eff_wind
      -- Positive: you called the wind stronger than it was (in its direction).
      local dir = an.eff_wind >= 0 and 1 or -1
      db.call_strength = db.call_err * dir
      if math.abs(an.eff_wind) > 0.5 * B.MPS_PER_MPH then
        self.stats.calls[#self.stats.calls + 1] = { err = db.call_err, strength = db.call_strength }
      end
    end
  end
  self.debriefs[#self.debriefs + 1] = db
  if #self.debriefs > 30 then table.remove(self.debriefs, 1) end
  if self.overlay ~= "debrief" then self.db_i = #self.debriefs end
  if not self.guest and self.app.log_shot then
    pcall(self.app.log_shot, self.app, self, fl, db)
  end
  return db
end

-- Takes cover (duel): hidden and safe for a moment, then a pause before the next time.
function R:take_cover()
  if self.cover_t > 0 or self.cover_cd > 0 then return false end
  self.cover_t = 1.8
  self.duel.moved = false
  -- Diving from a round already on its way: stay down until it has passed,
  -- and be slow to manage it again.
  self.dived = Duel.beats(self.duel_t, self.incoming)
  if self.dived then
    self.cover_t = math.max(self.cover_t, self.incoming - self.duel_t + 0.4)
    self:message(string.format("You dive. Cover again %d s after you are up.", Duel.DIVE_REST), 3)
  end
  self.versus:event("duck", 1)
  return true
end

-- Duel: while down, crawl one spot to the left (-1) or right (1). One move
-- each time you take cover.
function R:crawl(dir)
  local d = self.duel
  if not d or self.cover_t <= 0 then return false end
  if d.moved then self:message("One move each time you are down.", 1.5); return false end
  local to = d.mine + dir
  if to < -1 or to > 1 then self:message("No more cover that way.", 1.5); return false end
  d.mine, d.moved = to, true
  self.cover_t = math.max(self.cover_t, Duel.CRAWL)
  Duel.place(d, self.world.targets[1])
  self.versus:event("pos", to)
  A.play("click", 0.5)
  self:message(dir < 0 and "Crawled left." or "Crawled right.", 1.5)
  return true
end

-- Duel: a round is decided. me, them = the points scored in it.
function R:duel_round_over(me, them)
  local m, d, v = self.match, self.duel, self.versus
  local who = Duel.score_round(d, me, them)
  m.score = m.score + me
  m.stage_points, d.taken = 0, 0
  m.state = "break"
  d.break_t = Duel.BREAK
  -- Both of us start the next round up, in the middle spot.
  if self.cover_t > 0 then v:event("duck", 0) end
  self.cover_t, self.cover_cd = 0, 0
  self.dived, self.owed, self.incoming, d.down_at = false, nil, nil, nil
  if d.mine ~= 0 then
    d.mine = 0
    Duel.place(d, self.world.targets[1])
    v:event("pos", 0)
  end
  A.play("beep", 0.8)
  self.msg, self.msg_t = nil, 0
  return who
end

function R:duel_next_round()
  local m, d = self.match, self.duel
  if Duel.over(d) then
    m.state = "summary"
    self:finish_match()
    return
  end
  d.round = d.round + 1
  m.state = "live"
  m.seq_i, m.time_left = 1, d.time
  m.stage_hits = 0
  self.world.targets[1].marks = {}
  A.play("beep", 0.8)
  self:message("Round " .. d.round .. ". Go!", 3)
end

-- Keeps the duel's rounds: the host decides each one.
function R:duel_rules()
  local m, d, v = self.match, self.duel, self.versus
  if m.state == "summary" then return end
  if v.state == "lost" then
    if m.state ~= "break" then m.score = m.score + m.stage_points; m.stage_points = 0 end
    d.lost = true
    m.state = "summary"
    self:finish_match()
    return
  end
  if v.role ~= "host" or (m.state ~= "live" and m.state ~= "brief") then return end
  local me, them = m.stage_points, d.taken
  if me >= d.target or them >= d.target or (m.state == "live" and m.time_left <= 0) then
    v:event("round", d.round, me, them)
    self:duel_round_over(me, them)
  end
end

-- What the other device tells us.
function R:versus_events()
  local v = self.versus
  while true do
    local ev = v:poll()
    if not ev then break end
    local a = ev.args
    if ev.kind == "duck" and self.vmode == "duel" then
      local tg = self.world.targets[1]
      if tg then
        local down = (a[1] == "1")
        if not down then self.duel.down_at = nil
        elseif not tg.hidden then self.duel.down_at = self.duel_t end
        tg.hidden = down
      end
    elseif ev.kind == "hit" and self.vmode == "duel" then
      local pts = U.clamp(tonumber(a[2]) or 1, 0, 4)
      local st = self.match.state
      if (tonumber(a[3]) or self.duel.round) == self.duel.round and (st == "live" or st == "brief") then
        self.duel.taken = self.duel.taken + pts
        self.taken = (self.taken or 0) + pts
        self.hit_flash = 0.7
        -- A hit puts you down, but does not shorten a wait left from a dive.
        if self.cover_cd > Duel.REST then self.owed = self.cover_cd end
        self.cover_t, self.cover_cd, self.duel.moved, self.dived = 3, 0, false, false
        v:event("duck", 1)
        A.play("gong", 0.4)
        self:message(string.format("HIT! %s zone, %d against you.", tostring(a[1]), pts), 3)
      end
    elseif ev.kind == "pos" and self.vmode == "duel" then
      self.duel.theirs = Duel.spot(a[1])
      local tg = self.world.targets[1]
      if tg then Duel.place(self.duel, tg); tg.marks = {} end
    elseif ev.kind == "round" and self.vmode == "duel" then
      local st = self.match.state
      if tonumber(a[1]) == self.duel.round and (st == "live" or st == "brief") then
        -- The host's tally: its points first, ours second.
        self:duel_round_over(tonumber(a[3]) or 0, tonumber(a[2]) or 0)
      end
    elseif ev.kind == "fired" and self.vmode == "duel" then
      self:enemy_fired()
    elseif ev.kind == "near" and self.vmode == "duel" then
      A.play("whiz", 0.8)
      self:message("A round cracks past you!", 2)
    elseif ev.kind == "corr" then
      local up, right = tonumber(a[1]) or 0, tonumber(a[2]) or 0
      local txt = string.format("%s, %s", (math.abs(up) < 0.005) and "elevation ok" or (U.ang(math.abs(up)) .. (up > 0 and " up" or " down")),
        (math.abs(right) < 0.005) and "windage ok" or (U.ang(math.abs(right)) .. (right > 0 and " right" or " left")))
      self.spot_text = "Come " .. txt
      self.spot_hud = string.format("%s %s  %s %s", up >= 0 and "U" or "D", U.ang(math.abs(up)), right >= 0 and "R" or "L", U.ang(math.abs(right)))
      self:message("SPOTTER: " .. self.spot_text, 9)
      A.play("beep", 0.6)
    elseif ev.kind == "wind" then
      local mph = tonumber(a[1]) or 0
      local txt = math.abs(mph) < 1 and "wind light" or string.format("wind about %.0f %s from the %s",
        math.abs(U.speed_value(math.abs(mph) * B.MPS_PER_MPH)), U.speed_unit(), mph > 0 and "left" or "right")
      self.spot_wind = txt
      self.spot_wind_hud = math.abs(mph) < 1 and "wind light" or string.format("wind %.0f %s", math.abs(U.speed_value(math.abs(mph) * B.MPS_PER_MPH)), mph > 0 and "from L" or "from R")
      self:message("SPOTTER: " .. txt, 8)
      A.play("beep", 0.6)
    end
  end
end

-- A duel's clock belongs to both players. It runs on behind the pause menu
-- and Settings; other modes stand still there.
function R:duel_clock(elapsed)
  local m, d = self.match, self.duel
  if m.state == "live" then
    m.time_left = math.max(0, m.time_left - elapsed)
  elseif m.state == "break" then
    d.break_t = d.break_t - elapsed
    if d.break_t <= 0 then self:duel_next_round() end
  end
end

-- One frame of a Wi-Fi match while this player is in a menu.
function R:run_behind(dt, elapsed)
  self:pump_versus(dt)
  if self.duel then self:duel_clock(elapsed or dt) end
end

-- Keeps the Wi-Fi session going (also while the pause menu is open).
function R:pump_versus(dt)
  local v, m = self.versus, self.match
  if not v then return end
  v.clock = self.world.time
  if self.duel_t then self.duel_t = self.duel_t + dt end
  if m then
    v:set_score(m.score + (m.state == "live" and m.stage_points or 0), m.stage_hits or 0, m.shots or 0,
      m.state == "done" or m.state == "summary")
  end
  v:update(dt)
  self:versus_events()
  -- Spotter round: tell the spotter which target is up.
  if self.vmode == "spotter" and self.vrole == "shooter" and m and m.state == "live" then
    local tg = self:called_target()
    if tg and tg ~= self.last_called then
      self.last_called = tg
      v:event("tgt", tg.n, string.format("%.1f", tg.dist), string.format("%.2f", tg.w), string.format("%.2f", tg.h), tg.kind or "plate")
    end
  end
  if self.vmode == "duel" and m then
    if self.muzzle_flash then
      self.muzzle_flash.t = self.muzzle_flash.t - dt
      if self.muzzle_flash.t <= 0 then self.muzzle_flash = nil end
    end
    self.report_t = math.max(0, (self.report_t or 0) - dt)
    self.hit_flash = math.max(0, (self.hit_flash or 0) - dt)
    if self.cover_t > 0 then
      self.cover_t = self.cover_t - dt
      if self.cover_t <= 0 then
        self.cover_t, self.cover_cd = 0, self.dived and Duel.DIVE_REST or math.max(Duel.REST, self.owed or 0)
        self.dived, self.owed = false, nil
        v:event("duck", 0)
      end
    else
      self.cover_cd = math.max(0, self.cover_cd - dt)
    end
    self:duel_rules()
  end
  if m and not self.duel and m.state == "summary" and not m.versus_checked and v.opp.known and v.opp.done then
    m.versus_checked = true
    if m.score > v.opp.score then
      m.badge = self.app:award("duelist")
      m.versus_result = "win"
    else
      m.versus_result = m.score < v.opp.score and "loss" or "tie"
    end
  end
  if v.state == "lost" and not self.versus_lost then
    self.versus_lost = true
    self:message("Lost contact with " .. (v.peer_name or "the other shooter") .. ".", 6)
  end
end

function R:update(dt, elapsed)
  elapsed = elapsed or dt
  self:pump_versus(dt)
  if self.pause then
    if self.duel then self:duel_clock(elapsed) end
    return self:update_pause(dt)
  end
  if self.arcade and require("src.arcade").tick(self) then return end
  if self.finish_choice then
    if I.pressed("a") then return self:leave() end
    if I.pressed("b") or I.pressed("start") then
      self.finish_choice = nil
      if I.pressed("start") then self.pause = { sel = 1 } end
    end
    return
  end
  -- Both Daily players start the course at the same simulation time, even
  -- when handing the device over takes a while.
  if self.daily_key and self.match.state == "brief" then
    if I.pressed("a") then self:go_live()
    elseif I.pressed("b") then self:leave() end
    return
  end
  if self.daily_key and not self.campaign and self.match.state == "done" and #self.flights == 0 then
    return Daily.finish(self)
  end
  self.time = self.time + dt
  local w = self.world
  w:update(dt)
  self.heat = self.heat * math.exp(-dt / 90)
  if math.floor(w.time / 20) ~= math.floor((w.time - dt) / 20) then S.set_temp(self.rifle, w.temp) end
  -- Free practice: now and then a front comes through. It is booked a few
  -- seconds ahead, so rounds already in the air are not touched.
  if self.next_front and w.time >= self.next_front then
    self.front_due = w:add_front(w.time + 8, self.front_rng)
    self.next_front = w.time + self.front_rng.range(150, 300)
  end
  if self.front_due and w.time >= self.front_due.t then
    self.front_due = nil
    if self.settings.spotter then self:message("Spotter: the wind is changing. Watch the flags and mirage.", 5) end
  end
  A.update(dt)
  if self.msg_t > 0 then self.msg_t = self.msg_t - dt end
  Coach.update(self, dt)
  do -- wind noise follows the wind at the shooter, gusts included
    local z = w.zones[1]
    A.set_ambient(U.clamp(z.speed / (14 * B.MPS_PER_MPH), 0.05, 1) * (self.settings.detail == "low" and 0.6 or 1))
  end

  local m = self.match
  if self.drill and self.drill.state == "done" then
    if I.pressed("a") and #self.flights == 0 then
      I.consume("a")
      if self.campaign then return Campaign.finish(self) end
      return self.app:go_title()
    end
  end
  if m then
    if m.state == "brief" then
      if I.pressed("b") then self:leave(); return end
      if I.pressed("a") then self:go_live(); I.consume("a") end
    elseif m.state == "live" then
      tick_stage(self, elapsed)
    elseif m.state == "break" then
      self:duel_clock(elapsed)
    elseif m.state == "done" then
      if I.pressed("a") and #self.flights == 0 then
        I.consume("a")
        if m.i < #m.stages then
          m.i = m.i + 1
          self:start_brief()
        else
          m.state = "summary"
          self:finish_match()
          if self.season or self.campaign then return end
        end
      end
    elseif m.state == "summary" then
      if self.challenge then
        if I.pressed("a") then
          self.app:save_log()
          self.app:start_range("challenge", self.preset, self.venue, { challenge = self.challenge, seed = self.challenge_seed, postcard=self.postcard })
          return
        elseif I.pressed("b") then
          if self.postcard then return self:leave() end
          self.app:go_challenges(self.challenge)
          return
        end
      end
      if I.pressed("a") or I.pressed("b") then self:leave(); return end
    end
  end

  -- Aim: the stick moves the line of sight; speed scales with the field
  -- of view, the right stick is a fine adjust.
  local hf = Scope.half_fov(self.mag)
  local st = I.stick
  local function curve(v) return v * math.abs(v) end
  self.yaw = self.yaw + (curve(st.lx) * 1.1 + st.rx * 0.18) * hf * dt
  self.pitch = self.pitch - (curve(st.ly) * 1.1 + st.ry * 0.18) * hf * dt
  self.yaw = U.clamp(self.yaw, -0.25, 0.25)
  self.pitch = U.clamp(self.pitch, -0.35, 0.35)

  local live = not m or m.state == "live"
  if self.overlay == "debrief" then
    if I.pressed("left") then self.db_i = math.max(1, self.db_i - 1) end
    if I.pressed("right") then self.db_i = math.min(#self.debriefs, self.db_i + 1) end
    if I.pressed("b") then self.overlay = nil; I.consume("b") end
  elseif self.overlay == "calc" then
    self:update_calc()
  elseif self.overlay ~= "list" then
    if I.down("zoomin") then self.mag = math.min(self.mag_max, self.mag * (1 + 1.2 * dt)) end
    if I.down("zoomout") then self.mag = math.max(self.mag_min, self.mag / (1 + 1.2 * dt)) end
    local click = U.click_mil()
    local function turret(de, dw)
      self.dial_e = U.clamp(U.round(self.dial_e / click + de) * click, -5, 35)
      self.dial_w = U.clamp(U.round(self.dial_w / click + dw) * click, -12, 12)
      A.play("click", 0.5)
    end
    if I.pressed("up") then turret(1, 0) end
    if I.pressed("down") then turret(-1, 0) end
    if self.duel and self.cover_t > 0 and m.state == "live" then
      -- Down behind cover, left and right crawl instead of dialling.
      if I.pressed("right") then self:crawl(1) end
      if I.pressed("left") then self:crawl(-1) end
    else
      if I.pressed("right") then turret(0, 1) end
      if I.pressed("left") then turret(0, -1) end
    end
    -- Zeroing the turrets takes a double press, so a stray B cannot lose
    -- a dialled solution.
    if I.pressed("b") and (not m or m.state == "live") and (self.dial_e ~= 0 or self.dial_w ~= 0) then
      if self.zero_arm and self.time <= self.zero_arm then
        self.zero_arm = nil
        self.dial_e, self.dial_w = 0, 0
        A.play("click", 0.5); A.later(0.06, "click", 0.5)
        self:message("Turrets back to zero.", 2)
      else
        self.zero_arm = self.time + 0.6
        A.play("click", 0.3)
        self:message(I.prompt("Press {b} again to zero the turrets."), 1)
      end
    end
  end
  if I.pressed("a") and live and self.overlay ~= "calc" then self:do_lase() end
  local function toggle(name)
    if self.overlay == name then self.overlay = nil else self.overlay = name end
  end
  if I.pressed("x") then
    if self.no_meter then
      self:message("No weather meter on this stage.", 2)
    elseif self.vmode == "duel" then
      if live and not self:take_cover() then self:message("Cover not ready.", 1.5) end
    elseif self.vmode == "spotter" then
      self:message("Your spotter has the wind.", 2)
    else
      toggle("kestrel")
    end
  end
  if I.pressed("y") then
    local h = (self.field or self.vmode == "spotter") and "card" or self.settings.help
    if self.drill or h == "calc" then
      toggle("calc")
      if self.overlay == "calc" then self:calc_open() end
    elseif h == "card" then toggle("dope")
    else self:message("Ballistic help is off (Settings).", 3) end
  end
  if I.pressed("select") then
    if self.overlay == "debrief" then self.overlay = "list"
    elseif self.overlay == "list" then self.overlay = nil
    elseif #self.debriefs > 0 then self.overlay = "debrief"; self.db_i = #self.debriefs
    else self.overlay = "list" end
    if self.overlay == "debrief" and self.welcome == "debrief" then
      self.welcome = nil
      self.app.career.range_intro_done = true
      self.app:save()
      self:message("First Range Day complete. Stay as long as you like.", 6)
    end
  end
  if I.pressed("start") and not (self.arcade and m.state == "done") then
    A.set_ambient(0)
    self.finish_pending = nil
    self.pause = { sel = 1 }
    I.consume("start")
    return
  end

  if self.moving and m and m.state == "live" then self:update_move(dt) end
  self.sway_x, self.sway_y = self:sway(dt)

  -- Recoil spring.
  local rc = self.recoil
  rc.vy = rc.vy + (-rc.y * 60 - rc.vy * 11) * dt
  rc.y = rc.y + rc.vy * dt
  rc.vx = rc.vx + (-rc.x * 60 - rc.vx * 11) * dt
  rc.x = rc.x + rc.vx * dt
  if (self.smoke or 0) > 0 then self.smoke = math.max(0, self.smoke - dt * 0.72) end

  self.bolt = math.max(0, self.bolt - dt)
  if I.pressed("fire") and live then
    if self.bolt > 0 then
      -- still cycling
    elseif self.duel and self.cover_t > 0 then
      self:message("You are down behind cover.", 1.5)
    elseif self.moving then
      self:message("Still moving.", 1)
    elseif m and m.seq_i > #m.stages[m.i].seq then
      self:message("Stage complete: no rounds left.", 2)
    elseif self.drill and self.drill.n > self.drill.total then
      self:message("Drill complete.", 2)
    else
      self:fire()
    end
  end

  -- Slow motion for the last moment of a long flight, and the camera that
  -- follows it in.
  local sm = self.settings.slowmo
  local focus, slowing = nil, false
  for i = #self.flights, 1, -1 do
    local fl = self.flights[i]
    local timed = m and m.state == "live" and not self.duel and not fl.done
    local remaining = fl.res.tof - (timed and (fl.stage_time or 0) or fl.t)
    fl.slow = sm ~= "off" and not self.duel and not fl.done and fl.res.tof >= 0.7 and remaining < 0.45
    if fl.slow then
      slowing = true
      focus = fl
    end
    if timed then
      -- Ease only the animation. The timed result comes from tick_stage.
      fl.t = fl.slow and (fl.res.tof - remaining * remaining / 0.45) or (fl.stage_time or 0)
    else
      fl.t = fl.t + dt * (fl.slow and 0.25 or 1)
    end
    if not timed and not fl.done and fl.t >= fl.res.tof then
      fl.done = true
      fl.done_at = self.time
      self:resolve(fl)
    end
    if fl.done and sm ~= "off" and fl.res.tof >= 0.7 and self.time - fl.done_at < 0.9 then focus = focus or fl end
    if fl.done and fl.t > fl.res.tof + 0.5 and self.time - (fl.done_at or 0) > 0.9 then table.remove(self.flights, i) end
  end
  -- Let the first success play out. Already continuing or opening the
  -- pause menu should never interrupt the player's chosen path.
  if self.finish_pending and #self.flights == 0 and not self.overlay then
    if self.shots == self.finish_pending then self.finish_choice = true end
    self.finish_pending = nil
  end
  self.slowing = slowing
  -- Impact camera: eases onto the plate, lets go if the stick moves.
  local cm = self.cam
  local stick = math.max(math.abs(I.stick.lx), math.abs(I.stick.ly), math.abs(I.stick.rx), math.abs(I.stick.ry))
  local want = (sm == "cam" and focus and stick < 0.35) and 1 or 0
  if want == 1 then
    local c2 = focus.res.call
    local tgf = (focus.res.impact and focus.res.impact.target) or (c2 and c2.target)
    cm.target = tgf or cm.target
  end
  cm.b = cm.b + (want - cm.b) * math.min(1, dt * (want == 1 and 5 or 9))
  if cm.b < 0.01 then cm.b = 0 end
  for i = #self.popups, 1, -1 do
    local p = self.popups[i]
    p.age = p.age + dt
    if p.age > 2.2 then table.remove(self.popups, i) end
  end
  for i = #self.dust, 1, -1 do
    local p = self.dust[i]
    p.age = p.age + dt
    local zn = w:zone_at(p.x)
    p.vx = p.vx + (zn.wx - p.vx) * dt * 0.8
    p.vz = p.vz + (zn.wz - p.vz) * dt * 0.8
    p.vy = p.vy - 2.5 * dt
    p.x, p.y, p.z = p.x + p.vx * dt, math.max(p.y + p.vy * dt, w:ground(p.x, p.z)), p.z + p.vz * dt
    p.size = p.size + dt * 0.5
    if p.age > p.life then table.remove(self.dust, i) end
  end
  if self.lase then self.lase.t = self.lase.t - dt; if self.lase.t <= 0 then self.lase.keep = true end end
end

function R:do_lase()
  if self.field then
    if self.lase_left <= 0 then self:message("Rangefinder battery is flat. Mil-range it.", 3); return end
    self.lase_left = self.lase_left - 1
  end
  local yaw, pitch = self:aim_view()
  local d, tg = self.world:raycast(yaw, pitch, 5000)
  A.play("beep", 0.5)
  if d then
    -- Rangefinders are good, not perfect: a metre or so at distance, and a
    -- couple of tenths of a degree on the angle. Readout to 1 yd / 1 m.
    local unit = U.metric() and 1 or B.M_PER_YD
    d = U.round((d + self.rng.gauss() * (0.3 + d * 0.0004)) / unit) * unit
    pitch = pitch + self.rng.gauss() * 0.0025
    self.lase = { d = d, angle = pitch, t = 6, target = tg }
    if tg then self.lased[tg.n] = d end
  else
    self.lase = { d = nil, t = 3 }
  end
  Coach.lase(self, tg)
end

---------------------------------------------------------------------------
-- Ballistic calculator
---------------------------------------------------------------------------

-- Crosswind of the calculator's wind call (m/s, + blowing left to right).
function R:calc_cross()
  local c = self.calc
  return -c.speed * math.sin(c.clock * math.pi / 6)
end

function R:calc_solve()
  local c = self.calc
  local down = -c.speed * math.cos(c.clock * math.pi / 6)
  c.sol = S.solve(self.rifle, self.world, self.settings, c.range, c.angle, down, self:calc_cross(), self.yaw)
  c.dirty = false
end

function R:calc_open()
  local c = self.calc
  if self.lase and self.lase.d then
    c.range, c.angle = self.lase.d, self.lase.angle
  end
  self:calc_solve()
end

local CALC_FIELDS = 4

function R:update_calc()
  local c = self.calc
  if I.pressed("up") then c.field = (c.field - 2) % CALC_FIELDS + 1 end
  if I.pressed("down") then c.field = c.field % CALC_FIELDS + 1 end
  local dir = (I.pressed("right") and 1 or 0) - (I.pressed("left") and 1 or 0)
  local coarse = (I.pressed("zoomin") and 1 or 0) - (I.pressed("zoomout") and 1 or 0)
  local mult = (coarse ~= 0) and coarse * 10 or dir
  if mult ~= 0 then
    if c.field == 1 then
      local unit = U.metric() and 1 or B.M_PER_YD
      c.range = U.clamp(c.range + mult * 10 * unit, 50, 5000)
    elseif c.field == 2 then
      c.angle = U.clamp(c.angle + math.rad(0.5) * mult / (coarse ~= 0 and 2 or 1), -math.rad(45), math.rad(45))
    elseif c.field == 3 then
      local unit = U.metric() and 1 or B.MPS_PER_MPH
      c.speed = U.clamp(c.speed + 0.5 * unit * mult / (coarse ~= 0 and 2 or 1), 0, 40 * B.MPS_PER_MPH)
      c.touched = true
    else
      c.clock = (c.clock - 1 + 0.5 * mult / (coarse ~= 0 and 3.33 or 1)) % 12 + 1
      c.touched = true
    end
    c.dirty = true
  end
  if c.dirty then self:calc_solve() end
  if I.pressed("a") then
    if c.sol then
      local click = U.click_mil()
      local e, w = U.round(c.sol.elev / click) * click, U.round(c.sol.drift / click) * click
      self.dial_e, self.dial_w = U.clamp(e, -5, 35), U.clamp(w, -12, 12)
      c.touched = true
      A.play("click", 0.5); A.later(0.06, "click", 0.5)
      Coach.dialled(self)
      -- Past the end of a turret the rest has to be held with the reticle.
      local up, right = e - self.dial_e, w - self.dial_w
      if math.max(math.abs(up), math.abs(right)) < click / 2 then
        self:message("Turrets set from the calculator.", 2.5)
      elseif math.abs(up) > 10 or math.abs(right) > 10 then
        self:message("Too far for this scope and load. The turrets are at their limit.", 6)
      else
        local hold = {}
        if math.abs(up) >= click / 2 then hold[1] = U.ang(math.abs(up)) .. " " .. U.angle_name() .. (up > 0 and " high" or " low") end
        if math.abs(right) >= click / 2 then hold[#hold + 1] = U.ang(math.abs(right)) .. " " .. U.angle_name() .. (right > 0 and " right" or " left") end
        self:message("Turrets at their limit. Also aim " .. table.concat(hold, " and ") .. ".", 8)
      end
    end
    I.consume("a")
  end
  if I.pressed("b") then self.overlay = nil; I.consume("b") end
end

function R:pause_items()
  local m = self.match
  local locked = m and m.state ~= "summary" and m.stages[m.i] and m.stages[m.i].pos
  local items = {
    "Resume",
    (locked and "Position: " or "Position: ") .. self.pos.name .. (locked and " (set by stage)" or ""),
    "Session summary", "Settings", "Controls",
      self.campaign and (self.mode == "range" and self.hits > 0 and "Finish mission" or "Return to Campaign")
      or (self.postcard and "Return to Postcards") or (self.cup and "Leave Local Cup") or (self.daily_key and not self.first_player and "Return to Daily")
      or (self:season_open() and "Quit (your score stands)" or "Quit to title"),
  }
  local saveRow
  if Checkpoint.next(self) then
    saveRow = #items + 1
    items[saveRow] = self.pause and self.pause.replace and "Replace saved stage?" or "Save and exit"
  end
  return items, locked, saveRow
end

function R:update_pause(dt)
  local p = self.pause
  if p.view == "summary" then
    if I.pressed("b") or I.pressed("a") or I.pressed("start") then p.view = nil end
    return
  end
  if p.view == "controls" then
    if I.pressed("b") or I.pressed("start") or I.pressed("select") then
      p.view, p.shortcuts = nil, nil
    elseif I.pressed("left") or I.pressed("right") then
      p.shortcuts = not p.shortcuts
    end
    return
  end
  if I.pressed("select") then
    p.view, p.replace = "controls", nil
    return
  end
  local items, locked, saveRow = self:pause_items()
  if I.pressed("up") then p.sel = (p.sel - 2) % #items + 1 end
  if I.pressed("down") then p.sel = p.sel % #items + 1 end
  if p.sel ~= saveRow then p.replace = nil end
  if I.pressed("b") or I.pressed("start") then self.pause = nil; return end
  local function cycle_pos(dir)
    if locked then return end
    local _, i = D.position_by_id(self.pos.id)
    self.pos = D.positions[(i - 1 + dir) % #D.positions + 1]
    A.play("click", 0.4)
  end
  if p.sel == 2 then
    if I.pressed("right") or I.pressed("a") then cycle_pos(1) end
    if I.pressed("left") then cycle_pos(-1) end
  elseif I.pressed("a") then
    if p.sel == 1 then self.pause = nil
    elseif p.sel == 3 then p.view = "summary"
    elseif p.sel == 4 then
      self.app:open_settings(self)   -- and back to this menu
    elseif p.sel == 5 then p.view = "controls"
    elseif p.sel == saveRow then return Checkpoint.save(self)
    else self:leave() end
  end
end

-- Called when settings change mid-session (units, Coriolis, spin).
function R:settings_changed()
  S.zero(self.rifle, self.world, self.settings)
  self.dope = S.dope(self.rifle, self.world, self.settings, self.world.far * 1.05)
  local click = U.click_mil()
  self.dial_e = U.round(self.dial_e / click) * click
  self.dial_w = U.round(self.dial_w / click) * click
  if self.overlay == "calc" then self:calc_solve() end
  -- A season's rivals get the help you do. Before the clock starts that is
  -- what is set now; after, the most that has been set during the event.
  if self.season and not self.season_info then
    local help = Season.help(self.settings, self.season_live and self.help or nil)
    if help.wobble ~= self.help.wobble or help.forgiving ~= self.help.forgiving then
      self.help = help
      self.rivals = Season.field(self, self.event, help)
      self:season_mark()
    end
  end
end

---------------------------------------------------------------------------
-- Drawing
---------------------------------------------------------------------------

local function panel(x, y, w, h, alpha)
  G.setColor(UI.panel[1] * 0.72, UI.panel[2] * 0.72, UI.panel[3] * 0.72, alpha or 0.92)
  G.rectangle("fill", x, y, w, h, 6, 6)
  G.setColor(UI.line[1], UI.line[2], UI.line[3], 0.85)
  G.rectangle("line", x + 0.5, y + 0.5, w - 1, h - 1, 6, 6)
end

local Handheld = require("src.handheld_hud")

local function label(text, x, y, color)
  G.setFont(Fonts.small)
  G.setColor(color or UI.muted)
  G.print(text, x, y)
end

local function value(text, x, y, color, font)
  G.setFont(font or Fonts.big)
  G.setColor(color or UI.ink)
  G.print(text, x, y)
end

-- Bubble level on the scope: the rifle's tilt in degrees.
function R:draw_level()
  local deg = math.deg(self.cant)
  local cx, cy = 320, 438
  G.setColor(UI.dark[1], UI.dark[2], UI.dark[3], 0.72)
  G.rectangle("fill", cx - 48, cy - 7, 96, 14, 7, 7)
  G.setColor(UI.line[1] + 0.25, UI.line[2] + 0.25, UI.line[3] + 0.25, 0.85)
  G.rectangle("line", cx - 48 + 0.5, cy - 7 + 0.5, 95, 13, 7, 7)
  G.line(cx - 6, cy - 5, cx - 6, cy + 5)
  G.line(cx + 6, cy - 5, cx + 6, cy + 5)
  local off = U.clamp(deg / 3, -1, 1) * 38
  local a = math.abs(deg)
  if a < 0.35 then G.setColor(UI.mint) elseif a < 1 then G.setColor(UI.gold) else G.setColor(UI.danger) end
  G.circle("fill", cx + off, cy, 4.5)
end

function R:draw_hud()
  -- Keep the team / duel screen's dedicated partner and connection data.
  if self.settings.hud == "compact" and not self.versus then
    Handheld.draw(self)
    return self:draw_message()
  end
  local m = self.match
  local L, RX = 8, 546
  local amber = UI.gold
  -- Left: turrets, magnification, breath.
  label("ELEVATION", L, 34)
  local e = self.dial_e / U.angle_unit_mil()
  value((e >= 0 and "U " or "D ") .. string.format("%.1f", math.abs(e)), L, 48)
  label(U.angle_name(), L + 2, 76)
  label("WINDAGE", L, 100)
  local wv = self.dial_w / U.angle_unit_mil()
  value((wv >= 0 and "R " or "L ") .. string.format("%.1f", math.abs(wv)), L, 114)
  label(U.angle_name(), L + 2, 142)
  label("POWER", L, 166)
  value(string.format("%.0fx", self.mag), L, 180)
  label("BREATH", L, 216)
  local b = self.breath
  G.setColor(0.2, 0.22, 0.25)
  G.rectangle("fill", L, 232, 84, 8)
  local col = (b.state == "hold") and { 0.4, 0.8, 1 } or ((b.recover > 0) and { 0.9, 0.3, 0.2 } or { 0.5, 0.7, 0.5 })
  G.setColor(col)
  G.rectangle("fill", L, 232, 84 * b.meter, 8)
  label(b.state == "hold" and "holding" or (b.recover > 0 and "recovering" or I.prompt("{breath} to hold")), L, 244)
  label("BOLT", L, 272)
  if self.bolt > 0 then label("cycling", L, 286, { 0.9, 0.5, 0.3 })
  else label("ready", L, 286, { 0.5, 0.9, 0.5 }) end
  label("BARREL", L, 308)
  G.setColor(0.2, 0.22, 0.25)
  G.rectangle("fill", L, 322, 84, 8)
  local hc = { 0.45 + 0.55 * self.heat, 0.75 - 0.45 * self.heat, 0.5 - 0.3 * self.heat }
  G.setColor(hc)
  G.rectangle("fill", L, 322, 84 * self.heat, 8)
  label(self.heat < 0.25 and "cool" or (self.heat < 0.6 and "warm" or "hot"), L, 334)
  label(self.pos.name, L, 372, { 0.7, 0.8, 0.9 })
  if self.leg and m and m.state == "live" then
    local n = Prs.left_here(m.stages[m.i], m.seq_i)
    if self.moving then label("moving...", L, 388, amber)
    elseif n > 0 then label(n .. " rd" .. (n == 1 and "" or "s") .. " here", L, 388) end
  end
  label(self.preset.name, L, 420)
  label(self.preset.bullet, L, 434)

  -- Right: rangefinder, match info.
  label("RANGE", RX, 34)
  if self.lase and self.lase.d then
    value(string.format("%.0f", U.dist_value(self.lase.d)), RX, 48, self.lase.keep and { 0.75, 0.75, 0.7 } or nil)
    label(U.dist_unit() .. string.format("  %+.1f°", math.deg(self.lase.angle)), RX + 2, 76)
    if self.lase.target then label("on T" .. self.lase.target.n, RX + 2, 90, amber) end
  elseif self.lase then
    value("----", RX, 48, { 0.6, 0.4, 0.4 })
    label("no return", RX + 2, 76)
  else
    value("----", RX, 48, { 0.4, 0.4, 0.4 })
    label(I.prompt("{a} to lase"), RX + 2, 76)
    if self.field then label(self.lase_left .. " left", RX + 2, 90) end
  end
  if self.drill then
    local d = self.drill
    label("DRILL", RX, 116)
    value(string.format("%d/%d", math.min(d.n, d.total), d.total), RX, 130)
    label(self.campaign and "TARGET" or "ENGAGE", RX, 166)
    local tg = self:called_target()
    value(tg and ("T" .. tg.n) or "--", RX, 180, amber)
    label("HITS", RX, 216)
    value(tostring(d.hits), RX, 230)
    label("WIND CALL ERR", RX, 266)
    if #d.errs > 0 then
      local sum = 0
      for _, e in ipairs(d.errs) do sum = sum + e end
      value(string.format("%.1f", U.speed_value(sum / #d.errs * B.MPS_PER_MPH)), RX, 280)
      label(U.speed_unit() .. " avg", RX + 2, 308)
    else
      value("--", RX, 280, { 0.4, 0.4, 0.4 })
    end
  elseif m and m.state ~= "summary" then
    local st = m.stages[m.i]
    local d = self.duel
    if d then
      label("ROUND " .. d.round .. " OF " .. Duel.ROUNDS, RX, 116)
      value(d.wins.me .. " - " .. d.wins.them, RX, 130, nil, Fonts.medium)
      label("YOUR SPOT", RX, 160)
      value(Duel.SPOT_NAME[d.mine], RX, 176, amber, Fonts.medium)
    else
      if self.campaign and self.season then label("VS 5 RIVALS", RX, 116)
      elseif self.mode == "season" then label("EVENT " .. self.event .. "/" .. #Season.EVENTS, RX, 116)
      else label("STAGE " .. m.i .. "/" .. #m.stages, RX, 116) end
      value(st.short or st.name, RX, 130, nil, Fonts.medium)
      local tg = self:called_target()
      label(self.campaign and "TARGET" or "ENGAGE", RX, 160)
      value(tg and ("T" .. tg.n) or "--", RX, 174, amber)
    end
    label("TIME", RX, 210)
    value(string.format("%d", math.ceil(m.time_left)), RX, 224, m.time_left < 15 and { 1, 0.4, 0.3 } or nil)
    label(d and "AMMO" or (self.campaign and "HITS LEFT" or "ROUNDS"), RX, 260)
    value(string.format("%d", math.max(0, #st.seq - m.seq_i + 1)), RX, 274)
    if d then
      label("YOU / " .. self.duel.target, RX, 310)
      value(tostring(m.stage_points), RX, 324)
    else
      label(self.campaign and self.campaign.target and ("GOAL  " .. self.campaign.target) or "SCORE", RX, 310)
      value(tostring(m.score + (m.state == "live" and m.stage_points or 0)), RX, 324)
    end
    if self.versus then
      local v = self.versus
      local blue = { 0.55, 0.85, 1 }
      if self.vmode == "spotter" then
        label("SPOTTER", RX, 356, blue)
        value(self.spot_hud or "--", RX, 367, blue, Fonts.small)
        if self.spot_wind_hud then label(self.spot_wind_hud, RX, 383, blue) end
      elseif self.vmode == "duel" then
        label("COVER", RX, 356, blue)
        local c = self.cover_t > 0 and "IN COVER" or (self.cover_cd > 0 and string.format("%.1f s", self.cover_cd) or I.prompt("ready ({x})"))
        value(c, RX, 370, self.cover_t > 0 and { 1, 0.85, 0.3 } or blue, Fonts.small)
        label(string.format("THEM %d", d.taken), RX, 392, blue)
      else
        label((v.peer_name or "Rival"):sub(1, 10) .. (v.opp.done and " (done)" or ""), RX, 356, blue)
        value(v.opp.known and string.format("%d  %d/%d", v.opp.score, v.opp.hits, v.opp.shots) or "--", RX, 370, blue, Fonts.medium)
      end
    end
  else
    label("SHOTS", RX, 116)
    value(tostring(self.shots), RX, 130)
    label("HITS", RX, 166)
    value(tostring(self.hits), RX, 180)
  end
  if #self.debriefs > 0 and self.overlay ~= "debrief" then
    label(I.prompt("{select}: debrief"), RX, self.vmode == "duel" and 406 or 392, { 0.55, 0.7, 0.85 })
  end
  label(self.venue.name, RX, 420)
  label(({ match = "Match", prs = "PRS", drill = "Wind Drill", versus = "Versus", challenge = "Challenge", daily = "Daily", field = "Field Stage", season = self.campaign and "Head to Head" or "Season", stage = "Timed Stage", arcade = "Quick Play" })[self.mode] or "Range Day", RX, 434)

  if self.campaign and self.mode == "range" then
    G.setFont(Fonts.medium)
    G.setColor(1, 0.9, 0.6)
    G.printf(I.prompt(self.finish_choice and "First Day    /    T1 complete" or self.hits > 0 and "T1 complete    /    {start} then Finish mission"
      or "First Day    /    Hit T1 to finish"), 72, 16, 496, "center")
  elseif self.welcome then
    G.setFont(Fonts.medium)
    G.setColor(1, 0.9, 0.6)
    local goal = self.welcome == "plate" and "First Range Day: ring any plate" or I.prompt("Plate rung! Open the result with {select}")
    G.printf(goal, 72, 16, 496, "center")
  end
  self:draw_message()
end

function R:draw_message()
  if self.msg and self.msg_t > 0 then
    local font = Fonts.menu:getWidth(self.msg) <= 616 and Fonts.menu or Fonts.medium
    G.setFont(font)
    local tw = font:getWidth(self.msg)
    local top = tw > 616 and 442 or 456
    G.setColor(.06, .15, .14, .96)
    G.rectangle("fill", 12, top, 616, 480-top, 4, 4)
    G.setColor(1, 1, 0.92)
    G.printf(self.msg, 12, top+2, 616, "center")
  end
end

function R:draw_kestrel()
  local x, y, w, h = 112, 192, 210, 240
  G.setColor(0.08, 0.12, 0.08, 0.92)
  G.rectangle("fill", x, y, w, h, 10, 10)
  G.setColor(0.55, 0.75, 0.45)
  G.rectangle("line", x + 0.5, y + 0.5, w - 1, h - 1, 10, 10)
  local wd = self.world
  local zn = wd.zones[1]
  -- The meter reads the wind where you are, with a little noise.
  local t = self.time
  local spd = zn.speed * (1 + 0.04 * U.noise(t * 3, 9))
  local from = zn.from - self.yaw
  local avg, hi, lo = wd:wind_stats()
  G.setFont(Fonts.small)
  G.setColor(0.7, 0.95, 0.6)
  G.print("WEATHER METER (at shooter)", x + 10, y + 8)
  local rows = {
    { "Wind", U.speed(spd) },
    { "Avg 20 s", U.speed(avg) },
    { "Gust/lull", string.format("%.1f / %.1f", U.speed_value(hi), U.speed_value(lo)) },
    { "From", U.clock(from) .. string.format("  (%03.0f°)", (math.deg(zn.from) + self.venue.azimuth) % 360) },
    { "Temp", U.temp(wd.temp) },
    { "Station", U.pressure(wd.pressure) },
    { "Humidity", string.format("%.0f %%", wd.humidity * 100) },
    { "Density alt", U.metric() and string.format("%.0f m", wd:density_altitude())
      or string.format("%.0f ft", wd:density_altitude() / B.M_PER_FT) },
    { "Facing", string.format("%03.0f°", (self.venue.azimuth + math.deg(self.yaw)) % 360) },
    { "Latitude", string.format("%.1f°", self.venue.latitude) },
  }
  for i, r in ipairs(rows) do
    G.setColor(0.55, 0.75, 0.5)
    G.print(r[1], x + 10, y + 12 + i * 20)
    G.setColor(0.85, 1, 0.75)
    G.setFont(Fonts.medium)
    G.print(r[2], x + 92, y + 9 + i * 20)
    G.setFont(Fonts.small)
  end
end

function R:draw_dope()
  local x, y, w = 330, 34, 206
  local rows = self.dope
  local RH = 14
  local h = 58 + #rows * RH
  panel(x, y, w, h, 0.9)
  G.setFont(Fonts.small)
  G.setColor(1, 0.85, 0.4)
  G.print("DOPE  " .. self.preset.name .. "  (" .. U.angle_name() .. ")", x + 8, y + 6)
  G.setColor(0.6, 0.66, 0.7)
  G.print(U.dist_unit(), x + 8, y + 24)
  G.print("Elev", x + 52, y + 24)
  -- The card is solved for 10 mph. Metric shooters hold for 5 m/s.
  local metric = U.metric()
  local wk = metric and 5 / (10 * B.MPS_PER_MPH) or 1
  G.print(metric and "Wind5" or "Wind10", x + 96, y + 24)
  G.print("TOF", x + 152, y + 24)
  for i, r in ipairs(rows) do
    local yy = y + 28 + i * RH
    local sub = r.mach and r.mach < 1.15
    G.setColor(sub and 1 or 0.92, sub and 0.65 or 0.92, sub and 0.5 or 0.88)
    G.print(string.format("%4.0f", U.dist_value(r.range)), x + 8, yy)
    G.print(U.ang(r.elev), x + 52, yy)
    G.print(U.ang(r.wind10 * wk), x + 100, yy)
    G.print(string.format("%.2f", r.tof), x + 152, yy)
  end
  G.setColor(0.55, 0.6, 0.65)
  G.print(metric and "Wind5: hold per 5 m/s full value" or "Wind10: hold per 10 mph full value", x + 8, y + h - 14)
end

function R:draw_list()
  local x, y, w = 150, 70, 340
  local n = #self.world.targets
  local h = 50 + n * 20
  panel(x, y, w, h, 0.92)
  G.setFont(Fonts.medium)
  G.setColor(1, 0.85, 0.4)
  G.print("TARGETS", x + 10, y + 8)
  G.setFont(Fonts.small)
  G.setColor(0.6, 0.66, 0.7)
  G.print("#", x + 10, y + 30)
  G.print("Kind / size", x + 40, y + 30)
  G.print("Lased", x + 200, y + 30)
  G.print(U.angle_name() .. " wide", x + 265, y + 30)
  for i, tg in ipairs(self.world.targets) do
    local yy = y + 30 + i * 20
    local called = self:called_target() == tg
    G.setColor(called and 1 or 0.92, called and 0.8 or 0.92, called and 0.3 or 0.88)
    G.print("T" .. i, x + 10, yy)
    local size = tg.round and (U.length_small(tg.w) .. " round") or (U.length_small(tg.w) .. " x " .. U.length_small(tg.h))
    G.print((({ plate = "Plate", gong = "Gong", bull = "Bull", popper = "Pop", ipsc = "IPSC", walker = "Mover" })[tg.kind] or "Plate") .. " " .. size, x + 40, yy)
    local ld = self.lased[i]
    G.print(ld and U.dist(ld) or "--", x + 200, yy)
    G.print(ld and U.ang(tg.w / ld * 1000) or "--", x + 265, yy)
  end
end

-- Reserve a row for each stage and each note. The score has its own header
-- even when all five stages and several unlocks are on screen together.
local ROW = 24
local function result_card(self, title, rows, hint)
  local r = self.reward
  local unlocks = self.settings.career_locks and r and r.unlocks
  local h = 200 + rows * ROW + (unlocks and 42 or 0)
  local top = math.floor((480 - h) / 2)
  local body, bottom = top + 88, top + h
  local footer = body + rows * ROW + 10
  G.setColor(0.08, 0.15, 0.14)
  G.rectangle("fill", 0, 0, 640, 480)
  panel(36, top, 568, h, 1)
  G.setFont(Fonts.medium)
  G.setColor(0.74, 0.8, 0.84)
  G.print(self.venue.name, 58, top + 14)
  G.printf(self.drill and "HITS" or "SCORE", 450, top + 14, 132, "right")
  G.setFont(Fonts.title)
  G.setColor(1, 0.85, 0.4)
  G.print(title, 58, top + 34)
  local score = self.drill and (self.drill.hits .. "/" .. self.drill.total) or tostring(self.match.score)
  G.printf(score, 450, top + 34, 132, "right")
  G.setColor(0.30, 0.35, 0.38)
  G.rectangle("fill", 58, top + 76, 524, 1)
  G.rectangle("fill", 58, footer - 8, 524, 1)

  local total, earned = self.app:points(), r and r.points or 0
  local rank = D.rank_for(total)
  local promoted = rank ~= D.rank_for(total - earned)
  G.setFont(Fonts.menu)
  if r then G.setColor(0.65, 1, 0.75) else G.setColor(0.8, 0.85, 0.88) end
  G.print(r and r.text or "No new career points", 58, footer + 3)
  G.printf(total .. " total", 400, footer + 3, 182, "right")
  G.setColor(0.9, 0.92, 0.9)
  G.print((promoted and "New rank    " or "Rank    ") .. rank, 58, footer + 27)
  if unlocks then
    G.setColor(1, 0.86, 0.52)
    G.setFont(Fonts.medium)
    G.printf(unlocks, 58, footer + 52, 524)
  end
  G.setColor(1, 1, 1)
  G.setFont(Fonts.menu)
  G.print(I.prompt(hint), 58, bottom - 36)
  G.setColor(0.92, 0.92, 0.88)
  return body
end

function R:draw_match_overlay()
  local m = self.match
  if not m then return end
  if m.state == "brief" then
    local st = m.stages[m.i]
    local y = self.story and 44 or 80
    panel(103, y, 434, 298, 0.97)
    G.setFont(Fonts.medium)
    G.setColor(0.72, 0.81, 0.77)
    G.print(self.campaign and self.season and "HEAD TO HEAD" or self.duel and ("BEST OF " .. Duel.ROUNDS) or (self.mode == "season" and ("EVENT " .. self.event .. " OF " .. #Season.EVENTS))
      or ("STAGE " .. m.i .. " OF " .. #m.stages), 119, y+13)
    G.setFont(Fonts.title)
    G.setColor(1, 0.85, 0.4)
    G.print(self.duel and "Sniper duel" or st.name, 119, y+31)
    G.setFont(Fonts.menu)
    G.setColor(0.92, 0.92, 0.88)
    G.printf(I.prompt(m.brief_info:gsub("Select","{select}")), 119, y+72, 402)
    if not self.duel then
      local seq = {}
      for _, n in ipairs(st.seq) do seq[#seq + 1] = "T" .. n end
      G.print(st.where or ("Order: " .. table.concat(seq, "  ")), 119, y+154)
      G.print(string.format(self.campaign and "Hits to clear: %d    Time: %d s"
        or "Rounds: %d    Par time: %d s", #st.seq, st.time), 119, y+179)
    end
    G.setFont(Fonts.medium)
    G.setColor(0.72, 0.81, 0.77)
    local rule = st.legs and "One point a hit. You move on by yourself; dial on the way."
      or "Hits score 1 point per 100 yd. Timer starts on {a}."
    if m.single then
      if self.challenge then
        rule = string.format("Goal: %s. Reward: badge and %d points.", D.goal_text(self.challenge.goal), self.challenge.reward)
      elseif self.cup then
        rule = "Local Cup    /    Round " .. self.cup_round .. "    /    Player " .. self.cup_player
      elseif self.daily_key then
        local best = self.app.career.daily.best and self.app.career.daily.best[self.daily_key]
        rule = self.first_player and "Player two. The scores will be revealed together."
          or ("Today's best: " .. (best and (best .. " points") or "none yet") .. ".")
      elseif self.field then
        rule = "Zones: A full, C 60%, D 20%. Timer starts on {a}."
      elseif self.versus then
        rule = ({ duel = "{x}: cover; left/right crawls. A dive can beat a far shot.", spotter = "Your spotter calls wind and corrections. Timer starts on {a}." })[self.vmode]
          or "Both of you shoot the same stage. Timer starts on {a}."
      end
    end
    if self.campaign then
      rule = "Mission " .. self.campaign.index .. "    /    " .. self.campaign.goal
        .. "\nThe target stays until a hit or time runs out."
    elseif self.season then
      rule = string.format("Season event %d of %d. Once the clock starts, it counts.", self.event, #Season.EVENTS)
    end
    if self.checkpoint_error then
      rule = "Save failed. Check storage and try again. Your saved stage is still available."
      G.setColor(1, .65, .47)
    end
    G.printf(I.prompt(rule), 119, y+210, 402)
    G.setColor(1, 0.85, 0.4)
    local prompt = self.previous_result and "{a} Start stage    {b} Results" or "{a} Start stage    {b} Leave"
    if self.pending_checkpoint then prompt = "{a} Start stage    {b} Back and keep save"
    elseif Checkpoint.next(self) then prompt = prompt .. "    {start} Save menu" end
    prompt = I.prompt(prompt)
    G.setFont(Fonts.menu:getWidth(prompt) <= 402 and Fonts.menu or Fonts.medium)
    G.print(prompt, 119, y+261)
    if self.story then SeasonResult.comment(self.story) end
  elseif m.state == "break" then
    local d = self.duel
    local r = d.history[#d.history]
    panel(170, 150, 300, 150, 0.93)
    G.setFont(Fonts.title)
    if r.who == "me" then G.setColor(0.6, 1, 0.65) elseif r.who == "them" then G.setColor(1, 0.6, 0.5) else G.setColor(1, 0.85, 0.4) end
    G.print(r.who == "me" and "Round to you" or (r.who == "them" and "Round to them" or "Round drawn"), 186, 162)
    G.setFont(Fonts.medium)
    G.setColor(0.92, 0.92, 0.88)
    G.print(string.format("Points: you %d, them %d", r.me, r.them), 186, 208)
    G.print(string.format("Rounds: you %d, them %d", d.wins.me, d.wins.them), 186, 232)
    G.setColor(0.6, 0.66, 0.7)
    G.print(string.format(Duel.over(d) and "Final result in %d" or "Next round in %d", math.max(1, math.ceil(d.break_t))), 186, 266)
  elseif m.state == "summary" and self.duel then
    local d, v = self.duel, self.versus
    local y = result_card(self, "Sniper duel", math.max(1, #d.history) + 2, "{a} Back to title")
    for i, r in ipairs(d.history) do
      G.print(string.format("Round %d    %d - %d    %s", i, r.me, r.them,
        r.who == "me" and "yours" or (r.who == "them" and "theirs" or "drawn")), 58, y)
      y = y + ROW
    end
    if #d.history == 0 then G.print("No round was finished.", 58, y); y = y + ROW end
    G.print(string.format("Rounds %d - %d", d.wins.me, d.wins.them), 58, y)
    local res = m.versus_result
    if res == "win" then G.setColor(0.6, 1, 0.65) elseif res == "loss" then G.setColor(1, 0.6, 0.5) else G.setColor(1, 0.9, 0.5) end
    G.printf(d.lost and ("Lost contact with " .. (v.peer_name or "the other shooter") .. ".")
      or (res == "win" and (m.badge and "You win! Duelist badge." or "You win!") or (res == "loss" and "They win." or "A tie.")), 58, y + ROW, 524)
  elseif m.state == "done" then
    local r = m.results[m.i]
    panel(126, 143, 388, 172, 0.97)
    G.setFont(Fonts.title)
    G.setColor(1, 0.85, 0.4)
    G.print(m.reason == "time" and "Time!" or "Stage done", 146, 158)
    G.setFont(Fonts.menu)
    G.setColor(0.92, 0.92, 0.88)
    G.print(string.format("Hits %d of %d   Points %d", r.hits, r.of, r.points), 146, 203)
    G.print("Total " .. m.score, 146, 230)
    G.setColor(1, 0.85, 0.4)
    local prompt = Checkpoint.next(self) and "{a} Continue     {start} Save menu" or "{a} Continue"
    G.print(#self.flights > 0 and "(waiting for impact...)" or I.prompt(prompt), 146, 275)
  elseif m.state == "summary" then
    local title = m.single and m.stages[1].name or (self.mode == "prs" and "Course complete" or "Match complete")
    local hint = self.challenge and "{a} Try again    {b} Challenges" or "{a} Back to title"
    if self.postcard then hint = self.challenge and "{a} Retry    {b} Postcards" or "{a} Postcards" end
    local rows = m.single and 1 or (1 + #m.results)
    local y = result_card(self, title, rows + 1, hint)
    if m.single then
      G.print(string.format("Hits    %d of %d", m.hits, #m.stages[1].seq), 58, y)
    else
      G.setFont(Fonts.medium)
      G.setColor(0.74, 0.8, 0.84)
      G.print("STAGE", 58, y)
      G.printf("HITS", 326, y, 100, "right")
      G.printf("POINTS", 482, y, 100, "right")
      G.setFont(Fonts.menu)
      for i, r in ipairs(m.results) do
        local yy = y + i * ROW
        if i % 2 == 1 then
          G.setColor(0.08, 0.13, 0.13)
          G.rectangle("fill", 50, yy - 2, 540, ROW)
        end
        G.setColor(0.92, 0.92, 0.88)
        G.print(m.stages[i].name, 58, yy)
        G.printf(r.hits .. "/" .. r.of, 326, yy, 100, "right")
        G.printf(tostring(r.points), 482, yy, 100, "right")
      end
    end
    y = y + rows * ROW + 3
    G.setColor(0.8, 0.85, 0.88)
    local x = 58
    if self.challenge then
      local ch = self.challenge
      if m.goal_ok then
        G.setColor(0.6, 1, 0.65)
        G.print(m.badge and string.format("Goal met. Badge earned, +%d points.", ch.reward) or "Goal met again.", x, y)
      else
        G.setColor(1, 0.6, 0.5)
        G.print("Goal not met: " .. D.goal_text(ch.goal), x, y)
      end
    elseif self.versus and self.vmode == "spotter" then
      G.setColor(0.6, 1, 0.65)
      G.print(m.badge and "Good Team badge earned." or "Four hits earn the Good Team badge.", x, y)
    elseif self.versus then
      local v = self.versus
      local name = v.peer_name or "Rival"
      if v.opp.known and v.opp.done then
        local res = m.versus_result
        if res == "win" then G.setColor(0.6, 1, 0.65) elseif res == "loss" then G.setColor(1, 0.6, 0.5) else G.setColor(1, 0.9, 0.5) end
        G.print(string.format("%s %d   You %d   %s", name, v.opp.score, m.score,
          res == "win" and (m.badge and "You win! Duelist badge." or "You win!") or (res == "loss" and "They win." or "Tie.")), x, y)
      else
        G.print(string.format("Waiting for %s (%d so far)", name, v.opp.known and v.opp.score or 0), x, y)
      end
    elseif self.field then
      G.print(m.badge and "Hunter badge earned." or "Four hits earn the Hunter badge.", x, y)
    else
      local best
      if self.mode == "prs" then best = self.app:best_prs(self.venue.id, self.preset.id)
      else best = self.app:best_score(self.venue.id, self.preset.id) end
      if self.mode == "prs" and m.badge then
        G.setColor(0.6, 1, 0.65)
        G.print("Off the Props badge earned.", x, y)
      else
        G.print("Best with this rifle here: " .. (best or m.score), x, y)
      end
    end
  end
end

function R:draw_pause()
  Handheld.pause(self)
end

-- Signed angle (mrad) as "U 0.4" / "D 0.2" (vertical) or "R" / "L".
local function signed(v, pos, neg)
  if math.abs(v) < 0.005 / math.max(1, U.angle_unit_mil()) then return "0.0" end
  return (v >= 0 and pos or neg) .. " " .. U.ang(math.abs(v))
end

local ROW_COLORS = {
  hold = { 0.5, 0.8, 1 }, wind = { 1, 0.78, 0.25 }, spin = { 0.8, 0.6, 1 },
  cor = { 0.8, 0.6, 1 }, cant = { 0.95, 0.7, 0.85 }, move = { 0.55, 0.9, 0.85 }, track = { 0.9, 0.85, 0.55 }, rifle = { 0.6, 0.9, 0.6 }, dial = { 1, 0.5, 0.45 },
}

local function short_len(m)
  if U.metric() then return string.format("%.1f m", m) end
  return string.format("%.1f ft", m / B.M_PER_FT)
end

function R:draw_debrief()
  local db = self.debriefs[self.db_i]
  local X0, Y0, PW, PH = 40, 24, 560, 424
  panel(X0, Y0, PW, PH, 0.95)
  if not db then return end
  local an, ch = db.an, db.chart
  G.setFont(Fonts.medium)
  G.setColor(1, 0.85, 0.4)
  local title = "SHOT " .. db.n
  if an then title = title .. string.format("   T%d  %s", an.target.n, U.dist(an.rho)) end
  G.print(title, X0 + 12, Y0 + 8)
  G.setFont(Fonts.small)
  G.setColor(0.6, 0.66, 0.7)
  local pager = string.format("< %d / %d >", self.db_i, #self.debriefs)
  G.print(pager, X0 + PW - 12 - Fonts.small:getWidth(pager), Y0 + 10)
  if an then
    G.setFont(Fonts.medium)
    if db.gone then
      G.setColor(1, 0.75, 0.45)
      G.print("HE WAS GONE", X0 + 190, Y0 + 8)
    else
      G.setColor(an.hit and 0.5 or 1, an.hit and 1 or 0.55, an.hit and 0.5 or 0.45)
      G.print(an.hit and "HIT" or "MISS", X0 + 190, Y0 + 8)
    end
  end

  -- Chart frame.
  local cx0, cx1 = X0 + 60, X0 + PW - 14
  local cw = cx1 - cx0
  if ch and #ch.pts > 1 then
    local pts = ch.pts
    local dmax = pts[#pts].d
    if ch.plate then dmax = math.max(dmax, ch.plate.d * 1.02) end
    dmax = math.max(dmax, 50)
    local function px(d) return cx0 + d / dmax * cw end

    -- Side view: height above the line of sight.
    local sy0, sy1 = Y0 + 30, Y0 + 118
    local hmin, hmax = 0, 0
    for _, p in ipairs(pts) do hmin = math.min(hmin, p.h); hmax = math.max(hmax, p.h) end
    if ch.plate then
      hmin = math.min(hmin, ch.plate.h - ch.plate.hh / 2)
      hmax = math.max(hmax, ch.plate.h + ch.plate.hh / 2)
    end
    local pad = math.max(0.15, (hmax - hmin) * 0.12)
    hmin, hmax = hmin - pad, hmax + pad
    local function py(h) return sy1 - (h - hmin) / (hmax - hmin) * (sy1 - sy0) end
    G.setColor(0.1, 0.14, 0.18)
    G.rectangle("fill", cx0, sy0, cw, sy1 - sy0)
    -- Ground below the path.
    G.setColor(0.32, 0.27, 0.18)
    for i = 1, #pts - 1 do
      local a, b = pts[i], pts[i + 1]
      local ytop = math.min(sy1, math.max(sy0, py(a.g)))
      if ytop < sy1 then G.rectangle("fill", px(a.d), ytop, math.max(1, px(b.d) - px(a.d)), sy1 - ytop) end
    end
    -- Line of sight.
    G.setColor(0.45, 0.55, 0.65)
    G.line(cx0, py(0), cx0 + cw, py(0))
    G.setFont(Fonts.tiny)
    G.print("line of sight", cx0 + 4, py(0) - 11)
    -- Plate.
    if ch.plate then
      local p = ch.plate
      G.setColor(1, 0.55, 0.15)
      local top, bot = py(p.h + p.hh / 2), py(p.h - p.hh / 2)
      G.rectangle("fill", px(p.d) - 1.5, top, 3, math.max(3, bot - top))
    end
    -- The path that would have hit (dashed), then the bullet path.
    local function dashed(list, fx, fy)
      G.setColor(0.45, 1, 0.55, 0.95)
      G.setLineWidth(1.5)
      for i = 1, #list - 1, 2 do
        local a, b = list[i], list[math.min(#list, i + 1)]
        G.line(fx(a), fy(a), fx(b), fy(b))
      end
      G.setLineWidth(1)
    end
    if ch.ghost then
      dashed(ch.ghost, function(p) return px(p.d) end, function(p) return py(p.h) end)
      G.setFont(Fonts.tiny)
      G.setColor(0.45, 1, 0.55)
      G.print("path that would have hit", cx0 + cw - 118, sy0 + 3)
    end
    G.setColor(1, 1, 0.8)
    G.setLineWidth(2)
    local line = {}
    for _, p in ipairs(pts) do line[#line + 1] = px(p.d); line[#line + 1] = py(p.h) end
    G.line(line)
    G.setLineWidth(1)
    G.setFont(Fonts.tiny)
    G.setColor(0.6, 0.66, 0.7)
    G.print(short_len(hmax), X0 + 8, sy0)
    G.print(short_len(hmin), X0 + 8, sy1 - 10)
    G.print("height", X0 + 8, (sy0 + sy1) / 2 - 5)

    -- Top view: sideways travel, with the wind zones.
    local ty0, ty1 = Y0 + 128, Y0 + 180
    local lmax = 0.4
    for _, p in ipairs(pts) do lmax = math.max(lmax, math.abs(p.lat)) end
    if ch.plate then lmax = math.max(lmax, math.abs(ch.plate.lat) + ch.plate.w / 2) end
    lmax = lmax * 1.2
    local function pyl(l) return (ty0 + ty1) / 2 - l / lmax * (ty1 - ty0) / 2 end
    G.setColor(0.1, 0.14, 0.18)
    G.rectangle("fill", cx0, ty0, cw, ty1 - ty0)
    for i, z in ipairs(ch.zones) do
      local zx0 = px(z.start)
      local zx1 = (ch.zones[i + 1] and px(ch.zones[i + 1].start)) or (cx0 + cw)
      if zx0 < cx0 + cw then
        zx1 = math.min(zx1, cx0 + cw)
        if i % 2 == 0 then
          G.setColor(1, 1, 1, 0.045)
          G.rectangle("fill", zx0, ty0, zx1 - zx0, ty1 - ty0)
        end
        G.setColor(0.3, 0.35, 0.4)
        G.line(zx0, ty0, zx0, ty1)
        G.setFont(Fonts.tiny)
        local c = z.flown
        G.setColor(1, 0.78, 0.25)
        local txt = (math.abs(c) < 0.05 * B.MPS_PER_MPH) and "calm"
          or string.format("%s %.1f", c > 0 and "R" or "L", U.speed_value(math.abs(c)))
        G.print(txt, zx0 + 3, ty0 + 2)
      end
    end
    G.setColor(0.45, 0.55, 0.65)
    G.line(cx0, pyl(0), cx0 + cw, pyl(0))
    if ch.plate then
      local p = ch.plate
      G.setColor(1, 0.55, 0.15)
      local a, b = pyl(p.lat + p.w / 2), pyl(p.lat - p.w / 2)
      G.rectangle("fill", px(p.d) - 1.5, a, 3, math.max(3, b - a))
    end
    if ch.ghost then
      dashed(ch.ghost, function(p) return px(p.d) end, function(p) return pyl(p.lat) end)
    end
    G.setColor(1, 1, 0.8)
    G.setLineWidth(2)
    line = {}
    for _, p in ipairs(pts) do line[#line + 1] = px(p.d); line[#line + 1] = pyl(p.lat) end
    G.line(line)
    G.setLineWidth(1)
    G.setFont(Fonts.tiny)
    G.setColor(0.6, 0.66, 0.7)
    G.print("R " .. short_len(lmax), X0 + 8, ty0)
    G.print("L " .. short_len(lmax), X0 + 8, ty1 - 10)
    G.print("drift", X0 + 8, (ty0 + ty1) / 2 - 5)
    G.print(U.dist(dmax / 2) .. "", px(dmax / 2) - 14, ty1 + 1)
    G.print(U.dist(dmax) .. "", cx0 + cw - 40, ty1 + 1)
  else
    G.setFont(Fonts.small)
    G.setColor(0.6, 0.66, 0.7)
    G.print("No flight to show.", cx0, Y0 + 60)
  end

  -- The miss, by cause.
  local ty = Y0 + 196
  G.setFont(Fonts.small)
  G.setColor(0.6, 0.66, 0.7)
  if not an then
    G.print("No plate near the line of fire, so there is nothing to compare with.", X0 + 12, ty)
  else
    G.print("WHAT MOVED THE BULLET  (" .. U.angle_name() .. ")", X0 + 12, ty)
    G.print("up / down", X0 + 224, ty)
    G.print("left / right", X0 + 392, ty)
    local scale = 0.5
    for _, r in ipairs(an.rows) do scale = math.max(scale, math.abs(r.v), math.abs(r.h)) end
    scale = scale * 1.05
    local function drawrow(yy, name, v, hv, col, vpos, vneg, hpos, hneg)
      G.setColor(col)
      G.print(name, X0 + 12, yy)
      -- vertical bar
      local bx = X0 + 306
      G.setColor(0.25, 0.28, 0.32)
      G.line(bx, yy + 1, bx, yy + 11)
      local w = U.clamp(v / scale * 46, -46, 46)
      G.setColor(col[1], col[2], col[3], 0.85)
      G.rectangle("fill", math.min(bx, bx + w), yy + 3, math.max(1, math.abs(w)), 7)
      G.setColor(0.9, 0.9, 0.86)
      G.print(signed(v, vpos, vneg), X0 + 224, yy)
      local hx = X0 + 480
      G.setColor(0.25, 0.28, 0.32)
      G.line(hx, yy + 1, hx, yy + 11)
      w = U.clamp(hv / scale * 46, -46, 46)
      G.setColor(col[1], col[2], col[3], 0.85)
      G.rectangle("fill", math.min(hx, hx + w), yy + 3, math.max(1, math.abs(w)), 7)
      G.setColor(0.9, 0.9, 0.86)
      G.print(signed(hv, "R", "L"), X0 + 392, yy)
    end
    local yy = ty + 16
    local rh = (#an.rows > 7) and 12 or 13
    for _, r in ipairs(an.rows) do
      drawrow(yy, r.name, r.v, r.h, ROW_COLORS[r.key] or { 1, 1, 1 }, "U", "D")
      yy = yy + rh
    end
    G.setColor(0.4, 0.45, 0.5)
    G.line(X0 + 12, yy + 1, X0 + PW - 12, yy + 1)
    yy = yy + 4
    G.setFont(Fonts.small)
    G.setColor(1, 1, 1)
    G.print("Miss at the plate", X0 + 12, yy)
    G.print(signed(an.up, "U", "D"), X0 + 224, yy)
    G.print(signed(an.right, "R", "L"), X0 + 392, yy)
    yy = yy + 16
    if an.eff_wind and not db.match_live then
      local e = an.eff_wind
      G.setColor(1, 0.78, 0.25)
      local txt
      if math.abs(e) < 0.4 * B.MPS_PER_MPH then
        txt = "The wind did next to nothing to this bullet."
      else
        txt = string.format("The wind moved it like a steady %s crosswind from the %s.",
          U.speed(math.abs(e)), e > 0 and "left" or "right")
      end
      G.print(txt, X0 + 12, yy)
    elseif db.match_live then
      G.setColor(0.6, 0.66, 0.7)
      G.print("Wind detail is held back until the stage ends.", X0 + 12, yy)
    end
    if db.call and an.eff_wind and not db.match_live then
      local function side(c)
        if math.abs(c) < 0.05 * B.MPS_PER_MPH then return "calm" end
        return string.format("%s %.1f", c > 0 and "R" or "L", U.speed_value(math.abs(c)))
      end
      G.setColor(0.7, 0.9, 1)
      G.print(string.format("Your call: %s    actual: %s    off by %.1f %s", side(db.call), side(an.eff_wind),
        U.speed_value(math.abs(db.call_err)), U.speed_unit()), X0 + 12, yy + 14)
    end
  end

  -- The wind, as it was at the break and as the bullet met it.
  if ch and not db.match_live then
    local wy = Y0 + 352
    G.setFont(Fonts.small)
    G.setColor(0.6, 0.66, 0.7)
    G.print("WIND BY ZONE (" .. U.speed_unit() .. ", R = to your right):  at the break  >  met by the bullet", X0 + 12, wy)
    local colw = (PW - 24) / #ch.zones
    for i, z in ipairs(ch.zones) do
      local x = X0 + 12 + (i - 1) * colw
      local function side(c)
        if math.abs(c) < 0.05 * B.MPS_PER_MPH then return "calm" end
        return string.format("%s %.1f", c > 0 and "R" or "L", U.speed_value(math.abs(c)))
      end
      G.setColor(0.92, 0.92, 0.88)
      G.print(string.format("Z%d", i), x, wy + 15)
      G.setColor(1, 0.78, 0.25)
      G.print(side(z.now) .. " > " .. side(z.flown), x + 22, wy + 15)
      G.setColor(0.6, 0.66, 0.7)
      local note = {}
      if math.abs(z.vert) > 0.15 then
        note[#note + 1] = string.format("%s %.1f", z.vert > 0 and "up" or "down", U.speed_value(math.abs(z.vert)))
      end
      if z.k and z.k > 1.08 then note[#note + 1] = "crest"
      elseif z.k and z.k < 0.93 then note[#note + 1] = "hollow" end
      G.print(table.concat(note, ", "), x + 22, wy + 28)
    end
  end

  G.setColor(.55, .88, .72)
  G.setFont(Fonts.menu)
  G.printf(I.prompt("Left / right   Browse      {select} Targets      {b} Close"), X0 + 8, Y0 + PH - 25, PW-16, "center")
end

function R:draw_calc()
  local c = self.calc
  local x, y, w, h = 330, 30, 206, 284
  panel(x, y, w, h, 0.93)
  G.setFont(Fonts.small)
  G.setColor(1, 0.85, 0.4)
  G.print("BALLISTIC CALCULATOR", x + 8, y + 6)
  local clock = c.clock
  local hr = math.floor(clock + 0.0001)
  local from_txt = string.format("%d:%02d", hr == 0 and 12 or hr, (clock - hr) >= 0.25 and 30 or 0)
  local rows = {
    { "Range", U.dist(c.range) },
    { "Angle", string.format("%+.1f°", math.deg(c.angle)) },
    { "Wind", U.speed(c.speed) },
    { "Wind from", from_txt },
  }
  for i, r in ipairs(rows) do
    local yy = y + 26 + (i - 1) * 20
    if i == c.field then
      G.setColor(1, 0.8, 0.3, 0.18)
      G.rectangle("fill", x + 4, yy - 2, w - 8, 18, 3, 3)
    end
    G.setFont(Fonts.small)
    G.setColor(0.6, 0.66, 0.7)
    G.print(r[1], x + 10, yy + 1)
    G.setFont(Fonts.medium)
    G.setColor(i == c.field and 1 or 0.92, i == c.field and 0.9 or 0.92, i == c.field and 0.5 or 0.88)
    G.print(r[2], x + 92, yy - 1)
  end
  G.setFont(Fonts.tiny)
  G.setColor(0.5, 0.55, 0.6)
  G.print("12:00 = from target, 3:00 = from right", x + 10, y + 108)
  local sol = c.sol
  G.setColor(0.4, 0.45, 0.5)
  G.line(x + 8, y + 122, x + w - 8, y + 122)
  if sol then
    local out = {
      { "Elevation", signed(sol.elev, "U", "D") .. " " .. U.angle_name() },
      { "Windage", signed(sol.drift, "R", "L") .. " " .. U.angle_name() },
      { "Flight time", string.format("%.2f s", sol.tof) },
      { "Velocity", U.velocity(sol.vel) },
      { "Mach", string.format("%.2f%s", sol.mach or 0, (sol.mach or 9) < 1.2 and "  transonic" or "") },
      { "Energy", U.energy(sol.energy) },
    }
    for i, r in ipairs(out) do
      local yy = y + 128 + (i - 1) * 21
      G.setFont(Fonts.small)
      G.setColor(0.6, 0.66, 0.7)
      G.print(r[1], x + 10, yy + 2)
      G.setFont(i <= 2 and Fonts.medium or Fonts.small)
      local hot = (i == 5 and (sol.mach or 9) < 1.2)
      G.setColor(hot and 1 or 0.95, hot and 0.65 or 0.95, hot and 0.5 or 0.9)
      G.print(r[2], x + 92, yy + (i <= 2 and 0 or 2))
    end
  else
    G.setFont(Fonts.small)
    G.setColor(1, 0.55, 0.45)
    G.print("This load cannot reach that far.", x + 10, y + 136)
  end
  G.setFont(Fonts.tiny)
  G.setColor(0.6, 0.66, 0.7)
  G.print("Air: as measured now (" .. U.temp(self.world.temp) .. ")", x + 10, y + 258)
  G.print(I.prompt("{a} apply   {b} close   {zoomout}/{zoomin} coarse"), x + 10, y + 270)
end

function R:summary_lines()
  local st = self.stats
  local lines = {}
  local acc = (self.shots > 0) and (self.hits / self.shots * 100) or 0
  lines[#lines + 1] = string.format("Shots %d   Hits %d   (%.0f %%)", self.shots, self.hits, acc)
  if st.miss_n > 0 then
    lines[#lines + 1] = string.format("Average miss %s %s", U.ang(st.miss_sum / st.miss_n), U.angle_name())
  end
  return lines
end

local CAUSE_NAMES = { hold = "Your hold", wind = "Wind", spin = "Spin drift", cor = "Coriolis", move = "Target moved",
  cant = "Rifle cant", track = "Scope tracking", rifle = "Rifle and load", dial = "Dialed solution" }
local CAUSE_ORDER = { "hold", "wind", "spin", "cor", "cant", "move", "track", "rifle", "dial" }

function R:draw_summary()
  local x, y, w, h = 110, 40, 420, 400
  panel(x, y, w, h, 0.96)
  G.setFont(Fonts.big)
  G.setColor(1, 0.85, 0.4)
  G.print("Session summary", x + 14, y + 10)
  G.setFont(Fonts.medium)
  G.setColor(0.92, 0.92, 0.88)
  local yy = y + 46
  for _, l in ipairs(self:summary_lines()) do G.print(l, x + 14, yy); yy = yy + 20 end
  yy = yy + 6
  G.setFont(Fonts.small)
  G.setColor(0.6, 0.66, 0.7)
  G.print("WHAT MOVED YOUR BULLETS  (average size, " .. U.angle_name() .. ")", x + 14, yy)
  yy = yy + 16
  local maxv, worst, worst_v = 0.01, nil, 0
  local avg = {}
  for _, k in ipairs(CAUSE_ORDER) do
    local c = self.stats.causes[k]
    if c and c.n > 0 then
      avg[k] = c.sum / c.n
      maxv = math.max(maxv, avg[k])
      if k ~= "dial" and avg[k] > worst_v then worst, worst_v = k, avg[k] end
    end
  end
  for _, k in ipairs(CAUSE_ORDER) do
    if avg[k] then
      G.setColor(ROW_COLORS[k] or { 1, 1, 1 })
      G.print(CAUSE_NAMES[k], x + 14, yy)
      G.rectangle("fill", x + 130, yy + 3, math.max(1, avg[k] / maxv * 200), 7)
      G.setColor(0.9, 0.9, 0.86)
      G.print(U.ang(avg[k], 2), x + 340, yy)
      yy = yy + 16
    end
  end
  if yy == y + 46 + 20 * #self:summary_lines() + 6 + 16 then
    G.setColor(0.6, 0.66, 0.7)
    G.print("Fire a few shots first.", x + 14, yy)
    yy = yy + 16
  end
  yy = yy + 8
  G.setFont(Fonts.medium)
  G.setColor(1, 0.78, 0.25)
  local calls = self.stats.calls
  if #calls > 0 then
    local ab, bias = 0, 0
    for _, c in ipairs(calls) do ab = ab + math.abs(c.err); bias = bias + c.strength end
    ab, bias = ab / #calls / B.MPS_PER_MPH, bias / #calls / B.MPS_PER_MPH
    G.print(string.format("Wind calls: %d, off by %s on average", #calls, U.speed(ab * B.MPS_PER_MPH)), x + 14, yy)
    yy = yy + 20
    G.setFont(Fonts.small)
    G.setColor(0.85, 0.85, 0.8)
    if math.abs(bias) < 0.7 then
      G.print("No clear bias. Your reads are balanced.", x + 14, yy)
    else
      G.print(string.format("You tend to call the wind %s by about %s.", bias < 0 and "too light" or "too strong",
        U.speed(math.abs(bias) * B.MPS_PER_MPH)), x + 14, yy)
    end
    yy = yy + 16
  else
    G.print(I.prompt("No wind calls yet. Calculator ({y})."), x + 14, yy)
    yy = yy + 20
  end
  G.setFont(Fonts.small)
  G.setColor(0.85, 0.85, 0.8)
  if worst and worst_v > 0.15 then
    G.print("Biggest effect on your shots: " .. CAUSE_NAMES[worst]:lower() .. ".", x + 14, yy)
  end
  G.setFont(Fonts.menu)
  G.setColor(.55, .88, .72)
  G.print(I.prompt("{a} / {b} Back"), x + 14, y + h - 30)
end

function R:draw_drill_overlay()
  local d = self.drill
  if not d or d.state ~= "done" then return end
  local y = result_card(self, "Wind Drill complete", 4, self.campaign and "{a} Mission results" or "{a} Back to title")
  if d.mean_err then
    G.print(string.format("Wind calls off by %s on average", U.speed(d.mean_err * B.MPS_PER_MPH)), 58, y)
    local b = 0
    for _, v in ipairs(d.strength) do b = b + v end
    b = b / #d.strength
    if math.abs(b) < 0.7 then G.print("No clear bias.", 58, y + ROW)
    else G.print(string.format("You called the wind %s by about %s.", b < 0 and "too light" or "too strong", U.speed(math.abs(b) * B.MPS_PER_MPH)), 58, y + ROW) end
  else
    G.print(I.prompt("No wind calls recorded (use the calculator, {y})."), 58, y)
  end
  local award = self.campaign and string.format("First try    %d / 10     ", d.first_try or 0) or ""
  G.print(award .. string.format("Drill award    %d points", d.points or 0), 58, y + ROW * 2)
  G.setFont(Fonts.medium)
  G.setColor(0.74, 0.8, 0.84)
  G.print("Under " .. U.speed(1.5 * B.MPS_PER_MPH) .. " average error earns a bonus.", 58, y + ROW * 3)
end

function R:draw()
  -- The pause page is opaque. Keep input and network updates alive, but do
  -- not rebuild terrain or advance any presentation effects underneath it.
  if self.arcade and self.match.state == "done" then return require("src.arcade").wait(self) end
  if self.pause then return self:draw_pause() end
  if self.daily_key and not self.campaign and self.match.state == "done" then
    Daily.pending(self)
    return
  end
  if (self.match and self.match.state == "summary") or (self.drill and self.drill.state == "done") then
    -- Completed scorecards do not need the live scenery behind them.
    if self.drill then self:draw_drill_overlay() else self:draw_match_overlay() end
    self:draw_message()
    return
  end
  local yaw, pitch = self:aim_view()
  G.setFont(Fonts.small)
  local called = self:called_target()
  local mag = self.mag
  local cm = self.cam
  local no_reticle = false
  if cm.b > 0 and cm.target then
    -- Ease from the player's view onto the plate.
    local tg = cm.target
    local hd = math.sqrt(tg.x ^ 2 + tg.z ^ 2)
    local yt, pt = atan2(tg.z, tg.x), atan2(tg.y, hd)
    local theta = math.max(tg.w, tg.h) / tg.dist
    local mt = U.clamp(185 / (1000 * theta / 0.7), 6, 60)
    local e = cm.b * cm.b * (3 - 2 * cm.b)
    yaw, pitch = yaw + (yt - yaw) * e, pitch + (pt - pitch) * e
    mag = math.exp(math.log(mag) + (math.log(mt) - math.log(mag)) * e)
    no_reticle = e > 0.35
  end
  local prop, prop_x, prop_y, prop_away
  if not no_reticle then prop, prop_x, prop_y, prop_away = self:prop_view() end
  local eye_x = no_reticle and 0 or U.clamp(((self.sway_x or 0) * 0.025 + self.recoil.x * 0.008), -0.055, 0.055)
  local eye_y = no_reticle and 0 or U.clamp(((self.sway_y or 0) * 0.025 - self.recoil.y * 0.010), -0.055, 0.055)
  Scope.draw(self.world, {
    prop = prop, prop_x = prop_x, prop_y = prop_y, prop_away = prop_away,
    yaw = yaw, pitch = pitch, mag = mag, time = self.time, reticle = self.preset.reticle,
    flights = self.flights, dust = self.dust, settings = self.settings,
    focus = self.lase and self.lase.d or (called and called.dist), called = called,
    mark_call = (self.campaign or self.arcade) and not self.overlay and not self.pause and not self.moving and cm.b == 0,
    -- In a spotter team only the spotter's glass shows the mirage.
    no_mirage = self.vmode == "spotter" and self.vrole == "shooter",
    heat = self.match and self.match.stages[self.match.i].heat, flash = self.muzzle_flash,
    smoke = self.smoke, eye_x = eye_x, eye_y = eye_y,
    popups = self.popups, slowing = self.slowing, no_reticle = no_reticle,
  })
  self:draw_hud()
  if self.coach then Coach.draw(self) end
  self:draw_level()
  if self.overlay == "kestrel" then self:draw_kestrel()
  elseif self.overlay == "dope" then self:draw_dope()
  elseif self.overlay == "list" then self:draw_list()
  elseif self.overlay == "debrief" then self:draw_debrief()
  elseif self.overlay == "calc" then self:draw_calc() end
  if self.versus and self.vmode == "duel" then
    if (self.hit_flash or 0) > 0 then
      G.setColor(0.9, 0.1, 0.05, 0.5 * math.min(1, self.hit_flash / 0.4))
      G.rectangle("fill", 0, 0, 640, 480)
    end
    if self.cover_t > 0 then
      G.setFont(Fonts.big)
      G.setColor(1, 0.85, 0.3, 0.9)
      G.printf("IN COVER", 0, 60, 640, "center")
      if self.match.state == "live" and not self.duel.moved then
        G.setFont(Fonts.small)
        G.printf("left / right: crawl", 0, 88, 640, "center")
      end
    end
    if (self.report_t or 0) > 0 then
      G.setFont(Fonts.medium)
      G.setColor(1, 0.75, 0.6, math.min(1, self.report_t))
      G.printf(string.format("Their report, %.1f s after the shot", self.report_delay), 0, 106, 640, "center")
    end
  end
  if self.moving and self.match.state == "live" then
    local st = self.match.stages[self.match.i]
    G.setFont(Fonts.big)
    G.setColor(0, 0, 0, 0.6)
    G.rectangle("fill", 140, 56, 360, 32, 4, 4)
    G.setColor(1, 0.85, 0.3, 0.95)
    G.printf(string.format("Moving to %s  %d", Prs.pos_name(st.legs[self.moving.leg].pos):lower(), math.ceil(self.moving.t)), 0, 60, 640, "center")
  end
  self:draw_match_overlay()
  if self.arcade and not self.overlay and not self.pause then require("src.arcade").hud(self) end
  if self.finish_choice then Handheld.finish() end
end

return R
