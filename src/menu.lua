-- src/menu.lua: title, rifle and venue selection, settings.
local B = require("ob.ballistics")
local U = require("src.util")
local D = require("src.data")
local I = require("src.input")
local A = require("src.audio")
local Fonts = require("src.fonts")
local Builder = require("src.builder")
local Spotter = require("src.spotter")
local Targets = require("src.targets")
local Net = require("src.net")
local Version = require("src.version")
local Spot = require("src.spot")
local Load = require("src.handload")
local Shop = require("src.shop")
local Prs = require("src.prs")
local Bench = require("src.bench")
local Season = require("src.season")
local Share = require("src.share")

local G = love.graphics

local M = {}
M.__index = M
M.MAX_CUSTOM = 6

M.SETTINGS = {
  { key = "units", name = "Units", values = { "yd_mil", "m_mil", "yd_moa" },
    labels = { "Yards + MIL", "Meters + MIL", "Yards + MOA" } },
  { key = "spotter", name = "Spotter calls", values = { true, false }, labels = { "On", "Off" },
    help = "A spotter calls your misses. Off: read the splash yourself." },
  { key = "spotter_style", name = "Spotter style", values = { "standard", "terse", "chatty", "coach" },
    labels = { "Standard", "Terse", "Chatty", "Coach" },
    help = "Terse: just the numbers. Chatty: banter. Coach: adds the biggest cause of a miss. A spotter who has shot with you longer also reads the wind." },
  { key = "slowmo", name = "Impact view", values = { "slow", "cam", "off" }, labels = { "Slow-mo", "Impact cam", "Off" },
    help = "Slow motion for the last moment of long flights. Impact cam also swings the scope onto the plate (move the stick to cancel)." },
  { key = "ghost", name = "Ghost line", values = { true, false }, labels = { "On", "Off" },
    help = "The debrief draws the path that would have hit the plate." },
  { key = "forgiving", name = "Forgiving plates", values = { false, true }, labels = { "Off", "On (+30%)" },
    help = "Plates and silhouettes count a hit 30% wider. For learning." },
  { key = "help", name = "Ballistic help", values = { "calc", "card", "none" },
    labels = { "Calculator", "DOPE card", "None" },
    help = "Calculator: live solution for any range, angle and wind. DOPE card: a fixed table printed at the start. None: you do the work (a rangefinder and the weather meter remain)." },
  { key = "career_locks", name = "Career locks", values = { true, false }, labels = { "On", "Off (all open)" },
    help = "On: points unlock rifles and venues and pay for parts. Off: all open and free." },
  { key = "detail", name = "Scenery detail", values = { "high", "low" }, labels = { "High", "Low (faster)" },
    help = "Low draws less scenery. Try it if the frame rate drops on the handheld." },
  { key = "sway", name = "Wobble", values = { "real", "low", "off" }, labels = { "Realistic", "Low", "Off" } },
  { key = "coriolis", name = "Coriolis", values = { true, false }, labels = { "On", "Off" },
    help = "Earth rotation, from the venue's latitude and your heading." },
  { key = "spin", name = "Spin drift", values = { true, false }, labels = { "On", "Off" },
    help = "Litz's spin drift with Miller stability (right-hand twist)." },
  { key = "trace", name = "Bullet trace", values = { true, false }, labels = { "On", "Off" } },
  { key = "labels", name = "Plate numbers", values = { true, false }, labels = { "On", "Off" } },
  { key = "swap_ab", name = "Swap A/B", values = { false, true }, labels = { "Off", "On" },
    help = "If confirm and back feel reversed on your device." },
  { key = "volume", name = "Volume", values = { 0.8, 1.0, 0, 0.2, 0.4, 0.6 },
    labels = { "80%", "100%", "Mute", "20%", "40%", "60%" } },
  { key = "perf", name = "Performance", values = { false, true }, labels = { "Off", "On" },
    help = "Shows FPS, longest frame, counts over 34 and 50 ms, Lua memory and draw calls. Updates once a second." },
}

function M.new(app, screen, opts)
  local self = setmetatable({}, M)
  self.app = app
  self.screen = screen or "title"
  self.sel = 1
  self.opts = opts or {}
  self.time = 0
  if self.screen == "rifle" then
    local _, i = app:rifle_by_id(app.settings.rifle); self.sel = i
  elseif self.screen == "venue" then
    local _, i = D.venue_by_id(app.settings.venue); self.sel = i
  end
  return self
end

local TITLE_ITEMS = { "Range Day", "Match", "Season", "Wind Drill", "Field Stage", "Challenges", "Daily", "Rifle Workshop", "Logbook",
  "Wi-Fi Play", "Settings", "Quit" }
local TITLE_HELP = {
  ["Range Day"] = "Jump into Prairie Flats, or customize your session. Stay as long as you like.",
  Match = "Play five timed stages. On the venue screen, press left or right for a three-stage PRS course.",
  Season = "Meet five rivals over six events. Your season is saved between events.",
  ["Wind Drill"] = "A ten-round drill with a report on your consistency.",
  ["Field Stage"] = "A short event with five unknown distances and limited help.",
  Challenges = "Earn badges for completing challenges. Find your records at the end of the list.",
  Daily = "Try today's course solo or pass the handheld to a friend for the same event.",
  ["Rifle Workshop"] = "Manage your saved builds, browse goals or enter a shared code.",
  Logbook = "Review recent results and your career statistics.",
  ["Wi-Fi Play"] = "Host or join a game on the same network. Both devices need the same version.",
  Settings = "Adjust controls, sound, scenery and the performance display.",
  Quit = "Close Open Range and return to the launcher.",
}
local LOG_ROWS = 22

M.VS_MODES = {
  { id = "score", name = "Score duel", info = "Both of you shoot the same six targets in the same weather. The higher score wins." },
  { id = "spotter", name = "Spotter and shooter", info = "One shoots with only a DOPE card. The other sees where each round lands, reads the wind and calls corrections." },
  { id = "duel", name = "Sniper duel", info = "You are each other's target: A 4, C 2, D 1. First to 8 (12 up close) takes a round, best of 3. {x} ducks; left/right crawls." },
}

-- Overridable for tests: a function returning a transport (see src/net.lua).
M.net_transport = function() return Net.udp_transport() end

function M:count()
  if self.screen == "title" then return #TITLE_ITEMS
  elseif self.screen == "versus" then return 1
  elseif self.screen == "rifle" then return #self.app:all_rifles()
  elseif self.screen == "workshop" then return #self.app.custom + (#self.app.custom < M.MAX_CUSTOM and 1 or 0) + 2
  elseif self.screen == "goals" then return #D.build_goals
  elseif self.screen == "challenges" then return #D.challenges + 1
  elseif self.screen == "records" then return #self:badge_list()
  elseif self.screen == "builder" then return Builder.N + 3
  elseif self.screen == "venue" then return #D.venues
  elseif self.screen == "settings" then return #M.SETTINGS + 1
  elseif self.screen == "logbook" then return 1 end
  return 1
end

