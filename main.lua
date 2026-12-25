-- Open Range: a long range shooting sim for LÖVE 11 (made for the
-- Anbernic RG35XX Pro on muOS, 640x480), with trajectories from a Lua port
-- of the OpenBallistics solver.
local B = require("ob.ballistics")
local U = require("src.util")
local D = require("src.data")
local I = require("src.input")
local A = require("src.audio")
local Fonts = require("src.fonts")
local Perf = require("src.perf")
local Adaptive = require("src.adaptive")
local Menu = require("src.menu")
local Campaign = require("src.campaign")
local CampaignMenu = require("src.campaign_menu")
local PostcardMenu = require("src.postcard_menu")
local Daily = require("src.daily_menu")
local History = require("src.daily_history")
local Range = require("src.range")
local Load = require("src.handload")
local Shop = require("src.shop")
local Season = require("src.season")
local Modes = require("src.modes")
local Book = require("src.season_book")
local Prs = require("src.prs")
local Storage = require("src.storage")
local Checkpoint = require("src.checkpoint")
local Clubroom = require("src.clubroom")

local SAVE = "openrange.sav"

local app = {
  settings = {
    units = "yd_mil", spotter = true, sway = "real", coriolis = true, spin = true,
    trace = true, labels = true, swap_ab = false, volume = 0.8,
    rifle = "308", venue = "prairie",
    help = "calc", career_locks = true, detail = "auto",
    controller = {}, hud = "compact", music = true,
    perf = false, postcard = "",
    spotter_style = "standard", slowmo = "slow", ghost = true, forgiving = false,
  },
  scores = {},
  career = { points = 0, records = {}, badges = {}, counts = {}, daily = History.sanitize(), shop = { cash = 0, owned = {} } },
  logbook = {},
  custom = {},
}

local LOGFILE = "openrange.log"
local LOG_MAX = 300

local profile = Storage.new(SAVE, "Profile", function(data)
  for _, key in ipairs({ "settings", "scores", "career", "custom" }) do
    if data[key] ~= nil and type(data[key]) ~= "table" then return false end
  end
  -- The earliest profiles predate career points.
  if not data.career then return data.settings and (data.scores or data.custom) end
  local pts = data.career.points
  return type(pts) == "number" and pts >= 0 and pts == math.floor(pts)
end)

local log = Storage.new(LOGFILE, "Logbook", function(data)
  local count = 0
  for index, row in pairs(data) do
    count = count + 1
    if type(index) ~= "number" or index < 1 or index > #data or index ~= math.floor(index)
      or type(row) ~= "table" or type(row.rifle) ~= "string" then return false end
    for _, key in ipairs({ "rng", "up", "right", "eff", "call" }) do
      if row[key] ~= nil and type(row[key]) ~= "number" then return false end
    end
    if row.up and not row.right then return false end
  end
  return count == #data and count <= LOG_MAX
end)

function app:save()
  if not love.filesystem then return end
  Clubroom.sync(self)
  self.save_dirty = not profile:save({ settings = self.settings, scores = self.scores, career = self.career, custom = self.custom })
  self.storage_notice, self.storage_error = Storage.notice(profile, log)
  return not self.save_dirty
end

function app:save_log()
  if not love.filesystem or not self.log_dirty then return end
  self.log_dirty = not log:save(self.logbook)
  self.storage_notice, self.storage_error = Storage.notice(profile, log)
  return not self.log_dirty
end

