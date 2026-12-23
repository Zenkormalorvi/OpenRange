-- Save only a finished scorecard and the next brief. No live scene,
-- objects, animations or partially awarded match rewards enter the profile.
local C = require("src.campaign")
local D = require("src.data")
local U = require("src.util")
local A = require("src.audio")
local Checkpoint = {}

function Checkpoint.next(r)
  local m = r.match
  if not m or r.pending_checkpoint or r.season or r.versus or r.guest or r.postcard or r.app.campaign_visit
      or (r.mode ~= "prs" and r.mode ~= "match") or #r.flights > 0 then return end
  if m.state == "done" and m.i < #m.stages then return m.i + 1 end
  if m.state == "brief" and m.i > 1 then return m.i end
end

function Checkpoint.validate(app, card)
  if type(card) ~= "table" or card.version ~= 1 or type(card.stages) ~= "table"
      or (card.mode ~= "match" and card.mode ~= "prs") or not U.valid_score(card.seed,4294967295)
      or not U.valid_score(card.shots,100000) or not U.valid_score(card.next,card.mode=="match" and 5 or 3)
      or card.next < 2 then return end
  local venue, preset = D.venue_by_id(card.venue), app:rifle_by_id(card.preset)
  if venue.id ~= card.venue or preset.id ~= card.preset then return end
  if card.mission then
    local m = C.missions[card.mission]
    if not m or m.mode ~= card.mode or m.venue ~= card.venue or card.mission > C.status(app).current
        or card.preset ~= C.rifle(m).id then return end   -- the mission has since changed rifle
  end
  for i=1,card.next-1 do
    local row = card.stages[i]
    local count = card.mode == "match" and #D.matches[venue.id][i].seq or 6
    if type(row) ~= "table" or row.of ~= count or not U.valid_score(row.hits,count)
        or not U.valid_score(row.points,card.mode=="prs" and count or 1000) then return end
  end
  return card
end

function Checkpoint.save(r)
  local nextStage, app = Checkpoint.next(r), r.app
  if not nextStage then return end
  local previous = app.career.checkpoint
  if previous and not r.pause.replace then
    r.pause.replace = true
    return
  end
  local card = { version=1, next=nextStage, seed=r.seed, mode=r.mode, venue=r.venue.id,
    preset=r.preset.id, mission=r.campaign and r.campaign.index, shots=r.shots, stages=r.match.results }
  app:save_log()
  if not app.log_dirty and Checkpoint.validate(app, card) then
    app.career.checkpoint = card
    if app:save() then return app:go_title() end
    app.career.checkpoint = previous
  end
  r.pause = nil
  r:message("Could not save this stage. Check storage.", 5)
end

function Checkpoint.resume(app)
  local card = Checkpoint.validate(app, app.career.checkpoint)
  if not card then return end
  local mission = C.missions[card.mission]
  local opts = { seed=card.seed }
  if mission then
    opts.campaign = {index=card.mission, goal=mission.goal, target=mission.marks[1]}
  end
  app:start_range(card.mode, app:rifle_by_id(card.preset), D.venue_by_id(card.venue), opts)
  local r = app.scene
  r.pending_checkpoint = card
  local m = r.match
  m.i, m.shots, r.shots = card.next, card.shots, card.shots
  for i=1,card.next-1 do
    local row = card.stages[i]
    m.results[i], m.hits, m.score = row, m.hits + row.hits, m.score + row.points
  end
  r.hits = m.hits
  r:start_brief()
end

-- Previewing the next briefing is safe. Only consume it when starting
-- the clock, after verifying the new profile on disk.
function Checkpoint.begin(r)
  local card, app = r.pending_checkpoint, r.app
  if not card then return true end
  app.career.checkpoint = nil
  if not app:save() then
    app.career.checkpoint = card
    r.checkpoint_error = true
    A.play("beep", 0.3)
    return false
  end
  r.pending_checkpoint, r.checkpoint_error = nil, nil
  return true
end

return Checkpoint
