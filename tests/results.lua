-- Headless scorecards. Synthetic stage scores exercise the largest payout
-- and the five-row layout without playing through a match.
return function(app, capture, step, press)
  local D = require("src.data")
  local Shop = require("src.shop")
  local G = love.graphics

  local function drawn_text()
    local p, pf = G.print, G.printf
    local lines = {}
    local function record(text, x, y) lines[tostring(text)] = y end
    G.print, G.printf = record, record
    love.draw()
    G.print, G.printf = p, pf
    return lines
  end
  local function find(lines, part)
    for line, y in pairs(lines) do
      if line:find(part, 1, true) then return y end
    end
  end

  app.settings.career_locks = true
  app:start_range("match", D.rifle_by_id("308"), D.venues[1])
  local r = app.scene
  app:add_points(30, "Early award")
  for i = 1, 5 do
    press("a")
    r.match.stage_points = 80
    r:end_stage("complete")
    press("a")
  end
  assert(r.match.state == "summary" and r.match.score == 400)
  step(300)
  local lines = drawn_text()
  local prev = assert(lines.SCORE, "missing score header")
  for _, stage in ipairs(r.match.stages) do
    local y = assert(lines[stage.name], "missing " .. stage.name)
    assert(y - prev >= 20, "stage rows overlap")
    prev = y
  end
  assert(find(lines, "Best with") - prev >= 20, "best overlaps final stage")
  assert(find(lines, "+430 career points") and find(lines, Shop.money(430 * Shop.PER_POINT)))
  assert(find(lines, "New rank") and find(lines, D.rank_for(430)))
  assert(find(lines, D.rifles[1].name) and find(lines, D.venues[2].name), "both payouts show their unlocks")
  assert(app.career_msg and app.career_msg.text:find("+400", 1, true), "title notice expired while reading results")
  capture("match_all_unlocks")
  press("a")
  assert(app.scene.screen == "title" and app.career_msg)
  capture("title_last_award")
  step(300)
  assert(not app.career_msg, "notice should expire on title")

  app:start_range("challenge", D.rifle_by_id("308"), D.venues[1], { challenge = D.challenges[1] })
  local ch = app.scene
  press("a")
  ch.match.first_hit = true
  ch:end_stage("complete")
  press("a")
  assert(find(drawn_text(), "+" .. ch.challenge.reward .. " career points"))
  press("a")
  press("a")
  app.scene:end_stage("time")
  press("a")
  lines = drawn_text()
  assert(lines["No new career points"] and not find(lines, "Unlocked"), "stale reward on retry")
  capture("challenge_no_reward")

  app:go_title()
  app.scene:start_daily()
  press("a")
  app.scene.match.stage_points = 19
  app.scene:end_stage("time")
  press("x")
  assert(app.scene.first_player and not find(drawn_text(), "career points"), "guest can see owner's reward")
  press("a")
  app.scene:end_stage("time")
  press("a")
  lines = drawn_text()
  assert(lines["Daily results"] and not find(lines, "career points"), "guest comparison shows career data")
  print("results checks passed")
end