function app:load_save()
  if not love.filesystem then return end
  local data = profile:load()
  if data then
    for k, v in pairs(data.settings or {}) do
      if self.settings[k] ~= nil and type(v) == type(self.settings[k]) then self.settings[k] = v end
    end
    if type(data.scores) == "table" then self.scores = data.scores end
    if type(data.career) == "table" and type(data.career.points) == "number" then self.career = data.career end
    if not (type(data.career) == "table" and data.career.shop ~= nil) then self.career.shop = nil end
    for _, k in ipairs({ "records", "badges", "counts" }) do
      if type(self.career[k]) ~= "table" then self.career[k] = {} end
    end
    self.career.daily = History.sanitize(self.career.daily)
    Campaign.migrate(self.career)
    self.career.campaign = Campaign.sanitize(self.career.campaign)
    self.career.season = Season.sanitize(self.career.season)
    self.career.season_book = Book.sanitize(self.career.season_book)
    if type(self.career.titles) ~= "number" or not (self.career.titles >= 0) then self.career.titles = nil end
    if type(self.career.seasons) ~= "number" or not (self.career.seasons >= 0 and self.career.seasons < 100000) then self.career.seasons = nil end
    if type(data.custom) == "table" then
      self.custom = {}
      for _, r in ipairs(data.custom) do
        -- Only keep complete, sane entries.
        local ok = type(r) == "table" and type(r.name) == "string" and type(r.id) == "string"
        for _, k in ipairs({ "mv", "mv_sd", "mass", "dia", "length", "twist", "sight", "zero", "precision", "bc" }) do
          ok = ok and type(r[k]) == "number"
        end
        ok = ok and (r.drag == "G1" or r.drag == "G7")
        if ok and r.parts ~= nil then
          -- Parts must be a complete set of known parts; otherwise treat it as an older rifle.
          local good = type(r.parts) == "table" and type(r.load_mv) == "number"
          if good then
            for _, kind in ipairs(D.part_kinds) do
              if type(r.parts[kind]) ~= "string" or D.part(kind, r.parts[kind]).id ~= r.parts[kind] then good = false end
            end
          end
          if not good then r.parts, r.load_mv = nil, nil end
        end
        if ok then
          -- A handload that cannot be trusted leaves the rifle with the
          -- numbers it was saved with. Bad wear counts start again at zero.
          if r.hand ~= nil then
            if r.parts and r.mass > 0 and r.dia > 0 then r.hand = Load.sanitize(r.hand) else r.hand = nil end
          end
          if type(r.rounds) ~= "number" or not (r.rounds >= 0 and r.rounds < 1e7) then r.rounds = nil end
          if type(r.worn) ~= "number" or not (r.worn >= 0 and r.worn < 1000) then r.worn = nil end
        end
        if ok and #self.custom < 6 then self.custom[#self.custom + 1] = D.finish_custom(r) end
      end
    end
  end
  -- A career saved before the parts budget keeps what it had.
  Shop.ensure(self)
  Clubroom.sync(self, true)
  self:settle_season()
  self.career.checkpoint = Checkpoint.validate(self, self.career.checkpoint)
  local lb = log:load()
  if lb then
    self.logbook = lb
    self.log_dirty = not log.primary or not log.backup
  end
  self.storage_notice, self.storage_error = Storage.notice(profile, log)
end

function app:apply_settings()
  U.settings = self.settings
  I.configure(self.settings)
  A.volume = self.settings.volume
end

function app:set_scene(s)
  self.scene = s
  I.reset()
  if (s.screen=="campaign_result" and s.receipt.grade > 0) or
      (s.screen=="season_result" and s.story.your_place==1) then
    I.vibrate(0.38, 0.1)
    A.play("medal", 0.6)
  end
end