-- Today's venue, rifle and weather: the same for everyone.
function M:start_daily()
  local app = self.app
  local key = app:daily_key()
  local n = tonumber(key) or 0
  local rifles = {}
  for _, r in ipairs(D.rifles) do if r.id ~= "22lr" then rifles[#rifles + 1] = r end end
  local venue = D.venues[n % #D.venues + 1]
  local rifle = rifles[math.floor(n / 7) % #rifles + 1]
  app:start_range("daily", rifle, venue, { seed = n, daily_key = key })
end

-- Every badge, as a list (names, whether earned).
function M:badge_list()
  local out = {}
  for _, b in ipairs(D.badges) do out[#out + 1] = { id = b.id, name = b.name, info = b.info, points = b.points } end
  for _, c in ipairs(D.challenges) do out[#out + 1] = { id = "ch_" .. c.id, name = c.name, info = "Challenge: " .. c.info, points = c.reward } end
  for _, g in ipairs(D.build_goals) do out[#out + 1] = { id = "wb_" .. g.id, name = g.name, info = "Build goal: " .. g.info, points = g.reward } end
  return out
end

function M:open_builder(rifle, index, goal)
  -- Barrel wear already on the rifle is fixed before its load can change.
  if rifle.rounds and rifle.rounds > 0 then rifle.worn = D.wear(rifle) end
  local r = {}
  for k, v in pairs(rifle) do r[k] = v end
  r.hand = Load.copy(rifle.hand)
  if r.parts then
    r.parts = {}
    for k, v in pairs(rifle.parts) do r.parts[k] = v end
  else
    Builder.upgrade(r)
  end
  local app = self.app
  local sc = M.new(app, "builder")
  local st = { base = 1, index = index }
  if index then
    -- Whatever the saved rifle already carries stays its own.
    st.had = {}
    for k, v in pairs(r.parts) do st.had[k] = v end
  end
  local function mine(kind, id) return (st.had and st.had[kind] == id) or Shop.owns(app, kind, id) end
  if not goal then
    st.locked = function(p, kind)
      return app.settings.career_locks and app:points() < (p.unlock or 0) and not mine(kind, p.id)
    end
    st.usable = function(kind, id) return not app.settings.career_locks or mine(kind, id) end
  end
  if app.settings.career_locks then
    st.price = function(kind, id)
      if not mine(kind, id) then return D.part(kind, id).price end
    end
  end
  sc.edit, sc.st = r, st
  sc.goal = goal
  sc.pv = Builder.preview(r)
  self.app:set_scene(sc)
end

-- The automatic name of a rifle, numbered if another one already has it.
local function unique_name(app, r, index)
  local base = Builder.auto_name(r)
  local name, n = base, 1
  local function taken(nm)
    for i, o in ipairs(app.custom) do if o.name == nm and i ~= index then return true end end
    return false
  end
  while taken(name) do n = n + 1; name = base .. " #" .. n end
  return name
end

-- The load bench, from the workshop list (on a saved rifle) ...
function M:bench_saved(index)
  local app = self.app
  local r = app.custom[index]
  local auto = Builder.auto_name(r)
  local was_auto = r.name == auto or (r.name or ""):sub(1, #auto + 2) == auto .. " #"
  app:set_scene(Bench.new(app, r, { back = function(b)
    A.clear()
    if b.changed and was_auto then r.name = unique_name(app, r, index) end
    app:save()
    local sc = M.new(app, "workshop")
    sc.sel = index
    app:set_scene(sc)
  end }))
end

-- ... or from the builder, on the rifle being edited.
function M:bench_edit()
  local app, sc = self.app, self
  D.finish_custom(self.edit)
  app:set_scene(Bench.new(app, self.edit, { owner = self.st.index and app.custom[self.st.index] or nil, back = function(b)
    A.clear()
    if b.changed then
      app:save()
      sc.pv_dirty, sc.pv_changed = true, -1
    end
    app:set_scene(sc)
  end }))
end

function M:save_rifle()
  local app = self.app
  local r = self.edit
  D.finish_custom(r)
  -- A rifle from a code may ask for parts that are not on sale yet.
  local locked = self:locked_part(r)
  if locked then
    self.st.msg = string.format("%s is not yet unlocked: it needs %d career points.", locked.name, locked.unlock)
    A.play("beep", 0.2)
    return
  end
  -- A build goal is judged first: it can be met even if the rifle is too
  -- dear to keep.
  local won, goal_met = {}, false
  if self.goal then
    local _, ok = Builder.eval_goal(self.goal, Builder.preview(r))
    goal_met = ok
  end
  local paid, price = Shop.buy(app, r, self.st.had)
  if not paid and goal_met then
    -- The badge's own pay may be what covers it.
    local nm = app:award("wb_" .. self.goal.id)
    if nm then won[#won + 1] = nm; app:save() end
    paid, price = Shop.buy(app, r, self.st.had)
    if not paid then
      local sc = M.new(app, "workshop")
      sc.note = (nm and ("Badge: " .. nm .. ". ") or "Goal met. ") .. "Not kept: " .. Shop.money(price - Shop.cash(app)) .. " short."
      app:set_scene(sc)
      A.play("beep", 0.3)
      return
    end
  end
  if not paid then
    self.st.msg = string.format("Not enough money: the new parts cost %s and you have %s.", Shop.money(price), Shop.money(Shop.cash(app)))
    A.play("beep", 0.2)
    return
  end
  if not r.id then r.id = app:next_custom_id() end
  r.name = unique_name(app, r, self.st.index)
  local idx = self.st.index or (#app.custom + 1)
  app.custom[idx] = r
  app.settings.rifle = r.id
  local gn = app:award("gunsmith")
  if gn then won[#won + 1] = gn end
  if goal_met then
    local nm = app:award("wb_" .. self.goal.id)
    if nm then won[#won + 1] = nm end
  end
  app:save()
  local sc = M.new(app, "workshop")
  sc.sel = idx
  if #won > 0 then sc.note = "Badge: " .. table.concat(won, ", ") end
  if price > 0 then sc.note = "Bought " .. Shop.money(price) .. " of parts. " .. (sc.note or "") end
  app:set_scene(sc)
  A.play("beep", 0.3)
end

function M:vs_rifles()
  local out = {}
  for _, r in ipairs(D.rifles) do if r.id ~= "22lr" then out[#out + 1] = r end end
  return out
end

function M:vs_host()
  local app, vs = self.app, self.vs
  local t, err = M.net_transport()
  if not t then vs.error = "Wi-Fi play is not available here (" .. tostring(err) .. ")."; return end
  vs.error = nil
  vs.code = string.format("%04d", (love.math and love.math.random or math.random)(0, 9999))
  vs.cfg = { seed = (os.time() % 900000) + 11, rifle = self:vs_rifles()[vs.rifle].id, venue = D.venues[vs.venue].id,
    mode = M.VS_MODES[vs.mode].id, swap = vs.swap }
  vs.sess = Net.new(t, "host", vs.code, "Host", vs.cfg)
  vs.stage = "host"
end

function M:vs_join()
  local vs = self.vs
  local t, err = M.net_transport()
  if not t then vs.error = "Wi-Fi play is not available here (" .. tostring(err) .. ")."; return end
  vs.error = nil
  local code = string.format("%d%d%d%d", vs.digits[1], vs.digits[2], vs.digits[3], vs.digits[4])
  vs.sess = Net.new(t, "join", code, "Guest")
  vs.stage = "join_wait"
end

function M:vs_close()
  local vs = self.vs
  if vs.sess then vs.sess:bye(); vs.sess:close(); vs.sess = nil end
end

function M:vs_launch()
  local app, sess = self.app, self.vs.sess
  local cfg = sess.cfg
  local rifle, venue = D.rifle_by_id(cfg.rifle), D.venue_by_id(cfg.venue)
  if cfg.mode == "spotter" and sess:my_role() == "spotter" then
    app:set_scene(Spot.new(app, sess, venue, rifle))
  else
    app:start_range("versus", rifle, venue, { seed = cfg.seed, versus = sess })
  end
end

function M:update_versus(dt)
  local app = self.app
  self.vs = self.vs or { stage = "menu", sel = 1, digits = { 0, 0, 0, 0 }, pos = 1, rifle = 2, venue = 1, mode = 1, swap = false }
  local vs = self.vs
  local function cycle(v, n, d) return (v - 1 + d) % n + 1 end
  if vs.stage == "menu" then
    if I.pressed("up") then vs.sel = cycle(vs.sel, 3, -1); A.play("click", 0.3) end
    if I.pressed("down") then vs.sel = cycle(vs.sel, 3, 1); A.play("click", 0.3) end
    if I.pressed("a") then
      if vs.sel == 1 then self:vs_host()
      elseif vs.sel == 2 then vs.stage = "join_code"; vs.error = nil
      else app:go_title() end
    elseif I.pressed("b") then app:go_title() end
  elseif vs.stage == "host" then
    local sess = vs.sess
    sess:update(dt)
    local changed = false
    local rifles = self:vs_rifles()
    if I.pressed("left") then vs.rifle = cycle(vs.rifle, #rifles, -1); changed = true end
    if I.pressed("right") then vs.rifle = cycle(vs.rifle, #rifles, 1); changed = true end
    if I.pressed("up") then vs.venue = cycle(vs.venue, #D.venues, -1); changed = true end
    if I.pressed("down") then vs.venue = cycle(vs.venue, #D.venues, 1); changed = true end
    if I.pressed("x") then vs.mode = cycle(vs.mode, #M.VS_MODES, 1); changed = true end
    if I.pressed("y") then vs.swap = not vs.swap; changed = true end
    if changed and sess.state ~= "starting" and sess.state ~= "playing" then
      sess.cfg.rifle, sess.cfg.venue = rifles[vs.rifle].id, D.venues[vs.venue].id
      sess.cfg.mode, sess.cfg.swap = M.VS_MODES[vs.mode].id, vs.swap
      A.play("click", 0.3)
    end
    if I.pressed("a") then
      if sess.state == "linked" then sess:start() else A.play("beep", 0.3) end
    elseif I.pressed("b") then self:vs_close(); vs.stage = "menu" end
    if sess.state == "playing" then self:vs_launch() end
  elseif vs.stage == "join_code" then
    if I.pressed("up") then vs.digits[vs.pos] = (vs.digits[vs.pos] + 1) % 10; A.play("click", 0.3) end
    if I.pressed("down") then vs.digits[vs.pos] = (vs.digits[vs.pos] - 1) % 10; A.play("click", 0.3) end
    if I.pressed("right") then vs.pos = cycle(vs.pos, 4, 1) end
    if I.pressed("left") then vs.pos = cycle(vs.pos, 4, -1) end
    if I.pressed("a") then self:vs_join()
    elseif I.pressed("b") then vs.stage = "menu" end
  elseif vs.stage == "join_wait" then
    local sess = vs.sess
    sess:update(dt)
    if sess.go then sess.go = false; self:vs_launch(); return end
    if I.pressed("b") then self:vs_close(); vs.stage = "join_code" end
  end
end

function M:update(dt)
  self.time = self.time + dt
  if self.screen == "versus" then return self:update_versus(dt) end
  local n = self:count()
  if I.pressed("up") then self.sel = (self.sel - 2) % n + 1; A.play("click", 0.3) end
  if I.pressed("down") then self.sel = self.sel % n + 1; A.play("click", 0.3) end
  local s = self.app.settings
  if self.screen == "title" then
    local item = TITLE_ITEMS[self.sel]
    if item == "Range Day" and I.pressed("x") then
      self.app:set_scene(M.new(self.app, "rifle", { mode = "range" }))
    elseif I.pressed("a") or I.pressed("start") then
      if item == "Range Day" then
        self.app:start_range("range", D.rifle_by_id("308"), D.venue_by_id("prairie"),
          { welcome = not self.app.career.range_intro_done })
      elseif item == "Match" then self.app:set_scene(M.new(self.app, "rifle", { mode = "match" }))
      elseif item == "Season" then self.app:set_scene(M.new(self.app, "season"))
      elseif item == "Wind Drill" then self.app:set_scene(M.new(self.app, "rifle", { mode = "drill" }))
      elseif item == "Field Stage" then self.app:set_scene(M.new(self.app, "rifle", { mode = "field" }))
      elseif item == "Challenges" then self.app:set_scene(M.new(self.app, "challenges"))
      elseif item == "Daily" then self:start_daily()
      elseif item == "Rifle Workshop" then self.app:set_scene(M.new(self.app, "workshop"))
      elseif item == "Logbook" then self.app:set_scene(M.new(self.app, "logbook"))
      elseif item == "Wi-Fi Play" then self.app:set_scene(M.new(self.app, "versus"))
      elseif item == "Settings" then self.app:open_settings(nil)
      else love.event.quit() end
    end
  elseif self.screen == "season" then
    self:update_season()
  elseif self.screen == "share" then
    if I.pressed("a") or I.pressed("b") or I.pressed("select") then
      local sc = M.new(self.app, "workshop")
      sc.sel = self.opts.index
      self.app:set_scene(sc)
    end
  elseif self.screen == "entry" then
    self:update_entry()
  elseif self.screen == "rifle" and self.opts.mode == "season" then
    if I.pressed("a") then
      local r = self.app:all_rifles()[self.sel]
      if self.app:unlocked(r) and Season.fits(r) then
        -- Either a new season, or a stand-in for a rifle that has gone.
        if self.opts.change and self.app.career.season then
          self.app.career.season.rifle = r.id
          self.app:save()
        else
          self.app:new_season(r.id)
        end
        self.app:set_scene(M.new(self.app, "season"))
      else
        A.play("beep", 0.3)
      end
    elseif I.pressed("b") then self.app:set_scene(M.new(self.app, "season")) end
  elseif self.screen == "rifle" then
    if I.pressed("a") then
      local list = self.app:all_rifles()
      if self.app:unlocked(list[self.sel]) then
        s.rifle = list[self.sel].id
        self.app:save()
        self.app:set_scene(M.new(self.app, "venue", self.opts))
      else
        A.play("beep", 0.3)
      end
    elseif I.pressed("b") then self.app:go_title() end
  elseif self.screen == "venue" then
    -- A match can be the rifle match or the PRS course.
    if self.opts.mode == "match" and (I.pressed("left") or I.pressed("right")) then
      self.opts.prs = not self.opts.prs
      A.play("click", 0.4)
    end
    if I.pressed("a") then
      if self.app:unlocked(D.venues[self.sel]) then
        s.venue = D.venues[self.sel].id
        self.app:save()
        local mode = (self.opts.mode == "match" and self.opts.prs) and "prs" or self.opts.mode
        self.app:start_range(mode, self.app:rifle_by_id(s.rifle), D.venues[self.sel])
      else
        A.play("beep", 0.3)
      end
    elseif I.pressed("b") then self.app:set_scene(M.new(self.app, "rifle", self.opts)) end
  elseif self.screen == "workshop" then
    local custom = self.app.custom
    local has_new = #custom < M.MAX_CUSTOM
    local goals_i = #custom + (has_new and 1 or 0) + 1
    if I.pressed("a") then
      local r = custom[self.sel]
      if r then
        self:open_builder(r, self.sel)
      elseif self.sel == goals_i then
        self.app:set_scene(M.new(self.app, "goals"))
      elseif self.sel == goals_i + 1 then
        self.app:set_scene(M.new(self.app, "entry"))
      elseif has_new then
        self:open_builder(Shop.fit(self.app, Builder.new_rifle(self.app:rifle_by_id(s.rifle))), nil)
      end
    elseif I.pressed("start") and custom[self.sel] then
      self:bench_saved(self.sel)
    elseif I.pressed("select") and custom[self.sel] then
      self.app:set_scene(M.new(self.app, "share", { index = self.sel }))
    elseif I.pressed("y") and custom[self.sel] then
      D.rebarrel(custom[self.sel])
      self.app:save()
      A.play("bolt", 0.6)
      self.rebarreled = self.sel
    elseif I.pressed("x") and custom[self.sel] then
      if self.del_confirm == self.sel then
        local gone = table.remove(custom, self.sel)
        if s.rifle == gone.id then s.rifle = "308" end
        self.del_confirm = nil
        self.sel = math.max(1, math.min(self.sel, self:count()))
        self.app:save()
        A.play("beep", 0.3)
      else
        self.del_confirm = self.sel
        A.play("click", 0.4)
      end
    elseif I.pressed("up") or I.pressed("down") then
      self.del_confirm = nil
      self.rebarreled = nil
    elseif I.pressed("b") then self.app:go_title() end
  elseif self.screen == "goals" then
    if I.pressed("a") then
      local g = D.build_goals[self.sel]
      if #self.app.custom >= M.MAX_CUSTOM then
        A.play("beep", 0.3)
        self.full = true
      else
        local base = D.rifle_by_id(g.start)
        local r = Builder.new_rifle(base)
        r.len_manual = true
        self:open_builder(r, nil, g)
      end
    elseif I.pressed("b") then self.app:set_scene(M.new(self.app, "workshop")) end
  elseif self.screen == "challenges" then
    local app = self.app
    if I.pressed("a") then
      local ch = D.challenges[self.sel]
      if ch then
        local rifle, venue = D.rifle_by_id(ch.rifle), D.venue_by_id(ch.venue)
        if app:unlocked(rifle) and app:unlocked(venue) then
          app:start_range("challenge", rifle, venue, { challenge = ch })
        else
          A.play("beep", 0.3)
        end
      else
        app:set_scene(M.new(app, "records"))
      end
    elseif I.pressed("b") then app:go_title() end
  elseif self.screen == "records" then
    if I.pressed("b") or I.pressed("a") then self.app:set_scene(M.new(self.app, "challenges")) end
  elseif self.screen == "builder" then
    local r, st = self.edit, self.st
    if I.pressed("up") or I.pressed("down") then st.msg = nil end
    local f = Builder.fields[self.sel]
    if f then
      local dir, big = 0, false
      if I.pressed("right") or I.pressed("a") then dir = 1
      elseif I.pressed("left") then dir = -1
      elseif I.pressed("zoomin") then dir, big = 1, true
      elseif I.pressed("zoomout") then dir, big = -1, true end
      if dir ~= 0 then
        st.msg = nil
        f.adjust(r, st, dir, big)
        D.finish_custom(r)
        self.pv_dirty, self.pv_changed = true, self.time
        A.play("click", 0.4)
      end
    elseif I.pressed("a") then
      if self.sel == Builder.N + 1 then self:save_rifle()
      elseif self.sel == Builder.N + 2 then self:bench_edit()
      else self.app:set_scene(M.new(self.app, "workshop")) end
      return
    end
    if I.pressed("b") or I.pressed("start") then
      self.app:set_scene(M.new(self.app, "workshop"))
      return
    end
    -- The preview is several trajectories: recompute once the value settles.
    if self.pv_dirty and self.time - (self.pv_changed or 0) > 0.12 then
      self.pv = Builder.preview(r)
      self.pv_dirty = false
    end
  elseif self.screen == "logbook" then
    local n = #self.app.logbook
    if I.pressed("up") then self.scroll = math.max(0, (self.scroll or 0) - 1) end
    if I.pressed("down") then self.scroll = math.min(math.max(0, n - LOG_ROWS), (self.scroll or 0) + 1) end
    if I.pressed("b") or I.pressed("a") then self.app:go_title() end
  elseif self.screen == "settings" then
    local item = M.SETTINGS[self.sel]
    local function cycle(dir)
      local idx = 1
      for i, v in ipairs(item.values) do if v == s[item.key] then idx = i end end
      idx = (idx - 1 + dir) % #item.values + 1
      s[item.key] = item.values[idx]
      self.app:apply_settings()
      A.play("click", 0.4)
    end
    if item then
      if I.pressed("right") or I.pressed("a") then cycle(1) end
      if I.pressed("left") then cycle(-1) end
    elseif I.pressed("a") then
      self.app:close_settings()
      return
    end
    if I.pressed("b") or I.pressed("start") then self.app:close_settings() end
  end
end

local function panel(x, y, w, h)
  G.setColor(0.04, 0.05, 0.06, 0.88)
  G.rectangle("fill", x, y, w, h, 8, 8)
  G.setColor(0.5, 0.55, 0.6, 0.6)
  G.rectangle("line", x + 0.5, y + 0.5, w - 1, h - 1, 8, 8)
end

local function item_list(items, sel, x, y, step, width, locked)
  G.setFont(Fonts.medium)
  for i, s in ipairs(items) do
    local on = (i == sel)
    if on then
      G.setColor(1, 0.8, 0.3, 0.18)
      G.rectangle("fill", x - 6, y + (i - 1) * step - 3, width or 200, step - 2, 4, 4)
    end
    if locked and locked[i] then
      G.setColor(0.5, 0.5, 0.52)
      G.print(s, x, y + (i - 1) * step)
      G.setFont(Fonts.tiny)
      G.print("LOCKED", x + (width or 200) - 56, y + (i - 1) * step + 4)
      G.setFont(Fonts.medium)
    else
      G.setColor(on and 1 or 0.78, on and 0.88 or 0.78, on and 0.45 or 0.76)
      G.print(s, x, y + (i - 1) * step)
    end
  end
end

local function lock_note(app, item)
  return string.format("Unlocks at %d career points (you have %d). Win matches and finish Wind Drills to earn them.",
    item.unlock or 0, app:points())
end

---------------------------------------------------------------------------
-- Rifle codes (see src/share.lua)
---------------------------------------------------------------------------

-- The first part on rifle r that the builder would not let you pick.
function M:locked_part(r)
  if not (self.st and self.st.locked and r.parts) then return nil end
  for _, kind in ipairs(D.part_kinds) do
    local p = D.part(kind, r.parts[kind])
    if self.st.locked(p, kind) then return p end
  end
end

local ENTRY_COLS = 8

-- Reads the code typed so far (only when it has changed).
function M:entry_read()
  local app = self.app
  local text = app.code_draft or ""
  if self.read_for == text then return self.read end
  self.read_for = text
  local r = Share.decode(text)
  if not r then self.read = nil; return nil end
  local out = { rifle = r, name = Builder.auto_name(r), lines = {} }
  local P = r.parts
  out.lines[1] = D.part("barrel", P.barrel).name .. ", " .. D.part("action", P.action).name
  out.lines[2] = D.part("stock", P.stock).name .. ", " .. D.part("trigger", P.trigger).name
  out.lines[3] = D.part("optic", P.optic).name .. ", " .. D.part("muzzle", P.muzzle).name:lower()
  if app.settings.career_locks then
    local cost = Shop.cart(app, r)
    local need
    for _, kind in ipairs(D.part_kinds) do
      local p = D.part(kind, P[kind])
      if not Shop.owns(app, kind, p.id) and app:points() < (p.unlock or 0) and (not need or p.unlock > need) then need = p.unlock end
    end
    if need then
      out.note, out.bad = string.format("Some parts need %d career points (you have %d).", need, app:points()), true
    elseif cost > 0 then
      out.note = string.format("New parts: %s (you have %s), paid when you save.", Shop.money(cost), Shop.money(Shop.cash(app)))
      out.bad = cost > Shop.cash(app)
    else
      out.note = "You have all of its parts."
    end
  end
  self.read = out
  return out
end

function M:update_entry()
  local app = self.app
  local text = app.code_draft or ""
  local k = self.key or 0
  local rows = #Share.ALPHA / ENTRY_COLS
  local col, row = k % ENTRY_COLS, math.floor(k / ENTRY_COLS)
  if I.pressed("left") then col = (col - 1) % ENTRY_COLS; A.play("click", 0.3) end
  if I.pressed("right") then col = (col + 1) % ENTRY_COLS; A.play("click", 0.3) end
  if I.pressed("up") then row = (row - 1) % rows end
  if I.pressed("down") then row = (row + 1) % rows end
  self.key = row * ENTRY_COLS + col
  if I.pressed("a") then
    if #text < Share.MAX then
      app.code_draft = text .. Share.ALPHA:sub(self.key + 1, self.key + 1)
      self.msg = nil
      A.play("click", 0.5)
    else A.play("beep", 0.2) end
  elseif I.pressed("x") then
    app.code_draft, self.msg = text:sub(1, -2), nil
    A.play("click", 0.4)
  elseif I.pressed("y") then
    app.code_draft, self.msg = "", nil
    A.play("click", 0.4)
  elseif I.pressed("start") then
    local read = self:entry_read()
    if not read then
      self.msg = select(2, Share.decode(text))
      A.play("beep", 0.2)
    elseif #app.custom >= M.MAX_CUSTOM then
      self.msg = "The workshop is full. Delete a rifle first."
      A.play("beep", 0.2)
    else
      app.code_draft = ""
      self:open_builder(Share.decode(text), nil)
    end
  elseif I.pressed("b") then
    local sc = M.new(app, "workshop")
    sc.sel = sc:count()
    app:set_scene(sc)
  end
end

-- A code in fixed cells, sixteen to a row, in fours.
local function draw_code(code, x, y, cursor)
  G.setFont(Fonts.title)
  local n = #code + (cursor and 1 or 0)
  for i = 1, math.min(n, Share.MAX) do
    local c, line = (i - 1) % 16, math.floor((i - 1) / 16)
    local px, py = x + c * 24 + math.floor(c / 4) * 18, y + line * 36
    if i <= #code then
      G.setColor(0.98, 0.96, 0.88)
      G.print(code:sub(i, i), px + 2, py)
    else
      G.setColor(1, 0.8, 0.3, 0.8)
      G.rectangle("fill", px + 2, py + 28, 18, 3)
    end
  end
end

function M:draw_share()
  local app = self.app
  local r = app.custom[self.opts.index]
  panel(20, 20, 600, 440)
  G.setFont(Fonts.big)
  G.setColor(1, 0.85, 0.4)
  G.print("Rifle code", 40, 34)
  if not r then return end
  if self.code_for ~= r then
    self.code_for = r
    self.code, self.code_why = Share.encode(r)
  end
  G.setFont(Fonts.medium)
  G.setColor(0.9, 0.9, 0.86)
  G.print(r.name, 40, 70)
  if self.code then
    draw_code(self.code, 101, 130)
    G.setFont(Fonts.small)
    G.setColor(0.65, 0.7, 0.74)
    G.printf(#self.code .. " characters. There is no letter I, L, O or U: what looks like one is a 1 or a 0.", 40, 214, 560, "center")
    G.setColor(0.85, 0.87, 0.9)
    G.printf("On the other handheld: Rifle Workshop, then Enter a code. They get the same bullet, load, barrel and parts, so the same nodes to find. Bench results and barrel wear stay with you.", 60, 262, 520)
    G.printf("Their career still counts: parts must be unlocked and paid for before they can save it.", 60, 318, 520)
  else
    G.setColor(1, 0.65, 0.5)
    G.printf(self.code_why, 60, 150, 520)
  end
  G.setFont(Fonts.small)
  G.setColor(0.65, 0.7, 0.74)
  G.print(I.prompt("{b} back"), 40, 432)
end

function M:draw_entry()
  local text = self.app.code_draft or ""
  panel(20, 20, 600, 440)
  G.setFont(Fonts.big)
  G.setColor(1, 0.85, 0.4)
  G.print("Enter a rifle code", 40, 30)
  draw_code(text, 101, 62, #text < Share.MAX)
  local key = self.key or 0
  for i = 0, #Share.ALPHA - 1 do
    local x, y = 144 + (i % ENTRY_COLS) * 44, 142 + math.floor(i / ENTRY_COLS) * 34
    local on = (i == key)
    G.setColor(1, 0.8, 0.3, on and 0.35 or 0.07)
    G.rectangle("fill", x + 2, y + 2, 40, 30, 4, 4)
    G.setFont(Fonts.big)
    G.setColor(on and 1 or 0.85, on and 0.9 or 0.87, on and 0.45 or 0.9)
    G.printf(Share.ALPHA:sub(i + 1, i + 1), x, y + 6, 44, "center")
  end
  local read = self:entry_read()
  G.setFont(Fonts.medium)
  if read then
    G.setColor(0.6, 1, 0.65)
    G.print(read.name, 60, 290)
    G.setFont(Fonts.small)
    G.setColor(0.85, 0.87, 0.9)
    for i, line in ipairs(read.lines) do G.print(line, 60, 294 + i * 18) end
    if read.note then
      if read.bad then G.setColor(1, 0.65, 0.5) else G.setColor(1, 0.85, 0.5) end
      G.print(read.note, 60, 370)
    end
  else
    G.setFont(Fonts.small)
    G.setColor(0.65, 0.7, 0.74)
    G.printf("Type the code you were given. The rifle appears here once it is complete and correct.", 60, 296, 520)
  end
  if self.msg then
    G.setFont(Fonts.small)
    G.setColor(1, 0.55, 0.45)
    G.print(self.msg, 60, 400)
  end
  G.setFont(Fonts.small)
  G.setColor(0.65, 0.7, 0.74)
  G.print(I.prompt("{a} type    {x} delete    {y} clear    {start} build it    {b} back"), 40, 432)
end

---------------------------------------------------------------------------
-- Season
---------------------------------------------------------------------------

function M:update_season()
  local app = self.app
  local s = app.career.season
  local running = s and not Season.over(s)
  if I.pressed("a") then
    if not running then app:set_scene(M.new(app, "rifle", { mode = "season" }))
    elseif not Season.rifle(app, s) then app:set_scene(M.new(app, "rifle", { mode = "season", change = true }))
    else app:start_season_event() end
  elseif I.pressed("x") and running then
    if self.drop_confirm then
      app.career.season, self.drop_confirm = nil, nil
      app:save()
      A.play("beep", 0.3)
    else
      self.drop_confirm = true
      A.play("click", 0.4)
    end
  elseif I.pressed("b") then app:go_title()
  elseif I.pressed("up") or I.pressed("down") then self.drop_confirm = nil end
end

-- The table and the last event's order only change when a result does, so
-- they are worked out once and kept.
function M:season_tables(s)
  local c = self.season_cache
  if c and c.s == s and c.n == #s.results then return c end
  c = { s = s, n = #s.results, standings = Season.standings(s), place = Season.place(s), places = {}, last = {} }
  for k, res in ipairs(s.results) do c.places[k] = Season.places(res)[0] end
  local res = s.results[#s.results]
  if res then
    c.last[1] = { name = "You", v = res.you, you = true, i = 0 }
    for i, rv in ipairs(Season.RIVALS) do c.last[i + 1] = { name = rv.name, v = res.r[i], i = i } end
    table.sort(c.last, function(a, b) if a.v ~= b.v then return a.v > b.v end return a.i < b.i end)
    local unit = Season.EVENTS[#s.results].prs and "hit" or "pt"
    for _, row in ipairs(c.last) do row.text = row.v .. " " .. unit .. (row.v == 1 and "" or "s") end
  end
  c.rival, c.progress = Season.rival_story(s, c.standings)
  self.season_cache = c
  return c
end

function M:draw_season()
  local app = self.app
  local s = app.career.season
  panel(20, 20, 300, 440)
  panel(334, 20, 286, 440)
  G.setFont(Fonts.big)
  G.setColor(1, 0.85, 0.4)
  G.print(s and ("Season " .. s.n) or "Season", 36, 30)
  G.setFont(Fonts.small)
  G.setColor(0.65, 0.7, 0.74)
  local titles = app.career.titles or 0
  if titles > 0 then G.printf(titles == 1 and "1 title" or (titles .. " titles"), 170, 38, 134, "right") end
  local next_k = s and Season.next_event(s)
  local rifle = s and Season.rifle(app, s)
  local cache = s and self:season_tables(s)
  if s then
    G.print(rifle and rifle.name or "Rifle gone: pick another", 36, 58)
  else
    G.print("Six events against five rivals.", 36, 58)
  end
  for k, ev in ipairs(Season.EVENTS) do
    local y = 82 + (k - 1) * 40
    if k == next_k then
      G.setColor(1, 0.8, 0.3, 0.18)
      G.rectangle("fill", 30, y - 3, 280, 36, 4, 4)
    end
    G.setFont(Fonts.medium)
    if k == next_k then G.setColor(1, 0.88, 0.45) else G.setColor(0.85, 0.85, 0.82) end
    G.print(k .. ".  " .. ev.name, 36, y)
    G.setFont(Fonts.small)
    G.setColor(0.6, 0.66, 0.7)
    G.print(D.venue_by_id(ev.venue).name .. "  -  " .. Season.format(ev), 58, y + 18)
    local p = cache and cache.places[k]
    if p then
      G.setFont(Fonts.medium)
      if p == 1 then G.setColor(0.6, 1, 0.65) else G.setColor(0.9, 0.9, 0.86) end
      G.printf(Season.ordinal(p), 240, y, 64, "right")
    end
  end
  G.setFont(Fonts.small)
  if not s then
    G.setColor(0.85, 0.87, 0.9)
    G.printf("Pick one rifle for the whole season. The rivals get your rifle, targets, weather, wobble and plate help.", 36, 332, 268)
    G.printf(string.format("Places score %s. Every venue is open to season entrants.", table.concat(Season.POINTS, ", ")), 36, 380, 268)
  elseif next_k then
    local ev = Season.EVENTS[next_k]
    G.setColor(1, 0.85, 0.5)
    G.print("NEXT: event " .. next_k .. " of " .. #Season.EVENTS, 36, 332)
    G.setColor(0.85, 0.87, 0.9)
    G.printf(ev.prs and "The PRS course: three stages off the props, one point a hit." or ev.info, 36, 350, 268)
  else
    local rows, p = cache.standings, cache.place
    G.setFont(Fonts.medium)
    if p == 1 then
      G.setColor(0.6, 1, 0.65)
      G.printf("You are the champion.", 36, 336, 268)
    else
      G.setColor(1, 0.9, 0.5)
      G.printf(string.format("%s takes the season. You finished %s.", rows[1].name, Season.ordinal(p)), 36, 336, 268)
    end
  end
  G.setFont(Fonts.small)
  G.setColor(0.65, 0.7, 0.74)
  local keys
  if not s then keys = I.prompt("{a} pick a rifle   {b} back")
  elseif not next_k then keys = I.prompt("{a} new season   {b} back")
  elseif not rifle then keys = I.prompt("{a} pick a rifle   {x} abandon   {b} back")
  else keys = I.prompt("{a} shoot it   {x} abandon   {b} back") end
  if self.drop_confirm then
    G.setColor(1, 0.6, 0.5)
    keys = I.prompt("{x} again to abandon this season")
  end
  G.print(keys, 36, 432)

  G.setFont(Fonts.big)
  G.setColor(1, 0.85, 0.4)
  G.print(s and (next_k and "Standings" or "Final standings") or "The rivals", 350, 30)
  if s then
    G.setFont(Fonts.small)
    G.setColor(0.6, 0.66, 0.7)
    G.print("PTS", 528, 66); G.print("WINS", 570, 66)
    for p, row in ipairs(cache.standings) do
      local y = 84 + (p - 1) * 26
      if row.you then
        G.setColor(1, 0.8, 0.3, 0.18)
        G.rectangle("fill", 344, y - 3, 266, 22, 4, 4)
      end
      G.setFont(Fonts.medium)
      if row.you then G.setColor(1, 0.88, 0.45) else G.setColor(0.9, 0.9, 0.86) end
      G.print(p .. ".  " .. row.name, 350, y)
      G.print(tostring(row.pts), 530, y)
      G.print(tostring(row.wins), 578, y)
    end
    if cache.rival then
      G.setFont(Fonts.small)
      G.setColor(1, 0.85, 0.5)
      G.printf(cache.rival, 350, 234, 256)
      if cache.progress then G.printf(cache.progress, 350, 404, 256) end
    end
    -- The last event, score by score.
    local k = #s.results
    if k > 0 then
      G.setFont(Fonts.small)
      G.setColor(1, 0.85, 0.5)
      G.print("LAST: " .. Season.EVENTS[k].name, 350, 256)
      for n, row in ipairs(cache.last) do
        local y = 256 + n * 20
        if row.you then G.setColor(1, 0.88, 0.45) else G.setColor(0.85, 0.87, 0.9) end
        G.print(row.name, 350, y)
        G.printf(row.text, 480, y, 124, "right")
      end
    else
      G.setFont(Fonts.small)
      G.setColor(0.75, 0.78, 0.8)
      G.printf("No events shot yet. A season is kept when you leave: come back to it any time.", 350, 256, 256)
    end
  else
    for i, rv in ipairs(Season.RIVALS) do
      local y = 70 + (i - 1) * 74
      G.setFont(Fonts.medium)
      G.setColor(0.95, 0.95, 0.9)
      G.print(rv.name, 350, y)
      G.setFont(Fonts.small)
      G.setColor(0.7, 0.74, 0.78)
      G.printf(rv.note, 350, y + 22, 256)
    end
  end
end

-- Keep menus independent of the live terrain renderer and venue textures.
local function title_banner()
  G.setColor(0.93, 0.69, 0.4)
  G.rectangle("fill", 0, 0, 640, 92)
  G.setColor(1, 0.91, 0.63)
  G.circle("fill", 490, 49, 26)
  G.setColor(0.73, 0.46, 0.25)
  G.polygon("fill", 285, 92, 421, 43, 560, 92)
  G.polygon("fill", 430, 92, 599, 32, 640, 45, 640, 92)
  G.setColor(0.38, 0.32, 0.2)
  G.polygon("fill", 305, 92, 390, 64, 566, 92)
  G.polygon("fill", 420, 92, 610, 60, 640, 68, 640, 92)
  G.setColor(0.08, 0.15, 0.14)
  G.polygon("fill", 330, 92, 579, 75, 640, 73, 640, 92)
  G.setFont(Fonts.huge)
  G.print("OPEN RANGE", 19, 14)
  G.setFont(Fonts.medium)
  G.print("Powered by OpenBallistics", 22, 68)
end

local function title_status(app, item)
  if item == "Season" then
    local s = app.career.season
    local k = s and Season.next_event(s)
    if k then return k .. " / " .. #Season.EVENTS .. "    " .. Season.EVENTS[k].name end
    return "Start a new season"
  elseif item == "Daily" then
    local d = app.career.daily
    local score = type(d.best) == "table" and d.best[app:daily_key()]
    return type(score) == "number" and ("Today's best    " .. score .. " pts") or "Six rounds today"
  elseif item == "Logbook" then
    return #app.logbook == 1 and "1 entry" or (#app.logbook .. " entries")
  elseif item == "Rifle Workshop" then
    return #app.custom .. " / " .. M.MAX_CUSTOM .. " builds saved"
  end
end

function M:draw_title()
  local app, item = self.app, TITLE_ITEMS[self.sel]
  if app.career_msg then
    -- Reserve the full header for long unlock lists, even with diagnostics on.
    G.setFont(Fonts.medium)
    G.setColor(1, 0.86, 0.45)
    G.print("CAREER UPDATE", 24, 17)
    G.setColor(0.62, 1, 0.75)
    G.printf(app.career_msg.text, 24, 39, 592, "left")
  else
    title_banner()
  end
  panel(16, 102, 213, 308)
  G.setFont(Fonts.menu)
  for i, name in ipairs(TITLE_ITEMS) do
    local y = 109 + (i - 1) * 24 + (i > 7 and 5 or 0) + (i > 10 and 5 or 0)
    if i == 8 or i == 11 then
      G.setColor(0.22, 0.28, 0.28)
      G.rectangle("fill", 30, y - 6, 182, 1)
    end
    if i == self.sel then
      G.setColor(1, 0.82, 0.38)
      G.rectangle("fill", 23, y - 2, 199, 23, 3, 3)
      G.setColor(0.07, 0.12, 0.12)
    else
      G.setColor(0.89, 0.9, 0.86)
    end
    G.print(name, 34, y)
  end

  panel(241, 102, 383, 150)
  G.setFont(Fonts.title)
  G.setColor(1, 0.86, 0.45)
  G.print(item, 258, 112)
  G.setFont(Fonts.menu)
  G.setColor(0.93, 0.93, 0.88)
  G.printf(TITLE_HELP[item], 259, 152, 347, "left")
  local status = title_status(app, item)
  if status then
    G.setColor(0.62, 0.9, 0.78)
    G.print(status, 259, 220)
  end

  panel(241, 262, 383, 148)
  local pts = app:points()
  local next_venue
  for _, v in ipairs(D.venues) do
    if not app:unlocked(v) and (not next_venue or v.unlock < next_venue.unlock) then next_venue = v end
  end
  G.setFont(Fonts.medium)
  G.setColor(0.68, 0.78, 0.77)
  G.print("CAREER", 259, 275)
  G.setFont(Fonts.big)
  G.setColor(1, 0.86, 0.45)
  G.print(D.rank_for(pts), 258, 296)
  G.setFont(Fonts.menu)
  G.setColor(0.93, 0.93, 0.88)
  G.print(pts .. (pts == 1 and " point" or " points"), 259, 330)
  G.printf(app.settings.career_locks and Shop.money(Shop.cash(app)) or "Locks off", 440, 330, 165, "right")
  G.setColor(0.62, 0.9, 0.78)
  if next_venue then
    local needed = next_venue.unlock - pts
    G.print(next_venue.name .. " in " .. needed .. (needed == 1 and " pt" or " pts"), 259, 368)
    G.setColor(0.22, 0.28, 0.28)
    G.rectangle("fill", 259, 358, 346, 4)
    G.setColor(0.62, 0.9, 0.78)
    if pts > 0 then G.rectangle("fill", 259, 358, math.floor(346 * pts / next_venue.unlock), 4) end
  else
    G.print("All venues open", 259, 368)
  end

  if app.storage_notice then
    G.setFont(Fonts.medium)
    if app.storage_error then G.setColor(1, 0.65, 0.52) else G.setColor(1, 0.86, 0.45) end
    G.printf(app.storage_notice, 16, 418, 608, "center")
  end
  G.setFont(Fonts.medium)
  G.setColor(0.84, 0.88, 0.86)
  local hint = item == "Range Day" and "{a} Quick start    {x} Customize    {move} Move" or "{a} Select    {move} Move"
  G.printf(I.prompt(hint), 18, 449, 510, "left")
  G.printf("v" .. Version.number, 532, 449, 90, "right")
end

local function log_totals(app)
  local lb = app.logbook
  local hits = 0
  local bands = { { "under 600 yd", 0, 600 }, { "600-1,000 yd", 600, 1000 }, { "1,000-1,500 yd", 1000, 1500 }, { "over 1,500 yd", 1500, 1e9 } }
  for _, b in ipairs(bands) do b.n, b.h = 0, 0 end
  local per = {}
  local ce, cs, cn = 0, 0, 0
  for _, e in ipairs(lb) do
    if e.hit then hits = hits + 1 end
    for _, b in ipairs(bands) do
      if e.rng and e.rng >= b[2] and e.rng < b[3] then b.n = b.n + 1; if e.hit then b.h = b.h + 1 end end
    end
    local p = per[e.rifle] or { n = 0, h = 0 }
    p.n = p.n + 1; if e.hit then p.h = p.h + 1 end
    per[e.rifle] = p
    if e.call and e.eff and math.abs(e.eff) > 0.5 then
      ce = ce + math.abs(e.call - e.eff)
      cs = cs + (e.call - e.eff) * (e.eff >= 0 and 1 or -1)
      cn = cn + 1
    end
  end
  return { bands = bands, per = per, hits = hits, calls = cn, err = ce, bias = cs, rifles = app:all_rifles() }
end

function M:draw()
  G.setColor(0.08, 0.15, 0.14)
  G.rectangle("fill", 0, 0, 640, 480)
  local s = self.app.settings
  if self.screen == "title" then
    self:draw_title()
  elseif self.screen == "season" then
    self:draw_season()
  elseif self.screen == "share" then
    self:draw_share()
  elseif self.screen == "entry" then
    self:draw_entry()
  elseif self.screen == "rifle" then
    panel(20, 20, 220, 440)
    G.setFont(Fonts.big)
    G.setColor(1, 0.85, 0.4)
    G.print("Rifle", 36, 30)
    local names, locks = {}, {}
    local list = self.app:all_rifles()
    for i, r in ipairs(list) do names[i] = r.name; locks[i] = not self.app:unlocked(r) end
    item_list(names, self.sel, 40, 76, 30, 190, locks)
    local r = list[self.sel]
    panel(256, 20, 364, 440)
    G.setFont(Fonts.title)
    G.setColor(1, 0.9, 0.6)
    G.print(r.name, 272, 32)
    G.setFont(Fonts.medium)
    G.setColor(0.9, 0.9, 0.86)
    G.print(r.bullet, 272, 70)
    local rows = {
      { "Ballistic coef.", string.format("%.3f %s", r.bc, r.drag) },
      { "Muzzle velocity", string.format(r.hand and "about %.0f fps  (%.0f m/s)" or "%.0f fps  (%.0f m/s)",
        D.book_mv(r), D.book_mv(r) * B.M_PER_FT) },
      { "Bullet", string.format("%d gr, %.3f in, %.2f in long", r.mass, r.dia, r.length) },
      { "Twist", string.format("1 in %g in (%s)", r.twist, (r.twist_dir or 1) > 0 and "right" or "left") },
      { "Zero", string.format("%d yd", r.zero) },
      { "Sight height", string.format("%.2f in", r.sight) },
      { "Recoil", string.rep("|", math.floor(r.recoil + 0.5)) },
    }
    for i, row in ipairs(rows) do
      G.setColor(0.6, 0.66, 0.7)
      G.setFont(Fonts.small)
      G.print(row[1], 272, 108 + i * 28)
      G.setFont(Fonts.medium)
      G.setColor(0.95, 0.95, 0.9)
      G.print(row[2], 400, 106 + i * 28)
    end
    G.setColor(1, 0.85, 0.5)
    G.printf(r.blurb, 272, 370, 330)
    G.setFont(Fonts.small)
    if not self.app:unlocked(r) then
      G.setColor(1, 0.55, 0.45)
      G.printf(lock_note(self.app, r), 272, 398, 330)
    elseif self.opts.mode == "season" and not Season.fits(r) then
      G.setColor(1, 0.55, 0.45)
      G.printf(string.format("Too slow for the season, which needs %d fps or more.", Season.MIN_FPS), 272, 398, 330)
    end
    G.setColor(0.6, 0.66, 0.7)
    G.print(self.opts.mode == "season" and I.prompt("{a} choose season rifle   {b} back") or I.prompt("{a} choose   {b} back"), 272, 432)
  elseif self.screen == "venue" then
    panel(20, 20, 220, 440)
    G.setFont(Fonts.big)
    G.setColor(1, 0.85, 0.4)
    G.print(({ match = "Match venue", drill = "Drill venue", field = "Field venue" })[self.opts.mode] or "Venue", 36, 30)
    local names, locks = {}, {}
    for i, v in ipairs(D.venues) do names[i] = v.name; locks[i] = not self.app:unlocked(v) end
    item_list(names, self.sel, 40, 76, 30, 190, locks)
    local v = D.venues[self.sel]
    panel(256, 20, 364, 440)
    G.setFont(Fonts.title)
    G.setColor(1, 0.9, 0.6)
    G.print(v.name, 272, 32)
    G.setFont(Fonts.medium)
    G.setColor(0.9, 0.9, 0.86)
    G.print(v.region, 272, 70)
    local far = v.targets[#v.targets].d
    local dists = {}
    for _, t in ipairs(v.targets) do
      dists[#dists + 1] = U.metric() and string.format("%.0f", t.d * B.M_PER_YD) or tostring(t.d)
    end
    local rows = {
      { "Altitude", U.metric() and string.format("%d m", v.altitude) or string.format("%d ft", math.floor(v.altitude / B.M_PER_FT + 0.5)) },
      { "Latitude", string.format("%.1f°", v.latitude) },
      { "Facing", string.format("%03d°", v.azimuth) },
      { "Temperature", U.temp(v.temp[1] + 273.15) .. " to " .. U.temp(v.temp[2] + 273.15) },
      { "Wind", string.format("%d-%d mph, %s", v.wind.speed[1], v.wind.speed[2],
        v.wind.switch > 0.5 and "switchy" or (v.wind.gust > 0.3 and "gusty" or "steady")) },
      { "Plates", #v.targets .. ", out to " .. U.dist(far * B.M_PER_YD) },
    }
    for i, row in ipairs(rows) do
      G.setColor(0.6, 0.66, 0.7)
      G.setFont(Fonts.small)
      G.print(row[1], 272, 100 + i * 28)
      G.setFont(Fonts.medium)
      G.setColor(0.95, 0.95, 0.9)
      G.print(row[2], 380, 98 + i * 28)
    end
    G.setFont(Fonts.small)
    G.setColor(0.75, 0.78, 0.8)
    G.printf("Plates (" .. U.dist_unit() .. "): " .. table.concat(dists, ", "), 272, 300, 330)
    if self.opts.mode == "match" and self.opts.prs then
      local names2 = {}
      for _, x in ipairs(Prs.course) do names2[#names2 + 1] = x.name end
      G.setColor(1, 0.85, 0.5)
      G.printf("PRS, off awkward props: " .. table.concat(names2, " / "), 272, 340, 330)
      local best = self.app:best_prs(v.id, s.rifle)
      G.setColor(0.75, 0.78, 0.8)
      G.print("Best hits (" .. self.app:rifle_by_id(s.rifle).name .. "): " .. (best and (best .. " of " .. Prs.rounds()) or "--"), 272, 380)
    elseif self.opts.mode == "match" then
      local st = D.matches[v.id]
      local names2 = {}
      for _, x in ipairs(st) do names2[#names2 + 1] = x.name end
      G.setColor(1, 0.85, 0.5)
      G.printf("Stages: " .. table.concat(names2, " / "), 272, 340, 330)
      local best = self.app:best_score(v.id, s.rifle)
      G.setColor(0.75, 0.78, 0.8)
      G.print("Best score (" .. self.app:rifle_by_id(s.rifle).name .. "): " .. (best or "--"), 272, 380)
    end
    if not self.app:unlocked(v) then
      G.setFont(Fonts.small)
      G.setColor(1, 0.55, 0.45)
      G.printf(lock_note(self.app, v), 272, 398, 330)
    end
    G.setFont(Fonts.small)
    G.setColor(0.6, 0.66, 0.7)
    G.print(self.opts.mode == "match" and (I.prompt("{a} start   {b} back   Left/right: ") .. (self.opts.prs and "rifle match" or "PRS course"))
      or I.prompt("{a} start   {b} back"), 272, 432)
  elseif self.screen == "workshop" then
    local custom = self.app.custom
    panel(20, 20, 300, 440)
    G.setFont(Fonts.big)
    G.setColor(1, 0.85, 0.4)
    G.print("Rifle Workshop", 36, 30)
    local names = {}
    for i, r in ipairs(custom) do names[i] = r.name end
    if #custom < M.MAX_CUSTOM then names[#names + 1] = "+ New rifle" end
    names[#names + 1] = "Build goals"
    names[#names + 1] = "Enter a code"
    item_list(names, self.sel, 40, 76, 30, 270)
    G.setFont(Fonts.small)
    G.setColor(0.62, 0.9, 0.62)
    G.print(self.app.settings.career_locks and ("Money " .. Shop.money(Shop.cash(self.app)) .. "  (buys parts)")
      or "Career locks off: parts are free", 36, 56)
    panel(334, 20, 286, 440)
    local r = custom[self.sel]
    if r then
      G.setFont(Fonts.big)
      G.setColor(1, 0.9, 0.6)
      G.printf(r.name, 350, 32, 256)
      G.setFont(Fonts.small)
      local rows = {
        { "Bullet", r.bullet }, { "Ballistic coef.", string.format("%.3f %s", r.bc, r.drag) },
        r.hand and { "Load", (Load.case(r.hand.case).rimfire and "factory"
          or Load.grains_text(Load.case(r.hand.case), r.mass, r.hand.charge)) .. string.format(", about %.0f fps", D.book_mv(r)) }
          or { "Muzzle velocity", string.format("%.0f fps", r.mv) },
        { "Twist", string.format("1 in %g in (%s)", r.twist, (r.twist_dir or 1) > 0 and "right" or "left") },
      }
      local rowh = 22
      if r.parts then
        local P = r.parts
        for _, kind in ipairs({ "barrel", "action", "stock", "trigger", "muzzle", "optic" }) do
          rows[#rows + 1] = { ({ barrel = "Barrel", action = "Action", stock = "Stock", trigger = "Trigger", muzzle = "Muzzle", optic = "Optic" })[kind],
            D.part(kind, P[kind]).name }
        end
        rows[#rows + 1] = { "Reticle", D.reticle_by_id(r.reticle).name }
        rows[#rows + 1] = { "Scope height", string.format("%.2f in", r.sight) }
        rows[#rows + 1] = { "Accuracy", string.format("%.2f MOA", r.precision) }
        rows[#rows + 1] = { "Weight", string.format("%.1f lb   $%d", r.weight, r.cost) }
        rowh = 16
      else
        rows[#rows + 1] = { "Scope", string.format("%g-%gx, %s", r.mag_min, r.mag_max, D.reticle_by_id(r.reticle).name) }
        rows[#rows + 1] = { "Scope height", string.format("%.2f in", r.sight) }
        rows[#rows + 1] = { "Zero", U.dist(r.zero * B.M_PER_YD) }
        rows[#rows + 1] = { "Accuracy", string.format("%.2f MOA", r.precision) }
      end
      for i, row in ipairs(rows) do
        G.setColor(0.6, 0.66, 0.7)
        G.print(row[1], 350, 80 + i * rowh)
        G.setColor(0.95, 0.95, 0.9)
        G.printf(row[2], 440, 80 + i * rowh, 176, "left")
      end
      local life = D.barrel_life(r)
      local pct = math.min(1.5, D.wear(r))
      local used = D.wear(r) * life
      G.setColor(0.6, 0.66, 0.7)
      G.print("Barrel wear", 350, 326)
      G.setColor(0.2, 0.22, 0.25)
      G.rectangle("fill", 450, 329, 150, 7)
      G.setColor(pct < 0.6 and 0.55 or (pct < 1 and 1 or 1), pct < 0.6 and 0.9 or (pct < 1 and 0.75 or 0.4), pct < 0.6 and 0.55 or 0.3)
      G.rectangle("fill", 450, 329, 150 * math.min(1, pct), 7)
      G.setColor(0.8, 0.82, 0.85)
      G.printf(string.format("%.0f of about %.0f rounds%s", used, life, pct >= 1 and "  (worn out)" or ""), 350, 342, 256, "left")
      G.setColor(1, 0.85, 0.5)
      if not r.parts then G.printf(r.blurb, 350, 358, 256) end
      local best = r.hand and Load.best_test(r.hand)
      if best then
        G.setColor(0.6, 1, 0.65)
        G.printf(string.format("Best group %.2f MOA, SD %.0f (%s)", best.moa, best.sd,
          Load.grains_text(Load.case(best.case), r.mass, best.charge)), 350, 358, 256)
      end
      if self.rebarreled == self.sel then
        G.setColor(0.6, 1, 0.65)
        G.printf("Re-barreled. Fresh barrel.", 350, 392, 256)
      end
      if self.del_confirm == self.sel then
        G.setColor(1, 0.55, 0.45)
        G.printf(I.prompt("Press {x} again to delete this rifle."), 350, 392, 256)
      end
    elseif self.sel == #custom + (#custom < M.MAX_CUSTOM and 1 or 0) + 1 then
      G.setFont(Fonts.medium)
      G.setColor(0.9, 0.9, 0.86)
      G.printf("Build goals", 350, 40, 256)
      G.setFont(Fonts.small)
      G.setColor(0.75, 0.78, 0.8)
      G.printf("Design a rifle that meets a brief. A rifle that passes earns a badge and career points when you save it.", 350, 70, 256)
      local done = 0
      for _, g in ipairs(D.build_goals) do if self.app.career.badges["wb_" .. g.id] then done = done + 1 end end
      G.setColor(1, 0.85, 0.5)
      G.print(string.format("%d of %d completed", done, #D.build_goals), 350, 130)
    elseif self.sel == self:count() then
      G.setFont(Fonts.medium)
      G.setColor(0.9, 0.9, 0.86)
      G.printf("Enter a code", 350, 40, 256)
      G.setFont(Fonts.small)
      G.setColor(0.75, 0.78, 0.8)
      G.printf(I.prompt("Build a rifle someone else made, from its code. To get the code of one of yours, pick it here and press {select}."), 350, 70, 256)
    else
      G.setFont(Fonts.medium)
      G.setColor(0.9, 0.9, 0.86)
      G.printf("Build your own rifle: bullet, twist, muzzle velocity, scope and more.", 350, 40, 256)
      G.setFont(Fonts.small)
      G.setColor(0.75, 0.78, 0.8)
      G.printf("Pick it in Range Day, Match or Wind Drill like any other rifle. Left-hand twist pushes spin drift left. A twist that is too slow for the bullet gives wide groups. Hot loads wear a barrel out faster. A worn barrel loses velocity and accuracy.", 350, 120, 256)
    end
    if self.note then
      G.setFont(Fonts.small)
      G.setColor(0.6, 1, 0.65)
      G.printf(self.note, 350, 408, 256)
    end
    G.setFont(Fonts.small)
    G.setColor(0.6, 0.66, 0.7)
    G.print(I.prompt("{a} edit / new   {x} delete   {y} re-barrel"), 350, 424)
    G.print(I.prompt("{start} bench   {select} code   {b} back"), 350, 440)
  elseif self.screen == "goals" then
    panel(20, 20, 300, 440)
    G.setFont(Fonts.big)
    G.setColor(1, 0.85, 0.4)
    G.print("Build goals", 36, 30)
    local names = {}
    for i, g in ipairs(D.build_goals) do
      names[i] = (self.app.career.badges["wb_" .. g.id] and "* " or "") .. g.name
    end
    item_list(names, self.sel, 40, 76, 30, 270)
    panel(334, 20, 286, 440)
    local g = D.build_goals[self.sel]
    G.setFont(Fonts.big)
    G.setColor(1, 0.9, 0.6)
    G.printf(g.name, 350, 32, 256)
    G.setFont(Fonts.small)
    G.setColor(0.85, 0.87, 0.9)
    G.printf(g.info, 350, 66, 256)
    G.setColor(0.6, 0.66, 0.7)
    G.print("Requirements", 350, 130)
    for i, c in ipairs(g.conds) do
      G.setColor(0.92, 0.92, 0.88)
      G.print(string.format("%s %s", c.label, c.op .. " " .. (c.m == "left" and "yes" or tostring(c.v))), 350, 130 + i * 18)
    end
    G.setColor(1, 0.85, 0.5)
    G.print(string.format("Reward: badge and %d career points", g.reward), 350, 240)
    G.setColor(0.6, 0.66, 0.7)
    G.printf("Starts from the " .. D.rifle_by_id(g.start).name .. ". Save the rifle when it passes.", 350, 262, 256)
    if self.app.career.badges["wb_" .. g.id] then
      G.setColor(0.6, 1, 0.65)
      G.print("Completed", 350, 290)
    end
    if self.full then
      G.setColor(1, 0.55, 0.45)
      G.printf("The workshop is full (six rifles). Delete one first.", 350, 320, 256)
    end
    G.setColor(0.6, 0.66, 0.7)
    G.print(I.prompt("{a} start   {b} back"), 350, 436)
  elseif self.screen == "versus" then
    local vs = self.vs or { stage = "menu", sel = 1, digits = { 0, 0, 0, 0 }, pos = 1, rifle = 2, venue = 1, mode = 1, swap = false }
    panel(100, 30, 440, 420)
    G.setFont(Fonts.big)
    G.setColor(1, 0.85, 0.4)
    G.print("Wi-Fi Play", 120, 40)
    G.setFont(Fonts.small)
    G.printf("v" .. Version.number, 350, 50, 170, "right")
    local function line(text, y, r, g, b) G.setFont(Fonts.small); G.setColor(r or 0.8, g or 0.82, b or 0.85); G.printf(text, 120, y, 400) end
    if vs.stage == "menu" then
      item_list({ "Host a game", "Join a game", "Back" }, vs.sel, 128, 96, 30, 220)
      line("Two handhelds on the same Wi-Fi network. One hosts and shows a four-digit code; the other types the code to join. The host picks the rifle, venue and mode.", 210)
      for i, m in ipairs(M.VS_MODES) do
        G.setFont(Fonts.medium)
        G.setColor(1, 0.9, 0.6)
        G.print(m.name, 120, 262 + (i - 1) * 56)
        G.setFont(Fonts.small)
        G.setColor(0.75, 0.78, 0.8)
        G.printf(I.prompt(m.info), 120, 282 + (i - 1) * 56, 400)
      end
      if vs.error then line(vs.error, 430, 1, 0.55, 0.45) end
    elseif vs.stage == "host" then
      local sess = vs.sess
      G.setFont(Fonts.medium)
      G.setColor(0.7, 0.72, 0.75)
      G.print("Your code", 120, 90)
      G.setFont(Fonts.title)
      G.setColor(1, 0.9, 0.5)
      G.print(vs.code, 240, 82)
      G.setFont(Fonts.medium)
      local linked = sess.state == "linked" or sess.state == "starting" or sess.state == "playing"
      if sess.state == "lost" then G.setColor(1, 0.55, 0.45); G.print("Lost contact.", 120, 130)
      elseif sess.state == "starting" then G.setColor(1, 0.9, 0.5); G.print("Starting...", 120, 130)
      elseif linked then G.setColor(0.6, 1, 0.65); G.print((sess.peer_name or "Guest") .. I.prompt(" is connected. Press {a} to start."), 120, 130)
      else G.setColor(0.8, 0.82, 0.85); G.print("Waiting for the other handheld...", 120, 130) end
      local mode = M.VS_MODES[vs.mode]
      local rifles = self:vs_rifles()
      local rows = {
        { "Mode", mode.name, I.prompt("{x}") }, { "Rifle", rifles[vs.rifle].name, "Left / right" },
        { "Venue", D.venues[vs.venue].name, "Up / down" },
      }
      if mode.id == "spotter" then rows[#rows + 1] = { "You", vs.swap and "spot" or "shoot", I.prompt("{y}") } end
      for i, r in ipairs(rows) do
        G.setFont(Fonts.small)
        G.setColor(0.6, 0.66, 0.7)
        G.print(r[1], 120, 176 + (i - 1) * 26)
        G.setFont(Fonts.medium)
        G.setColor(0.95, 0.95, 0.9)
        G.print(r[2], 210, 172 + (i - 1) * 26)
        G.setFont(Fonts.tiny)
        G.setColor(0.5, 0.55, 0.6)
        G.print(r[3], 440, 180 + (i - 1) * 26)
      end
      G.setFont(Fonts.small)
      G.setColor(0.8, 0.82, 0.85)
      G.printf(I.prompt(mode.info), 120, 300, 400)
      if sess.refused and not linked then
        line(string.format("Turned a handheld away: it has %s and you have version %s. Install the same version on both.",
          Net.version_text(sess.refused.version), sess.version), 364, 1, 0.55, 0.45)
      end
      G.setColor(0.6, 0.66, 0.7)
      G.print(I.prompt("{a} start   {b} cancel"), 120, 420)
    elseif vs.stage == "join_code" then
      line("Type the four-digit code shown on the host's screen.", 96)
      G.setFont(Fonts.title)
      for i = 1, 4 do
        local x = 200 + (i - 1) * 56
        G.setColor(0.1, 0.12, 0.14)
        G.rectangle("fill", x, 150, 44, 60, 6, 6)
        G.setColor(i == vs.pos and 1 or 0.5, i == vs.pos and 0.85 or 0.55, i == vs.pos and 0.3 or 0.6)
        G.rectangle("line", x, 150, 44, 60, 6, 6)
        G.print(tostring(vs.digits[i]), x + 12, 156)
      end
      line(I.prompt("Up / down change a digit, left / right move.   {a} join   {b} back"), 240, 0.6, 0.66, 0.7)
      if vs.error then line(vs.error, 280, 1, 0.55, 0.45) end
    elseif vs.stage == "join_wait" then
      local sess = vs.sess
      G.setFont(Fonts.medium)
      if sess.state == "searching" then
        G.setColor(0.8, 0.82, 0.85)
        G.print("Looking for a host with code " .. sess.code .. "...", 120, 100)
        line("Both handhelds must be on the same Wi-Fi network (a phone hotspot works).", 140, 0.6, 0.66, 0.7)
      elseif sess.state == "lost" then
        G.setColor(1, 0.55, 0.45)
        G.print("Lost contact.", 120, 100)
      elseif sess.state == "refused" then
        G.setColor(1, 0.55, 0.45)
        G.print("Versions do not match.", 120, 100)
        line("The host has " .. Net.version_text(sess.refused.version) .. ".", 140)
        line("You have version " .. sess.version .. ".", 164)
        line("Install the same version of Open Range on both handhelds, then join again.", 204, 1, 0.9, 0.5)
      else
        G.setColor(0.6, 1, 0.65)
        G.print("Connected to " .. (sess.peer_name or "Host") .. ".", 120, 100)
        if sess.cfg then
          local mode
          for _, m in ipairs(M.VS_MODES) do if m.id == sess.cfg.mode then mode = m end end
          local r, v = D.rifle_by_id(sess.cfg.rifle), D.venue_by_id(sess.cfg.venue)
          G.setColor(0.95, 0.95, 0.9)
          G.print((mode and mode.name or "") .. "   " .. r.name .. "   " .. v.name, 120, 140)
          line(I.prompt(mode and mode.info or ""), 180)
          if sess.cfg.mode == "spotter" then
            line(sess:my_role() == "shooter" and "You will be the shooter." or "You will be the spotter.", 240, 1, 0.9, 0.5)
          end
        end
        line("Waiting for the host to start.", 300, 0.6, 0.66, 0.7)
      end
      line(I.prompt("{b} cancel"), 420, 0.6, 0.66, 0.7)
    end
  elseif self.screen == "challenges" then
    local app = self.app
    panel(20, 20, 300, 440)
    G.setFont(Fonts.big)
    G.setColor(1, 0.85, 0.4)
    G.print("Challenges", 36, 30)
    local names, locks = {}, {}
    for i, ch in ipairs(D.challenges) do
      names[i] = (app.career.badges["ch_" .. ch.id] and "* " or "") .. ch.name
      locks[i] = not (app:unlocked(D.rifle_by_id(ch.rifle)) and app:unlocked(D.venue_by_id(ch.venue)))
    end
    names[#names + 1] = "Records and badges"
    item_list(names, self.sel, 40, 70, 30, 270, locks)
    panel(334, 20, 286, 440)
    local ch = D.challenges[self.sel]
    if ch then
      G.setFont(Fonts.big)
      G.setColor(1, 0.9, 0.6)
      G.printf(ch.name, 350, 32, 256)
      G.setFont(Fonts.small)
      G.setColor(0.85, 0.87, 0.9)
      G.printf(ch.info, 350, 66, 256)
      local rows = {
        { "Venue", D.venue_by_id(ch.venue).name }, { "Rifle", D.rifle_by_id(ch.rifle).name },
        { "Rounds", tostring(#ch.seq) }, { "Time", ch.time .. " s" }, { "Goal", D.goal_text(ch.goal) },
        { "Reward", string.format("badge, %d points", ch.reward) },
      }
      for i, row in ipairs(rows) do
        G.setColor(0.6, 0.66, 0.7)
        G.print(row[1], 350, 112 + i * 22)
        G.setColor(0.95, 0.95, 0.9)
        G.print(row[2], 420, 112 + i * 22)
      end
      if app.career.badges["ch_" .. ch.id] then
        G.setColor(0.6, 1, 0.65)
        G.print("Completed", 350, 270)
      end
      if locks[self.sel] then
        G.setColor(1, 0.55, 0.45)
        G.printf("Locked: needs the " .. D.rifle_by_id(ch.rifle).name .. " and " .. D.venue_by_id(ch.venue).name ..
          " (career points).", 350, 296, 256)
      end
      G.setColor(0.6, 0.66, 0.7)
      G.print(I.prompt("{a} start   {b} back"), 350, 436)
    else
      G.setFont(Fonts.medium)
      G.setColor(0.9, 0.9, 0.86)
      G.printf("Records and badges", 350, 40, 256)
      G.setFont(Fonts.small)
      G.setColor(0.75, 0.78, 0.8)
      G.printf("Your longest hits, streaks, spotter and the badges you have earned.", 350, 70, 256)
      G.setColor(0.6, 0.66, 0.7)
      G.print(I.prompt("{a} open   {b} back"), 350, 436)
    end
  elseif self.screen == "records" then
    local app = self.app
    local rec, c = app.career.records, app.career
    panel(20, 20, 300, 440)
    G.setFont(Fonts.big)
    G.setColor(1, 0.85, 0.4)
    G.print("Records", 36, 30)
    G.setFont(Fonts.small)
    local y = 66
    local function line(a, b)
      G.setColor(0.6, 0.66, 0.7)
      G.print(a, 36, y)
      G.setColor(0.95, 0.95, 0.9)
      G.print(b, 168, y)
      y = y + 16
    end
    line("Longest hit", rec.longest_any and (rec.longest_any .. " yd") or "--")
    line("Best streak", tostring(rec.streak_best or 0))
    line("Total hits", tostring(c.counts.hits or 0))
    line("A-zone hits", tostring(c.counts.a_zone or 0))
    line("Gongs / poppers", string.format("%d / %d", c.counts.gongs or 0, c.counts.poppers or 0))
    line("Movers hit", tostring(c.counts.walkers or 0))
    line("Best wind call", rec.call_err and string.format("off by %.1f mph", rec.call_err) or "--")
    local lvl = Spotter.level(c.spotter_n)
    local nxt = Spotter.to_next(c.spotter_n)
    line("Spotter", Spotter.LEVEL_NAMES[lvl] .. (nxt and string.format(" (%d to go)", nxt) or ""))
    line("Daily streak", tostring(c.daily.streak or 0) .. " days")
    local key = app:daily_key()
    line("Today's daily", c.daily.best and c.daily.best[key] and (c.daily.best[key] .. " pts") or "not played")
    y = y + 8
    G.setColor(0.6, 0.66, 0.7)
    G.print("LONGEST BY RIFLE", 36, y); y = y + 16
    G.setColor(0.95, 0.95, 0.9)
    for _, r in ipairs(app:all_rifles()) do
      local v = rec.longest and rec.longest[r.id]
      if v then G.print(string.format("%-18s %d yd", r.name, v), 36, y); y = y + 15 end
    end
    panel(334, 20, 286, 440)
    G.setFont(Fonts.big)
    G.setColor(1, 0.85, 0.4)
    G.print("Badges", 350, 30)
    local list = self:badge_list()
    local earned = 0
    for _, b in ipairs(list) do if c.badges[b.id] then earned = earned + 1 end end
    G.setFont(Fonts.small)
    G.setColor(0.6, 0.66, 0.7)
    G.print(string.format("%d of %d", earned, #list), 540, 36)
    local rows = 15
    local top = math.max(0, math.min(self.sel - 8, #list - rows))
    for k = 1, rows do
      local b = list[top + k]
      if not b then break end
      local yy = 62 + (k - 1) * 17
      local on = (top + k == self.sel)
      if on then
        G.setColor(1, 0.8, 0.3, 0.18)
        G.rectangle("fill", 344, yy - 2, 266, 16, 3, 3)
      end
      local got = c.badges[b.id]
      G.setColor(got and 0.6 or 0.5, got and 1 or 0.52, got and 0.65 or 0.55)
      G.print((got and "[x] " or "[ ] ") .. b.name, 352, yy)
    end
    local b = list[self.sel]
    if b then
      G.setColor(0.85, 0.87, 0.9)
      G.printf(b.info .. string.format("  (%d points)", b.points or 0), 350, 330, 256)
    end
    G.setColor(0.6, 0.66, 0.7)
    G.print(I.prompt("Up/down badges   {b} back"), 350, 436)
  elseif self.screen == "builder" then
    local r, pv = self.edit, self.pv
    panel(14, 14, 318, 452)
    G.setFont(Fonts.medium)
    G.setColor(1, 0.85, 0.4)
    G.print(self.st.index and "Edit rifle" or "New rifle", 28, 20)
    local budget = self.app.settings.career_locks
    local owed = Shop.cart(self.app, r, self.st.had)
    if budget then
      G.setFont(Fonts.small)
      G.setColor(0.62, 0.9, 0.62)
      G.printf("Money " .. Shop.money(Shop.cash(self.app)), 130, 24, 186, "right")
    end
    local rowh = 18
    for i = 1, Builder.N + 3 do
      local y = 40 + (i - 1) * rowh
      local on = (i == self.sel)
      if on then
        G.setColor(1, 0.8, 0.3, 0.18)
        G.rectangle("fill", 22, y - 2, 302, rowh - 1, 4, 4)
      end
      G.setFont(Fonts.small)
      G.setColor(on and 1 or 0.78, on and 0.88 or 0.78, on and 0.45 or 0.76)
      local f = Builder.fields[i]
      if f then
        G.print(f.name, 30, y + 2)
        G.printf((on and "< " or "") .. f.label(r, self.st) .. (on and " >" or ""), 130, y + 2, 186, "right")
      else
        G.setFont(Fonts.small)
        G.print(i == Builder.N + 1 and "Save rifle" or (i == Builder.N + 2 and "Bench test (100 yd)" or "Cancel"), 30, y + 2)
        if i == Builder.N + 1 and owed > 0 then
          if owed > Shop.cash(self.app) then G.setColor(1, 0.55, 0.45) else G.setColor(0.62, 0.9, 0.62) end
          G.printf("buys " .. Shop.money(owed) .. " of parts", 130, y + 2, 186, "right")
        end
      end
    end
    -- Live readout.
    panel(344, 14, 282, 452)
    G.setFont(Fonts.medium)
    G.setColor(1, 0.85, 0.4)
    G.print("Standard air, 15 C", 358, 20)
    if pv then
      local sg = pv.sg
      local verdict, vc
      if sg >= 1.5 then verdict, vc = "Stable", { 0.6, 1, 0.65 }
      elseif sg >= 1.3 then verdict, vc = "Marginal", { 1, 0.85, 0.4 }
      elseif sg >= 1.0 then verdict, vc = "Under-stabilised: wider groups", { 1, 0.65, 0.35 }
      else verdict, vc = "Tumbling: poor groups, drag loss", { 1, 0.45, 0.4 } end
      G.setFont(Fonts.small)
      G.setColor(0.6, 0.66, 0.7)
      G.print("Stability (Miller)", 358, 46)
      G.setColor(vc[1], vc[2], vc[3])
      G.print(string.format("%.2f  %s", sg, verdict), 358, 60)
      -- Stability bar: 0 to 2.
      G.setColor(0.2, 0.22, 0.25)
      G.rectangle("fill", 358, 78, 250, 6)
      G.setColor(vc[1], vc[2], vc[3])
      G.rectangle("fill", 358, 78, 250 * math.min(1, sg / 2), 6)
      G.setColor(1, 1, 1, 0.5)
      G.rectangle("fill", 358 + 250 * 0.65 - 1, 76, 2, 10)
      G.setColor(0.6, 0.66, 0.7)
      G.print(string.format("Muzzle energy  %.0f ft-lb  (%.0f J)", pv.energy, pv.energy / 0.737562), 358, 96)
      G.print(string.format("Recoil  %.1f", pv.recoil), 358, 110)
      G.setColor(1, 0.7, 0.35)
      G.rectangle("fill", 438, 112, 170 * math.min(1, pv.recoil / 14), 8)
      G.setColor(0.6, 0.66, 0.7)
      G.print(string.format("Supersonic to  %s", pv.supersonic_to and (pv.full and "beyond " .. U.dist(pv.rows[#pv.rows].range)
        or U.dist(pv.supersonic_to)) or "-"), 358, 126)
      G.print(string.format("Barrel life  about %.0f rounds", pv.life), 358, 140)
      G.print(string.format(r.hand and "Muzzle velocity  about %.0f fps" or "Muzzle velocity  %.0f fps", pv.mv or r.mv), 358, 154)
      G.print(string.format("Accuracy  %.2f MOA    Weight  %.1f lb", pv.precision or r.precision, pv.weight or 0), 358, 168)
      local cost = string.format("%d", pv.cost or 0):reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", "")
      G.print(string.format("Cost  $%s    Turrets track %+.1f%%", cost, (r.track or 0) * 100), 358, 182)
      G.print(string.format("%-9s %8s %8s %6s", "range", "up " .. U.angle_name(), "drift", "tof"), 358, 202)
      local want = { 500, 1000, 1500 }
      local unit = U.metric() and 1 or B.M_PER_YD
      local y = 218
      G.setColor(0.92, 0.92, 0.88)
      for _, w in ipairs(want) do
        for _, row in ipairs(pv.rows) do
          if math.abs(row.range - w * unit) < 1 then
            G.print(string.format("%-9s %8s %8s %5.2fs", U.dist(row.range), U.ang(row.elev, 1), U.ang(math.abs(row.drift), 2) .. (row.drift <= 0 and "R" or "L"), row.tof), 358, y)
            y = y + 16
          end
        end
      end
      G.setColor(0.6, 0.66, 0.7)
      G.print("drift = which way spin drift pushes the bullet", 358, y + 2)
    else
      G.setFont(Fonts.small)
      G.setColor(1, 0.55, 0.45)
      G.printf("The solver cannot run these numbers. Try a lower speed or a higher BC.", 358, 50, 250)
    end
    local f = Builder.fields[self.sel]
    G.setFont(Fonts.small)
    local help_y = 290
    if self.goal then
      local conds, all = Builder.eval_goal(self.goal, pv)
      G.setColor(1, 0.85, 0.4)
      G.print("Goal: " .. self.goal.name, 358, 286)
      for i, cnd in ipairs(conds) do
        G.setColor(cnd.ok and 0.6 or 1, cnd.ok and 1 or 0.6, cnd.ok and 0.65 or 0.5)
        G.print(string.format("%s %s %s  now %s", cnd.ok and "[x]" or "[ ]", cnd.label, cnd.want, cnd.have), 358, 286 + i * 15)
      end
      G.setColor(all and 0.6 or 0.6, all and 1 or 0.66, all and 0.65 or 0.7)
      G.print(all and "Goal met: save the rifle to claim it." or "Not there yet.", 358, 286 + (#conds + 1) * 15)
      help_y = 368
    end
    G.setColor(0.8, 0.82, 0.85)
    if self.st.msg then G.setColor(1, 0.6, 0.5) end
    local help = self.st.msg or f and ((type(f.help) == "function" and f.help(r, self.st)) or f.help or (D.reticle_by_id(r.reticle).info))
      or (self.sel == Builder.N + 2 and I.prompt("Shoot five-shot groups and ladder tests with this load. {b} on the bench comes back here."))
      or I.prompt("{a} on Save keeps the rifle. {b} backs out without saving.")
    G.printf(help, 358, help_y, 250)
    G.setColor(0.6, 0.66, 0.7)
    G.printf(I.prompt("Left/right change   {zoomout}/{zoomin} big steps   {a} cycle   {b} cancel"), 358, 440, 250)
  elseif self.screen == "logbook" then
    local app = self.app
    local lb = app.logbook
    panel(20, 20, 262, 440)
    G.setFont(Fonts.big)
    G.setColor(1, 0.85, 0.4)
    G.print("Logbook", 36, 30)
    G.setFont(Fonts.medium)
    G.setColor(0.92, 0.92, 0.88)
    local pts = app:points()
    G.print(D.rank_for(pts) .. ", " .. pts .. " pts", 36, 58)
    local nxt
    for _, it in ipairs(D.rifles) do if (it.unlock or 0) > pts and (not nxt or it.unlock < nxt.unlock) then nxt = it end end
    for _, it in ipairs(D.venues) do if (it.unlock or 0) > pts and (not nxt or it.unlock < nxt.unlock) then nxt = it end end
    G.setFont(Fonts.small)
    G.setColor(0.65, 0.7, 0.75)
    G.print(nxt and string.format("Next unlock: %s at %d", nxt.name, nxt.unlock) or "Everything unlocked.", 36, 78)
    -- The entry list cannot change while this menu is open.
    self.totals = self.totals or log_totals(app)
    local t = self.totals
    local shots, hits, cn = #lb, t.hits, t.calls
    local y = 97
    G.setFont(Fonts.medium)
    G.setColor(0.92, 0.92, 0.88)
    G.print(string.format("%d shots, %d hits (%.0f%%)", shots, hits, shots > 0 and hits / shots * 100 or 0), 36, y)
    y = y + 24
    G.setFont(Fonts.small)
    G.setColor(0.6, 0.66, 0.7)
    G.print("HIT RATE BY RANGE", 36, y); y = y + 16
    G.setColor(0.9, 0.9, 0.86)
    for _, b in ipairs(t.bands) do
      G.print(string.format("%-16s %3d / %-3d  %s", b[1], b.h, b.n, b.n > 0 and string.format("%.0f%%", b.h / b.n * 100) or "--"), 36, y)
      y = y + 15
    end
    y = y + 4
    G.setColor(0.6, 0.66, 0.7)
    G.print("BY RIFLE", 36, y); y = y + 16
    G.setColor(0.9, 0.9, 0.86)
    for _, r in ipairs(t.rifles) do
      local p = t.per[r.id]
      if p then
        G.print(string.format("%-18s %3d / %-3d  %.0f%%", r.name, p.h, p.n, p.h / p.n * 100), 36, y)
        y = y + 14
      end
    end
    y = y + 4
    G.setColor(0.6, 0.66, 0.7)
    G.print("WIND CALLS", 36, y); y = y + 16
    G.setColor(1, 0.78, 0.25)
    if cn > 0 then
      G.print(string.format("%d calls, off by %.1f mph", cn, t.err / cn), 36, y); y = y + 15
      local bias = t.bias / cn
      G.setColor(0.9, 0.9, 0.86)
      G.print(math.abs(bias) < 0.7 and "No clear bias." or string.format("Tend to call it %s (%.1f mph).", bias < 0 and "too light" or "too strong", math.abs(bias)), 36, y)
    else
      G.setColor(0.7, 0.72, 0.75)
      G.print("None yet. Use the calculator.", 36, y)
    end
    -- Recent shots.
    panel(294, 20, 326, 440)
    G.setFont(Fonts.medium)
    G.setColor(1, 0.85, 0.4)
    G.print("Recent shots", 310, 30)
    G.setFont(Fonts.small)
    G.setColor(0.6, 0.66, 0.7)
    G.print("rifle", 310, 58); G.print("yd", 414, 58); G.print("result", 446, 58)
    G.print("miss " .. U.angle_name(), 494, 58); G.print("mph", 574, 58)
    G.setFont(Fonts.small)
    local sc = self.scroll or 0
    for row = 1, LOG_ROWS do
      local e = lb[#lb - sc - row + 1]
      if not e then break end
      local yy = 72 + (row - 1) * 16
      G.setColor(e.hit and 0.6 or 0.92, e.hit and 1 or 0.7, e.hit and 0.6 or 0.65)
      local rn = self.app:rifle_by_id(e.rifle).name:gsub("%.", ""):sub(1, 13)
      G.print(rn, 310, yy)
      G.print(e.rng and tostring(e.rng) or "--", 414, yy)
      G.print(e.hit and "HIT" or "miss", 450, yy)
      G.setColor(0.85, 0.85, 0.8)
      if e.up then
        G.print(string.format("%s %s  %s %s", e.up >= 0 and "U" or "D", U.ang(math.abs(e.up)),
          e.right >= 0 and "R" or "L", U.ang(math.abs(e.right))), 494, yy)
      end
      if e.eff then G.print(string.format("%+.0f", e.eff), 578, yy) end
    end
    G.setColor(0.6, 0.66, 0.7)
    G.setFont(Fonts.small)
    G.print(I.prompt("Up/down scroll   {b} back   + wind to right"), 310, 438)
  elseif self.screen == "settings" then
    panel(110, 20, 420, 450)
    G.setFont(Fonts.big)
    G.setColor(1, 0.85, 0.4)
    G.print("Settings", 130, 28)
    local total = #M.SETTINGS + 1
    local rows = 12
    local top = math.max(0, math.min(self.sel - 7, total - rows))
    if top > 0 then G.setColor(0.7, 0.72, 0.75); G.print("^", 506, 34) end
    if top + rows < total then G.setColor(0.7, 0.72, 0.75); G.print("v", 506, 376) end
    for k = 1, rows do
      local i = top + k
      local y = 62 + (k - 1) * 26
      local on = (i == self.sel)
      local item = M.SETTINGS[i]
      if on then
        G.setColor(1, 0.8, 0.3, 0.18)
        G.rectangle("fill", 124, y - 4, 392, 24, 4, 4)
      end
      G.setFont(Fonts.menu)
      G.setColor(on and 1 or 0.8, on and 0.9 or 0.8, on and 0.5 or 0.78)
      if item then
        G.print(item.name, 134, y)
        local lab = "?"
        for kk, v in ipairs(item.values) do if v == s[item.key] then lab = item.labels[kk] end end
        G.printf("< " .. lab .. " >", 300, y, 206, "right")
      elseif i == total then
        G.print("Done", 134, y)
      end
    end
    local item = M.SETTINGS[self.sel]
    if item and item.help then
      G.setFont(Fonts.medium)
      G.setColor(0.78, 0.82, 0.85)
      G.printf(item.help, 134, 382, 366)
    end
    G.setFont(Fonts.medium)
    G.setColor(1, 0.86, 0.49)
    G.print(I.prompt(item and "{a} Change    {b} Back" or "{a} Done    {b} Back"), 134, 442)
  end
end

return M
