-- No live simulation is serialized. Verify genuine menu transitions against
-- the in-memory profile, including a restart and a failed checkpoint write.
return function(app, capture, step, press)
  local Checkpoint = require("src.checkpoint")
  local D = require("src.data")
  local I = require("src.input")
  local function stage(r, score)
    assert(r.match.state=="brief")
    press("a")
    r.match.stage_points = score
    r:end_stage("complete")
  end
  local function save_menu()
    press("start"); press("dpup")
    assert(app.scene:pause_items()[app.scene.pause.sel]=="Save and exit")
    capture("checkpoint_pause")
  end
  app:go_daily()
  press("a"); press("a")
  local timed = app.scene
  local initial = timed.match.time_left
  love.update(.2)
  assert(math.abs(timed.match.time_left-initial+.2)<1e-6)
  initial = timed.match.time_left
  love.keypressed("down")
  love.focus(false); love.visible(false); love.update(70)
  assert(not I.down("down") and timed.pause)
  love.focus(true); love.update(2); love.visible(true); step(2)
  assert(initial==timed.match.time_left)
  press("start")
  assert(not timed.pause)
  initial=timed.match.time_left
  love.update(30)
  assert(timed.pause and timed.match.time_left==initial and not Checkpoint.next(timed))
  app:go_title()

  for _,mode in ipairs({"match","prs"}) do
    app:start_range(mode,D.rifle_by_id("308"),D.venues[1],{seed=4242})
    local r = app.scene
    assert(not Checkpoint.next(r))
    stage(r,3)
    assert(Checkpoint.next(r)==2)
    if mode=="prs" then press("a"); assert(r.match.state=="brief") end
    save_menu()
    local write = love.filesystem.write
    love.filesystem.write=function() return false end
    press("a")
    assert(app.scene==r and not app.career.checkpoint)
    love.filesystem.write=write
    save_menu(); press("a")
    assert(app.scene.screen=="title" and app.career.checkpoint.next==2)
    app:load_save(); app:go_title(); capture("checkpoint_title")
    assert(app.career.checkpoint.mode==mode)
    press("y")
    r=app.scene
    assert(r.mode==mode and r.seed==4242 and r.pending_checkpoint==app.career.checkpoint)
    press("b")
    assert(app.scene.screen=="title" and app.career.checkpoint.next==2)
    press("y")
    r=app.scene
    love.filesystem.write=function() return false end
    press("a")
    love.filesystem.write=write
    assert(r.match.state=="brief" and r.checkpoint_error and app.career.checkpoint)
    capture("checkpoint_retry")
    assert(r.match.i==2 and r.match.score==3 and r.match.results[1].points==3)
    local before=app:points()
    for k=2,#r.match.stages do
      stage(r,0)
      assert(not app.career.checkpoint and not r.pending_checkpoint)
      press("a")
    end
    assert(r.match.state=="summary" and app:points()==before+(mode=="match" and 3 or 6))
    app:load_save()
    assert(not app.career.checkpoint)
  end
  local custom = require("src.builder").new_rifle(D.rifles[1])
  custom.id = app:next_custom_id()
  app.custom[1] = custom
  app:start_range("match",custom,D.venues[1],{seed=100})
  stage(app.scene,1)
  save_menu(); press("a")
  assert(app.career.checkpoint.preset==custom.id)
  app:set_scene(require("src.menu").new(app, "workshop"))
  press("x"); press("x")
  assert(#app.custom==1 and app.scene.saved_item==1 and app.career.checkpoint)
  app:go_title(); press("y"); press("a")
  assert(not app.career.checkpoint and app.scene.match.state=="live")
  app:go_title()
  app.career.campaign={1,0,0}
  app:go_campaign(4); press("a"); stage(app.scene,12)
  save_menu(); press("a")
  app:load_save(); app:go_title(); press("y")
  local r=app.scene
  assert(r.campaign.index==4 and r.match.i==2)
  for k=2,5 do stage(r,0); press("a") end
  assert(app.scene.screen=="campaign_result" and app.career.campaign[4]==12)
  app:go_title()
  assert(not Checkpoint.validate(app,{version=1,mode="match",next=0}))
  app.career.checkpoint={version=1,seed=1,mode="prs",venue="prairie",preset="308",next=2,
    shots=1,stages={{hits=90,of=6,points=5}}}
  app:save(); app:load_save()
  assert(not app.career.checkpoint)
  -- Open a postcard goal, receive its stamp, return to the same row.
  app:go_postcards()
  press("a"); press("a")
  r=app.scene
  assert(r.postcard and r.challenge.id=="gongs")
  press("a")
  r.match.stage_points,r.match.stage_hits,r.match.stage_gongs=12,3,3
  r:end_stage("complete")
  press("a"); press("b")
  assert(app.scene.page=="route" and app.scene.stamped and app.scene.stop==1)
  capture("checkpoint_stamp")
  press("a"); press("b")
  assert(app.scene.page=="route" and not app.scene.stamped)
  print("Suspend, checkpoints and playable postcards passed")
end