function app:all_rifles()
  local t = {}
  for _, r in ipairs(D.rifles) do t[#t + 1] = r end
  for _, r in ipairs(self.custom) do t[#t + 1] = r end
  return t
end

-- The name for a rifle in old records, which may since have been deleted.
function app:rifle_name(id)
  local r = self:rifle_by_id(id)
  return r.id == id and r.name or "Deleted rifle"
end

function app:rifle_by_id(id)
  for i, r in ipairs(self.custom) do if r.id == id then return r, #D.rifles + i end end
  return D.rifle_by_id(id)
end

-- A fresh id for a custom rifle (never reused, so the logbook stays honest).
function app:next_custom_id()
  local n = (self.career.custom_n or 0) + 1
  local function used(id)
    for _, r in ipairs(self.custom) do if r.id == id then return true end end
    return false
  end
  while used("custom" .. n) do n = n + 1 end
  self.career.custom_n = n
  return "custom" .. n
end

local function end_session(self)
  A.clear()
  self:save_log()
  self:save()
  self.paused_range = nil
end

-- Back from a menu goes up one level. Finishing play goes home.
function app:back_menu()
  local parent = self.menu_parent
  if not parent or self.campaign_visit then return self:go_title() end
  end_session(self)
  self.menu_parent = nil
  parent.cover, parent.campaign = nil, nil
  self:set_scene(parent)
end

function app:go_title()
  self.menu_parent = nil
  self.career.checkpoint = Checkpoint.validate(self, self.career.checkpoint)
  end_session(self)
  -- A guide visit can span several screens. Consume the return address
  -- only when leaving the whole activity, never on a change of page.
  if self.campaign_visit then
    local index = self.campaign_visit
    self.campaign_visit = nil
    return self:set_scene(CampaignMenu.new(self, index))
  end
  self:set_scene(Menu.new(self, "title"))
end

function app:go_campaign(index)
  end_session(self)
  self:set_scene(CampaignMenu.new(self, index))
end

function app:open_settings(from_range)
  self.settings_return = from_range or self.scene
  self:set_scene(Menu.new(self, "settings"))
end

function app:close_settings()
  self:save()
  local back = self.settings_return
  self.settings_return = nil
  if back and back.settings_changed then back:settings_changed() end
  if back and (getmetatable(back) == Range or back.screen == "title") then
    self:set_scene(back)
  else
    self:go_title()
  end
end

function app:start_range(mode, rifle, venue, extra)
  local opts = { app = self, mode = mode, rifle = rifle, venue = venue, seed = U.fresh_seed(os.time()) }
  for k, v in pairs(extra or {}) do opts[k] = v end
  A.clear()
  self:set_scene(Range.new(opts))
end

function app:go_postcards(return_to)
  A.clear()
  self:save_log()
  if self.save_dirty then self:save() end
  self:set_scene(PostcardMenu.new(self, return_to))
end

function app:go_challenges(challenge)
  end_session(self)
  local menu = Menu.new(self, "challenges")
  for i, item in ipairs(D.challenges) do
    if item.id == challenge.id then menu.sel = i; break end
  end
  self:set_scene(menu)
end

---------------------------------------------------------------------------
-- Season (see src/season.lua): one at a time, kept in the career.
---------------------------------------------------------------------------

function app:new_season(rifle_id)
  -- Archive only when the player confirms a replacement. The completed
  -- table in an older profile is already available to the record book.
  Book.archive(self.career)
  self.career.seasons = math.floor(self.career.seasons or 0) + 1
  self.career.season = Season.new(rifle_id, os.time(), self.career.seasons)
  self:save()
end

function app:start_season_event(previous_result)
  local s = self.career.season
  local k = s and Season.next_event(s)
  local rifle = k and Season.rifle(self, s)
  if not rifle then return false end
  local ev = Season.EVENTS[k]
  self:start_range(ev.prs and "prs" or "season", rifle, D.venue_by_id(ev.venue),
    { season = s, event = k, seed = Season.event_seed(s, k), previous_result = previous_result })
  return true
end

-- Event k is finished (or abandoned after the clock started). Returns what
-- to announce, or nil if it had already been recorded.
function app:record_season(s, k, you, rivals)
  if self.career.season ~= s or not Season.add(s, k, you, rivals) then return nil end
  local res = s.results[k]
  local places = Season.places(res)
  local best, who = res.you, "You"
  for i, v in ipairs(res.r) do if v > best then best, who = v, Season.RIVALS[i].name end end
  local info = { place = places[0], best = best, winner = who, over = Season.over(s) }
  info.rival, info.progress = Season.rival_story(s, Season.standings(s))
  if info.over then
    info.final = Season.place(s)
    info.bonus = Season.BONUS[info.final] or 0
    self:add_points(info.bonus, "Season " .. s.n)
    if info.final == 1 then
      self.career.titles = (self.career.titles or 0) + 1
      info.badge = self:award("champion")
    end
  end
  self:save()
  return info
end

-- The event being shot, kept in the save with its score so far, so that
-- closing the game does not give another try at it.
function app:mark_season(s, k, you, rivals)
  if self.career.season ~= s or Season.next_event(s) ~= k then return end
  local o = s.open
  if o and o.k == k and o.you == you and o.r == rivals then return end
  s.open = { k = k, you = you, r = rivals }
  self:save()
end

-- An event the game was closed in the middle of: it counts as it stood.
function app:settle_season()
  local s = self.career.season
  local o = s and s.open
  if not o then return end
  s.open = nil
  if Season.next_event(s) ~= o.k then return end
  local ev = Season.EVENTS[o.k]
  self:add_points(ev.prs and o.you * 2 or o.you, "Season event")
  local info = self:record_season(s, o.k, o.you, o.r)
  local text = string.format("%s recorded: %d %s, %s place", ev.name, o.you,
    ev.prs and (o.you == 1 and "hit" or "hits") or (o.you == 1 and "point" or "points"), Season.ordinal(info.place))
  self.career_msg = { text = text, summary = text, t = 8 }
end

function app:go_season(tab, previous_result)
  end_session(self)
  local menu = Menu.new(self, "season")
  menu.season_tab, menu.previous_result = tab or 1, previous_result
  self:set_scene(menu)
end

local function score_key(venue, rifle) return venue .. ":" .. rifle end

function app:record_match(venue, rifle, score)
  local k = score_key(venue, rifle)
  local best = self:best_score(venue, rifle)
  if not best or score > best then self.scores[k] = score end
  self:add_points(score, "Match")
  self:save()
end

---------------------------------------------------------------------------
-- Career: points unlock rifles and venues. A PRS course scores one point a
-- hit, and each hit is worth two career points.
function app:record_prs(venue, rifle, hits)
  local best = self:best_prs(venue, rifle)
  if not best or hits > best then self.scores["prs:" .. score_key(venue, rifle)] = hits end
  self:add_points(hits * 2, "PRS course")
  self:save()
end
---------------------------------------------------------------------------

function app:points() return self.career.points or 0 end

function app:unlocked(item)
  if not self.settings.career_locks then return true end
  return self:points() >= (item.unlock or 0)
end

function app:add_points(n, why)
  if n <= 0 then return end
  local before = self:points()
  self.career.points = before + n
  local money = Shop.earn(self, n)
  local new = {}
  -- Range Day opens every rifle, so only the older menus announce them.
  for _, r in ipairs(Modes.all and D.rifles or {}) do
    if (r.unlock or 0) > before and (r.unlock or 0) <= self.career.points then new[#new + 1] = r.name end
  end
  for _, v in ipairs(D.venues) do
    if (v.unlock or 0) > before and (v.unlock or 0) <= self.career.points then new[#new + 1] = v.name end
  end
  local rank0, rank1 = D.rank_for(before), D.rank_for(self.career.points)
  local msg = string.format("+%d career points, %s (%s)", n, Shop.money(money), why or "")
  if rank1 ~= rank0 then msg = msg .. ". New rank: " .. rank1 end
  if #new > 0 then msg = msg .. ". Unlocked: " .. table.concat(new, ", ") end
  local summary = "+" .. n .. " career points"
  if rank1 ~= rank0 then summary = summary .. "    /    " .. rank1 end
  if #new > 0 then summary = summary .. "    /    " .. #new .. " unlocked" end
  self.career_msg = { text = msg, summary = summary, t = 8 }
  if self.scene and self.scene.note_reward then self.scene:note_reward(n, money, new) end
  self:save()
end

-- One line in the logbook for each shot (called by the range).
function app:log_shot(range, fl, db)
  local an = db and db.an
  local res = fl.res
  local imp = res.impact
  local e = {
    t = os.time(), rifle = range.preset.id, venue = range.venue.id, mode = range.mode,
    pos = range.pos.id, shot = fl.n,
    hit = imp and imp.kind == "target" or false,
  }
  if an then
    e.rng = math.floor(an.rho / B.M_PER_YD + 0.5)
    e.up, e.right = math.floor(an.up * 100 + 0.5) / 100, math.floor(an.right * 100 + 0.5) / 100
    if an.eff_wind then e.eff = math.floor(an.eff_wind / B.MPS_PER_MPH * 10 + 0.5) / 10 end
    if db.call then e.call = math.floor(db.call / B.MPS_PER_MPH * 10 + 0.5) / 10 end
    e.hit = an.hit or false
  end
  if fl.scored ~= nil then e.hit = fl.scored end
  if fl.gone then e.hit = false end
  local lb = self.logbook
  lb[#lb + 1] = e
  while #lb > LOG_MAX do table.remove(lb, 1) end
  self.log_dirty = true
end

-- Records, badges and the spotter's experience (called by the range).
function app:note_spotter_shot()
  self.career.spotter_n = (self.career.spotter_n or 0) + 1
end

-- Award a badge once; returns its name if it is new. Pays career points.
function app:award(id, pts)
  if self.career.badges[id] == true then return nil end
  self.career.badges[id] = true
  local b = D.badge_by_id(id)
  self:add_points(pts or (b and b.points) or 5, "Badge: " .. (b and b.name or id))
  return b and b.name or id
end

local function bump(t, k, n) t[k] = (t[k] or 0) + (n or 1); return t[k] end

-- A scoring hit: records, streak, counters, milestone badges. Returns a
-- short text if it is worth announcing.
function app:note_hit(range, tg, zone)
  local c, rec = self.career, self.career.records
  local note
  local yd = math.floor(tg.dist / B.M_PER_YD + 0.5)
  rec.longest = rec.longest or {}
  local id = range.preset.id or "custom"
  if yd > (rec.longest[id] or 0) then
    if (rec.longest[id] or 0) > 0 and yd >= 200 then note = "New longest hit with this rifle: " .. U.dist(yd * B.M_PER_YD) end
    rec.longest[id] = yd
  end
  if yd > (rec.longest_any or 0) then rec.longest_any = yd end
  rec.streak = (rec.streak or 0) + 1
  if rec.streak > (rec.streak_best or 0) then rec.streak_best = rec.streak end
  local n = bump(c.counts, "hits")
  if zone == "A" then bump(c.counts, "a_zone") end
  if tg.kind == "gong" then bump(c.counts, "gongs") end
  if tg.kind == "popper" then bump(c.counts, "poppers") end
  if tg.kind == "walker" then bump(c.counts, "walkers") end
  local won = {}
  local function try(cond, id2) if cond then local nm = self:award(id2); if nm then won[#won + 1] = nm end end end
  try(n >= 1, "first_hit")
  try(n >= 100, "century")
  try(yd >= 1760, "mile")
  try(yd >= 2000, "far")
  try(rec.streak >= 10, "streak10")
  try((c.counts.gongs or 0) >= 10, "gongs10")
  try((c.counts.poppers or 0) >= 10, "poppers10")
  try((c.counts.walkers or 0) >= 1, "walker1")
  try((c.counts.a_zone or 0) >= 25, "zone25")
  if #won > 0 then note = (note and (note .. ". ") or "") .. "Badge: " .. table.concat(won, ", ") end
  return note
end

function app:note_miss()
  self.career.records.streak = 0
end

function app:note_drill(mean_mph)
  local rec = self.career.records
  if mean_mph and (not rec.call_err or mean_mph < rec.call_err) then rec.call_err = mean_mph end
  if mean_mph and mean_mph < 1.0 then self:award("windreader") end
end

-- The daily seed: a number for today, the same for everyone.
function app:daily_key()
  return os.date("%Y%m%d", os.time())
end

function app:go_daily(tab)
  A.clear()
  self:save_log()
  if self.save_dirty then self:save() end
  self:set_scene(Daily.new(self, tab))
end

function app:record_daily(key, score, pay)
  local d = self.career.daily
  local previous, prior_best, accepted = History.record(d, key, score)
  if not accepted then return nil, nil, false end
  if pay and prior_best == nil then self:add_points(score, "Daily") end
  if (d.streak or 0) >= 7 then self:award("daily7") end
  self:save()
  return previous, prior_best, true
end

function app:best_prs(venue, rifle)
  local v = self.scores["prs:" .. score_key(venue, rifle)]
  if U.valid_score(v, Prs.rounds()) then return v end
end

function app:best_score(venue, rifle)
  local v = self.scores[score_key(venue, rifle)]
  if U.valid_score(v) then return v end
end

---------------------------------------------------------------------------

function love.load()
  if love.graphics.setDefaultFilter then love.graphics.setDefaultFilter("linear", "linear") end
  if love.math and love.math.setRandomSeed then love.math.setRandomSeed(os.time()) end
  Fonts.load()
  I.detect_device()
  app:load_save()
  app:apply_settings()
  A.load()
  app:go_title()
end

-- The session in progress, also while its Settings are open.
local function current_range()
  local s = app.scene
  if s and s.screen == "settings" then s = app.settings_return end
  if getmetatable(s) == Range then return s end
end

function love.quit()
  local r = current_range()
  if r then r:bank() end
  app:save_log()
  app:save()
end

-- The SDL callbacks vary by firmware. A long gap also protects solo play
-- on machines which freeze the process without sending focus events.
local unfocused, hidden = false, false
local function interrupt(leaving)
  -- A handheld may never wake up again after its battery runs down.
  if leaving then
    app:save_log()
    app:save()
  end
  I.reset()
  A.music(false, 1)
  local s = app.scene
  if getmetatable(s) == Range and not s.versus and not s.pause and not (s.arcade and s.match.state=="done") then
    s.pause = {sel=1}
    A.set_ambient(0)
  end
end
function love.focus(active)
  local first = not active and not (unfocused or hidden)
  unfocused = not active
  if not active then interrupt(first) end
end
function love.visible(active)
  local first = not active and not (unfocused or hidden)
  hidden = not active
  if not active then interrupt(first) end
end

function love.update(elapsed)
  if elapsed >= 5 and getmetatable(app.scene) == Range and not app.scene.versus then interrupt() end
  -- Settings opened from a Wi-Fi match: the match goes on behind them.
  local behind = current_range()
  if behind and (behind == app.scene or not behind.versus) then behind = nil end
  if (unfocused or hidden) and app.scene and not (app.scene.versus or app.scene.sess or app.scene.vs or behind) then
    I.reset()
    return
  end
  Adaptive.update(elapsed, app.settings.detail, app.scene)
  Perf.update(elapsed, app.settings.perf)
  local dt = math.min(elapsed, 1 / 20)
  if behind then behind:run_behind(dt, elapsed) end
  -- Time spent in results, gameplay or a submenu cannot use up a title notice.
  if app.career_msg and app.scene.screen == "title" and not app.scene.page and not app.scene.preview_index and not app.scene.quitting and not app.storage_notice then
    app.career_msg.t = app.career_msg.t - dt
    if app.career_msg.t <= 0 then app.career_msg = nil end
  end
  A.music(app.settings.music and app.scene.screen ~= nil and app.scene.screen ~= "versus", dt)
  I.update(dt)
  app.scene:update(dt, elapsed)
  I.end_frame()
end

function love.draw()
  local G = love.graphics
  local w, h = G.getDimensions()
  local s = math.min(w / 640, h / 480)
  G.clear(0, 0, 0)
  G.push()
  G.translate(math.floor((w - 640 * s) / 2), math.floor((h - 480 * s) / 2))
  G.scale(s, s)
  app.scene:draw()
  if app.settings.perf then Perf.draw() end
  G.pop()
end

function love.gamepadpressed(j, b) I.gamepadpressed(j, b) end
function love.gamepadreleased(j, b) I.gamepadreleased(j, b) end
function love.keypressed(k) I.keypressed(k) end
function love.keyreleased(k) I.keyreleased(k) end

-- For the headless test harness.
return app
