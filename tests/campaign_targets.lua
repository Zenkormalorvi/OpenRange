-- Exercise the real attempt, delayed result and HUD state with synthetic
-- outcomes. No input accuracy, device timing or random trajectory required.
return function(app, capture, step, press)
  local C = require("src.campaign")
  local D = require("src.data")
  local Shot = require("src.shot")
  local function mission(index)
    app:go_campaign(index)
    press("a")
    local r = app.scene
    assert(r.campaign.index == index)
    if r.match then press("a") end
    return r
  end
  local function attempt(r, outcome, long)
    local called = assert(r:called_target())
    local slot = r.match and r.match.seq_i or r.drill and r.drill.n
    local hits, shots = r.hits, r.shots
    local impact
    if outcome ~= "miss" then
      local t = outcome=="wrong" and r.world.targets[called.n==1 and 2 or 1] or called
      impact = {kind="target", target=t, counts=outcome~="edge", x=t.x, y=t.y, z=t.z,
        lat=0, vert=0, v=1, zone=outcome=="edge" and "edge" or nil}
    end
    local original = Shot.fire
    Shot.fire = function() return {flight={}, tof=long and 1.5 or 0.05, impact=impact} end
    r:fire()
    assert(r:called_target()==called, "target changed before result in "..r.mode)
    if long then
      step(36)
      assert(r.bolt==0 and r.hits==hits and r:called_target()==called)
      r:fire()
      assert(r.shots==shots+1, "two pending attempts on one call")
      step(12)
    else
      step(3)
    end
    Shot.fire = original
    local success = outcome=="hit"
    assert(r.hits==hits+(success and 1 or 0) and r.shots==shots+1)
    assert(app.logbook[#app.logbook].hit==success, "Logbook disagrees with Campaign")
    if slot then
      local now = r.match and r.match.seq_i or r.drill.n
      assert(now==slot+(success and 1 or 0), "unexpected advance after "..outcome)
    end
    if not success then
      assert(r:called_target()==called, "lost call on "..outcome)
      assert(r.msg:find("T"..called.n,1,true), "missing retry number")
    else
      assert(not r.msg:lower():find("wrong plate",1,true))
    end
    step(36)
  end

  app.settings.slowmo="off"
  app.career.campaign={1}
  local drill=mission(2)
  assert(drill:called_target().n==2)
  attempt(drill,"miss",true)
  attempt(drill,"wrong")
  attempt(drill,"edge")
  capture("campaign_retry_t2")
  attempt(drill,"hit")
  assert(drill:called_target().n==3)
  for i=2,10 do
    if i==10 then
      attempt(drill,"miss")
      assert(drill.drill.state=="live")
    end
    attempt(drill,"hit")
  end
  assert(drill.drill.state=="done" and drill.drill.hits==10 and not drill:called_target())
  assert(drill.drill.points==8, "one point per first-try hit")
  press("a"); assert(app.scene.screen=="campaign_result")

  app.career.campaign=nil
  local first=mission(1)
  assert(first:called_target().n==1)
  attempt(first,"wrong")
  first:leave()
  assert(not app.career.campaign and app.scene.screen=="campaign")
  first=mission(1)
  attempt(first,"miss",true)
  attempt(first,"hit")
  assert(not first:called_target(), "First Day should open up after T1")
  first:leave()
  assert(app.scene.receipt.score==1 and app.scene.receipt.fresh)

  for i,m in ipairs(C.missions) do app.career.campaign[i]=m.marks[3] end
  for i=3,#C.missions do
    local r=mission(i)
    local m=r.match
    attempt(r,"wrong")
    attempt(r,"miss")
    assert(m.stage_points==0 and m.stage_hits==0 and not r.moving)
    attempt(r,"hit",i==4)
    assert(m.stage_hits==1 and m.stage_points>0 and m.seq_i==2)
    if r.mode=="prs" then
      attempt(r,"miss")
      assert(not r.moving and r.leg==1)
      attempt(r,"hit")
      assert(r.moving and r.moving.leg==2)
    elseif i==4 then
      assert(r:called_target().n==2)
      for j=2,#m.stages[1].seq do attempt(r,"hit") end
      assert(m.state=="done" and m.stage_hits==5 and m.pending==0)
      press("a"); press("a")
      assert(m.i==2 and m.seq_i==1 and m.state=="live")
    elseif i==3 then
      m.time_left=0.01
      step(1)
      assert(m.state=="done" and m.reason=="time" and m.stage_hits==1)
    end
  end
  for _, mode in ipairs({"drill","match"}) do
    app:start_range(mode,D.rifle_by_id("308"),D.venues[1],{seed=101})
    local r=app.scene
    if r.match then press("a") end
    r:fire()
    assert((r.drill or r.match).pending==1)
    assert((r.drill and r.drill.n or r.match.seq_i)==2, "standalone changed")
  end
  print("Campaign target retry checks passed for all 16 missions")
end
